"""Gera os sprites, monta a demonstração 6809 e empacota o CAS do artigo."""

import argparse
from collections import Counter
from dataclasses import dataclass, asdict
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from unicodedata import lookup

from CoCo.port.gerar_port import tape_file
from docs.gerar_atlas import GLYPHS, RAM_BASE, read_frame

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
VIDEO = 0x2000
ORIGIN = 0x4000
WIDTH, HEIGHT = 256, 192
ZX_ADDRESS = 0x60f1
PORT = ROOT / "CoCo/sg24/port.bin"
SG4_GLYPHS = "␠▗▖▄▝▐▞▟▘▚▌▙▀▜▛█"
SG6_COMMON_GLYPHS = {0: "␠", 0b101010: "▌", 0b010101: "▐", 0b111111: "█"}

# Silhueta da imagem de referência, com um par de bits por bloco.
PMODE4_SILHOUETTE = (
    ".......#####....",
    "......#######...",
    ".....####..####.",
    ".....###....###.",
    ".....###....###.",
    ".....###....###.",
    "......##....###.",
    "......#.....###.",
    "###...#.....###.",
    ".###........###.",
    "..####......###.",
    "..#####.....###.",
    ".#####.....####.",
    "###..####..####.",
    "....###########.",
    "...############.",
    "...##..########.",
    "...#....#######.",
    "...############.",
    "...############.",
    "...##########...",
    "....########....",
    "###..#####..##..",
    ".#####..##..##..",
    "..#####..##..##.",
    "..####....##..##",
    ".###......##..##",
    "###.......##..##",
    ".........##..##.",
)

# Glifos usados na aproximação alfanumérica (MC6847 clássico, 12 linhas).
TEXT_FONT = {ord(char) & 63: bytes.fromhex(bitmap) for char, bitmap in {
    " ": "000000000000000000000000",
    "H": "0000002222223e2222220000",
    "I": "0000001c08080808081c0000",
    "L": "0000002020202020203e0000",
    "J": "0000000202020222221c0000",
    "#": "000000141436003614140000",
    "+": "0000000008083e0808000000",
    "-": "0000000000003e0000000000",
    "=": "00000000003e003e00000000",
    "(": "000000081020202010080000",
    ")": "000000080402020204080000",
    "<": "000000040810201008040000",
    ">": "000000100804020408100000",
}.items()}


@dataclass(frozen=True)
class Mode:
    key: str
    label: str
    width: int
    height: int
    sam: int
    vdg: int
    format: str


MODES = (
    Mode("texto", "Texto + SG4", 32, 16, 0, 0x00, "text"),
    Mode("sg4", "SG4", 64, 32, 0, 0x00, "sg"),
    Mode("sg6", "SG6", 64, 48, 0, 0x10, "sg6"),
    Mode("sg8", "SG8", 64, 64, 2, 0x00, "sg"),
    Mode("sg12", "SG12", 64, 96, 4, 0x00, "sg"),
    Mode("sg24", "SG24", 64, 192, 6, 0x00, "sg"),
    Mode("cg1", "CG1", 64, 64, 1, 0x88, "cg"),
    Mode("rg1", "RG1", 128, 64, 1, 0x98, "rg"),
    Mode("cg2", "CG2", 128, 64, 2, 0xa8, "cg"),
    Mode("pmode0", "PMODE 0", 128, 96, 3, 0xb8, "rg"),
    Mode("pmode1", "PMODE 1", 128, 96, 4, 0xc8, "cg"),
    Mode("pmode2", "PMODE 2", 128, 192, 5, 0xd8, "rg"),
    Mode("pmode3", "PMODE 3", 128, 192, 6, 0xe8, "cg"),
    Mode("pmode4", "PMODE 4 · monocromático", 256, 192, 6, 0xf8, "rg"),
    Mode("pmode4ntsc", "PMODE 4 · artefatos NTSC", 256, 192, 6, 0xf8, "artifact"),
)


