// Apply the notebook annotations to either official snapshot.
import java.util.Arrays;
import java.util.HexFormat;

import ghidra.app.script.GhidraScript;
import ghidra.program.model.data.ArrayDataType;
import ghidra.program.model.data.ByteDataType;
import ghidra.program.model.data.DataType;
import ghidra.program.model.data.StructureDataType;
import ghidra.program.model.data.WordDataType;
import ghidra.program.model.symbol.RefType;
import ghidra.program.model.symbol.SourceType;

public class AnnotateEbdt extends GhidraScript {
    private static final DataType BYTE = ByteDataType.dataType;
    private static final DataType WORD = WordDataType.dataType;
    private static final String[] CREATURE_NAMES = {
        "Kid K. Sador", "Pedra Rolante", "Pedra Rolante Gigante", "Fogueira",
        "Cobra Pula-Pula", "Escorpião Pinel", "Fóssil de Crânio de Jacaré", "Kanibal K. Beção",
        "Jacaré", "Invasor Cachaceiro do Espaço", "Peixe Rastejante", "Alien Misterioso",
        "Celulóide", "Pinheiro Voador", "Máscara Giratória Mística", "Carrapicho Venenoso"
    };

    private boolean version2019;

    @Override
    public void run() throws Exception {
        var entry = toAddr(0x4082);
        var name = currentProgram.getName();
        version2019 = name.equalsIgnoreCase("ebdt2019.p");
        var signature = HexFormat.of().parseHex(version2019
            ? "F9D41E1F1C211C7E8F3414000076" : "CD2A0A3E64CD0D41AF322240");
        int signatureAddress = at(0x4082, 0x9887);
        if ((!version2019 && !name.equalsIgnoreCase("ebdt.p")) ||
                !currentProgram.getMinAddress().equals(toAddr(0x4009)) ||
                !Arrays.equals(signature, getBytes(toAddr(signatureAddress), signature.length))) {
            throw new IllegalStateException("Esperado ebdt.p ou ebdt2019.p carregado a partir de $4009");
        }
        if (getInstructionAt(entry) == null) {
            throw new IllegalStateException("Desassemble a partir de 0x4082 antes de aplicar as anotações");
        }

        data(0x400C, "D_FILE", WORD, "Ponteiro do ZX81 para o arquivo de vídeo.");
        data(0x4025, "LAST_K", WORD, "Estado do teclado do ZX81. A rotina do jogo lê os dois bytes separadamente.");
        data(at(0x49E5, 0x4738), "ENDERECO_PULO", WORD, "ENDEREÇO no caderno. Ponteiro para o próximo par da trajetória do pulo.");
        data(at(0x49E7, 0x473A), "MORTE_DO_CARA", WORD, "Posição especial usada na sequência de morte.");
        data(at(0x49E9, 0x473C), "ZERO", BYTE, "Preserva a direção de ONE para a sequência de morte.");
        data(at(0x49EA, 0x473D), "CARA", WORD, "Posição do personagem na página de vídeo.");
        data(at(0x49EC, 0x473F), "ONE", BYTE, "Direção. Zero para direita, diferente de zero para esquerda.");
        data(at(0x49ED, 0x4740), "TWO", BYTE, "Estado do personagem. 0 normal, 1 pulando, 2 na corda, 3 descendo da corda.");
        data(at(0x49EE, 0x4741), "PRINT", BYTE, "Índice do quadro usado ao desenhar o personagem.");
        data(at(0x49EF, 0x4742), "BANDEIRA_PULO", BYTE, "Zero permite pular. Um valor diferente de zero bloqueia o pulo.");
        data(at(0x49F0, 0x4743), "THREE", BYTE, "Zero indica jogo normal. Um valor diferente de zero indica demonstração.");
        data(at(0x49F1, 0x4744), "DEMONSTRA", WORD, "Ponteiro dos comandos da demonstração. Cada registro contém C, B e contador.");
        data(at(0x49F3, 0x4746), "FOUR", BYTE, "Contador de repetição do comando da demonstração.");
        data(at(0x49F4, 0x4747), "UM", WORD, "Ponteiro para a página de vídeo normal.");
        data(at(0x49F6, 0x4749), "DOIS", WORD, "Ponteiro para a segunda página de vídeo.");
        data(at(0x49F8, 0x474B), "LINHA_DADOS_TELAS", WORD, "Endereço da tela atual. Avança ou recua em passos de 10 bytes.");

        data(at(0x526B, 0x4D92), "CORDA", WORD, "Posição de vídeo da corda.");
        data(at(0x526D, 0x4D94), "END_CORDA", WORD, "Ponteiro para os dados da animação da corda.");
        data(at(0x526F, 0x4D96), "CONTADOR_CORDA", BYTE, "Deslocamento usado para calcular a posição da corda.");
        data(at(0x5270, 0x4D97), "OMO", BYTE, "Sentido de atualização da corda e do contador.");
        data(at(0x573C, 0x5227), "MAL", WORD, "Ponteiro para os caracteres do elevador.");
        data(at(0x573E, 0x5229), "BANDEIRA_ELEVADOR", BYTE, "Diferente de zero quando o personagem está no elevador.");
        data(at(0x5BCC, 0x5626), "FIRST_ESMAGADORAS", WORD, "Ponteiro para o movimento das paredes 1, 3 e 5.");
        data(at(0x5BCE, 0x5628), "SECOND_ESMAGADORAS", WORD, "Ponteiro para o movimento das paredes 2 e 4.");
        data(at(0x5F63, 0x5861), "BEM", WORD, "Ponteiro para os caracteres da boca da aranha.");
        data(at(0x5F65, 0x5863), "BOM", WORD, "Ponteiro para os dados de movimento da aranha.");
        data(at(0x5F02, 0x7EF2), "ARANHA_GIGANTE_BOCA_1", graphic("BocaAranha", 7, 2),
            "Aranha Gigante, primeira boca.");
        data(at(0x5F12, 0x7F02), "ARANHA_GIGANTE_BOCA_2", graphic("BocaAranha", 7, 2),
            "Aranha Gigante, segunda boca.");
        data(at(0x5F22, 0x7F12), "ARANHA_GIGANTE_CORPO", graphic("CorpoAranha", 7, 6),
            "Aranha Gigante, seis linhas fixas acima da boca.");
        data(at(0x5F4E, 0x7F3E), "ARANHA_GIGANTE_FIO", bytes(19),
            "Dezoito comprimentos do fio, seguidos de $C9. A boca alterna a cada passo.");

        data(at(0x4D93, 0x7AC7), "PERSONAGEM_DIREITA", new ArrayDataType(bytes(6), 4, 6),
            "Quadros de " + CREATURE_NAMES[0] + ".");
        data(at(0x4DAB, 0x7ADF), "PERSONAGEM_CORDA_DIREITA", bytes(12), "Personagem na corda, voltado à direita.");
        data(at(0x4DB7, 0x7AEB), "PERSONAGEM_ESQUERDA", new ArrayDataType(bytes(6), 4, 6),
            "Quadros de " + CREATURE_NAMES[0] + ".");
        data(at(0x4DCF, 0x7B03), "PERSONAGEM_CORDA_ESQUERDA", bytes(12), "Personagem na corda, voltado à esquerda.");

        var passo = new StructureDataType("PassoPulo", 0);
        passo.add(BYTE, "deslocamento", "0x%04X usa o limiar 0x64 para estender o deslocamento.".formatted(at(0x4C1C, 0x4970)));
        passo.add(BYTE, "quadro", "Índice que 0x%04X grava em PRINT.".formatted(at(0x4C23, 0x4977)));
        var quadro = new StructureDataType("QuadroMorte", 0);
        quadro.add(BYTE, "largura", "Contagem carregada em B pela rotina de desenho.");
        quadro.add(BYTE, "altura", "Contagem carregada em C pela rotina de desenho.");
        quadro.add(bytes(16), "caracteres", "Dados do quadro 4 por 4.");
        jump(at(0x4DDB, 0x7B0F), "PULO_DIREITA", passo, 6);
        jump(at(0x4DEA, 0x7B1E), "PULO_ESQUERDA", passo, 6);
        jump(at(0x4DF9, 0x7B2D), "PULO_PARA_CIMA", passo, 8);
        death(at(0x4E0C, 0x7B40), "MORTE_DIREITA", quadro);
        death(at(0x4E55, 0x7B89), "MORTE_ESQUERDA", quadro);

        annotate(at(0x495C, 0x46BE), "INICIO_DO_JOGO", version2019
            ? "Prepara a segunda página. Uma entrada inicia o jogo. O fim da música leva à demonstração."
            : "Depois da apresentação, prepara a segunda página e espera uma tecla.");
        annotate(at(0x492F, 0x4691), "MOSTRA_INSTRUCOES", version2019
            ? "Mostra as instruções. O jogador pode apertar I durante a demonstração. A apresentação também salta para cá ao detectar uma tecla."
            : "Entrada usada quando o jogador aperta I durante a demonstração.");
        annotate(at(0x49B8, 0x470B), "PREPARA_RODAPE", "Prepara e copia as duas últimas linhas da segunda página.");
        annotate(at(0x49D7, 0x472A), "LIMPA_SEGUNDA_PAGINA", "Limpa 22 linhas.");
        annotate(at(0x49FA, 0x474D), "INICIO_JOGO_REAL", "Seleciona o modo de jogo normal.");
        annotate(at(0x49FD, 0x4750), "INICIO_DEMONSTRACAO", "Seleciona o modo de demonstração.");
        annotate(at(0x4B32, 0x4879), "CICLO_PERSONAGEM", "Chama o teste de morte antes de ler os comandos.");
        annotate(at(0x4EAC, 0x4AFA), "RESERVA_CARACTERES", "Copia três caracteres por linha, ao longo de quatro linhas.");
        annotate(at(0x4EC3, 0x4B11), "TESTA_MORTE_DO_CARA", "Configura o teste de colisão durante o desenho do personagem.");
        annotate(at(0x5121, 0x4D3C), "TESTA_TESOURO", "Entrada de teste do desenho genérico.");
        annotate(at(0x5127, 0x4D42), "APAGA_CARACTERES", "Entrada de limpeza do desenho genérico.");
        annotate(at(0x512D, 0x4D48), "IMPRIME_CARACTERES", "Entrada de impressão do desenho genérico.");
        annotate(at(0x5162, 0x4D7D), "SUBIR_LINHA_DO_DESENHO", "O incremento de −33 sobe uma linha, na mesma coluna.");
        annotate(at(0x5271, 0x4D98), "DESENHA_CORDA_SEGUNDA_PAGINA", "Entrada de corda para a segunda página.");
        annotate(at(0x53AC, 0x4ED8), "DESENHA_CRIATURAS", "Inicializa e desenha os quatro slots de criaturas.");
        annotate(at(0x5431, 0x4F5D), "procurar_separador_ret_z", "O byte C8 separa os tipos de criatura.");
        annotate(at(0x5463, 0x4F8F), "procurar_terminador_de_movimento_ret", "O byte C9 encerra a lista de passos e precede a contagem de recuo.");
        annotate(at(0x5742, 0x522D), "DESENHA_ELEVADOR_SEGUNDA_PAGINA", "Inicializa o elevador e desenha na segunda página.");
        annotate(at(0x5B39, 0x55A5), "PAREDES_PISCANTES", "Consulta o byte 8 do registro de tela.");
        annotate(at(0x5BD0, 0x562A), "PAREDES_ESMAGADORAS", "Consulta o byte 5 do registro de tela.");
        annotate(at(0x5C94, 0x56EE), "BURACO_PISCANTE", "Inicializa os contadores do buraco piscante.");
        annotate(at(0x5DE0, 0x573E), "DESENHA_CAVEIRA", "Desenha a tela final quando o byte 5 sinaliza o caso 07.");
        annotate(at(0x5E7E, 0x57DD), "DESENHA_CHAO", "Consulta o byte 7 e seleciona uma máscara de quatro bytes.");
        annotate(at(0x5F67, 0x5865), "ARANHAS_SEGUNDA_PAGINA", "Inicializa os dados das aranhas para a segunda página.");
        annotate(at(0x6D92, 0x8C42), "ELDT", "Base fixa da tela 001. O registro 000 começa em 0x%04X.".formatted(at(0x6D88, 0x8C38)));
        annotate(at(0x4FA8, 0x4C08), "PATCH_DESENHO_CARA",
            "Código modificado em RAM por 0x%04X. O modo decide quais dois bytes serão executados aqui."
                .formatted(at(0x4ED0, 0x4B1E)));
        annotate(at(0x5150, 0x4D6B), "PATCH_DESENHO_CARACTERES",
            "0x%04X escreve dois bytes aqui. Conforme a entrada, executa JR NZ, LD B,0 ou dois NOPs."
                .formatted(at(0x5135, 0x4D50)));

        defineCreatureGraphics();
        defineCreatureMovements();
        defineTreasures();

        // The Z80 decoder treats these immediate addresses as scalars.
        addressOperand(at(0x49C9, 0x471C), at(0x4997, 0x7AA6));
        addressOperand(at(0x4A14, 0x476A), at(0x49EC, 0x473F));
        addressOperand(at(0x4A29, 0x477F), at(0x6D92, 0x8C42));
        addressOperand(at(0x4BE9, 0x4938), at(0x4DDB, 0x7B0F));
        addressOperand(at(0x4BF8, 0x4947), at(0x4DEA, 0x7B1E));
        addressOperand(at(0x4C03, 0x4952), at(0x4DF9, 0x7B2D));
        addressOperand(at(0x4EDD, 0x4B2B), at(0x4DAB, 0x7ADF));
        addressOperand(at(0x4EE7, 0x4B35), at(0x4DCF, 0x7B03));
        addressOperand(at(0x4EEC, 0x4B3A), at(0x4D93, 0x7AC7));
        addressOperand(at(0x4EF6, 0x4B44), at(0x4DB7, 0x7AEB));
        addressOperand(at(0x4FFF, 0x4C64), at(0x4E0C, 0x7B40));
        addressOperand(at(0x5004, 0x4C69), at(0x4E55, 0x7B89));
        addressOperand(at(0x542A, 0x4F56), at(0x5FFF, 0x7F53));
        addressOperand(at(0x545D, 0x4F89), at(0x6349, 0x829D));
        addressOperand(at(0x5667, 0x516F), at(0x64AA, 0x83DF));
        addressOperand(at(0x5E8D, 0x57EC), at(0x6B8B, 0x8A3B));
        println("Anotações do caderno aplicadas a " + name + ".");
    }

