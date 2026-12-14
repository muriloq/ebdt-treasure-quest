import java.io.PrintWriter;
import ghidra.app.script.GhidraScript;
public class ExportInstructionLengths extends GhidraScript {
    @Override public void run() throws Exception {
        try (PrintWriter out = new PrintWriter(getScriptArgs()[0])) {
            var entries = currentProgram.getListing().getInstructions(true);
            while (entries.hasNext()) {
                var instruction = entries.next();
                out.printf("%04X %d%n", instruction.getAddress().getOffset(), instruction.getLength());
            }
        }
    }
}
