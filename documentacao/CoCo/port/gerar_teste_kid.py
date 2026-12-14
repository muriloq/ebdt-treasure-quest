"""Monta a fita jogável para CoCo 1/2 com 64 KiB."""

import argparse
import gzip
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

from CoCo.abertura.gerar_alien_azul import legendar_capa
from CoCo.port.apresentacao_alternativa import build_alternative
from CoCo.port.gerar_inimigos import dados_inimigos
from CoCo.port.gerar_nado import dados_nado
from CoCo.port.deflate import compress_deflate
from CoCo.port.gerar_port import (
    BASIC_GUARD, HERE, LOAD, ROOT, build_introduction, build_music, compress, exportar_modulo,
    instructions,
    tape_basic_launcher, tape_copy, tape_file,
)


AUDIO_LOAD = 0x3000
AUDIO_LOAD_WOBBLE = 0x2D00
AUDIO_RAM = 0x8000
GAME_LOADER_RAM = 0x0400
BLANK_MENU = 0x3E00
CAPA_STAGE = 0x0800
CAPA_STAGE_END = 0x1E00
CAPA_TAIL = 0x2000
CAPA_CODE_RAM = 0x2200
CAPA_BITMAP = HERE.parent / "abertura/ebdt-alien-azul.raw"
CAPA_WOBBLE = HERE.parent / "abertura/ebdt-wobblemode.raw"
INTRO_STAGE = 0x2400
INTRO_BANDS = 0x7300
INTRO_SPRITES = 0x7400
AUDIO_NAME = b"KIDSOM  "
GAME_NAME = b"KIDJOGO "


def comandos_demo(snapshot):
    # C, B e duração da fita original. FOUR começa já carregado e é
    # decrementado antes da primeira leitura ($4B4F no ZX81).
    start, end = 0x6583 - 0x4009, 0x668B - 0x4009
    teclas = {
        (0xFF, 0xFF): 0,
        (0xEF, 0xFD): 1,        # 0
        (0xF7, 0xDF): 2,        # 5
        (0xEF, 0xF7): 4,        # 8
        (0xEF, 0xF5): 4 | 1,    # 8 + 0
        (0xEF, 0xDF): 8,        # descer da corda
    }
    data = snapshot[start:end]
    if len(data) != end - start:
        raise ValueError("Tabela de comandos da demonstração incompleta.")
    return bytes(value for index in range(0, len(data), 3)
                 for value in (teclas[tuple(data[index:index+2])],
                               data[index+2] - (index == 0)))


def pontas_corda_zx81(snapshot):
    # $5179 a $526A delimita as poses. O ZX81 avança até um extremo
    # e percorre as mesmas poses ao contrário, sem repetir os extremos.
    data = snapshot[0x5179 - 0x4009:0x526B - 0x4009]
    markers = [i for i, value in enumerate(data) if value & 0x80]
    moves = (0, 1, 34, 33, 32, -1, -1, -1)
    tips = []
    for phase, (first, last) in enumerate(zip(markers, markers[1:])):
        offset = 11 + (phase + 1) // 2
        offset += sum(moves[code >> 4] for code in data[first + 1:last])
        row, column = divmod(offset, 33)
        if row != 8 or column == 0:
            raise ValueError("Ponta inesperada na animação da corda do ZX81.")
        tips.append(column - 1)
    if len(tips) != 23:
        raise ValueError("Tabela de poses da corda do ZX81 incompleta.")
    return bytes(tips + tips[-2:0:-1])


def compactar_capa(raw):
    if len(raw) != 6144:
        raise ValueError("O buffer da capa precisa ter 6144 bytes.")
    # Para esta imagem, a janela de 2 KiB ocupa menos espaço no bloco da fita.
    return compress_deflate(raw, window_bits=11)


def compactar_audio(raw):
    # Ajuste o empacotamento para caber na janela de carga da fita.
    return compress_deflate(raw, window_bits=13, mem_level=5)


