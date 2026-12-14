import java.io.PrintWriter;
import java.nio.file.Path;
import java.nio.file.Files;
import java.util.HexFormat;
import ghidra.app.script.GhidraScript;

public class DumpInstructions extends GhidraScript {
    @Override
    public void run() throws Exception {
        try (var output = new PrintWriter(Files.newBufferedWriter(Path.of(getScriptArgs()[0])))) {
            for (var instruction : currentProgram.getListing().getInstructions(true)) {
                output.printf("%04X\t%s\t%s%n", instruction.getAddress().getOffset(),
                    HexFormat.of().formatHex(instruction.getBytes()), instruction.toString());
            }
        }
    }
}
