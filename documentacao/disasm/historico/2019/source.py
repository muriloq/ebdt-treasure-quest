from collections import defaultdict
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[3]
snapshot = (root/'golden/ebdt2019.p').read_bytes()
listing = (root/'golden/ebdt2019_disassembly.txt').read_text()
base = 0x4009
raw_listing = root / 'golden' / 'analise_2019' / 'new.tsv'
instructions = {}
for line in raw_listing.read_text().splitlines():
    address, raw, _ = line.split('\t')
    instructions[int(address, 16)] = bytes.fromhex(raw)
decoded = {int(a, 16): (ins, comment) for a, ins, comment in re.findall(
    r'^([0-9A-F]{4})  ([A-Z][^;\n]*?)(?:  ; (.*))?$', listing, re.M)}
assert instructions.keys() == decoded.keys()
assert all(snapshot[a-base:a-base+len(raw)] == raw for a, raw in instructions.items())
names = defaultdict(list)
comments = {}
for address, name, comment in re.findall(
        r'^SIMBOLO 0x([0-9A-F]{4})  (\S+)(?:  ; (.*))?$', listing, re.M):
    address = int(address,16)
    if name.casefold() not in {n.casefold() for n in names[address]}:
        names[address].append(name)
    if comment:
        comments[address] = comment

sysvars = [
    (0x4009,'VERSN',1,None),(0x400A,'E_PPC',2,None),(0x400C,'D_FILE',2,'TELA_INICIAL_D_FILE'),
    (0x400E,'DF_CC',2,'TELA_INICIAL_D_FILE+1'),(0x4010,'VARS',2,'VariaveisBASIC'),
    (0x4012,'DEST',2,None),(0x4014,'E_LINE',2,'FimSnapshot'),(0x4016,'CH_ADD',2,None),
    (0x4018,'X_PTR',2,None),(0x401A,'STKBOT',2,'FimSnapshot'),(0x401C,'STKEND',2,'FimSnapshot'),
    (0x401E,'BERG',1,None),(0x401F,'MEM',2,None),(0x4021,'SPARE1',1,None),
    (0x4022,'DF_SZ',1,None),(0x4023,'S_TOP',2,None),(0x4025,'LAST_K',2,None),
    (0x4027,'DB_ST',1,None),(0x4028,'MARGIN',1,None),(0x4029,'NXTLIN',2,'BASIC_LINHA_20'),
    (0x402B,'OLDPPC',2,None),(0x402D,'FLAGX',1,None),(0x402E,'STRLEN',2,None),
    (0x4030,'T_ADDR',2,None),(0x4032,'SEED',2,None),(0x4034,'FRAMES',2,None),
    (0x4036,'COORDS',2,None),(0x4038,'PR_CC',1,None),(0x4039,'S_POSN',2,None),(0x403B,'CDFLAG',1,None),
]
for a, n, _, _ in sysvars:
    if n not in names[a]:
        names[a].append(n)
for a,n in {
    0x407B:'MEDIDAS_BURACO_MOVEL',0x4753:'GRAVAR_MODO_DE_JOGO',
    0x4773:'CARREGAR_COMANDOS_DEMONSTRACAO',0x47EB:'MONTAR_TELA_SEGUNDA_PAGINA',
    0x4ACA:'MUDAR_TELA',0x4C33:'EFEITO_MORTE',0x4C6E:'IMPRIMIR_QUADRO_MORTE',
    0x515B:'DESENHAR_TESOURO',0x5198:'TESTAR_E_COLETAR_TESOURO',
    0x5792:'MUSICA_DA_TELA_FINAL',0x58FD:'IMPRIMIR_TEXTO_COM_EFEITO',
    0x5A33:'TESTAR_TECLA_DURANTE_APRESENTACAO',0x5A63:'SILENCIAR_PT3_PRESERVANDO_IY',
    0x5A6B:'ESPERAR_B_QUADROS',0x6065:'PT3_PROCESSAR_QUADRO',
    0x64D7:'DESTINO_AUDIO_POR_QUADRO',0x7807:'DADOS_APOS_TELA_INICIAL',
    0x8433:'COMANDOS_DEMONSTRACAO',0x853B:'PADROES_DE_NUVENS',
    0x987C:'PREENCHIMENTO_FINAL_REM',
}.items():
    if a == 0x64D7:
        continue  # operand inside the instruction, defined with EQU below
    names[a].append(n)
