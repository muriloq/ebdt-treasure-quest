from pathlib import Path
import re
import sys

source = Path('ebdt_reconstruido.asm')
text = source.read_text()
snapshot = Path('golden/ebdt.p').read_bytes()
base = 0x4009
glyphs = dict(zip(range(8), '␠▘▝▀▖▌▞▛'))
glyphs.update(zip(range(0x80,0x88), '█▟▙▄▜▐▚▗'))
glyphs.update({0x08: '░', 0x88: '▒'})
glyphs.update(zip(range(0x0B,0x1C), '"£$:?()><=+-*/;,.'))
glyphs.update((0x1C+i, str(i)) for i in range(10))
glyphs.update((0x26+i, chr(65+i)) for i in range(26))

def read(a,n):
    return snapshot[a-base:a-base+n]

def glyph(b):
    if b in glyphs:
        return glyphs[b]
    if 0x8B <= b <= 0xBF:
        return f'⟨inv:{glyphs[b & 0x7F]}⟩'
    if b in (0x09,0x0A,0x89,0x8A):
        return f'⟨{b:02X}⟩'
    raise ValueError(f'Byte {b:02X} fora da tabela de glifos')

def db(data,comment):
    return '    db ' + ','.join(f'${b:02X}' for b in data) + '  ; ' + comment

def draw(data):
    return ''.join(glyph(b) for b in data)

def frame(a, title, width, height, dimensions=False):
    rows = [f'    ; ${a:04X} | {title}']
    if dimensions:
        size = read(a,2)
        assert size == bytes((width,height)), (hex(a),size)
        rows.append(db(size,f'{width} colunas × {height} linhas'))
        a += 2
    for y in range(height):
        data = read(a+width*y, width)
        rows.append(db(data,'│'+draw(data)+'│'))
    return rows

def replace(group, rows):
    global text
    regex = re.compile(r'(?m)^(    ; \$'+group+r': [^\n]+\n)((?:    db [^\n]+\n)+)')
    found = list(regex.finditer(text))
    assert len(found) == 1, group
    m = found[0]
    def values(lines):
        return [int(b,16) for line in lines.splitlines()
                if re.match(r'    db ',line)
                for b in re.findall(r'\$([0-9A-F]{2})\b',line.split(';',1)[0])]
    replacement = '\n'.join(rows)+'\n'
    assert values(m[2]) == values(replacement), group
    text = text[:m.start(2)] + replacement + text[m.end(2):]

for a in (0x4D93,0x4DB7):
    rows = []
    for i, desc in enumerate(('cabeça e braço', 'pernas, quadro 1','pernas, quadro 2','pernas, quadro 3')):
        rows.extend(frame(a+i*6,desc,3,2))
    replace(f'{a:04X}–\\${a+23:04X}',rows)
for a in (0x4DAB,0x4DCF):
    rows = frame(a,'na corda, parte superior',3,2)
    rows.extend(frame(a+6,'na corda, parte inferior',3,2))
    replace(f'{a:04X}–\\${a+11:04X}',rows)
for a, direction in ((0x4E0C,'MD'),(0x4E55,'ME')):
    rows = []
    for i in range(4):
        rows.extend(frame(a+i*18,f'{direction}{i+1}',4,4,dimensions=True))
    rows.append(db(read(a+72,1),'marcador $48, reinicia a animação'))
    replace(f'{a:04X}–\\${a+72:04X}',rows)

rows = [db(read(0x5B1C,3),'estado da animação: ponteiro FIRST e contador SECOND')]
rows += frame(0x5B1F,'parede piscante, fase 1',3,2,dimensions=True)
rows += frame(0x5B27,'parede piscante, fase 2',3,2,dimensions=True)
rows.append(db(read(0x5B2F,1),'marcador $C8, fim da sequência visível'))
rows += frame(0x5B30,'parede piscante, fase apagada',3,2,dimensions=True)
rows.append(db(read(0x5B38,1),'marcador $C9, fim da sequência apagada'))
replace(r'5B1C–\$5B38',rows)

rows = []
for a, title, w, h in (
    (0x5CE4,'caveira, cabeça',24,9),(0x5DBE,'detalhe ao lado do personagem',3,2),
    (0x5DC6,'mandíbula, pág. 70',2,5),(0x5DD2,'dentes inferiores, pág. 70',6,2),
):
    rows += frame(a,title,w,h,dimensions=True)
