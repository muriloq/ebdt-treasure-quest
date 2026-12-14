"""Gera a reprodução da demonstração original em SG24 para CoCo 1/2."""

import argparse
from collections import Counter, defaultdict, deque
from dataclasses import dataclass
import gzip
from pathlib import Path
import shutil
import struct
import subprocess
from tempfile import TemporaryDirectory
from unicodedata import normalize

from CoCo.ceu_sg24 import room_sky_rows
from CoCo.demo.gerar_demo import LEADER, byte_lines, cas_block, make_cassette as make_machine_cassette
from CoCo.gerar_coloridos import PALETTE
from CoCo.gerar_criaturas_sg24 import creature_eye_sides, death_rows, sprite_rows, treasure_rows
from CoCo.gerar_pngs import (
    BLANK, BLUE, BROWN_SCANLINE_COLORS, BUFF, CYAN, GREEN, ORANGE, RED, TEXT_HEIGHT, YELLOW,
    carapeba_sg24_cell, colored_sg24_cell, encode_sg24_rgb, encode_text, sg24_footer, zx81_scanlines,
)
from CoCo.port.efeitos_sg24 import burst_pcm, demo_events, effect_frames
from CoCo.port.arte_demo import aranha_parte_rows, jacare_rows
from CoCo.port.midi_sg24 import score_data
from CoCo.port.apresentacao import accelerate_intro, intro_data, intro_images, visible_frames
from docs.catalogo.gerar_catalogo_telas import FONT, HEIGHT, RECORD_SIZE, ROOM_BASE, STRIDE, WIDTH, Preview, Room
from docs.gerar_atlas import (
    TREASURE_NAMES, blinking_wall_frames, carapeba_frames, creature_frames, lake_crocodile_frames,
    protagonist_frames, read, read_frame, treasure_frames,
)


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PAGE_SIZE = 24 * STRIDE + 1
TRACE_RECORD = struct.Struct(f">BH{PAGE_SIZE}s{PAGE_SIZE}H")
VIDEO_SIZE = 192 * WIDTH
TILE_SIZE = 8
DURATIONS = (6, 4, 8, 48, 144)
PATCH_SIZE = 0x400
LOAD = 0x4000
BASIC_GUARD = 0x7C00
LOADER_SIZE = 24
INTRO_LOAD = 0x0400
INTRO_LIMIT = 0x2000
INTRO_WINDOW = 1024
INTRO_STAGING = 0x9000
STARTUP_VIDEO = 0x3E00
FLOOR_ROW = 13
LIFT_COLUMN = 14
LIFT_GLYPHS = (0x94, 0x96)


@dataclass(frozen=True)
class Capture:
    kind: int
    room: int
    screen: bytes
    tags: tuple[int, ...]


def trace_frames(data):
    for kind, room, screen, *tags in TRACE_RECORD.iter_unpack(data):
        if screen[::STRIDE] != b"\x76" * 25:
            raise ValueError(f"Separador de vídeo inválido na tela {room}")
        yield Capture(kind, room, screen, tuple(tags))


def cells_of(frame, rows, *, downwards=False):
    """Liga cada endereço fonte do Z80 a uma coluna SG24 de oito bytes."""
    width, height = frame.dimensions
    start = frame.address if downwards else frame.address + 2
    for y in range(height):
        source_y = y if downwards else height - 1 - y
        for x in range(width):
            tile = bytes(row[x] for row in rows[y * 8:y * 8 + 8])
            yield start + source_y * width + x, tile