manual_comments = {
    0x47EB:'Redesenha os elementos do registro de tela na segunda página.',
    0x4ACA:'A tabela avança ou recua dez bytes por tela.',
    0x64D7:'Operando de 16 bits alterado ao trocar entre música e efeitos.',
    0x8433:'Ponteiro carregado durante a preparação da demonstração.',
    0x853B:'32 padrões de nuvens, com 40 bytes por padrão.',
    0x987C:'Bytes finais da linha BASIC 0 após a tabela de telas.',
}
comments.update(manual_comments)
effect_names = ("PASSO", "PEGACORDA", "DESCECORDA", "PULO", "TESOURO", "CAINDO",
    "MORREU", "TELETYPE", "ELEVADOR", "ABREBURACO", "FECHABURACO", "PAREDEPISCANTE")
effect_directory = {}
for index, effect in enumerate(effect_names):
    entry = 0x6F84 + index * 2
    target = entry + 1 + int.from_bytes(snapshot[entry-base:entry-base+2], 'little')
    label = "EFEITO_" + effect
    names[target].append(label)
    effect_directory[entry] = label
word_data = {int(a,16) for a in re.findall(r'^DADOS \S+  0x([0-9A-F]{4})–0x[0-9A-F]{4}  word$', listing, re.M)}
fallback = {int(a,16) for a in sys.argv[2:]}
lines = [
    '; Em Busca dos Tesouros, versão de 2019 para Sinclair ZX81',
    '; Fonte reconstruído da listagem do Ghidra e da imagem de RAM de ebdt2019.p.',
    '; Tadeu Curinga da Silva (jogo), Kelly Abrantes Murta (versão de 2019), Pedro Pimenta (música).',
    '; Charlie Robson (player de efeitos) e Andy Rea (player de música), conforme o REM de créditos.',
    '; Consulte docs/Comparacao_ebdt2019.md para o mapa de RAM, as rotinas AY e o carregamento.',
    '; DB preserva as tabelas, o módulo PT3, o banco de efeitos e os dados ainda sem interpretação.',
    '; Os endereços em comentários são de RAM. O cabeçalho de cada região fixa seu endereço.', '',
    '    OUTPUT "ebdt2019_reconstruido.p"', '    ORG $4009', '',
    'ROM_SLOW EQU $0F2B',
    'DESTINO_AUDIO_POR_QUADRO EQU CHAMADA_AUDIO_POR_QUADRO+1',
    '    ; Operando de 16 bits em $64D7. Os modos de música e efeitos escrevem aqui.', '',
    '; Variáveis de sistema salvas pelo ZX81. RAMTOP ($4004) está antes do início do arquivo.',
]
def read(a,n):
    return snapshot[a-base:a-base+n]
def db(a,b, comment=''):
    values = ','.join(f'${x:02X}' for x in read(a,b-a))
    lines.append('    db '+values+(f'  ; {comment}' if comment else ''))
def declare(a):
    lines.extend(n+':' for n in names.get(a,[]))
def assertion(a):
    lines.append(f'    ASSERT $ == ${a:04X}')
for address, name, length, value in sysvars:
    if value is None:
        value=f'${int.from_bytes(read(address,length),"little"):0{2*length}X}'
    kind = 'db' if length==1 else 'dw'
    comment = comments.get(address)
    if comment:
        lines.append('    ; '+comment)
    lines.append(f'{name}: {kind} {value}')
lines.extend(['','; RAM antes do programa BASIC, incluindo PRBUFF e MEMBOT.'])
for a in range(0x403C,0x407B,16):
    db(a,min(a+16,0x407B))
declare(0x407B)
db(0x407B,0x407D)
lines.extend(['','; Linha BASIC 0 REM. A linha contém código, gráficos, som e a imagem de vídeo inicial.'])
assertion(0x407D)
declare(0x407D)
lines.extend(['    db $00,$00  ; número da linha, big-endian',
              '    dw BASIC_LINHA_20 - CorpoLinha0',
              'CorpoLinha0:',
              '    db $EA  ; REM',
              '', '; Código da apresentação e do jogo.'])
