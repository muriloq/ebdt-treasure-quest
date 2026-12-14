// Captura a apresentação original do snapshot Z80 importado em $4009.
// Argumento: arquivo binário de saída (espera, PC e 768 células por quadro).
import ghidra.app.emulator.EmulatorHelper;
import ghidra.app.script.GhidraScript;
import java.io.BufferedOutputStream;
import java.io.DataOutputStream;
import java.nio.file.Files;
import java.nio.file.Path;

public class CapturarApresentacao extends GhidraScript {
    private static final int ENTRY = 0x4082;
    private static final int EXIT = 0x492F;
    private static final int D_FILE = 0x400C;
    private static final int PAGE_BYTES = 24 * 33 + 1;

    private int wordAt(EmulatorHelper cpu, int address) {
        byte[] bytes = cpu.readMemory(toAddr(address), 2);
        return (bytes[0] & 255) | ((bytes[1] & 255) << 8);
    }

    private void returnFromCall(EmulatorHelper cpu) {
        int sp = cpu.readRegister("SP").intValue() & 0xFFFF;
        cpu.writeRegister(cpu.getPCRegister(), wordAt(cpu, sp));
        cpu.writeRegister("SP", sp + 2);
    }

    private void capture(EmulatorHelper cpu, DataOutputStream out, int delay, int caller) throws Exception {
        byte[] page = cpu.readMemory(toAddr(wordAt(cpu, D_FILE)), PAGE_BYTES);
        out.writeShort(delay);
        out.writeShort(caller);
        for (int row = 0; row < 24; row++) {
            if (page[row * 33] != 0x76) throw new IllegalStateException("Linha de vídeo inválida");
            out.write(page, row * 33 + 1, 32);
        }
    }

    @Override
    public void run() throws Exception {
        var cpu = new EmulatorHelper(currentProgram);
        try (var out = new DataOutputStream(new BufferedOutputStream(
                Files.newOutputStream(Path.of(getScriptArgs()[0]))))) {
            cpu.writeRegister("SP", 0xB000);
            cpu.writeRegister(cpu.getPCRegister(), ENTRY);
            int frames = 0;
            for (int step = 0; step < 4_000_000; step++) {
                int pc = (int)cpu.getExecutionAddress().getOffset();
                if (pc == EXIT) {
                    println("Apresentação concluída com " + frames + " esperas.");
                    return;
                }
                if (pc == 0x0A2A) {  // CLS da ROM.
                    byte[] blank = new byte[PAGE_BYTES];
                    for (int i = 0; i < blank.length; i += 33) blank[i] = 0x76;
                    cpu.writeMemory(toAddr(wordAt(cpu, D_FILE)), blank);
                    returnFromCall(cpu);
                    continue;
                }
                if (pc == 0x410B || pc == 0x410D || pc == 0x64FE || pc == 0x6500) {
                    int delay = pc == 0x410B || pc == 0x64FE ? 15
                            : cpu.readRegister("AF").intValue() >> 8 & 255;
                    int caller = wordAt(cpu, cpu.readRegister("SP").intValue() & 0xFFFF);
                    capture(cpu, out, delay, caller);
                    // O contador termina com Z ativo. Preserve HL como a rotina.
                    int af = cpu.readRegister("AF").intValue() & 0xFFFF;
                    cpu.writeRegister("AF", (pc == 0x410B || pc == 0x64FE ? 0x0F00 : af & 0xFF00) | 0x42);
                    returnFromCall(cpu);
                    frames++;
                    continue;
                }
                if (!cpu.step(monitor))
                    throw new IllegalStateException("PC inesperado $" + Integer.toHexString(pc)
                            + ": " + cpu.getLastError());
            }
            throw new IllegalStateException("A apresentação não chegou às instruções.");
        } finally {
            cpu.dispose();
        }
    }
}