    private int at(int original, int revision2019) {
        return version2019 ? revision2019 : original;
    }

    private ArrayDataType bytes(int count) {
        return new ArrayDataType(BYTE, count, 1);
    }

    private int readByte(int address) throws Exception {
        return Byte.toUnsignedInt(getByte(toAddr(address)));
    }

    private StructureDataType graphic(String name, int width, int height) {
        var frame = new StructureDataType(name, 0);
        frame.add(BYTE, "largura", "Número de colunas.");
        frame.add(BYTE, "altura", "Número de linhas.");
        frame.add(new ArrayDataType(bytes(width), height, width), "linhas",
            "Da esquerda para a direita, começando pela linha de baixo.");
        return frame;
    }

    private void defineCreatureGraphics() throws Exception {
        final int end = at(0x6349, 0x829D);
        int address = at(0x5FFF, 0x7F53);
        int frameCount = 0;
        for (int type = 1; type <= 15; type++) {
            int start = address;
            int frameNumber = 0;
            int sequenceStart = address;
            var creature = new StructureDataType("GraficoCriatura%02d".formatted(type), 0);
            while (address < end && readByte(address) != 0xC8) {
                int value = readByte(address);
                if (value == 0xC9) {
                    if (address == sequenceStart || address + 1 >= end ||
                            address + 1 - readByte(address + 1) != sequenceStart) {
                        throw new IllegalStateException("Recuo de animação inesperado em " + toAddr(address));
                    }
                    creature.add(BYTE, "fim_sequencia_" + frameNumber, "Marcador C9.");
                    creature.add(BYTE, "recuo_" + frameNumber, "Contagem medida a partir deste byte.");
                    address += 2;
                    sequenceStart = address;
                } else {
                    int height = readByte(address + 1);
                    if (value < 1 || value > 4 || height < 1 || height > 4 ||
                            address + 3 + value * height > end) {
                        throw new IllegalStateException("Dimensões inesperadas em " + toAddr(address));
                    }
                    var frame = graphic("QuadroCriatura%dx%d".formatted(value, height), value, height);
                    frame.add(BYTE, "controle", "Controle da animação.");
                    creature.add(frame, "quadro_" + ++frameNumber, null);
                    address += frame.getLength();
                }
            }
            if (address >= end || address != sequenceStart || frameNumber == 0) {
                throw new IllegalStateException("Fim de tipo inesperado em " + toAddr(address));
            }
            creature.add(BYTE, "fim_tipo", "Marcador C8.");
            address++;
            frameCount += frameNumber;
            String name = type == 1 ? "GRAFICOS_CRIATURAS" : "GRAFICO_CRIATURA_%02d".formatted(type);
            String oldComment = "Criatura %02d, %d quadros. Caderno, folhas 89–91.".formatted(type, frameNumber);
            String frames = frameNumber == 1 ? "1 quadro" : frameNumber + " quadros";
            String comment = "Criatura %02d — %s, %s. Caderno, folhas 89–91."
                .formatted(type, CREATURE_NAMES[type], frames);
            var existing = getEOLComment(toAddr(start));
            if (existing != null) {
                var updated = String.join("\n", existing.lines()
                    .map(line -> line.equals(oldComment) ? comment : line).toList());
                if (!updated.equals(existing)) {
                    setEOLComment(toAddr(start), updated);
                }
            }
            data(start, name, creature, comment);
        }
        if (address != end || frameCount != 53) {
            throw new IllegalStateException("Limites da tabela de criaturas inesperados");
        }
    }

