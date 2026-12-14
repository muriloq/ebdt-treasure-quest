#!/usr/bin/env python3
"""Reconstrói vistas estáticas dos registros de tela e gera um catálogo HTML."""

import argparse
from dataclasses import dataclass
import json
from pathlib import Path

from ..gerar_atlas import (
    BLINKING_WALL_FRAMES, CARAPEBA_GRAPHICS, CLOUD_BASE, CLOUD_NAMES, CREATURE_NAMES, CREATURES_START,
    DOCS, GLYPHS, LAKE_CROCODILE_START, cloud_frame,
    MOVEMENTS_START, RAM_BASE, TREASURE_NAMES, TREASURES_START,
    Frame, creature_frames, read, split_cells, treasure_frames,
)

CATALOG_DIR = Path(__file__).resolve().parent

WIDTH = 32
HEIGHT = 22
STRIDE = WIDTH + 1
ROOM_COUNT = 314
RECORD_SIZE = 10
ROOM_BASE = 0x6D88
FLOOR_BASE = 0x6B8B

# Endereços dos dados usados pela prévia, conferidos na listagem de 2019.
ADDRESSES_2019 = {
    0x4997: 0x7AA6, 0x4D93: 0x7AC7,
    ROOM_BASE: 0x8C38, FLOOR_BASE: 0x8A3B, CLOUD_BASE: 0x853B,
    CREATURES_START: 0x7F53, MOVEMENTS_START: 0x829D, TREASURES_START: 0x83DF,
    0x517A: 0x7C15, 0x5562: 0x7D06, 0x56D0: 0x7D2A, 0x581E: 0x7D4C,
    0x59C4: 0x7D79, 0x59EA: 0x7D9F, 0x5B1F: 0x7DC5, 0x5CE4: 0x7DF6,
    0x5DBE: 0x7ED0, 0x5DC6: 0x7ED8, 0x5DD2: 0x7EE4,
    0x5F02: 0x7EF2, 0x5F22: 0x7F12, 0x5F4E: 0x7F3E,
}

# Glifos alfanuméricos da ROM ZX81 em $1E00. Cada grupo contém as seis
# linhas internas de um glifo, com uma linha em branco antes e depois.
ALPHANUMERIC = """
3C 46 4A 52 62 3C   18 28 08 08 08 3E   3C 42 02 3C 40 7E
3C 42 0C 02 42 3C   08 18 28 48 7E 08   7E 40 7C 02 42 3C
3C 40 7C 42 42 3C   7E 02 04 08 10 10   3C 42 3C 42 42 3C
3C 42 42 3E 02 3C   3C 42 42 7E 42 42   7C 42 7C 42 42 7C
3C 42 40 40 42 3C   78 44 42 42 44 78   7E 40 7C 40 40 7E
7E 40 7C 40 40 40   3C 42 40 4E 42 3C   42 42 7E 42 42 42
3E 08 08 08 08 3E   02 02 02 42 42 3C   44 48 70 48 44 42
40 40 40 40 40 7E   42 66 5A 42 42 42   42 62 52 4A 46 42
3C 42 42 42 42 3C   7C 42 42 7C 40 40   3C 42 42 52 4A 3C
7C 42 42 7C 44 42   3C 40 3C 02 42 3C   FE 10 10 10 10 10
42 42 42 42 42 3C   42 42 42 42 24 18   42 42 42 42 5A 24
42 24 18 18 24 42   82 44 28 10 10 10   7E 04 08 10 20 7E
"""
FONT = {
    **GLYPHS,
    0x16: bytes.fromhex("00 00 00 00 3E 00 00 00"),
    **{0x1C + index: b"\0" + row + b"\0"
       for index, row in enumerate(split_cells(bytes.fromhex(ALPHANUMERIC), 6))},
}


def coordinate(offset):
    """O D_FILE começa com $76. Depois vêm 32 células e $76 por linha."""
    y, x = divmod(offset - 1, STRIDE)
    return x, y


