from pathlib import Path
import re
import textwrap

work = Path(__file__).parent
source = Path('ebdt_reconstruido.asm')
report = Path('docs/Caderno_Tadeu_Curinga_completo.md').read_text()
inline = dict(line.split('|',1) for line in (work/'inline.txt').read_text().splitlines())
blocks = dict(line.split('|',1) for line in (work/'blocks.txt').read_text().splitlines())

notebook = {}
for section in re.split(r'(?m)^## PDF ',report)[1:]:
    body = section.split('<details>',1)[0]
    page = re.match(r'(\d{3}) — folha (\S+)\n\n([^\n]+)',body)
    match = re.search(r'\*\*Exato no endereço\*\* em (?:\[)?`0x([0-9A-F]{4})`',body)
    if not page or not match or 159 <= int(page[1]) <= 168:
        continue
    number, folio, description = page.groups()
    description = description.split(' [Página do PDF]',1)[0]
    notebook.setdefault(match[1],[]).append(f'Caderno, pág. {folio} (PDF {number}). {description}')

def comment_lines(content):
    for paragraph in content.split(chr(92)+'n'):
        yield from textwrap.wrap(paragraph, width=100, initial_indent='    ; ',
            subsequent_indent='    ; ', break_long_words=False, break_on_hyphens=False)

out = []
applied_pages = 0
applied_inline = set()
applied_blocks = set()
for line in source.read_text().splitlines():
    if line == '    OUTPUT "ebdt_reconstruido.p"':
        out.extend([
            '; Comentários do caderno de Tadeu Curinga e da listagem Ghidra.',
            '; Os endereços nos comentários são de RAM. “Pág.” é a numeração da folha.',
            '; Referência para a numeração no PDF: docs/Caderno_Tadeu_Curinga_completo.md.',
            '; Os bytes emitidos reproduzem golden/ebdt.p.',
            '',
        ])
    address = re.search(r' ; \$([0-9A-F]{4})$',line)
    if address:
        a = address[1]
        for note in notebook.get(a,[]):
            out.extend(comment_lines(note))
            applied_pages += 1
        if a in inline:
            line += '  ' + inline[a]
            applied_inline.add(a)
    if line.endswith(':') and line[:-1] in blocks:
        label = line[:-1]
        out.extend(comment_lines(blocks[label]))
        applied_blocks.add(label)
    elif line.startswith('D_FILE:'):
        line += '  ; Ponteiro da página exibida (págs. 76 e 79).'
    elif line.startswith('LAST_K:'):
        line += '  ; Palavra de teclado usada tanto no jogo real como na demonstração (pág. 3).'
    out.append(line)

assert applied_inline == inline.keys(), sorted(inline.keys() - applied_inline)
assert applied_blocks == blocks.keys(), sorted(blocks.keys() - applied_blocks)
(work/source.name).write_text('\n'.join(out)+'\n')
print(f'{len(applied_inline)} instruções anotadas, {len(applied_blocks)} blocos e {applied_pages} referências a folhas.')