sections={
    0x59A6:'Entrada por joystick ZXpand.',
    0x5A0A:'Entrada do BASIC em código de máquina, RAND USR 23050.',
    0x5A7A:'Player de efeitos AY.',
    0x5B83:'Player VTII PT3 R.7.',
    0x620F:'Área de trabalho do player de música.',
    0x6490:'Rotinas de vídeo com uma chamada de áudio por quadro.',
    0x653B:'Módulo ProTracker 3.7 e banco de efeitos AY.',
    0x74EE:'D_FILE do snapshot. A tela de abertura contém 24 linhas de 32 células.',
    0x7AA6:'Rodapé, quadros do protagonista e demais dados de jogo.',
    0x8A3B:'Formas do chão e registros de tela compartilhados com a versão original.',
}
fixed_rows={
    0x74EE:(0x7807,33,1),
    0x853B:(0x853B+40*32,40,0),
    0x8A3B:(0x8C37,4,0),
    0x8C38:(0x987C,10,0),
}
for a,(b,row,header) in fixed_rows.items():
    assert (b-a-header)%row==0
translation = {a:n[0] for a,n in names.items() if n}
translation[0x64D7] = 'DESTINO_AUDIO_POR_QUADRO'
translation[0x0F2B] = 'ROM_SLOW'
def translate(ins):
    ins = ins.replace("AF_", "AF'")
    def operand(match):
        literal=match[1]
        number=int(literal,16)
        # Four-digit operands interpreted as addresses can point to known data or code.
        use_symbol = len(literal)==4 and number in translation
        return translation[number] if use_symbol else f'${literal.upper()}'
    return re.sub(r'\b0x([0-9a-fA-F]+)\b',operand,ins)
boundaries=sorted(set(instructions)|set(names)|set(sections)|{0x9882,0x9883,*[b for b,_,_ in fixed_rows.values()]})
import bisect
a=0x4082
while a<0x9882:
    if a in sections:
        lines.extend(['','; '+sections[a]])
        assertion(a)
    if a in names:
        lines.append('')
        if a in comments:
            lines.append('    ; '+comments[a])
        declare(a)
    if a in instructions:
        ins, _ = decoded[a]
        raw=instructions[a]
        if a in fallback:
            db(a,a+len(raw),f'${a:04X}  {translate(ins)} [codificação literal]')
        else:
            lines.append(f'    {translate(ins):<48} ; ${a:04X}')
        a+=len(raw)
    elif a in effect_directory:
        lines.append(f'    dw {effect_directory[a]} - ($+1)')
        a+=2
    elif a in word_data:
        lines.append(f'    dw ${int.from_bytes(read(a,2),"little"):04X}')
        a+=2
    elif a==0x74EE:
        db(a,a+1,'NEWLINE anterior à primeira linha de vídeo')
        a+=1
    else:
        row_size=16
        comment=''
        for start,(end,width,header) in fixed_rows.items():
            if start+header<=a<end:
                row_size=width
                number=(a-start-header)//width
                comment = {0x74EE:f'linha de vídeo {number+1:02}',0x853B:f'padrão de nuvens {number:02}',
                    0x8A3B:f'máscara {number+1:03}',0x8C38:f'tela {number:03}'}.get(start,'')
                break
        boundary=boundaries[bisect.bisect_right(boundaries,a)]
        b=min(boundary,a+row_size)
        db(a,b,comment or f'${a:04X}')
        a=b
assert a==0x9882
lines.extend(['','    ASSERT $ == $9882','    db $76  ; terminador do REM da linha 0','',
              '; Linha BASIC 20. Os dígitos exibidos por LIST usam o conjunto de caracteres do ZX81.',
              'BASIC_LINHA_20:', '    db $00,$14', '    dw BASIC_LINHA_16000_REM - CorpoLinha20',
              'CorpoLinha20:', '    db $F9,$D4  ; RAND USR',
              '    db $1E,$1F,$1C,$21,$1C  ; 23050',
              '    db $7E,$8F,$34,$14,$00,$00  ; representação numérica do BASIC',
              '    db $76','',
              '; Linha BASIC 16000 REM. Créditos em códigos de vídeo do ZX81.',
              'BASIC_LINHA_16000_REM:',
              '    db $3E,$80', '    dw VariaveisBASIC - CorpoLinha16000',
              'CorpoLinha16000:', '    db $EA  ; REM'])
for a in range(0x989A,0x998D,16):
    db(a,min(a+16,0x998D))
lines.extend(['    db $76  ; terminador do REM','', 'VariaveisBASIC:',
              '    db $80  ; fim das variáveis BASIC','FimSnapshot:',
              '    ASSERT $ == $998F',''])
Path(sys.argv[1]).write_text('\n'.join(lines))
