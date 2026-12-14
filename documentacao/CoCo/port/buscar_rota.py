"""Busca uma rota para o CoCo no motor 6809 e grava pares tecla/duração."""

import argparse
from dataclasses import dataclass
from hashlib import sha256
from heapq import heapify, heappop, heappush, nsmallest
from itertools import groupby
import json
import os
from pathlib import Path
import re
from statistics import mean, median
import subprocess
import sys
from tempfile import TemporaryDirectory
from time import monotonic


TOTAL = 313
ACTIONS = (4, 5, 0, 1, 8, 2, 3)
ROPE_PERIOD = 44
# A ponta passa pelo extremo esquerdo na fase zero.
ROPE_LEFT_PHASES = (42, 43, 0, 1)
HERE = Path(__file__).resolve().parent
PRE_LANDING_BACKEND = "39fdc3514643631fa287d53b22381db0b89834a9528478848d15eb4a45ba52fc"


@dataclass(frozen=True)
class State:
    id: int
    room: int
    x: int
    y: int
    rope: int
    phase: int
    rope_phase: int
    crocodile_phase: int
    fields: int
    key: str

    @classmethod
    def parse(cls, line):
        *values, key = line.removeprefix("state ").split()
        return cls(*map(int, values), key)

    @property
    def elevator_height(self):
        # KID_ELEVADOR_Y no vetor FIELDS do backend.
        return int(self.key[16:18], 16)

    @property
    def elevator_active(self):
        return self.key[18:20] != "00"

    @property
    def jumping(self):
        # Palavra KID_PULO, após os 15 bytes de FIELDS.
        return self.key[30:34] != "0000"


class Ghidra:
    def __init__(self, root, java, modules, work, log, project, workers):
        command = [
            java, f"-Duser.home={project}", f"-Djava.io.tmpdir={project}",
            "-Djava.system.class.loader=ghidra.GhidraClassLoader", "-Djava.awt.headless=true",
            "-cp", str(root / "Ghidra/Framework/Utility/lib/Utility.jar"),
            "ghidra.Ghidra", "ghidra.app.util.headless.AnalyzeHeadless", project, "busca",
            "-import", str(modules / "kid.bin"), "-loader", "BinaryLoader",
            "-loader-baseAddr", "0x4000", "-processor", "6809:BE:16:default",
            "-noanalysis", "-scriptPath", str(HERE), "-postScript",
            "BuscarRotaCoCo.java", str(modules), str(work), str(workers), "-deleteProject",
        ]
        self.log = log
        self.failure = None
        self.process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                        stderr=subprocess.STDOUT, text=True, bufsize=1,
                                        start_new_session=True)

    def receive(self):
        for line in self.process.stdout:
            if line.startswith("ROTA "):
                return line[5:].strip()
            if "ERROR REPORT SCRIPT ERROR:" in line:
                self.failure = line.split("(HeadlessAnalyzer)", 1)[-1].strip()
            self.log.write(line)
            self.log.flush()
        detail = f" {self.failure}" if self.failure else ""
        raise RuntimeError(f"O backend encerrou.{detail} Consulte {self.log.name}.")

    def send(self, command):
        self.process.stdin.write(command + "\n")
        self.process.stdin.flush()

    def request(self, command):
        self.send(command)
        return self.receive()

    def keep(self, states):
        self.request("keep " + " ".join(str(state.id) for state in states))

    def branch(self, frontier):
        trials = [(state.id, path, buttons) for state, path in frontier for buttons in ACTIONS]
        self.send("batch " + " ".join(f"{parent} {buttons}" for parent, _, buttons in trials))
        for _, path, buttons in trials:
            reply = self.receive()
            if reply != "dead":
                yield State.parse(reply), path + [buttons]

    def close(self):
        if self.process.poll() is None:
            self.process.terminate()
            try:
                self.process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.wait()
        self.process.stdin.close()
        self.process.stdout.close()


def atomic_write(path, data):
    temporary = path.with_suffix(path.suffix + ".tmp")
    with temporary.open("wb") as stream:
        stream.write(data)
        stream.flush()
        os.fsync(stream.fileno())
    temporary.replace(path)


def finish_snapshot(path):
    temporary = path.with_suffix(".tmp")
    with temporary.open("rb+") as stream:
        os.fsync(stream.fileno())
    temporary.replace(path)


