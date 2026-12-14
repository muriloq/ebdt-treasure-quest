"""Renderiza telas e sprites do EBDT para os modos SG4 e SG24 do CoCo."""

from pathlib import Path
import struct
import zlib

from docs.catalogo.gerar_catalogo_telas import FONT, RECORD_SIZE, ROOM_BASE, ROOM_COUNT, WIDTH, Preview, Room
from docs.gerar_atlas import creature_frames, png_chunk, protagonist_frames, read, spider_frames, split_cells

OUTPUT = Path(__file__).resolve().parent
SCREEN_ROWS = 16
SCREEN_SCANLINES = 192
TEXT_HEIGHT = 12
SCORE_ADDRESS = 0x4997
BLANK = 0x80
GREEN, YELLOW, BLUE, RED, BUFF, CYAN, MAGENTA, ORANGE = range(8)
BROWN_SCANLINE_COLORS = (ORANGE, RED)

# Valores RGB de referência do MC6847 no MAME.
BLACK_RGB = bytes.fromhex("26 30 16")
COLORS_RGB = tuple(map(bytes.fromhex, (
    "30 D2 00", "C1 E5 00", "4C 3A B4", "9A 32 36",
    "BF C8 AD", "41 AF 71", "C8 4E F0", "D4 7F 00",
)))
TEXT_BACKGROUND = bytes.fromhex("00 7C 00")
TEXT_DOLLAR = 0x24
TEXT_INVERSE = 0x40
DOTS_PER_NIBBLE = tuple(bin(value).count("1") for value in range(16))

# Os sete traços internos dos glifos MC6847 usados pelo placar e pela tela final.
# https://sources.debian.org/src/mame/0.289%2Bdfsg1-1/src/devices/video/mc6847.cpp/#L3111
TEXT_FONT = {
    ord(char) & 0x3F: b"\0" * 3 + bytes.fromhex(pattern) + b"\0" * 2
    for char, pattern in {
        " ": "00 00 00 00 00 00 00", "!": "08 08 08 08 08 00 08",
        "$": "08 1E 20 1C 02 3C 08", ",": "00 00 30 30 10 20 00",
        "A": "08 14 22 22 3E 22 22", "B": "3C 12 12 1C 12 12 3C",
        "C": "1C 22 20 20 20 22 1C", "D": "3C 12 12 12 12 12 3C",
        "E": "3E 20 20 3C 20 20 3E", "F": "3E 20 20 3C 20 20 20",
        "G": "1E 20 20 26 22 22 1E", "H": "22 22 22 3E 22 22 22",
        "I": "1C 08 08 08 08 08 1C", "J": "02 02 02 02 22 22 1C",
        "L": "20 20 20 20 20 20 3E", "M": "22 36 2A 2A 22 22 22",
        "N": "22 32 2A 26 22 22 22",
        "O": "3E 22 22 22 22 22 3E", "P": "3C 22 22 3C 20 20 20",
        "Q": "1C 22 22 22 2A 24 1A", "R": "3C 22 22 3C 28 24 22", "S": "1C 22 10 08 04 22 1C",
        "T": "3E 08 08 08 08 08 08",
        "U": "22 22 22 22 22 22 1C", "V": "22 22 22 14 14 08 08",
        "0": "18 24 24 24 24 24 18", "1": "08 18 08 08 08 08 1C",
        "2": "1C 22 02 1C 20 20 3E", "3": "1C 22 02 0C 02 22 1C",
        "4": "04 0C 14 3E 04 04 04", "5": "3E 20 3C 02 02 22 1C",
        "6": "1C 20 20 3C 22 22 1C", "7": "3E 02 04 08 10 20 20",
        "8": "1C 22 22 1C 22 22 1C", "9": "1C 22 22 1E 02 02 1C",
    }.items()
}


def encode_text(text, *, inverse=False):
    mode = TEXT_INVERSE if inverse else 0
    return bytes((ord(char) & 0x3F) | mode for char in text)


