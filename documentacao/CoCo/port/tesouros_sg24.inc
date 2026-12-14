; Tesouros SG24 com cifroes nativos. As celulas de texto tem quatro linhas
; de ajuste para o alinhamento do VDG quando o quadro comeca em 68 ou 140.
tesouros_sg24:
    fdb tesouro_sg24_1,tesouro_sg24_2,tesouro_sg24_3,tesouro_sg24_4,tesouro_sg24_5,tesouro_sg24_6,tesouro_sg24_7
tesouro_sg24_1:
    ; Disco de 24 x 24, alinhado pela base.
    fcb $0C,$0F,$02,$00,$02,$01,$02,$02,$02,$03,$01,$04,$01,$05,$02,$06
    fcb $01,$05,$01,$07,$01,$05,$01,$04,$02,$03,$02,$02,$02,$01,$02,$00,$00
tesouro_sg24_2:
    ; Boca triangular de 24, 16 e 8 pixels, uma linha por degrau.
    fcb $0B,$0F,$01,$08,$01,$01,$01,$00,$03,$01,$04,$08
    fcb $02,$09,$02,$0A,$02,$09,$02,$0B,$02,$09
    fcb $02,$08,$02,$01,$01,$00,$00
tesouro_sg24_3:
    ; Tampa curva e corpo laranja de largura constante.
    fcb $04,$0F,$01,$0C,$03,$0D,$08,$0E,$0C,$10,$08,$0E,$04,$0F,$00
tesouro_sg24_4:
    fcb $04,$11,$01,$0F,$01,$12,$01,$13,$01,$14,$02,$15,$01,$14,$01,$16
    fcb $04,$17,$01,$0F,$02,$18,$01,$0F,$02,$19,$01,$0F,$01,$17,$04,$16
    fcb $01,$14,$01,$13,$01,$12,$01,$0F,$02,$1A,$01,$0F,$01,$11,$00
tesouro_sg24_5:
    fcb $04,$03,$01,$0F,$02,$1B,$01,$0F,$02,$1C,$01,$0F,$01,$03,$04,$00
    fcb $01,$0F,$02,$1D,$01,$0F,$02,$1E,$01,$0F,$01,$00,$04,$03,$01,$0F
    fcb $02,$1B,$01,$0F,$02,$1C,$01,$0F,$01,$03,$00
tesouro_sg24_6:
    ; Quatro linhas vazias mantêm os cifroes nativos alinhados ao VDG.
    fcb $04,$0F,$01,$21,$01,$22,$06,$23,$01,$21
    fcb $01,$22,$01,$21,$01,$22,$01,$21,$01,$22,$01,$21,$01,$22,$01,$21
    fcb $01,$22,$01,$21,$01,$22,$06,$23,$01,$21,$01,$22,$01,$21,$01,$22
    fcb $01,$21,$01,$22,$03,$23,$01,$21,$00
tesouro_sg24_7:
    fcb $01,$11,$03,$16,$01,$17,$02,$24,$01,$17,$02,$25,$01,$17,$05,$26
    fcb $01,$17,$02,$24,$01,$17,$02,$25,$01,$17,$05,$26,$01,$17,$02,$24
    fcb $01,$17,$02,$25,$01,$17,$01,$26,$00
linhas_tesouros_sg24:
    fcb $80,$CF,$80,$C5,$CF,$CA,$C5,$80,$CA
    fcb $CF,$80,$CF,$CA,$80,$C5,$CA,$CF,$C5
    fcb $CA,$CA,$C5,$CA,$C5,$C5,$CF,$CF,$CF
    fcb $CF,$C0,$CF,$CF,$C5,$CF,$CF,$CA,$CF  ; $09-$0B: tracos pretos do S
    fcb $80,$FF,$80,$F5,$FF,$FA,$FF,$FF,$FF,$80,$80,$80
    fcb $64,$64,$64,$80,$9F,$80,$80,$95,$80,$95,$95,$9A,$95,$80,$9A,$95
    fcb $9A,$9A,$95,$9F,$9A,$9F,$80,$9F,$95,$80,$95,$9A,$80,$9A,$80,$9A
    fcb $80,$C5,$80,$C5,$CA,$80,$CA,$80,$C5,$80,$80,$CA,$80,$80,$8F,$80
    fcb $80,$DF,$80,$64,$8F,$64,$64,$DF,$64,$64,$80,$64,$9F,$95,$9F,$9F
    fcb $9A,$9F,$9F,$9F,$9F
