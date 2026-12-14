; Tape version. Hold the screen to Space, restore the BASIC text.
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
        sta $FFC9       ; F1 connected: page $0400
        sta $FFCE       ; F4 desligado
        lda $FF22
        anda #7
        sta $FF22
        puls cc,pc

; X points to the descriptor followed by the bytes of the sprite.
; The descriptor contains SAM, VDG, destination, end of screen, byte width,
; track number, jump between tracks and background byte.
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
; Clears the page to the address stored in the stack. Y saves the destination of the figure.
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
; Skip the bytes that stayed out of the sprite rectangle in this range.
        ldb salto
        leay b,y
        dec linhas
        bne linha

; F0–F6 = $10: video base in $2000, in 512 bytes units.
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
; Each pair of addresses represents a bit of SAM: clean pair, odd alloy.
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
