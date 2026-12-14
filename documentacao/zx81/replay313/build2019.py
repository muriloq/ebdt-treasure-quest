#!/usr/bin/env python3
"""Add the full replay to the musical 2019 edition, within its existing 32 KiB."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import zlib

from build import ROOT, HERE, BASE, assemble, encode_replay, decode_replay, make_tape
from ending import make_ending
from menus import patch_prompt
from intro import make_intro
from gameplay import patches
from zx81.replay313.peixe_rastejante import passos_peixe


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assembler", type=Path, default=Path("/home/muriloq/sjasmplus/sjasmplus"))
    parser.add_argument("--output", type=Path, default=HERE / "build2019")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    original_path = ROOT / "golden/ebdt2019.p"
    original = original_path.read_bytes()
    rooms = json.loads((ROOT / "CoCo/port/replay_313.json").read_text())["salas"]
    assert [r["sala"] for r in rooms] == list(range(1, 313))
    commands = bytes(c for room in rooms for c in room["comandos"])
    replay = encode_replay(commands)
    assert decode_replay(replay) == commands
    compressor = zlib.compressobj(9, zlib.DEFLATED, -12, 8, zlib.Z_FIXED)
    compressed = compressor.compress(replay) + compressor.flush()
    assert compressed[0] & 7 == 3
    assert zlib.decompress(compressed, -12) == replay
    for name, data in (("commands.bin", commands), ("replay.rle", replay), ("replay.deflate", compressed)):
        (out / name).write_bytes(data)

    # Reuse the tested state machine with the actual 2019 addresses.
    runtime_source = (HERE / "runtime.asm").read_text()
    addresses = {"49F0":"4743", "4B38":"487F", "49FF":"4752", "492F":"4691",
                 "4B74":"48B9", "5ECB":"582A", "5EE2":"5841", "49F4":"4747", "49F6":"4749"}
    for old, new in addresses.items():
        runtime_source = runtime_source.replace("$" + old, "$" + new)
    first=runtime_source.index('score_increment:')
    last=runtime_source.index('draw_name:',first)
    runtime_source=runtime_source[:first]+'''score_increment:
score_decrement:
    ld a,(full_active)
    bit 1,l                    ; footer life address: bit1=0; treasure points: bit1=1
    jr z,.test
    and 1                      ; unlimited lives must still count treasure points
.test:
    or a
    ret nz
    ld a,($4743)
    ret

'''+runtime_source[last:]
    runtime_source = runtime_source.replace("input_dispatch:\n", "input_dispatch:\n    call sample_input\n")
    runtime_source = runtime_source.replace("($4025)", "(sampled_key)")
    runtime_source = runtime_source.replace('full_instructions:\n    xor a\n    ld (full_active),a\n    ld (code_index),a',
                                             'full_instructions:\n    call final_cleanup')
    # Its menu uses music duration instead of BC/DE software counters, so the
    # shorter input adapter fits in the already reclaimed intro gap at $4486.
    runtime_source = runtime_source[:runtime_source.index('; Preserve the original attract-mode delay')]
    runtime_source = runtime_source.replace("full_input:\n", """full_input:
    ld a,(fx_pending)
    or a
    jr z,.no_fx
    xor a
    ld (fx_pending),a
    ld a,2
    call $5B46                  ; original AY vine effect, after SFX initialization
