from pathlib import Path
import re
import sys

source = Path('ebdt_reconstruido.asm').read_text()
snapshot = Path('golden/ebdt.p').read_bytes()
load = 0x4009
start, moves, end = 0x5FFF, 0x6349, 0x648B
sprites = snapshot[start-load:moves-load]
movement = snapshot[moves-load:end-load]

# ROM ZX81, tabela de caracteres em $1E00. O bit 7 inverte a imagem.
mosaics = ((0,0),(0xF0,0),(0x0F,0),(0xFF,0),(0,0xF0),(0xF0,0xF0),(0x0F,0xF0),(0xFF,0xF0))
rom = {i:(top,)*4+(bottom,)*4 for i,(top,bottom) in enumerate(mosaics)}
rom.update({
    0x08: (0xAA,0x55)*4,
    0x09: (0,)*4 + (0xAA,0x55)*2,
    0x0B: (0,0x24,0x24,0,0,0,0,0),
    0x14: (0,0,0,0x3E,0,0x3E,0,0),
    0x15: (0,0,0x08,0x08,0x3E,0x08,0x08,0),
    0x1B: (0,0,0,0,0,0x18,0x18,0),
})

def db(data, comment=None):
    line = '    db ' + ','.join(f'${b:02X}' for b in data)
    return line if comment is None else f'{line:<26} ; {comment}'

def preview(width, height, cells):
    for y in range(height-1,-1,-1):
        cells_in_row = cells[y*width:(y+1)*width]
        glyphs = [(rom[c&0x7F], 0xFF if c&0x80 else 0) for c in cells_in_row]
        for k in range(0,8,2):
            # Cada símbolo Unicode combina dois pixels na vertical.
            half_blocks = []
            for rows, mask in glyphs:
                top, bottom = rows[k]^mask, rows[k+1]^mask
                half_blocks.extend(' ▄▀█'[2*((top>>x)&1)+((bottom>>x)&1)] for x in range(7,-1,-1))
            yield '    ; │' + ''.join(half_blocks) + '│'

lines = [
    '    ; CRIATURAS ($5FFF–$6348). Caderno, págs. 89–91.',
    '    ; Os desenhos mostram o quadro de cima para baixo, como aparece na tela.',
    '    ; Cada símbolo mostra dois pixels verticais de um glifo da ROM.',
    '    ; Os DB seguem a ordem original: largura, altura, linhas da base ao topo',
    '    ; (da esquerda para a direita) e um byte de controle da animação.',
    '    ; C9 vem seguido do recuo da sequência. C8 separa os tipos de criatura.',
]
offset = 0
creature = 1
frame = 0
total = 0
while offset < len(sprites):
    address = start+offset
    byte = sprites[offset]
    if byte == 0xC8:
        lines.append(db(sprites[offset:offset+1],f'${address:04X}, fim da criatura {creature:02}'))
        offset += 1
        creature += 1
        frame = 0
        continue
    if byte == 0xC9:
        lines.append(db(sprites[offset:offset+2],f'${address:04X}, fim da sequência e recuo'))
        offset += 2
        continue
    width, height = sprites[offset:offset+2]
    assert 0 < width <= 4 and 0 < height <= 4
    frame += 1
    total += 1
    if frame == 1:
        lines.extend(['', f'    ; Criatura {creature:02}' +
                      (' — provável Cobra Pula-Pula, pela forma.' if creature == 4 else '')])
    else:
        lines.append('')
    pos = offset+2
    cells = sprites[pos:pos+width*height]
    lines.append(f'    ; ${address:04X} | quadro {frame:02}, {width} × {height} caracteres')
    lines.extend(preview(width,height,cells))
    lines.append(db(sprites[offset:pos],'largura, altura'))
    for y in range(height):
        name = 'base' if y == 0 else 'topo' if y == height-1 else f'linha {y+1}, a contar da base'
        lines.append(db(cells[y*width:(y+1)*width], name))
    offset = pos+width*height
    lines.append(db(sprites[offset:offset+1],'controle da animação'))
    offset += 1
assert offset == len(sprites) and creature == 16 and frame == 0 and total == 53
lines.extend(['', '    ; $6349–$648A: tabela de movimentos das criaturas e bytes seguintes.'])
lines.extend(db(movement[a:a+16]) for a in range(0,len(movement),16))

run = re.compile(r'(?m)^    ; \$5FFF–\$648A: bytes da imagem RAM\.\n(?:    db [^\n]+\n)+')
old,=run.finditer(source)
def bytes_emitted(s):
    return bytes(int(b,16) for line in s.splitlines() if line.startswith('    db ')
        for b in re.findall(r'\$([0-9A-F]{2})\b',line.split(';',1)[0]))
block = '\n'.join(lines)+'\n'
assert bytes_emitted(old[0]) == bytes_emitted(block) == sprites + movement
source = source[:old.start()] + block + source[old.end():]

edits = {
    '$5132': 'Na impressão, zera o deslocamento do JR em $5147 para desenhar também os espaços.',
    '$5145': 'Testa o código de espaço ZX81, $00.',
    '$5147': 'Teste e limpeza pulam espaços. No modo de impressão, o salto cai em $5149.',
    '$5161': 'Recupera a coluna inicial da linha já desenhada.',
    '$5162': '−33 no arquivo de vídeo expandido: sobe uma linha, na mesma coluna.',
}
for address, comment in edits.items():
    source,n = re.subn(rf'(?m)^(    [^\n]+? ; {re.escape(address)})(?:  [^\n]*)?$',rf'\1  {comment}',source)
    assert n == 1, (address,n)

Path(sys.argv[1]).write_text(source)
print(f'{total} quadros de {creature-1} tipos de criatura')