def zx81_scanlines(rows):
    """Conta os pontos acesos em cada meia célula horizontal."""
    for row in rows:
        for y in range(8):
            line = []
            for code in row:
                char = code & 0x7F
                dots = FONT[char][y] ^ (0xFF if code & 0x80 else 0)
                is_checker = 0x08 <= char <= 0x0A
                for count in (DOTS_PER_NIBBLE[dots >> 4], DOTS_PER_NIBBLE[dots & 15]):
                    line.append((count, count if is_checker else 0))
            yield line


def coverage_bands(rows, band_count):
    """Calcula a cobertura de cada bloco de 4 pontos por faixa vertical."""
    scanlines = list(zx81_scanlines(rows))
    source_height = len(scanlines)
    for index in range(band_count):
        # Intervalos em unidades de 1/band_count de uma linha de origem.
        start = index * source_height
        end = start + source_height
        sources = [
            (scanlines[y], min(end, (y + 1) * band_count) - max(start, y * band_count))
            for y in range(start // band_count, (end - 1) // band_count + 1)
        ]
        band = []
        for x in range(len(scanlines[0])):
            ink = sum(line[x][0] * weight for line, weight in sources)
            checker = sum(line[x][1] * weight for line, weight in sources)
            # O limiar é 3/8 dos quatro pontos disponíveis por linha.
            band.append((ink, checker) if 2 * ink >= 3 * source_height else (0, 0))
        yield band


def encode_cell(blocks, bits):
    mask = sum(bit for bit, (ink, _) in zip(bits, blocks) if ink)
    ink = sum(count for count, _ in blocks)
    checker = sum(count for _, count in blocks)
    color = CYAN if mask and 2 * checker >= ink else GREEN
    return BLANK | (color << 4) | mask


def sg4_rows(rows, height):
    bands = list(coverage_bands(rows, 2 * height))
    for top, bottom in zip(bands[::2], bands[1::2]):
        yield bytes(
            encode_cell((*top[x:x + 2], *bottom[x:x + 2]), (8, 4, 2, 1))
            for x in range(0, len(top), 2)
        )


def scoreboard(snapshot, number, *, address=SCORE_ADDRESS):
    # PREPARA_RODAPE subtrai $32 antes de escrever os caracteres ZX81.
    chars = []
    for byte in read(snapshot, address, WIDTH):
        code = (byte - 0x32) & 0x7F
        if code == 0:
            chars.append(" ")
        elif 0x1C <= code <= 0x25:
            chars.append(chr(ord("0") + code - 0x1C))
        elif 0x26 <= code <= 0x3F:
            chars.append(chr(ord("A") + code - 0x26))
        else:
            raise ValueError(f"Caractere inesperado no placar: ${code:02X}")
    chars[20:23] = f"{number:03}"
    return encode_text(chars)


def sg24_graphics_rows(rows, height):
    for band in coverage_bands(rows, height):
        # Repetir o par de pontos nas duas metades da célula do VDG.
        yield bytes(encode_cell(pair, (0x0A, 0x05)) for pair in split_cells(band, 2))


def sg24_rows(rows, score):
    playfield_height = len(rows) * 8
    yield from sg24_graphics_rows(rows, playfield_height)
    yield from sg24_footer(playfield_height, score)


def sg24_footer(playfield_height, score):
    # O ZX81 usa $8A na faixa acima do placar. Restam quatro linhas no CoCo.
    separator_height = SCREEN_SCANLINES - playfield_height - TEXT_HEIGHT
    yield from sg24_graphics_rows((b"\x8A" * len(score),), separator_height)
    # Em SG24, o SAM busca novamente os bytes a cada linha física.
    yield from [score] * TEXT_HEIGHT


def raster_line(row, bits, scale, glyph_row=0):
    line = bytearray(b"\x00")  # Filtro PNG: nenhum.
    for code in row:
        if code & 0x80:
            color = COLORS_RGB[(code >> 4) & 7]
            for bit in bits:
                line.extend((color if code & bit else BLACK_RGB) * (4 * scale))
        else:
            dots = TEXT_FONT[code & 0x3F][glyph_row]
            if code & TEXT_INVERSE:
                dots ^= 0xFF
            for shift in range(7, -1, -1):
                color = COLORS_RGB[GREEN] if dots & (1 << shift) else TEXT_BACKGROUND
                line.extend(color * scale)
    return bytes(line)


def save_png(path, width, height, lines):
    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
        + png_chunk(b"IDAT", zlib.compress(b"".join(lines))) + png_chunk(b"IEND", b"")
    )


