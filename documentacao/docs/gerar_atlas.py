#!/usr/bin/env python3
"""Extrai os quadros de Em Busca dos Tesouros e escreve o atlas em Markdown e PNG."""

import argparse
from dataclasses import dataclass
from pathlib import Path
import struct
import zlib

DOCS = Path(__file__).resolve().parent
RAM_BASE = 0x4009
CREATURES_START = 0x5FFF
MOVEMENTS_START = 0x6349
TREASURES_START = 0x64AA
CLOUD_BASE = 0x668B
WALK_START = {"direita": 0x4D93, "esquerda": 0x4DB7}
SPIDER_MOUTHS = (0x5F02, 0x5F12)
SPIDER_BODY = 0x5F22
SPIDER_MOVEMENT = 0x5F4E
CARAPEBA_GRAPHICS = (0x59C4, 0x59EA)
LAKE_CROCODILE_START = 0x581E
BLINKING_WALL_FRAMES = (0x5B1F, 0x5B27, 0x5B30)

# Identificações fornecidas pelo usuário, com a grafia do apêndice da edição
# Atari quando disponível.
CREATURE_NAMES = {
    0: "Kid K. Sador",
    1: "Pedra Rolante",
    2: "Pedra Rolante Gigante",
    3: "Fogueira",
    4: "Cobra Pula-Pula",
    5: "Escorpião Pinel",
    6: "Fóssil de Crânio de Jacaré",
    7: "Kanibal K. Beção",
    8: "Jacaré",
    9: "Invasor Cachaceiro do Espaço",
    10: "Peixe Rastejante",
    11: "Alien Misterioso",
    12: "Celulóide",
    13: "Pinheiro Voador",
    14: "Máscara Giratória Mística",
    15: "Carrapicho Venenoso",
}

# Tela «Tipos de tesouros» das duas edições, com a acentuação restaurada.
TREASURE_NAMES = {
    1: "Moeda de prata",
    2: "Saco de dinheiro",
    3: "Baú de joias",
    4: "Moeda de ouro",
    5: "Medalhão de brilhantes",
    6: "Cédula valiosa",
    7: "Arca preciosa",
}

# Nomes sugeridos pelo formato. O caderno identifica os padrões por número.
CLOUD_NAMES = (
    "Estalactites irregulares", "Serra de quatro pontas", "Zigue-zague largo", "Ameias invertidas",
    "Três nuvens", "Volutas duplas", "Quatro nuvens alternadas", "Âncoras estilizadas",
    "Pingentes retos", "Fachadas com janelas", "Lanternas penduradas", "Garras penduradas",
    "Galhos entrelaçados", "Taças espelhadas", "Nuvem alongada", "Nuvens espalhadas",
    "Medalhões pendurados", "Cerca de ripas", "Espirais quadradas", "Losangos pendurados",
    "Muro de tijolos", "Grade de ganchos", "Corrente de anéis", "Pontilhado",
    "Escadas penduradas", "Tabuleiro de xadrez", "Labirinto em degraus", "Labirinto espelhado",
    "Friso em T", "Horizonte de prédios", "Corrente de losangos", "Assinatura Tadeu",
)

# Linhas de 8 pixels dos glifos usados no atlas, da tabela da ROM em $1E00.
# https://retroisle.com/sinclair/zx81/Technical/Firmware/ZX81-ROMdisassembly.php
MOSAICS = (
    (0x00, 0x00), (0xF0, 0x00), (0x0F, 0x00), (0xFF, 0x00),
    (0x00, 0xF0), (0xF0, 0xF0), (0x0F, 0xF0), (0xFF, 0xF0),
)
CHECKER = bytes((0xAA, 0x55)) * 2
GLYPHS = {
    **{code: bytes((top,)) * 4 + bytes((bottom,)) * 4
       for code, (top, bottom) in enumerate(MOSAICS)},
    0x08: CHECKER * 2,
    0x09: bytes(4) + CHECKER,
    0x0A: CHECKER + bytes(4),
    0x0B: bytes.fromhex("00 24 24 00 00 00 00 00"),
    0x0D: bytes.fromhex("00 08 3E 28 3E 0A 3E 08"),
    0x14: bytes.fromhex("00 00 00 3E 00 3E 00 00"),
    0x15: bytes.fromhex("00 00 08 08 3E 08 08 00"),
    0x17: bytes.fromhex("00 00 14 08 3E 08 14 00"),
    0x1B: bytes.fromhex("00 00 00 00 00 18 18 00"),
}


