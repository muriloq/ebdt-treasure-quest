; Sample table for SALAS_PERSONALIZADAS. Replace these records with your own.
; Each record has exactly ten bytes. SALAS and calculated by the labels below.
registros:
              fcb $21,$82,$00,$01,$46,$09,$01,$04,$53,$00
              fcb $72,$00,$00,$8A,$50,$26,$82,$C2,$B1,$42
              fcb $00,$C3,$00,$E0,$7A,$30,$03,$7C,$32,$00
fim_registros:
SALAS          equ (fim_registros-registros)/10
