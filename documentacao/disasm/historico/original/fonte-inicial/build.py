from pathlib import Path
import json
import re
import sys

work = Path(__file__).resolve().parent
snapshot = Path('golden/ebdt.p').read_bytes()
listing = (work/'listing.txt').read_text().splitlines()
wrapper = Path('zx81_wrapper.asm').read_text()
base = 0x4009

def read(address, length):
    offset = address - base
    assert offset >= 0 and offset + length <= len(snapshot), (address, length)
    return snapshot[offset:offset+length]

def word(address):
    return int.from_bytes(read(address, 2), 'little')

def db(data):
    return '    db ' + ','.join(f'${byte:02X}' for byte in data)

instructions = {}
symbols = {}
lengths = {int(a, 16): int(n) for a, n in (line.split() for line in (work/'lengths.txt').read_text().splitlines())}
for line in listing:
    code = re.fullmatch(r'([0-9A-F]{4})  (.*?)(?:  ; (.*))?', line)
    symbol = re.fullmatch(r'SIMBOLO 0x([0-9A-F]{4})  (\w+)(?:  ; (.*))?', line)
    if code:
        addr = int(code[1], 16)
        instructions[addr] = code[2]
    elif symbol:
        symbols[int(symbol[1], 16)] = symbol[2], symbol[3] or ''
assert instructions.keys() == lengths.keys()
entry = 0x4082
line_1 = 0x407D
rem_end = line_1 + 4 + word(line_1 + 2) - 1
title = rem_end + 1
line_2 = title + 4 + word(title + 2)
display = word(0x400C)
assert display == line_2 + 4 + word(line_2 + 2)
assert read(rem_end,1) == bytes([0x76])
assert read(display,793) == bytes([0x76]) + (bytes(32)+bytes([0x76]))*24
assert read(display+793,1)==bytes([0x80]) and len(snapshot)==display+794-base

symbols.pop(entry, None) # The wrapper defines start_asm.
for address, operation in instructions.items():
    branch = re.fullmatch(r'((?:JR|JP|CALL|DJNZ) (?:[A-Z]+,)?)(0x[0-9a-f]+)', operation, re.I)
    if branch:
        target = int(branch[2], 16)
        if target == entry:
            instructions[address] = branch[1] + 'start_asm'
        elif target in instructions:
            label, _ = symbols.setdefault(target, (f'L_{target:04X}', ''))
            instructions[address] = branch[1] + label

outside = {
    'D_FILE': 'DisplayFile', 'DF_CC': 'DisplayFile+1', 'VARS': 'Variables',
    'DEST': 'Variables', 'E_LINE': 'VariablesEnd', 'CH_ADD': 'Line2-1',
    'STKBOT': 'VariablesEnd', 'STKEND': 'VariablesEnd', 'NXTLIN': 'Line2',
}
header, region = wrapper.split('start_asm:\n',1)
_, trailer = region.split('    ; >> FIM <<\n',1)
header = header.replace('ZX81 WRAPPER - VERSÃO NATIVA (SEM STRING VAL)',
    'EM BUSCA DOS TESOUROS — fonte do snapshot original ebdt.p')
header = header.replace('    OUTPUT "game.p"', '    OUTPUT "ebdt_reconstruido.p"')
header = header.replace('; 2. PADDING ($403C - $407C)', '; 2. RAM ANTES DO PROGRAMA BASIC ($403C - $407C)')
address = base
def sysvar(match):
    global address
    label, typ, old_value = match.groups()
    size = 1 if typ == 'db' else 2
    value = int.from_bytes(read(address, size), 'little')
    address += size
    return f'{label}: {typ} {outside.get(label, f"${value:0{size*2}X}")}'