    private void defineCreatureMovements() throws Exception {
        final int end = at(0x6483, 0x83D7);
        int address = at(0x6349, 0x829D);
        for (int index = 0; index < 16; index++) {
            int start = address;
            while (address < end && readByte(address) != 0xC9) {
                address++;
            }
            int count = address - start;
            if (count == 0 || address + 1 >= end) {
                throw new IllegalStateException("Sequência de movimento inválida em " + toAddr(start));
            }
            int restart = address + 1 - readByte(address + 1);
            if (restart < start || restart >= address) {
                throw new IllegalStateException("Recuo de movimento inválido em " + toAddr(address));
            }
            var movement = new StructureDataType("MovimentoCriatura" + count, 0);
            movement.add(bytes(count), "passos", "Um deslocamento por passo.");
            movement.add(BYTE, "fim", "Marcador C9.");
            movement.add(BYTE, "recuo", "Contagem medida a partir deste byte.");
            String name = index == 0 ? "MOVIMENTOS_CRIATURAS" : "MOVIMENTO_CRIATURAS_%02d".formatted(index);
            data(start, name, movement, "Seletor %d. O laço volta para $%04X. Caderno, folhas 91–92."
                .formatted(index, restart));
            address += 2;
        }
        if (address != end) {
            throw new IllegalStateException("Fim da tabela de movimentos inesperado");
        }
    }

