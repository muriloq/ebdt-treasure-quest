// Ghidra post-script: disassemble the ZX81 snapshot from its known entry point
// and save discovered instructions as a text listing.
import java.io.BufferedWriter;
import java.io.FileWriter;
import java.util.HexFormat;
import java.util.regex.Pattern;

import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.data.Array;
import ghidra.program.model.data.ArrayDataType;
import ghidra.program.model.data.ByteDataType;
import ghidra.program.model.data.Structure;
import ghidra.program.model.data.StructureDataType;
import ghidra.program.model.listing.Data;
import ghidra.program.model.listing.DataIterator;
import ghidra.program.model.listing.Instruction;
import ghidra.program.model.listing.InstructionIterator;
import ghidra.program.model.symbol.Symbol;

public class DisassembleZX81 extends GhidraScript {
    private static final Pattern HEX_OPERAND = Pattern.compile("\\b0[xX]([0-9a-fA-F]+)\\b");

    @Override
    public void run() throws Exception {
        Address entry = toAddr(0x4082);
        if (currentProgram.getMemory().getBlock(entry) == null) {
            printerr("Entry address 0x4082 is outside mapped memory");
            return;
        }

        boolean original = "ebdt.p".equalsIgnoreCase(currentProgram.getName());
        boolean version2019 = "ebdt2019.p".equalsIgnoreCase(currentProgram.getName());
        boolean named = original || version2019;
        if (named) {
            if (!currentProgram.getMinAddress().equals(toAddr(0x4009))) {
                throw new IllegalStateException("Import the snapshot at 0x4009 before defining its data");
            }
            defineGameData(version2019);
        }

        if (getInstructionAt(entry) == null && !disassemble(entry)) {
            throw new IllegalStateException("Ghidra could not decode an instruction at 0x4082");
        }
        if (getFunctionAt(entry) == null) {
            createFunction(entry, "program_entry_4082");
        }
        if (version2019 && getSymbolAt(entry, "program_entry_4082") == null) {
            createLabel(entry, "program_entry_4082", false);
        }

        String output = getScriptArgs().length > 0
            ? getScriptArgs()[0]
            : "/home/muriloq/ebdt/golden/" +
                (original ? "ebdt_disassembly.txt" : "ebdt2019_disassembly.txt");
        int count = 0;
        try (BufferedWriter writer = new BufferedWriter(new FileWriter(output))) {
            writer.write("ZX81 snapshot: " + currentProgram.getName());
            writer.newLine();
            writer.write("Load address: 0x4009; disassembly entry: 0x4082 (16514 decimal)");
            writer.newLine();
            if (version2019) {
                writer.write("BASIC entry: 0x5A0A (23050 decimal), then presentation at 0x4082");
                writer.newLine();
            }
            writer.newLine();

            InstructionIterator instructions = currentProgram.getListing().getInstructions(true);
            while (instructions.hasNext() && !monitor.isCancelled()) {
                Instruction instruction = instructions.next();
                if (instruction.getAddress().compareTo(entry) < 0) {
                    continue;
                }
                writer.write(String.format("%04X  %s", instruction.getAddress().getOffset(),
                    named ? formatInstruction(instruction) : instruction.toString()));
                writer.newLine();
                count++;
            }
            exportData(writer);
            if (named) {
                exportSymbols(writer, version2019);
            }
        }
        println("Wrote " + count + " disassembled instructions to " + output);
    }

    private void defineGameData(boolean version2019) throws Exception {
        var byteType = ByteDataType.dataType;
        defineArray(version2019 ? 0x7AA6 : 0x4997, "dados_rodape",
            new ArrayDataType(byteType, 32, 1), !version2019);

        var mask = new ArrayDataType(byteType, 4, 1);
        defineArray(version2019 ? 0x8A3B : 0x6B8B, "formas_chao",
            new ArrayDataType(mask, 127, 4), !version2019);

        var screen = new StructureDataType("RegistroTela", 0);
        screen.add(byteType, "criatura_1", "Tipo no nibble baixo, posicao no alto");
        screen.add(byteType, "criatura_2", "Tipo no nibble baixo, posicao no alto");
        screen.add(byteType, "movimentos", "Nibble alto para cima, baixo para baixo");
        screen.add(byteType, "lago_tesouro", "Bits 7–5: lago. Bits 4–0: tesouro");
        screen.add(byteType, "nuvens_aranhas", "Inclui paredes esmagadoras e tela da caveira");
        screen.add(byteType, "paredes_elevador", "Inclui rotacao do chao nos bits 7–6");
        screen.add(byteType, "chao", "Bit 7: cor. Bits 6–0: forma ou buraco dinamico");
        screen.add(byteType, "obstaculos", "Jacares, corda, carapeba e obstaculos piscantes");
        screen.add(byteType, "criatura_3", "Tipo no nibble baixo, posicao no alto");
        screen.add(byteType, "criatura_4", "Tipo no nibble baixo, posicao no alto");
        defineArray(version2019 ? 0x8C38 : 0x6D88, "tabela_telas",
            new ArrayDataType(screen, 314, screen.getLength()), !version2019);
    }

