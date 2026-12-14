from collections import defaultdict,Counter
from pathlib import Path
import re,sys
s=Path('ebdt_reconstruido.asm').read_text()
ops={int(m[2],16):m[1].strip() for m in re.finditer(r'(?m)^    (.*?)\s+; \$([0-9A-F]{4})(?:  .*?)?$',s)}
refs=defaultdict(list)
for a,op in ops.items():
 for label in re.findall(r'\bL_([0-9A-F]{4})\b',op):
  refs[int(label,16)].append((a,op.split()[0]))
ranges=[int(x,16) for x in sys.argv[1:]]
labels=[int(a,16) for a in re.findall(r'(?m)^L_([0-9A-F]{4}):',s)]
for a in labels:
 if not (ranges[0]<=a<ranges[1]):continue
 types=Counter(op for _,op in refs[a])
 desc={'CALL':'c','JP':'p','JR':'j','DJNZ':'d'}
 ctx=[i for i in ops if a-6<=i<a][:][-2:]
 ins=' / '.join(ops[i] for i in ops if a<=i<a+11)[:112]
 previous=' / '.join(ops[i] for i in ctx)
 print(f"{a:04X} {''.join(f'{desc.get(k,k)}{n}' for k,n in types.items()):7} {ins}  < {previous}")
