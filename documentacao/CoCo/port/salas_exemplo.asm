; Layouts e máscaras próprios para exercitar o formato.
registros:
              fcb $21,$82,$00,$01,$46,$09,$01,$04,$53,$00
              fcb $72,$00,$00,$8A,$50,$26,$82,$C2,$B1,$42
              fcb $00,$C3,$00,$E0,$7A,$30,$03,$7C,$32,$00
mascaras_piso:
              fcb $FF,$FF,$FF,$FF
              fcb $FF,$F3,$CF,$FF
              fcb $FE,$07,$E0,$7F
              fcb $FF,$0F,$F0,$FF
posicoes_paredes:
              fdb 2374,2394,3910,3930
fim_posicoes:

; Máscaras sintéticas 16 × 8. Cada linha tem dois nibbles de forma,
; um em cada byte SG24. Zero deixa o cenário aparecer.
motivos_ceu:
              fcb 0,0, 5,10, 15,15, 15,15, 15,15, 5,10, 0,0, 0,0
              fcb 5,0, 5,0, 15,10, 15,10, 15,15, 5,15, 0,10, 0,0
              fcb 0,10, 5,15, 15,15, 5,15, 5,10, 15,10, 5,0, 0,0
              fcb 10,5, 10,5, 15,15, 5,10, 5,10, 15,15, 10,5, 0,0
motivos_entidades:
              fcb 0,0, 5,10, 5,10, 15,15, 15,15, 5,10, 5,10, 0,0
              fcb 5,0, 5,0, 15,10, 15,10, 15,15, 15,15, 10,5, 10,5
              fcb 5,10, 15,15, 10,5, 10,5, 15,15, 5,10, 5,10, 0,0
              fcb 0,5, 0,15, 5,15, 15,15, 15,10, 15,0, 5,0, 0,0
motivo_tesouro:
              fcb 5,10, 5,10, 15,15, 10,5, 10,5, 15,15, 5,10, 5,10
paleta_tipos:
              fcb $80,$90,$B0,$A0,$C0,$D0,$E0,$F0
              fcb $C0,$80,$90,$D0,$E0,$B0,$F0,$A0