def save_json(path, data):
    atomic_write(path, (json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode())


def demo_data(records):
    data = bytearray()
    for key, run in groupby(key for room in records for key in room["comandos"]):
        remaining = sum(1 for _ in run)
        while remaining:
            count = min(remaining, 255)
            data.extend((key, count))
            remaining -= count
    return bytes(data)


def duration(seconds):
    hours, remainder = divmod(int(seconds), 3600)
    minutes, seconds = divmod(remainder, 60)
    return f"{hours:02d}:{minutes:02d}:{seconds:02d}"


def progress(records, room=None, depth=None, *, silent=False):
    if silent:
        return
    done = len(records)
    fraction = done / TOTAL
    width = int(fraction * 28)
    bar = "#" * width + "-" * (28 - width)
    text = f"[{bar}] {fraction:6.2%}  {done}/{TOTAL}"
    times = [entry["segundos"] for entry in records if not entry.get("chegada_caveira")]
    if times:
        text += (f"  média {mean(times):.1f}s  mediana {median(times):.1f}s"
                 f"  ETA {duration(mean(times) * (TOTAL - done))}")
    else:
        text += "  média --  mediana --  ETA --"
    if room is not None:
        text += f"  sala {room:03d} passo {depth}"
    if sys.stdout.isatty():
        print("\r" + text.ljust(125), end="" if room is not None else "\n", flush=True)
    elif room is None:
        print(text, flush=True)


class SearchExhausted(RuntimeError):
    """A busca terminou sem uma saída aceitável."""


def save_frontier(backend, work, room, depth, frontier, seconds, strategy, search_key):
    snapshot = work / f"busca-{room:03d}-{strategy}-{'a' if depth % 2 else 'b'}.ram"
    ids = " ".join(str(state.id) for state, _ in frontier)
    backend.request(f"dump {snapshot.with_suffix('.tmp').name} {ids}")
    finish_snapshot(snapshot)
    save_json(work / "busca.json", {
        "sala": room, "passo": depth, "estado": snapshot.name, "segundos": seconds,
        "estrategia": strategy,
        "filtro": search_key,
        "caminhos": [path for _, path in frontier],
    })


def load_frontier(backend, work, room, search_key):
    progress_path = work / "busca.json"
    if not progress_path.exists():
        return None
    record = json.loads(progress_path.read_text())
    if record["sala"] != room or record.get("filtro") != search_key:
        return None
    backend.send("frontier " + record["estado"])
    frontier = [(State.parse(backend.receive()), path) for path in record["caminhos"]]
    if backend.receive() != "ok":
        raise RuntimeError("Resposta inesperada ao restaurar a busca.")
    return frontier, record["passo"], record["segundos"], record.get("estrategia", "feixe")


def select_frontier(candidates, width, floor=None, wait_on_elevator=False, ledges=()):
    """Reserve estados atrasados para esperar que inimigos saiam do caminho."""
    ordered = sorted(candidates, key=lambda node: node[0].x, reverse=True)
    if floor is not None:
        ordered.sort(key=lambda node: (node[0].y >= 128) != floor)
    selected = {}
    if ledges and width > 1 and floor is not True:
        waiting = {}
        for node in ordered:
            state, path = node
            if state.x in ledges and 104 <= state.y < 108 and path and path[-1] == 0:
                if state.x not in waiting or state.y < waiting[state.x][0].y:
                    waiting[state.x] = node
        for node in list(waiting.values())[:max(1, width // 4)]:
            selected[node[0].id] = node
        ordered = [node for node in ordered if node[0].id not in selected]
        ordered.sort(key=lambda node: node[0].y > 109)
    position_budget = (width - len(selected) + 1) // 2
    by_position = {}
    by_pose = {}
    for node in ordered:
        state = node[0]
        by_position.setdefault((state.x // 3, state.y >= 128, bool(state.rope)), node)
        by_pose.setdefault((state.x, state.y // 8, bool(state.rope)), node)

    positions = list(by_position.values())
    if ledges and floor is not True:
        positions = [node for node in positions if node[0].y <= 109] or positions
    if wait_on_elevator and width > 1 and floor is not True:
        riding = (node for node in ordered
                  if 14 <= node[0].x <= 16 and node[0].y == node[0].elevator_height
                  and not node[0].rope)
        waiting = min(riding, key=lambda node: (node[0].y, node[1][-1:] != [0]), default=None)
        if waiting is None:
            # Passar por baixo ou saltar sobre a plataforma pode deixar
            # o Kid do lado errado. Preserve também a aproximação.
            waiting = next((node for node in ordered
                            if node[0].x <= 14 and node[0].y == 176), None)
        if waiting is not None:
            selected[waiting[0].id] = waiting
    reserve = min(len(positions), position_budget, width - len(selected))
    for index in range(reserve):
        position = index * (len(positions) - 1) // max(1, reserve - 1)
        node = positions[position]
        selected[node[0].id] = node
    for node in (*by_pose.values(), *ordered):
        if len(selected) >= width:
            break
        selected.setdefault(node[0].id, node)
    return list(selected.values())


def arrival(state):
    return {"x": state.x, "y": state.y, "corda": state.rope_phase, "jacare": state.crocodile_phase}


def try_move(backend, state, buttons, mode="safe"):
    reply = backend.request(f"{mode} {state.id} {buttons}")
    return None if reply == "dead" else State.parse(reply)


def can_continue_from_entry(backend, entry):
    """Verifique se algum comando sobrevive ao primeiro passo da sala."""
    if entry.room == TOTAL:
        return True
    for buttons in ACTIONS:
        next_state = try_move(backend, entry, buttons, "try")
        if next_state is not None and next_state.room >= entry.room:
            return True
    return False


def ride_rope_right(backend, launch, room, limit):
    """Procure um desembarque na plataforma junto à borda direita."""
    state = launch
    ride = []
    while state and state.room == room and len(ride) < min(24, limit):
        if state.rope and state.x >= 25:
            landed = try_move(backend, state, 8)
            if landed and not landed.rope and landed.room == room and landed.y == 104 and landed.x >= 26:
                tail = [4] * (31 - landed.x)
                if len(ride) + 1 + len(tail) <= limit:
                    for buttons in tail:
                        landed = try_move(backend, landed, buttons)
                        if landed is None:
                            break
                    if landed and landed.room == room + 1:
                        return landed, ride + [8] + tail
        state = try_move(backend, state, 0)
        ride.append(0)
    return None


def elevator_rope_route(backend, initial, limit, accepted):
    """Suba pelo elevador e espere a corda passar a caminho da direita."""
    state = initial
    path = []
    while state.y > 104 and len(path) < limit:
        buttons = 4 if state.x < 14 else 0
        child = try_move(backend, state, buttons)
        if child is None or child.room != initial.room:
            return None
        boarded = child.elevator_active and not state.elevator_active
        if child.x <= state.x and child.y >= state.y and not boarded:
            return None
        state = child
        path.append(buttons)
        backend.keep([initial, state])

    for _ in range(ROPE_PERIOD):
        if state.y != 104 or len(path) >= limit:
            break
        # Nas primeiras 22 fases a corda está indo para a direita.
        # A faixa deixa tempo para alcançá-la ainda sobre o elevador.
        if 13 <= state.x <= 17 and 4 <= state.rope_phase <= 16:
            for buttons in (1, 5, 3):
                launch = try_move(backend, state, buttons, "catch")
                if launch:
                    result = ride_rope_right(backend, launch, state.room, limit - len(path) - 1)
                    if result and accepted(result[0]):
                        return result[0], path + [buttons] + result[1]
                backend.keep([initial, state])
        buttons = 4 if state.x < 14 else 0
        state = try_move(backend, state, buttons)
        if state is None or state.room != initial.room:
            break
        path.append(buttons)
        backend.keep([initial, state])
    return None


def rope_platform_route(backend, initial, limit, landings, accepted):
    """Solte a corda em uma plataforma intermediária e confirme o salto final."""
    room = initial.room

    # A simulação testa a sequência inteira. O modo safe antecipa um
    # pouso mantendo a direção e descartaria uma soltura seguida de espera.
    def step(state, buttons):
        return try_move(backend, state, buttons, "try")

    def advance(state, commands):
        for buttons in commands:
            state = step(state, buttons)
            if state is None or state.room != room:
                break
        return state

    def finish(landing, prefix):
        for left, right in landings:
            if not left <= landing.x <= right:
                continue
            walk = [4] * (right - landing.x)
            state = advance(landing, walk)
            tail = [5] + [4] * (30 - right)
            available = limit - len(prefix) - len(walk) - len(tail)
            for delay in range(min(ROPE_PERIOD, available + 1)):
                if state is None or state.room != room:
                    break
                exit_state = advance(state, tail)
                if exit_state is not None and accepted(exit_state):
                    return exit_state, prefix + walk + [0] * delay + tail
                state = step(state, 0)
        return None

    state = initial
    for delay in range(min(ROPE_PERIOD + 8, limit)):
        if state is None or state.room != room:
            break
        if state.y == 104 and (state.rope_phase >= 36 or state.rope_phase <= 2):
            for buttons in (5, 1):
                attached = try_move(backend, state, buttons, "catch")
                for ride in range(min(ROPE_PERIOD, limit - delay - 2)):
                    if attached is None or attached.room != room or (ride > 8 and not attached.rope):
                        break
                    if attached.rope and any(left - 1 <= attached.x <= right + 1 for left, right in landings):
                        landed = step(attached, 8)
                        if landed and landed.room == room and landed.y == 104 and not landed.rope:
                            route = finish(landed, [0] * delay + [buttons] + [0] * ride + [8])
                            if route:
                                return route
                    attached = step(attached, 0)
        state = step(state, 0)
        backend.keep([initial, state] if state else [initial])
    return None


def retry_rope_exit(backend, initial, commands, limit):
    """Reaproveite a travessia anterior e espere na borda pela corda."""
    end = len(commands) - 1
    while end > 0 and commands[end - 1] == 0:
        end -= 1
    prefix = commands[:end]
    state = initial
    for buttons in prefix:
        reply = backend.request(f"safe {state.id} {buttons}")
        if reply == "dead":
            return None
        state = State.parse(reply)
        if state.room != initial.room:
            return None
    if state.x != 30 or state.y >= 128:
        return None

    for wait in range(min(ROPE_PERIOD, limit - len(prefix))):
        # O passo e a montagem da tela seguinte avançam o relógio.
        if (state.rope_phase + 2) % ROPE_PERIOD in ROPE_LEFT_PHASES:
            for buttons in (5, 4):
                reply = backend.request(f"catch {state.id} {buttons}")
                if reply != "dead":
                    child = State.parse(reply)
                    if child.room == initial.room + 1 and 72 <= child.y <= 96:
                        return child, prefix + [0] * wait + [buttons]
        reply = backend.request(f"safe {state.id} 0")
        if reply == "dead":
            break
        state = State.parse(reply)
        if state.room != initial.room or state.x != 30 or state.y >= 128:
            break
        backend.keep([initial, state])
    return None


def priority_route(backend, work, initial, limit, search_key, resumed, accepted, records, *, silent):
    """Explore comprimentos de caminho diferentes sobre plataformas fixas."""
    def node(state, path):
        return len(path) - state.x * 7, abs(state.y - 90), state.id, state, path

    def signature(state):
        # Nestes lagos, corda, jacarés e aranhas não afetam a colisão.
        # Conserve o pulo, o movimento do Kid e os estados das criaturas.
        key = state.key
        return state.x, state.y, key[2:14], key[16:24], key[30:]

    start = monotonic()
    saved, rounds, previous, _ = resumed or ([(initial, [])], 0, 0.0, "prioridade")
    frontier = [node(state, path) for state, path in saved]
    heapify(frontier)
    visited = {signature(state) for state, _ in saved}
    for batch in range(rounds, min(limit, 64)):
        if not frontier:
            break
        leaders = [heappop(frontier)[-2:] for _ in range(min(52, len(frontier)))]
        exits = []
        for state, path in backend.branch(leaders):
            if state.room == initial.room + 1:
                exits.append((state, path))
            if state.room != initial.room or len(path) >= limit:
                continue
            key = signature(state)
            if key not in visited:
                heappush(frontier, node(state, path))
                visited.add(key)
        for state, path in exits:
            if accepted(state):
                return state, path, previous + monotonic() - start
        if len(frontier) > 1024:
            frontier = nsmallest(1024, frontier)
            heapify(frontier)
        retained = [item[-2:] for item in frontier]
        if (batch + 1) % 8 == 0 and retained:
            save_frontier(backend, work, initial.room, batch + 1, retained,
                          previous + monotonic() - start, "prioridade", search_key)
        backend.keep([initial, *(state for state, _ in retained)])
        progress(records, initial.room, max((len(path) for _, path in leaders), default=0),
                 silent=silent)
    return None


def solve(backend, work, initial, width, limit, records, seed, context, rejected, floor,
          exit_hint=None, rope_retry=None, elevator_rope=False, rising_elevator=False, ledges=(),
          *, silent=False, rope_landings=(), allow_falling_arrival=True, fixed_islands=False):
    search_key = {"entrada": context, "rejeitadas": rejected, "piso_inferior": floor}
    priority = floor if floor is not None else exit_hint
    if priority is not None:
        search_key["prioridade_piso_inferior"] = priority
    # RAM das chegadas é compatível, mas o feixe antigo pode conter pulos
    # que ainda não passaram pela simulação até o próximo apoio.
    search_key["confirmar_pouso"] = True
    if elevator_rope:
        search_key["elevador_corda"] = True
    if rising_elevator:
        search_key["espera_no_elevador"] = "aproximar-e-subir"
    if ledges:
        search_key["espera_na_borda"] = list(ledges)
    if rope_landings:
        search_key["plataformas_da_corda"] = [list(ledge) for ledge in rope_landings]
    if not allow_falling_arrival:
        search_key["evitar_entrada_em_queda"] = True
    if fixed_islands:
        search_key["prioridade_lago_fixo"] = True
    resumed = load_frontier(backend, work, initial.room, search_key)
    start = monotonic()

    def is_exit(state):
        # Sem corda ou elevador, uma queda do piso superior termina
        # no chão, onde uma queda iniciada antes de y=144 é fatal.
        trapped_fall = not allow_falling_arrival and 104 < state.y < 144 and not state.jumping
        return (state.room == initial.room + 1 and arrival(state) not in rejected
                and not trapped_fall and (floor is None or (state.y >= 128) == floor))

    def accepted(state):
        return is_exit(state) and can_continue_from_entry(backend, state)

    if fixed_islands and (resumed is None or resumed[3] == "prioridade"):
        result = priority_route(backend, work, initial, limit, search_key,
                                resumed, accepted, records, silent=silent)
        if result:
            return result
        resumed = None
        backend.keep([initial])

    if resumed is None and rope_retry:
        result = retry_rope_exit(backend, initial, rope_retry, limit)
        if result is not None and accepted(result[0]):
            state, path = result
            return state, path, monotonic() - start
        backend.keep([initial])

    if resumed is None and elevator_rope and priority is not True:
        result = elevator_rope_route(backend, initial, limit, accepted)
        if result:
            state, path = result
            return state, path, monotonic() - start
        backend.keep([initial])

    if resumed is None and rope_landings and priority is not True and initial.x <= 5:
        result = rope_platform_route(backend, initial, limit, rope_landings, accepted)
        if result:
            state, path = result
            return state, path, monotonic() - start
        backend.keep([initial])

    first_strategy = "original" if seed else "direita"
    if rejected:
        first_strategy = "feixe"
    frontier, depth, previous, strategy = resumed or ([(initial, [])], 0, 0.0, first_strategy)
    if strategy in ("original", "direita"):
        state, path = frontier[0]
        while depth < limit and (strategy == "direita" or depth < len(seed)):
            buttons = 4 if strategy == "direita" else seed[depth]
            reply = backend.request(f"safe {state.id} {buttons}")
            if reply == "dead":
                break
            child = State.parse(reply)
            if accepted(child):
                return child, path + [buttons], previous + monotonic() - start
            if child.room != initial.room or (strategy == "direita" and child.x <= state.x):
                break
            state, path = child, path + [buttons]
            depth += 1
            save_frontier(backend, work, initial.room, depth, [(state, path)],
                          previous + monotonic() - start, strategy, search_key)
            backend.keep([initial, state])
            progress(records, initial.room, depth, silent=silent)
        frontier, depth = [(initial, [])], 0
        save_frontier(backend, work, initial.room, depth, frontier, previous + monotonic() - start, "feixe", search_key)
        backend.keep([initial])
    while depth < limit:
        candidates = {}
        exits = []
        for child, path in backend.branch(frontier):
            if is_exit(child):
                exits.append((child, path))
            if child.room == initial.room:
                key = (child.x, child.y, child.phase, child.key)
                candidates.setdefault(key, (child, path))
        # Termine de ler o lote antes de consultar a sala seguinte.
        for child, path in exits:
            if can_continue_from_entry(backend, child):
                return child, path, previous + monotonic() - start
        if not candidates:
            raise SearchExhausted(f"O feixe ficou sem alternativas na sala {initial.room:03d}, passo {depth}.")
        frontier = select_frontier(candidates.values(), width, priority,
                                   wait_on_elevator=rising_elevator, ledges=ledges)
        depth += 1
        save_frontier(backend, work, initial.room, depth, frontier, previous + monotonic() - start, "feixe", search_key)
        backend.keep([initial, *(state for state, _ in frontier)])
        progress(records, initial.room, depth, silent=silent)
    raise SearchExhausted(f"Busca limitada encerrada na sala {initial.room:03d}, passo {depth}.")


def symbol_file(binary):
    symbols = binary.with_suffix(".sym")
    return symbols if symbols.is_file() else binary.with_suffix(".bin.map")


def room_records(modules):
    binary = modules / "kid.bin"
    symbols = symbol_file(binary).read_text()
    match = re.search(r"^\s*REGISTRO_PREVIA_ZERO\s+(?:(?:equ|set)\s+\$)?([0-9a-f]+)\b",
                      symbols, flags=re.IGNORECASE | re.MULTILINE)
    if not match:
        return ()
    offset = int(match[1], 16) - 0x4000
    image = binary.read_bytes()
    return tuple(image[index:index + 10] for index in range(offset, offset + 10 * TOTAL, 10)
                 if index + 10 <= len(image))


def wall_exit_hints(rooms):
    hints = {}
    for room, record in enumerate(rooms[1:], 1):
        flags = record[5]
        # A mesma máscara usada por kid_muros: $04 fecha a borda superior
        # direita e $01 fecha a inferior. Favoreça a saída livre.
        right_wall = flags & 5
        if right_wall in (1, 4):
            hints[room] = right_wall == 4
        elif not right_wall and room + 1 < len(rooms):
            # A entrada da próxima sala usa a borda esquerda.
            destination = rooms[room + 1]
            left_wall = destination[5] & 0x0A
            if left_wall in (2, 8):
                hints[room] = left_wall == 8
            elif not left_wall and not (destination[5] & 0x20 or destination[7] & 4):
                # Sem elevador ou corda, favoreça já o piso que tem
                # passagem na borda direita da próxima sala.
                far_wall = destination[5] & 5
                if far_wall in (1, 4):
                    hints[room] = far_wall == 4
    for room in range(len(rooms) - 2, 0, -1):
        # A saída pode exigir que o Kid já esteja no piso certo
        # quando passa pelo último elevador disponível.
        floor = hints.get(room + 1)
        if (floor is not None and not rooms[room + 1][5] & 0x20
                and not rooms[room][5] & 5):
            hints.setdefault(room, floor)
    return hints


def upper_floor_masks(modules, rooms):
    """Leia as máscaras de 32 colunas do piso superior."""
    binary = modules / "kid.bin"
    symbols = symbol_file(binary).read_text()
    addresses = {
        name.upper(): int(value, 16) - 0x4000
        for name, value in re.findall(
            r"^\s*((?:FIM_)?MASCARAS_PISO)\s+(?:(?:equ|set)\s+\$)?([0-9a-f]+)\b",
            symbols, flags=re.IGNORECASE | re.MULTILINE)
    }
    if len(addresses) != 2:
        return {}
    offset = addresses["MASCARAS_PISO"]
    end = addresses["FIM_MASCARAS_PISO"]
    image = binary.read_bytes()
    masks = {}
    if not 0 <= offset <= end:
        return masks
    for room, record in enumerate(rooms):
        mask = record[6] & 0x7F
        if not mask:
            continue
        start = offset + 4 * mask
        if start + 4 > min(end, len(image)):
            continue
        masks[room] = f"{int.from_bytes(image[start:start + 4], 'big'):032b}"
    return masks


def static_ledge_hints(modules, rooms):
    """Leia as bordas antes dos vãos nas máscaras do piso superior."""
    hints = {}
    for room, bits in upper_floor_masks(modules, rooms).items():
        record = rooms[room]
        if record[3] & 0x80 or record[5] & 0xE0 or record[7] & 0xC7:
            continue
        ledges = tuple(x for x in range(1, 31) if bits[x:x + 2] == "10")
        if ledges:
            hints[room] = ledges
    return hints


def rope_landing_hints(modules, rooms):
    hints = {}
    for room, bits in upper_floor_masks(modules, rooms).items():
        record = rooms[room]
        if not record[3] & 0x80 or not record[7] & 4 or bits[-1] != "1":
            continue
        platforms = list(re.finditer(r"1+", bits))
        if len(platforms) < 3 or platforms[0].start() != 0:
            continue
        middle, right = platforms[-2:]
        if middle.start() >= 9 and 1 <= right.start() - middle.end() <= 6:
            hints[room] = ((middle.start(), middle.end() - 1),)
    return hints


def fingerprints(modules):
    files = [modules / name for name in ("kid.bin", "musica.bin")]
    files.extend(map(symbol_file, tuple(files)))
    files.append(HERE / "BuscarRotaCoCo.java")
    return {path.name: sha256(path.read_bytes()).hexdigest() for path in files}


def entry_key(work, records):
    if not records:
        return "001:inicio"
    last = records[-1]
    return f"{last['seguinte']:03d}:" + sha256((work / last["estado"]).read_bytes()).hexdigest()


def rewind(work, journal, data, reason, *, silent=False):
    records = data["salas"]
    abandoned = records[-1]
    previous = entry_key(work, records[:-1])
    state = (work / abandoned["estado"]).read_bytes()
    name = f"rejeitada-{abandoned['seguinte']:03d}-{sha256(state).hexdigest()}.ram"
    atomic_write(work / name, state)
    data["retrocessos"].setdefault(previous, []).append(
        {**abandoned, "estado": name, "motivo": str(reason)}
    )
    records.pop()
    save_json(journal, data)
    atomic_write(work / "demo.bin", demo_data(records))
    if not silent:
        print(f"\n{reason} Voltando à sala {abandoned['sala']:03d} em busca de outra saída.", flush=True)


def run(backend, work, modules, args):
    if backend.receive() != "ready":
        raise RuntimeError("O backend não confirmou a inicialização.")
    digest = fingerprints(modules)
    journal = work / "progresso.json"
    if journal.exists():
        data = json.loads(journal.read_text())
    else:
        data = {"modulos": digest, "salas": []}
        save_json(journal, data)
    if data["modulos"] != digest:
        previous = {**digest, "BuscarRotaCoCo.java": PRE_LANDING_BACKEND}
        if data["modulos"] != previous:
            raise RuntimeError("Os módulos são diferentes dos usados no checkpoint. Use outra saída.")
        data["modulos"] = digest
        save_json(journal, data)
    records = data["salas"]
    backtracks = data.setdefault("retrocessos", {})
    flexible_floors = data.setdefault("pisos_flexiveis", [])
    rooms = room_records(modules)
    exit_hints = wall_exit_hints(rooms)
    ledge_hints = static_ledge_hints(modules, rooms)
    rope_landings = rope_landing_hints(modules, rooms)
    masks = upper_floor_masks(modules, rooms)
    for room, mask in masks.items():
        # Sem piso nem apoio suspenso, conserve o trajeto por baixo,
        # inclusive quando a plataforma do elevador parte do chão.
        if "1" not in mask and not rooms[room][7] & 0x87:
            exit_hints.setdefault(room, True)
    remaining = args.retrocessos
    atomic_write(work / "demo.bin", demo_data(records))
    progress(records, silent=args.silent)
    if len(records) >= args.ate:
        return
    encoded = backend.request("seed")
    if encoded.startswith("ppm:"):
        from CoCo.port.ppm import decode
        seed = list(decode(bytes.fromhex(encoded[4:])))
    else:
        encoded = bytes.fromhex(encoded)
        seed = [key for key, duration in zip(encoded[::2], encoded[1::2]) for _ in range(duration)]
    initial = State.parse(backend.request(f"load {records[-1]['estado']}" if records else "start"))
    if args.reiniciar_sala:
        (work / "busca.json").unlink(missing_ok=True)
    while initial.room < TOTAL and len(records) < args.ate:
        progress(records, initial.room, 0, silent=args.silent)
        layout = rooms[initial.room] if initial.room < len(rooms) else bytes(10)
        context = entry_key(work, records)
        failures = backtracks.get(context, [])
        rejected = [record["entrada"] for record in failures]
        floors_tried = {entry["y"] >= 128 for entry in rejected}
        floor = None
        if context not in flexible_floors:
            if len(floors_tried) == 1:
                floor = not next(iter(floors_tried))
            elif not floors_tried and layout[5] & 0x20:
                # Escolha o piso antes da última oportunidade de mudar de nível.
                floor = exit_hints.get(initial.room)
        rope_retry = None
        next_room = initial.room + 1
        if (floor is None and next_room < len(rooms) and rooms[next_room][7] & 4
                and not any(entry["y"] < 128 and entry["corda"] in ROPE_LEFT_PHASES for entry in rejected)):
            rope_retry = next((record["comandos"] for record in reversed(failures)
                               if record["entrada"]["y"] < 128), None)
        prefix = [key for record in records for key in record["comandos"]]
        hint = seed[len(prefix):] if seed[:len(prefix)] == prefix else []
        try:
            destination = rooms[next_room] if next_room < len(rooms) else None
            rising_elevator = (layout[5] & 0x30) == 0x30
            elevator_rope = (initial.y >= 128 and rising_elevator
                             and layout[7] & 4 and not layout[3] & 0x80)
            fixed_islands = (layout[3] & 0xA0 == 0x80 and not layout[5] & 0xE0
                             and not layout[7] & 0xC7 and not layout[4] & 0x18
                             and masks.get(initial.room, "").count("01") >= 4)
            child, commands, seconds = solve(
                backend, work, initial, args.largura, args.passos, records, hint,
                context, rejected, floor,
                exit_hints.get(initial.room), rope_retry, elevator_rope, rising_elevator,
                ledge_hints.get(initial.room, ()), silent=args.silent,
                rope_landings=rope_landings.get(initial.room, ()),
                allow_falling_arrival=(next_room == TOTAL or destination is None
                                       or bool(destination[5] & 0x20 or destination[7] & 4)),
                fixed_islands=fixed_islands
            )
        except SearchExhausted as error:
            if floor is not None:
                flexible_floors.append(context)
                save_json(journal, data)
                if not args.silent:
                    print(f"\nSala {initial.room:03d}: tentando outras chegadas em ambos os pisos.", flush=True)
                continue
            if records and remaining == 0 and args.retrocessos > 0:
                raise SearchExhausted(
                    f"{error} Limite de {args.retrocessos} retrocessos atingido nesta execução."
                ) from error
            if not records or remaining == 0:
                raise
            rewind(work, journal, data, error, silent=args.silent)
            remaining -= 1
            initial = State.parse(backend.request(f"load {records[-1]['estado']}" if records else "start"))
            backend.keep([initial])
            continue
        snapshot = work / f"entrada-{child.room:03d}.ram"
        backend.request(f"save {child.id} {snapshot.with_suffix('.tmp').name}")
        finish_snapshot(snapshot)
        records.append({
            "sala": initial.room, "seguinte": child.room, "estado": snapshot.name,
            "segundos": seconds, "comandos": commands,
            "passos_acumulados": (records[-1]["passos_acumulados"] if records else 0) + len(commands),
            "entrada": arrival(child),
        })
        if child.room == TOTAL:
            records.append({"sala": TOTAL, "estado": snapshot.name, "segundos": 0.0,
                            "comandos": [], "chegada_caveira": True})
        save_json(journal, data)
        atomic_write(work / "demo.bin", demo_data(records))
        (work / "busca.json").unlink(missing_ok=True)
        for partial in work.glob(f"busca-{initial.room:03d}-*.ram"):
            partial.unlink()
        backend.keep([child])
        initial = child
        progress(records, silent=args.silent)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ghidra", type=Path, required=True, help="diretório da instalação do Ghidra")
    java_home = os.environ.get("JAVA_HOME")
    default_java = str(Path(java_home) / "bin/java") if java_home else "java"
    parser.add_argument("--java", default=default_java, help="executável do JDK")
    parser.add_argument("--modulos", type=Path, required=True, help="diretório exportado por gerar_teste_kid")
    parser.add_argument("--saida", type=Path, default=Path("rota-coco"))
    parser.add_argument("--largura", type=int, default=8, help="candidatos por passo")
    parser.add_argument("--workers", type=int, default=1, help="emuladores do Ghidra em paralelo")
    parser.add_argument("--passos", type=int, default=180, help="limite de passos por sala")
    parser.add_argument("--retrocessos", type=int, default=8,
                        help="limite de salas a voltar nesta execução (0 desativa)")
    parser.add_argument("--ate", type=int, default=TOTAL, help="quantas salas processar")
    parser.add_argument("--reiniciar-sala", action="store_true", help="refazer a busca em andamento")
    parser.add_argument("--silent", action="store_true", help="oculta o progresso e mantém as mensagens de erro")
    args = parser.parse_args()
    if min(args.largura, args.passos, args.workers) < 1 or not 1 <= args.ate <= TOTAL:
        parser.error("Largura, passos e workers devem ser positivos. Use --ate entre 1 e 313.")
    if args.retrocessos < 0:
        parser.error("Use --retrocessos com um valor a partir de zero.")
    root, modules, work = args.ghidra.resolve(), args.modulos.resolve(), args.saida.resolve()
    if not (root / "Ghidra/Framework/Utility/lib/Utility.jar").is_file() or not all(
        (modules / name).is_file() for name in ("kid.bin", "musica.bin")
    ):
        parser.error("Verifique a instalação do Ghidra e os módulos kid.bin e musica.bin.")
    work.mkdir(parents=True, exist_ok=True)
    try:
        with TemporaryDirectory(prefix="ghidra-rota-") as project, (work / "ghidra.log").open("a") as log:
            backend = Ghidra(root, args.java, modules, work, log, project, args.workers)
            try:
                run(backend, work, modules, args)
            finally:
                backend.close()
    except KeyboardInterrupt:
        print("\nBusca interrompida. Os checkpoints em disco podem ser retomados.", file=sys.stderr)
        return 130
    except (RuntimeError, OSError, ValueError) as error:
        print(f"\n{error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