@dataclass(frozen=True)
class Frame:
    address: int
    rows: tuple[bytes, ...]

    @property
    def dimensions(self):
        return len(self.rows[0]), len(self.rows)


def read(snapshot, address, size):
    start = address - RAM_BASE
    if start < 0 or start + size > len(snapshot):
        raise ValueError(f"Leitura fora do snapshot em ${address:04X}")
    return snapshot[start:start + size]


def split_cells(cells, width):
    return tuple(cells[offset:offset + width] for offset in range(0, len(cells), width))


def read_frame(snapshot, address, *, max_dimension=4):
    width, height = read(snapshot, address, 2)
    if not (1 <= width <= max_dimension and 1 <= height <= max_dimension):
        raise ValueError(f"Dimensões inesperadas em ${address:04X}")
    cells = read(snapshot, address + 2, width * height)
    return Frame(address, split_cells(cells, width)[::-1])


def spider_frames(snapshot, *, offset=0):
    body = read_frame(snapshot, SPIDER_BODY + offset, max_dimension=7)
    return [
        Frame(address, body.rows + read_frame(snapshot, address, max_dimension=7).rows)
        for address in (mouth + offset for mouth in SPIDER_MOUTHS)
    ]


def spider_on_wire(frame, length):
    half_width = frame.dimensions[0] // 2
    wire = bytes(half_width) + b"\x85" + bytes(half_width)
    return (wire,) * (length - 1) + frame.rows


def carapeba_frames(snapshot, *, offset=0):
    return [read_frame(snapshot, address + offset, max_dimension=9) for address in CARAPEBA_GRAPHICS]


def lake_crocodile_frames(snapshot):
    return [read_frame(snapshot, address, max_dimension=5)
            for address in (LAKE_CROCODILE_START, LAKE_CROCODILE_START + 0x16)]


def blinking_wall_frames(snapshot, *, offset=0):
    return [read_frame(snapshot, address + offset) for address in BLINKING_WALL_FRAMES]


def creature_frames(snapshot, *, start=CREATURES_START, end=MOVEMENTS_START):
    groups = []
    address = start
    while address < end:
        groups.append([])
        sequence_start = address
        while address < end:
            value, = read(snapshot, address, 1)
            if value == 0xC8:
                if sequence_start != address or not groups[-1]:
                    raise ValueError(f"Separador de tipo inesperado em ${address:04X}")
                address += 1
                break
            if value == 0xC9:
                rewind, = read(snapshot, address + 1, 1)
                if sequence_start == address or address + 1 - rewind != sequence_start:
                    raise ValueError(f"Recuo de animação inesperado em ${address:04X}")
                address += 2
                sequence_start = address
            else:
                frame = read_frame(snapshot, address)
                groups[-1].append(frame)
                width, height = frame.dimensions
                address += 3 + width * height  # dimensões, células e byte de controle
    if address != end or len(groups) != 15 or sum(map(len, groups)) != 53:
        raise ValueError("Quantidade inesperada de tipos ou quadros de criatura")
    return groups


def treasure_frames(snapshot, *, start=TREASURES_START):
    frames = []
    for index in range(7):
        address = start + 12 * index
        frame = read_frame(snapshot, address)
        if frame.dimensions != (3, 3) or read(snapshot, address + 11, 1) != b"\xc9":
            raise ValueError(f"Registro de tesouro inesperado em ${address:04X}")
        frames.append(frame)
    return frames


