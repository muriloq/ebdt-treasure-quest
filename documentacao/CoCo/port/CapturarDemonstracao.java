// Captura a demonstração do snapshot original importado em $4009.
// Argumento: caminho do arquivo binário de saída.
import ghidra.app.emulator.EmulatorHelper;
import ghidra.app.script.GhidraScript;
import java.io.BufferedOutputStream;
import java.io.DataOutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;

public class CapturarDemonstracao extends GhidraScript {
    private static final int PAGE_SIZE = 24 * 33 + 1;
    private static final int PAGE_A = 0x4082;
    private static final int PAGE_B = 0x7AB9;
    private static final int D_FILE = 0x400C;
    private static final int ROOM = 0x49F8;
    private static final int ROOM_TABLE = 0x6D88;

    private EmulatorHelper cpu;
    private final int[][] tags = new int[2][PAGE_SIZE];
    private final byte[][] taggedCodes = new byte[2][PAGE_SIZE];

    private int byteAt(int address) {
        return cpu.readMemoryByte(toAddr(address)) & 0xFF;
    }

    private int wordAt(int address) {
        return byteAt(address) | (byteAt(address + 1) << 8);
    }

    private int reg(String name) {
        return cpu.readRegister(name).intValue() & 0xFFFF;
    }

    private int pageIndex(int base) {
        if (base == PAGE_A) return 0;
        if (base == PAGE_B) return 1;
        throw new IllegalStateException("Página inesperada: " + Integer.toHexString(base));
    }

    private void mark(int address, int tag, int code) {
        int index = address >= PAGE_B ? 1 : 0;
        int offset = address - (index == 0 ? PAGE_A : PAGE_B);
        if (offset >= 0 && offset < PAGE_SIZE) {
            tags[index][offset] = tag;
            taggedCodes[index][offset] = (byte)code;
        }
    }

    private void moveTag(int to, int from) {
        int index = to >= PAGE_B ? 1 : 0;
        int base = index == 0 ? PAGE_A : PAGE_B;
        mark(to, tags[index][from - base], taggedCodes[index][from - base]);
    }

    private void capture(DataOutputStream out, int kind) throws Exception {
        int page = wordAt(D_FILE);
        int index = pageIndex(page);
        int record = wordAt(ROOM);
        if (record < ROOM_TABLE || (record - ROOM_TABLE) % 10 != 0) {
            throw new IllegalStateException("Registro de tela inesperado: " + record);
        }
        byte[] image = cpu.readMemory(toAddr(page), PAGE_SIZE);
        out.writeByte(kind);
        out.writeShort((record - ROOM_TABLE) / 10);
        out.write(image);
        for (int i = 0; i < PAGE_SIZE; i++) {
            out.writeShort(image[i] == taggedCodes[index][i] ? tags[index][i] : 0);
        }
    }

    private void initialize() {
        cpu.writeRegister("SP", 0xB000);
        cpu.writeRegister(cpu.getPCRegister(), 0x49FD);
        byte[] score = cpu.readMemory(toAddr(0x4997), 32);
        for (int base : new int[]{PAGE_A, PAGE_B}) {
            byte[] page = new byte[PAGE_SIZE];
            for (int i = 0; i < 25; i++) page[i * 33] = 0x76;
            Arrays.fill(page, 22 * 33 + 1, 23 * 33, (byte)0x8A);
            for (int i = 0; i < 32; i++) page[23 * 33 + 1 + i] = (byte)(score[i] - 0x32);
            cpu.writeMemory(toAddr(base), page);
        }
        cpu.writeMemory(toAddr(0x49F4), new byte[]{(byte)0xB9, 0x7A, (byte)0x82, 0x40});
        cpu.writeMemory(toAddr(0x4025), new byte[]{(byte)0xFF, (byte)0xFF});
    }

