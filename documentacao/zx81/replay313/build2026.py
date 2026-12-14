#!/usr/bin/env python3
"""EBDT2026: original intro/game plus both demos, entirely in 16 KiB."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import zlib

from build import ROOT, HERE, BASE, assemble, make_tape
from arithmetic import model_for, encode_ans, decode_ans
from ending import make_ending
from menus import patch_prompt
from intro import make_intro
from gameplay import patches
from inplace import minimum_margin

TOP = 0x7FC0                 # 62 bytes below SP=$7FFE, including video stack
BASIC_END = 0x7F80           # ROM needs calculator space before RAND USR enters MC


def deflate(raw):
    compressor = zlib.compressobj(9, zlib.DEFLATED, -12, 8, zlib.Z_FIXED)
    result = compressor.compress(raw) + compressor.flush()
    assert result[0] & 7 == 3 and zlib.decompress(result, -12) == raw
    return result


class Allocator:
    def __init__(self, holes):
        self.holes = list(holes)

    def reserve(self, address, size):
        for i, (start, end) in enumerate(self.holes):
            if start <= address and address + size <= end:
                self.holes[i:i+1] = [(a,b) for a,b in ((start,address),(address+size,end)) if a<b]
                return address
        raise ValueError(f"Cannot reserve {size} bytes at ${address:04X}")

    def take(self, size):
        candidates = [(end-start,start) for start,end in self.holes if end-start>=size]
        if not candidates:
            raise ValueError(f"No contiguous {size}-byte hole: {self.holes}")
        _, address = min(candidates)
        return self.reserve(address,size)

    def fragments(self, data):
        result=[]
        while data:
            end,start=max((end-start,start) for start,end in self.holes)
            size=min(256,end,len(data))
            address=self.reserve(start,size)
            result.append((address,data[:size]));data=data[size:]
        return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--assembler',type=Path,default=Path('/home/muriloq/sjasmplus/sjasmplus'))
    parser.add_argument('--output',type=Path,default=HERE/'build2026')
    args=parser.parse_args();out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    original=(ROOT/'golden/ebdt.p').read_bytes()
    rooms=json.loads((ROOT/'CoCo/port/replay_313.json').read_text())['salas']
    assert [r['sala'] for r in rooms]==list(range(1,313))
    used_masks={original[0x6D88-BASE+room*10+6]&127 for room in range(314)}
    assert max(used_masks)<=111, "A room now references reclaimed ground-mask RAM"
    commands=bytes(c for room in rooms for c in room['comandos'])
    raw_keys={0xffff:0,0xfdef:1,0xdff7:2,0xdde7:3,0xf7ef:4,0xf5ef:5,0xdfef:8}
    old=bytearray()
    for address in range(0x6583,0x668B,3):
        c,b,n=original[address-BASE:address-BASE+3]
        old.extend([raw_keys[c|b<<8]]*(n-(address==0x6583)))
    assert len(old)==697
    model=model_for(commands,(old,))
    new_stream=encode_ans(commands,model);old_stream=encode_ans(old,model)
    assert len(old_stream)<=256
    assert decode_ans(new_stream,model,len(commands))==commands
    assert decode_ans(old_stream,model,len(old))==old
    (out/'commands.bin').write_bytes(commands);(out/'old-commands.bin').write_bytes(old)
    (out/'replay.ans').write_bytes(new_stream);(out/'old.ans').write_bytes(old_stream)
    model_bytes=bytes(value for row in model for value in row[1:-1])

    # These game-data regions are unused by the intro. Restore them in FAST
    # before displaying instructions. Keep every sprite and room byte.
    assets=[]
    for start,end,margin in ((0x5FFF,0x6483,0),(0x668B,0x6D47,8),(0x6D88,0x79CC,32)):
        raw=original[start-BASE:end-BASE];packed=deflate(raw)
        required=minimum_margin(packed,raw)
        assert margin>=required or start==0x5FFF, 'In-place DEFLATE would overwrite unread input'
        source=end+margin-len(packed)
        assets.append(dict(start=start,end=end,source=source,data=packed,raw=raw,
                           margin=margin,minimum_margin=required))
    pool=Allocator([(a['start'],a['source']) for a in assets])
    holes=[(0x403C,0x407B),(0x407D,0x4082),(0x439B,0x43EB),(0x440A,0x450A),
           (0x452A,0x46DF),(0x4B4F,0x4B70),(0x4BEA,0x4BEE),(0x4BF9,0x4BFD),(0x6583,0x668B),
           (0x6D4F,0x6D88),(0x79EC,0x7AB9),(0x7DD3,TOP)]
    permanent=Allocator(holes)
    with tempfile.TemporaryDirectory(prefix='ebdt2026-') as tmp:
        tmp=Path(tmp)
        source=(HERE/'runtime.asm').read_text()
        begin=source.index('score_increment:')
        end=source.index('draw_name:',begin)
        source=source[:begin]+'''score_increment:
score_decrement:
    ld a,(full_active)
    bit 1,l                    ; footer life address: bit1=0; treasure points: bit1=1
    jr z,.test
    and 1                      ; unlimited lives must still count treasure points
.test:
    or a
    ret nz
    ld a,($49F0)
    ret

'''+source[end:]
        first=source.index('    ld (run_left),a')
        last=source.index('    jp $49FF',first)
        source=source[:first]+source[last:]
        first=source.index('    ld hl,(commands_left)',source.index('.next:\n    call draw_name'))
        last=source.index('replay_command_ready:',first)
        source=source[:first]+'    jp decode_command\n'+source[last:]
        first=source.index('replay_command_ready:')
        last=source.index('full_instructions:',first)
        source=source[:first]+source[last:]
        for line in ('run_left: db 0\n','replay_pointer: dw REPLAY_OUTPUT\n','commands_left: dw 0\n','replay_key: dw $FFFF\n'):
            source=source.replace(line,'')
        source+='\ndecode_end:\n    ld a,(full_active)\n    or a\n    jp nz,full_instructions\n    jp $49FD\n'
        runtime,labels=assemble(args.assembler,
            ' OUTPUT "runtime.bin"\n ORG $452A\nSTACK_TOP EQU $7FFE\ndecode_command EQU $4B4F\n'+source,tmp,'runtime')
        permanent.reserve(0x452A,len(runtime))
        preface='\n'.join(f'{k} EQU ${v:04X}' for k,v in labels.items() if '.' not in k)
        def assemble_ans(model_address,new_address,old_address):
            return assemble(args.assembler,
                ' OUTPUT "ans.bin"\n ORG $440A\n'+preface+
                f'\nMODEL EQU ${model_address:04X}\nNEW_FRAGMENTS EQU ${new_address:04X}\nOLD_FRAGMENTS EQU ${old_address:04X}\nCOMMAND_COUNT EQU {len(commands)}\nOLD_COMMAND_COUNT EQU {len(old)}\n'+
                (HERE/'ans.asm').read_text(),tmp,'ans')
        ans,ans_labels=assemble_ans(0,0,0)
        permanent.reserve(0x440A,len(ans))
        common,common_labels=assemble(args.assembler,f''' OUTPUT "common.bin"
 ORG $4B4F
decode_command:
    ld hl,($49F1)
    ld a,h
    or l
    jp z,${labels['decode_end']:04X}
    dec hl
    ld ($49F1),hl
    call ${ans_labels['ans_next']:04X}
    add a,a
    ld l,a
    ld h,0
    ld de,${labels['game_keys']:04X}
    add hl,de
    ld c,(hl)
    inc hl
    ld b,(hl)
replay_command_ready:
    jp $4B74
 ASSERT $ <= $4B70
''',tmp,'common')
        permanent.reserve(0x4B4F,len(common))
        probe,_=patches(assemble,args.assembler,tmp,0)
        helper_address=permanent.take(len(probe[0]))
        changes,game_labels=patches(assemble,args.assembler,tmp,helper_address)
        assert len(changes[helper_address])==len(probe[0])
        labels.update(game_labels)
        model_address=permanent.take(len(model_bytes))
        # A compact descriptor table also leaves room for the collision helper.
        for capacity in range(1,17):
            candidate=Allocator(permanent.holes)
            try:
                new_descriptors=candidate.take(3*capacity)
                old_descriptors=candidate.take(3)
                old_address=candidate.take(len(old_stream))
                fragments=candidate.fragments(new_stream)
            except ValueError:
                continue
            if len(fragments)<=capacity:
                permanent=candidate
                break
        else:
            raise ValueError(f"The replay and helpers do not fit below the stack reserve: "
                             f"replay={len(new_stream)}, old={len(old_stream)}, holes={permanent.holes}")
        # The command counts end playback exactly at rANS EOF. ans_byte may
        # prefetch one following descriptor, but never consumes data from it;
        # the next demo initialization resets all cursor state. No sentinel
        # descriptor is needed (a zero-length descriptor meant 256 anyway).
        descriptor_data=b''.join(struct.pack('<BH',len(data)&255,address) for address,data in fragments)
        ans,ans_labels=assemble_ans(model_address,new_descriptors,old_descriptors)
        placements=[(helper_address,changes[helper_address]),(0x4FA3,changes[0x4FA3]),(0x452A,runtime),(0x440A,ans),(0x4B4F,common),
                    (model_address,model_bytes),(new_descriptors,descriptor_data),
                    (old_descriptors,struct.pack('<BH',len(old_stream)&255,old_address)),
                    (old_address,old_stream)]+fragments
        labels.update(ans_labels);labels.update(common_labels)
        image=bytearray(original)+bytearray(TOP-BASE-len(original))
        patch_prompt(image,0x48B4)

        def put(address,data): image[address-BASE:address-BASE+len(data)]=data
        def jump(address,target):put(address,b'\xC3'+struct.pack('<H',target))

        for asset in assets:put(asset['source'],asset['data'])
        # Split at safe boundaries; stage everything whose destination still
        # belongs to the running intro or BASIC USR expression.
        safe=[(0x4B4F,0x4B70),(0x4BEA,0x4BEE),(0x4BF9,0x4BFD),(0x6583,0x668B),(0x6D4F,0x6D88),
              (0x79EC,0x7AA6),(0x7DD3,BASIC_END)]
        staged=[]
        for address,data in placements:
            boundaries=sorted({address,address+len(data)}|{x for a,b in safe for x in (a,b) if address<x<address+len(data)})
            for a,b in zip(boundaries,boundaries[1:]):
                part=data[a-address:b-address]
                if any(x<=a and b<=y for x,y in safe):put(a,part)
                else:staged.append((a,part))
        # Input/movement code is not called by the original intro. Include
        # the final jump fixes and reclaimed replay bytes before packing it.
        code_start,code_end,code_margin=0x4B70,0x4D5B,8
        for address,data in changes.items():
            if code_start<=address and address+len(data)<=code_end:put(address,data)
        raw=bytes(image[code_start-BASE:code_end-BASE]);packed=deflate(raw)
        required=minimum_margin(packed,raw);assert code_margin>=required
        source=code_end+code_margin-len(packed)
        code_asset=dict(start=code_start,end=code_end,source=source,data=packed,raw=raw,
                        margin=code_margin,minimum_margin=required)
        assets.append(code_asset);pool.holes.append((code_start,source));put(source,packed)
        margin_bytes=original[code_end-BASE:code_end+code_margin-BASE]
        margin_source=pool.reserve(assets[0]['start'],len(margin_bytes));put(margin_source,margin_bytes)
        (out/'movement-restored.bin').write_bytes(raw+margin_bytes)
        # Reserve one contiguous block for the temporary FAST loader/decoder.
        temp_source=pool.reserve(assets[2]['start'],670)
        intro_probe,_=make_intro(args.assembler,tmp,0)
        intro_address=temp_source+670-len(intro_probe)
        intro,intro_labels=make_intro(args.assembler,tmp,intro_address)
        assert len(intro)<=128
        put(intro_address,intro)
        jump(0x410D,intro_labels['intro_delay'])
        labels.update(intro_labels)
        copies=[]
        packed_runtime=None
        for dest,data in staged:
            if dest==0x452A and data==runtime:
                packed=deflate(data)
                source=pool.take(len(packed));put(source,packed)
                packed_runtime=(source,dest)
                continue
            for source,part in pool.fragments(data):
                put(source,part);copies.append((source,dest,len(part)));dest+=len(part)
        copy_table=''.join(f'    dw ${s:04X},${d:04X},{n}\n' for s,d,n in copies)+'    dw 0,0,0\n'
        first,second,third,code_asset=assets
        assert packed_runtime is not None
        inflate_runtime=f'''    ld ix,${code_asset['source']:04X}
    ld de,${code_asset['start']:04X}
    call inflate_fixed
    ld hl,${margin_source:04X}
    ld de,${code_asset['end']:04X}
    ld bc,{code_margin}
    ldir                       ; restore the live code borrowed as input margin
    ld ix,${packed_runtime[0]:04X}
    ld de,${packed_runtime[1]:04X}
    call inflate_fixed
'''
        loader_source=f''' OUTPUT "loader.bin"
 ORG $4082
loader:
    ld ix,copy_table
.copy:
    ld c,(ix+4)
    ld b,(ix+5)
    ld a,b
    or c
    jr z,.inflate
    ld l,(ix+0)
    ld h,(ix+1)
    ld e,(ix+2)
    ld d,(ix+3)
    ldir
    ld bc,6
    add ix,bc
    jr .copy
.inflate:
{inflate_runtime}\
    ld hl,${first['source']:04X}
    ld de,$7AB9
    ld bc,{len(first['data'])}
    ldir                       ; source sprite bytes outlive the in-place output
    ld ix,$7AB9
    ld de,${first['start']:04X}
    call inflate_fixed
    ld ix,${second['source']:04X}
    ld de,${second['start']:04X}
    call inflate_fixed
    ld ix,${third['source']:04X}
    ld de,${third['start']:04X}
    call inflate_fixed
    ld hl,$7AB9
    ld de,$7ABA
    ld bc,792
    ld (hl),0
    ldir                       ; restore display bytes borrowed as compressed input
    ld hl,$7AB9
    ld de,33
    ld b,25
.newline:
    ld (hl),$76
    add hl,de
    djnz .newline
    ld a,$CD
    ld ($492F),a
    ld hl,$43F7
    ld ($4930),hl
    pop ix                     ; restore the ROM's video continuation
    call $0F2B
    jp $492F                   ; original instructions, then original game
'''
        loader_source+=(HERE/'inflate_fixed.asm').read_text()
        loader_source+='\nlength_base:\n    dw 3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258\n'
        loader_source+='length_extra:\n    db '+','.join(map(str,[0]*8+[1]*4+[2]*4+[3]*4+[4]*4+[5]*4+[0]))+'\n'
        loader_source+='distance_base:\n    dw 1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577\n'
        loader_source+='distance_extra:\n    db '+','.join(map(str,[0]*4+[v for v in range(1,14) for _ in range(2)]))+'\ncopy_table:\n'+copy_table
        loader_source+=' ASSERT $ < $439B\n'
        loader,loader_labels=assemble(args.assembler,loader_source,tmp,'loader')
        assert len(loader)+len(intro)<=670
        put(temp_source,loader)
        stub,stub_labels=assemble(args.assembler,f''' OUTPUT "stub.bin"
 ORG $403C
bootstrap:
    ld sp,$7FFE
    push ix
    call $0F23
    ld hl,${temp_source:04X}
    ld de,$4082
    ld bc,{len(loader)}
    ldir
    jp $4082
 ASSERT $ <= $405D
''',tmp,'stub')
        put(0x403C,stub);jump(0x492F,0x403C)
        jump(0x4B35,labels['input_dispatch']);jump(0x49FA,labels['start_normal'])
        put(0x5EC8,b'\xCD'+struct.pack('<H',labels['score_increment']))
        put(0x5EDF,b'\xCD'+struct.pack('<H',labels['score_decrement']))
        for address,data in changes.items():
            if address not in (helper_address,0x4FA3) and not code_start<=address<code_end:put(address,data)
        put(0x4986,b'\xCD'+struct.pack('<H',labels['menu_input']))
        ending_address,(ending,ending_labels)=make_ending(args.assembler,tmp,labels)
        put(ending_address,ending)
        labels.update(ending_labels)
        put(0x4A1D,b'\xCD'+struct.pack('<H',labels['ans_init'])+b'\xC3\x29\x4A'+bytes(6))
        # Extend REM over the old SAVE title line. Keep a valid BASIC envelope
        # before USR starts, even though this gap holds replay bytes afterwards.
        put(0x407F,struct.pack('<H',0x7AA7-0x4081))
        put(0x7AA6,b'\x76')
        assert 0x4081+struct.unpack_from('<H',image,0x407F-BASE)[0]==0x7AA7
        for address in (0x4014,0x401A,0x401C):put(address,struct.pack('<H',BASIC_END))
        # The upper replay fragments are staged below BASIC_END and copied only
        # after USR has finished using the ROM calculator/workspace there.
        put(0x4016,original[0x4016-BASE:0x4018-BASE])
        image=image[:BASIC_END-BASE]
        assert len(image)<=16384-9
        labels.update(loader_labels);labels.update(stub_labels)
    name='ebdt2026.p';(out/name).write_bytes(image)
    (out/'ebdt2026.tzx').write_bytes(make_tape(image,'EBDT2026'))
    (out/'symbols.json').write_text(json.dumps(labels,indent=2)+'\n')
    report=dict(ram_kib=16,program_bytes=len(image),commands=len(commands),old_commands=len(old),
                replay_bytes=len(new_stream),model_bytes=len(model_bytes),old_replay_bytes=len(old_stream),
                runtime_bytes=len(runtime),ans_decoder_bytes=len(ans),gameplay_bytes=len(changes[helper_address]),stack=0x7FFE,permanent_end=TOP,
                stack_reserve=0x7FFE-TOP,basic_end=BASIC_END,free_bytes=sum(b-a for a,b in permanent.holes),
                temporary_loader_bytes=len(loader),fragments=len(fragments),
                assets=[{k:v for k,v in a.items() if k not in ('data','raw')} for a in assets],
                snapshot_sha256=hashlib.sha256(image).hexdigest(),replay_sha256=hashlib.sha256(commands).hexdigest())
    (out/'build.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
