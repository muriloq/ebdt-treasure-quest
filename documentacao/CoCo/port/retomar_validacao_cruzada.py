"""Script externo: revalida o histórico após correções e continua a validação.

A única intervenção necessária é diagnosticar/corrigir o port e remontar os
módulos no diretório acompanhado. Cada compilação recebe uma saída separada.
"""
import argparse
from fcntl import flock, LOCK_EX, LOCK_NB
from datetime import datetime
from hashlib import sha256
import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
VALIDATOR = ROOT / 'rota-coco/piso-zx/validacao-zx81/buscar_rota_comum.py'
NAMES = ('kid.bin', 'kid.sym', 'musica.bin', 'musica.sym')


def save(path, value):
    temporary = path.with_suffix('.tmp')
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2)+'\n')
    temporary.replace(path)


def fingerprints(modules):
    return {name: sha256((modules / name).read_bytes()).hexdigest() for name in NAMES}


def reference(history):
    progress = json.loads((history / 'progresso.json').read_text())
    entries = {row['sala']: row for row in progress['salas']}
    for file in history.glob('solucao-zx81-*.json'):
        proof = json.loads(file.read_text())
        if proof['sala'] not in entries:
            entries[proof['sala']] = {'sala': proof['sala'], 'comandos': proof['comandos']}
    return progress, {'salas': sorted(entries.values(), key=lambda row: row['sala'])}


def promote_verified(modules, work, identity):
    """Promova também quando o último replay termina antes do próximo poll."""
    proof = json.loads((work / 'revalidacao-prefixo.json').read_text())
    if any(proof['assinaturas'].get(name) != digest for name, digest in identity.items()):
        raise RuntimeError('Prova de outro binário: promoção cancelada.')
    from CoCo.visualizador.empacotar import package
    package(modules, ROOT / 'CoCo/sg24/port.bin', work / 'progresso.json')
    return proof


