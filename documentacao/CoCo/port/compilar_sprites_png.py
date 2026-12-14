"""Compila PNGs e quadros de GIF em rotinas SG24 para 6809."""

import argparse
from itertools import groupby
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
from unicodedata import normalize

from CoCo.gerar_pngs import BLACK_RGB, BLANK, COLORS_RGB, SCREEN_SCANLINES, encode_sg24_rgb


STRIDE = 32
LEFT = 0x0A
RIGHT = 0x05
PALETTE = {rgb: BLANK | (number << 4) for number, rgb in enumerate(COLORS_RGB)}
BLACK = (BLACK_RGB, b"\x00\x00\x00")
PNG_HEADER = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"


def read_png(path, *, scale, stroke_width, gm):
    data = path.read_bytes()
    if len(data) < 33 or not data.startswith(PNG_HEADER):
        raise ValueError(f"{path}: cabeçalho PNG inválido.")
    width, height = struct.unpack_from(">II", data, 16)
    if not width or not height or width % (scale * stroke_width) or height % scale:
        raise ValueError(f"{path}: dimensões incompatíveis com a largura do traço e a escala.")
    width //= scale
    height //= scale
    strokes = width // stroke_width
    if strokes > 2 * STRIDE or height > SCREEN_SCANLINES:
        raise ValueError(f"{path}: o desenho ultrapassa uma página de vídeo SG24.")
    command = [gm, "convert", "PNG:-", "-sample", f"{width}x{height}!", "-depth", "8", "RGBA:-"]
    result = subprocess.run(command, input=data, capture_output=True, check=False)
    if result.returncode or len(result.stdout) != width * height * 4:
        raise ValueError(f"{path}: não foi possível ler o PNG como uma imagem RGBA.")
    return width, height, result.stdout


def encode_sprite(path, *, scale, stroke_width, gm):
    width, height, rgba = read_png(path, scale=scale, stroke_width=stroke_width, gm=gm)
    rows = []
    for y in range(height):
        halves = []
        for x in range(0, width, stroke_width):
            start = (y * width + x) * 4
            pixels = rgba[start:start + stroke_width * 4]
            first = pixels[:4]
            if all(alpha == 0 for alpha in pixels[3::4]):
                halves.append(None)
                continue
            if first[3] != 255 or pixels != first * stroke_width:
                raise ValueError(f"{path}: traço incompleto ou semitransparente em ({x}, {y}).")
            rgb = first[:3]
            if rgb in BLACK:
                halves.append(0)
            elif rgb in PALETTE:
                halves.append(PALETTE[rgb])
            else:
                raise ValueError(f"{path}: cor #{rgb.hex().upper()} fora da paleta em ({x}, {y}).")
        if len(halves) % 2:
            halves.append(None)
        rows.append(tuple(zip(halves[::2], halves[1::2])))
    return tuple(rows)


def writes_for_row(row, path, y):
    """Converte cada par em máscara AND e valor OR. None indica byte ignorado."""
    for x, (left, right) in enumerate(row):
        if left is None and right is None:
            yield None
            continue
        if left and right and left != right:
            raise ValueError(f"{path}: duas cores na mesma célula SG24 ({x}, {y}).")
        color = left or right or 0
        shape = (LEFT if left else 0) | (RIGHT if right else 0)
        if left is not None and right is not None:
            yield 0, (color or BLANK) | shape
            continue
        keep = LEFT if left is None else RIGHT
        # Ao apagar meia célula, o outro traço conserva também sua cor.
        # Ao pintar, o VDG usa a cor do sprite nas duas metades do byte.
        yield (keep if color else 0xF0 | keep), color | shape


def compile_sprite(label, rows):
    yield f"{label}:"
    accumulator = None
    word = None
    for y, writes in enumerate(rows):
        x = 0
        while x < len(writes):
            write = writes[x]
            offset = y * STRIDE + x
            dest = f"{offset if offset else ''},x"
            if write is None:
                x += 1
                continue
            mask, value = write
            if mask:
                yield f"    lda {dest}"
                yield f"    anda #${mask:02X}"
                if value:
                    yield f"    ora #${value:02X}"
                yield f"    sta {dest}"
                accumulator = word = None
            elif x + 1 < len(writes) and writes[x + 1] is not None and writes[x + 1][0] == 0:
                pair = (value, writes[x + 1][1])
                if word != pair:
                    yield f"    ldd #${pair[0]:02X}{pair[1]:02X}"
                    word = pair
                    accumulator = value
                yield f"    std {dest}"
                x += 1
            else:
                if accumulator != value:
                    yield f"    lda #${value:02X}"
                    accumulator = value
                    word = None
                yield f"    sta {dest}"
            x += 1
    yield "    rts"