@dataclass(frozen=True)
class Room:
    number: int
    record: bytes

    @property
    def special(self):
        attributes = self.record[4]
        return 0 if attributes & 0xC0 else attributes & 0x1F

    @property
    def creatures(self):
        movement = self.record[2]
        return [
            (value & 15, value >> 4, index >= 2, (movement & 15) if index >= 2 else (movement >> 4))
            for index, value in enumerate((*self.record[:2], *self.record[8:]))
            if value & 15
        ]

    def describe(self, address, frames, *, floor_shades=("cinza", "preto"), lake_shades=("cinza", "preto")):
        _, _, _, lake_treasure, overhead, platforms, floor, obstacles, _, _ = self.record
        features = []

        def add(kind, text):
            features.append((kind, text))

        mask = floor & 127
        color = floor_shades[bool(floor & 128)]
        add("chao", f"Máscara {mask:03} · {color}" if mask else f"Buraco móvel · chão {color}")
        if not mask:
            add("buraco-movel", "Abre e fecha no centro")
        if platforms & 0xC0:
            direction = "esquerda" if platforms & 128 else "direita"
            add("rotacao", f"Chão gira à {direction}")
        cloud = None
        if overhead & 0xC0:
            cloud = overhead & 31
            mode = ("", "paradas", "à esquerda", "à direita")[overhead >> 6]
            shade = "pretas" if overhead & 32 else "cinza"
            add("nuvens", f"Padrão {cloud:02} · {CLOUD_NAMES[cloud]} · {shade} · {mode}")
        elif overhead & 24:
            count = (overhead >> 3) & 3
            regions = ", ".join("baixo" if overhead & (4 >> i) else "cima" for i in range(count))
            add("aranhas", f"{count} · da esquerda para a direita: {regions}")
        elif self.special in (4, 5):
            add("esmagadoras", f"Cinco paredes · {'cima' if self.special == 4 else 'baixo'}")
        elif self.special == 7:
            add("final", "Caveira · Parabéns. Chegaste ao fim do jogo.")

        if lake_treasure & 128:
            shade = lake_shades[bool(lake_treasure & 64)]
            region = "baixo" if lake_treasure & 32 else "cima"
            add("lago", f"{shade.capitalize()} · {region}")
        if lake_treasure & 7:
            region = "baixo" if lake_treasure & 8 else "cima"
            add("tesouro", f"{TREASURE_NAMES[lake_treasure & 7]} · {region}")
        if platforms & 32:
            add("elevador", "Começa embaixo" if platforms & 16 else "Começa em cima")
        if platforms & 15:
            sides = ("superior esquerda", "superior direita", "inferior esquerda", "inferior direita")
            add("paredes", ", ".join(side for index, side in enumerate(sides) if platforms & (8 >> index)))
        if obstacles & 3:
            add("jacares", f"{obstacles & 3}")
        if obstacles & 4:
            add("corda", "Presente")
        if obstacles & 8:
            add("carapeba", "Presente")
        if obstacles & 64:
            add("piscantes", f"{3 if obstacles & 16 else 2} · {'baixo' if obstacles & 32 else 'cima'}")
        if obstacles & 128:
            add("buraco-piscante", "Faixa central do chão")

        return {
            "id": self.number,
            "address": f"${address:04X}",
            "record": self.record.hex(" ").upper(),
            "treasure": lake_treasure & 7,
            "cloud": cloud,
            "creatures": [
                [kind, "baixo" if lower else "cima", 2 * position + 1, motion,
                 f"${frames[kind - 1].address:04X}"]
                for kind, position, lower, motion in self.creatures
            ],
            "features": features,
        }


