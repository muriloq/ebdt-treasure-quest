; Gerado por python3 -m CoCo.modos_graficos.gerar
; Os mosaicos Unicode à direita dos fcb mostram a máscara. A cor está no byte.
; Em SG8, SG12 e SG24, cada linha de dados usa só meia célula do VDG.
        org $4000
; Entradas EXEC para a fita. Mostram a figura até pressionar Espaço.
        jmp exibir_texto
        jmp exibir_sg4
        jmp exibir_sg6
        jmp exibir_sg8
        jmp exibir_sg12
        jmp exibir_sg24
        jmp exibir_cg1
        jmp exibir_rg1
        jmp exibir_cg2
        jmp exibir_pmode0
        jmp exibir_pmode1
        jmp exibir_pmode2
        jmp exibir_pmode3
        jmp exibir_pmode4
        jmp exibir_pmode4ntsc
; Entradas do artigo. Retornam assim que a RAM de vídeo está pronta.
        jmp texto
        jmp sg4
        jmp sg6
        jmp sg8
        jmp sg12
        jmp sg24
        jmp cg1
        jmp rg1
        jmp cg2
        jmp pmode0
        jmp pmode1
        jmp pmode2
        jmp pmode3
        jmp pmode4
        jmp pmode4ntsc
; Primeira pose do Escorpião Pinel, obtida com INIMIGOS_DESENHAR.
dados_sg24:
        fcb 6,0         ; modo do SAM e bits de vídeo de $FF22
        fdb $2A0E,$3800 ; início da figura e primeiro endereço após a tela
        fcb 4,32,28,$80 ; bytes por faixa, faixas, salto, fundo preto SG4
        fcb $80,$80,$80,$80   ; │␠␠␠␠│
        fcb $80,$80,$80,$80   ; │␠␠␠␠│
        fcb $80,$80,$80,$80   ; │␠␠␠␠│
        fcb $80,$80,$80,$80   ; │␠␠␠␠│
        fcb $80,$80,$F5,$80   ; │␠␠▐␠│
        fcb $80,$80,$9F,$9A   ; │␠␠█▌│
        fcb $80,$80,$FF,$FA   ; │␠␠█▌│
        fcb $80,$80,$9F,$9A   ; │␠␠█▌│
        fcb $80,$80,$FA,$FA   ; │␠␠▌▌│
        fcb $80,$80,$9A,$9A   ; │␠␠▌▌│
        fcb $80,$80,$FA,$FA   ; │␠␠▌▌│
        fcb $80,$80,$9A,$9A   ; │␠␠▌▌│
        fcb $80,$80,$80,$FA   ; │␠␠␠▌│
        fcb $9F,$80,$80,$9A   ; │█␠␠▌│
        fcb $FF,$80,$80,$FA   ; │█␠␠▌│
        fcb $95,$80,$80,$9A   ; │▐␠␠▌│
        fcb $F5,$FF,$FF,$FA   ; │▐██▌│
        fcb $95,$9F,$9F,$9A   ; │▐██▌│
        fcb $F5,$FF,$FF,$FA   ; │▐██▌│
        fcb $95,$9A,$9F,$80   ; │▐▌█␠│
        fcb $F5,$FF,$FF,$80   ; │▐██␠│
        fcb $95,$9A,$9F,$80   ; │▐▌█␠│
        fcb $F5,$FF,$FF,$80   ; │▐██␠│
        fcb $95,$9F,$9F,$80   ; │▐██␠│
        fcb $F5,$F5,$F5,$80   ; │▐▐▐␠│
        fcb $9F,$95,$95,$80   ; │█▐▐␠│
        fcb $FF,$F5,$F5,$80   ; │█▐▐␠│
        fcb $80,$95,$95,$80   ; │␠▐▐␠│
        fcb $80,$F5,$F5,$80   ; │␠▐▐␠│
        fcb $80,$95,$95,$80   ; │␠▐▐␠│
        fcb $80,$F5,$F5,$80   ; │␠▐▐␠│
        fcb $80,$95,$95,$80   ; │␠▐▐␠│

; Texto + SG4: EXEC &H4000
exibir_texto:
        ldx #dados_texto
        jmp exibir
texto:
        ldx #dados_texto
        jmp desenhar
dados_texto:
        fcb 0,$00           ; modo do SAM e bits de vídeo de $FF22
        fdb $20CE,$2200     ; início da figura e primeiro endereço após a tela
        fcb 4,4,28,$60 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $60,$60,$8C,$8D   ; │██▀▜│
        fcb $8C,$60,$87,$85   ; │▀█▟▐│
        fcb $8A,$3D,$80,$87   ; │▌=␠▟│
        fcb $83,$8A,$8A,$60   ; │▄▌▌█│

