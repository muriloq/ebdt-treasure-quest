// Recover the BASIC bootstrap, the video/audio hook, and the tables in ebdt2019.p.
import java.util.Arrays;
import java.util.HexFormat;

import ghidra.app.script.GhidraScript;
import ghidra.program.model.data.ArrayDataType;
import ghidra.program.model.data.ByteDataType;
import ghidra.program.model.data.WordDataType;
import ghidra.program.model.symbol.RefType;
import ghidra.program.model.symbol.SourceType;

public class AnnotateEbdt2019 extends GhidraScript {
    @Override
    public void run() throws Exception {
        var signature = HexFormat.of().parseHex("F9D41E1F1C211C7E8F3414000076");
        if (!currentProgram.getName().equalsIgnoreCase("ebdt2019.p") ||
                !currentProgram.getMinAddress().equals(toAddr(0x4009)) ||
                !Arrays.equals(signature, getBytes(toAddr(0x9887), signature.length))) {
            throw new IllegalStateException("Esperado ebdt2019.p carregado a partir de $4009");
        }

        data(0x400C, 1, 2, "D_FILE", "No arquivo, aponta para a tela de apresentação em $74EE.");
        data(0x4010, 1, 2, "VARS", "Ponteiro para o terminador das variáveis BASIC.");
        data(0x4014, 1, 2, "E_LINE", "No snapshot, aponta para $998F.");
        data(0x4025, 1, 2, "LAST_K", "Estado do teclado. O jogo pode substituir os valores pela leitura do joystick.");
        data(0x4029, 1, 2, "NXTLIN", "Aponta para a linha BASIC 20 em $9883.");
        data(0x4034, 1, 2, "FRAMES", "Contador de quadros usado pela ROM e pela rotina de vídeo de 2019.");
        data(0x407D, 5, 1, "BASIC_LINHA_0_REM", "Cabeçalho da linha 0 REM que contém o código de máquina e os dados.");

        data(0x5A7A, 3, 4, "ESTADO_EFEITOS_AY", "Três registros de estado de quatro bytes. A seleção de efeitos usa os dois primeiros.");
        data(0x5B8A, 1, 1, "ESTADO_PT3", "O bit 7 sinaliza que a música chegou ao fim ou ao ponto de repetir.");
        data(0x5B8D, 0x5BA2 - 0x5B8D, 1, "IDENTIFICACAO_PLAYER_PT3", "Identificação ASCII do player VTII PT3 R.7.");
        data(0x620F, 0x6490 - 0x620F, 1, "AREA_DE_TRABALHO_PT3", "Buffers e tabelas geradas pelo player em RAM.");
        data(0x653B, 0x6F83 - 0x653B, 1, "MODULO_PT3", "Música com cabeçalho ProTracker 3.7 creditado a Pedro Pimenta.");
        data(0x6F83, 1, 1, "BANCO_EFEITOS_AY", "Quantidade de efeitos. O diretório começa no byte seguinte.");
        data(0x6F84, 12, 2, "DIRETORIO_EFEITOS_AY", "Cada palavra soma um deslocamento ao endereço do seu byte alto.");
        data(0x6F9C, 0x74EE - 0x6F9C, 1, "DADOS_EFEITOS_AY", "Dados e nomes dos 12 efeitos sonoros.");
        data(0x74EE, 0x7807 - 0x74EE, 1, "TELA_INICIAL_D_FILE", "Imagem de vídeo de 793 bytes embutida na linha 0 REM.");
        // Replace the flat arrays from older annotations before applying shared types.
        for (int[] range : new int[][] {
                {0x7AC7, 0x7BD2 - 0x7AC7, 1}, {0x7F53, 0x829D - 0x7F53, 1},
                {0x829D, 0x83D7 - 0x829D, 1}, {0x83DF, 7, 12}, {0x8C38, 314, 10}}) {
            clearLegacyArray(range[0], range[1], range[2]);
        }
        annotate(0x7AA6, "DADOS_RODAPE", "Mesmo rodapé do original em $4997.");
        annotate(0x7AC7, "DADOS_DO_PROTAGONISTA", "Gráficos em pé, corda, trajetórias de pulo e gráficos de morte.");
        annotate(0x7F53, "GRAFICOS_CRIATURAS", "Mesmo bloco do original em $5FFF.");
        annotate(0x829D, "MOVIMENTOS_CRIATURAS", "Mesmas 16 sequências do original em $6349.");
        annotate(0x83DF, "GRAFICOS_TESOUROS", "Mesmos sete registros de 12 bytes do original em $64AA.");
        annotate(0x8A3B, "FORMAS_CHAO", "Mesmas 127 máscaras de quatro bytes do original em $6B8B.");
        annotate(0x8C38, "TABELA_TELAS", "Mesmos 314 registros do original. A tela 001 começa em $8C42.");
        annotate(0x8C42, "ELDT", "Tela 001.");
        data(0x9883, 18, 1, "BASIC_LINHA_20", "RAND USR 23050 chama $5A0A.");
        data(0x9895, 0x998E - 0x9895, 1, "BASIC_LINHA_16000_REM", "Linha REM com os créditos da versão de 2019.");

        entry(0x4082, "APRESENTACAO", "Entrada da apresentação, chamada pelo bootstrap de $5A0A.");
        entry(0x5A0A, "BOOTSTRAP_BASIC", "Entrada de RAND USR 23050. Instala a rotina de vídeo, prepara a música e salta para $4082.");
        entry(0x5AB0, "EFEITOS_AY_POR_QUADRO", "Atualiza os efeitos sonoros e escreve no AY via $CF/$0F.");
        entry(0x5B85, "PT3_TOCAR_QUADRO", "Entrada do player usada pelo hook de vídeo. Salta para $6065.");
        entry(0x649B, "VIDEO_ENTRADA_IX", "Entrada alcançada pelo fluxo de vídeo da ROM via IX.");
        entry(0x64B0, "VIDEO_RESTAURAR_IY", "Continuação que restaura IY e prepara a próxima entrada de vídeo.");
        entry(0x64BA, "VIDEO_LINHAS_VISIVEIS", "Chama rotinas de vídeo da ROM e executa um quadro de áudio.");
        annotate(0x46BE, "INICIO_DO_JOGO", "Equivale ao original $495C após a apresentação.");
        annotate(0x46EE, "ATIVAR_VIDAS_ILIMITADAS", "Muda o último glifo do rodapé e substitui as duas chamadas que decrementam vidas.");
        annotate(0x59A6, "JOYSTICK_EMULA_TECLADO", "Converte o joystick em combinações usadas pelo jogo e escreve LAST_K.");
        annotate(0x59F2, "TESTAR_ENTRADA", "Combina leitura do joystick e do teclado para testar se há entrada.");
        annotate(0x59FC, "LER_JOYSTICK_ZXPAND", "Escreve $A0 na porta $E007 e lê o estado pela mesma porta.");
        annotate(0x5A39, "SELECIONAR_EFEITOS_AY", "Roteia o hook de vídeo a $5AB0 e inicializa o banco de efeitos.");
        annotate(0x5A4C, "SELECIONAR_MUSICA_PT3", "Roteia o hook de vídeo a $5B85 e inicializa o módulo em $653B.");
        annotate(0x5A71, "ESPERAR_QUADRO", "Espera o byte baixo de FRAMES mudar.");
        annotate(0x5A86, "INICIALIZAR_EFEITOS_AY", "Configura estados de efeitos e limpa registradores do AY.");
        annotate(0x5B46, "DISPARAR_EFEITO_AY", "A contém o número do efeito. Procura a entrada no banco e escolhe um dos dois slots.");
        annotate(0x5B83, "PT3_INICIALIZAR", "Entrada de inicialização do player.");
        annotate(0x5B88, "PT3_SILENCIAR", "Entrada de silêncio do player.");
        annotate(0x6169, "PT3_ESCREVER_AY", "Seleciona registradores por $DF e escreve os valores por $1F.");
        annotate(0x6490, "INSTALAR_ROTINA_VIDEO", "Espera IXL=$8F e aponta IX para $649B.");
        annotate(0x64D6, "CHAMADA_AUDIO_POR_QUADRO", "O operando em $64D7 aponta para o player, o efeito ou um RET.");
        annotate(0x64E3, "VIDEO_ATUALIZAR_QUADRO", "Atualiza FRAMES e alcança as rotinas de vídeo e teclado da ROM.");

        for (int[] reference : new int[][] {
                {0x5A3F, 1, 0x5AB0}, {0x5A45, 1, 0x6F83}, {0x5A52, 1, 0x5B85},
                {0x5A5A, 1, 0x653B}, {0x6496, 1, 0x649B}, {0x649B, 1, 0x64B0},
                {0x64B5, 1, 0x64BA}, {0x64CD, 1, 0x649B}}) {
            operandReference(reference[0], reference[1], reference[2]);
        }
        println("Anotações da versão de 2019 aplicadas.");
    }