header = re.sub(r'(?m)^([A-Z_0-9]+):[ \t]+(db|dw)[ \t]+([^\n]*)$', sysvar, header)
assert address == 0x403C
padding = read(0x403C,line_1-0x403C)
header = re.sub(r'(?m)^    ds \$407D.*$', '\n'.join(db(padding[i:i+16]) for i in range(0,len(padding),16)), header)
header = header.replace('; LINHA 1: 1 REM ...', '; LINHA 0: 0 REM ...').replace('    db $00, 1','    db $00, 0')
title_bytes = read(title+4,word(title+2))
title_source = '\n'.join([
    '; LINHA 1: título BASIC do snapshot original.',
    'LineTitle:', '    db $00, 1', '    dw LineTitleEnd - LineTitleText',
    'LineTitleText:', *[db(title_bytes[i:i+16]) for i in range(0,len(title_bytes),16)],
    'LineTitleEnd:', '',
])
trailer = trailer.replace('; LINHA 2:', title_source+'\n; LINHA 2:',1)
start = [
    '    ASSERT start_asm == $4082',
    '',
    '    ; Código Z80 e símbolos da listagem anotada do Ghidra.',
    '    ; DB preserva tabelas, lacunas e codificações que exigem bytes literais.',
]
lines = start[:]
data_ranges = []
for item in listing:
    data = re.fullmatch(r'DADOS (\w+)  0x([A-F0-9]+)–0x([A-F0-9]+)  (.+)',item)
    if data:
        data_ranges.append((int(data[2],16),int(data[3],16)+1,data[4]))
data_start = {start: (end,typ) for start,end,typ in data_ranges}
boundaries = sorted({*instructions, *symbols, *data_start, rem_end})
fixes = json.loads((work/'fixes.json').read_text()) if (work/'fixes.json').exists() else {}
line_addresses = {}
location = entry
probe = '--probe' in sys.argv
while location < rem_end:
    if location in symbols:
        name, comment = symbols[location]
        lines.append('')
        if comment:
            lines.append('    ; '+comment.replace(';', '.'))
        if probe:
            lines.append(f'    ASSERT $ == ${location:04X}')
        lines.append(name+':')
    if location in instructions:
        width = lengths[location]
        opcode = fixes.get(f'{location:04X}', instructions[location])
        if opcode is None:
            opcode = db(read(location,width)).strip() + '  ; codificação original: ' + instructions[location]
        else:
            opcode = re.sub(r'0x([0-9a-fA-F]+)',lambda m:'$'+m[1].upper(),opcode)
        if probe:
            lines.append(f'    ASSERT $ == ${location:04X}')
        line_addresses[len(header.splitlines()) + 2 + len(lines)] = location
        lines.append(f'    {opcode:<48} ; ${location:04X}')
        location += width
        continue
    next_boundary = next(value for value in boundaries if value > location)
    covering = next(((lo,hi,typ) for lo,hi,typ in data_ranges if lo <= location < hi),None)
    if location in data_start:
        end, typ = data_start[location]
        lines.append(f'    ; ${location:04X}–${end-1:04X}: {typ}')
    elif location not in symbols:
        lines.append(f'    ; ${location:04X}–${next_boundary-1:04X}: bytes da imagem RAM.')
    if covering:
        start, end, typ = covering
        next_boundary = min(next_boundary,end)
        if typ == 'word' and location == start and next_boundary == location + 2:
            lines.append(f'    dw ${word(location):04X}')
            location += 2
            continue
        stride = 10 if typ.startswith('RegistroTela[') else 4 if typ=='byte[127][4]' else 16
    else:
        stride = 16
    for address in range(location,next_boundary,stride):
        note = f'  ; tela {(address-0x6D88)//10:03}, ${address:04X}' if stride == 10 else ''
        lines.append(db(read(address,min(stride,next_boundary-address))) + note)
    location = next_boundary

lines.append(f'    ASSERT $ == ${rem_end:04X}  ; posição do terminador da linha REM')
output = header+'start_asm:\n'+'\n'.join(lines)+'\n    ; >> FIM <<\n'+trailer
(work/'ebdt_reconstruido.asm').write_text(output)
(work/'line_addresses.json').write_text(json.dumps(line_addresses))