    @Override
    public void run() throws Exception {
        cpu = new EmulatorHelper(currentProgram);
        try (var out = new DataOutputStream(new BufferedOutputStream(
                Files.newOutputStream(Path.of(getScriptArgs()[0]))))) {
            initialize();
            int gameplay = 0;
            int flash = 0;
            int death = 0;
            int wrappedTag = 0;
            int wrappedCode = 0;
            int graphicStart = 0;
            for (int instructions = 0; instructions < 6_000_000; instructions++) {
                int pc = (int)cpu.getExecutionAddress().getOffset();
                switch (pc) {
                    case 0x49FD:
                        if (gameplay != 0) {
                            println("Passos de jogo: " + gameplay + ", giro de morte: " + death);
                            return;
                        }
                        break;
                    case 0x4AA4:
                        Arrays.fill(tags[pageIndex(reg("HL"))], 0);
                        break;
                    case 0x4B02:
                        capture(out, 0);
                        gameplay++;
                        break;
                    case 0x4F85: // queda antes das piscadas
                        capture(out, 1);
                        break;
                    case 0x4FE4: // alterna personagem e fundo durante as piscadas
                    case 0x4FEF:
                        capture(out, 1);
                        flash++;
                        break;
                    case 0x500C:
                        capture(out, 2);
                        death++;
                        break;
                    case 0x50D2: // texto impresso linha a linha
                    case 0x50DF:
                    case 0x50EB:
                        capture(out, pc == 0x50EB ? 4 : 3);
                        if (pc == 0x50EB) {
                            println("Passos de jogo: " + gameplay + ", piscadas: " + flash
                                    + ", giro de morte: " + death);
                            return;
                        }
                        break;
                    case 0x4FAA: { // fonte de uma célula do Kid
                        int code = reg("BC") >> 8;
                        mark(reg("HL"), code == 0 ? 0 : reg("DE"), code);
                        break;
                    }
                    case 0x4FDE:
                        mark(reg("HL"), 0xFFFF, 0x95);
                        break;
                    case 0x5121:
                        graphicStart = -1;
                        break;
                    case 0x5127:
                        graphicStart = 0;
                        break;
                    case 0x512D:
                        graphicStart = reg("DE");
                        break;
                    case 0x5152: { // fonte de uma célula do desenho genérico
                        int code = reg("BC") >> 8;
                        if (graphicStart >= 0) {
                            int tag = graphicStart == 0 ? 0 : reg("DE");
                            mark(reg("HL"), tag, code);
                        }
                        break;
                    }
                    case 0x536F: {
                        int code = byteAt(pc) == 0x70 ? reg("BC") >> 8 : reg("AF") >> 8;
                        mark(reg("HL"), code == 0 ? 0 : 0xFFFE, code);
                        break;
                    }
                    case 0x5FBC:
                        mark(reg("HL"), 0xFFFD, 0x85);
                        break;
                    case 0x5A62:
                    case 0x5A77: {
                        int addr = reg("HL");
                        int index = addr >= PAGE_B ? 1 : 0;
                        int offset = addr - (index == 0 ? PAGE_A : PAGE_B);
                        wrappedTag = tags[index][offset];
                        wrappedCode = taggedCodes[index][offset];
                        break;
                    }
                    case 0x5A66:
                        moveTag(reg("HL"), reg("HL") + 1);
                        break;
                    case 0x5A7B:
                        moveTag(reg("HL"), reg("HL") - 1);
                        break;
                    case 0x5A6A:
                    case 0x5A7F:
                        mark(reg("HL"), wrappedTag, wrappedCode);
                        break;
                    case 0x6491:
                        if (reg("DE") >= 0x5080 && reg("DE") < 0x50C0) {
                            mark(reg("HL"), 0xFFFC, reg("AF") >> 8);
                        }
                        break;
                    case 0x64FE:
                    case 0x6500: {
                        // As esperas originais usam tempo de CPU. O CoCo usa VSYNC.
                        int sp = reg("SP");
                        cpu.writeRegister(cpu.getPCRegister(), wordAt(sp));
                        cpu.writeRegister("SP", (sp + 2) & 0xFFFF);
                        continue;
                    }
                    default:
                        break;
                }
                if (pc < 0x4082 || pc > 0x6582 || !cpu.step(monitor)) {
                    throw new IllegalStateException("Execução inesperada em " + Integer.toHexString(pc)
                            + ": " + cpu.getLastError());
                }
            }
            throw new IllegalStateException("A captura não chegou ao fim da demonstração");
        } finally {
            cpu.dispose();
        }
    }
}
