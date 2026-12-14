import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import ghidra.app.script.GhidraScript;

public class CompareSnapshot extends GhidraScript {
    @Override
    public void run() throws Exception {
        byte[] file = Files.readAllBytes(Path.of(getScriptArgs()[0]));
        byte[] ram = getBytes(toAddr(0x4009), file.length);
        int difference = Arrays.mismatch(file, ram);
        if (difference >= 0) {
            throw new IllegalStateException(String.format("Primeira diferença em 0x%04X", 0x4009 + difference));
        }
        println("RAM do projeto e snapshot idênticos: " + file.length + " bytes");
    }
}