def zx_mosaic(frame):
    """Reduz os glifos do ZX81 a quadrantes de 4 × 4 pontos."""
    mosaic = []
    for cells in frame.rows:
        glyphs = [[row ^ (255 if code & 128 else 0) for row in GLYPHS[code & 127]]
                  for code in cells]
        for top in (0, 4):
            line = []
            for glyph in glyphs:
                ink = 2 if sum(row.bit_count() for row in glyph) > 32 else 1
                for shift in (4, 0):
                    pixels = sum(((row >> shift) & 15).bit_count() for row in glyph[top:top + 4])
                    line.append(ink if pixels >= 8 else 0)
            mosaic.append(line)
    return mosaic


def mosaic_raster(mode, mosaic):
    # SG4 mantém as células 8 × 12 do visor de texto. Os outros modos
    # repetem o mesmo mosaico numa caixa nominal de 32 × 32 pontos.
    box_width = 32
    box_height = 48 if mode.key == "sg4" else 32
    left = (WIDTH - box_width) // 2
    top = (HEIGHT - box_height) // 2
    canvas = [bytearray(mode.width) for _ in range(mode.height)]
    for y, row in enumerate(canvas):
        py = (2*y + 1) * HEIGHT // (2*mode.height) - top
        if 0 <= py < box_height:
            for x in range(mode.width):
                px = (2*x + 1) * WIDTH // (2*mode.width) - left
                if 0 <= px < box_width:
                    row[x] = mosaic[py * 8 // box_height][px * 8 // box_width]
    return canvas


def pmode4_raster():
    # Cada bloco da referência ocupa dois pontos na horizontal.
    sprite_width = 2 * len(PMODE4_SILHOUETTE[0])
    left = (WIDTH - sprite_width) // 2
    top = (HEIGHT - len(PMODE4_SILHOUETTE)) // 2
    screen = [bytearray(WIDTH) for _ in range(HEIGHT)]
    for y, row in enumerate(PMODE4_SILHOUETTE, top):
        pixels = bytes(pixel == "#" for pixel in row for _ in range(2))
        screen[y][left:left + sprite_width] = pixels
    return screen


def pack_pixels(row, bits):
    group = 8 // bits
    return bytes(sum(value << (8 - bits * (j + 1)) for j, value in enumerate(row[i:i+group]))
                 for i in range(0, len(row), group))


def text_screen(frame):
    # Compare os pontos escuros de glifos alfanuméricos e mosaicos SG4.
    candidates = []
    for mask in range(1, 15):
        top = (0xf0 if mask & 8 else 0) | (0x0f if mask & 4 else 0)
        bottom = (0xf0 if mask & 2 else 0) | (0x0f if mask & 1 else 0)
        candidates.append((0x80 | (mask ^ 15), [top] * 6 + [bottom] * 6))
    candidates.extend((index | inv, [row ^ (0 if inv else 255) for row in glyph])
                      for index, glyph in TEXT_FONT.items() if index != 0x20 for inv in (0, 64))
    blank = 0x60  # Espaço com fundo verde.
    result = [bytearray([blank] * 32) for _ in range(16)]
    for y, cells in enumerate(frame.rows, 6):
        for x, code in enumerate(cells, 14):
            original = GLYPHS[code & 127]
            target = [original[row * 8 // 12] ^ (255 if code & 128 else 0) for row in range(12)]
            if code == 0x94:
                # O sinal de igual verde reproduz as duas listras no corpo.
                result[y][x] = 0x3d
            elif all(row == 255 for row in target):
                result[y][x] = 0x80  # Célula SG4 com todos os quadrantes pretos.
            elif any(target):
                result[y][x] = min(candidates, key=lambda candidate: sum(
                    (a ^ b).bit_count() for a, b in zip(candidate[1], target)))[0]
    return result, blank


def video_bytes(mode, grid):
    fmt = mode.format
    if fmt == "artifact":
        # O composto interpreta o par %10 como laranja nesta fase.
        return [pack_pixels([pixel << 1 for pixel in row[::2]], 2) for row in grid], 0
    if fmt in ("rg", "cg"):
        bits = 1 if fmt == "rg" else 2
        return [pack_pixels(list(map(bool, row)) if bits == 1 else row, bits) for row in grid], 0

    rows_per_byte = 3 if fmt == "sg6" else 2 if mode.sam == 0 else 1
    output = []
    for y in range(0, mode.height, rows_per_byte):
        line = []
        for x in range(0, mode.width, 2):
            cells = [cell for row in grid[y:y + rows_per_byte] for cell in row[x:x+2]]
            colors = Counter(cell for cell in cells if cell)
            color = colors.most_common(1)[0][0] if colors else 0
            flags = sum(1 << i for i, value in enumerate(reversed(cells)) if value)
            if fmt == "sg6":
                line.append(0x80 | (0x40 if color == 2 else 0) | flags)
            else:
                if rows_per_byte == 1:
                    flags |= flags << 2  # funciona nas duas metades do caractere VDG
                line.append(0x80 | (0, 1, 0)[color] << 4 | flags)
        output.append(bytes(line))
    return output, 0x80


def hex6809(value, width):
    return "$" + format(value, f"0{width}X")


def semigraphic_glyph(value, fmt):
    if fmt == "sg6":
        mask = value & 63
        if mask in SG6_COMMON_GLYPHS:
            return SG6_COMMON_GLYPHS[mask]
        sextants = "".join(str(i + 1) for i in range(6) if mask & (0x20 >> i))
        return lookup("BLOCK SEXTANT-" + sextants)
    if fmt == "text" and value < 0x80:
        code = value & 63
        if code == 0x20:
            return "█" if value & 0x40 else "␠"
        return chr(code | (0x40 if code < 0x20 else 0))
    return SG4_GLYPHS[value & 15]


def asm_sprite_row(row, fmt):
    data = "        fcb " + ",".join(hex6809(value, 2) for value in row)
    if fmt in ("text", "sg", "sg6"):
        glyphs = "".join(semigraphic_glyph(value, fmt) for value in row)
        data += f"   ; │{glyphs}│"
    return data


def source_and_modes(pose, zx_frame):
    mosaic = zx_mosaic(zx_frame)
    pmode4 = pmode4_raster()
    sources = [
        "; Gerado por python3 -m CoCo.modos_graficos.gerar",
        "; Os mosaicos Unicode à direita dos fcb mostram a máscara. A cor está no byte.",
        "; Em SG8, SG12 e SG24, cada linha de dados usa só meia célula do VDG.",
        "        org $4000",
        "; Entradas EXEC para a fita. Mostram a figura até pressionar Espaço.",
    ]
    sources.extend(f"        jmp exibir_{mode.key}" for mode in MODES)
    sources.append("; Entradas do artigo. Retornam assim que a RAM de vídeo está pronta.")
    sources.extend(f"        jmp {mode.key}" for mode in MODES)
    # Descritor fixo, seguido pelo resultado de INIMIGOS_DESENHAR no port.
    sources += [
        "; Primeira pose do Escorpião Pinel, obtida com INIMIGOS_DESENHAR.",
        "dados_sg24:",
        "        fcb 6,0         ; modo do SAM e bits de vídeo de $FF22",
        "        fdb $2A0E,$3800 ; início da figura e primeiro endereço após a tela",
        "        fcb 4,32,28,$80 ; bytes por faixa, faixas, salto, fundo preto SG4",
    ]
    sources.extend(asm_sprite_row(pose[y:y+4], "sg") for y in range(0, len(pose), 4))
    manifest = []
    for i, mode in enumerate(MODES):
        entry = ORIGIN + 3*i
        sources += [
            f"\n; {mode.label}: EXEC &H{entry:04X}",
            f"exibir_{mode.key}:", f"        ldx #dados_{mode.key}", "        jmp exibir",
            f"{mode.key}:", f"        ldx #dados_{mode.key}", "        jmp desenhar",
        ]
        if mode.key == "sg24":
            stride, height = 32, 192
        else:
            if mode.format == "text":
                rows, blank = text_screen(zx_frame)
            else:
                grid = pmode4 if mode.width == WIDTH else mosaic_raster(mode, mosaic)
                rows, blank = video_bytes(mode, grid)
            occupied = [(x, y) for y, row in enumerate(rows) for x, byte in enumerate(row) if byte != blank]
            xs, ys = zip(*occupied)
            x0, x1 = min(xs), max(xs) + 1
            y0, y1 = min(ys), max(ys) + 1
            width = x1 - x0
            stride, height = len(rows[0]), len(rows)
            start, end = VIDEO + y0 * stride + x0, VIDEO + height * stride
            sources += [
                f"dados_{mode.key}:",
                f"        fcb {mode.sam},{hex6809(mode.vdg, 2)}           ; modo do SAM e bits de vídeo de $FF22",
                f"        fdb {hex6809(start, 4)},{hex6809(end, 4)}     ; início da figura e primeiro endereço após a tela",
                f"        fcb {width},{y1-y0},{stride-width},{hex6809(blank,2)} ; bytes por faixa, faixas, salto, byte de fundo",
            ]
            sources.extend(asm_sprite_row(row[x0:x1], mode.format)
                           for row in rows[y0:y1])
        manifest.append(asdict(mode) | {"address": entry + 3*len(MODES),
                                      "stride": stride, "rows": height})
    sources += ["\n" + (HERE / "desenhar.asm").read_text()]
    return "\n".join(sources), manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assembler", type=Path, default=ROOT / "CoCo/port/ferramentas/ghidra/lwasm-ghidra")
    args = parser.parse_args()
    pose = subprocess.check_output(["node", "--input-type=module", "-e", """
        import {readFileSync} from 'node:fs';
        import {CoCo} from './CoCo/visualizador/coco.ts';
        const game = new CoCo(readFileSync(process.argv[1]));
        process.stdout.write(game.enemy(game.enemyRange(5)[0]).cells);
    """, str(PORT)], cwd=ROOT)
    if len(pose) != 128:
        raise ValueError("O Escorpião do CoCo deve ocupar 4 bytes × 32 linhas.")
    zx_frame = read_frame((ROOT / "golden/ebdt.p").read_bytes(), ZX_ADDRESS)
    asm, manifest = source_and_modes(pose, zx_frame)
    source = HERE / "escorpiao.asm"
    source.write_text(asm)
    with TemporaryDirectory(prefix="ebdt-modos-") as work:
        binary = Path(work) / "escorpiao.bin"
        subprocess.run([str(args.assembler.resolve()), "--6809", "--format=raw",
                        f"--output={binary}", str(source)], check=True)
        program = binary.read_bytes()
    if ORIGIN + len(program) > 0x7bff:
        raise ValueError("Programa invade área reservada do BASIC.")
    (HERE / "escorpiao.bin").write_bytes(program)
    (HERE / "escorpiao.cas").write_bytes(tape_file(b"ESCORP  ", ORIGIN, program))
    data = {"origin": ORIGIN, "video": VIDEO, "modes": manifest,
            "portPose": ORIGIN + len(MODES)*6 + 10,
            "textFont": {k: list(v) for k, v in TEXT_FONT.items()},
            "zx81": {"base": RAM_BASE, "address": ZX_ADDRESS, "glyphs": {k: list(v) for k, v in GLYPHS.items()}}}
    (HERE / "modos.json").write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    subprocess.run(["node", "--input-type=module", "-e", """
        import { readFileSync, writeFileSync } from 'node:fs';
        import { stripTypeScriptTypes } from 'node:module';
        const source = readFileSync(process.argv[1], 'utf8');
        writeFileSync(process.argv[2], stripTypeScriptTypes(source, {mode: 'strip'}));
    """, str(HERE.parent / "visualizador/m6809.ts"), str(HERE / "cpu6809.mjs")], check=True)
    subprocess.run(["node", "--input-type=module", "-e", """
        import {readFileSync, writeFileSync} from 'node:fs';
        import {stripTypeScriptTypes} from 'node:module';
        const source = readFileSync(process.argv[1], 'utf8').replace('./m6809.ts', './cpu6809.mjs');
        writeFileSync(process.argv[2], stripTypeScriptTypes(source, {mode:'strip'}));
    """, str(HERE.parent / "visualizador/coco.ts"), str(HERE / "port6809.mjs")], check=True)


if __name__ == "__main__":
    main()