def save_sg4_png(path, rows, *, scale=1):
    lines = (
        raster_line(row, bits, scale) * (6 * scale)
        for row in rows for bits in ((8, 4), (2, 1))
    )
    save_png(path, len(rows[0]) * 8 * scale, len(rows) * 12 * scale, lines)


def save_sg24_png(path, rows, *, scale=1):
    lines = (
        raster_line(row, (8, 4) if y % TEXT_HEIGHT < 6 else (2, 1), scale, y % TEXT_HEIGHT) * scale
        for y, row in enumerate(rows)
    )
    save_png(path, len(rows[0]) * 8 * scale, len(rows) * scale, lines)


def encode_sg24_rgb(rgb):
    """Converte RGB de 256 × 192 para SG24 sem quantizar cores."""
    width = 32 * 8
    if len(rgb) != width * SCREEN_SCANLINES * 3:
        raise ValueError("A imagem RGB deve ter 256 × 192 pixels.")
    colors = {color: index for index, color in enumerate(COLORS_RGB)}
    black = (BLACK_RGB, b"\0\0\0")
    glyphs = {
        tuple(raster_line((code,), (8, 4), 1, y)[1:] for y in range(TEXT_HEIGHT)): code
        for char in TEXT_FONT for code in (char, char | TEXT_INVERSE)
    }
    rows = [bytearray(32) for _ in range(SCREEN_SCANLINES)]
    for top in range(0, SCREEN_SCANLINES, TEXT_HEIGHT):
        for x in range(32):
            cell = tuple(rgb[start:start + 24] for start in (
                (y * width + x * 8) * 3 for y in range(top, top + TEXT_HEIGHT)
            ))
            encoded = []
            for scanline in cell:
                left, right = scanline[:3], scanline[12:15]
                lit = {color for color in (left, right) if color not in black}
                if (scanline != left * 4 + right * 4 or len(lit) > 1 or
                        any(color not in colors for color in lit)):
                    break
                if lit:
                    encoded.append(colored_sg24_cell(
                        0 if left in black else 4, 0 if right in black else 4, colors[lit.pop()],
                    ))
                else:
                    encoded.append(BLANK)
            else:
                for y, code in enumerate(encoded, top):
                    rows[y][x] = code
                continue

            if cell not in glyphs:
                raise ValueError(f"Célula ({x}, {top // TEXT_HEIGHT}) fora do formato SG24.")
            for y in range(top, top + TEXT_HEIGHT):
                rows[y][x] = glyphs[cell]
    return b"".join(rows)


def colored_sg24_cell(left, right, color):
    mask = (0x0A if left >= 2 else 0) | (0x05 if right >= 2 else 0)
    return BLANK | (color << 4) | mask if mask else BLANK