    private void defineTreasures() throws Exception {
        // Ordem dos gráficos e dos nomes na tela de instruções das duas edições.
        String[] names = {
            "Moeda de prata", "Saco de dinheiro", "Baú de joias", "Moeda de ouro",
            "Medalhão de brilhantes", "Cédula valiosa", "Arca preciosa"
        };
        var treasure = graphic("QuadroTesouro", 3, 3);
        treasure.add(BYTE, "fim_registro", "C9 ocupa o último byte de cada registro.");
        int base = at(0x64AA, 0x83DF);
        for (int index = 0; index < names.length; index++) {
            int address = base + index * treasure.getLength();
            if (readByte(address) != 3 || readByte(address + 1) != 3 || readByte(address + 11) != 0xC9) {
                throw new IllegalStateException("Registro de tesouro inesperado em " + toAddr(address));
            }
        }
        data(base, "GRAFICOS_TESOUROS", new ArrayDataType(treasure, names.length, treasure.getLength()),
            "Sete tesouros de 3 por 3, em registros de 12 bytes. Caderno, folha 38.");
        for (int index = 0; index < names.length; index++) {
            int address = base + index * treasure.getLength();
            String label = index == 0 ? "GRAFICOS_TESOUROS" : "TESOURO_%02d".formatted(index + 1);
            annotate(address, label, "Tesouro %d — %s.".formatted(index + 1, names[index]));
        }
    }

