#!/usr/bin/env python3
"""Build the original ZX81 game with its additional, lossless 313-room demo."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zlib

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from CoCo.port.replay import encode_replay, decode_replay
from docs.gerar_fita_zx81 import make_tape

BASE = 0x4009
BOOT = 0x7DE0
RUNTIME = 0x453D
RUNTIME_SOURCE = 0x8000
TABLES = 0x8400
COMPRESSED = 0x8500
REPLAY_OUTPUT = 0x9000


def assemble(assembler, source, directory, name):
    asm = directory / (name + ".asm")
    asm.write_text(source)
    symbols = directory / (name + ".sym")
    subprocess.run([str(assembler), "--nologo", f"--sym={symbols}", str(asm)],
                   cwd=directory, check=True)
    labels = {}
    for line in symbols.read_text().splitlines():
        key, _, value = line.partition(": EQU ")
        if value:
            labels[key] = int(value.rstrip("H"), 16)
    return (directory / (name + ".bin")).read_bytes(), labels


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assembler", type=Path, default=Path("/home/muriloq/sjasmplus/sjasmplus"))
    parser.add_argument("--output", type=Path, default=HERE / "build")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    route = ROOT / "CoCo/port/replay_313.json"
    rooms = json.loads(route.read_text())["salas"]
    assert len(rooms) == 312
    assert [r["sala"] for r in rooms] == list(range(1, 313))
    commands = bytes(c for room in rooms for c in room["comandos"])
    replay = encode_replay(commands)
    assert decode_replay(replay) == commands
    compressor = zlib.compressobj(9, zlib.DEFLATED, -12, 8, zlib.Z_FIXED)
    compressed = compressor.compress(replay) + compressor.flush()
    assert compressed[0] & 7 == 3, "Expected a final fixed-Huffman block"
    assert zlib.decompress(compressed, -12) == replay
    assert COMPRESSED + len(compressed) < REPLAY_OUTPUT
    (out / "replay.rle").write_bytes(replay)
    (out / "replay.deflate").write_bytes(compressed)
    (out / "commands.bin").write_bytes(commands)

    with tempfile.TemporaryDirectory(prefix="ebdt-zx81-") as tmp:
        tmp = Path(tmp)
        runtime, labels = assemble(args.assembler,
            f' OUTPUT "runtime.bin"\n ORG ${RUNTIME:04X}\n'
            f'STACK_TOP EQU $BFF0\nREPLAY_OUTPUT EQU ${REPLAY_OUTPUT:04X}\nCOMMAND_COUNT EQU {len(commands)}\n'
            + (HERE / "runtime.asm").read_text(), tmp, "runtime")
        assert RUNTIME_SOURCE + len(runtime) <= TABLES
        bootstrap = f''' OUTPUT "bootstrap.bin"
 ORG ${BOOT:04X}
bootstrap:
    ld sp,$BFF0
    ld hl,$C000
    ld ($4004),hl
    ld iy,$4000
    push ix
    call $0F23                  ; FAST: stop video NMI before DEFLATE
    ld ix,${COMPRESSED:04X}
    ld de,${REPLAY_OUTPUT:04X}
    call inflate_fixed
    pop ix                      ; IX is the ROM video continuation, not scratch
    call $0F2B                  ; SLOW: restore video before the original intro
    ld a,$CD
    ld ($4082),a
    ld hl,$0A2A
    ld ($4083),hl
    jp $4082
install_runtime:
    ld hl,${RUNTIME_SOURCE:04X}
    ld de,${RUNTIME:04X}
    ld bc,{len(runtime)}
    ldir
    ld a,$2A
    ld ($495C),a
    ld hl,$400C
    ld ($495D),hl
    jp $495C
length_base EQU ${TABLES:04X}
length_extra EQU ${TABLES + 58:04X}
distance_base EQU ${TABLES + 87:04X}
distance_extra EQU ${TABLES + 147:04X}
'''
        bootstrap += (HERE / "inflate_fixed.asm").read_text()
        bootstrap += '\n ASSERT $ < $7FC0\n'
        boot, boot_labels = assemble(args.assembler, bootstrap, tmp, "bootstrap")
        labels.update(boot_labels)

        # Keep every original byte except explicit hooks and saved-area bounds.
        original = (ROOT / "golden/ebdt.p").read_bytes()
        image = bytearray(original)
        from menus import patch_prompt
        patch_prompt(image,0x48B4)
        image.extend(bytes(COMPRESSED + len(compressed) - BASE - len(image)))

        def put(address, value):
            image[address - BASE:address - BASE + len(value)] = value

        def jump(address, target):
            put(address, b"\xC3" + struct.pack("<H", target))

        put(BOOT, boot)
        put(RUNTIME_SOURCE, runtime)
        length_base = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258]
        length_extra = [0]*8 + [1]*4 + [2]*4 + [3]*4 + [4]*4 + [5]*4 + [0]
        distance_base = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
        distance_extra = [0]*4 + [n for n in range(1,14) for _ in range(2)]
        tables = struct.pack("<29H", *length_base) + bytes(length_extra)
        tables += struct.pack("<30H", *distance_base) + bytes(distance_extra)
        put(TABLES, tables)
        put(COMPRESSED, compressed)
        jump(0x4082, BOOT)
        jump(0x495C, labels["install_runtime"])
        jump(0x4B35, labels["input_dispatch"])
        jump(0x49FA, labels["start_normal"])
        jump(0x5EC8, labels["score_increment"])
        jump(0x5EDF, labels["score_decrement"])
        put(0x4986, b"\xCD" + struct.pack("<H", labels["menu_input"]))
        from ending import make_ending
        ending_address, (ending, ending_labels) = make_ending(args.assembler, tmp, labels)
        put(ending_address, ending)
        labels.update(ending_labels)
        end = BASE + len(image)
        for address in (0x4014, 0x401A, 0x401C):
            put(address, struct.pack("<H", end))
        put(0x4016, struct.pack("<H", end-1))
        program = out / "ebdt-demo313.p"
        program.write_bytes(image)

        # The ROM LOAD must have an adequate RAMTOP before reading the >16K file.
        loader_source = (ROOT / "disasm/ebdt2019_carregador_fita.asm").read_text()
        loader_source = loader_source.replace('$A000', '$C000').replace(
            'OUTPUT "ebdt2019_carregador_fita.p"', 'OUTPUT "ramtop.bin"')
        loader, _ = assemble(args.assembler, loader_source, tmp, "ramtop")
        (out / "ramtop.p").write_bytes(loader)
        (out / "ebdt-demo313.tzx").write_bytes(make_tape(image, "EBDT313", loader=loader))

    (out / "symbols.json").write_text(json.dumps(labels, indent=2) + "\n")
    report = dict(ram_kib=32, commands=len(commands), rooms=313, rle_bytes=len(replay),
                  deflate_bytes=len(compressed), runtime_bytes=len(runtime),
                  bootstrap_bytes=len(boot), program_bytes=len(image),
                  replay_sha256=hashlib.sha256(commands).hexdigest(),
                  original_sha256=hashlib.sha256(original).hexdigest())
    (out / "build.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