def source_data(paths, *, scale, stroke_width, gm):
    functions = []
    sprites = []
    for number, path in enumerate(paths):
        name = normalize("NFKD", path.stem).encode("ascii", "ignore").decode("ascii")
        name = re.sub(r"[^a-zA-Z0-9]+", "_", name).strip("_").lower()
        label = f"sprite_{number:03}" + (f"_{name}" if name else "")
        rows = encode_sprite(path, scale=scale, stroke_width=stroke_width, gm=gm)
        sprites.append((label, len(rows[0]), len(rows)))
        writes = tuple(tuple(writes_for_row(row, path, y)) for y, row in enumerate(rows))
        functions.extend(("", *compile_sprite(label, writes)))
    return "\n".join((
        "; Gerado por compilar_sprites_png.py. X = destino no backbuffer.",
        "; Rotinas preservam X, Y e U. Alteram D e CC. O chamador evita bordas.",
        "sprites_png:",
        *(f"    fdb {label}" for label, _, _ in sprites),
        "dimensoes_sprites_png:",
        *(f"    fcb {width},{height}" for _, width, height in sprites),
        *functions,
    )) + "\n"


def gif_frames(path, gm):
    data = path.read_bytes()
    if len(data) < 13 or data[:6] not in (b"GIF87a", b"GIF89a"):
        raise ValueError(f"{path}: cabeçalho GIF inválido.")
    width, height = struct.unpack_from("<HH", data, 6)
    if not width or not height or width % 32 or height % 4:
        raise ValueError(f"{path}: dimensões incompatíveis com a escala 4× da galeria.")
    width //= 4
    height //= 4
    if width > 256 or height > SCREEN_SCANLINES:
        raise ValueError(f"{path}: quadro maior que uma página SG24.")
    result = subprocess.run(
        [gm, "convert", "GIF:-", "-coalesce", "-sample", f"{width}x{height}!", "-depth", "8", "RGBA:-"],
        input=data, capture_output=True, check=False,
    )
    size = width * height * 4
    if result.returncode or not result.stdout or len(result.stdout) % size:
        raise ValueError(f"{path}: não foi possível extrair os quadros do GIF.")
    for start in range(0, len(result.stdout), size):
        yield width, height, result.stdout[start:start + size]