class Preview:
    def __init__(self, snapshot, addresses):
        self.snapshot = snapshot
        self.addresses = addresses
        groups = creature_frames(snapshot, start=self.address(CREATURES_START), end=self.address(MOVEMENTS_START))
        self.creatures = [frames[0] for frames in groups]
        self.treasures = treasure_frames(snapshot, start=self.address(TREASURES_START))
        self.sprites = {address: self.read_frame(self.address(address)) for address in (
            0x56D0, LAKE_CROCODILE_START, *CARAPEBA_GRAPHICS,
            BLINKING_WALL_FRAMES[0], 0x5CE4, 0x5DBE, 0x5DC6, 0x5DD2, 0x5F02, 0x5F22)}

    def address(self, original_address):
        return self.addresses.get(original_address, original_address)

    def read_frame(self, address):
        width, height = read(self.snapshot, address, 2)
        cells = read(self.snapshot, address + 2, width * height)
        return Frame(address, split_cells(cells, width)[::-1])

    def put(self, x, y, code, role):
        self.grid[y][x] = code
        self.roles[y][x] = role

    def row(self, offset, cells, role):
        x, y = coordinate(offset)
        if 0 <= y < HEIGHT and x < WIDTH:
            for index, code in enumerate(cells):
                self.put((x + index) % WIDTH, y, code, role)

    def sprite(self, offset, frame, role):
        for index, cells in enumerate(reversed(frame.rows)):
            self.row(offset - index * STRIDE, cells, role)

    def numbered_creature(self, offset, kind):
        self.sprite(offset, self.creatures[kind - 1], "criatura")

    def lake_crocodile(self, offset):
        self.sprite(offset, self.sprites[LAKE_CROCODILE_START], "jacare")

    def treasure(self, offset, kind):
        self.sprite(offset, self.treasures[kind - 1], "tesouro")

    def blinking_wall(self, offset):
        self.sprite(offset, self.sprites[BLINKING_WALL_FRAMES[0]], "parede")

    def clouds_and_floor(self, overhead, floor):
        if overhead & 0xC0:
            frame = cloud_frame(self.snapshot, overhead & 31, dark=bool(overhead & 32), start=self.address(CLOUD_BASE))
            for y, row in enumerate(frame.rows):
                self.row(1 + y * STRIDE, row, "nuvens")
        color = 0x80 if floor & 128 else 0x88
        mask = floor & 127
        floor_mask = read(self.snapshot, self.address(FLOOR_BASE) + (mask - 1) * 4, 4) if mask else b"\xff" * 4
        floor_row = bytes(color if byte & (1 << bit) else 0 for byte in floor_mask for bit in range(7, -1, -1))
        self.row(0x1AE, floor_row, "borda_chao")
        self.row(0x1AE + STRIDE, floor_row, "chao")

    def lake(self, attributes):
        lower = attributes & 32
        solid = 0x80 if attributes & 64 else 8
        _, y = coordinate(0x253 if lower else 0x1F0)
        for y_fill in range(y, HEIGHT):
            self.row(1 + y_fill * STRIDE, bytes((solid,)) * WIDTH, "agua")
        _, top = coordinate(0x211 if lower else 0x1AE)
        palette = (0, solid, 0x83 if solid == 0x80 else 9, 0x83 if solid == 0x80 else 9)
        waves = bytes(palette[(byte >> shift) & 3] for byte in read(self.snapshot, self.address(0x5562), 4)
                      for shift in (6, 4, 2, 0))
        preserve = {0x80, 0x88} if solid == 0x80 else {0x88}
        for row in range(2):
            for column in range(WIDTH):
                if self.grid[top + row][column] not in preserve:
                    self.put(column, top + row, waves[row * 8 + column % 8], "ondas")

    def spiders(self, attributes):
        count = (attributes >> 3) & 3
        if not count:
            return
        origin, stride = {1: (0x10, 0), 2: (0x0A, 0x0D), 3: (7, 0x0A)}[count]
        step, = read(self.snapshot, self.address(0x5F4E), 1)
        for index in range(count):
            offset = origin + index * stride
            length = step + (9 if attributes & (4 >> index) else 0)
            self.spider(offset, length)

    def spider(self, offset, length):
        for row in range(length):
            self.row(offset + row * STRIDE, (0x85,), "corda")
        body = offset + length * STRIDE + 0x81
        self.sprite(body, self.sprites[0x5F22], "criatura")
        self.sprite(body + 2 * STRIDE, self.sprites[0x5F02], "criatura")

    def rope(self):
        offset = 0x0B
        pointer = self.address(0x517A)
        moves = (0, 1, STRIDE + 1, STRIDE, STRIDE - 1, -1)
        while True:
            code, = read(self.snapshot, pointer, 1)
            if code & 128:
                break
            offset += moves[code >> 4]
            nibble = code & 15
            self.row(offset, ((nibble & 7) | ((nibble & 8) << 4),), "corda")
            pointer += 1

    def elevator(self, lower):
        offset = 0x1BC + (0x129 if lower else 0)
        x, y = coordinate(offset)
        if not lower:
            if self.grid[y][x + 4] in (0x80, 0x88):
                self.put(x + 3, y, self.grid[y][x + 4], self.roles[y][x + 4])
            if self.grid[y][x - 2] in (0x80, 0x88):
                self.put(x - 1, y, self.grid[y][x - 2], self.roles[y][x - 2])
        self.row(offset, (0x94, 0x96, 0x94), "elevador")
        for y in range(y + 1, HEIGHT):
            self.put(x + 1, y, 0x83, "elevador")

    def crushers(self, lower, solid):
        ceiling_height = 11 if lower else 2
        for row in range(ceiling_height):
            self.row(1 + row * STRIDE, bytes((solid,)) * WIDTH, "esmagadora")
        origin = 0x172 if lower else 0x49
        # A primeira fase usa os passos 12 e 1 alternados, em cinco faixas de quatro colunas.
        for column in range(5):
            extended = column % 2 == 0
            tip = origin + column * 4 + (11 * STRIDE if extended else 0)
            x, y = coordinate(tip)
            if y < HEIGHT:
                value = self.grid[y][x] if extended else 0
                role = self.roles[y][x] if extended else "esmagadora"
                self.row(tip, (value,) * 4, role)
            for row in range(min(y, HEIGHT) - 1, ceiling_height - 1, -1):
                if self.grid[row][x] == solid:
                    break
                self.row(1 + x + row * STRIDE, (solid,) * 4, "esmagadora")

    def skull(self):
        self.sprite(0x109, self.sprites[0x5CE4], "caveira")
        self.row(0x13E, (3, 1), "caveira")
        self.sprite(0x154, self.sprites[0x5DBE], "caveira")
        self.row(0x19E, (0x87,), "caveira")
        self.sprite(0x1C0, self.sprites[0x5DC6], "caveira")
        self.sprite(0x1DB, self.sprites[0x5DD2], "caveira")

    def draw(self, room):
        _, _, _, lake_treasure, overhead, platforms, floor, obstacles, _, _ = room.record
        self.grid = [bytearray(WIDTH) for _ in range(HEIGHT)]
        self.roles = [["fundo"] * WIDTH for _ in range(HEIGHT)]
        self.clouds_and_floor(overhead, floor)
        if lake_treasure & 128:
            self.lake(lake_treasure)
        if obstacles & 8:
            carapeba = CARAPEBA_GRAPHICS[bool(lake_treasure & 64)]
            self.sprite(0x2CD if lake_treasure & 32 else 0x28B,
                        self.sprites[carapeba], "carapeba")
        if obstacles & 128:
            self.row(0x1B3, bytes((0x88 if floor & 128 else 0x80,)) * 22, "chao")
        if platforms & 32:
            self.elevator(platforms & 16)
        if not overhead & 0xC0:
            self.spiders(overhead)
        if obstacles & 4:
            self.rope()
        crocodiles = obstacles & 3
        if crocodiles:
            offset, step = {1: (0x1FE, 0), 2: (0x1F9, 9), 3: (0x1F6, 8)}[crocodiles]
            for index in range(crocodiles):
                self.lake_crocodile(offset + index * step)
        for index, offset in enumerate((0x18E, 0x1A8, 0x2B7, 0x2D1)):
            if platforms & (8 >> index):
                self.sprite(offset, self.sprites[0x56D0], "parede")
        if obstacles & 64:
            count = 3 if obstacles & 16 else 2
            offset = (0x193 if count == 3 else 0x197) + (0x129 if obstacles & 32 else 0)
            for index in range(count):
                for segment in range(3):
                    self.blinking_wall(offset + index * 8 - segment * 2 * STRIDE)
        if room.special in (4, 5):
            self.crushers(room.special == 5, 0x80 if overhead & 32 else 8)
        if lake_treasure & 7:
            self.treasure(0x2D0 if lake_treasure & 8 else 0x1A7, lake_treasure & 7)
        for kind, position, lower, _ in room.creatures:
            offset = 0x18D + 2 * position + (0x129 if lower else 0)
            self.numbered_creature(offset, kind)
        if room.special == 7:
            self.skull()
        return b"".join(self.grid)


