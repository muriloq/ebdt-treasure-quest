; Versão para a fita. Segura a tela até Espaço, restaura o texto do BASIC.
exibir:
        pshs cc
        orcc #$50
        jsr desenhar
        lda #$7F
        sta $FF02
esperar:
        lda $FF00
        bita #8
        bne esperar
soltar:
        lda $FF00
        bita #8
        beq soltar
        sta $FFC0
        sta $FFC2
        sta $FFC4
        sta $FFC9       ; F1 ligado: página $0400
        sta $FFCE       ; F4 desligado
        lda $FF22
        anda #7
        sta $FF22
        puls cc,pc

; X aponta para o descritor seguido dos bytes do sprite.
; O descritor contém SAM, VDG, destino, fim da tela, largura em bytes,
; número de faixas, salto entre faixas e byte de fundo.
desenhar:
        pshs cc
        orcc #$50
        lda ,x+
        sta sam
        lda ,x+
        sta vdg
        ldy ,x++
        ldu ,x++
        lda ,x+
        sta largura
        lda ,x+
        sta linhas
        lda ,x+
        sta salto
        lda ,x+
; Limpa a página até o endereço guardado na pilha. Y conserva o destino da figura.
        pshs u
        ldu #$2000
limpar:
        sta ,u+
        cmpu ,s
        bne limpar
        leas 2,s
linha:
        ldb largura
byte:
        lda ,x+
        sta ,y+
        decb
        bne byte
; Salta os bytes que ficaram fora do retângulo do sprite nesta faixa.
        ldb salto
        leay b,y
        dec linhas
        bne linha

; F0–F6 = $10: base de vídeo em $2000, em unidades de 512 bytes.
        sta $FFC6
        sta $FFC8
        sta $FFCA
        sta $FFCC
        sta $FFCF
        sta $FFD0
        sta $FFD2
        lda sam
        ldx #$FFC0
        ldb #3
; Cada par de endereços representa um bit do SAM: par limpa, ímpar liga.
modo:
        lsra
        bcc zero
        sta 1,x
        bra seguinte
zero:
        sta ,x
seguinte:
        leax 2,x
        decb
        bne modo
        lda $FF22
        anda #7
        ora vdg
        sta $FF22
        puls cc,pc
sam:
        fcb 0
vdg:
        fcb 0
largura:
        fcb 0
linhas:
        fcb 0
salto:
        fcb 0