def gallery_writes(path, frames, *, blank_transparent):
    """Converte também os caracteres alfanuméricos das imagens da galeria."""
    for width, height, rgba in frames:
        if width % 8:
            raise ValueError(f"{path}: largura de quadro precisa ser múltipla de 8 pixels.")
        if any(alpha not in (0, 255) for alpha in rgba[3::4]):
            raise ValueError(f"{path}: o quadro tem pixels semitransparentes.")
        pad = BLACK_RGB * (256 - width)
        rgb = b"".join(
            b"".join(rgba[i:i + 3] if rgba[i + 3] else BLACK_RGB
                     for i in range(y * width * 4, (y + 1) * width * 4, 4)) + pad
            for y in range(height)
        ) + BLACK_RGB * (256 * (SCREEN_SCANLINES - height))
        try:
            codes = encode_sg24_rgb(rgb)
        except ValueError as error:
            raise ValueError(f"{path}: {error}") from error
        yield tuple(
            tuple(None if blank_transparent and code == BLANK else (0, code)
                  for code in codes[y * STRIDE:y * STRIDE + width // 8])
            for y in range(height)
        )


def gallery_png_frames(path, *, sky, gm):
    width, height, rgba = read_png(path, scale=2 if sky else 3, stroke_width=4, gm=gm)
    if not sky:
        yield width, height, rgba
        return
    if height <= 8 or (height - 8) % 2:
        raise ValueError(f"{path}: esperadas duas variantes com uma faixa de oito linhas entre elas.")
    half = (height - 8) // 2
    yield width, half, rgba[:width * half * 4]
    yield width, half, rgba[width * (half + 8) * 4:]


def gallery_banks(name, frames):
    """Mantém cada banco abaixo de 12 KiB, usando um limite conservador."""
    bank_size = 12 * 1024
    used = 0
    entries, functions, labels = [], [], {}
    for index, rows in enumerate(frames):
        label = labels.get(rows)
        if label is None:
            label = f"sprite_{name}_{index:03}"
            function = tuple(compile_sprite(label, rows))
            size = 4 * (len(function) - 1)
        else:
            size = 0
        if entries and used + size + 4 > bank_size:
            yield entries, functions
            entries, functions, labels, used = [], [], {}, 0
            label = f"sprite_{name}_{index:03}"
            function = tuple(compile_sprite(label, rows))
            size = 4 * (len(function) - 1)
        if size + 4 > bank_size:
            raise ValueError(f"{name}: quadro {index} muito grande para um banco de 12 KiB.")
        if size:
            functions.extend(("", *function))
            labels[rows] = label
        entries.append((index, label, len(rows[0]), len(rows)))
        used += size + 4
    if entries:
        yield entries, functions


def compile_gallery(directory, output, *, gm):
    groups = (
        ("criaturas", sorted(directory.glob("*.gif"))),
        ("tesouros", sorted(directory.glob("tesouro-*.png"))),
        ("topos", sorted((directory / "ceu").glob("padrao-*.png"))),
    )
    if not any(paths for _, paths in groups):
        raise ValueError(f"{directory}: nenhum GIF, tesouro ou topo encontrado.")
    files = {}
    manifest = {}
    count = 0
    for category, paths in groups:
        manifest[category] = {}
        for path in paths:
            name = re.sub(r"[^a-zA-Z0-9]+", "_", path.stem).strip("_").lower()
            source = gif_frames(path, gm) if category == "criaturas" else gallery_png_frames(
                path, sky=category == "topos", gm=gm,
            )
            frames = gallery_writes(path, source, blank_transparent=category == "criaturas")
            metadata = []
            for bank, (entries, functions) in enumerate(gallery_banks(name, frames), 1):
                prefix = f"{name}_b{bank:02}"
                filename = f"{prefix}.inc"
                files[filename] = "\n".join((
                    "; X = destino no backbuffer, passo de 32 bytes por linha.",
                    f"{prefix}_quadros:",
                    *(f"    fdb {label}" for _, label, _, _ in entries),
                    f"{prefix}_dimensoes:",
                    *(f"    fcb {width},{height}" for _, _, width, height in entries),
                    *functions,
                )) + "\n"
                metadata.extend(
                    dict(quadro=index, banco=filename, rotina=label, largura_bytes=width, altura=height)
                    for index, label, width, height in entries
                )
            count += len(metadata)
            manifest[category][path.name] = metadata
    output.mkdir(parents=True, exist_ok=True)
    for filename, source in files.items():
        (output / filename).write_text(source, encoding="ascii")
    (output / "indice.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return count


def compiled_gallery_cycles(directory, *, gm):
    """Gera a tabela de ciclos do visualizador e codigo compartilhado por linha."""
    poses, runs, lines, repetitions = {}, {}, {}, {}
    table, cycles, routines = [], [], []
    for kind in range(16):
        filename = "cara-direita.gif" if not kind else f"criatura-{kind:02}.gif"
        path = directory / filename
        frames = tuple(gallery_writes(path, gif_frames(path, gm), blank_transparent=True))
        if not 1 <= len(frames) <= 255:
            raise ValueError(f"{filename}: esperado de 1 a 255 quadros.")
        cycle = f"ciclo_criatura_{kind:02}"
        height = len(frames[0])
        table.extend((f"    fdb {cycle}", f"    fcb {len(frames)}",
                      f"    fdb {(16 - height) * STRIDE & 0xFFFF}"))
        cycles.append(f"{cycle}:")
        for frame in frames:
            pose = poses.get(frame)
            if pose is None:
                pose = poses[frame] = f"criatura_pose_{len(poses):03}"
                targets = []
                for row, repeated in groupby(
                    tuple(line[:max((i + 1 for i, cell in enumerate(line) if cell is not None), default=0)])
                    for line in frame
                ):
                    count = sum(1 for _ in repeated)
                    index = runs.setdefault((row, count), len(runs))
                    targets.extend((254, index - 254) if index >= 254 else (index,))
                    lines.setdefault(row, f"criatura_linha_{len(lines):03}")
                    repetitions.setdefault(row, set()).add(count)
                routines.append(f"{pose}:")
                targets.append(255)
                for start in range(0, len(targets), 16):
                    routines.append("    fcb " + ",".join(map(str, targets[start:start + 16])))
            cycles.append(f"    fcb {int(pose.rsplit('_', 1)[1])}")

    if len(poses) > 256:
        raise ValueError("O banco aceita no maximo 256 poses distintas.")

    for row, label in lines.items():
        counts = sorted(repetitions[row])
        # Entradas vizinhas cabem em BRA e a ultima cai na rotina de linha.
        for i, count in enumerate(counts):
            routines.append(f"criatura_grupo_{runs[row, count]:03}:")
            if counts != [1]:
                routines.append(f"    ldy #{count}")
            if i + 1 != len(counts):
                routines.append(f"    bra {label}")
        # As escritas compiladas preservam Y, usado como contador.
        routines.extend(tuple(compile_sprite(label, (row,)))[:-1])
        routines.append("    leax 32,x")
        if counts != [1]:
            routines.extend(("    leay -1,y", f"    bne {label}"))
        routines.append("    rts")
    return "\n".join((
        "; Ciclos SG24 em ordem de exibicao. X = destino no backbuffer.",
        "; Cada pose referencia rotinas compiladas de linhas compartilhadas.",
        "desenhar_pose_compilada:",
        "    ldb ,u+",
        "    cmpb #255",
        "    beq criatura_pose_fim",
        "    clra",
        "    cmpb #254",
        "    bne criatura_grupo_pronto",
        "    ldb ,u+",
        "    addd #254",
        "criatura_grupo_pronto:",
        "    lslb",
        "    rola",
        "    ldy #criatura_grupos",
        "    ldy d,y",
        "    jsr ,y",
        "    bra desenhar_pose_compilada",
        "criatura_pose_fim:",
        "    rts",
        "criatura_grupos:",
        *(f"    fdb criatura_grupo_{index:03}" for index in range(len(runs))),
        "ciclos_compilados:", *table,
        "creature_pose_indices:", *(f"    fdb {pose}" for pose in poses.values()),
        *cycles, *routines, "",
    ))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pngs", type=Path, nargs="*")
    parser.add_argument("--galeria", type=Path, help="pasta de GIFs, tesouro-*.png e ceu/padrao-*.png")
    parser.add_argument("--ciclos-galeria", type=Path, help="gera um banco de ciclos compilados dos GIFs")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--escala", type=int, default=1)
    parser.add_argument("--largura-traco", type=int, choices=(1, 4), default=4,
                        help="4 para PNG em pixels físicos, 1 para PNG em traços lógicos")
    args = parser.parse_args()
    if sum(map(bool, (args.pngs, args.galeria, args.ciclos_galeria))) != 1:
        parser.error("Informe os PNGs individuais, --galeria ou --ciclos-galeria.")
    if args.escala < 1:
        parser.error("--escala deve ser positiva.")
    if any(path.resolve() == args.output.resolve() for path in args.pngs):
        parser.error("--output deve ser diferente dos arquivos de entrada.")
    gm = shutil.which("gm")
    if not gm:
        parser.error("Instale GraphicsMagick (gm) para ler PNGs.")
    try:
        if args.ciclos_galeria:
            source = compiled_gallery_cycles(args.ciclos_galeria, gm=gm)
            args.output.write_text(source, encoding="ascii")
            print(f"{args.output} — banco com 16 ciclos compilados")
            return
        if args.galeria:
            count = compile_gallery(args.galeria, args.output, gm=gm)
            print(f"{args.output} — {count} quadros distribuídos em bancos 6809")
            return
        source = source_data(args.pngs, scale=args.escala, stroke_width=args.largura_traco, gm=gm)
        args.output.write_text(source, encoding="ascii")
    except (OSError, ValueError) as error:
        parser.error(str(error))
    print(f"{args.output} — {len(args.pngs)} rotinas 6809")


if __name__ == "__main__":
    main()
