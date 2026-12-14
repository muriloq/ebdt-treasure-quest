#!/usr/bin/env python3
"""Prepara o alien azul e renderiza a capa PMODE 4 com as legendas do jogo."""

from argparse import ArgumentParser
from pathlib import Path
from struct import pack
from zlib import compress, crc32

HERE = Path(__file__).resolve().parent
WIDTH, HEIGHT = 256, 192
STRIDE = WIDTH // 8
# A ordem dos pares corresponde à conversão final com --swap.
PALETTE = (b"\0\0\0", b"\0\x80\xff", b"\xff\x80\0", b"\xff\xff\xff")
# Fonte de 3×5 pontos. Cada ponto ocupa um par de pixels da mesma cor.
FONTE = {
    " ": "00000", ":": "02020", "A": "25755", "B": "65656",
    "C": "34443", "D": "65556", "E": "74647", "I": "72227", "J": "11152",
    "L": "44447", "M": "57755", "N": "57555", "O": "25552",
    "P": "65644", "R": "65655", "S": "74717", "T": "72222",
    "U": "55552",
}
PARES_BRANCOS = (0x00, 0x03, 0x0C, 0x0F, 0x30, 0x33, 0x3C, 0x3F)


def com_alien_azul(bitmap):
    if len(bitmap) != STRIDE * HEIGHT:
        raise ValueError("Bitmap PMODE 4 deve ter 6.144 bytes.")
    result = bytearray(bitmap)
    # Figura à direita, acima do pedestal. O título termina na linha 47.
    for y in range(48, 80):
        for x in range(214, 252, 2):
            index = y * STRIDE + x // 8
            shift = 6 - x % 8
            if (result[index] >> shift) & 3 == 2:
                result[index] ^= 3 << shift  # 10 (laranja) → 01 (azul)
    return bytes(result)


def legendar_capa(bitmap):
    if len(bitmap) != STRIDE * HEIGHT:
        raise ValueError("Bitmap PMODE 4 deve ter 6.144 bytes.")
    capa = bytearray(bitmap)
    # A faixa acaba antes do escorpião no canto inferior direito.
    largura = 176
    bytes_faixa = largura // 8
    for y in range(173, HEIGHT):
        inicio = y * STRIDE
        capa[inicio:inicio + bytes_faixa] = bytes(bytes_faixa)
    textos = (
        (174, "MUSICA: PEDRO PIMENTA"),
        (180, "ARTE: BITNAMIC"),
        (186, "RESET: LETRAS LARANJA"),
    )
    for y, texto in textos:
        margem = (largura // 2 - (4 * len(texto) - 1)) // 2 * 2
        for linha, glifos in enumerate(zip(*(FONTE[c] for c in texto))):
            pixels = 0
            for glifo in glifos:
                pixels = (pixels << 8) | PARES_BRANCOS[int(glifo)]
            inicio = (y + linha) * STRIDE
            capa[inicio:inicio + bytes_faixa] = (pixels << margem).to_bytes(bytes_faixa, "big")
    return bytes(capa)


def render_png(bitmap, path, *, color):
    def chunk(kind, data):
        return pack(">I", len(data)) + kind + data + pack(">I", crc32(kind + data))

    rows = []
    for y in range(HEIGHT):
        row = bitmap[y * STRIDE:(y + 1) * STRIDE]
        if color:
            pixels = b"".join(PALETTE[(byte >> shift) & 3] * 2 for byte in row for shift in (6, 4, 2, 0))
        else:
            pixels = bytes(255 if byte & (1 << bit) else 0 for byte in row for bit in range(7, -1, -1))
        rows.append(b"\0" + pixels)
    header = pack(">IIBBBBB", WIDTH, HEIGHT, 8, 2 if color else 0, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", compress(b"".join(rows))) + chunk(b"IEND", b""))


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("entrada", type=Path, help="bitmap PMODE 4 gerado com --swap")
    parser.add_argument("--output", type=Path, default=HERE, help="diretório de saída")
    args = parser.parse_args()
    bitmap = com_alien_azul(args.entrada.read_bytes())
    (args.output / "ebdt-alien-azul.raw").write_bytes(bitmap)
    capa = legendar_capa(bitmap)
    render_png(capa, args.output / "ebdt-alien-azul_artifact.png", color=True)
    render_png(capa, args.output / "ebdt-alien-azul_mono.png", color=False)