def ending_text(rows, balloon_color):
    rows = [bytearray(row) for row in rows]
    left = colored_sg24_cell(4, 0, balloon_color)
    right = colored_sg24_cell(0, 4, balloon_color)
    solid = colored_sg24_cell(4, 4, balloon_color)
    space = encode_text(" ")
    for y in range(5, 68):
        rows[y][:12] = bytes((BLANK,)) * 12
    for y in range(68, 88):
        rows[y][9:12] = bytes((BLANK,)) * 3
    # As quatro células de texto em altura ocupam as linhas físicas 12 a 59.
    for y in (5, 6, 7, 65, 66, 67):
        rows[y][2:10] = bytes((solid,)) * 8
    for y in (8, 9, 10, 62, 63, 64):
        rows[y][1], rows[y][10] = solid, solid
        rows[y][2:10] = space * 8
    for y in (8, 64):
        rows[y][2], rows[y][9] = left, right
    for y in (10, 62):
        rows[y][0], rows[y][11] = solid, solid
    for y in range(11, 62):
        rows[y][0], rows[y][11] = left, right
        rows[y][1:11] = space * 10
    # Bico do balão, em direção à boca da caveira.
    for y in range(68, 78):
        rows[y][9] = right
    for y in range(73, 83):
        rows[y][10] = solid if y >= 78 else left
    for y in range(83, 88):
        rows[y][10], rows[y][11] = right, left

    # Reponha os pixels sólidos sob o antigo JOGO inverso do ZX81.
    skull_green = colored_sg24_cell(4, 4, GREEN)
    for y in range(48, 56):
        rows[y][18:22] = bytes((skull_green,)) * 4

    for column, width, lines, inverse in (
        (1, 10, ("PARABENS,", "CHEGASTE", "AO FIM DO", "JOGO!"), False),
        (18, 4, ("FIM", "DO", "JOGO"), True),
    ):
        for line, message in enumerate(lines, 1):
            text = encode_text(message.center(width), inverse=inverse)
            for y in range(line * TEXT_HEIGHT, (line + 1) * TEXT_HEIGHT):
                rows[y][column:column + width] = text
    return tuple(map(bytes, rows))


def carapeba_sg24_cell(left, right, code, glyph_y, water):
    # O ponto do ZX81 vira um olho escuro de 4 × 2 na carapeba bege.
    if code == 0x1B and 5 <= glyph_y < 7:
        left = 4
    if left >= 2 and right >= 2:
        return colored_sg24_cell(left, right, water)
    # Em um byte misto, o peixe conserva sua cor e a outra metade fica escura.
    return colored_sg24_cell(4 if left < 2 else 0, 4 if right < 2 else 0, BUFF)


def sprite_strip(frames):
    width = max(frame.dimensions[0] for frame in frames)
    height = max(frame.dimensions[1] for frame in frames)
    blank = bytes((BLANK,))
    columns = []
    for frame in frames:
        cells = tuple(sg4_rows(frame.rows, len(frame.rows)))
        columns.append([blank * width] * (height - len(cells)) + [
            row.ljust(width, blank) for row in cells
        ])
    return [blank.join(row) for row in zip(*columns)]


def main():
    from .ceu_sg24 import room_sky_rows

    snapshot = (OUTPUT.parent / "golden" / "ebdt.p").read_bytes()
    sg24_dir = OUTPUT / "sg24"
    sg24_dir.mkdir(exist_ok=True)
    preview = Preview(snapshot, {})
    for number in range(ROOM_COUNT):
        address = ROOM_BASE + number * RECORD_SIZE
        room = Room(number, read(snapshot, address, RECORD_SIZE))
        cells = split_cells(preview.draw(room), WIDTH)
        name = f"tela-{number:03}.png"
        if number < 5:
            save_sg4_png(OUTPUT / name, tuple(sg4_rows(cells, SCREEN_ROWS)))
        rows = list(sg24_rows(cells, scoreboard(snapshot, number)))
        for y, sky in enumerate(room_sky_rows(snapshot, room.record[4])):
            rows[y] = bytes(new if role == "nuvens" else old
                            for new, old, role in zip(sky, rows[y], preview.roles[y // 8]))
        save_sg24_png(sg24_dir / name, ending_text(rows, GREEN) if room.special == 7 else rows)

    for kind, frames in enumerate(creature_frames(snapshot), 1):
        save_sg4_png(OUTPUT / f"criatura-{kind:02}.png", sprite_strip(frames), scale=3)
    save_sg4_png(OUTPUT / "aranha-gigante.png", sprite_strip(spider_frames(snapshot)), scale=3)
    for direction in ("direita", "esquerda"):
        poses, dying = protagonist_frames(snapshot, direction)
        save_sg4_png(OUTPUT / f"cara-{direction}.png", sprite_strip(poses), scale=3)
        save_sg4_png(OUTPUT / f"morte-{direction}.png", sprite_strip(dying), scale=3)


if __name__ == "__main__":
    main()