.no_fx:
""")
    runtime_source = runtime_source.replace("ld (full_active),a\n    and 1", "ld (full_active),a\n    ld (fx_pending),a\n    and 1",1)
    runtime_source += "\nfx_pending: db 0\nsampled_key: dw $FFFF\nimage_end:\n ASSERT $ < $4636\n"
    instructions_start = 0x78B0
    instructions_end = 0x7AA6
    staging_start = 0xB100
    instructions_copy = staging_start + (0x4C08 - 0x403C)
    hadouken_staging = 0xA660
    hadouken_tail_staging = 0xA3E8
    hadouken_head_size = 0x1A0
    hadouken_tail_size = 0xA400 - hadouken_tail_staging
    fish_movement_data = 0xB0C0
    prison_fish = 0x8C38 + 89 * 10 + 8
    prison_walls = prison_fish - 3
    prison_movement = prison_fish - 6
    assert original[prison_fish-BASE] == 0x3A
    assert original[prison_walls-BASE] & 3 == 3
    first=runtime_source.index('code_keys:')
    last=runtime_source.index('name:',first)
    bank_lines=runtime_source[first:last].splitlines()
    game_line=next(line for line in bank_lines if line.startswith('game_keys:'))
    keys_line=next(line for line in bank_lines if line.startswith('code_keys:'))
    pattern_line=next(line for line in bank_lines if line.startswith('code_pattern:'))
    runtime_source=runtime_source[:first]+runtime_source[last:]
    with tempfile.TemporaryDirectory(prefix="ebdt2019-demo-") as tmp:
        tmp = Path(tmp)
        bank,bank_labels=assemble(args.assembler,
            ' OUTPUT "bank.bin"\n ORG $403C\n'+game_line+'\n ORG $405D\n'+keys_line+'\n ORG $4065\n'+pattern_line+'\n',tmp,'bank')
        assert len(bank)==38
        bank_equ=''.join(f'{name} EQU ${bank_labels[name]:04X}\n' for name in ('game_keys','code_keys','code_pattern'))
        runtime, labels = assemble(args.assembler,
            ' OUTPUT "runtime.bin"\n ORG $440A\nruntime_image:\n'
            f'STACK_TOP EQU $BFF0\nREPLAY_OUTPUT EQU $A800\nCOMMAND_COUNT EQU {len(commands)}\n' + bank_equ + f'sample_input EQU ${instructions_start:04X}\n'
            + f'''copy_hadouken:
    ld hl,${hadouken_staging:04X}
    ld de,${instructions_start:04X}
    ld bc,${hadouken_head_size:04X}
    ldir
    ld hl,${hadouken_tail_staging:04X}
    ld bc,${hadouken_tail_size:04X}
    ldir
    ld hl,($400C)
    jp $46C1
 ASSERT $ <= $4448
 INCBIN "{original_path}", $-{BASE}, $4448-$
'''
            + '''final_cleanup:
    xor a
    ld (code_index),a
    ld (fx_pending),a
    ld (full_active),a
    ld ($4743),a
    ld hl,$3ECD
    ld ($4C8A),hl
    ld ($4C92),hl
    ld a,$D7
    ld ($7AC5),a
    jp $5A4C                   ; restart instruction music after leaving gameplay
 ASSERT $ <= $4466
'''
            + f' INCBIN "{original_path}", $-{BASE}, $4486-$\n'
            + '''menu_sampled:
    call check_code
    ld hl,(sampled_key)
    ld a,h
    and $F8
    cp $F8
    ld a,l
    ret z
    ld a,$FF
    ret
 ASSERT $ <= $4499
'''
            + f' INCBIN "{original_path}", $-{BASE}, $4499-$\n' + runtime_source, tmp, "runtime")
        assert 0x9A00 + len(runtime) <= 0x9C40
        menu_equ = "".join(f"{name} EQU ${labels[name]:04X}\n"
                           for name in ("sampled_key", "read_key", "menu_sampled", "input_dispatch", "full_active"))
        lift, cycle = passos_peixe()
        movement = bytes([lift]) + cycle + bytes([0xC9, len(cycle) + 1])
        hadouken, hadouken_labels = assemble(args.assembler,
            f' OUTPUT "hadouken.bin"\n ORG ${instructions_start:04X}\n'
            f'PRISON_FISH EQU ${prison_fish:04X}\nPRISON_WALLS EQU ${prison_walls:04X}\n'
            f'PRISON_MOVEMENT EQU ${prison_movement:04X}\nfish_sine EQU ${fish_movement_data:04X}\n' + menu_equ
            + (HERE / "hadouken2019.asm").read_text(), tmp, "hadouken")
        hadouken_size = hadouken_head_size + hadouken_tail_size
        assert len(hadouken) <= hadouken_size <= instructions_end - instructions_start
        hadouken = hadouken.ljust(hadouken_size, b'\0')
        labels.update(hadouken_labels)
        labels["menu_input"] = labels["menu_hadouken"]
        # Bootstrap temporarily replaces intro bytes; a 14-byte trampoline in the
        # unused system-variable gap restores them before the original startup.
        bootstrap = ''' OUTPUT "bootstrap.bin"
 ORG $4082
bootstrap:
    ld sp,$BFF0
    ld hl,$C000
    ld ($4004),hl
    ld iy,$4000
    push ix
    call $0F23
    ld ix,$9D00
    ld de,$A800
    call inflate_fixed
    pop ix
    ld a,$CD
    ld ($5A0A),a
    ld hl,$0F2B
    ld ($5A0B),hl                ; original CALL SLOW, then original AY setup
    jp $403C
length_base EQU $9C40
length_extra EQU $9C7A
distance_base EQU $9C97
distance_extra EQU $9CD3
'''
        bootstrap += (HERE / "inflate_fixed.asm").read_text()
        bootstrap += '\n ASSERT $-$4082 <= $100\n'
        boot, boot_labels = assemble(args.assembler, bootstrap, tmp, "bootstrap")
        labels.update(boot_labels)
        tramp, trampoline_labels = assemble(args.assembler, f''' OUTPUT "trampolines.bin"
 ORG $403C
restore_intro:
    ld hl,$A300
    ld de,$4082
    ld bc,{len(boot)}
    ldir
    jp $5A0A
install_runtime:
    ld hl,$B100+($4C08-$403C)-1
    ld de,$4C07
    ld bc,$4C08-$403C
    lddr
    jp ${labels["copy_hadouken"]:04X}
 ASSERT $ <= $405D
''', tmp, "trampolines")
        labels.update(trampoline_labels)
        image = bytearray(original)
        patch_prompt(image,0x7A86)
        image.extend(bytes(0xA300 + len(boot) - BASE - len(image)))

        def put(address, data):
            image[address-BASE:address-BASE+len(data)] = data

        def jump(address, label):
            put(address, b"\xC3" + struct.pack("<H", labels[label]))

        instructions = bytes(image[instructions_start-BASE:instructions_end-BASE])
        assert instructions[-1] == 0xFF
        put(0x4695, struct.pack("<H", instructions_copy))
        put(0x403C, tramp)
        put(0x4082, boot)
        put(0x9A00, runtime)
        length_base = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258]
        distance_base = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
        tables = struct.pack("<29H", *length_base) + bytes([0]*8 + [1]*4 + [2]*4 + [3]*4 + [4]*4 + [5]*4 + [0])
        tables += struct.pack("<30H", *distance_base) + bytes([0]*4 + [n for n in range(1,14) for _ in range(2)])
        put(0x9C40, tables)
        put(0x9D00, compressed)
        put(0xA300, original[0x4082-BASE:0x4082-BASE+len(boot)])
        jump(0x5A0A, "bootstrap")
        jump(0x46BE, "install_runtime")
        jump(0x487C, "input_with_enter")
        jump(0x4CD6, "input_after_respawn")
        jump(0x474D, "start_normal")
        put(0x5827,b'\xCD'+struct.pack('<H',labels['score_increment']))
        put(0x583E,b'\xCD'+struct.pack('<H',labels['score_decrement']))
        put(0x46E2, b"\xCD" + struct.pack("<H", labels["menu_input"]))
        put(0x4F49, b"\xCD" + struct.pack("<H", labels["lower_creature_movement"]))
        ending_address,(ending,ending_labels)=make_ending(args.assembler,tmp,labels,edition2019=True)
        put(ending_address,ending)
        labels.update(ending_labels)
        # ZX81 instruction fetches above $8000 are display fetches without
        # M1NOT. Keep BOTH parts of the new collision code in dead intro gaps.
        changes,game_labels=patches(assemble,args.assembler,tmp,0x439B,
                                   edition2019=True,tail_address=labels['image_end'])
        assert 0x439B+len(changes[0x439B])<=0x43EB
        assert labels['image_end']+len(changes[labels['image_end']])<=0x4633
        put(0x440A,runtime)
        for address,data in changes.items():put(address,data)
        labels.update(game_labels)
        # Install once. Subsequent instruction screens must preserve the live
        # page pointers, and must not execute a temporary bootstrap trampoline.
        put(0x46BE,b'\x2A\x0C\x40')
        put(0x403C,bank[:14]);put(0x405D,bank[14:22]);put(0x4065,bank[22:])
        runtime_image=bytes(image[0x403C-BASE:0x4C08-BASE])
        assert 0xA800+len(replay)<=fish_movement_data
        assert fish_movement_data+len(movement)<=0xB100
        assert 0xB100+len(runtime_image)<0xBFF0
        assert all(labels[name]<0x8000 for name in ('input_dispatch','sample_input'))
        assert all(game_labels[name]<0x8000 for name in ('draw_after_move','compare_cell','compare_tail','gameplay_end'))
        # These bytes still belong to the intro. Install the complete block,
        # including its comparison CALL, only after the intro has returned.
        put(0x439B,original[0x439B-BASE:0x4C08-BASE])
        put(0x403C,tramp);put(0x405D,original[0x405D-BASE:0x4082-BASE])
        jump(0x46BE,"install_runtime")
        # Reclaim the input decoder while the intro runs. The existing initial
        # restore trampoline is reused to restore this block before instructions.
        intro_address=0x4879
        intro,intro_labels=make_intro(args.assembler,tmp,intro_address,edition2019=True)
        restore_length=intro_address+len(intro)-0x4691
        intro,intro_labels=make_intro(args.assembler,tmp,intro_address,
                                      edition2019=True,restore_length=restore_length)
        assert intro_address+len(intro)<0x4B16
        assert 0xA400+restore_length <= hadouken_staging
        assert hadouken_staging + hadouken_head_size <= 0xA800
        assert 0xA300 + len(boot) <= hadouken_tail_staging
        image.extend(bytes(0xA400+restore_length-BASE-len(image)))
        put(0x4695, struct.pack("<H", instructions_copy))
        saved=bytes(image[0x4691-BASE:0x4691-BASE+restore_length])
        put(0xA400,saved)
        put(intro_address,intro)
        put(0x4691,b'\xC3\x3C\x40')
        put(0x5A30,b'\xC3'+struct.pack('<H',intro_labels['intro_start']))
        put(0x5A33,b'\xC3'+struct.pack('<H',intro_labels['intro_test']))
        put(0xA300+0x4111-0x4082,b'\xC3'+struct.pack('<H',intro_labels['intro_delay']))
        labels.update(intro_labels)
        image.extend(bytes(0xB100+len(runtime_image)-BASE-len(image)))
        # The full intro writes well past the title display file. Only copy
        # the new executable bytes into that area once the intro has ended.
        put(hadouken_staging, hadouken[:hadouken_head_size])
        put(hadouken_tail_staging, hadouken[hadouken_head_size:])
        put(fish_movement_data, movement)
        put(0xB100,runtime_image)
        assert BASE + len(image) == instructions_copy
        image.extend(instructions)
        end = BASE + len(image)
        assert end + 256 < 0xBFF0
        for address in (0x4014, 0x401A, 0x401C):
            put(address, struct.pack("<H", end))
        put(0x4016, struct.pack("<H", end-1))
        # Sound player, module, effects bank and original demo are byte-exact.
        for start, stop in ((0x5A39,0x74EE),(0x8433,0x8540)):
            assert image[start-BASE:stop-BASE] == original[start-BASE:stop-BASE]
        (out / "ebdt2019-demo313.p").write_bytes(image)
        loader_source = (ROOT / "disasm/ebdt2019_carregador_fita.asm").read_text()
        loader_source = loader_source.replace('$A000', '$C000').replace(
            'OUTPUT "ebdt2019_carregador_fita.p"', 'OUTPUT "ramtop.bin"')
        loader, _ = assemble(args.assembler, loader_source, tmp, "ramtop")
        (out / "ramtop.p").write_bytes(loader)
        (out / "ebdt2019-demo313.tzx").write_bytes(make_tape(image, "EBDT2019", loader=loader))
    (out / "symbols.json").write_text(json.dumps(labels, indent=2) + "\n")
    report = dict(edition=2019, ram_kib=32, commands=len(commands), rooms=313,
                  rle_bytes=len(replay), deflate_bytes=len(compressed), runtime_bytes=len(runtime),
                  bootstrap_bytes=len(boot), program_bytes=len(image), replay_end=hex(0xA800+len(replay)),
                  staging_start=hex(0xB100),staging_bytes=len(runtime_image),
                  stack=hex(0xBFF0), free_before_stack=0xBFF0-end,
                  replay_sha256=hashlib.sha256(commands).hexdigest(),
                  original_sha256=hashlib.sha256(original).hexdigest())
    (out / "build.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