; SG4: EXEC &H4003
exibir_sg4:
        ldx #dados_sg4
        jmp exibir
sg4:
        ldx #dados_sg4
        jmp desenhar
dados_sg4:
        fcb 0,$00           ; modo do SAM e bits de vídeo de $FF22
        fdb $20CE,$2200     ; início da figura e primeiro endereço após a tela
        fcb 4,4,28,$80 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $80,$80,$93,$92   ; │␠␠▄▖│
        fcb $93,$80,$98,$9A   ; │▄␠▘▌│
        fcb $95,$8F,$8F,$98   ; │▐██▘│
        fcb $9C,$95,$95,$80   ; │▀▐▐␠│

; SG6: EXEC &H4006
exibir_sg6:
        ldx #dados_sg6
        jmp exibir
sg6:
        ldx #dados_sg6
        jmp desenhar
dados_sg6:
        fcb 0,$10           ; modo do SAM e bits de vídeo de $FF22
        fdb $20EE,$2200     ; início da figura e primeiro endereço após a tela
        fcb 4,3,28,$80 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $83,$80,$B8,$AA   ; │🬭␠🬆▌│
        fcb $97,$FD,$FD,$A0   ; │🬷🬬🬬🬀│
        fcb $80,$90,$90,$80   ; │␠🬁🬁␠│

; SG8: EXEC &H4009
exibir_sg8:
        ldx #dados_sg8
        jmp exibir
sg8:
        ldx #dados_sg8
        jmp desenhar
dados_sg8:
        fcb 2,$00           ; modo do SAM e bits de vídeo de $FF22
        fdb $238E,$2800     ; início da figura e primeiro endereço após a tela
        fcb 4,9,28,$80 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $80,$80,$9F,$9A   ; │␠␠█▌│
        fcb $80,$80,$9A,$9A   ; │␠␠▌▌│
        fcb $80,$80,$9A,$9A   ; │␠␠▌▌│
        fcb $9F,$80,$80,$9A   ; │█␠␠▌│
        fcb $95,$8F,$8F,$9A   ; │▐██▌│
        fcb $95,$8F,$8F,$80   ; │▐██␠│
        fcb $95,$8F,$8F,$80   ; │▐██␠│
        fcb $9F,$95,$95,$80   ; │█▐▐␠│
        fcb $80,$95,$95,$80   ; │␠▐▐␠│

; SG12: EXEC &H400C
exibir_sg12:
        ldx #dados_sg12
        jmp exibir
sg12:
        ldx #dados_sg12
        jmp desenhar
dados_sg12:
        fcb 4,$00           ; modo do SAM e bits de vídeo de $FF22
        fdb $254E,$2C00     ; início da figura e primeiro endereço após a tela
        fcb 4,14,28,$80 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $80,$80,$9F,$9A   ; │␠␠█▌│
        fcb $80,$80,$9F,$9A   ; │␠␠█▌│
        fcb $80,$80,$9A,$9A   ; │␠␠▌▌│
        fcb $80,$80,$9A,$9A   ; │␠␠▌▌│
        fcb $9F,$80,$80,$9A   ; │█␠␠▌│
        fcb $9F,$80,$80,$9A   ; │█␠␠▌│
        fcb $95,$8F,$8F,$9A   ; │▐██▌│
        fcb $95,$8F,$8F,$9A   ; │▐██▌│
        fcb $95,$8F,$8F,$80   ; │▐██␠│
        fcb $95,$8F,$8F,$80   ; │▐██␠│
        fcb $9F,$95,$95,$80   ; │█▐▐␠│
        fcb $9F,$95,$95,$80   ; │█▐▐␠│
        fcb $80,$95,$95,$80   ; │␠▐▐␠│
        fcb $80,$95,$95,$80   ; │␠▐▐␠│

; SG24: EXEC &H400F
exibir_sg24:
        ldx #dados_sg24
        jmp exibir
sg24:
        ldx #dados_sg24
        jmp desenhar

; CG1: EXEC &H4012
exibir_cg1:
        ldx #dados_cg1
        jmp exibir
cg1:
        ldx #dados_cg1
        jmp desenhar
dados_cg1:
        fcb 1,$88           ; modo do SAM e bits de vídeo de $FF22
        fdb $21C7,$2400     ; início da figura e primeiro endereço após a tela
        fcb 2,9,14,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$54
        fcb $00,$44
        fcb $00,$44
        fcb $50,$04
        fcb $1A,$A4
        fcb $1A,$A0
        fcb $1A,$A0
        fcb $51,$10
        fcb $01,$10

; RG1: EXEC &H4015
exibir_rg1:
        ldx #dados_rg1
        jmp exibir