def cloud_frame(snapshot, index, *, dark=False, start=CLOUD_BASE):
    address = start + index * 40
    palette = (0, 0x80, 3, 0x83) if dark else (0, 8, 10, 9)
    cells = bytes(palette[byte >> shift & 3] for byte in read(snapshot, address, 40) for shift in (6, 4, 2, 0))
    return Frame(address, split_cells(cells, 32))


def walking_frames(snapshot, direction, *, offset=0):
    start = WALK_START[direction] + offset
    head = read(snapshot, start, 6)
    # PRINT percorre os deslocamentos $00, $06 e $0C em $4BC6–$4BD9.
    return [
        Frame(address, split_cells(head + read(snapshot, address, 6), 3))
        for address in range(start + 6, start + 24, 6)
    ]


def protagonist_frames(snapshot, direction, *, offset=0):
    rope, death = {"direita": (0x4DAB, 0x4E0C), "esquerda": (0x4DCF, 0x4E55)}[direction]
    rope += offset
    death += offset
    poses = walking_frames(snapshot, direction, offset=offset)
    poses.append(Frame(rope, split_cells(read(snapshot, rope, 12), 3)))
    dying = [read_frame(snapshot, death + 18 * step) for step in range(4)]
    if any(frame.dimensions != (4, 4) for frame in dying) or read(snapshot, death + 72, 1) != b"\x48":
        raise ValueError(f"Animação de morte inesperada em ${death:04X}")
    return poses, dying


def draw_pixels(frame):
    for row in frame.rows:
        for y in range(8):
            pixels = bytearray()
            for code in row:
                dots = GLYPHS[code & 0x7F][y]
                if code & 0x80:
                    dots ^= 0xFF
                pixels.extend(0 if dots & (0x80 >> x) else 255 for x in range(8))
            yield pixels


def png_chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))


def save_strip(path, frames, *, scale=3):
    """Alinha os desenhos pela base e amplia cada pixel sem interpolação."""
    sizes = [frame.dimensions for frame in frames]
    tile_width = max(width for width, _ in sizes) * 8 + 4
    tile_height = max(height for _, height in sizes) * 8 + 4
    width = tile_width * len(frames)
    canvas = [bytearray([224] * width) for _ in range(tile_height)]
    for index, (frame, (columns, rows)) in enumerate(zip(frames, sizes)):
        left = index * tile_width + (tile_width - columns * 8) // 2
        top = tile_height - rows * 8 - 2
        for y, pixels in enumerate(draw_pixels(frame), start=top):
            canvas[y][left:left + len(pixels)] = pixels

    raw = b"".join(
        (b"\0" + b"".join(bytes((pixel,)) * scale for pixel in row)) * scale
        for row in canvas
    )
    header = struct.pack(">IIBBBBB", width * scale, tile_height * scale, 8, 0, 0, 0, 0)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
        + png_chunk(b"IDAT", zlib.compress(raw)) + png_chunk(b"IEND", b"")
    )


def address_label(address):
    return f"`${address:04X}`"


def frame_table(assets, name, title, frames, labels=None):
    save_strip(assets / f"{name}.png", frames)
    lines = [
        f"![{title}, na ordem da tabela](atlas/{name}.png)", "",
        "| Quadro | Endereço RAM | Dimensões em caracteres |",
        "|---:|---|---|",
    ]
    for index, frame in enumerate(frames, 1):
        width, height = frame.dimensions
        label = labels[index - 1] if labels else str(index)
        lines.append(f"| {label} | {address_label(frame.address)} | {width} × {height} |")
    return lines + [""]


