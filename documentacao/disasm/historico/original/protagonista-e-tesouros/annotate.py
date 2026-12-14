from pathlib import Path
import re
import sys

source = Path('ebdt_reconstruido.asm').read_text()
snapshot = Path('golden/ebdt.p').read_bytes()
BASE = 0x4009

def read(address, count):
    offset = address-BASE
    out = snapshot[offset:offset+count]
    assert len(out)==count
    return out

# Matriz da ROM em $1E00, um byte por linha de oito pixels.
mosaics = ((0,0),(0xF0,0),(0x0F,0),(0xFF,0),(0,0xF0),(0xF0,0xF0),(0x0F,0xF0),(0xFF,0xF0))
rom = {i:(top,)*4+(bottom,)*4 for i,(top,bottom) in enumerate(mosaics)}
rom.update({
    0x09: (0,0,0,0,0xAA,0x55,0xAA,0x55),
    0x0A: (0xAA,0x55,0xAA,0x55,0,0,0,0),
    0x0D: (0,0x08,0x3E,0x28,0x3E,0x0A,0x3E,0x08),
    0x17: (0,0,0,0x14,0x08,0x3E,0x08,0x14),
    0x1B: (0,0,0,0,0,0x18,0x18,0),
})

def preview(cells,width,height,*,bottom_first):
    assert len(cells)==width*height
    row_order = range(height-1,-1,-1) if bottom_first else range(height)
    for y in row_order:
        glyphs = [(rom[c&0x7F], 0xFF if c&0x80 else 0)
                  for c in cells[y*width:(y+1)*width]]
        for k in range(0,8,2):
            half_blocks = []
            for rows, mask in glyphs:
                top, bottom = rows[k]^mask, rows[k+1]^mask
                half_blocks.extend(' ▄▀█'[2*((top>>x)&1)+((bottom>>x)&1)] for x in range(7,-1,-1))
            yield '    ; │' + ''.join(half_blocks) + '│'

def insert_after(line, block):
    global source
    assert source.count(line+'\n') == 1, line
    source = source.replace(line+'\n',line+'\n'+'\n'.join(block)+'\n',1)

for addr, direction in ((0x4D93,'DIREITA'), (0x4DB7,'ESQUERDA')):
    header = f'    ; ${addr:04X}–${addr+23:04X}: byte[4][6]'
    lines = ['    ; Prévia do cara em pé, do topo à base (pág. 1).',
             '    ; 4F97 desenha duas linhas de três células em ordem descendente na tela.',
             '    ; A parte superior é fixa. PRINT seleciona um dos três quadros das pernas.',
             '    ; Espaços no desenho representam células vazias.']
    head = read(addr,6)
    for i in range(3):
        leg_addr = addr+6+6*i
        lines.append(f'    ; Cara para a {direction.lower()}, quadro {i+1}: cabeça ${addr:04X}, pernas ${leg_addr:04X}')
        lines.extend(preview(head+read(leg_addr,6),3,4,bottom_first=False))
    lines.append('    ; Dados em RAM, cabeça e braço seguidos dos três quadros de pernas.')
    insert_after(header,lines)

for addr, direction in ((0x4DAB,'direita'),(0x4DCF,'esquerda')):
    header = f'    ; ${addr:04X}–${addr+11:04X}: byte[12]'
    insert_after(header,[f'    ; Cara pendurado na corda, voltado à {direction} (pág. 1).',
        *preview(read(addr,12),3,4,bottom_first=False)])

for addr, name in ((0x4E0C,'MD'),(0x4E55,'ME')):
    for i in range(4):
        a=addr+18*i
        assert read(a,2)==bytes((4,4))
        insert_after(f'    ; ${a:04X} | {name}{i+1}',[
            '    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).',
            *preview(read(a+2,16),4,4,bottom_first=True)])

for i in range(7):
    a=0x64AA+12*i
    assert read(a,2)==bytes((3,3)) and read(a+11,1)==bytes((0xC9,))
    insert_after(f'    ; ${a:04X} | tesouro {i+1}',[
        '    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.',
        *preview(read(a+2,9),3,3,bottom_first=True)])

# Documenta a diferença entre as duas rotinas perto da primeira chamada.
edits = {
    '4EFB': 'Desenha cabeça e braço na parte superior da figura.',
    '4F08': 'Desenha a parte inferior com o deslocamento de quadro em PRINT.',
    '4F97': 'Desenha um grupo de duas linhas de três células.',
    '4FB2': 'Soma 30 aos três INC HL: passa à linha seguinte abaixo.',
}
for a, comment in edits.items():
    source,n=re.subn(rf'(?m)^(    [^\n]+? ; \${a})$',rf'\1  {comment}',source)
    assert n==1,(a,n)
Path(sys.argv[1]).write_text(source)