def sprite_tiles(snapshot, water, *, rounded):
    tiles = {}
    for kind, frames in enumerate(creature_frames(snapshot), 1):
        eyes = creature_eye_sides(snapshot, kind, frames)
        for frame in frames:
            tiles.update(cells_of(frame, sprite_rows(kind, frame, eye_right=eyes.get(frame.address),
                                                     rounded=rounded)))
    for direction in ("direita", "esquerda"):
        poses, deaths = protagonist_frames(snapshot, direction)
        for i, frame in enumerate(poses):
            rows = sprite_rows(0, frame, hand_column=(2 if direction == "direita" else 0) if i == 3 else None,
                               eye_right=direction == "esquerda", rounded=rounded)
            if i < 3:
                # Cabeça e tronco usam outra tabela em todas as três poses de caminhada.
                height = frame.dimensions[1]
                for address, tile in cells_of(frame, rows, downwards=True):
                    offset = address - frame.address
                    source = (frame.address - (i + 1) * 6 + offset) if offset < 6 else address - 6
                    tiles[source] = tile
            else:
                tiles.update(cells_of(frame, rows, downwards=True))
        for index, frame in enumerate(deaths):
            tiles.update(cells_of(frame, death_rows(frame, last_frame=index == 3)))

    for frame in lake_crocodile_frames(snapshot):
        tiles.update(cells_of(frame, jacare_rows(frame, rounded=rounded)))
    for frame in blinking_wall_frames(snapshot):
        tiles.update(cells_of(frame, sprite_rows("parede-piscante", frame)))
    for frame in carapeba_frames(snapshot):
        rows = tuple(bytes(carapeba_sg24_cell(left, right, frame.rows[y // 8][x], y % 8, water)
                           for x, ((left, _), (right, _)) in enumerate(zip(line[::2], line[1::2])))
                     for y, line in enumerate(zx81_scanlines(frame.rows)))
        tiles.update(cells_of(frame, rows))
    for address in (0x5F02, 0x5F12, 0x5F22):
        frame = read_frame(snapshot, address, max_dimension=8)
        tiles.update(cells_of(frame, aranha_parte_rows(frame, rounded=rounded)))
    return tiles


class Scenery(Preview):
    """Obtém as regiões fixas com a classificação de terreno do catálogo."""

    def numbered_creature(self, offset, kind):
        pass

    def lake_crocodile(self, offset):
        pass

    def spider(self, offset, length):
        pass

    def rope(self):
        pass

    def treasure(self, offset, kind):
        pass


def glyph(code, color):
    if code & 0x7F not in FONT:
        return bytes((BLANK,)) * 8
    return bytes(colored_sg24_cell(left, right, color[y % len(color)])
                 for y, ((left, _), (right, _)) in enumerate(zx81_scanlines((bytes((code,)),))))


def text_glyph(code):
    value = code & 0x7F
    if 0x1C <= value <= 0x25:
        return ord("0") + value - 0x1C
    if 0x26 <= value <= 0x3F:
        return 1 + value - 0x26
    signs = {0x0F: "?", 0x18: "/", 0x1B: "."}
    return ord(signs.get(value, " ")) | (0x40 if code & 0x80 else 0)


def instructions(snapshot, *, musica=False, rounded=True, jogavel=False, draw_treasures=True):
    """Compõe as duas páginas SG24 com os comandos e os valores do ZX81."""
    expanded = bytearray()
    for code in read(snapshot, 0x46DF, 0x48D4 - 0x46DF):
        if code == 0xFF:
            break
        if code < 0x30:
            expanded.extend(expanded[-1:] * code)
        else:
            expanded.append(code - 0x32)
    if len(expanded) != 24 * WIDTH:
        raise ValueError("A tabela de instruções do ZX81 está incompleta.")

    def words(row, left=0, right=WIDTH):
        cells = expanded[row * WIDTH + left:row * WIDTH + right]
        return "".join(chr(value + 64 if value < 32 else value)
                       for value in map(text_glyph, cells)).strip()

    treasures = []
    for kind, frame in enumerate(treasure_frames(snapshot), 1):
        index = kind - 1
        y = (9, 13, 17, 21)[index // 2]
        x = 16 * (index % 2)
        points = "".join(char for char in words(y, x, x + 16) if char.isdigit())
        name = normalize("NFKD", TREASURE_NAMES[kind]).encode("ascii", "ignore").decode("ascii").upper()
        treasures.append((name, f"{points} PTS", treasure_rows(frame, kind, rounded=rounded)))

    def page(captions, highlighted, first_row, entries, *, last_caption=""):
        text = [bytes((BLANK,)) * WIDTH for _ in range(16)]
        for y, caption in captions.items():
            text[y] = encode_text(caption.center(WIDTH), inverse=y in highlighted)
        first_rows = range(first_row, first_row + 4 * len(entries), 4)
        for index, (y, (name, value, _)) in enumerate(zip(first_rows, entries)):
            closing = last_caption and index == len(entries) - 1
            start = y if closing else y + 1
            labels = (name, value, last_caption) if closing else (name, value)
            for row, label in enumerate(labels, start):
                text[row] = bytes((BLANK,)) * 6 + encode_text(label.ljust(WIDTH - 6))
        lines = [bytearray(line) for line in text for _ in range(TEXT_HEIGHT)]
        separator = bytes((colored_sg24_cell(4, 4, BUFF),)) * WIDTH
        for index, (row, (_, _, picture)) in enumerate(zip(first_rows, entries)):
            first_line = row * TEXT_HEIGHT
            if draw_treasures:
                for y, scanline in enumerate(picture, first_line):
                    lines[y][1:4] = scanline
            if index < len(entries) - 1:
                lines[first_line + len(picture) + TEXT_HEIGHT // 2] = separator
        return b"".join(lines)

    if jogavel:
        return (
            page({0: "EM BUSCA DOS TESOUROS", 1: "ESQ/DIR: ANDAR",
                  2: "BAIXO: SOLTAR CORDA", 14: "ESPACO/BOTAO/SHIFT: PULAR",
                  15: "D: DEMO".ljust(28)}, (0, 15), 3, treasures[:3]),
            page({}, (), 0, treasures[3:], last_caption="I NO FIM: INSTRUCOES"),
        )
    return (
        page({0: "EM BUSCA DOS TESOUROS", 1: "JOYSTICK OU TECLADO", 2: words(5),
              14: "PARA PEGAR, VA ATE O TESOURO", 15: "MAIS TESOUROS A SEGUIR"},
             (0, 2, 15), 3, treasures[:3]),
        page({}, (), 0, treasures[3:],
             last_caption="DEMO APOS A MUSICA" if musica else "A DEMO VAI COMECAR"),
    )


def pack_instructions(page):
    """Um byte por coluna de altura 12, ou zero e as linhas do gráfico."""
    stream = bytearray()
    for offset in range(0, VIDEO_SIZE, TEXT_HEIGHT * WIDTH):
        for x in range(WIDTH):
            column = page[offset + x:offset + x + TEXT_HEIGHT * WIDTH:WIDTH]
            if column[0] and column == column[:1] * TEXT_HEIGHT:
                stream.append(column[0])
            else:
                stream.append(0)
                stream.extend(column)
    return bytes(stream)


def creditos_coco():
    linhas = (
        "CREDITOS",
        "",
        "AUTOR E DESIGN ORIGINAL",
        "TADEU CURINGA DA SILVA",
        "",
        "VERSAO TANDY COLOR COMPUTER",
        "MURILO SARAIVA DE QUEIROZ",
        "",
        "MUSICA",
        "PEDRO PIMENTA",
        "ARTE DE ABERTURA",
        "BITNAMIC",
        "WOBBLEMODE DA ABERTURA",
        "SIMON JONASSEN",
        "& JOHN CHRISTOPHER",
        "  D: DEMO".ljust(WIDTH),
    )
    return b"".join(encode_text(linha.center(WIDTH), inverse=num == 0)
                    for num, linha in enumerate(linhas))


class Colorizer:
    def __init__(self, snapshot, *, rounded):
        self.snapshot = snapshot
        self.scenery = Scenery(snapshot, {})
        self.sprites = {water: sprite_tiles(snapshot, water, rounded=rounded) for water in (CYAN, BLUE)}
        self.glyphs = {}
        self.treasures = {}
        for kind, frame in enumerate(treasure_frames(snapshot), 1):
            rows = treasure_rows(frame, kind, rounded=rounded)
            for dy in range(3):
                for dx in range(3):
                    self.treasures[frame.address + 2 + dy * 3 + dx] = (dy, dx, rows)
        self.room_number = -1

    def tile(self, code, palette):
        key = (code, palette)
        if key not in self.glyphs:
            self.glyphs[key] = glyph(code, palette)
        return self.glyphs[key]

    def render(self, frame):
        if frame.room != self.room_number:
            record = read(self.snapshot, ROOM_BASE + frame.room * RECORD_SIZE, RECORD_SIZE)
            self.scenery.draw(Room(frame.room, record))
            self.room_number = frame.room
            self.has_lift = bool(record[5] & 0x20)
            self.water = BLUE if record[3] & 0x40 else CYAN
            overhead = record[4]
            self.sky = tuple(room_sky_rows(self.snapshot, overhead))
            self.sky_step = (1 if overhead & 0x40 else -1) if overhead & 0x80 else 0
            self.sky_phase = 0
        result = [bytearray((BLANK,)) * WIDTH for _ in range(192)]
        treasure_columns = {}
        ending_lines = {}
        for y in range(HEIGHT):
            for x in range(WIDTH):
                offset = y * STRIDE + x + 1
                code, tag = frame.screen[offset], frame.tags[offset]
                role = self.scenery.roles[y][x]
                if tag in self.treasures:
                    dy, dx, rows = self.treasures[tag]
                    bottom = (y + dy + 1) * 8 // 12 * 12
                    treasure_columns[(x, bottom)] = bytes(row[dx] for row in rows)
                if tag == 0xFFFC:
                    ending_lines.setdefault(y, {})[x] = text_glyph(code)
                colors = self.sprites[self.water].get(tag)
                if tag in self.treasures or tag == 0xFFFC:
                    colors = bytes((BLANK,)) * 8
                if colors is None:
                    if tag == 0xFFFF:
                        palette = (BUFF,)
                    elif tag == 0xFFFE:
                        palette = (ORANGE,)
                    elif tag == 0xFFFD:
                        palette = (BUFF,)
                    elif role == "nuvens" and y < 5 and tag == 0:
                        colors = bytes(self.sky[y * 8 + line][(x - self.sky_phase) % WIDTH] for line in range(8))
                    elif role in ("chao", "borda_chao"):
                        palette = (GREEN if code == 0x88 else CYAN,)
                    elif role in ("agua", "ondas", "carapeba"):
                        palette = (self.water,)
                    elif role == "parede":
                        palette = BROWN_SCANLINE_COLORS
                    elif role == "elevador" or code in (0x94, 0x96):
                        palette = (YELLOW,)
                    elif role == "esmagadora":
                        palette = (RED,)
                    elif y in (13, 14) and code in (0x80, 0x88):
                        palette = (GREEN if code == 0x88 else CYAN,)
                    else:
                        palette = (PALETTE.get(role, GREEN),)
                    if colors is None:
                        colors = self.tile(code, palette)
                for line, value in enumerate(colors, y * 8):
                    result[line][x] = value

        for (x, bottom), column in treasure_columns.items():
            for y, value in enumerate(column, bottom - len(column)):
                tag = frame.tags[(y // 8) * STRIDE + x + 1]
                if 0 <= y < HEIGHT * 8 and (tag in self.treasures or tag == 0):
                    result[y][x] = value

        if frame.kind in (3, 4):
            ending_lines = {y: cells for y, cells in ending_lines.items() if y == 16}
            if frame.kind == 4:
                message = encode_text("I PARA INSTRUCOES OU AGUARDE".center(WIDTH))
                ending_lines[18] = dict(enumerate(message))
        for char_y, cells in ending_lines.items():
            # O texto interno do 6847 ocupa uma célula real de 12 linhas.
            text_y = ((char_y * 8 + 6) // 12) * 12
            for y in range(text_y, min(text_y + 12, 176)):
                for x, code in cells.items():
                    result[y][x] = code

        score = bytearray(text_glyph(code & 0x7F) for code in frame.screen[23 * STRIDE + 1:24 * STRIDE])
        score[20:23] = encode_text(f"{frame.room:03}")
        result[176:] = sg24_footer(176, bytes(score))
        if frame.kind == 0:
            self.sky_phase = (self.sky_phase + self.sky_step) % WIDTH
        return b"".join(result)


def hole_width(frame):
    offset = FLOOR_ROW * STRIDE + 1
    return frame.screen[offset:offset + WIDTH].count(0)


def smooth_hole(frame, picture, following):
    # A abertura é simétrica. Cada meio passo usa o bloco de 4 × 1 do SG24.
    start, end = hole_width(frame), hole_width(following)
    direction = 1 if start < end else -1
    for width in range(start, end, direction)[1:]:
        left, right = WIDTH - width, WIDTH + width
        step = bytearray(picture)
        for x in range(WIDTH):
            color = colored_sg24_cell(0 if left <= 2 * x < right else 4,
                                      0 if left <= 2 * x + 1 < right else 4, GREEN)
            for y in range(FLOOR_ROW * 8, (FLOOR_ROW + 2) * 8):
                step[y * WIDTH + x] = color
        yield bytes(step)


def lift_layers(frame, picture):
    """Separa o Kid e o elevador para movê-los juntos."""
    background = bytearray(picture)
    rider = {}
    top = next(y * 8 for y in range(FLOOR_ROW, 23)
               if frame.screen[y * STRIDE + LIFT_COLUMN + 1] in LIFT_GLYPHS)
    for y in range(HEIGHT):
        for x in range(WIDTH):
            offset = y * STRIDE + x + 1
            if 0x4D93 <= frame.tags[offset] <= 0x4DDA:
                for line in range(y * 8, (y + 1) * 8):
                    address = line * WIDTH + x
                    if picture[address] != BLANK:
                        rider[address] = picture[address]
                    background[address] = BLANK
    for y in range(top, HEIGHT * 8):
        if y < top + 8:
            start = y * WIDTH + LIFT_COLUMN
            background[start:start + 3] = bytes((BLANK,)) * 3
        elif frame.screen[(y // 8) * STRIDE + LIFT_COLUMN + 2] == 0x83:
            background[y * WIDTH + LIFT_COLUMN + 1] = BLANK
    return bytes(background), top, rider


def draw_lift(background, top, rider, travel=0):
    picture = bytearray(background)
    deck = colored_sg24_cell(4, 4, YELLOW)
    shaft = (colored_sg24_cell(4, 4, YELLOW), colored_sg24_cell(4, 4, ORANGE))
    lip = VIDEO_SIZE // WIDTH - TEXT_HEIGHT
    for y in range(top, min(top + 8, lip)):
        start = y * WIDTH + LIFT_COLUMN
        picture[start:start + 3] = bytes((deck,)) * 3
    for y in range(top + 8, HEIGHT * 8):
        picture[y * WIDTH + LIFT_COLUMN + 1] = shaft[y % 2]
    displacement = travel * WIDTH
    for address, code in rider.items():
        destination = address + displacement
        if 0 <= destination < HEIGHT * 8 * WIDTH:
            picture[destination] = code
    return bytes(picture)


def video_frames(frames, snapshot, *, rounded=True):
    colorizer = Colorizer(snapshot, rounded=rounded)
    previous = None
    for index, frame in enumerate(frames):
        picture = colorizer.render(frame)
        lift = lift_layers(frame, picture) if colorizer.has_lift else None
        if lift:
            picture = draw_lift(*lift)
        if previous:
            prior_frame, prior_picture, prior_lift = previous
            intermediates = []
            if prior_frame.room == frame.room == 6:
                intermediates.extend(smooth_hole(prior_frame, prior_picture, frame))
            if prior_lift and lift and prior_frame.room == frame.room:
                displacement = lift[1] - prior_lift[1]
                if abs(displacement) == 8:
                    travel = displacement // 2
                    intermediates.append(draw_lift(lift[0], prior_lift[1] + travel, prior_lift[2], travel))
            interval = DURATIONS[prior_frame.kind]
            steps = len(intermediates) + 1
            for i, screen in enumerate((prior_picture, *intermediates)):
                yield (i + 1) * interval // steps - i * interval // steps, screen, index - 1 if i == 0 else None
        previous = frame, picture, lift
    if previous:
        yield DURATIONS[previous[0].kind], previous[1], len(frames) - 1


def encode_frames(frames, snapshot, *, backbuffer_direto=False):
    tiles = {bytes((BLANK,)) * TILE_SIZE: 0}
    stream = bytearray()
    counts = []
    frequencies = Counter()
    pictures = []
    indexes = []
    for duration, screen, index in video_frames(frames, snapshot, rounded=backbuffer_direto):
        picture = [tiles.setdefault(screen[row + x:row + x + 256:WIDTH], len(tiles))
                   for row in range(0, VIDEO_SIZE, 256) for x in range(WIDTH)]
        pictures.append((duration, picture))
        indexes.append(index)
    limit = 511 if backbuffer_direto else 256
    if len(tiles) > limit:
        raise ValueError(f"O formato de vídeo admite até {limit} mosaicos.")
    blank = [0] * len(pictures[0][1])
    max_patch = 0
    for index, (duration, current) in enumerate(pictures):
        if backbuffer_direto:
            # Cada página reaparece dois quadros depois. Seu delta parte da
            # imagem que ainda está nela, sem reaplicar o mesmo pacote.
            previous = blank if index == 0 else pictures[max(0, index - 2)][1]
        else:
            previous = blank if index == 0 else pictures[index - 1][1]
        changes = [(i, tile) for i, tile in enumerate(current) if tile != previous[i]]
        stream.append(duration)
        patch_start = len(stream)
        last = -1
        for pos, tile in changes:
            delta = pos - last
            if delta >= 255:
                stream.append(255)
                stream.extend(delta.to_bytes(2, "big"))
            else:
                stream.append(delta)
            # $FF seguido por um byte estende o índice para 255–510.
            if backbuffer_direto and tile >= 255:
                stream.append(255)
                tile_byte = tile - 255
            else:
                tile_byte = tile
            stream.append(tile_byte)
            frequencies[tile] += 1
            last = pos
        stream.append(0)
        max_patch = max(max_patch, len(stream) - patch_start)
        counts.append(len(changes))
    if max_patch > PATCH_SIZE:
        raise ValueError(f"Um quadro requer {max_patch} bytes de área temporária.")
    stream.append(0)
    return bytes(stream), tuple(tiles), frequencies, counts, indexes


def compress(raw, window=2048):
    """LZSS com janela de até 2048 bytes e referências de 3 a 34 bytes."""
    size = len(raw)
    positions = defaultdict(deque)
    best_matches = [None] * size
    for i in range(size - 2):
        key = raw[i:i + 3]
        candidates = positions[key]
        while candidates and i - candidates[0] > window:
            candidates.popleft()
        limit = min(size - i, 34)
        longest = 2
        for j in reversed(candidates):
            length = 3
            while length < limit and raw[i + length] == raw[j + length]:
                length += 1
            if length > longest:
                longest = length
                best_matches[i] = (length, i - j)
                if length == limit:
                    break
        candidates.append(i)

    # Planeja os tokens antes de emití-los. Cada grupo de oito paga um byte de controle.
    costs = [[0] * 8 for _ in range(size + 1)]
    moves = [[1] * 8 for _ in range(size)]
    for i in range(size - 1, -1, -1):
        match = best_matches[i]
        for slot in range(8):
            next_slot = (slot + 1) % 8
            cost = 1 + costs[i + 1][next_slot]
            if match:
                for length in range(3, match[0] + 1):
                    score = 2 + costs[i + length][next_slot]
                    if score <= cost:
                        cost = score
                        moves[i][slot] = length
            costs[i][slot] = cost + (slot == 0)

    out = bytearray()
    i = 0
    while i < size:
        marker = len(out)
        out.append(0)
        for bit in range(8):
            if i == size:
                break
            length = moves[i][bit]
            if length == 1:
                out.append(raw[i])
            else:
                out[marker] |= 1 << bit
                distance = best_matches[i][1]
                token = ((length - 3) << 11) | (-distance & 0x7FF)
                out.extend(token.to_bytes(2, "big"))
            i += length
    return bytes(out)


def read_independent_frame(path):
    data = path.read_bytes()
    if path.suffix.lower() != ".png":
        return data
    if len(data) < 33 or data[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR":
        raise ValueError(f"{path}: cabeçalho PNG inválido.")
    width, height = struct.unpack_from(">II", data, 16)
    scale, remainder = divmod(width, 256)
    if not scale or remainder or height != 192 * scale:
        raise ValueError(f"{path}: use 256 × 192 pixels ou uma ampliação inteira.")
    gm = shutil.which("gm")
    if not gm:
        raise ValueError("Instale o GraphicsMagick (gm) para importar PNG.")
    converted = subprocess.run(
        [gm, "convert", "PNG:-", "-background", "black", "-flatten",
         "-sample", "256x192!", "-depth", "8", "RGB:-"],
        input=data, capture_output=True, check=False,
    )
    if converted.returncode:
        error = converted.stderr.decode(errors="replace").strip()
        raise ValueError(f"{path}: {error or 'não foi possível ler o PNG.'}")
    try:
        return encode_sg24_rgb(converted.stdout)
    except ValueError as error:
        raise ValueError(f"{path}: {error}") from error


def pack_independent_frames(frames, *, max_size=None):
    """Empacota páginas SG24 inteiras com um fluxo LZSS novo por página."""
    payloads = []
    size = 10  # Assinatura, contagem e offset final.
    for number, frame in enumerate(frames, 1):
        if len(frame) != VIDEO_SIZE:
            raise ValueError(f"Quadro {number}: esperados {VIDEO_SIZE} bytes, recebidos {len(frame)}.")
        packed = compress(frame)
        size += 4 + len(packed)
        if max_size is not None and size > max_size:
            raise ValueError(
                f"Com {number} quadros, só os dados já ocupam {size} bytes. "
                f"O visualizador e os dados têm {max_size} bytes de RAM disponíveis juntos. "
                "Divida os quadros em fitas menores."
            )
        payloads.append(packed)
    count = len(payloads)
    if not 1 <= count <= 0xFFFF:
        raise ValueError("O pacote deve conter de 1 a 65.535 quadros.")

    header = bytearray(struct.pack(">4sH", b"SG24", count))
    offset = len(header) + 4 * (count + 1)
    header.extend(struct.pack(">I", offset))
    for payload in payloads:
        offset += len(payload)
        header.extend(struct.pack(">I", offset))
    return b"".join((header, *payloads))


def build_frame_viewer(assembler, package):
    if len(package) > BASIC_GUARD - LOAD:
        raise ValueError("Os dados excedem o espaço em RAM do visualizador. Use menos quadros por fita.")
    with TemporaryDirectory(prefix="ebdt-visualizador-") as temp:
        build = Path(temp)
        (build / "port_dados.inc").write_text("\n".join(byte_lines(package)) + "\n", encoding="ascii")
        binary = build / "visualizar_salas.bin"
        subprocess.run([assembler, "--6809", "--format=raw", "--define=QUADROS_SG24=1",
                        f"--includedir={HERE}", f"--includedir={build}", f"--output={binary}",
                        str(HERE / "visualizar_salas.asm")], cwd=build, check=True)
        program = binary.read_bytes()
    if LOAD + len(program) > BASIC_GUARD:
        raise ValueError("O pacote e o visualizador não cabem juntos na fita. Use menos quadros por fita.")
    return make_machine_cassette(program)


def source_data(tiles, frequencies, packed, intro, *, musica=False):
    solid = {index for index, tile in enumerate(tiles) if tile == tile[:1] * TILE_SIZE}
    # A carga musical usa parte da RAM baixa para transportar os efeitos.
    compiled = {index for index, _ in frequencies.most_common(12 if musica else 24)} - solid
    source = ["vetores_mosaicos:"]
    for start in range(0, len(tiles), 8):
        end = min(start + 8, len(tiles))
        source.append("    fdb " + ",".join(f"mosaico_{i:03}" for i in range(start, end)))
    for i, tile in enumerate(tiles):
        if i not in compiled:
            continue
        source.append(f"mosaico_{i:03}:")
        # Cada valor imediato serve para todas as linhas em que ocorre.
        for value in dict.fromkeys(tile):
            source.append(f"    lda #${value:02X}")
            for y, pixel in enumerate(tile):
                if value == pixel:
                    offset = str(y * WIDTH) if y else ""
                    source.append(f"    sta {offset},x")
        source.append("    rts")
    source.append("dados_mosaicos:")
    for i in sorted(solid):
        source.append(f"mosaico_{i:03}:")
        source.extend(byte_lines(tiles[i][:1]))
    source.append("dados_mosaicos_pares:")
    full_tiles = []
    for i, tile in enumerate(tiles):
        if i in compiled or i in solid:
            continue
        if tile[::2] == tile[1::2]:
            source.append(f"mosaico_{i:03}:")
            source.extend(byte_lines(tile[::2]))
        else:
            full_tiles.append((i, tile))
    source.append("dados_mosaicos_linhas:")
    for i, tile in full_tiles:
        source.append(f"mosaico_{i:03}:")
        source.extend(byte_lines(tile))
    source.append("dados_compactados:")
    source.extend(byte_lines(packed))
    for i, page in enumerate(intro, 1):
        source.append(f"dados_instrucoes_{i}:")
        source.extend(byte_lines(page))
    return "\n".join(source) + "\n"


def exportar_modulo(binary, output):
    symbols = binary.with_suffix(".sym")
    if not symbols.is_file():
        symbols = binary.with_suffix(".bin.map")
    shutil.copyfile(symbols, output / binary.with_suffix(".sym").name)
    shutil.copyfile(binary, output / binary.name)


def build_music(assembler, build, events, *, audio_base=0x8000, flags=(), kid_pages=(),
                kid_demo=b"", kid_rope=b"", kid_enemies=(), modules=None, compressor=None,
                kid_replay=b""):
    midi = ROOT / "music" / "Em_Busca_dos_Tesouros_2019.mid"
    voices, frames = score_data(midi.read_bytes(), percussion_pcm="--define=KID_MUSICA_PCM=1" in flags)
    sound = build / "som"
    sound.mkdir()
    source = [
        "tabela_vozes:",
        "    fdb fase_a_instr+1,passo_a_instr+1,voz_dados_0",
        "    fdb fase_b_instr+1,passo_b_instr+1,voz_dados_1",
        "    fdb fase_c_instr+1,passo_c_instr+1,voz_dados_2",
        "    fdb fase_percussao,perc_mask,voz_dados_3",
    ]
    if kid_enemies or "--define=KID_MUSICA_DINAMICA=1" in flags or "--define=KID_MUSICA_PCM=1" in flags:
        pitches = dict.fromkeys(voice[i+1:i+3] for voice in voices for i in range(0, len(voice)-1, 3))
        if len(pitches) > 256:
            raise ValueError("O dicionário da partitura passou de 256 alturas.")
        pitch_index = {pitch: index for index, pitch in enumerate(pitches)}
        source += ["tabela_alturas:", *byte_lines(b"".join(pitches))]
        voices = [
            bytes(value for i in range(0, len(voice)-1, 3)
                  for value in (voice[i], pitch_index[voice[i+1:i+3]])) + b"\0"
            for voice in voices
        ]
    if "--define=KID_MUSICA_COMANDOS=1" in flags:
        from CoCo.port.score_pairs import encode_voices
        table, voices = encode_voices(voices)
        source += ["tabela_comandos_musicais:", *byte_lines(table)]
    for number, voice in enumerate(voices):
        source.append(f"voz_dados_{number}:")
        source.extend(byte_lines(voice))
    if "--define=KID_MUSICA_DINAMICA=1" in flags:
        from CoCo.port.musica_avaliacao import volume_data
        source += ["som_dinamica_dados:", *byte_lines(volume_data())]
    if "--define=KID_MUSICA_PCM=1" in flags:
        from CoCo.port.musica_avaliacao import percussion_samples
        source += ["som_pcm_tabelas:", " fdb som_pcm_silencio+128,som_pcm_fechado+128,som_pcm_aberto+128"]
        for name, samples in percussion_samples().items():
            source += [f"som_pcm_{name}:", *byte_lines(samples)]
    if "--define=KID_MUSICA_TRIANGULAR=1" in flags:
        from CoCo.port.musica_avaliacao import waveform_tables
        for name, samples in waveform_tables().items():
            source += [f"som_onda_{name}:", *byte_lines(samples)]
    if "--define=KID_MUSICA_ANIMADA=1" in flags:
        from CoCo.port.final_animation import assembly_data
        source += assembly_data(byte_lines)
    effects = []
    if events is not None:
        snapshot = (ROOT / "golden" / "ebdt2019.p").read_bytes()
        source.append("tabela_efeitos:")
        effects = list(effect_frames(snapshot))
        for number in range(1, len(effects) + 1):
            source.append(f"    fdb efeito_{number},efeito_{number}_fim")
        for number, effect in enumerate(effects, 1):
            source.append(f"efeito_{number}:")
            bits = 4 if "--define=KID_AUDIO_4BIT=1" in flags else 3
            source.extend(byte_lines(burst_pcm(effect, bits=bits)))
            source.append(f"efeito_{number}_fim:")
        source += ["efeitos_da_demo:", *byte_lines(events or b"\0\0")]
    for number, page in enumerate(kid_pages, 1):
        page = compress(pack_instructions(page), INTRO_WINDOW)
        source += [f"kid_menu_dados_{number}:", *byte_lines(page)]
    if kid_pages:
        source += ["kid_menu_dados_creditos:", *byte_lines(creditos_coco())]
        for number, (first, rows) in enumerate(((1, (3, 7, 11)), (4, (0, 4, 8, 12))), 1):
            source.extend((f"kid_menu_tesouros_{number}:", f"    fcb {first},{len(rows)}",
                           "    fdb " + ",".join(str(row * 12 * WIDTH + 1) for row in rows)))
    if kid_demo:
        from CoCo.port.ppm import encode, decode
        old = bytes(key for key, duration in zip(kid_demo[::2], kid_demo[1::2])
                    for _ in range(duration))
        old_packed, new_packed = encode(old), encode(kid_replay)
        assert decode(old_packed) == old and decode(new_packed) == kid_replay
        source += ["kid_demo_dados:", *byte_lines(old_packed), "kid_demo_dados_fim:",
                   "kid_replay_dados:", *byte_lines(new_packed), "kid_replay_dados_fim:"]
    if kid_rope:
        source += ["kid_corda_zx_pontas:", *byte_lines(kid_rope)]
        curve = bytes(round(255 * (y / 64)**2) for y in range(1, 65))
        source += ["kid_corda_zx_curva:", *byte_lines(curve)]
    source.extend(kid_enemies)
    (sound / "port_dados.inc").write_text("\n".join(source) + "\n", encoding="ascii")
    assembly = HERE / "musica.asm"
    if audio_base != 0x8000:
        assembly = sound / "musica.asm"
        (sound / "efeitos.asm").write_bytes((HERE / "efeitos.asm").read_bytes())
        assembly.write_text((HERE / "musica.asm").read_text(encoding="utf-8").replace(
            "org $8000", f"org ${audio_base:04X}"), encoding="utf-8")
    binary = sound / "musica.bin"
    symbols = (f"--symbol-dump={binary.with_suffix('.sym')}",) if modules else ()
    subprocess.run([assembler, "--6809", "--format=raw", f"--output={binary}",
                    f"--includedir={sound}", *symbols, *flags, str(assembly)], cwd=sound, check=True)
    raw = binary.read_bytes()
    if not raw or audio_base + len(raw) > 0xFEF7:
        raise ValueError(f"O módulo de música usa {len(raw)} bytes e precisa caber em ${audio_base:04X}–$FEF6.")
    packed = compressor(raw) if compressor else compress(raw, INTRO_WINDOW)
    if modules:
        exportar_modulo(binary, modules)
    print(f"Áudio: {frames} passos de música e {len(effects)} efeitos, "
          f"{len(raw)} bytes em RAM e {len(packed)} na fita")
    return packed, len(raw)


def tape_copy(source_end, target_end, target_start):
    """Copie um bloco de trás para frente, inclusive se houver sobreposição."""
    return b"".join((
        b"\x8e" + source_end.to_bytes(2, "big"),    # LDX #fim da origem
        b"\xce" + target_end.to_bytes(2, "big"),    # LDU #fim do destino
        b"\xa6\x82\xa7\xc2",                       # LDA ,-X / STA ,-U
        b"\x11\x83" + target_start.to_bytes(2, "big"),  # CMPU #início do destino
        b"\x26\xf6",                               # BNE para LDA ,-X
    ))


def tape_loader(end, metadata_source, audio_move, *, all_ram=b""):
    # O BASIC usa o topo da RAM durante CLOADM e EXEC. Masque as
    # interrupções e relocalize o programa e o áudio sem usar a pilha.
    return b"".join((
        b"\x1a\x50",                               # ORCC #$50
        all_ram,
        tape_copy(BASIC_GUARD, end, LOAD),
        audio_move,
        b"\x8e" + metadata_source.to_bytes(2, "big"),  # LDX #metadados da abertura
        b"\x7e" + LOAD.to_bytes(2, "big"),         # JMP $4000
    ))


def tape_file(filename, start, image, *, basic=False):
    address = start.to_bytes(2, "big")
    file_type = 0 if basic else 2
    header = filename + bytes((file_type, 0, 0)) + address * 2
    blocks = (cas_block(1, image[i:i + 255]) for i in range(0, len(image), 255))
    return LEADER + cas_block(0, header) + LEADER + b"".join(blocks) + cas_block(0xFF, b"")


def tape_basic_launcher(first, second):
    # A ROM religa os ponteiros das linhas ao carregar o BASIC tokenizado.
    cloadm = b"\x97M"
    execute = b"\xA2"
    lines = (cloadm + b'"' + first.rstrip() + b'"', execute,
             cloadm + b'"' + second.rstrip() + b'"', execute)
    address = 0x0601
    image = bytearray()
    for number, line in enumerate(lines, 1):
        address += len(line) + 5
        image.extend(struct.pack(">HH", address, number * 10) + line + b"\0")
    return tape_file(b"EBDT    ", 0, bytes(image) + b"\0\0", basic=True)


def make_cassette(program, introduction, music=None, *, backbuffer_direto=False,
                  musica_na_demo=False, sem_efeitos=False, lancador_basic=False):
    if lancador_basic and (not backbuffer_direto or not music):
        raise ValueError("O lançador BASIC requer a edição musical com backbuffer direto.")
    program_limit = 0x8B00 if backbuffer_direto and music else 0x8000
    if not program or LOAD + len(program) > program_limit:
        raise ValueError(f"O programa usa {len(program)} bytes e precisa caber em ${LOAD:04X}–${program_limit - 1:04X}.")
    packed, raw_size = music if music else (b"", 0)
    packed_end = BASIC_GUARD - len(program)
    audio_source = packed_end - len(packed)
    # A janela LZ da abertura e do áudio ocupa $2000–$23FF.
    audio_target = max(audio_source, 0x2400)
    audio_end = audio_target + len(packed)
    audio_move = tape_copy(packed_end, audio_end, audio_target) if audio_target != audio_source else b""
    if lancador_basic:
        # Guarde também o áudio no primeiro arquivo para que o segundo
        # carregamento não sobrescreva o lançador BASIC em $0601/$1E01.
        audio_source = packed_end
        audio_target = 0x2400
        audio_end = audio_target + len(packed)
        audio_move = tape_copy(INTRO_STAGING + 6 + len(introduction) + len(packed),
                               audio_end, audio_target)
    metadata = struct.pack(">HHH", INTRO_LOAD + len(introduction), raw_size, audio_target if music else 0)
    all_ram = b"\xb7\xff\xdf" if backbuffer_direto else b""  # STA $FFDF
    loader_size = LOADER_SIZE + len(audio_move) + len(all_ram)
    prefix = b""
    if backbuffer_direto:
        # O primeiro EXEC guarda os metadados e a abertura acima da ROM.
        # O segundo copia a abertura para $0400 antes de expandir o áudio.
        first_start = 0x3000 if lancador_basic else 0x2400
        intro_image = metadata + introduction
        if lancador_basic:
            intro_image += packed
            packed = b""
        first_loader_size = 28
        if first_start + first_loader_size + len(intro_image) > BASIC_GUARD:
            raise ValueError("A primeira carga invade a pilha ou as cadeias de caracteres do BASIC.")
        first_loader = (
            b"\x34\x53\x1a\x50" + all_ram            # PSHS CC,A,X,U / ORCC #$50
            + tape_copy(first_start + first_loader_size + len(intro_image),
                        INTRO_STAGING + len(intro_image), INTRO_STAGING)
            + b"\xb7\xff\xde\x35\xd3"               # STA $FFDE / PULS CC,A,X,U,PC
        )
        assert len(first_loader) == first_loader_size
        if sem_efeitos:
            intro_name = b"TRILHA1 "
        elif musica_na_demo:
            intro_name = b"EBDTINT "
        else:
            intro_name = b"EBDTFX1 "
        prefix = tape_file(intro_name, first_start, first_loader + intro_image)
        metadata_source = INTRO_STAGING
        payload = b""
    else:
        payload = metadata + introduction
        metadata_source = audio_source - len(payload)
    start = audio_source - len(payload) - loader_size
    if start < 0x0600:
        raise ValueError(f"A fita requer início em ${start:04X}, abaixo da área livre.")
    if audio_end > STARTUP_VIDEO:
        raise ValueError("A carga invade a tela preta da inicialização.")
    loader = tape_loader(LOAD + len(program), metadata_source, audio_move, all_ram=all_ram)
    assert len(loader) == loader_size
    if lancador_basic:
        # O áudio desce para $2400–$3CA3, passando pelo ponto de carga
        # do segundo arquivo. Execute a cópia a partir de $0200.
        loader_ram = 0x0200
        loader_end = start + len(loader)
        bootstrap = (b"\x1a\x50" + tape_copy(loader_end, loader_ram + len(loader), loader_ram)
                     + b"\x7e" + loader_ram.to_bytes(2, "big"))
        start -= len(bootstrap)
        loader = bootstrap + loader
    if sem_efeitos:
        filename = b"TRILHA2 "
    elif backbuffer_direto:
        filename = b"EBDTDIR " if musica_na_demo else b"EBDTFX2 "
    else:
        filename = b"EBDTMUS " if music else b"EBDTDEMO"
    if lancador_basic:
        prefix = tape_basic_launcher(intro_name, filename) + prefix
    return prefix + tape_file(filename, start, loader + payload + packed + program)


def build_introduction(assembler, build, capture, *, backbuffer_direto=False, flags=(), fast_pacing=False):
    frames = list(visible_frames(capture))
    if not frames:
        raise ValueError("A apresentação não tem quadros visíveis.")
    dir_intro = build / "intro"
    dir_intro.mkdir()
    source = []
    optimized = "--define=KID_AUDIO=1" in flags
    if optimized:
        original = (ROOT / "golden" / "ebdt.p").read_bytes()
        poses = [(frame.rows, sprite_rows(0, frame, eye_right=direction == "esquerda"))
                 for direction in ("direita", "esquerda")
                 for frame in protagonist_frames(original, direction)[0][:3]]
        images = [(1, mono, tiles, scene)
                  for _, mono, tiles, scene in intro_images(frames, kid_poses=poses, with_scene=True)]
    else:
        images = [(fields, mono, tiles, None) for fields, mono, tiles in intro_images(frames)]
    if fast_pacing:
        images = list(accelerate_intro(images))
    for monochrome, label, background in ((False, "cor", BLANK), (True, "mono", 0xFF)):
        phase = [(fields, tiles, scene) for fields, mono, tiles, scene in images if mono == monochrome]
        # A ordem dos índices não muda os quadros. Compare ordens estáveis
        # do atlas para que novas cores não excedam a janela da apresentação.
        orders = (lambda tile: tile[::-1],)
        if optimized:
            orders += (lambda tile: tile, lambda tile: tile[2:] + tile[:2],
                       lambda tile: tile[4:] + tile[:4], lambda tile: tile[6:] + tile[:6],
                       lambda tile: tile[::2] + tile[1::2])
        if optimized:
            frequency = Counter(tile for _, tiles, _ in phase for tile in tiles)
            orders += (lambda tile: (frequency[tile], tile),
                       lambda tile: (-frequency[tile], tile),
                       lambda tile: tile[1:] + tile[:1],
                       lambda tile: tile[3:] + tile[:3],
                       lambda tile: tile[5:] + tile[:5],
                       lambda tile: tile[7:] + tile[:7],
                       lambda tile: (sum(tile), tile),
                       lambda tile: (len(set(tile)), tile),
                       lambda tile: (tuple(sorted(tile)), tile),
                       lambda tile: tile[1::2] + tile[::2],
                       lambda tile: tile[::-2] + tile[-2::-2],
                       lambda tile: (-frequency[tile], tile[::-1]))
        layouts = []
        for order in orders:
            for fixed_order in (None, order) if optimized else (None,):
                candidate = intro_data(((fields, tiles) for fields, tiles, _ in phase),
                                       background, buffer_frames=optimized,
                                       scenes=(scene for _, _, scene in phase),
                                       atlas_key=order, fixed_key=fixed_order)
                stream, atlas, fixed = candidate
                used = len(atlas.rstrip(bytes((background,))))
                atlas_bytes = atlas[:((used + 7) // 8) * 8] if optimized else atlas
                planes = b"".join(atlas_bytes[offset::8] for offset in range(8))
                cost = len(compress(planes, INTRO_WINDOW)) + len(compress(stream, INTRO_WINDOW))
                layouts.append((cost, candidate))
        _, (stream, atlas, fixed) = min(layouts, key=lambda item: item[0])
        source.append(f"glifos_{label}:")
        if optimized:
            tiles = tuple(atlas[i:i + 8] for i in range(0, len(atlas), 8))
            count = max((i for i, tile in enumerate(tiles) if tile != tiles[0]), default=0) + 1
            repeated = next((i for i, tile in enumerate(tiles[:count]) if tile[:2] * 4 != tile), count)
            # O caminho rápido endereça os glifos no primeiro banco.
            source.extend(byte_lines(bytes((min(repeated, 128), min(count, 128),
                                           min(max(count - 128, 0), 56), max(count - 184, 0), fixed))))
            atlas = atlas[:8 * count]
        # Agrupe os bytes que ficam na mesma posição de cada mosaico.
        planes = b"".join(atlas[offset::8] for offset in range(8))
        source.extend((*byte_lines(compress(planes, INTRO_WINDOW)),
                       f"dados_{label}:", *byte_lines(compress(stream, INTRO_WINDOW))))
    (dir_intro / "port_dados.inc").write_text("\n".join(source) + "\n", encoding="ascii")
    binary = dir_intro / "apresentacao.bin"
    if backbuffer_direto:
        flags = (*flags, "--define=BACKBUFFER_DIRETO=1")
    subprocess.run([assembler, "--6809", "--format=raw", f"--output={binary}",
                    f"--includedir={dir_intro}", *flags, str(HERE / "apresentacao.asm")],
                   cwd=dir_intro, check=True)
    result = binary.read_bytes()
    if not result or INTRO_LOAD + len(result) > INTRO_LIMIT:
        raise ValueError(f"A apresentação usa {len(result)} bytes e invade a janela do descompressor.")
    print(f"Apresentação: {len(images)} quadros, {sum(fields for fields, *_ in images)} campos e {len(result)} bytes")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lwasm", default="lwasm", help="caminho do montador LWASM")
    parser.add_argument("--captura", type=Path, default=HERE / "demonstracao-zx81.bin.gz")
    parser.add_argument("--apresentacao", type=Path, default=HERE / "apresentacao-zx81.bin.gz")
    parser.add_argument("--efeitos", type=Path, default=HERE / "efeitos-demonstracao.tsv",
                        help="disparos da edição 2019 para a fita musical")
    parser.add_argument("--musica", action="store_true", help="inclui a música de abertura e usa 64 KiB")
    parser.add_argument("--backbuffer-direto", action="store_true",
                        help="experimento 64 KiB: desenha uma vez no backbuffer e troca no VSYNC")
    parser.add_argument("--musica-na-demo", action="store_true",
                        help="toca a trilha durante a demo")
    parser.add_argument("--sem-efeitos", action="store_true",
                        help="toca só a trilha durante a demo")
    parser.add_argument("--lancador-basic", action="store_true",
                        help="inclui um lançador para carregar com CLOAD e RUN")
    parser.add_argument("--quadros-independentes", type=Path, nargs="+", metavar="QUADRO",
                        help="empacota páginas SG24 brutas ou imagens PNG em um binário indexado")
    parser.add_argument("--fita-visualizador", action="store_true",
                        help="monta um .cas navegável a partir dos quadros independentes")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.fita_visualizador and not args.quadros_independentes:
        parser.error("--fita-visualizador requer --quadros-independentes.")
    if args.quadros_independentes:
        if not args.output:
            parser.error("--quadros-independentes requer --output.")
        if any((args.musica, args.backbuffer_direto, args.musica_na_demo,
                args.sem_efeitos, args.lancador_basic)):
            parser.error("--quadros-independentes gera um pacote de dados separado das fitas.")
        if any(path.resolve() == args.output.resolve() for path in args.quadros_independentes):
            parser.error("--output deve ser diferente dos arquivos de entrada.")
        assembler = None
        if args.fita_visualizador:
            if len(args.quadros_independentes) > 255:
                parser.error("O visualizador aceita até 255 quadros por fita.")
            executable = shutil.which(args.lwasm)
            if not executable:
                parser.error("LWASM não encontrado. Use --lwasm para indicar o montador.")
            assembler = str(Path(executable).resolve())
        try:
            package = pack_independent_frames(
                map(read_independent_frame, args.quadros_independentes),
                max_size=BASIC_GUARD - LOAD if assembler else None,
            )
            if assembler:
                package = build_frame_viewer(assembler, package)
            args.output.write_bytes(package)
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            parser.error(str(error))
        print(f"{args.output} — {len(args.quadros_independentes)} quadros, {len(package)} bytes")
        return
    if args.backbuffer_direto and not args.musica:
        parser.error("--backbuffer-direto requer --musica e 64 KiB para acomodar o código experimental.")
    if args.musica_na_demo and not args.backbuffer_direto:
        parser.error("--musica-na-demo requer --musica e --backbuffer-direto.")
    if args.sem_efeitos and not args.musica_na_demo:
        parser.error("--sem-efeitos requer --musica-na-demo.")
    if args.lancador_basic and not args.backbuffer_direto:
        parser.error("--lancador-basic requer --backbuffer-direto.")
    assembler = shutil.which(args.lwasm)
    if not assembler:
        parser.error("LWASM não encontrado. Use --lwasm para indicar o montador.")
    trace = args.captura.read_bytes()
    if args.captura.suffix == ".gz":
        trace = gzip.decompress(trace)
    frames = list(trace_frames(trace))
    snapshot = (ROOT / "golden" / "ebdt.p").read_bytes()

    stream, tiles, frequencies, changes, indexes = encode_frames(
        frames, snapshot, backbuffer_direto=args.backbuffer_direto)
    packed = compress(stream)
    with TemporaryDirectory(prefix="ebdt-port-") as temp:
        build = Path(temp)
        pages = instructions(snapshot, musica=args.musica, rounded=args.backbuffer_direto)
        intro = [compress(pack_instructions(page)) for page in pages]
        (build / "port_dados.inc").write_text(source_data(
            tiles, frequencies, packed, intro, musica=args.musica),
                                           encoding="ascii")
        binary = build / "demonstracao.bin"
        flags = []
        if args.musica:
            flags.append("--define=MUSICA=1")
        if args.backbuffer_direto:
            flags.append("--define=BACKBUFFER_DIRETO=1")
        audio_flags = []
        if args.musica_na_demo:
            audio_flags.append("--define=MUSICA_NA_DEMO=1")
            if args.sem_efeitos:
                audio_flags.append("--define=MUSICA_SEM_EFEITOS=1")
            else:
                audio_flags.append("--define=MISTURAR_EFEITOS=1")
        subprocess.run([assembler, "--6809", "--format=raw", f"--output={binary}",
                        f"--includedir={build}", *flags, *audio_flags, str(HERE / "demonstracao.asm")],
                       cwd=build, check=True)
        program = binary.read_bytes()
        introduction = args.apresentacao.read_bytes()
        if args.apresentacao.suffix == ".gz":
            introduction = gzip.decompress(introduction)
        introduction = build_introduction(assembler, build, introduction,
                                          backbuffer_direto=args.backbuffer_direto)
        music = None
        if args.musica:
            aligned_events = None
            if not args.sem_efeitos:
                events = demo_events(args.efeitos, frames)
                aligned_events = b"".join(events.get(index, b"\0\0") for index in indexes)
            music = build_music(assembler, build, aligned_events,
                                audio_base=0x8B00 if args.backbuffer_direto else 0x8000,
                                flags=audio_flags)
    filename = (
        "demonstracao_backbuffer_direto_so_trilha.cas" if args.sem_efeitos else
        "demonstracao_backbuffer_direto_trilha_e_efeitos.cas" if args.musica_na_demo else
        "demonstracao_backbuffer_direto_com_musica.cas" if args.backbuffer_direto and args.musica else
        "demonstracao_backbuffer_direto.cas" if args.backbuffer_direto else
        "demonstracao_com_musica.cas" if args.musica else "demonstracao.cas")
    if args.lancador_basic:
        filename = filename.removesuffix(".cas") + "_cload_run.cas"
    output = args.output or HERE / filename
    output.write_bytes(make_cassette(program, introduction, music,
                                     backbuffer_direto=args.backbuffer_direto,
                                     musica_na_demo=args.musica_na_demo,
                                     sem_efeitos=args.sem_efeitos,
                                     lancador_basic=args.lancador_basic))
    kinds = Counter(frame.kind for frame in frames)
    rooms = list(dict.fromkeys(frame.room for frame in frames))
    print(f"{output} — {len(program)} bytes em ${LOAD:04X}, {len(packed)} de deltas comprimidos")
    print(f"{kinds[0]} passos em {len(rooms)} telas, {len(changes)} quadros com o final, "
          f"{len(tiles)} mosaicos, {sorted(changes)[len(changes) // 2]} mudanças por quadro na mediana")


if __name__ == "__main__":
    main()
