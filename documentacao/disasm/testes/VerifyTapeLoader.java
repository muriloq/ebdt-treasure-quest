import java.util.Arrays;
import ghidra.app.script.GhidraScript;
import ghidra.app.emulator.EmulatorHelper;

public class VerifyTapeLoader extends GhidraScript {
    private void require(boolean condition, String detail) {
        if (!condition) throw new AssertionError(detail);
    }

    private int readWord(EmulatorHelper emu, int address) {
        byte[] bytes = emu.readMemory(toAddr(address), 2);
        return (bytes[0] & 255) | ((bytes[1] & 255) << 8);
    }

    private void checkStack(int top, int size) throws Exception {
        EmulatorHelper emu = new EmulatorHelper(currentProgram);
        try {
            int oldSp = top - size;
            int errSp = top - 4;
            byte[] stack = new byte[size];
            for (int i = 0; i < stack.length; i++) stack[i] = (byte)(17 + i * 11);
            stack[0] = 0x34;
            stack[1] = 0x12;
            emu.writeMemory(toAddr(oldSp), stack);
            emu.writeMemoryValue(toAddr(0x4004), 2, top);
            emu.writeMemoryValue(toAddr(0x4002), 2, errSp);
            emu.writeRegister("SP", oldSp);
            emu.writeRegister("PC", 0x4082);
            emu.writeRegister("IY", 0x4000);
            for (int steps = 0; emu.getExecutionAddress().getOffset() != 0x1234; steps++) {
                require(steps < 500, "USR did not return");
                require(emu.step(monitor), emu.getLastError());
            }
            int newTop = Math.max(top, 0xA000);
            require(readWord(emu, 0x4004) == newTop, "RAMTOP");
            require(readWord(emu, 0x4002) == newTop - 4, "ERR_SP");
            require(emu.readRegister("SP").intValue() == newTop - size + 2, "SP on return");
            require(emu.readRegister("BC").intValue() == 0, "USR result");
            require(emu.readRegister("IY").intValue() == 0x4000, "IY");
            require(Arrays.equals(stack, emu.readMemory(toAddr(newTop - size), size)), "Stack bytes");
            println(String.format("PASS RAMTOP %04X -> %04X, %d stack bytes", top, newTop, size));
        } finally {
            emu.dispose();
        }
    }

    public void run() throws Exception {
        checkStack(0x8000, 18);
        checkStack(0x9FF8, 32);
        checkStack(0xA000, 10);
        checkStack(0xC000, 18);
    }
}