def write_creature_gallery(
    assets, groups, treasures, *, heading="Criaturas e tesouros", docs_path="..", screens_path=None,
    sky_color_note="A imagem de cima corresponde à variante cinza do ZX81, e a de baixo à preta.",
    related_links=(("../../CoCo/sg24/criaturas/Criaturas.html", "Galeria CoCo SG24"),),
):
    template = (DOCS / "atlas" / "criaturas_template.html").read_text(encoding="utf-8")
    links = []
    cards = []
    for index, frames in enumerate(groups, 1):
        name = f"criatura-{index:02}"
        title = f"Criatura {index:02}"
        title = f"{title} · {CREATURE_NAMES[index]}" if index in CREATURE_NAMES else title
        gif_caption = "Quadro único (GIF)" if len(frames) == 1 else "Ciclo (GIF)"
        png_caption = "Quadro (PNG)" if len(frames) == 1 else f"{len(frames)} quadros (PNG)"
        links.append(f'      <a href="#{name}" aria-label="{title}">{index:02}</a>')
        cards.append(f"""    <article id="{name}" aria-labelledby="{name}-titulo">
      <h2 id="{name}-titulo">{title}</h2>
      <div class="sprite-views">
        <figure class="animation">
          <a href="{name}.gif"><img src="{name}.gif" alt="{title}, {gif_caption.lower()}" loading="lazy"></a>
          <figcaption>{gif_caption}</figcaption>
        </figure>
        <figure>
          <a href="{name}.png"><img src="{name}.png" alt="{title}, quadros na ordem da tabela" loading="lazy"></a>
          <figcaption>{png_caption}</figcaption>
        </figure>
      </div>
    </article>""")
    html = template.replace("<!-- LINKS DAS CRIATURAS -->", "\n".join(links))
    html = html.replace("<!-- GALERIA DAS CRIATURAS -->", "\n".join(cards))
    html = html.replace("<!-- NOME DO PROTAGONISTA -->", CREATURE_NAMES[0])
    html = html.replace("<!-- GALERIA DOS TESOUROS -->", "\n".join(
        f'''      <figure id="tesouro-{index:02}">
        <a href="tesouro-{index:02}.png"><img src="tesouro-{index:02}.png" alt="{TREASURE_NAMES[index]}" loading="lazy"></a>
        <figcaption>{index} · {TREASURE_NAMES[index]}</figcaption>
      </figure>'''
        for index in range(1, len(treasures) + 1)
    ))
    html = html.replace("<!-- GALERIA DO CÉU -->", "\n".join(
        f'''      <figure id="ceu-{index:02}">
        <a href="ceu/padrao-{index:02}.png"><img src="ceu/padrao-{index:02}.png" alt="Padrão {index:02}, {name}, nas duas variantes de cor" loading="lazy"></a>
        <figcaption>{index:02} · {name}</figcaption>
      </figure>'''
        for index, name in enumerate(CLOUD_NAMES)
    ))
    html = html.replace("<!-- TÍTULO DA GALERIA -->", heading)
    html = html.replace("<!-- NOTA DAS CORES DO CÉU -->", sky_color_note)
    html = html.replace("<!-- CAMINHO DOCS -->", docs_path)
    html = html.replace("<!-- CATALOGO DE TELAS -->", screens_path or f"{docs_path}/catalogo/Catalogo_telas.html")
    html = html.replace("<!-- LINKS RELACIONADOS -->", "\n".join(
        f'      <a href="{url}">{label}</a>' for url, label in related_links
    ))
    (assets / "Criaturas.html").write_text(html, encoding="utf-8")