def expanded_zx_limits(states, steps):
    """Amplie a busca original; isso não exige alterar o binário CoCo."""
    return states * 4, max(steps + 32, steps * 2)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--historico', type=Path, required=True)
    parser.add_argument('--modulos', type=Path, required=True)
    parser.add_argument('--saida', type=Path, required=True)
    parser.add_argument('--estado', type=Path, required=True)
    parser.add_argument('--ghidra', type=Path, required=True)
    parser.add_argument('--java', required=True)
    parser.add_argument('--estados-zx', type=int, default=1200)
    parser.add_argument('--passos-zx', type=int, default=125)
    parser.add_argument('--acompanhar', action='store_true')
    parser.add_argument('--tentar-salto-direcional', type=int, action='append', default=[])
    args = parser.parse_args()
    if min(args.estados_zx, args.passos_zx) < 1:
        parser.error('Os limites da busca ZX81 devem ser positivos.')
    args.historico, args.modulos, args.saida, args.estado = [p.resolve() for p in
        (args.historico, args.modulos, args.saida, args.estado)]
    args.saida.mkdir(parents=True, exist_ok=True)
    lock = (args.saida / 'supervisor.lock').open('a')
    try:
        flock(lock.fileno(), LOCK_EX | LOCK_NB)
    except BlockingIOError:
        lock.close()
        parser.error('Já existe um supervisor nesta saída.')
    try:
        history = args.historico
        while True:
            identity = fingerprints(args.modulos)
            progress, candidates = reference(history)
            count = len(progress['salas'])
            stamp = identity['kid.bin'][:8]+'-'+sha256(json.dumps(identity, sort_keys=True).encode()).hexdigest()[:12]
            work = args.saida / stamp
            work.mkdir(exist_ok=True)
            frozen = work / 'modulos'
            frozen.mkdir(exist_ok=True)
            for name in NAMES:
                shutil.copy2(args.modulos / name, frozen / name)
            if fingerprints(frozen) != identity:
                raise RuntimeError('Os módulos mudaram durante a cópia; reinicie a revalidação.')
            reference_file = work / 'referencia.json'
            save(reference_file, candidates)
            save(work / 'historico-exigido.json', {'origem': str(history), 'salas': progress['salas']})
            command = [sys.executable, '-u', str(VALIDATOR), '--ghidra', str(args.ghidra),
                       '--java', args.java, '--modulos', str(frozen), '--saida', str(work),
                       '--referencia', str(reference_file), '--desde-inicio', '--zx-primeiro',
                       '--coco-typescript', '--revalidar-ate', str(count), '--eventos', '--silent',
                       '--estados-zx', str(args.estados_zx), '--passos', str(args.passos_zx)]
            for room in args.tentar_salto_direcional:
                command.extend(['--tentar-salto-direcional', str(room)])
            with (work / 'eventos.log').open('a') as output, (work / 'erros.log').open('a') as errors:
                child = subprocess.Popen(command, cwd=ROOT, stdin=subprocess.DEVNULL,
                                         stdout=output, stderr=errors,
                                         env=dict(os.environ, PYTHONDONTWRITEBYTECODE='1'))
                state = {'supervisor_pid': os.getpid(), 'pid': child.pid,
                         'inicio': datetime.now().astimezone().isoformat(), 'estado': 'revalidando-prefixo',
                         'historico': str(history), 'saida': str(work), 'modulos': str(frozen),
                         'modulos_acompanhados': str(args.modulos),
                         'prefixo_exigido': count, 'assinaturas': identity, 'comando': command,
                         'limites_zx81': {'estados': args.estados_zx, 'passos': args.passos_zx}}
                save(args.estado, state)
                save(work / 'retomada.json', state)
                print(f'Revalidando as {count} salas anteriores em {work}. PID {child.pid}.', flush=True)
                published = False
                marker = work / 'revalidacao-prefixo.json'
                while child.poll() is None:
                    if fingerprints(args.modulos) != identity:
                        print('Módulos mudaram; preservando o checkpoint e reiniciando a revalidação.', flush=True)
                        child.terminate()
                        try:
                            child.wait(timeout=5)
                        except subprocess.TimeoutExpired:
                            child.kill()
                            child.wait()
                        break
                    if marker.exists() and not published:
                        state['revalidacao'] = promote_verified(frozen, work, identity)
                        state['estado'] = 'validando-novas-salas'
                        save(args.estado, state)
                        published = True
                        print(f'Prefixo 001–{count:03d} válido nos dois; continuando automaticamente.', flush=True)
                    time.sleep(1)
                code = child.wait()
                if marker.exists() and not published:
                    state['revalidacao'] = promote_verified(frozen, work, identity)
            saved = json.loads((work / 'progresso.json').read_text()) if (work / 'progresso.json').exists() else {}
            state['codigo_saida'] = code
            state['validadas'] = len(saved.get('salas', []))
            state['proxima_sala'] = saved.get('proxima_sala')
            state['estado'] = 'completa' if code == 0 and saved.get('completa') else 'aguardando-diagnostico-correcao'
            save(args.estado, state)
            if state['estado'] == 'completa' or not args.acompanhar:
                return code
            if (work / 'revalidacao-prefixo.json').exists():
                history = work
            if code == 3:
                args.estados_zx, args.passos_zx = expanded_zx_limits(args.estados_zx, args.passos_zx)
                state['estado'] = 'ampliando-busca-zx81'
                state['proximos_limites_zx81'] = {'estados': args.estados_zx, 'passos': args.passos_zx}
                save(args.estado, state)
                print(f'Busca ZX81 esgotada na sala {state["proxima_sala"]}; retomando automaticamente '
                      f'com {args.estados_zx} estados e {args.passos_zx} passos. CoCo preservado.', flush=True)
                continue
            print(f'Validação parou na sala {state["proxima_sala"]}. Provas e checkpoints preservados. '
                  f'Aguardando módulos corrigidos em {args.modulos}.', flush=True)
            while fingerprints(args.modulos) == identity:
                time.sleep(2)
            # Avoid catching the interval between replacing the binary and its map.
            while True:
                newest = fingerprints(args.modulos)
                time.sleep(1)
                if newest == fingerprints(args.modulos):
                    break
            print('Nova compilação detectada; reiniciando o script externo com revalidação do histórico.', flush=True)
    finally:
        lock.close()


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        raise SystemExit(130)
