#!/usr/bin/env python3
import argparse
from itertools import product
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps


def srgb_to_linear(rgb):
    rgb = np.asarray(rgb, dtype=np.float32) / 255.0
    return np.where(
        rgb <= 0.04045,
        rgb / 12.92,
        ((rgb + 0.055) / 1.055) ** 2.4,
    )


def linear_to_srgb(rgb):
    rgb = np.clip(rgb, 0.0, 1.0)
    encoded = np.where(
        rgb <= 0.0031308,
        rgb * 12.92,
        1.055 * rgb ** (1.0 / 2.4) - 0.055,
    )
    return np.clip(np.rint(encoded * 255), 0, 255).astype(np.uint8)


def build_patterns(palette):
    """
    Um bloco físico 4x2 contém quatro pares de bits:

        A A  B B
        C C  D D

    A, B, C e D representam cores por artefatos, não bits.
    Cada índice vira depois um par real: 00, 01, 10 ou 11.
    """
    patterns = np.array(
        list(product(range(4), repeat=4)), dtype=np.uint8
    ).reshape(-1, 2, 2)

    linear_palette = srgb_to_linear(palette)
    samples = linear_palette[patterns]
    means = samples.mean(axis=(1, 2))

    # Prefere, em empates de mistura, padrões menos contrastantes
    # entre as duas linhas. Favorece texturas alternadas.
    row_means = samples.mean(axis=2)
    row_penalty = np.sum(
        (row_means[:, 0] - row_means[:, 1]) ** 2, axis=1
    )
    order = np.argsort(row_penalty, kind="stable")

    patterns = patterns[order]
    means = means[order]

    # Vários arranjos possuem a mesma média RGB.
    # Mantém apenas um representante de cada mistura.
    keys = np.round(means, 6)
    _, unique = np.unique(keys, axis=0, return_index=True)
    unique = np.sort(unique)

    return patterns[unique], means[unique]


def load_image(filename):
    with Image.open(filename) as original:
        image = ImageOps.exif_transpose(original).convert("RGBA")
        background = Image.new("RGBA", image.size, "white")
        image = Image.alpha_composite(background, image).convert("RGB")

    if image.size != (256, 192):
        raise ValueError(
            f"A imagem deve ter 256x192 pixels; "
            f"recebido {image.width}x{image.height}."
        )

    return np.asarray(image, dtype=np.uint8)


def dither_blocks(paired, patterns, means, linear_palette, weights, dither, detail):
    # Grade de 96x64 blocos; cada bloco contém 2x2 pares.
    cells = paired.reshape(96, 2, 64, 2, 3)
    cells = cells.transpose(0, 2, 1, 3, 4).copy()
    targets = cells.mean(axis=(2, 3))
    work = targets.copy()

    # Forma local de cada padrão, descontando sua média.
    pattern_shapes = (
        linear_palette[patterns] - means[:, None, None, :]
    )

    pair_indices = np.empty((192, 128), dtype=np.uint8)
    mixed_preview = np.empty((96, 64, 3), dtype=np.float32)

    for by in range(96):
        direction = 1 if by % 2 == 0 else -1
        columns = range(64) if direction == 1 else range(63, -1, -1)

        for bx in columns:
            target = np.clip(work[by, bx], 0.0, 1.0)

            mean_error = np.sum(
                (means - target) ** 2 * weights, axis=1
            )

            # Favorece padrões que acompanham detalhes locais,
            # além de aproximarem a cor média do bloco.
            local_shape = cells[by, bx] - targets[by, bx]
            shape_error = np.mean(
                np.sum(
                    (pattern_shapes - local_shape) ** 2 * weights,
                    axis=-1,
                ),
                axis=(1, 2),
            )

            score = mean_error + detail * shape_error
            selected = int(np.argmin(score))

            y = by * 2
            x = bx * 2
            pair_indices[y:y + 2, x:x + 2] = patterns[selected]
            mixed_preview[by, bx] = means[selected]

            error = (target - means[selected]) * dither

            neighbors = (
                (bx + direction, by,     7 / 16),
                (bx - direction, by + 1, 3 / 16),
                (bx,             by + 1, 5 / 16),
                (bx + direction, by + 1, 1 / 16),
            )

            for nx, ny, fraction in neighbors:
                if 0 <= nx < 64 and 0 <= ny < 96:
                    work[ny, nx] += error * fraction

    return pair_indices, mixed_preview