def generate_rooms(snapshot, addresses):
    preview = Preview(snapshot, addresses)
    records = []
    for number in range(ROOM_COUNT):
        address = preview.address(ROOM_BASE) + number * RECORD_SIZE
        room = Room(number, read(snapshot, address, RECORD_SIZE))
        item = room.describe(address, preview.creatures)
        records.append(item)
    return records


def write_catalog(output, data, *, title, docs_path, gallery, links, note):
    template = (CATALOG_DIR / "catalogo_telas_template.html").read_text(encoding="utf-8")
    navigation = "\n    ".join(f'<a href="{url}">{name}</a>' for url, name in links)
    zx81_support = ""
    if "zx81" in data:
        zx81_support = """<script src="render_zx81.js"></script>
<link rel="prefetch" href="../../golden/ebdt.p" id="snapshot-original">
<link rel="prefetch" href="../../golden/ebdt2019.p" id="snapshot-2019">"""
    fields = {
        "SUPORTE ZX81": zx81_support,
        "TITULO DO CATALOGO": title,
        "DOCS DO CATALOGO": docs_path,
        "GALERIA DO CATALOGO": gallery,
        "NAVEGACAO DO CATALOGO": navigation,
        "NOTA DO CATALOGO": note,
        "EDICOES DO CATALOGO": "\n        ".join(
            f'<option value="{key}">{label}</option>'
            for key, label in data.get("editionNames", {"original": "Original", "2019": "2019"}).items()
        ),
        "DADOS DO CATALOGO": json.dumps(data, ensure_ascii=False, separators=(",", ":")),
    }
    for key, value in fields.items():
        template = template.replace(f"<!-- {key} -->", value)
    output.write_text(template, encoding="utf-8")


