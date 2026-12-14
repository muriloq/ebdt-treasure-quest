from pathlib import Path
import re
import runpy
import sys

root = Path(__file__).resolve().parents[2]
atlas = runpy.run_path(str(root / 'docs' / 'gerar_atlas.py'))
snapshot = (root / 'golden' / 'ebdt.p').read_bytes()
source_path = root / 'disasm' / 'ebdt_reconstruido.asm'
revision_path = root / 'disasm' / 'ebdt2019_reconstruido.asm'
sources = {path: path.read_text(encoding='utf-8') for path in (source_path, revision_path)}
checked = 0
changed = []

def check(frame, anchor, *, path=source_path, allow_insertion=False):
    global checked
    source = sources[path]
    start = source.index('\n', source.index(anchor)) + 1
    pixels = list(atlas['draw_pixels'](frame))
    art = '    ; │' + '│\n    ; │'.join(
        ''.join(' ▄▀█'[2 * (u == 0) + (v == 0)] for u, v in zip(top, bottom))
        for top, bottom in zip(pixels[::2], pixels[1::2])
    ) + '│'
    pattern = re.compile(r'(?m)(?:^    ; │[^\n]*│\n)+')
    old = pattern.match(source, start) if allow_insertion else pattern.search(source, start)
    if old is None and not allow_insertion:
        raise ValueError(f'Desenho ausente: {anchor}')
    if old is None or old.group() != art + '\n':
        changed.append(anchor)
        if '--update' in sys.argv:
            begin, end = old.span() if old else (start, start)
            sources[path] = source[:begin] + art + '\n' + source[end:]
    checked += 1

for frames in atlas['creature_frames'](snapshot):
    for index, frame in enumerate(frames, 1):
        check(frame, f'$' + f'{frame.address:04X} | quadro {index:02}')
for index, frame in enumerate(atlas['treasure_frames'](snapshot), 1):
    check(frame, f'$' + f'{frame.address:04X} | tesouro {index}')
for prefix, start in (('MD', 0x4E0C), ('ME', 0x4E55)):
    for index in range(4):
        address = start + 18 * index
        check(atlas['read_frame'](snapshot, address), f'$' + f'{address:04X} | {prefix}{index + 1}')
for direction, start, rope in (('direita', 0x4D93, 0x4DAB), ('esquerda', 0x4DB7, 0x4DCF)):
    head = atlas['read'](snapshot, start, 6)
    for step in range(1, 4):
        address = start + step * 6
        cells = head + atlas['read'](snapshot, address, 6)
        frame = atlas['Frame'](address, atlas['split_cells'](cells, 3))
        check(frame, f'Cara para a {direction}, quadro {step}')
    cells = atlas['read'](snapshot, rope, 12)
    frame = atlas['Frame'](rope, atlas['split_cells'](cells, 3))
    check(frame, f'Cara pendurado na corda, voltado à {direction}')

revision = (root / 'golden' / 'ebdt2019.p').read_bytes()
for path, image, offset in ((source_path, snapshot, 0), (revision_path, revision, 0x1FF0)):
    body_address = atlas['SPIDER_BODY'] + offset
    for index, frame in enumerate(atlas['spider_frames'](image, offset=offset), 1):
        check(frame, f'${frame.address:04X} + ${body_address:04X} | Aranha Gigante, pose {index:02}',
              path=path, allow_insertion=True)

if changed:
    if '--update' not in sys.argv:
        raise ValueError(changed)
    print('Desenhos corrigidos:', ', '.join(changed))
    for path, source in sources.items():
        if path.read_text(encoding='utf-8') != source:
            path.write_text(source, encoding='utf-8')
else:
    print(f'{checked} quadros conferidos pixel a pixel com os desenhos do ASM')