def convert(filename, output, swap=False, dither=1.0, detail=0.25,
            no_blue=False):
    rgb = load_image(filename)

    # Os índices correspondem aos pares 00, 01, 10 e 11.
    palette = np.array([
        [0,   0,   0],
        [255, 128, 0],
        [0,   128, 255],
        [255, 255, 255],
    ], dtype=np.uint8)

    if swap:
        palette[[1, 2]] = palette[[2, 1]]

    patterns, means = build_patterns(palette)
    if no_blue:
        blue_index = 1 if swap else 2
        allowed = ~np.any(patterns == blue_index, axis=(1, 2))
        patterns, means = patterns[allowed], means[allowed]
    linear_palette = srgb_to_linear(palette)
    weights = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)

    # Reduz cada par horizontal à sua média em luz linear.
    paired = srgb_to_linear(rgb).reshape(192, 128, 2, 3).mean(axis=2)
    if dither == 0:
        # Cada par usa a cor disponível mais próxima, sem padrões de mistura.
        solid = np.all(patterns == patterns[:, :1, :1], axis=(1, 2))
        patterns, means = patterns[solid], means[solid]
        errors = np.sum((paired[:, :, None, :] - means) ** 2 * weights, axis=-1)
        pair_indices = patterns[np.argmin(errors, axis=-1), 0, 0]
        mixed_preview = linear_palette[pair_indices].reshape(96, 2, 64, 2, 3).mean(axis=(1, 3))
    else:
        pair_indices, mixed_preview = dither_blocks(
            paired, patterns, means, linear_palette, weights, dither, detail,
        )

    # Quatro pares de bits por byte, da esquerda para a direita.
    groups = pair_indices.reshape(192, 32, 4)
    packed = (
        (groups[:, :, 0] << 6)
        | (groups[:, :, 1] << 4)
        | (groups[:, :, 2] << 2)
        | groups[:, :, 3]
    ).astype(np.uint8)

    raw = packed.tobytes()
    assert len(raw) == 6144

    prefix = Path(output)
    prefix.parent.mkdir(parents=True, exist_ok=True)

    def save_png(suffix, array):
        path = Path(str(prefix) + suffix + ".png")
        Image.fromarray(array).save(path)
        return path

    raw_path = Path(str(prefix) + ".raw")
    raw_path.write_bytes(raw)

    # Mostra os pares coloridos sem simular o sinal composto.
    artifact = np.repeat(palette[pair_indices], 2, axis=1)
    artifact_path = save_png("_artifact", artifact)

    # Mostra apenas a média estimada de cada bloco.
    mixed = linear_to_srgb(mixed_preview)
    mixed = np.repeat(np.repeat(mixed, 2, axis=0), 4, axis=1)
    mixed_path = save_png("_mixed", mixed)

    # Bits exatos gravados no bitmap.
    bits = np.unpackbits(packed, axis=1, bitorder="big")
    mono_path = save_png("_mono", bits * np.uint8(255))

    # Amostras dos padrões efetivamente disponíveis ao conversor.
    columns = 8
    rows = (len(patterns) + columns - 1) // columns
    chart = np.full((rows * 32, columns * 64, 3), 48, dtype=np.uint8)

    for i, pattern in enumerate(patterns):
        tile = np.repeat(palette[pattern], 2, axis=1)
        tile = np.repeat(np.repeat(tile, 12, axis=0), 12, axis=1)
        y = (i // columns) * 32 + 4
        x = (i % columns) * 64 + 8
        chart[y:y + 24, x:x + 48] = tile

    chart_path = save_png("_patterns", chart)

    print(f"Amostras da paleta: {len(patterns)}")
    print(f"Bitmap: {raw_path} ({len(raw)} bytes)")
    print(f"Pares coloridos: {artifact_path}")
    print(f"Média estimada dos blocos: {mixed_path}")
    print(f"Bits monocromáticos: {mono_path}")
    print(f"Catálogo de padrões: {chart_path}")


def main():
    parser = argparse.ArgumentParser(
        description=(
            "Converte imagem 256x192 para PMODE 4 usando "
            "blocos físicos 4x2 e dithering entre blocos."
        )
    )
    parser.add_argument("input", help="Imagem de entrada em 256x192")
    parser.add_argument(
        "-o", "--output", default="coco",
        help="Prefixo das saídas (padrão: coco)"
    )
    parser.add_argument(
        "--swap", action="store_true",
        help="Troca a associação de azul/laranja aos pares de bits"
    )
    parser.add_argument(
        "--no-blue", action="store_true",
        help="Usa apenas padrões de preto, laranja e branco"
    )
    parser.add_argument(
        "--dither", type=float, default=0.8,
        help="Intensidade do dithering (padrão: 0.8). Zero usa cores sólidas por par de pixels."
    )
    parser.add_argument(
        "--detail", type=float, default=0.25,
        help="Peso dos detalhes locais: 0 a 1 (padrão: 0.25)"
    )
    args = parser.parse_args()

    for name in ("dither", "detail"):
        if not 0 <= getattr(args, name) <= 1:
            parser.error(f"--{name} deve estar entre 0 e 1")

    try:
        convert(
            args.input,
            args.output,
            swap=args.swap,
            dither=args.dither,
            detail=args.detail,
            no_blue=args.no_blue,
        )
    except (OSError, ValueError) as exc:
        parser.exit(1, f"Erro: {exc}\n")


if __name__ == "__main__":
    main()