    private void jump(int offset, String name, DataType step, int count) throws Exception {
        var trajectory = new StructureDataType("TrajetoriaPulo" + count, 0);
        trajectory.add(new ArrayDataType(step, count, step.getLength()), "passos", null);
        trajectory.add(BYTE, "fim", "C9 encerra a trajetória.");
        trajectory.add(bytes(2), "reserva", "Dois bytes reservados pelo autor.");
        data(offset, name, trajectory, "Trajetória do pulo. C9 é marcador lido pela rotina.");
    }

    private void death(int offset, String name, DataType frame) throws Exception {
        var animation = new StructureDataType("AnimacaoMorte", 0);
        animation.add(new ArrayDataType(frame, 4, frame.getLength()), "quadros", null);
        animation.add(BYTE, "reinicio", "48 faz a rotina voltar 72 bytes e repetir os quadros.");
        data(offset, name, animation, "Quatro quadros de morte, seguidos do marcador 48.");
    }

    private void data(int offset, String name, DataType type, String comment) throws Exception {
        var address = toAddr(offset);
        var existing = getDataAt(address);
        if (existing == null || !existing.isDefined()) {
            createData(address, type);
        } else if (!existing.getDataType().isEquivalent(type)) {
            throw new IllegalStateException("Tipo de dado em conflito em " + address);
        }
        annotate(offset, name, comment);
    }

    private void annotate(int offset, String name, String comment) throws Exception {
        var address = toAddr(offset);
        var symbol = getSymbolAt(address, name);
        if (symbol == null) {
            createLabel(address, name, true, SourceType.USER_DEFINED);
        }
        var existing = getEOLComment(address);
        if (existing == null || existing.isBlank()) {
            setEOLComment(address, comment);
        } else if (!existing.contains(comment)) {
            setEOLComment(address, existing + "\n" + comment);
        }
    }

    private void addressOperand(int offset, int target) throws Exception {
        var instruction = getInstructionAt(toAddr(offset));
        if (instruction == null ||
                !"LD".equals(instruction.getMnemonicString()) ||
                instruction.getScalar(1) == null ||
                instruction.getScalar(1).getUnsignedValue() != target) {
            throw new IllegalStateException("Operando inesperado em " + toAddr(offset));
        }
        var destination = toAddr(target);
        var references = currentProgram.getReferenceManager();
        if (references.getReference(instruction.getAddress(), destination, 1) == null) {
            instruction.addOperandReference(1, destination, RefType.DATA, SourceType.USER_DEFINED);
        }
    }
}