replace(r'5CE4–\$5DDF',rows)

rows = []
for a, title, h in ((0x5F02,'aranha, primeira boca',2),(0x5F12,'aranha, segunda boca',2),
                   (0x5F22,'aranha, corpo',6)):
    rows += frame(a,title,7,h,dimensions=True)
rows += [db(read(0x5F4E,18),'passos de subida e descida, pág. 53'),
         db(read(0x5F60,3),'marcador $C9 e dois bytes de reserva')]
replace(r'5F02–\$5F62',rows)

rows = [db(read(0x64A8,2),'bytes anteriores à tabela de tesouros')]
for i in range(7):
    a = 0x64AA + 12*i
    rows += frame(a,f'tesouro {i+1}',3,3,dimensions=True)
    rows.append(db(read(a+11,1),'delimitador $C9'))
replace(r'64A8–\$64FD',rows)

replace(r'573F–\$5741',[db(read(0x573F,3),'caracteres do elevador │'+draw(read(0x573F,3))+'│')])
rodape = read(0x4997,32)
rows = ['    ; Prévia do rodapé após SUB $32 em cada byte. Todas as letras e algarismos são invertidos.',
        '    ; '+draw(bytes((b-0x32)&0xFF for b in rodape)).replace('⟨inv:', '').replace('⟩','')]
rows += [db(rodape[i:i+16], 'bytes armazenados com deslocamento $32') for i in (0,16)]
replace(r'4997–\$49B6',rows)

legend = '''; Convenção para dados que viram caracteres no vídeo do ZX81 (ROM, tabela $1E00).
; DB emite os valores hexadecimais. A prévia Unicode está só no comentário.
; $00 ␠   $01 ▘   $02 ▝   $03 ▀   $04 ▖   $05 ▌   $06 ▞   $07 ▛
; $80 █   $81 ▟   $82 ▙   $83 ▄   $84 ▜   $85 ▐   $86 ▚   $87 ▗
; $08 ░ e $88 ▒: quadriculados de fases opostas (prévia aproximada).
; ⟨09⟩: branco em cima, quadriculado embaixo.
; ⟨0A⟩: quadriculado em cima, branco embaixo.
; ⟨89⟩: preto em cima, quadriculado inverso embaixo.
; ⟨8A⟩: quadriculado inverso em cima, preto embaixo.
; $1C–$25: 0–9. $26–$3F: A–Z. Bit 7 inverte os caracteres de vídeo.
; ⟨inv:X⟩ indica a versão invertida de X. $76 encerra uma linha de vídeo.
; Exemplo de PONTOS: db $35,$34,$33,$39,$34,$38
; Os bytes de dimensões, controle, movimento e registros de tela são dados numéricos.
'''
text = text.replace('    OUTPUT "ebdt_reconstruido.p"',legend+'\n    OUTPUT "ebdt_reconstruido.p"',1)
text = text.replace('; LINHA 1: título BASIC do snapshot original.', '; LINHA 1: SAVE "EM BUSCA DOS TESOUROS" (o último S está em vídeo inverso).')
text = text.replace('    db $F8,$0B,$2A,$32,$00,$27,$3A,$38,$28,$26,$00,$29,$34,$38,$00,$39\n    db $2A,$38,$34,$3A,$37,$34,$B8,$0B,$76',
    '    db $F8,$0B                    ; token SAVE e aspas iniciais\n'
    '    db $2A,$32,$00,$27,$3A,$38,$28,$26,$00,$29,$34,$38,$00  ; EM BUSCA DOS\n'
    '    db $39,$2A,$38,$34,$3A,$37,$34,$B8  ; TESOURO⟨inv:S⟩\n'
    '    db $0B,$76                    ; aspas finais e NEWLINE')
text = text.replace('    ; Texto ASCII do número (Opcional mas recomendado para LIST)\n    db $1D, $22, $21, $1D, $20  ; "16514"',
                    '    ; Dígitos do conjunto ZX81 para LIST.\n    db $1D,$22,$21,$1D,$20  ; 16514')
text = text.replace('        ds 32, $00\n        db $76','        ds 32, $00  ; 32 espaços ZX81\n        db $76      ; NEWLINE')
text = text.replace('    db $80\n\nVariablesEnd:', '    db $80      ; marcador de fim das variáveis BASIC\n\nVariablesEnd:')
Path(sys.argv[1]).write_text(text)