def generate(original, revision, output):
    data = {"width": WIDTH, "height": HEIGHT, "font": {code: list(rows) for code, rows in FONT.items()},
            "creatureNames": CREATURE_NAMES, "treasureNames": TREASURE_NAMES,
            "editions": {"original": generate_rooms(original, {}), "2019": generate_rooms(revision, ADDRESSES_2019)},
            "zx81": {
                key: {"base": RAM_BASE, "addresses": addresses, "creatures": [
                    frame.address for frame in Preview(snapshot, addresses).creatures
                ]}
                for key, snapshot, addresses in (("original", original, {}), ("2019", revision, ADDRESSES_2019))
            }}
    write_catalog(
        output, data, title="Catálogo de telas", docs_path="..", gallery="../atlas/Criaturas.html",
        links=(("../../CoCo/sg24/Catalogo_telas.html", "Telas CoCo SG24"),
               ("../../CoCo/sg24/criaturas/Criaturas.html", "Criaturas e tesouros do CoCo")),
        note="O navegador lê o snapshot .p da edição escolhida e compõe as 22 linhas da área de jogo.",
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=CATALOG_DIR / "Catalogo_telas.html")
    args = parser.parse_args()
    original = (DOCS.parent / "golden" / "ebdt.p").read_bytes()
    revision = (DOCS.parent / "golden" / "ebdt2019.p").read_bytes()
    generate(original, revision, args.output)


if __name__ == "__main__":
    main()
