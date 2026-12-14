; Tabela de exemplo para SALAS_PERSONALIZADAS. Substitua estes registros pelos seus.
; Cada registro tem exatamente dez bytes. SALAS e calculado pelos rotulos abaixo.
registros:
              fcb $21,$82,$00,$01,$46,$09,$01,$04,$53,$00
              fcb $72,$00,$00,$8A,$50,$26,$82,$C2,$B1,$42
              fcb $00,$C3,$00,$E0,$7A,$30,$03,$7C,$32,$00
fim_registros:
SALAS          equ (fim_registros-registros)/10