    private ArrayDataType byteArray(int count, int width) {
        var byteType = ByteDataType.dataType;
        var element = width == 1 ? byteType : new ArrayDataType(byteType, width, 1);
        return new ArrayDataType(element, count, width);
    }

    private void clearLegacyArray(int offset, int count, int width) throws Exception {
        var address = toAddr(offset);
        var existing = getDataAt(address);
        if (existing != null && existing.getDataType().isEquivalent(byteArray(count, width))) {
            currentProgram.getListing().clearCodeUnits(address, existing.getMaxAddress(), false);
        }
    }

    private void entry(int offset, String name, String comment) throws Exception {
        var address = toAddr(offset);
        if (getInstructionAt(address) == null && !disassemble(address)) {
            throw new IllegalStateException("Entrada sem desassemblagem em " + address);
        }
        annotate(offset, name, comment);
    }

    private void data(int offset, int count, int width, String name, String comment) throws Exception {
        var type = count == 1 && width == 2 ? WordDataType.dataType
            : count == 1 && width == 1 ? ByteDataType.dataType : byteArray(count, width);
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
        if (getSymbolAt(address, name) == null) {
            createLabel(address, name, true, SourceType.USER_DEFINED);
        }
        var existing = getEOLComment(address);
        if (existing == null || existing.isBlank()) {
            setEOLComment(address, comment);
        } else if (!existing.contains(comment)) {
            setEOLComment(address, existing + "\n" + comment);
        }
    }

    private void operandReference(int offset, int index, int target) throws Exception {
        var from = toAddr(offset);
        var to = toAddr(target);
        var instruction = getInstructionAt(from);
        if (instruction == null || instruction.getScalar(index) == null ||
                instruction.getScalar(index).getUnsignedValue() != target) {
            throw new IllegalStateException("Operando inesperado em " + from);
        }
        if (currentProgram.getReferenceManager().getReference(from, to, index) == null) {
            instruction.addOperandReference(index, to, RefType.DATA, SourceType.USER_DEFINED);
        }
    }
}