rg1:
        ldx #dados_rg1
        jmp desenhar
dados_rg1:
        fcb 1,$98           ; modo do SAM e bits de vídeo de $FF22
        fdb $21C7,$2400     ; início da figura e primeiro endereço após a tela
        fcb 2,9,14,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$FC
        fcb $00,$CC
        fcb $00,$CC
        fcb $F0,$0C
        fcb $3F,$FC
        fcb $3F,$F0
        fcb $3F,$F0
        fcb $F3,$30
        fcb $03,$30

; CG2: EXEC &H4018
exibir_cg2:
        ldx #dados_cg2
        jmp exibir
cg2:
        ldx #dados_cg2
        jmp desenhar
dados_cg2:
        fcb 2,$A8           ; modo do SAM e bits de vídeo de $FF22
        fdb $238E,$2800     ; início da figura e primeiro endereço após a tela
        fcb 4,9,28,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$00,$55,$50
        fcb $00,$00,$50,$50
        fcb $00,$00,$50,$50
        fcb $55,$00,$00,$50
        fcb $05,$AA,$AA,$50
        fcb $05,$AA,$AA,$00
        fcb $05,$AA,$AA,$00
        fcb $55,$05,$05,$00
        fcb $00,$05,$05,$00

; PMODE 0: EXEC &H401B
exibir_pmode0:
        ldx #dados_pmode0
        jmp exibir
pmode0:
        ldx #dados_pmode0
        jmp desenhar
dados_pmode0:
        fcb 3,$B8           ; modo do SAM e bits de vídeo de $FF22
        fdb $22A7,$2600     ; início da figura e primeiro endereço após a tela
        fcb 2,14,14,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$FC
        fcb $00,$FC
        fcb $00,$CC
        fcb $00,$CC
        fcb $F0,$0C
        fcb $F0,$0C
        fcb $3F,$FC
        fcb $3F,$FC
        fcb $3F,$F0
        fcb $3F,$F0
        fcb $F3,$30
        fcb $F3,$30
        fcb $03,$30
        fcb $03,$30

; PMODE 1: EXEC &H401E
exibir_pmode1:
        ldx #dados_pmode1
        jmp exibir
pmode1:
        ldx #dados_pmode1
        jmp desenhar
dados_pmode1:
        fcb 4,$C8           ; modo do SAM e bits de vídeo de $FF22
        fdb $254E,$2C00     ; início da figura e primeiro endereço após a tela
        fcb 4,14,28,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$00,$55,$50
        fcb $00,$00,$55,$50
        fcb $00,$00,$50,$50
        fcb $00,$00,$50,$50
        fcb $55,$00,$00,$50
        fcb $55,$00,$00,$50
        fcb $05,$AA,$AA,$50
        fcb $05,$AA,$AA,$50
        fcb $05,$AA,$AA,$00
        fcb $05,$AA,$AA,$00
        fcb $55,$05,$05,$00
        fcb $55,$05,$05,$00
        fcb $00,$05,$05,$00
        fcb $00,$05,$05,$00

; PMODE 2: EXEC &H4021
exibir_pmode2:
        ldx #dados_pmode2
        jmp exibir
pmode2:
        ldx #dados_pmode2
        jmp desenhar
dados_pmode2:
        fcb 5,$D8           ; modo do SAM e bits de vídeo de $FF22
        fdb $2547,$2C00     ; início da figura e primeiro endereço após a tela
        fcb 2,28,14,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$FC
        fcb $00,$FC
        fcb $00,$FC
        fcb $00,$FC
        fcb $00,$CC
        fcb $00,$CC
        fcb $00,$CC
        fcb $00,$CC
        fcb $F0,$0C
        fcb $F0,$0C
        fcb $F0,$0C
        fcb $F0,$0C
        fcb $3F,$FC
        fcb $3F,$FC
        fcb $3F,$FC
        fcb $3F,$FC
        fcb $3F,$F0
        fcb $3F,$F0
        fcb $3F,$F0
        fcb $3F,$F0
        fcb $F3,$30
        fcb $F3,$30
        fcb $F3,$30
        fcb $F3,$30
        fcb $03,$30
        fcb $03,$30
        fcb $03,$30
        fcb $03,$30

; PMODE 3: EXEC &H4024
exibir_pmode3:
        ldx #dados_pmode3
        jmp exibir
pmode3:
        ldx #dados_pmode3
        jmp desenhar