def generate(snapshot, output):
    assets = output / "atlas"
    assets.mkdir(parents=True, exist_ok=True)
    groups = creature_frames(snapshot)
    treasures = treasure_frames(snapshot)
    for name, codes in (("mosaicos", range(8)), ("mosaicos-inversos", range(0x80, 0x88)),
                        ("quadriculados", (8, 9, 10, 0x88, 0x89, 0x8A))):
        save_strip(assets / f"{name}.png", [Frame(code, (bytes((code,)),)) for code in codes], scale=4)

    snake = groups[3][0]
    save_strip(assets / "cobra-ordem-dos-bytes.png", [Frame(snake.address, snake.rows[::-1])])
    save_strip(assets / "cobra-ordem-na-tela.png", [snake])

    lines = [
        "# Atlas de quadros de Em Busca dos Tesouros", "",
        "Gerado de `golden/ebdt.p` com [gerar_atlas.py](gerar_atlas.py). Os gráficos "
        "das criaturas e do protagonista também estão na edição 2019. "
        "[Endereços nas duas versões](Comparacao_ebdt2019.md#dados-preservados)",
        "Cada célula de vídeo tem 8 × 8 pixels. As tiras mostram os quadros",
        "da esquerda para a direita na ordem das tabelas, sobre fundo branco.", "",
        "[Guia de codificação e desenho](Guia_grafico_ZX81.md) · "
        "[Índice do caderno](Caderno_Tadeu_Curinga_completo.md#índice-de-temas) · "
        "[Catálogo de telas do CoCo em SG24](../CoCo/sg24/Catalogo_telas.html)", "",
        "## Criaturas", "",
        "53 quadros de 15 tipos. As folhas",
        "[89](Caderno_Tadeu_Curinga_completo.md#pdf-093--folha-89),",
        "[90](Caderno_Tadeu_Curinga_completo.md#pdf-094--folha-90) e",
        "[91](Caderno_Tadeu_Curinga_completo.md#pdf-095--folha-91)",
        "cobrem a tabela de gráficos.", "",
        "A grafia segue o [apêndice da edição Atari](https://teknamic.itch.io/em-busca-dos-tesouros#appendix-b-portuguese-to-english-names) "
        "quando o nome consta nele. Pedra Rolante Gigante é o nome informado para o tipo 02.", "",
        "[Galeria de criaturas e tesouros](atlas/Criaturas.html).", "",
    ]
    for index, frames in enumerate(groups, 1):
        title = f"Criatura {index:02}"
        lines.extend([f"### {title}", ""])
        if index in CREATURE_NAMES:
            lines.extend([f"**{CREATURE_NAMES[index]}**", ""])
        lines.extend(frame_table(assets, f"criatura-{index:02}", title, frames))
    skies = assets / "ceu"
    skies.mkdir(exist_ok=True)
    for index in range(len(CLOUD_NAMES)):
        gray = cloud_frame(snapshot, index)
        dark = cloud_frame(snapshot, index, dark=True)
        rows = gray.rows + (bytes(32),) + dark.rows
        save_strip(skies / f"padrao-{index:02}.png", [Frame(gray.address, rows)], scale=2)
    write_creature_gallery(assets, groups, treasures)

    lines.extend([
        "## Jacarés do lago", "",
        "O byte 8, bits 1–0, seleciona até três jacarés desenhados por uma rotina própria. "
        "Os quadros da boca são distintos dos do [tipo 08](#criatura-08). "
        "A [tela 163](catalogo/Catalogo_telas.html#tela-163) usa as duas variantes em uma tela sem água.", "",
    ])
    lines.extend(frame_table(assets, "jacare-do-lago", "Jacarés do lago", lake_crocodile_frames(snapshot),
                             ("Primeiro quadro", "Segundo quadro")))

    lines.extend([
        "## Paredes piscantes", "",
        "Cada parede empilha três segmentos de 3 × 2 caracteres. A rotina alterna as duas "
        "fases visíveis e usa o terceiro registro para apagar a parede.", "",
    ])
    lines.extend(frame_table(assets, "parede-piscante", "Paredes piscantes", blinking_wall_frames(snapshot),
                             ("Fase 1", "Fase 2", "Apagada")))

    lines.extend([
        "## Aranha Gigante", "",
        "A aranha usa uma rotina própria a partir de `$5F67`. O corpo fixo "
        "em `$5F22` ocupa seis linhas. O jogo desenha duas linhas adicionais abaixo "
        "do corpo e alterna as duas bocas a cada passo.", "",
        "O [GIF](atlas/aranha-gigante.gif) segue os 18 passos de `$5F4E` até o "
        "terminador `$C9` em `$5F60`. O fio é desenhado com o caractere `$85`, "
        "e o jogo soma nove linhas ao comprimento nas posições baixas.", "",
    ])
    lines.extend(frame_table(assets, "aranha-gigante", "Aranha Gigante",
                             spider_frames(snapshot), ("Primeira boca", "Segunda boca")))

    lines.extend([
        "## Peixe carapeba", "",
        "O bit 3 do byte 8 da tela indica a presença da carapeba. No byte 4, "
        "o bit 5 indica a altura do lago e o bit 6 distingue o lago cinza do preto. "
        "As duas versões do desenho incluem o fundo do lago ao redor do peixe.", "",
        "O [GIF](atlas/carapeba.gif) mostra os dois lagos. A rotina desloca quatro "
        "linhas de 32 caracteres uma coluna à esquerda por passo, com retorno pela borda direita. "
        "O peixe mantém a pose. [Guia gráfico](Guia_grafico_ZX81.md#peixe-carapeba)", "",
    ])
    lines.extend(frame_table(assets, "carapeba", "Peixe carapeba", carapeba_frames(snapshot),
                             ("Lago cinza", "Lago preto")))

    lines.extend([
        "## Protagonista", "",
        f"**{CREATURE_NAMES[0]}**", "",
        "O caderno registra esses dados nas folhas",
        "[1](Caderno_Tadeu_Curinga_completo.md#pdf-004-pág-1--o-personagem-os-pulos-e-os-quadros-de-morte) e",
        "[2](Caderno_Tadeu_Curinga_completo.md#pdf-005-pág-2--continuação-da-morte-variáveis-e-chamada).", "",
    ])
    for direction, prefix in (("direita", "MD"), ("esquerda", "ME")):
        lines.extend([
            f"### Voltado à {direction}", "",
            f"Os endereços da caminhada apontam para as pernas. A parte superior fixa fica em {address_label(WALK_START[direction])}.", "",
        ])
        poses, dying = protagonist_frames(snapshot, direction)
        lines.extend(frame_table(assets, f"cara-{direction}", f"Protagonista à {direction}", poses,
                                 ("Caminhada 1", "Caminhada 2", "Caminhada 3", "Corda")))
        lines.extend(frame_table(assets, f"morte-{direction}", f"Morte à {direction}", dying,
                                 [f"{prefix}{step}" for step in range(1, 5)]))

    lines.extend([
        "## Tesouros", "",
        "Os nomes vêm da tela «Tipos de tesouros» do jogo. Cada desenho das instruções "
        "coincide com o quadro do tipo correspondente. [Quadros na galeria](atlas/Criaturas.html#tesouros) · "
        "[Folha 38 do caderno](Caderno_Tadeu_Curinga_completo.md#pdf-041--folha-38) · "
        "[Texto das instruções no fonte original](../disasm/ebdt_reconstruido.asm#L951)", "",
    ])
    labels = [f"{kind} · {name}" for kind, name in TREASURE_NAMES.items()]
    lines.extend(frame_table(assets, "tesouros", "Sete tesouros", treasures, labels))
    for index, treasure in enumerate(treasures, 1):
        save_strip(assets / f"tesouro-{index:02}.png", [treasure])
    lines.extend([
        "## Nuvens e céu", "",
        "Os 32 padrões de 32 × 5 caracteres estão na tabela em `$668B` no original e em `$853B` em 2019. "
        "O caderno os identifica pelo número. A galeria mostra as duas variantes de cor e usa nomes sugeridos pelo formato. "
        "[Galeria do céu](atlas/Criaturas.html#ceu) · "
        "[Folha 59 do caderno](caderno/Caderno_Tadeu_Curinga.pdf#page=63)", "",
    ])
    (output / "Atlas_quadros_ebdt.md").write_text("\n".join(lines), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--snapshot", type=Path, default=DOCS.parent / "golden" / "ebdt.p")
    parser.add_argument("--output", type=Path, default=DOCS)
    args = parser.parse_args()
    generate(args.snapshot.read_bytes(), args.output)


if __name__ == "__main__":
    main()