def make_cassette(game, game_loader, audio_loader, audio, audio_size, intro, intro_loader, intro_bands,
                  cover, cover_code, *, audio_load=AUDIO_LOAD):
    staged_audio = (audio_loader + audio_size.to_bytes(2, "big") + audio
                    + len(cover).to_bytes(2, "big") + cover
                    + len(cover_code).to_bytes(2, "big") + cover_code)
    if not game or LOAD + len(game) > AUDIO_RAM:
        raise ValueError("O jogo expandido não cabe em $4000–$7FFF.")
    if not audio or audio_load + len(staged_audio) > BASIC_GUARD or AUDIO_RAM + audio_size > 0xFEF7:
        raise ValueError("O módulo de som e instruções não cabe na área de carga.")
    payload = game_loader + len(game).to_bytes(2, "big") + compress(game)
    payload += bytes(-len(payload) % 8)
    intro += bytes(-len(intro) % 8)
    # A abertura usa a área de vídeo inteira. Guarde o jogo compactado em
    # $4002 e relocalize o carregador para cima da pilha do BASIC no EXEC.
    payload_end = LOAD + 2 + len(payload)
    loader_start = INTRO_BANDS + len(intro_bands)
    loader_end = loader_start + len(intro_loader)
    bootstrap = (b"\x1a\x50\xb7\xff\xdf"
                 + tape_copy(loader_end, BASIC_GUARD + len(intro_loader), BASIC_GUARD)
                 + b"\x7e" + BASIC_GUARD.to_bytes(2, "big"))
    game_stage = INTRO_STAGE - 2 - len(bootstrap)
    if CAPA_STAGE_END - CAPA_STAGE + CAPA_CODE_RAM - CAPA_TAIL != 6144:
        raise ValueError("As duas áreas temporárias da capa não somam 6144 bytes.")
    if CAPA_CODE_RAM + len(cover_code) > game_stage:
        raise ValueError("O código da capa invade o bloco seguinte.")
    if (payload_end > INTRO_BANDS or loader_end > BASIC_GUARD or loader_start > INTRO_SPRITES
            or GAME_LOADER_RAM + len(payload) > BLANK_MENU):
        raise ValueError("O módulo de jogo compactado não cabe na área de carga.")
    if BASIC_GUARD + len(intro_loader) > AUDIO_RAM or INTRO_STAGE + len(intro) > LOAD:
        raise ValueError("A abertura não cabe na área de carga.")
    staged_game = (bootstrap + len(intro).to_bytes(2, "big")
                   + intro + bytes(LOAD - INTRO_STAGE - len(intro))
                   + len(payload).to_bytes(2, "big") + payload
                   + bytes(INTRO_BANDS - payload_end) + intro_bands + intro_loader)
    return (tape_basic_launcher(AUDIO_NAME, GAME_NAME)
            + tape_file(AUDIO_NAME, audio_load, staged_audio)
            + tape_file(GAME_NAME, game_stage, staged_game))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lwasm", type=Path)
    parser.add_argument("--abertura", choices=("atual", "sg12-rapida", "texto", "pmode3"), default="atual")
    parser.add_argument("--capa", choices=("pmode4", "wobblemode"), default="pmode4")
    parser.add_argument("--modulos", type=Path, help="exporta os módulos 6809 e seus símbolos para o catálogo")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--fps", action="store_true", help="mostra FPS no rodapé (edição de diagnóstico)")
    parser.add_argument("--sem-mostrador-fps", action="store_true", help="remove o mostrador e a tecla F, preservando o relógio da versão rápida")
    parser.add_argument("--stack-sprites", action="store_true", help="restaura sprites com PULU sem redirecionar a pilha de interrupções")
    parser.add_argument("--audio-4bit", action="store_true", help="efeitos PCM com quatro bits por canal e mistura sem carry entre nibbles")
    parser.add_argument("--efeitos-irq", action="store_true", help="efeitos PCM de quatro bits com reprodução assíncrona durante o jogo")
    parser.add_argument("--scroll-rapido", action="store_true", help="rotações de duas colunas do topo com cópias de palavras sem buffer")
    parser.add_argument("--musica-triangular-pcm", action="store_true", help="música com três ondas triangulares e bateria PCM, com partitura sem perdas compactada")
    parser.add_argument("--cores-fixas", action="store_true", help="experimento: inimigos sem alternância de cor por linha")
    parser.add_argument("--ppm-rapido", action="store_true", help="divisão binária exata no decodificador PPM")
    parser.add_argument("--ritmo-zx81", action="store_true", help="ritmo próximo ao ZX81/50 Hz, sem desenho intermediário; inclui FPS e PPM rápido")
    args = parser.parse_args()
    if args.efeitos_irq and not (args.audio_4bit and args.ritmo_zx81):
        parser.error("--efeitos-irq requer --audio-4bit e --ritmo-zx81")
    if args.output is None:
        suffix = "" if args.abertura == "atual" else f"_abertura_{args.abertura.replace('-', '_')}"
        if args.capa == "wobblemode":
            suffix += "_wobblemode"
        args.output = HERE / f"teste_kid{suffix}.cas"
    assembler = args.lwasm or shutil.which("lwasm")
    if not assembler:
        parser.error("LWASM não encontrado. Use --lwasm para indicar o montador.")
    assembler = str(Path(assembler).resolve())
    snapshot = (ROOT / "golden" / "ebdt.p").read_bytes()
    route = json.loads((HERE / "replay_313.json").read_text())
    if [row['sala'] for row in route['salas']] != list(range(1, 313)):
        raise ValueError("O replay precisa conter as 312 passagens até a sala 313.")
    replay = bytes(key for row in route['salas'] for key in row['comandos'])
    flags = ("--define=KID_AUDIO=1", "--define=KID_MUSICA_TRIANGULAR=1",
             "--define=KID_MUSICA_PCM=1", "--define=KID_MUSICA_COMANDOS=1")
    if args.fps or args.ritmo_zx81 or args.cores_fixas:
        flags += ("--define=KID_FPS=1",)
    if args.sem_mostrador_fps:
        flags += ("--define=KID_SEM_MOSTRADOR_FPS=1",)
    if args.stack_sprites:
        flags += ("--define=KID_STACK_SPRITES=1",)
    if args.audio_4bit:
        flags += ("--define=KID_AUDIO_4BIT=1",)
    if args.efeitos_irq:
        flags += ("--define=KID_EFEITOS_IRQ=1",)
    if args.scroll_rapido:
        flags += ("--define=KID_SCROLL_RAPIDO=1",)
    if args.cores_fixas:
        flags += ("--define=KID_CORES_FIXAS=1",)
    if args.ppm_rapido or args.ritmo_zx81:
        flags += ("--define=KID_PPM_RAPIDO=1",)
    if args.ritmo_zx81:
        flags += ("--define=KID_RITMO_ZX81=1",)
    if args.modulos:
        args.modulos.mkdir(parents=True, exist_ok=True)
    wobble = args.capa == "wobblemode"
    cover_flags = ["--define=CAPA_WOBBLE=1"] if wobble else []
    with TemporaryDirectory(prefix="ebdt-kid-") as folder:
        build = Path(folder)
        binary = build / "kid.bin"
        audio, audio_size = build_music(assembler, build, b"", flags=flags,
                                       kid_pages=instructions(snapshot, jogavel=True, draw_treasures=False),
                                       kid_demo=comandos_demo(snapshot),
                                       kid_replay=replay,
                                       kid_rope=pontas_corda_zx81(snapshot),
                                       kid_enemies=dados_inimigos(snapshot) + dados_nado(), modules=args.modulos,
                                       compressor=compactar_audio)
        symbols = (f"--symbol-dump={binary.with_suffix('.sym')}",) if args.modulos else ()
        subprocess.run([assembler, "--6809", "--format=raw", "--define=TESTE_KID=1", *flags,
                        *symbols, f"--output={binary}", str(HERE / "visualizador_salas_custom_animadas.asm")],
                       check=True)
        game = binary.read_bytes()
        if args.modulos:
            exportar_modulo(binary, args.modulos)
        loaders = []
        for name, defines in (("carregar_jogo", ["--define=KID_CARGA_JOGO=1"]), ("carregar_som", cover_flags)):
            loader = build / f"{name}.bin"
            symbols = (f"--symbol-dump={loader.with_suffix('.sym')}",) if args.modulos else ()
            subprocess.run([assembler, "--6809", "--format=raw", *defines, *symbols, f"--output={loader}",
                            str(HERE / "kid_carregar_som.asm")], check=True)
            loaders.append(loader.read_bytes())
            if args.modulos:
                exportar_modulo(loader, args.modulos)
        game_loader, audio_loader = loaders
        capture = gzip.decompress((HERE / "apresentacao-zx81.bin.gz").read_bytes())
        fast_intro = args.abertura == "sg12-rapida"
        if args.abertura in ("atual", "sg12-rapida"):
            intro = build_introduction(assembler, build, capture, flags=flags, fast_pacing=fast_intro)
        else:
            intro = build_alternative(assembler, build, capture, args.abertura, modules=args.modulos)
        intro_loader = build / "kid_intro.bin"
        subprocess.run([assembler, "--6809", "--format=raw", f"--output={intro_loader}",
                        str(HERE / "kid_intro.asm")], check=True)
        intro_bands = build / "kid_intro_faixas.bin"
        band_flags = ["--define=INTRO_COPIA_RAPIDA=1"] if fast_intro else []
        subprocess.run([assembler, "--6809", "--format=raw", *band_flags, f"--output={intro_bands}",
                        str(HERE / "kid_intro_faixas.asm")], check=True)
        cover_code = build / "kid_capa.bin"
        symbols = (f"--symbol-dump={cover_code.with_suffix('.sym')}",) if args.modulos else ()
        subprocess.run([assembler, "--6809", "--format=raw", "--define=CAPA_INTEGRADA=1",
                        *cover_flags, *symbols, f"--output={cover_code}", str(HERE / "kid_capa.asm")], check=True)
        cover_raw = CAPA_WOBBLE.read_bytes() if wobble else legendar_capa(CAPA_BITMAP.read_bytes())
        cover = compactar_capa(cover_raw)
        if args.modulos:
            exportar_modulo(cover_code, args.modulos)
            (args.modulos / "capa.raw").write_bytes(cover_raw)
        args.output.write_bytes(make_cassette(
            game, game_loader, audio_loader, audio, audio_size, intro, intro_loader.read_bytes(),
            intro_bands.read_bytes(), cover, cover_code.read_bytes(),
            audio_load=AUDIO_LOAD_WOBBLE if wobble else AUDIO_LOAD))
    print(f"{args.output} — {len(game)} bytes de jogo, {len(audio)} bytes compactados de áudio e instruções")


if __name__ == "__main__":
    main()