dados_pmode3:
        fcb 6,$E8           ; modo do SAM e bits de vídeo de $FF22
        fdb $2A8E,$3800     ; início da figura e primeiro endereço após a tela
        fcb 4,28,28,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$00,$55,$50
        fcb $00,$00,$55,$50
        fcb $00,$00,$55,$50
        fcb $00,$00,$55,$50
        fcb $00,$00,$50,$50
        fcb $00,$00,$50,$50
        fcb $00,$00,$50,$50
        fcb $00,$00,$50,$50
        fcb $55,$00,$00,$50
        fcb $55,$00,$00,$50
        fcb $55,$00,$00,$50
        fcb $55,$00,$00,$50
        fcb $05,$AA,$AA,$50
        fcb $05,$AA,$AA,$50
        fcb $05,$AA,$AA,$50
        fcb $05,$AA,$AA,$50
        fcb $05,$AA,$AA,$00
        fcb $05,$AA,$AA,$00
        fcb $05,$AA,$AA,$00
        fcb $05,$AA,$AA,$00
        fcb $55,$05,$05,$00
        fcb $55,$05,$05,$00
        fcb $55,$05,$05,$00
        fcb $55,$05,$05,$00
        fcb $00,$05,$05,$00
        fcb $00,$05,$05,$00
        fcb $00,$05,$05,$00
        fcb $00,$05,$05,$00

; PMODE 4 · monocromático: EXEC &H4027
exibir_pmode4:
        ldx #dados_pmode4
        jmp exibir
pmode4:
        ldx #dados_pmode4
        jmp desenhar
dados_pmode4:
        fcb 6,$F8           ; modo do SAM e bits de vídeo de $FF22
        fdb $2A2E,$3800     ; início da figura e primeiro endereço após a tela
        fcb 4,29,28,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$03,$FF,$00
        fcb $00,$0F,$FF,$C0
        fcb $00,$3F,$C3,$FC
        fcb $00,$3F,$00,$FC
        fcb $00,$3F,$00,$FC
        fcb $00,$3F,$00,$FC
        fcb $00,$0F,$00,$FC
        fcb $00,$0C,$00,$FC
        fcb $FC,$0C,$00,$FC
        fcb $3F,$00,$00,$FC
        fcb $0F,$F0,$00,$FC
        fcb $0F,$FC,$00,$FC
        fcb $3F,$F0,$03,$FC
        fcb $FC,$3F,$C3,$FC
        fcb $00,$FF,$FF,$FC
        fcb $03,$FF,$FF,$FC
        fcb $03,$C3,$FF,$FC
        fcb $03,$00,$FF,$FC
        fcb $03,$FF,$FF,$FC
        fcb $03,$FF,$FF,$FC
        fcb $03,$FF,$FF,$C0
        fcb $00,$FF,$FF,$00
        fcb $FC,$3F,$F0,$F0
        fcb $3F,$F0,$F0,$F0
        fcb $0F,$FC,$3C,$3C
        fcb $0F,$F0,$0F,$0F
        fcb $3F,$00,$0F,$0F
        fcb $FC,$00,$0F,$0F
        fcb $00,$00,$3C,$3C

; PMODE 4 · artefatos NTSC: EXEC &H402A
exibir_pmode4ntsc:
        ldx #dados_pmode4ntsc
        jmp exibir
pmode4ntsc:
        ldx #dados_pmode4ntsc
        jmp desenhar
dados_pmode4ntsc:
        fcb 6,$F8           ; modo do SAM e bits de vídeo de $FF22
        fdb $2A2E,$3800     ; início da figura e primeiro endereço após a tela
        fcb 4,29,28,$00 ; bytes por faixa, faixas, salto, byte de fundo
        fcb $00,$02,$AA,$00
        fcb $00,$0A,$AA,$80
        fcb $00,$2A,$82,$A8
        fcb $00,$2A,$00,$A8
        fcb $00,$2A,$00,$A8
        fcb $00,$2A,$00,$A8
        fcb $00,$0A,$00,$A8
        fcb $00,$08,$00,$A8
        fcb $A8,$08,$00,$A8
        fcb $2A,$00,$00,$A8
        fcb $0A,$A0,$00,$A8
        fcb $0A,$A8,$00,$A8
        fcb $2A,$A0,$02,$A8
        fcb $A8,$2A,$82,$A8
        fcb $00,$AA,$AA,$A8
        fcb $02,$AA,$AA,$A8
        fcb $02,$82,$AA,$A8
        fcb $02,$00,$AA,$A8
        fcb $02,$AA,$AA,$A8
        fcb $02,$AA,$AA,$A8
        fcb $02,$AA,$AA,$80
        fcb $00,$AA,$AA,$00
        fcb $A8,$2A,$A0,$A0
        fcb $2A,$A0,$A0,$A0
        fcb $0A,$A8,$28,$28
        fcb $0A,$A0,$0A,$0A
        fcb $2A,$00,$0A,$0A
        fcb $A8,$00,$0A,$0A
        fcb $00,$00,$28,$28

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
