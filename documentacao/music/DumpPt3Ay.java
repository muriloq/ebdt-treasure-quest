import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HexFormat;
import ghidra.app.emulator.EmulatorHelper;
import ghidra.app.script.GhidraScript;

public class DumpPt3Ay extends GhidraScript {
    @Override
    public void run() throws Exception {
        var entryInit = toAddr(0x5B83);
        var entryPlay = toAddr(0x5B85);
        var audioOutput = toAddr(0x6169);
        var state = toAddr(0x5B8A);
        var stack = toAddr(0xBFF0);
        var end = toAddr(0x4009);
        var emulator = new EmulatorHelper(currentProgram);
        try (var output = Files.newBufferedWriter(Path.of(getScriptArgs()[0]))) {
            emulator.setBreakpoint(audioOutput);
            emulator.setBreakpoint(end);
            emulator.writeRegister("HL", 0x653B);
            for (int frame = -1; frame < 30000; frame++) {
                emulator.writeRegister(emulator.getStackPointerRegister(), stack.getOffset());
                emulator.writeMemoryValue(stack, 2, end.getOffset());
                emulator.writeRegister(emulator.getPCRegister(), (frame == -1 ? entryInit : entryPlay).getOffset());
                if (!emulator.run(monitor) || !emulator.getExecutionAddress().equals(audioOutput)) {
                    throw new IllegalStateException("Quadro " + frame + " em " + emulator.getExecutionAddress()
                        + " SP=" + emulator.readRegister(emulator.getStackPointerRegister()) + " " + emulator.getLastError());
                }
                if (emulator.readRegister(emulator.getStackPointerRegister()).intValue() != stack.getOffset()) {
                    println("Pilha no quadro " + frame + " SP=" + emulator.readRegister(emulator.getStackPointerRegister()) +
                        " flag=" + Byte.toUnsignedInt(emulator.readMemoryByte(state)) +
                        " pos=" + HexFormat.of().formatHex(emulator.readMemory(toAddr(0x5B8B), 2)) +
                        " AY=" + HexFormat.of().formatHex(emulator.readMemory(toAddr(0x626C), 14)));
                }
                if (frame == -1) {
                    continue;
                }
                if ((emulator.readMemoryByte(state) & 128) != 0) {
                    println("Fim da música PT3 após " + frame + " quadros");
                    return;
                }
                output.write(HexFormat.of().formatHex(emulator.readMemory(toAddr(0x626C), 14)));
                output.newLine();
            }
            throw new IllegalStateException("Fim da música PT3 não encontrado");
        } finally {
            emulator.dispose();
        }
    }
}