    private void defineArray(int offset, String name, ArrayDataType type, boolean primary) throws Exception {
        Address address = toAddr(offset);
        Data existing = getDataAt(address);
        if (existing == null || !existing.isDefined()) {
            createData(address, type);
        } else if (!existing.getDataType().isEquivalent(type)) {
            throw new IllegalStateException("Conflicting data at " + address);
        }
        createLabel(address, name, primary);
    }

    private String formatInstruction(Instruction instruction) {
        // The full Z80 rendering preserves indirect operands such as (HL),
        // which getDefaultOperandRepresentation can render as just HL.
        String rendering = instruction.toString();
        int separator = rendering.indexOf(' ');
        String[] operands = separator < 0 ? new String[0] : rendering.substring(separator + 1).split(",");
        for (int index = 0; operands.length == instruction.getNumOperands() && index < operands.length; index++) {
            String operand = operands[index];
            var reference = instruction.getPrimaryReference(index);
            Address target = reference != null && reference.isMemoryReference()
                ? reference.getToAddress() : instruction.getAddress(index);
            Symbol symbol = namedSymbol(target);
            var number = HEX_OPERAND.matcher(operand);
            if (symbol != null && number.find() &&
                    Long.parseUnsignedLong(number.group(1), 16) == target.getOffset()) {
                operands[index] = operand.substring(0, number.start()) + symbol.getName() +
                    operand.substring(number.end());
            }
        }

        var result = new StringBuilder(separator < 0 ? rendering :
            rendering.substring(0, separator + 1) + String.join(",", operands));
        Symbol label = namedSymbol(instruction.getAddress());
        String comment = getEOLComment(instruction.getAddress());
        if (label != null || comment != null) {
            result.append("  ; ");
            if (label != null) {
                result.append(label.getName()).append(':');
            }
            if (comment != null) {
                if (label != null) {
                    result.append(' ');
                }
                result.append(oneLine(comment));
            }
        }
        return result.toString();
    }

    private Symbol namedSymbol(Address address) {
        if (address == null) {
            return null;
        }
        var symbol = currentProgram.getSymbolTable().getPrimarySymbol(address);
        return symbol != null && !symbol.isDynamic() ? symbol : null;
    }

    private String oneLine(String comment) {
        return comment.replaceAll("\\R", " ").strip();
    }

    private void exportData(BufferedWriter writer) throws Exception {
        DataIterator dataItems = currentProgram.getListing().getDefinedData(true);
        var hex = HexFormat.ofDelimiter(" ").withUpperCase();
        while (dataItems.hasNext()) {
            monitor.checkCancelled();
            Data data = dataItems.next();
            var type = data.getDataType();
            Array array = type instanceof Array a ? a : null;
            writer.newLine();
            writer.write(String.format("DADOS %s  0x%04X–0x%04X  %s%n",
                data.getLabel(), data.getMinAddress().getOffset(), data.getMaxAddress().getOffset(),
                type.getDisplayName()));
            var elementType = array == null ? type : array.getDataType();
            if (elementType instanceof Structure structure) {
                writer.write("Campos:");
                for (var field : structure.getDefinedComponents()) {
                    writer.write(" " + field.getFieldName());
                }
                writer.newLine();
            }
            int rowSize = array == null || array.getElementLength() == 1 ? 16 : array.getElementLength();
            byte[] bytes = data.getBytes();
            for (int offset = 0; offset < bytes.length; offset += rowSize) {
                int end = Math.min(offset + rowSize, bytes.length);
                writer.write(String.format("0x%04X  %s%n",
                    data.getAddress().getOffset() + offset, hex.formatHex(bytes, offset, end)));
            }
        }
    }

    private void exportSymbols(BufferedWriter writer, boolean includeAliases) throws Exception {
        writer.newLine();
        writer.write("SIMBOLOS");
        writer.newLine();
        var symbols = currentProgram.getSymbolTable().getPrimarySymbolIterator(true);
        while (symbols.hasNext()) {
            monitor.checkCancelled();
            var symbol = symbols.next();
            if (symbol.isDynamic() || !symbol.getAddress().isMemoryAddress()) {
                continue;
            }
            writeSymbol(writer, symbol);
            if (includeAliases) {
                for (var alias : currentProgram.getSymbolTable().getSymbols(symbol.getAddress())) {
                    if (alias.getID() != symbol.getID() && !alias.isDynamic()) {
                        writeSymbol(writer, alias);
                    }
                }
            }
        }
    }

    private void writeSymbol(BufferedWriter writer, Symbol symbol) throws Exception {
        var address = symbol.getAddress();
        String comment = getEOLComment(address);
        writer.write(String.format("SIMBOLO 0x%04X  %s%s%n", address.getOffset(), symbol.getName(),
            comment == null ? "" : "  ; " + oneLine(comment)));
    }
}
