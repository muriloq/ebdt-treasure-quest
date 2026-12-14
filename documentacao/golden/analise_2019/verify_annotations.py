from pathlib import Path
import re
import sys

base = 0x4009
def read_listing(file):
    text = file.read_text()
    symbols = {
        (name, int(address, 16)): comment or ''
        for address, name, comment in re.findall(
            r'^SIMBOLO 0x([0-9A-F]{4})  (\S+)(?:  ; (.*))?$', text, re.M)
    }
    blocks = {
        int(start, 16): (int(end, 16), kind)
        for start, end, kind in re.findall(r'^DADOS \S+  0x([0-9A-F]{4})–0x([0-9A-F]{4})  (.+)$', text, re.M)
    }
    code = {int(start, 16) for start in re.findall(r'^([0-9A-F]{4})  [A-Z]', text, re.M)}
    return symbols, blocks, code

old, old_blocks, old_code = read_listing(Path('golden/ebdt_disassembly.txt'))
previous, _, previous_code = read_listing(Path('golden/ebdt2019_disassembly.txt'))
new, new_blocks, new_code = read_listing(Path(sys.argv[1]))
names_old = {name for name, _ in old}
names_new = {name for name, _ in new}
assert names_old <= names_new
assert previous.keys() <= new.keys()
assert all(comment in new[key] for key, comment in previous.items())
assert previous_code == new_code

pairs = {
    int(a, 16): int(b, 16)
    for a, b in re.findall(r'at\(0x([0-9A-F]{4}), 0x([0-9A-F]{4})\)', Path('golden/AnnotateEbdt.java').read_text())
}
for start, end, diff in ((0x5FFF, 0x6482, 0x1F54),):
    pairs.update((a, a + diff) for a in range(start, end + 1))
pairs.update({0x6B8B:0x8A3B, 0x6D88:0x8C38})
pairs[0x4082] = 0x4082
for (name, start), old_comment in old.items():
    target = pairs.get(start, start)
    assert (name, target) in new, (name, target)
    if start in old_code:
        assert target in new_code, (name, target)
    if start in old_blocks:
        end, kind = old_blocks[start]
        assert (target + end - start, kind) == new_blocks[target], name
    if old_comment:
        actual = new[name, target]
        if old_comment not in actual:
            for orig, relocated in pairs.items():
                old_comment = re.sub(
                    rf'(?<=\$){orig:04X}\b|(?<=0x){orig:04X}\b', f'{relocated:04X}', old_comment)
            if old_comment not in actual:
                assert name in {'INICIO_DO_JOGO', 'MOSTRA_INSTRUCOES'}
                assert actual
print(f'{len(old)} símbolos do original e {len(previous)} de 2019 conferidos no destino ({len(new)} no total)')
print(f'{len(old_blocks)} blocos tipados do original conferidos e {len(new_code)} instruções de 2019 preservadas')
