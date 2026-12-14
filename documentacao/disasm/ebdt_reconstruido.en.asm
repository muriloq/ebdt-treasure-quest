; SPDX-FileCopyrightText: 1986 Tadeu Curinga da Silva
; SPDX-License-Identifier: GPL-3.0-only
; Credits and license scope: see LICENCA.md at the project root.
; ===========================================================
; TREASURE QUEST — source for the original ebdt.p snapshot
; ===========================================================
; Comments from Tadeu Curinga’s notebook and the Ghidra disassembly.
; Comments show RAM addresses. “P.” refers to the handwritten page number.
; For PDF page numbering, see docs/Caderno_Tadeu_Curinga_completo.md.
; Video guide: docs/Guia_grafico_ZX81.md. Atlas: docs/Atlas_quadros_ebdt.md.
; The bytes emitted reproduce golden/ebdt.p.

; Encoding for data displayed as ZX81 characters (ROM table $1E00).
; DB emits the hexadecimal values. The comment contains a Unicode preview.
; $00 ␠   $01 ▘   $02 ▝   $03 ▀   $04 ▖   $05 ▌   $06 ▞   $07 ▛
; $80 █   $81 ▟   $82 ▙   $83 ▄   $84 ▜   $85 ▐   $86 ▚   $87 ▗
; Checkerboards: $08 ▒ (U+2592) and $88 🮐 (U+1FB90), in opposite phases.
; $09 🮏 (U+1FB8F): white above, checkerboard below.
; $0A 🮎 (U+1FB8E): checkerboard above, white below.
; $89 🮑 (U+1FB91): black above, inverse checkerboard below.
; $8A 🮒 (U+1FB92): inverse checkerboard above, black below.
; The U+1FBxx glyphs belong to the Symbols for Legacy Computing block (Unicode 13.0).
; $1C–$25: 0–9. $26–$3F: A–Z. Bit 7 reverses the video characters.
; ⟨inv:X⟩ denotes the inverse of X. $76 ends a display line.
; Example of the word PONTOS: db $35,$34,$33,$39,$34,$38
; Dimensions, control flags, movement, and room records are stored as numeric data.

    OUTPUT "ebdt_reconstruido.p"

    ORG $4009

; -----------------------------------------------------------
; 1. SYSTEM VARIABLES ($4009 - $403B)
; -----------------------------------------------------------
SysVars:
VERSN: db $00
E_PPC: dw $0001
D_FILE: dw DisplayFile  ; Pointer of the displayed page (pages 76 and 79).
DF_CC: dw DisplayFile+1
VARS: dw Variables
DEST: dw Variables
E_LINE: dw VariablesEnd
CH_ADD: dw Line2-1
X_PTR: dw $C000
STKBOT: dw VariablesEnd
STKEND: dw VariablesEnd
BERG: db $00
MEM: dw $405D
SPARE1: db $00
DF_SZ: db $02
S_TOP: dw $0001
LAST_K: dw $FFFF  ; Keyboard word used in both the real game and the demo (page 3).
DB_ST: db $FF
MARGIN: db $1F
NXTLIN: dw Line2
OLDPPC: dw $0001
FLAGX: db $00
STRLEN: dw $D66B
T_ADDR: dw $0C8D
SEED: dw $903E
FRAMES: dw $DED9
COORDS: dw $0000
PR_CC: db $BC
S_POSN: dw $1821
CDFLAG: db $40

; -----------------------------------------------------------
; 2. RAM ANTES DO PROGRAMA BASIC ($403C - $407C)
; -----------------------------------------------------------
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    db $76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$84,$20,$00,$00,$00
    db $80,$80,$80,$80,$80,$88,$93,$91,$91,$90,$00,$00,$00,$00,$00,$00
    db $00

; -----------------------------------------------------------
; 3. BASIC PROGRAM
; -----------------------------------------------------------
BasicStart:

; LINE 0: 0 REM ...
Line1:
    db $00, 0
    dw Line1End - Line1Text
Line1Text:
    db $EA ; REM
    
    ; >> ASSEMBLY CODE ($4082 / 16514) <<
start_asm:
    ASSERT start_asm == $4082

    ; Code Z80 and Ghidra's annotated listing symbols.
    ; DB preserves tables, gaps and encodings that require literal bytes.
    ; Notebook, p. 163 (PDF 169). “The new introduction” starts at entry point 4082. The
    ; first lines incorporate the missing wait on sheet 153. The margin marks the points of
    ; time adjustment before and after drawing the curtains.
    CALL $0A2A                                       ; $4082  RAND Input USR 16514. The presentation performs only once (page 153 and 163).
    LD A,$64                                         ; $4085  Initial presentation time (p. 163).
    CALL tempo_apresentacao                          ; $4087
    XOR A                                            ; $408A
    LD ($4022),A                                     ; $408B
    LD HL,(D_FILE)                                   ; $408E  HL points to the normal video file.
    LD BC,$17B                                       ; $4091
    ADD HL,BC                                        ; $4094
    LD BC,$20C                                       ; $4095

desenhar_quadrado_e_esperar:
    CALL contorno_cinza                              ; $4098  Draws the gray outline of the square that is opening (page 153).
    LD DE,$21                                        ; $409B  A video line: 32 characters plus the terminator.
    ADD HL,DE                                        ; $409E
    LD A,$1E                                         ; $409F
    CALL tempo_apresentacao                          ; $40A1
    DEC C                                            ; $40A4
    JR Z,iniciar_abertura_vertical                   ; $40A5
    CALL contorno_preto                              ; $40A7  Draws the black outline before zooming the square.
    DEC HL                                           ; $40AA
    INC B                                            ; $40AB
    INC B                                            ; $40AC
    JR desenhar_quadrado_e_esperar                   ; $40AD

contorno_cinza:
    LD A,$8                                          ; $40AF  Gray semigraphic character for the contour.
    JR desenhar_contorno                             ; $40B1

contorno_preto:
    LD A,$80                                         ; $40B3  Black square character.

desenhar_contorno:
    PUSH BC                                          ; $40B5

contorno_lado_horizontal_superior:
    LD (HL),A                                        ; $40B6
    INC HL                                           ; $40B7
    DJNZ contorno_lado_horizontal_superior           ; $40B8
    DEC HL                                           ; $40BA
    POP BC                                           ; $40BB
    PUSH BC                                          ; $40BC
    LD DE,$21                                        ; $40BD

contorno_lado_vertical_direito:
    LD (HL),A                                        ; $40C0
    ADD HL,DE                                        ; $40C1
    DJNZ contorno_lado_vertical_direito              ; $40C2
    LD DE,$FFDF                                      ; $40C4
    ADD HL,DE                                        ; $40C7
    POP BC                                           ; $40C8
    PUSH BC                                          ; $40C9

contorno_lado_horizontal_inferior:
    LD (HL),A                                        ; $40CA
    DEC HL                                           ; $40CB
    DJNZ contorno_lado_horizontal_inferior           ; $40CC
    INC HL                                           ; $40CE
    POP BC                                           ; $40CF
    PUSH BC                                          ; $40D0

contorno_lado_vertical_esquerdo:
    LD (HL),A                                        ; $40D1
    ADD HL,DE                                        ; $40D2
    DJNZ contorno_lado_vertical_esquerdo             ; $40D3
    POP BC                                           ; $40D5
    RET                                              ; $40D6

iniciar_abertura_vertical:
    LD C,$17                                         ; $40D7

procurar_quebra_na_borda:
    DEC HL                                           ; $40D9
    LD A,(HL)                                        ; $40DA
    CP $76                                           ; $40DB  Have you reached the ZX81 line break yet?
    JR Z,desenhar_cortinas                           ; $40DD
    PUSH HL                                          ; $40DF
    INC HL                                           ; $40E0
    ADD HL,DE                                        ; $40E1
    CALL bordas_pretas                               ; $40E2
    POP HL                                           ; $40E5
    PUSH HL                                          ; $40E6
    INC C                                            ; $40E7
    INC C                                            ; $40E8
    CALL bordas_cinzas                               ; $40E9
    POP HL                                           ; $40EC
    LD A,$1E                                         ; $40ED
    CALL tempo_apresentacao                          ; $40EF
    JR procurar_quebra_na_borda                      ; $40F2

bordas_pretas:
    LD A,$80                                         ; $40F4  Black trace on the list, 22 lines.
    LD B,$16                                         ; $40F6
    JR escrever_par_de_bordas                        ; $40F8

bordas_cinzas:
    LD A,$8                                          ; $40FA  Gray trace on the list, with 24 lines.
    LD B,$18                                         ; $40FC

escrever_par_de_bordas:
    PUSH HL                                          ; $40FE
    PUSH BC                                          ; $40FF
    LD (HL),A                                        ; $4100
    LD B,$0                                          ; $4101
    ADD HL,BC                                        ; $4103
    LD (HL),A                                        ; $4104
    POP BC                                           ; $4105
    POP HL                                           ; $4106
    ADD HL,DE                                        ; $4107
    DJNZ escrever_par_de_bordas                      ; $4108
    RET                                              ; $410A

tempo_apresentacao_15:
    LD A,$F                                          ; $410B

tempo_apresentacao:
    PUSH HL                                          ; $410D  Duration waiting entry in A. HL is preserved.
    LD HL,$0                                         ; $410E

aguardar_contador_apresentacao:
    CP H                                             ; $4111
    INC HL                                           ; $4112
    JR NZ,aguardar_contador_apresentacao             ; $4113
    POP HL                                           ; $4115
    RET                                              ; $4116

desenhar_cortinas:
    LD A,$96                                         ; $4117  Time before printing the curtains (p. 163).
    CALL tempo_apresentacao                          ; $4119
    PUSH HL                                          ; $411C
    LD BC,$18E                                       ; $411D
    ADD HL,BC                                        ; $4120
    LD B,$1E                                         ; $4121  Track width: 30 characters (pages 98, 156 and 163).

preencher_faixa_da_cortina:
    LD (HL),$8A                                      ; $4123
    INC HL                                           ; $4125
    DJNZ preencher_faixa_da_cortina                  ; $4126
    POP HL                                           ; $4128
    LD E,$31                                         ; $4129
    ADD HL,DE                                        ; $412B
    PUSH HL                                          ; $412C
    LD E,$1F                                         ; $412D
    LD C,$16                                         ; $412F

limpar_duas_colunas_na_linha:
    LD B,$2                                          ; $4131

limpar_celula_da_faixa:
    LD (HL),D                                        ; $4133
    INC HL                                           ; $4134
    DJNZ limpar_celula_da_faixa                      ; $4135
    ADD HL,DE                                        ; $4137
    DEC C                                            ; $4138
    JR NZ,limpar_duas_colunas_na_linha               ; $4139
    POP HL                                           ; $413B
    LD E,$62                                         ; $413C
    ADD HL,DE                                        ; $413E
    PUSH HL                                          ; $413F
    LD BC,$4198                                      ; $4140
    LD DE,$1                                         ; $4143
    CALL desenhar_perfil_da_cortina                  ; $4146
    POP HL                                           ; $4149
    INC HL                                           ; $414A
    INC HL                                           ; $414B
    INC HL                                           ; $414C
    PUSH HL                                          ; $414D
    INC BC                                           ; $414E
    LD DE,$FFFF                                      ; $414F
    CALL desenhar_perfil_da_cortina                  ; $4152
    POP HL                                           ; $4155
    LD E,$8D                                         ; $4156
    ADD HL,DE                                        ; $4158
    LD B,$1E                                         ; $4159

esperar_antes_de_abrir_cortinas:
    CALL tempo_apresentacao_15                       ; $415B  Wait after printing the curtains (p. 163).
    DJNZ esperar_antes_de_abrir_cortinas             ; $415E
    LD C,$7                                          ; $4160
    CALL afastar_cortinas                            ; $4162
    JP iniciar_desenho_do_titulo                     ; $4165

desenhar_perfil_da_cortina:
    LD A,(BC)                                        ; $4168

ler_direcao_do_perfil:
    BIT $5,A                                         ; $4169
    JR NZ,obter_glifo_do_perfil                      ; $416B
    INC HL                                           ; $416D
    BIT $4,A                                         ; $416E
    JR NZ,obter_glifo_do_perfil                      ; $4170
    DEC HL                                           ; $4172
    DEC HL                                           ; $4173

obter_glifo_do_perfil:
    AND $F                                           ; $4174
    BIT $3,A                                         ; $4176
    RES $3,A                                         ; $4178
    JR Z,escrever_glifo_do_perfil                    ; $417A
    ADD A,$80                                        ; $417C

escrever_glifo_do_perfil:
    LD (HL),A                                        ; $417E
    PUSH HL                                          ; $417F

apagar_ate_espaco_no_perfil:
    ADD HL,DE                                        ; $4180
    LD A,(HL)                                        ; $4181
    CP $0                                            ; $4182
    JR Z,avancar_para_linha_do_perfil                ; $4184
    LD (HL),$0                                       ; $4186
    JR apagar_ate_espaco_no_perfil                   ; $4188

avancar_para_linha_do_perfil:
    POP HL                                           ; $418A
    PUSH DE                                          ; $418B
    LD DE,$21                                        ; $418C
    ADD HL,DE                                        ; $418F
    ; Notebook, p. 164 (PDF 170). New presentation. Code alongside drawing data.
    POP DE                                           ; $4190
    INC BC                                           ; $4191
    LD A,(BC)                                        ; $4192
    CP $C9                                           ; $4193  C9 in the table is a terminator read as given (pages 100, 158 and 163).
    JR NZ,ler_direcao_do_perfil                      ; $4195
    RET                                              ; $4197
    ; $4198–$41BF: bytes of the RAM image.
    db $25,$25,$21,$20,$45,$20,$41,$41,$20,$20,$20,$20,$45,$25,$25,$25
    db $20,$20,$20,$C9,$2D,$2D,$22,$20,$1D,$20,$12,$12,$20,$20,$20,$20
    db $1D,$2D,$2D,$2D,$20,$20,$20,$C9

afastar_cortinas:
    PUSH HL                                          ; $41C0
    LD B,$16                                         ; $41C1

deslocar_as_duas_bordas_da_linha:
    LD DE,$1D                                        ; $41C3
    PUSH HL                                          ; $41C6

puxar_cortina_para_esquerda:
    INC HL                                           ; $41C7
    LD A,(HL)                                        ; $41C8
    DEC HL                                           ; $41C9
    LD (HL),A                                        ; $41CA
    INC HL                                           ; $41CB
    CP D                                             ; $41CC
    JR NZ,puxar_cortina_para_esquerda                ; $41CD
    POP HL                                           ; $41CF
    PUSH HL                                          ; $41D0
    ADD HL,DE                                        ; $41D1

puxar_cortina_para_direita:
    DEC HL                                           ; $41D2
    LD A,(HL)                                        ; $41D3
    INC HL                                           ; $41D4
    LD (HL),A                                        ; $41D5
    DEC HL                                           ; $41D6
    CP D                                             ; $41D7
    JR NZ,puxar_cortina_para_direita                 ; $41D8
    POP HL                                           ; $41DA
    LD E,$21                                         ; $41DB
    ADD HL,DE                                        ; $41DD
    DJNZ deslocar_as_duas_bordas_da_linha            ; $41DE
    LD A,$1E                                         ; $41E0
    CALL tempo_apresentacao                          ; $41E2
    POP HL                                           ; $41E5
    DEC C                                            ; $41E6
    JR NZ,afastar_cortinas                           ; $41E7
    RET                                              ; $41E9
    ; $41EA–$42F1: bytes of the RAM image.
    db $2D,$87,$48,$85,$7C,$85,$6C,$02,$1B,$04,$FF,$83,$C6,$87,$C6,$85
    db $BC,$87,$7C,$07,$49,$85,$5E,$03,$4A,$01,$E5,$85,$FF,$04,$C9,$85
    db $40,$87,$06,$83,$7B,$05,$62,$03,$DE,$83,$BA,$05,$89,$85,$C4,$87
    db $FB,$87,$3F,$85,$E4,$87,$1B,$85,$45,$85,$45,$87,$44,$05,$7E,$05
    db $24,$03,$06,$03,$C5,$85,$41,$02,$C3,$85,$EA,$82,$B9,$04,$86,$87
    db $FD,$87,$84,$87,$83,$84,$25,$85,$67,$04,$3D,$85,$7F,$05,$9C,$83
    db $43,$02,$84,$01,$99,$85,$A2,$85,$E5,$02,$A6,$85,$FC,$85,$86,$81
    db $04,$81,$66,$83,$41,$05,$64,$84,$1E,$85,$1A,$03,$C4,$07,$F8,$83
    db $83,$05,$E3,$83,$A6,$87,$24,$81,$40,$83,$23,$85,$1B,$81,$6A,$85
    db $45,$02,$86,$03,$84,$01,$DE,$83,$DC,$05,$E5,$81,$AA,$85,$04,$85
    db $5E,$84,$2A,$82,$7B,$05,$28,$85,$A4,$82,$E5,$81,$9E,$85,$E4,$81
    db $C5,$84,$05,$81,$24,$85,$A2,$83,$84,$83,$24,$85,$7E,$85,$09,$05
    db $87,$85,$84,$05,$08,$82,$25,$82,$7A,$07,$82,$05,$9E,$05,$24,$85
    db $06,$84,$85,$85,$03,$81,$00,$74,$A5,$55,$C0,$99,$D1,$F4,$D8,$D5
    db $B4,$95,$05,$FB,$DB,$DA,$B4,$00,$00,$FB,$DD,$DD,$B4,$95,$B5,$F0
    db $DA,$F2,$BF,$BD,$9D,$FB,$D9,$DB,$88,$64,$60,$5A,$69,$66,$32,$6A
    db $60,$6A,$6B,$5C,$64,$58,$6A,$FF

imprimir_frase_lentamente:
    LD A,(DE)                                        ; $42F2
    CP $FF                                           ; $42F3
    RET Z                                            ; $42F5
    SUB $32                                          ; $42F6
    LD (HL),A                                        ; $42F8
    INC HL                                           ; $42F9
    INC DE                                           ; $42FA
    LD A,$F                                          ; $42FB
    CALL tempo_apresentacao                          ; $42FD
    JR imprimir_frase_lentamente                     ; $4300

iniciar_desenho_do_titulo:
    LD B,$19                                         ; $4302

esperar_antes_do_titulo:
    CALL tempo_apresentacao_15                       ; $4304
    DJNZ esperar_antes_do_titulo                     ; $4307
    LD BC,$41EA                                      ; $4309

ler_passo_do_desenho_do_titulo:
    LD A,(BC)                                        ; $430C
    CP D                                             ; $430D
    JR Z,esperar_apos_desenho_do_titulo              ; $430E
    BIT $7,A                                         ; $4310
    RES $7,A                                         ; $4312
    LD E,A                                           ; $4314
    JR Z,avancar_posicao_do_titulo                   ; $4315
    AND A                                            ; $4317
    SBC HL,DE                                        ; $4318
    JR escrever_caractere_do_titulo                  ; $431A

avancar_posicao_do_titulo:
    ADD HL,DE                                        ; $431C

escrever_caractere_do_titulo:
    INC BC                                           ; $431D
    LD A,(BC)                                        ; $431E
    LD (HL),A                                        ; $431F
    INC BC                                           ; $4320
    LD A,$F                                          ; $4321
    CALL tempo_apresentacao                          ; $4323
    JR ler_passo_do_desenho_do_titulo                ; $4326

esperar_apos_desenho_do_titulo:
    LD B,$1E                                         ; $4328

contar_pausa_apos_titulo:
    CALL tempo_apresentacao_15                       ; $432A
    DJNZ contar_pausa_apos_titulo                    ; $432D
    LD C,$5F                                         ; $432F
    ADD HL,BC                                        ; $4331
    LD (HL),$2A                                      ; $4332
    LD A,$32                                         ; $4334
    CALL tempo_apresentacao                          ; $4336
    LD C,$3C                                         ; $4339
    ADD HL,BC                                        ; $433B
    LD DE,$42E3                                      ; $433C
    CALL imprimir_frase_lentamente                   ; $433F
    LD A,$64                                         ; $4342
    CALL tempo_apresentacao                          ; $4344
    LD C,$3A                                         ; $4347
    ADD HL,BC                                        ; $4349
    LD DE,$42C1                                      ; $434A

preparar_tres_linhas_do_desenho:
    LD B,$3                                          ; $434D
    PUSH HL                                          ; $434F

desenhar_linha_com_nibbles:
    CALL imprimir_nibble_alto                        ; $4350
    INC HL                                           ; $4353
    CALL imprimir_nibble_baixo                       ; $4354
    INC DE                                           ; $4357
    PUSH BC                                          ; $4358
    LD BC,$20                                        ; $4359
    ADD HL,BC                                        ; $435C
    POP BC                                           ; $435D
    DJNZ desenhar_linha_com_nibbles                  ; $435E
    LD A,$F                                          ; $4360
    CALL tempo_apresentacao                          ; $4362
    LD A,(DE)                                        ; $4365
    CP $88                                           ; $4366
    JR Z,iniciar_pausa_antes_do_scroll               ; $4368
    LD BC,$FFA7                                      ; $436A
    ADD HL,BC                                        ; $436D
    PUSH DE                                          ; $436E
    LD DE,$2B                                        ; $436F
    LD C,$3                                          ; $4372

deslocar_tres_linhas_para_direita:
    LD B,$A                                          ; $4374

copiar_celula_para_direita:
    LD A,(HL)                                        ; $4376
    INC HL                                           ; $4377
    LD (HL),A                                        ; $4378
    DEC HL                                           ; $4379
    DEC HL                                           ; $437A
    DJNZ copiar_celula_para_direita                  ; $437B
    ADD HL,DE                                        ; $437D
    DEC C                                            ; $437E
    JR NZ,deslocar_tres_linhas_para_direita          ; $437F
    LD BC,$FF8A                                      ; $4381
    ADD HL,BC                                        ; $4384
    LD E,$17                                         ; $4385
    LD C,$3                                          ; $4387

deslocar_tres_linhas_para_esquerda:
    LD B,$A                                          ; $4389

copiar_celula_para_esquerda:
    LD A,(HL)                                        ; $438B
    DEC HL                                           ; $438C
    LD (HL),A                                        ; $438D
    INC HL                                           ; $438E
    INC HL                                           ; $438F
    DJNZ copiar_celula_para_esquerda                 ; $4390
    ADD HL,DE                                        ; $4392
    DEC C                                            ; $4393
    JR NZ,deslocar_tres_linhas_para_esquerda         ; $4394
    POP DE                                           ; $4396
    POP HL                                           ; $4397
    JR preparar_tres_linhas_do_desenho               ; $4398

imprimir_nibble_alto:
    LD A,(DE)                                        ; $439A
    RRC A                                            ; $439B
    RRC A                                            ; $439D
    RRC A                                            ; $439F
    RRC A                                            ; $43A1
    JR converter_nibble_em_glifo                     ; $43A3

imprimir_nibble_baixo:
    LD A,(DE)                                        ; $43A5

converter_nibble_em_glifo:
    AND $F                                           ; $43A6
    BIT $3,A                                         ; $43A8
    RES $3,A                                         ; $43AA
    JR Z,gravar_glifo_do_nibble                      ; $43AC
    ADD A,$80                                        ; $43AE

gravar_glifo_do_nibble:
    LD (HL),A                                        ; $43B0
    RET                                              ; $43B1

iniciar_pausa_antes_do_scroll:
    POP HL                                           ; $43B2
    LD B,$19                                         ; $43B3

contar_pausa_antes_do_scroll:
    CALL tempo_apresentacao_15                       ; $43B5
    DJNZ contar_pausa_antes_do_scroll                ; $43B8
    LD HL,(D_FILE)                                   ; $43BA
    LD C,$23                                         ; $43BD
    ADD HL,BC                                        ; $43BF
    LD C,$7                                          ; $43C0
    CALL afastar_cortinas                            ; $43C2
    LD A,$32                                         ; $43C5
    CALL tempo_apresentacao                          ; $43C7
    JP iniciar_scroll_da_borda                       ; $43CA

subir_borda_da_apresentacao:
    LD HL,(D_FILE)                                   ; $43CD
    LD BC,$44                                        ; $43D0
    ADD HL,BC                                        ; $43D3
    LD C,$22                                         ; $43D4
    LD DE,$FFDF                                      ; $43D6
    LD A,(HL)                                        ; $43D9

copiar_e_apagar_celula_da_borda:
    ADD HL,DE                                        ; $43DA
    LD (HL),A                                        ; $43DB
    ADD HL,BC                                        ; $43DC
    LD A,(HL)                                        ; $43DD
    CP $8                                            ; $43DE
    JR NZ,copiar_e_apagar_celula_da_borda            ; $43E0
    INC HL                                           ; $43E2
    INC HL                                           ; $43E3
    INC HL                                           ; $43E4
    LD A,(HL)                                        ; $43E5
    CP $8                                            ; $43E6
    JR NZ,copiar_e_apagar_celula_da_borda            ; $43E8
    RET                                              ; $43EA

restaurar_salto_sobre_espacos:
    LD A,$A                                          ; $43EB
    LD ($5148),A                                     ; $43ED
    RET                                              ; $43F0

ler_contagem_e_glifo_de_repeticao:
    LD B,A                                           ; $43F1
    DEC DE                                           ; $43F2
    LD A,(DE)                                        ; $43F3
    SUB $32                                          ; $43F4
    RET                                              ; $43F6

limpar_video_para_instrucoes:
    CALL limpar_tela_normal                          ; $43F7
    LD A,$32                                         ; $43FA
    CALL tempo_2                                     ; $43FC
    LD HL,(D_FILE)                                   ; $43FF
    RET                                              ; $4402

imprimir_cara_e_carregar_posicao:
    CALL imprimir_cara                               ; $4403
    LD HL,(CARA)                                     ; $4406
    RET                                              ; $4409

avancar_asterisco_na_borda:
    LD (HL),$0                                       ; $440A
    ADD HL,DE                                        ; $440C
    LD (HL),$17                                      ; $440D
    LD A,$3                                          ; $440F
    CALL tempo_apresentacao                          ; $4411
    DJNZ avancar_asterisco_na_borda                  ; $4414
    RET                                              ; $4416

desenhar_caracteres_em_blocos:
    PUSH BC                                          ; $4417
    PUSH HL                                          ; $4418
    LD B,$2                                          ; $4419

desenhar_par_de_nibbles_em_linhas:
    PUSH BC                                          ; $441B
    CALL imprimir_nibble_alto                        ; $441C
    LD BC,$21                                        ; $441F
    ADD HL,BC                                        ; $4422
    CALL imprimir_nibble_baixo                       ; $4423
    ADD HL,BC                                        ; $4426
    INC DE                                           ; $4427
    POP BC                                           ; $4428
    DJNZ desenhar_par_de_nibbles_em_linhas           ; $4429
    POP HL                                           ; $442B
    LD A,$F                                          ; $442C
    CALL tempo_apresentacao                          ; $442E
    INC HL                                           ; $4431
    POP BC                                           ; $4432
    DJNZ desenhar_caracteres_em_blocos               ; $4433
    RET                                              ; $4435
    ; $4436–$44A2: bytes of the RAM image.
    db $DD,$D2,$88,$83,$3B,$03,$50,$41,$DD,$D2,$88,$83,$4C,$00,$9C,$D2
    db $00,$00,$00,$00,$DD,$D2,$88,$83,$C9,$D3,$41,$50,$DD,$D2,$88,$83
    db $00,$03,$55,$51,$DD,$F2,$88,$03,$3B,$83,$54,$51,$DD,$D2,$88,$83
    db $30,$03,$50,$41,$DD,$D2,$88,$83,$3B,$00,$55,$51,$DD,$D2,$88,$83
    db $AD,$91,$05,$10,$DD,$D2,$88,$83,$30,$03,$55,$51,$DD,$F2,$88,$03
    db $3B,$83,$54,$51,$D0,$00,$CD,$D2,$75,$51,$50,$00,$DD,$D2,$88,$83
    db $C9,$D2,$41,$51,$55,$01,$25,$45,$1D,$5D,$45,$25,$C9

pintar_faixa_cinza:
    LD C,$8                                          ; $44A3
    JR preencher_faixa_da_apresentacao               ; $44A5

apagar_faixa_da_apresentacao:
    LD C,$0                                          ; $44A7

preencher_faixa_da_apresentacao:
    PUSH HL                                          ; $44A9
    LD HL,(D_FILE)                                   ; $44AA
    LD DE,$295                                       ; $44AD
    ADD HL,DE                                        ; $44B0
    LD B,$4                                          ; $44B1

escrever_celula_da_faixa:
    LD (HL),C                                        ; $44B3
    INC HL                                           ; $44B4
    LD A,(HL)                                        ; $44B5
    CP $76                                           ; $44B6
    JR NZ,escrever_celula_da_faixa                   ; $44B8
    INC HL                                           ; $44BA
    DJNZ escrever_celula_da_faixa                    ; $44BB
    POP HL                                           ; $44BD
    RET                                              ; $44BE

avancar_quadro_do_cara:
    LD A,(PRINT)                                     ; $44BF
    ADD A,$6                                         ; $44C2
    CP $12                                           ; $44C4
    JR NZ,gravar_indice_do_quadro                    ; $44C6
    XOR A                                            ; $44C8

gravar_indice_do_quadro:
    LD (PRINT),A                                     ; $44C9
    RET                                              ; $44CC
    ; $44CD–$4509: bytes of the RAM image.
    db $6B,$66,$6B,$58,$63,$64,$5C,$65,$6B,$5C,$32,$5B,$5C,$6A,$5C,$65
    db $5F,$58,$5B,$66,$FF,$5C,$32,$67,$69,$66,$5E,$69,$58,$64,$58,$5B
    db $66,$32,$67,$66,$69,$FF,$EB,$D8,$D8,$ED,$DB,$E3,$DC,$E0,$EC,$EA
    db $B2,$B2,$DA,$D8,$EC,$DB,$E9,$B2,$E0,$D8,$E5,$DE,$FF

limpar_tela_normal:
    LD C,$0                                          ; $450A

preencher_ou_inverter_tela_normal:
    LD HL,(D_FILE)                                   ; $450C
    INC HL                                           ; $450F
    LD B,$18                                         ; $4510

obter_caractere_da_limpeza:
    LD A,C                                           ; $4512
    CP $0                                            ; $4513
    JR Z,gravar_caractere_da_limpeza                 ; $4515
    LD A,(HL)                                        ; $4517
    ADD A,$80                                        ; $4518

gravar_caractere_da_limpeza:
    LD (HL),A                                        ; $451A
    INC HL                                           ; $451B
    LD A,(HL)                                        ; $451C
    CP $76                                           ; $451D
    JR NZ,obter_caractere_da_limpeza                 ; $451F
    INC HL                                           ; $4521
    LD A,$19                                         ; $4522
    CALL tempo_2                                     ; $4524
    DJNZ obter_caractere_da_limpeza                  ; $4527
    RET                                              ; $4529

iniciar_scroll_da_borda:
    LD B,$15                                         ; $452A

subir_borda_e_esperar:
    PUSH BC                                          ; $452C
    CALL subir_borda_da_apresentacao                 ; $452D
    LD A,$F                                          ; $4530
    CALL tempo_apresentacao                          ; $4532
    POP BC                                           ; $4535
    DJNZ subir_borda_e_esperar                       ; $4536
    LD A,$32                                         ; $4538
    CALL tempo_apresentacao                          ; $453A
    LD HL,(D_FILE)                                   ; $453D
    INC HL                                           ; $4540
    LD (HL),$17                                      ; $4541
    LD A,$3                                          ; $4543
    CALL tempo_apresentacao                          ; $4545
    LD DE,$1                                         ; $4548
    LD B,$1F                                         ; $454B
    CALL avancar_asterisco_na_borda                  ; $454D
    LD E,$21                                         ; $4550
    LD B,$17                                         ; $4552
    CALL avancar_asterisco_na_borda                  ; $4554
    LD DE,$FFFF                                      ; $4557
    LD B,$1F                                         ; $455A
    CALL avancar_asterisco_na_borda                  ; $455C
    LD E,$DF                                         ; $455F
    LD B,$16                                         ; $4561
    CALL avancar_asterisco_na_borda                  ; $4563
    LD (HL),B                                        ; $4566
    LD A,$1E                                         ; $4567
    CALL tempo_apresentacao                          ; $4569
    LD C,$22                                         ; $456C
    ADD HL,BC                                        ; $456E
    LD DE,$4436                                      ; $456F
    LD B,$1E                                         ; $4572
    CALL desenhar_caracteres_em_blocos               ; $4574
    LD C,$B1                                         ; $4577
    ADD HL,BC                                        ; $4579
    LD B,$C                                          ; $457A
    LD A,$32                                         ; $457C
    CALL tempo_apresentacao                          ; $457E
    CALL desenhar_caracteres_em_blocos               ; $4581
    LD A,$96                                         ; $4584
    CALL tempo_apresentacao                          ; $4586
    CALL pintar_faixa_cinza                          ; $4589
    LD A,$FF                                         ; $458C
    CALL tempo_apresentacao                          ; $458E
    LD C,$CB                                         ; $4591
    ADD HL,BC                                        ; $4593
    PUSH HL                                          ; $4594
    LD C,$45                                         ; $4595
    ADD HL,BC                                        ; $4597
    LD (CARA),HL                                     ; $4598
    LD A,C                                           ; $459B
    LD BC,$449A                                      ; $459C

iniciar_cara_na_apresentacao:
    LD (ONE),A                                       ; $459F
    XOR A                                            ; $45A2
    LD (TWO),A                                       ; $45A3
    LD (PRINT),A                                     ; $45A6
    ; Notebook, p. 168 (PDF 174). New presentation, data selection code and drawing.
    LD ($442D),A                                     ; $45A9

selecionar_forma_na_tabela:
    LD DE,$4436                                      ; $45AC
    LD A,(BC)                                        ; $45AF

procurar_forma_pelo_indice:
    DEC A                                            ; $45B0
    JR Z,desenhar_forma_selecionada                  ; $45B1
    INC DE                                           ; $45B3
    JR procurar_forma_pelo_indice                    ; $45B4

desenhar_forma_selecionada:
    POP HL                                           ; $45B6
    PUSH HL                                          ; $45B7
    PUSH BC                                          ; $45B8
    LD B,$4                                          ; $45B9
    CALL desenhar_caracteres_em_blocos               ; $45BB
    LD C,$21                                         ; $45BE
    LD (HL),B                                        ; $45C0
    ADD HL,BC                                        ; $45C1
    LD (HL),B                                        ; $45C2
    ADD HL,BC                                        ; $45C3
    LD (HL),B                                        ; $45C4
    ADD HL,BC                                        ; $45C5
    LD (HL),B                                        ; $45C6
    CALL imprimir_cara                               ; $45C7
    LD BC,$FF9C                                      ; $45CA
    ADD HL,BC                                        ; $45CD
    LD (HL),$86                                      ; $45CE
    LD A,$F                                          ; $45D0
    CALL tempo_apresentacao                          ; $45D2
    POP BC                                           ; $45D5
    POP HL                                           ; $45D6
    DEC HL                                           ; $45D7
    LD A,(HL)                                        ; $45D8
    CP $0                                            ; $45D9
    JR NZ,redesenhar_cara_na_apresentacao            ; $45DB
    PUSH HL                                          ; $45DD
    PUSH BC                                          ; $45DE
    CALL apagar_cara                                 ; $45DF
    DEC HL                                           ; $45E2
    LD (CARA),HL                                     ; $45E3
    CALL avancar_quadro_do_cara                      ; $45E6
    POP BC                                           ; $45E9
    JR selecionar_forma_na_tabela                    ; $45EA

redesenhar_cara_na_apresentacao:
    PUSH BC                                          ; $45EC
    CALL apagar_cara                                 ; $45ED
    XOR A                                            ; $45F0
    LD (PRINT),A                                     ; $45F1
    CALL imprimir_cara                               ; $45F4
    LD BC,$FF9C                                      ; $45F7
    ADD HL,BC                                        ; $45FA
    LD (HL),$86                                      ; $45FB
    LD A,$32                                         ; $45FD
    CALL tempo_apresentacao                          ; $45FF
    CALL apagar_cara                                 ; $4602
    PUSH HL                                          ; $4605
    LD C,$20                                         ; $4606
    ADD HL,BC                                        ; $4608
    LD (HL),$1                                       ; $4609
    POP HL                                           ; $460B
    XOR A                                            ; $460C
    LD (ONE),A                                       ; $460D
    INC HL                                           ; $4610

guardar_posicao_do_cara_na_apresentacao:
    LD (CARA),HL                                     ; $4611
    CALL avancar_quadro_do_cara                      ; $4614
    CALL imprimir_cara                               ; $4617
    LD A,$F                                          ; $461A
    CALL tempo_apresentacao                          ; $461C
    CALL apagar_cara                                 ; $461F
    INC HL                                           ; $4622
    INC HL                                           ; $4623
    LD A,(HL)                                        ; $4624
    DEC HL                                           ; $4625
    CP $76                                           ; $4626
    JR NZ,guardar_posicao_do_cara_na_apresentacao    ; $4628
    LD A,$50                                         ; $462A
    CALL tempo_apresentacao                          ; $462C
    DEC HL                                           ; $462F
    LD (CARA),HL                                     ; $4630
    POP BC                                           ; $4633
    LD DE,$FFBA                                      ; $4634
    ADD HL,DE                                        ; $4637
    PUSH HL                                          ; $4638
    INC BC                                           ; $4639
    INC BC                                           ; $463A
    LD A,(BC)                                        ; $463B
    DEC BC                                           ; $463C
    CP $C9                                           ; $463D
    JP NZ,iniciar_cara_na_apresentacao               ; $463F
    POP HL                                           ; $4642
    INC HL                                           ; $4643
    INC HL                                           ; $4644
    LD DE,$445A                                      ; $4645
    ; Notebook, p. 169 (PDF 175).
    LD B,$4                                          ; $4648
    CALL desenhar_caracteres_em_blocos               ; $464A
    LD B,$1E                                         ; $464D

pausar_antes_de_apagar_faixa:
    CALL tempo_apresentacao_15                       ; $464F
    DJNZ pausar_antes_de_apagar_faixa                ; $4652
    CALL apagar_faixa_da_apresentacao                ; $4654
    LD A,$C8                                         ; $4657
    CALL tempo_apresentacao                          ; $4659
    LD C,$8B                                         ; $465C
    ADD HL,BC                                        ; $465E
    LD DE,$44CD                                      ; $465F
    CALL imprimir_frase_lentamente                   ; $4662
    INC DE                                           ; $4665
    LD C,$F                                          ; $4666
    ADD HL,BC                                        ; $4668
    LD A,$32                                         ; $4669
    CALL tempo_apresentacao                          ; $466B
    CALL imprimir_frase_lentamente                   ; $466E
    LD C,$D                                          ; $4671
    ADD HL,BC                                        ; $4673
    LD A,$82                                         ; $4674
    CALL tempo_apresentacao                          ; $4676
    LD C,$21                                         ; $4679
    LD (HL),$7                                       ; $467B
    ADD HL,BC                                        ; $467D
    LD (HL),$5                                       ; $467E
    ADD HL,BC                                        ; $4680
    LD (HL),$82                                      ; $4681
    LD DE,$FFBF                                      ; $4683
    LD A,$16                                         ; $4686

escrever_bordas_verticais:
    ADD HL,DE                                        ; $4688
    LD (HL),$3                                       ; $4689
    ADD HL,BC                                        ; $468B
    ADD HL,BC                                        ; $468C
    LD (HL),$83                                      ; $468D
    DEC A                                            ; $468F
    JR NZ,escrever_bordas_verticais                  ; $4690
    ADD HL,DE                                        ; $4692
    LD (HL),$84                                      ; $4693
    ADD HL,BC                                        ; $4695
    LD (HL),$85                                      ; $4696
    ADD HL,BC                                        ; $4698
    LD (HL),$81                                      ; $4699
    LD A,$C8                                         ; $469B
    CALL tempo_apresentacao                          ; $469D
    LD E,$C9                                         ; $46A0
    ADD HL,DE                                        ; $46A2
    LD C,$15                                         ; $46A3
    LD DE,$44F3                                      ; $46A5

imprimir_colunas_de_texto:
    PUSH HL                                          ; $46A8
    LD A,(DE)                                        ; $46A9
    SUB $32                                          ; $46AA
    LD (HL),A                                        ; $46AC
    ADD HL,BC                                        ; $46AD
    INC DE                                           ; $46AE
    LD A,(DE)                                        ; $46AF
    SUB $32                                          ; $46B0
    LD (HL),A                                        ; $46B2
    INC DE                                           ; $46B3
    LD A,(DE)                                        ; $46B4
    CP $FF                                           ; $46B5
    JR Z,preparar_pausa_apos_creditos                ; $46B7
    DEC C                                            ; $46B9
    DEC C                                            ; $46BA
    POP HL                                           ; $46BB
    INC HL                                           ; $46BC
    LD A,$1E                                         ; $46BD
    CALL tempo_apresentacao                          ; $46BF
    JR imprimir_colunas_de_texto                     ; $46C2

preparar_pausa_apos_creditos:
    POP HL                                           ; $46C4
    LD B,$23                                         ; $46C5

esperar_apos_creditos:
    CALL tempo_apresentacao_15                       ; $46C7
    DJNZ esperar_apos_creditos                       ; $46CA
    CALL preencher_ou_inverter_tela_normal           ; $46CC
    LD A,$32                                         ; $46CF
    CALL tempo_apresentacao                          ; $46D1
    CALL preencher_ou_inverter_tela_normal           ; $46D4
    LD A,$32                                         ; $46D7
    CALL tempo_apresentacao                          ; $46D9
    JP MOSTRA_INSTRUCOES                             ; $46DC
    ; $46DF–$48D3: bytes of the RAM image.
    db $32,$5A,$66,$64,$58,$65,$5B,$66,$6A,$40,$32,$61,$66,$70,$6A,$6B
    db $60,$5A,$62,$32,$66,$6C,$32,$6B,$5C,$5A,$63,$58,$5B,$66,$32,$32
    db $32,$35,$07,$32,$16,$32,$32,$45,$53,$44,$32,$5C,$6A,$68,$6C,$5C
    db $69,$5B,$58,$32,$03,$45,$56,$44,$32,$5B,$60,$69,$5C,$60,$6B,$58
    db $32,$02,$45,$4E,$44,$32,$67,$6C,$63,$58,$69,$32,$03,$45,$54,$44
    db $32,$5B,$5C,$6A,$5A,$5C,$32,$5B,$58,$32,$5A,$66,$69,$5B,$58,$32
    db $32,$1F,$32,$06,$6B,$60,$67,$66,$6A,$32,$5B,$5C,$32,$6B,$5C,$6A
    db $66,$6C,$69,$66,$6A,$32,$07,$32,$06,$35,$10,$32,$07,$B3,$35,$B4
    db $32,$64,$66,$5C,$5B,$58,$32,$5B,$5C,$32,$05,$35,$B2,$35,$32,$6A
    db $58,$5A,$66,$32,$5B,$5C,$32,$02,$37,$3F,$B7,$32,$67,$69,$58,$6B
    db $58,$32,$08,$B3,$BF,$B4,$32,$5B,$60,$65,$5F,$5C,$60,$69,$66,$32
    db $32,$B6,$B5,$39,$32,$42,$4F,$4E,$02,$32,$67,$6B,$6A,$43,$32,$03
    db $B6,$BF,$39,$32,$42,$50,$4E,$02,$32,$67,$6B,$6A,$43,$32,$05,$4A
    db $32,$18,$BC,$02,$32,$59,$58,$6C,$32,$4A,$32,$08,$B9,$BF,$36,$32
    db $64,$66,$5C,$5B,$58,$32,$5B,$5C,$32,$32,$BF,$02,$32,$5B,$5C,$32
    db $61,$66,$60,$58,$6A,$32,$05,$BF,$32,$BF,$32,$66,$6C,$69,$66,$32
    db $05,$BB,$02,$32,$42,$51,$4E,$02,$32,$67,$6B,$6A,$43,$32,$03,$34
    db $BF,$33,$32,$42,$52,$4E,$02,$32,$67,$6B,$6A,$43,$32,$16,$4A,$32
    db $07,$BF,$32,$BF,$32,$64,$5C,$5B,$58,$63,$5F,$58,$66,$32,$5B,$5C
    db $32,$02,$BF,$35,$BF,$32,$5A,$5C,$5B,$6C,$63,$58,$32,$03,$32,$BF
    db $32,$32,$59,$69,$60,$63,$5F,$58,$65,$6B,$5C,$6A,$32,$03,$BF,$B2
    db $BF,$32,$6D,$58,$63,$60,$66,$6A,$58,$32,$02,$BF,$32,$BF,$32,$42
    db $53,$4E,$02,$32,$67,$6B,$6A,$43,$32,$03,$BF,$B5,$BF,$32,$42,$54
    db $4E,$02,$32,$67,$6B,$6A,$43,$32,$1F,$B3,$BF,$B4,$32,$58,$69,$5A
    db $58,$32,$67,$69,$5C,$48,$32,$32,$37,$67,$58,$69,$58,$32,$3D,$67
    db $5C,$5E,$58,$69,$3D,$32,$32,$6C,$64,$BF,$02,$32,$5A,$60,$66,$6A
    db $58,$32,$05,$37,$6B,$5C,$6A,$66,$6C,$69,$66,$4C,$59,$58,$6A,$6B
    db $58,$32,$60,$69,$BF,$02,$32,$42,$55,$4E,$02,$32,$67,$6B,$6A,$43
    db $32,$37,$5C,$64,$32,$6A,$6C,$58,$32,$32,$5B,$60,$69,$5C,$5A,$58
    db $66,$4D,$32,$1F,$32,$67,$69,$5C,$6A,$6A,$60,$66,$65,$5C,$32,$6C
    db $64,$58,$32,$6B,$5C,$5A,$63,$58,$32,$67,$58,$69,$58,$32,$61,$66
    db $5E,$58,$69,$32,$FF

atraso_curto_do_cls:
    PUSH BC                                          ; $48D4
    LD B,$C8                                         ; $48D5

contar_atraso_do_cls:
    DJNZ contar_atraso_do_cls                        ; $48D7
    POP BC                                           ; $48D9
    RET                                              ; $48DA

avancar_e_tratar_celula_do_cls:
    PUSH AF                                          ; $48DB
    ADD HL,DE                                        ; $48DC
    CP $0                                            ; $48DD
    JR Z,gravar_celula_do_cls                        ; $48DF
    LD A,(HL)                                        ; $48E1
    ADD A,$80                                        ; $48E2

gravar_celula_do_cls:
    LD (HL),A                                        ; $48E4
    CALL atraso_curto_do_cls                         ; $48E5
    POP AF                                           ; $48E8
    RET                                              ; $48E9

cls_espiral_normal_22_linhas:
    XOR A                                            ; $48EA
    LD B,$16                                         ; $48EB
    JR iniciar_percurso_do_cls                       ; $48ED

cls_espiral_normal_24_linhas:
    XOR A                                            ; $48EF
    LD B,$18                                         ; $48F0
    JR iniciar_percurso_do_cls                       ; $48F2

cls_espiral_invertido_22_linhas:
    LD B,$16                                         ; $48F4
    JR selecionar_inversao_do_cls                    ; $48F6

cls_espiral_invertido_24_linhas:
    LD B,$18                                         ; $48F8

selecionar_inversao_do_cls:
    DEC A                                            ; $48FA

iniciar_percurso_do_cls:
    LD C,$20                                         ; $48FB
    LD HL,(D_FILE)                                   ; $48FD

cls_espiral_preparar_lado_superior:
    LD DE,$1                                         ; $4900
    PUSH BC                                          ; $4903

cls_espiral_lado_superior:
    CALL avancar_e_tratar_celula_do_cls              ; $4904
    DEC C                                            ; $4907
    JR NZ,cls_espiral_lado_superior                  ; $4908
    POP BC                                           ; $490A
    DEC B                                            ; $490B
    PUSH BC                                          ; $490C
    LD E,$21                                         ; $490D

cls_espiral_lado_direito:
    CALL avancar_e_tratar_celula_do_cls              ; $490F
    DJNZ cls_espiral_lado_direito                    ; $4912
    POP BC                                           ; $4914
    DEC C                                            ; $4915
    PUSH BC                                          ; $4916
    LD DE,$FFFF                                      ; $4917

cls_espiral_lado_inferior:
    CALL avancar_e_tratar_celula_do_cls              ; $491A
    DEC C                                            ; $491D
    JR NZ,cls_espiral_lado_inferior                  ; $491E
    POP BC                                           ; $4920
    DEC B                                            ; $4921
    RET Z                                            ; $4922
    PUSH BC                                          ; $4923
    LD E,$DF                                         ; $4924

cls_espiral_lado_esquerdo:
    CALL avancar_e_tratar_celula_do_cls              ; $4926
    DJNZ cls_espiral_lado_esquerdo                   ; $4929
    POP BC                                           ; $492B
    DEC C                                            ; $492C
    JR cls_espiral_preparar_lado_superior            ; $492D

    ; Input used when the player presses I during the demonstration.
MOSTRA_INSTRUCOES:
    CALL limpar_video_para_instrucoes                ; $492F  Input of the instruction screen (pages 3 and 117).
    LD DE,$46DE                                      ; $4932
    INC DE                                           ; $4935
    INC HL                                           ; $4936

instrucoes_testar_fim_de_linha:
    LD A,(HL)                                        ; $4937
    CP $76                                           ; $4938
    JR NZ,instrucoes_imprimir_proximo_caractere      ; $493A
    LD A,$14                                         ; $493C
    CALL tempo_2                                     ; $493E
    INC HL                                           ; $4941

instrucoes_imprimir_proximo_caractere:
    LD A,(DE)                                        ; $4942
    CP $FF                                           ; $4943
    JR Z,INICIO_DO_JOGO                              ; $4945
    SUB $32                                          ; $4947
    LD (HL),A                                        ; $4949
    INC HL                                           ; $494A
    INC DE                                           ; $494B
    LD A,(DE)                                        ; $494C
    CP $30                                           ; $494D
    JR NC,instrucoes_testar_fim_de_linha             ; $494F
    CALL ler_contagem_e_glifo_de_repeticao           ; $4951
    INC DE                                           ; $4954
    INC DE                                           ; $4955

instrucoes_repetir_caractere:
    LD (HL),A                                        ; $4956
    INC HL                                           ; $4957
    DJNZ instrucoes_repetir_caractere                ; $4958
    JR instrucoes_testar_fim_de_linha                ; $495A

    ; After the presentation, prepare the second page and wait for a key.
INICIO_DO_JOGO:
    ; Notebook, p. 76 (PDF 080). Presentation transition to the game. The 59 bytes of code up
    ; 4996 and the top nine of the footer in 4997 have already been fully checked.
    LD HL,(D_FILE)                                   ; $495C  D_FILE contains the pointer of the displayed page (page 76).
    LD A,H                                           ; $495F
    CP $40                                           ; $4960  The high byte $40 identifies the second page in this stream.
    JR Z,preparar_segunda_pagina                     ; $4962  If the second page is already selected, skip your preparation.
    LD (UM),HL                                       ; $4964  ONE stores the address of the normal page.
    LD HL,$4082                                      ; $4967  Reuse the RAM occupied by the start of the presentation as a video page.
    LD (DOIS),HL                                     ; $496A  Two saves the second page address.
    LD DE,$21                                        ; $496D  Step 33 bytes between lines.
    LD B,$19                                         ; $4970  An initial $76 plus 24 line terminators.

marcar_quebras_da_segunda_pagina:
    LD (HL),$76                                      ; $4972  Write the ZX81 line terminator.
    ADD HL,DE                                        ; $4974
    DJNZ marcar_quebras_da_segunda_pagina            ; $4975

preparar_segunda_pagina:
    LD HL,(DOIS)                                     ; $4977
    CALL LIMPA_SEGUNDA_PAGINA                        ; $497A  Clears the 22 play lines on the second page.
    CALL PREPARA_RODAPE                              ; $497D  Prepare the last two lines, reserved for the footer.
    LD D,$B                                          ; $4980  External counter waiting on the instruction screen.

espera_instrucoes_recarregar_c:
    LD C,$FF                                         ; $4982  Midway counter waiting.

espera_instrucoes_recarregar_b:
    LD B,$FF                                         ; $4984  Internal counter waiting.

espera_instrucoes_consultar_teclado:
    LD A,(LAST_K)                                    ; $4986  Consult the first byte of LAST_K.
    CP $FF                                           ; $4989  FF indicates that no key was detected in this test.
    JR NZ,INICIO_JOGO_REAL                           ; $498B  A key starts the real game.
    DJNZ espera_instrucoes_consultar_teclado         ; $498D
    DEC C                                            ; $498F
    JR NZ,espera_instrucoes_recarregar_b             ; $4990
    DEC D                                            ; $4992
    JR NZ,espera_instrucoes_recarregar_c             ; $4993
    JR INICIO_DEMONSTRACAO                           ; $4995  Time out without key: the demonstration begins.

    ; Page 76–77. There are 32 characters stored for the last line of the screen. The routine in $49CC reads
    ; Exactly 32 bytes. $FF annotated after the sequence is $49B7, out of the copied table.
dados_rodape:
    ; $4997–$49B6: byte[32]
    ; Footer preview after SUB $32 in each byte. All letters and digits are reversed.
    ; PONTOS█000000██TELA█001██VIDAS█9
    db $E7,$E6,$E5,$EB,$E6,$EA,$B2,$CE,$CE,$CE,$CE,$CE,$CE,$B2,$B2,$EB  ; bytes stored with $32 offset
    db $DC,$E3,$D8,$B2,$CE,$CE,$CF,$B2,$B2,$ED,$E0,$DB,$D8,$EA,$B2,$D7  ; bytes stored with $32 offset
    ; $49B7–$49B7: bytes of the RAM image.
    db $FF

    ; Prepare and copy the last two lines of the second page.
PREPARA_RODAPE:
    LD HL,(DOIS)                                     ; $49B8
    LD BC,$2D7                                       ; $49BB
    ADD HL,BC                                        ; $49BE
    LD B,$20                                         ; $49BF

rodape_pintar_linha_separadora:
    LD (HL),$8A                                      ; $49C1
    INC HL                                           ; $49C3
    DJNZ rodape_pintar_linha_separadora              ; $49C4
    INC HL                                           ; $49C6
    LD B,$20                                         ; $49C7
    LD DE,dados_rodape                               ; $49C9  Footer data, with score and lives (page 76–77).

rodape_converter_e_copiar_caractere:
    LD A,(DE)                                        ; $49CC
    SUB $32                                          ; $49CD  Convert the stored byte to the video character.
    LD (HL),A                                        ; $49CF
    INC HL                                           ; $49D0
    INC DE                                           ; $49D1
    DJNZ rodape_converter_e_copiar_caractere         ; $49D2
    RET                                              ; $49D4
    ; $49D5–$49D6: bytes of the RAM image.
    db $00,$00

    ; Clear 22 lines.
LIMPA_SEGUNDA_PAGINA:
    LD C,$16                                         ; $49D7  Normal cleaning preserves both footer lines.

limpeza_iniciar_linha:
    LD B,$20                                         ; $49D9

limpeza_apagar_caractere:
    INC HL                                           ; $49DB
    LD (HL),$0                                       ; $49DC
    DJNZ limpeza_apagar_caractere                    ; $49DE
    INC HL                                           ; $49E0
    DEC C                                            ; $49E1
    JR NZ,limpeza_iniciar_linha                      ; $49E2
    RET                                              ; $49E4

    ; Address in the notebook. Pointer to the next pair of jump trajectory.
    ; Page 78. The contiguous variables up to FOUR belong to the character cycle. ONE, TWO and
    ; LINHA_DADOS_TELAS contains double-buffering variables described on pp. 79 and 142.
ENDERECO_PULO:
    ; $49E5–$49E6: word
    dw $0000

    ; Special position used in the death sequence.
MORTE_DO_CARA:
    ; $49E7–$49E8: word
    dw $0000

    ; Preserves ONE's direction for the death sequence.
ZERO:
    ; $49E9–$49E9: byte
    db $00

    ; Character position on the video page.
CARA:
    ; $49EA–$49EB: word
    dw $0000

    ; Heading zero to right, different from zero to left.
ONE:
    ; $49EC–$49EC: byte
    db $00

    ; Status of the character. 0 normal, 1 jumping, 2 on the rope, 3 descending from the rope.
TWO:
    ; $49ED–$49ED: byte
    db $00

    ; Table of contents used when drawing the character.
PRINT:
    ; $49EE–$49EE: byte
    db $00

    ; Zero lets you jump. A different value from zero blocks the jump.
BANDEIRA_PULO:
    ; $49EF–$49EF: byte
    db $00

    ; Zero indicates normal game. A value other than zero indicates demonstration.
THREE:
    ; $49F0–$49F0: byte
    db $00

    ; Demo command pointer. Each record contains C, B and counter.
    ; Page 78. Demonstration commands have three bytes: C, B and repetition. FOUR decrement in each
    ; use; only when zeroing the pointer advances three bytes.
DEMONSTRA:
    ; $49F1–$49F2: word
    dw $0000

    ; Demonstration command repeat counter.
FOUR:
    ; $49F3–$49F3: byte
    db $00

    ; Pointer to the normal video page.
UM:
    ; $49F4–$49F5: word
    dw $0000

    ; Pointer to the second video page.
DOIS:
    ; $49F6–$49F7: word
    dw $0000

    ; Address of the current screen. Advance or retreat in steps of 10 bytes.
LINHA_DADOS_TELAS:
    ; $49F8–$49F9: word
    dw $0000

    ; Selects normal game mode.
INICIO_JOGO_REAL:
    XOR A                                            ; $49FA  THREE gets zero for the normal game (page 78–79).
    JR guardar_modo_e_iniciar_partida                ; $49FB

    ; Select demonstration mode.
INICIO_DEMONSTRACAO:
    LD A,$FF                                         ; $49FD  THREE receives FF for demonstration mode.

guardar_modo_e_iniciar_partida:
    LD (THREE),A                                     ; $49FF
    LD HL,(DOIS)                                     ; $4A02
    LD BC,$12B                                       ; $4A05
    ADD HL,BC                                        ; $4A08
    LD (CARA),HL                                     ; $4A09  Initial position of the character on the second page.
    LD (MORTE_DO_CARA),BC                            ; $4A0C
    XOR A                                            ; $4A10
    LD (ZERO),A                                      ; $4A11
    LD HL,ONE                                        ; $4A14
    LD B,$4                                          ; $4A17

zerar_estado_do_cara:
    LD (HL),A                                        ; $4A19
    INC HL                                           ; $4A1A
    DJNZ zerar_estado_do_cara                        ; $4A1B
    LD HL,$6583                                      ; $4A1D  Base of the recorded demo commands.
    LD (DEMONSTRA),HL                                ; $4A20
    INC HL                                           ; $4A23
    INC HL                                           ; $4A24
    LD A,(HL)                                        ; $4A25
    ; Notebook, p. 80 (PDF 084). Initialize FOUR and the first screen pointer in 6D92.
    LD (FOUR),A                                      ; $4A26
    LD HL,ELDT                                       ; $4A29  ELDT is the fixed address of the 001 screen (pages 80 and 142).
    LD (LINHA_DADOS_TELAS),HL                        ; $4A2C  The changeable hand of the current screen is 49F8/49F9.
    LD HL,(DOIS)                                     ; $4A2F
    LD BC,$B                                         ; $4A32
    ADD HL,BC                                        ; $4A35
    LD (CORDA),HL                                    ; $4A36  Initial position of the rope on the video page (page 20–21).
    LD A,C                                           ; $4A39
    LD (CONTADOR_CORDA),A                            ; $4A3A
    LD HL,$517A                                      ; $4A3D
    LD (END_CORDA),HL                                ; $4A40  Rope animation pointer, just after the initial marker.
    XOR A                                            ; $4A43
    LD (OMO),A                                       ; $4A44
    INC A                                            ; $4A47
    LD ($52E8),A                                     ; $4A48
    LD HL,$5562                                      ; $4A4B
    LD ($5583),HL                                    ; $4A4E
    LD HL,$581E                                      ; $4A51
    LD ($584B),HL                                    ; $4A54
    LD A,$11                                         ; $4A57
    LD ($584D),A                                     ; $4A59
    LD HL,$1001                                      ; $4A5C
    LD ($407B),HL                                    ; $4A5F
    LD HL,$1100                                      ; $4A62
    LD ($58B9),HL                                    ; $4A65
    LD HL,(LINHA_DADOS_TELAS)                        ; $4A68  Sweep the logs from the 001 screen (page 81).

limpar_marca_de_tesouro_da_tela:
    INC HL                                           ; $4A6B
    INC HL                                           ; $4A6C
    INC HL                                           ; $4A6D
    LD A,(HL)                                        ; $4A6E
    RES $4,A                                         ; $4A6F  Byte 4, bit 4: cleans the collected treasure mark.
    LD (HL),A                                        ; $4A71
    INC HL                                           ; $4A72
    ; Notebook, p. 81 (PDF 085). Walk through the registration during startup.
    LD A,(HL)                                        ; $4A73  Read byte 5 to identify the skull screen.
    INC HL                                           ; $4A74
    INC HL                                           ; $4A75
    INC HL                                           ; $4A76
    INC HL                                           ; $4A77
    INC HL                                           ; $4A78
    INC HL                                           ; $4A79
    BIT $7,A                                         ; $4A7A
    JR NZ,limpar_marca_de_tesouro_da_tela            ; $4A7C
    BIT $6,A                                         ; $4A7E
    JR NZ,limpar_marca_de_tesouro_da_tela            ; $4A80
    RES $5,A                                         ; $4A82  Ignore the color bit before comparing the special case.
    CP $7                                            ; $4A84  Marker 07 closes the sweep of the records.
    JR NZ,limpar_marca_de_tesouro_da_tela            ; $4A86
    LD A,(THREE)                                     ; $4A88
    CP $0                                            ; $4A8B
    CALL Z,PREPARA_RODAPE                            ; $4A8D
    CALL montar_tela_na_segunda_pagina               ; $4A90
    JR escolher_transicao_do_modo_de_jogo            ; $4A93

montar_tela_na_segunda_pagina:
    LD HL,(DOIS)                                     ; $4A95
    PUSH HL                                          ; $4A98
    LD BC,$2E5                                       ; $4A99
    ADD HL,BC                                        ; $4A9C
    INC B                                            ; $4A9D

preencher_linha_do_rodape:
    LD (HL),$8A                                      ; $4A9E
    INC HL                                           ; $4AA0
    DJNZ preencher_linha_do_rodape                   ; $4AA1
    POP HL                                           ; $4AA3
    CALL LIMPA_SEGUNDA_PAGINA                        ; $4AA4
    CALL desenhar_nuvens_na_segunda_pagina           ; $4AA7  Draw the clouds on the second page (page 82).
    CALL DESENHA_CHAO                                ; $4AAA  Draws the fixed pattern of the ground and the holes.
    CALL buraco_movel_na_segunda_pagina              ; $4AAD  Draw the hole that opens and closes.
    CALL desenhar_lago_na_segunda_pagina             ; $4AB0  Draw the lake.
    CALL desenhar_carapeba_na_segunda_pagina         ; $4AB3  Draw the carapaba.
    CALL BURACO_PISCANTE                             ; $4AB6
    CALL DESENHA_ELEVADOR_SEGUNDA_PAGINA             ; $4AB9
    CALL ARANHAS_SEGUNDA_PAGINA                      ; $4ABC
    ; Notebook, p. 82 (PDF 086). Hurry rope, alligators and common walls for the second page.
    CALL DESENHA_CORDA_SEGUNDA_PAGINA                ; $4ABF
    CALL desenhar_jacares_na_segunda_pagina          ; $4AC2  Draw alligators on the second page.
    CALL paredes_comuns_na_segunda_pagina            ; $4AC5  Draw the common walls on the second page.
    CALL PAREDES_PISCANTES                           ; $4AC8
    CALL PAREDES_ESMAGADORAS                         ; $4ACB
    CALL desenhar_tesouro_disponivel                 ; $4ACE  Draws the treasure still available.
    CALL DESENHA_CRIATURAS                           ; $4AD1  Draws the creatures in the four slots of the log.
    CALL DESENHA_CAVEIRA                             ; $4AD4  Take care of the final screen of the skull.
    RET                                              ; $4AD7

escolher_transicao_do_modo_de_jogo:
    LD A,(THREE)                                     ; $4AD8
    CP $0                                            ; $4ADB
    JR NZ,transicao_da_demonstracao                  ; $4ADD
    CALL cls_espiral_invertido_24_linhas             ; $4ADF
    LD A,$64                                         ; $4AE2
    CALL tempo_2                                     ; $4AE4
    CALL cls_espiral_normal_24_linhas                ; $4AE7
    JR exibir_tela_e_desenhar_cara                   ; $4AEA

transicao_da_demonstracao:
    CALL cls_espiral_invertido_22_linhas             ; $4AEC
    LD A,$64                                         ; $4AEF
    CALL tempo_2                                     ; $4AF1
    CALL cls_espiral_normal_22_linhas                ; $4AF4

exibir_tela_e_desenhar_cara:
    LD A,$64                                         ; $4AF7
    CALL tempo_2                                     ; $4AF9
    CALL trocar_paginas_de_video                     ; $4AFC
    CALL imprimir_cara                               ; $4AFF

atualizar_objetos_da_tela:
    CALL animar_nuvens_na_tela_normal                ; $4B02  First cycle routine on the normal screen (page 83–85).
    CALL buraco_movel_na_tela_normal                 ; $4B05
    CALL rodar_chao_na_tela_normal                   ; $4B08
    CALL ondas_do_lago_na_tela_normal                ; $4B0B
    CALL mover_carapeba_na_tela_normal               ; $4B0E
    CALL buraco_piscante_na_tela_normal              ; $4B11
    ; Notebook, p. 83 (PDF 087). Call elevator and spiders on normal screen.
    CALL atualizar_elevador_na_tela_normal           ; $4B14
    CALL animar_aranhas_na_tela_normal               ; $4B17
    CALL atualizar_corda_na_tela_normal              ; $4B1A
    CALL desenhar_jacares_na_tela_normal             ; $4B1D
    CALL paredes_comuns_na_tela_normal               ; $4B20
    CALL paredes_piscantes_na_tela_normal            ; $4B23
    CALL paredes_esmagadoras_na_tela_normal          ; $4B26
    CALL testar_e_coletar_tesouro                    ; $4B29
    CALL atualizar_as_quatro_criaturas               ; $4B2C
    CALL tratar_caveira_na_tela_normal               ; $4B2F

    ; Call the death test before you read the commands.
CICLO_PERSONAGEM:
    CALL TESTA_MORTE_DO_CARA                         ; $4B32  Tests whether the character died before reading the next command (page 2).
    ; Notebook, p. 3 (PDF 006). The sheet records 68 bytes. In normal mode reads LAST_K (0x4025)
    ; directly. In the demonstration, the data replaces BC and the FOUR counter decides when to advance
    ; DEMONSTRA. The I key test leads to 492F. See also sheet 78.
    LD A,(THREE)                                     ; $4B35  THREE distinguishes normal demo game (page 3).
    CP $0                                            ; $4B38
    JR Z,ler_teclado_do_jogo_real                    ; $4B3A  In the normal game, read the keyboard directly.
    LD HL,(LAST_K)                                   ; $4B3C  In the demonstration, it still checks if the player has tecloued.
    LD A,L                                           ; $4B3F
    CP $DF                                           ; $4B40
    JR NZ,testar_tecla_durante_demonstracao          ; $4B42
    LD A,H                                           ; $4B44
    CP $F7                                           ; $4B45
    JP Z,MOSTRA_INSTRUCOES                           ; $4B47  The combination tested above corresponds to key I: shows instructions.

testar_tecla_durante_demonstracao:
    CP $FF                                           ; $4B4A
    JP NZ,INICIO_JOGO_REAL                           ; $4B4C  Another key stops the demo and starts real game.
    LD HL,(DEMONSTRA)                                ; $4B4F  DEMONSTRA points to the current triple: C, B and repetitions (p. 78).
    LD A,(FOUR)                                      ; $4B52  FOUR controls the repetition of the recorded command.
    DEC A                                            ; $4B55
    JR NZ,repetir_comando_da_demonstracao            ; $4B56  As long as repetitions remain, reuse the same bytes C and B.
    INC HL                                           ; $4B58
    INC HL                                           ; $4B59
    INC HL                                           ; $4B5A
    LD (DEMONSTRA),HL                                ; $4B5B  Go to the next three bytes command.
    LD C,(HL)                                        ; $4B5E  First byte: replaces C of LAST_K reading.
    INC HL                                           ; $4B5F
    LD B,(HL)                                        ; $4B60  Second byte: replaces B of LAST_K reading.
    INC HL                                           ; $4B61
    LD A,(HL)                                        ; $4B62  Third byte: command repeat counter.
    LD (FOUR),A                                      ; $4B63
    JR tratar_estado_e_comando_do_cara               ; $4B66

repetir_comando_da_demonstracao:
    LD (FOUR),A                                      ; $4B68
    LD C,(HL)                                        ; $4B6B
    INC HL                                           ; $4B6C
    LD B,(HL)                                        ; $4B6D
    JR tratar_estado_e_comando_do_cara               ; $4B6E

ler_teclado_do_jogo_real:
    LD BC,(LAST_K)                                   ; $4B70  In the normal game, the two bytes of LAST_K go to BC.

tratar_estado_e_comando_do_cara:
    LD D,$0                                          ; $4B74
    LD A,(TWO)                                       ; $4B76  TWO is the state of the character (pages 4 and 78).
    ; Notebook, p. 4 (PDF 007). Distinguish the jump state and deviate to the general routine.
    CP $1                                            ; $4B79
    JP Z,executar_pulo_geral                         ; $4B7B  State 1: continue the jump trajectory.
    CP $2                                            ; $4B7E
    JP Z,tratar_cara_na_corda                        ; $4B80  Status 2: character hanging on the rope.
    CP $3                                            ; $4B83
    JP Z,descer_da_corda                             ; $4B85  State 3: character coming down from the rope.
    LD A,C                                           ; $4B88
    CP $F7                                           ; $4B89
    LD A,B                                           ; $4B8B
    JR NZ,testar_teclas_de_pulo_esquerdo             ; $4B8C
    CP $DF                                           ; $4B8E
    JR Z,liberar_pulo_e_andar_esquerda               ; $4B90  Key 5: Move left.

testar_teclas_de_pulo_esquerdo:
    CP $DD                                           ; $4B92
    LD A,C                                           ; $4B94
    JR NZ,testar_movimento_direito_e_pulo            ; $4B95
    CP $E7                                           ; $4B97
    JR Z,tentar_pulo_esquerda                        ; $4B99  Keys 0 and 5: jump left.

testar_movimento_direito_e_pulo:
    CP $EF                                           ; $4B9B
    JR NZ,sem_movimento_reiniciar_pose               ; $4B9D  Without a recognized combination, you're on your way to the motionless test.
    LD A,B                                           ; $4B9F
    CP $F7                                           ; $4BA0
    JR Z,liberar_pulo_e_andar_direita                ; $4BA2  Key 8: Walk to the right.
    CP $F5                                           ; $4BA4
    JR Z,tentar_pulo_direita                         ; $4BA6  Keys 0 and 8: jump to the right.
    CP $FD                                           ; $4BA8
    JR Z,tentar_pulo_vertical                        ; $4BAA  Key 0: Jump up.
    JR sem_movimento_reiniciar_pose                  ; $4BAC

liberar_pulo_e_andar_direita:
    XOR A                                            ; $4BAE
    LD (BANDEIRA_PULO),A                             ; $4BAF  Clear the jump lock flag.

andar_direita:
    CALL apagar_cara                                 ; $4BB2  Delete the previous image of the character.
    INC HL                                           ; $4BB5  Move a column to the right.
    XOR A                                            ; $4BB6
    ; Notebook, p. 5 (PDF 008).
    JR guardar_direcao_e_avancar_pernas              ; $4BB7

liberar_pulo_e_andar_esquerda:
    XOR A                                            ; $4BB9
    LD (BANDEIRA_PULO),A                             ; $4BBA

andar_esquerda:
    CALL apagar_cara                                 ; $4BBD  Delete the previous image of the character.
    DEC HL                                           ; $4BC0  Back a column to the left.
    LD A,$FF                                         ; $4BC1

guardar_direcao_e_avancar_pernas:
    LD (ONE),A                                       ; $4BC3  Guard the direction in ONE (page 78).
    LD A,(PRINT)                                     ; $4BC6
    ADD A,$6                                         ; $4BC9  Each frame of the legs occupies six bytes (page 1).
    CP $12                                           ; $4BCB  After the third painting, you go back to the first.
    JR NZ,guardar_quadro_das_pernas_e_redesenhar     ; $4BCD
    JR voltar_ao_primeiro_quadro_das_pernas          ; $4BCF

sem_movimento_reiniciar_pose:
    XOR A                                            ; $4BD1

manter_posicao_do_cara:
    CALL guardar_bandeira_e_reiniciar_desenho_do_cara ; $4BD2
    LD HL,(CARA)                                     ; $4BD5

voltar_ao_primeiro_quadro_das_pernas:
    XOR A                                            ; $4BD8

guardar_quadro_das_pernas_e_redesenhar:
    LD (PRINT),A                                     ; $4BD9
    JP testar_quebra_de_linha_e_imprimir_cara        ; $4BDC  Test line break and redesign the character (page 5).

tentar_pulo_direita:
    LD A,(BANDEIRA_PULO)                             ; $4BDF
    CP D                                             ; $4BE2
    JR NZ,andar_direita                              ; $4BE3
    XOR A                                            ; $4BE5
    LD (ONE),A                                       ; $4BE6
    LD HL,PULO_DIREITA                               ; $4BE9  Selects the jump table to the right.
    JR iniciar_trajetoria_do_pulo                    ; $4BEC

tentar_pulo_esquerda:
    LD A,(BANDEIRA_PULO)                             ; $4BEE
    CP D                                             ; $4BF1
    JR NZ,andar_esquerda                             ; $4BF2
    INC A                                            ; $4BF4
    LD (ONE),A                                       ; $4BF5
    LD HL,PULO_ESQUERDA                              ; $4BF8  Selects the jump table to the left.
    ; Notebook, p. 6 (PDF 009).
    JR iniciar_trajetoria_do_pulo                    ; $4BFB

tentar_pulo_vertical:
    LD A,(BANDEIRA_PULO)                             ; $4BFD
    CP D                                             ; $4C00
    JR NZ,manter_posicao_do_cara                     ; $4C01
    LD HL,PULO_PARA_CIMA                             ; $4C03  Selects the jump table upwards (page 6).

iniciar_trajetoria_do_pulo:
    LD (ENDERECO_PULO),HL                            ; $4C06  Save the selected path pointer.
    LD A,$1                                          ; $4C09
    LD (TWO),A                                       ; $4C0B  TWO = 1: Jump in progress.
    LD (BANDEIRA_PULO),A                             ; $4C0E  Mark the lock flag when starting the jump.

executar_pulo_geral:
    CALL apagar_cara                                 ; $4C11  General input: deletes the previous image (page 6).
    PUSH HL                                          ; $4C14
    LD HL,(ENDERECO_PULO)                            ; $4C15  Positions HL in the next pair of trajectory.
    LD D,$0                                          ; $4C18
    LD E,(HL)                                        ; $4C1A  First byte of the pair: offset to apply to the character's position.
    LD A,E                                           ; $4C1B
    CP $64                                           ; $4C1C  The notebook notes the 100 decimal threshold to form the displacement.
    JR C,ler_quadro_do_pulo                          ; $4C1E
    DEC D                                            ; $4C20  For E >= 100, it uses FF on the high displacement byte.

ler_quadro_do_pulo:
    INC HL                                           ; $4C21
    LD A,(HL)                                        ; $4C22
    LD (PRINT),A                                     ; $4C23  Second byte of the pair: frame to draw.
    INC HL                                           ; $4C26
    LD A,(HL)                                        ; $4C27
    CP $C9                                           ; $4C28  C9 indicates the end of the trajectory (pages 1 and 6).
    JR NZ,guardar_passo_e_aplicar_deslocamento       ; $4C2A
    XOR A                                            ; $4C2C
    LD (TWO),A                                       ; $4C2D  Upon reaching the marker, TWO returns to normal state.

guardar_passo_e_aplicar_deslocamento:
    LD (ENDERECO_PULO),HL                            ; $4C30  Saves the updated trajectory pointer.
    POP HL                                           ; $4C33
    ADD HL,DE                                        ; $4C34  Apply to the video position the read offset from the table.
    JR testar_quebra_de_linha_e_imprimir_cara        ; $4C35

tratar_cara_na_corda:
    ; Notebook, p. 7 (PDF 010). Delete the character and treat the rope.
    PUSH BC                                          ; $4C37  Entry of the state hanging on the rope (p. 7).
    CALL apagar_cara                                 ; $4C38
    LD D,$0                                          ; $4C3B
    LD A,(ONE)                                       ; $4C3D
    CP D                                             ; $4C40
    JR Z,testar_comando_para_descer_da_corda         ; $4C41
    PUSH HL                                          ; $4C43
    LD E,$1F                                         ; $4C44
    ADD HL,DE                                        ; $4C46
    LD (HL),D                                        ; $4C47
    POP HL                                           ; $4C48

testar_comando_para_descer_da_corda:
    POP BC                                           ; $4C49
    CALL testar_comando_de_descida_na_corda          ; $4C4A
    JR NZ,ajustar_posicao_na_corda                   ; $4C4D
    NOP                                              ; $4C4F
    NOP                                              ; $4C50
    NOP                                              ; $4C51
    LD A,$3                                          ; $4C52
    LD (TWO),A                                       ; $4C54  Select the descent state of the rope.
    LD A,$18                                         ; $4C57
    LD (PRINT),A                                     ; $4C59
    LD E,$21                                         ; $4C5C
    ADD HL,DE                                        ; $4C5E
    JR ajustar_coluna_apos_descida                   ; $4C5F

ajustar_posicao_na_corda:
    LD A,(ONE)                                       ; $4C61
    CP D                                             ; $4C64
    JR Z,procurar_corda_para_direita                 ; $4C65

procurar_corda_para_esquerda:
    DEC HL                                           ; $4C67
    LD A,(HL)                                        ; $4C68
    CP $5                                            ; $4C69
    JR NZ,procurar_corda_para_esquerda               ; $4C6B
    INC HL                                           ; $4C6D
    INC HL                                           ; $4C6E
    ; Notebook, p. 8 (PDF 011).
    JR redesenhar_cara_na_corda                      ; $4C6F

procurar_corda_para_direita:
    INC HL                                           ; $4C71
    LD A,(HL)                                        ; $4C72
    CP $5                                            ; $4C73
    JR NZ,procurar_corda_para_direita                ; $4C75
    DEC HL                                           ; $4C77
    DEC HL                                           ; $4C78

redesenhar_cara_na_corda:
    JR testar_quebra_de_linha_e_imprimir_cara        ; $4C79

descer_da_corda:
    CALL apagar_cara                                 ; $4C7B  Entry of the descent state; deletes the character.
    XOR A                                            ; $4C7E
    LD (PRINT),A                                     ; $4C7F
    LD (BANDEIRA_PULO),A                             ; $4C82
    LD (TWO),A                                       ; $4C85  Back to normal state of motion.

ajustar_coluna_apos_descida:
    LD A,(ONE)                                       ; $4C88
    CP $0                                            ; $4C8B
    INC HL                                           ; $4C8D
    JR Z,testar_quebra_de_linha_e_imprimir_cara      ; $4C8E
    DEC HL                                           ; $4C90
    DEC HL                                           ; $4C91

testar_quebra_de_linha_e_imprimir_cara:
    LD DE,$84                                        ; $4C92  Start of the line-breaking and redesign test (page 5).
    INC HL                                           ; $4C95
    LD A,(HL)                                        ; $4C96
    CP $76                                           ; $4C97
    JR Z,tratar_quebra_de_linha_a_direita            ; $4C99
    DEC HL                                           ; $4C9B
    DEC HL                                           ; $4C9C
    LD A,(HL)                                        ; $4C9D
    CP $76                                           ; $4C9E
    JR Z,tratar_quebra_de_linha_a_esquerda           ; $4CA0
    INC HL                                           ; $4CA2
    LD (CARA),HL                                     ; $4CA3
    CALL imprimir_cara                               ; $4CA6
    CALL preparar_tela_normal_e_salto_do_cara        ; $4CA9
    LD DE,$1AE                                       ; $4CAC
    ; Notebook, p. 9 (PDF 012). Read the current screen data.
    ADD HL,DE                                        ; $4CAF
    LD DE,(LINHA_DADOS_TELAS)                        ; $4CB0
    INC DE                                           ; $4CB4
    INC DE                                           ; $4CB5
    INC DE                                           ; $4CB6
    INC DE                                           ; $4CB7
    INC DE                                           ; $4CB8
    INC DE                                           ; $4CB9
    LD A,(DE)                                        ; $4CBA
    LD C,$88                                         ; $4CBB
    BIT $7,A                                         ; $4CBD
    JR Z,preparar_varredura_do_chao                  ; $4CBF
    LD C,$80                                         ; $4CC1

preparar_varredura_do_chao:
    LD B,$20                                         ; $4CC3

testar_celula_do_chao:
    PUSH HL                                          ; $4CC5
    LD A,(HL)                                        ; $4CC6
    LD DE,$21                                        ; $4CC7
    CP C                                             ; $4CCA
    JR Z,testar_celula_abaixo_do_chao                ; $4CCB
    CP D                                             ; $4CCD
    JR Z,testar_celula_abaixo_do_chao                ; $4CCE

avancar_varredura_do_chao:
    POP HL                                           ; $4CD0
    INC HL                                           ; $4CD1
    DJNZ testar_celula_do_chao                       ; $4CD2
    LD A,$8                                          ; $4CD4
    CALL tempo_2                                     ; $4CD6
    JP atualizar_objetos_da_tela                     ; $4CD9

testar_celula_abaixo_do_chao:
    ADD HL,DE                                        ; $4CDC
    LD D,A                                           ; $4CDD
    LD A,(HL)                                        ; $4CDE
    CP C                                             ; $4CDF
    JR Z,copiar_chao_para_linha_abaixo               ; $4CE0
    CP $0                                            ; $4CE2
    JR NZ,avancar_varredura_do_chao                  ; $4CE4
    LD A,D                                           ; $4CE6
    CP $0                                            ; $4CE7
    JR Z,avancar_varredura_do_chao                   ; $4CE9

copiar_chao_para_linha_abaixo:
    LD (HL),D                                        ; $4CEB
    JR avancar_varredura_do_chao                     ; $4CEC

alterar_retorno_no_desenho_do_cara:
    ; Notebook, p. 10 (PDF 013). Modifies in RAM the address of a routine and prepares byte C9.
    LD ($4FA9),HL                                    ; $4CEE
    LD A,$C9                                         ; $4CF1
    LD ($4F11),A                                     ; $4CF3
    RET                                              ; $4CF6
    ; $4CF7–$4CFB: bytes of the RAM image.
    db $00,$00,$00,$00,$00

tratar_quebra_de_linha_a_direita:
    DEC HL                                           ; $4CFC
    CALL testar_borda_para_troca_de_tela             ; $4CFD
    LD BC,$12B                                       ; $4D00
    JR NZ,selecionar_direcao_zero_na_transicao       ; $4D03
    LD BC,$254                                       ; $4D05

selecionar_direcao_zero_na_transicao:
    XOR A                                            ; $4D08
    JR guardar_posicao_de_morte_e_direcao            ; $4D09

tratar_quebra_de_linha_a_esquerda:
    INC HL                                           ; $4D0B
    CALL testar_borda_para_troca_de_tela             ; $4D0C
    LD BC,$148                                       ; $4D0F
    JR NZ,selecionar_direcao_esquerda_na_transicao   ; $4D12
    LD BC,$271                                       ; $4D14

selecionar_direcao_esquerda_na_transicao:
    LD A,B                                           ; $4D17

guardar_posicao_de_morte_e_direcao:
    LD (MORTE_DO_CARA),BC                            ; $4D18
    LD (ZERO),A                                      ; $4D1C
    PUSH HL                                          ; $4D1F
    CALL imprimir_cara                               ; $4D20
    POP HL                                           ; $4D23
    NOP                                              ; $4D24
    LD DE,$21                                        ; $4D25
    LD B,D                                           ; $4D28

contar_linhas_ate_o_rodape:
    ADD HL,DE                                        ; $4D29
    INC B                                            ; $4D2A
    LD A,(HL)                                        ; $4D2B
    CP $8A                                           ; $4D2C
    JR NZ,contar_linhas_ate_o_rodape                 ; $4D2E
    LD HL,(DOIS)                                     ; $4D30
    LD DE,$2D8                                       ; $4D33
    LD A,(ONE)                                       ; $4D36
    CP $0                                            ; $4D39
    ; Notebook, p. 84 (PDF 088). Branch after test, followed by displacement of 757 bytes.
    JR Z,posicionar_cara_na_outra_borda              ; $4D3B
    LD DE,$2F5                                       ; $4D3D

posicionar_cara_na_outra_borda:
    ADD HL,DE                                        ; $4D40
    LD DE,$FFDF                                      ; $4D41

ajustar_altura_do_cara_na_nova_tela:
    ADD HL,DE                                        ; $4D44
    DJNZ ajustar_altura_do_cara_na_nova_tela         ; $4D45
    LD (CARA),HL                                     ; $4D47
    LD HL,(DOIS)                                     ; $4D4A
    LD DE,$302                                       ; $4D4D
    ADD HL,DE                                        ; $4D50
    LD A,(ONE)                                       ; $4D51
    CP B                                             ; $4D54
    LD B,$1                                          ; $4D55
    PUSH HL                                          ; $4D57
    PUSH AF                                          ; $4D58
    CALL Z,incrementar_digitos_do_rodape             ; $4D59
    POP AF                                           ; $4D5C
    PUSH AF                                          ; $4D5D
    CALL NZ,decrementar_digitos_do_rodape            ; $4D5E
    POP AF                                           ; $4D61
    POP HL                                           ; $4D62
    CALL obter_deslocamento_entre_bordas             ; $4D63
    ADD HL,DE                                        ; $4D66
    NOP                                              ; $4D67
    PUSH AF                                          ; $4D68
    CALL Z,incrementar_digitos_do_rodape             ; $4D69
    POP AF                                           ; $4D6C
    PUSH AF                                          ; $4D6D
    CALL NZ,decrementar_digitos_do_rodape            ; $4D6E
    LD HL,(LINHA_DADOS_TELAS)                        ; $4D71  Screen pass: loads the current record pointer (pages 1-A and 142).
    LD BC,$A                                         ; $4D74  Each screen log has 10 bytes.
    AND A                                            ; $4D77
    SBC HL,BC                                        ; $4D78  It initially calculates the address of the previous record.
    POP AF                                           ; $4D7A
    JR NZ,guardar_e_montar_nova_tela                 ; $4D7B
    ADD HL,BC                                        ; $4D7D  In this branch, two ADDs undo the retreat and advance a record.
    ADD HL,BC                                        ; $4D7E

guardar_e_montar_nova_tela:
    LD (LINHA_DADOS_TELAS),HL                        ; $4D7F  Saves the address of the new log.
    CALL montar_tela_na_segunda_pagina               ; $4D82  Redraw the second page with the new record.
    CALL imprimir_cara                               ; $4D85
    CALL trocar_paginas_de_video                     ; $4D88
    LD A,$3                                          ; $4D8B
    ; Notebook, p. 85 (PDF 089). Wait and return to the first routine of the cycle.
    CALL tempo_2                                     ; $4D8D
    JP atualizar_objetos_da_tela                     ; $4D90

    ; Head and arm, followed by three frames of legs.
    ; Page 1. Each standing sequence contains four groups of six characters: head and arm, then
    ; Three frames of the legs.
    ; Kid K. Sador facing right.
PERSONAGEM_DIREITA:
    ; $4D93–$4DAA: byte[4][6]
    ; Previa of the guy standing, from the top to the base (page 1).
    ; 4F97 draws two rows of three cells in descending order on the screen.
    ; The top is fixed. PRINT selects one of the three frames of the legs.
    ; Spaces in the drawing represent empty cells.
    ; Face to the right, picture 1: head $4D93, legs $4D99
    ; │    ████████████        │
    ; │    ████████████        │
    ; │    ███████▀▀███        │
    ; │    ███████▄▄███        │
    ; │    ████████            │
    ; │    ████████            │
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████████        │
    ; │        ████████        │
    ; Face to the right, picture 2: head $4D93, legs $4D9F
    ; │    ████████████        │
    ; │    ████████████        │
    ; │    ███████▀▀███        │
    ; │    ███████▄▄███        │
    ; │    ████████            │
    ; │    ████████            │
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ████            │
    ; │        ████            │
    ; │    ████████████        │
    ; │    ████████████        │
    ; │████████    ████        │
    ; │████████    ████        │
    ; │████        ████████    │
    ; │████        ████████    │
    ; Face to the right, picture 3: head $4D93, legs $4DA5
    ; │    ████████████        │
    ; │    ████████████        │
    ; │    ███████▀▀███        │
    ; │    ███████▄▄███        │
    ; │    ████████            │
    ; │    ████████            │
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ████            │
    ; │        ████            │
    ; │        ████        ████│
    ; │        ████        ████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████                    │
    ; │████                    │
    ; Data in RAM, head and arm followed by the three frames of legs.
    ; $4D93 | head and arm
    db $85,$9B,$00  ; │▐⟨inv:.⟩␠│
    db $02,$82,$04  ; │▝▙▖│
    ; $4D99 | legs, Table 1
    db $00,$05,$00  ; │␠▌␠│
    db $00,$82,$00  ; │␠▙␠│
    ; $4D9F | legs, table 2
    db $87,$82,$00  ; │▗▙␠│
    db $07,$85,$04  ; │▛▐▖│
    ; $4DA5 | legs, table 3
    db $00,$05,$87  ; │␠▌▗│
    db $07,$03,$03  ; │▛▀▀│

    ; Character on the rope, facing right.
PERSONAGEM_CORDA_DIREITA:
    ; $4DAB–$4DB6: byte[12]
    ; Face hanging on the rope, facing right (p. 1).
    ; │    ████████████        │
    ; │    ████████████        │
    ; │    ███████▀▀███        │
    ; │    ███████▄▄███        │
    ; │    ████████        ████│
    ; │    ████████        ████│
    ; │        ████████████████│
    ; │        ████████████████│
    ; │        ████            │
    ; │        ████            │
    ; │        ████████████    │
    ; │        ████████████    │
    ; │                ████    │
    ; │                ████    │
    ; │                ████████│
    ; │                ████████│
    ; $4DAB | on the rope, top
    db $85,$9B,$00  ; │▐⟨inv:.⟩␠│
    db $02,$82,$81  ; │▝▙▟│
    ; $4DB1 | at the bottom of the rope
    db $00,$82,$04  ; │␠▙▖│
    db $00,$00,$82  ; │␠␠▙│

    ; Head and arm, followed by three frames of legs.
PERSONAGEM_ESQUERDA:
    ; $4DB7–$4DCE: byte[4][6]
    ; Previa of the guy standing, from the top to the base (page 1).
    ; 4F97 draws two rows of three cells in descending order on the screen.
    ; The top is fixed. PRINT selects one of the three frames of the legs.
    ; Spaces in the drawing represent empty cells.
    ; Face to left, picture 1: head $4DB7, legs $4DBD
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ███▀▀███████    │
    ; │        ███▄▄███████    │
    ; │            ████████    │
    ; │            ████████    │
    ; │    ████████████        │
    ; │    ████████████        │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │        ████████        │
    ; │        ████████        │
    ; Face to left, picture 2: head $4DB7, legs $4DC3
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ███▀▀███████    │
    ; │        ███▄▄███████    │
    ; │            ████████    │
    ; │            ████████    │
    ; │    ████████████        │
    ; │    ████████████        │
    ; │            ████        │
    ; │            ████        │
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ████    ████████│
    ; │        ████    ████████│
    ; │    ████████        ████│
    ; │    ████████        ████│
    ; Face to the left, picture 3: head $4DB7, legs $4DC9
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ███▀▀███████    │
    ; │        ███▄▄███████    │
    ; │            ████████    │
    ; │            ████████    │
    ; │    ████████████        │
    ; │    ████████████        │
    ; │            ████        │
    ; │            ████        │
    ; │████        ████        │
    ; │████        ████        │
    ; │████████████████████████│
    ; │████████████████████████│
    ; │                    ████│
    ; │                    ████│
    ; Data in RAM, head and arm followed by the three frames of legs.
    ; $4DB7 | head and arm
    db $00,$9B,$05  ; │␠⟨inv:.⟩▌│
    db $87,$81,$01  ; │▗▟▘│
    ; $4DBD | legs, Table 1
    db $00,$85,$00  ; │␠▐␠│
    db $00,$81,$00  ; │␠▟␠│
    ; $4DC3 | legs, table 2
    db $00,$81,$04  ; │␠▟▖│
    db $87,$05,$84  ; │▗▌▜│
    ; $4DC9 | legs, table 3
    db $04,$85,$00  ; │▖▐␠│
    db $03,$03,$84  ; │▀▀▜│

    ; Character on the rope, turn left.
PERSONAGEM_CORDA_ESQUERDA:
    ; $4DCF–$4DDA: byte[12]
    ; Face hanging on the rope, facing left (p. 1).
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ███▀▀███████    │
    ; │        ███▄▄███████    │
    ; │████        ████████    │
    ; │████        ████████    │
    ; │████████████████        │
    ; │████████████████        │
    ; │            ████        │
    ; │            ████        │
    ; │    ████████████        │
    ; │    ████████████        │
    ; │    ████                │
    ; │    ████                │
    ; │████████                │
    ; │████████                │
    ; $4DCF | on the rope, top
    db $00,$9B,$05  ; │␠⟨inv:.⟩▌│
    db $82,$81,$01  ; │▙▟▘│
    ; $4DD5 | at the bottom of the rope
    db $87,$81,$00  ; │▗▟␠│
    db $81,$00,$00  ; │▟␠␠│

    ; C9 is a marker read by routine.
    ; Pages 1 and 6. The three jump tables use displacement/frame pairs. C9 ends reading;
    ; two subsequent zeros are reserve. The notebook describes the lateral range as five columns.
PULO_DIREITA:
    ; $4DDB–$4DE9: TrajetoriaPulo6
    db $BF,$00,$BF,$06,$01,$0C,$01,$06,$43,$00,$43,$00,$C9,$00,$00

    ; C9 is a marker read by routine.
PULO_ESQUERDA:
    ; $4DEA–$4DF8: TrajetoriaPulo6
    db $BD,$00,$BD,$06,$FF,$0C,$FF,$06,$41,$00,$41,$00,$C9,$00,$00

    ; C9 is a marker read by routine.
PULO_PARA_CIMA:
    ; $4DF9–$4E0B: TrajetoriaPulo8
    db $BE,$00,$DF,$06,$DF,$0C,$00,$06,$00,$0C,$21,$06,$21,$00,$42,$00
    db $C9,$00,$00

    ; Four death pictures, followed by marker 48.
    ; Page 1–2. Four frames of 18 bytes per direction: width, height and 16 characters. Byte 48
    ; after the last frame makes the loop return 72 bytes.
MORTE_DIREITA:
    ; $4E0C–$4E54: AnimacaoMorte
    ; $4E0C | MD1
    ; Guy's death frame, display order (DB from base to top).
    ; │    ████████████                │
    ; │    ███████▄▀▄██                │
    ; │    ██████▄▄ ▄▄█                │
    ; │    ███████▄█▄██                │
    ; │    ████████                    │
    ; │    ████████                    │
    ; │        ████████████            │
    ; │        ████████████            │
    ; │        ████                    │
    ; │        ████                    │
    ; │        ████        ████        │
    ; │        ████        ████        │
    ; │████████████████████████        │
    ; │████████████████████████        │
    ; │████                            │
    ; │████                            │
    db $04,$04  ; 4 columns × 4 rows
    db $07,$03,$03,$00  ; │▛▀▀␠│
    db $00,$05,$87,$00  ; │␠▌▗␠│
    db $02,$82,$04,$00  ; │▝▙▖␠│
    db $85,$97,$00,$00  ; │▐⟨inv:*⟩␠␠│
    ; $4E1E | MD2
    ; Guy's death frame, display order (DB from base to top).
    ; │████████                        │
    ; │████████                        │
    ; │    ████            ████████████│
    ; │    ████            ████████████│
    ; │    ████████████████████████████│
    ; │    ███████████████████████▄▀▄██│
    ; │    ████        ████    ██▄▄ ▄▄█│
    ; │    ████        ████    ███▄█▄██│
    ; │    ████        ████            │
    ; │    ████        ████            │
    ; │    ████████                    │
    ; │    ████████                    │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 columns × 4 rows
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $85,$04,$01,$00  ; │▐▖▘␠│
    db $85,$03,$07,$97  ; │▐▀▛⟨inv:*⟩│
    db $84,$00,$87,$83  ; │▜␠▗▄│
    ; $4E30 | MD3
    ; Guy's death frame, display order (DB from base to top).
    ; │                    ████        │
    ; │                    ████        │
    ; │████████████████████████        │
    ; │████████████████████████        │
    ; │████        ████                │
    ; │████        ████                │
    ; │            ████                │
    ; │            ████                │
    ; │    ████████████                │
    ; │    ████████████                │
    ; │            ████████            │
    ; │            ████████            │
    ; │        ████████████            │
    ; │        ███▄▀▄██████            │
    ; │        ██▄▄ ▄▄█████            │
    ; │        ███▄█▄██████            │
    db $04,$04  ; 4 columns × 4 rows
    db $00,$97,$05,$00  ; │␠⟨inv:*⟩▌␠│
    db $02,$84,$04,$00  ; │▝▜▖␠│
    db $01,$85,$00,$00  ; │▘▐␠␠│
    db $83,$83,$81,$00  ; │▄▄▟␠│
    ; $4E42 | MD4
    ; Guy's death frame, display order (DB from base to top).
    ; │                    ████████    │
    ; │                    ████████    │
    ; │            ████        ████    │
    ; │            ████        ████    │
    ; │████████    ████        ████    │
    ; │███▄▀▄██    ████        ████    │
    ; │██▄▄ ▄▄█████████████████████    │
    ; │███▄█▄██████████████████████    │
    ; │████████████            ████    │
    ; │████████████            ████    │
    ; │                        ████████│
    ; │                        ████████│
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 columns × 4 rows
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $03,$01,$00,$82  ; │▀▘␠▙│
    db $97,$81,$83,$05  ; │⟨inv:*⟩▟▄▌│
    db $00,$87,$02,$05  ; │␠▗▝▌│
    db $48  ; marker $48, restart animation

    ; Four death pictures, followed by marker 48.
MORTE_ESQUERDA:
    ; $4E55–$4E9D: AnimacaoMorte
    ; $4E55 | ME1
    ; Guy's death frame, display order (DB from base to top).
    ; │                ████████████    │
    ; │                ███▄▀▄██████    │
    ; │                ██▄▄ ▄▄█████    │
    ; │                ███▄█▄██████    │
    ; │                    ████████    │
    ; │                    ████████    │
    ; │            ████████████        │
    ; │            ████████████        │
    ; │                    ████        │
    ; │                    ████        │
    ; │        ████        ████        │
    ; │        ████        ████        │
    ; │        ████████████████████████│
    ; │        ████████████████████████│
    ; │                            ████│
    ; │                            ████│
    db $04,$04  ; 4 columns × 4 rows
    db $00,$03,$03,$84  ; │␠▀▀▜│
    db $00,$04,$85,$00  ; │␠▖▐␠│
    db $00,$87,$81,$01  ; │␠▗▟▘│
    db $00,$00,$97,$05  ; │␠␠⟨inv:*⟩▌│
    ; $4E67 | ME2
    ; Guy's death frame, display order (DB from base to top).
    ; │                        ████████│
    ; │                        ████████│
    ; │████████████            ████    │
    ; │████████████            ████    │
    ; │████████████████████████████    │
    ; │███▄▀▄██████████████████████    │
    ; │██▄▄ ▄▄█    ████        ████    │
    ; │███▄█▄██    ████        ████    │
    ; │            ████        ████    │
    ; │            ████        ████    │
    ; │                    ████████    │
    ; │                    ████████    │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 columns × 4 rows
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $00,$02,$87,$05  ; │␠▝▗▌│
    db $97,$84,$03,$05  ; │⟨inv:*⟩▜▀▌│
    db $83,$04,$00,$07  ; │▄▖␠▛│
    ; $4E79 | ME3
    ; Guy's death frame, display order (DB from base to top).
    ; │        ████                    │
    ; │        ████                    │
    ; │        ████████████████████████│
    ; │        ████████████████████████│
    ; │                ████        ████│
    ; │                ████        ████│
    ; │                ████            │
    ; │                ████            │
    ; │                ████████████    │
    ; │                ████████████    │
    ; │            ████████            │
    ; │            ████████            │
    ; │            ████████████        │
    ; │            ███████▄▀▄██        │
    ; │            ██████▄▄ ▄▄█        │
    ; │            ███████▄█▄██        │
    db $04,$04  ; 4 columns × 4 rows
    db $00,$85,$97,$00  ; │␠▐⟨inv:*⟩␠│
    db $00,$87,$07,$01  ; │␠▗▛▘│
    db $00,$00,$05,$02  ; │␠␠▌▝│
    db $00,$82,$83,$83  ; │␠▙▄▄│
    ; $4E8B | ME4
    ; Guy's death frame, display order (DB from base to top).
    ; │    ████████                    │
    ; │    ████████                    │
    ; │    ████        ████            │
    ; │    ████        ████            │
    ; │    ████        ████    ████████│
    ; │    ████        ████    ███▄▀▄██│
    ; │    ██████████████████████▄▄ ▄▄█│
    ; │    ███████████████████████▄█▄██│
    ; │    ████            ████████████│
    ; │    ████            ████████████│
    ; │████████                        │
    ; │████████                        │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 columns × 4 rows
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $81,$00,$02,$03  ; │▟␠▝▀│
    db $85,$83,$82,$97  ; │▐▄▙⟨inv:*⟩│
    db $85,$01,$04,$00  ; │▐▘▖␠│
    db $48  ; marker $48, restart animation
    ; $4E9E–$4EAB: bytes of the RAM image.
    db $03,$04,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

    ; Copies three characters per line along four lines.
RESERVA_CARACTERES:
    LD DE,$4EA0                                      ; $4EAC  RESERVE: Character buffer destination (page 11).
    LD C,$4                                          ; $4EAF  C counts four lines.

iniciar_linha_de_reserva:
    LD B,$3                                          ; $4EB1  B counts three characters per line.

copiar_caractere_para_reserva:
    LD A,(HL)                                        ; $4EB3
    LD (DE),A                                        ; $4EB4
    INC HL                                           ; $4EB5
    INC DE                                           ; $4EB6
    DJNZ copiar_caractere_para_reserva               ; $4EB7
    PUSH BC                                          ; $4EB9
    LD BC,$FFDC                                      ; $4EBA
    ADD HL,BC                                        ; $4EBD
    POP BC                                           ; $4EBE
    DEC C                                            ; $4EBF
    JR NZ,iniciar_linha_de_reserva                   ; $4EC0
    RET                                              ; $4EC2

    ; Set the collision test during the character's drawing.
TESTA_MORTE_DO_CARA:
    ; Notebook, p. 12 (PDF 015). Entrys of the death test and erasure. The values in HL are
    ; used to modify instructions in RAM.
    LD HL,$1020                                      ; $4EC3  LD (4FA8),HL will record 20 10: JR NZ for the branch of death (p. 12).
    JR configurar_modo_do_desenho_do_cara            ; $4EC6

apagar_cara:
    LD HL,$6                                         ; $4EC8  Saves 06 00 at the change point to delete the character.
    JR configurar_modo_do_desenho_do_cara            ; $4ECB

imprimir_cara:
    LD HL,$0                                         ; $4ECD  Saves two NOPs at the change point to print the character.

configurar_modo_do_desenho_do_cara:
    LD (PATCH_DESENHO_CARA),HL                       ; $4ED0  Change the two bytes executed in $4FA8 according to the mode.

selecionar_grafico_do_cara:
    LD HL,(CARA)                                     ; $4ED3  Recovers the character's video position.
    LD A,(TWO)                                       ; $4ED6
    CP $2                                            ; $4ED9
    JR NZ,selecionar_grafico_do_cara_em_pe           ; $4EDB
    LD DE,PERSONAGEM_CORDA_DIREITA                   ; $4EDD  Select the characters of the character on the string, facing the right (page 1).
    LD A,(ONE)                                       ; $4EE0
    CP $0                                            ; $4EE3
    JR Z,desenhar_parte_superior_do_cara             ; $4EE5
    LD DE,PERSONAGEM_CORDA_ESQUERDA                  ; $4EE7  Select the characters of the character on the string, facing left.
    JR desenhar_parte_superior_do_cara               ; $4EEA

selecionar_grafico_do_cara_em_pe:
    LD DE,PERSONAGEM_DIREITA                         ; $4EEC  Personage standing, facing right.
    LD A,(ONE)                                       ; $4EEF
    CP $0                                            ; $4EF2
    JR Z,desenhar_parte_superior_do_cara             ; $4EF4
    LD DE,PERSONAGEM_ESQUERDA                        ; $4EF6  Character standing, facing left.

desenhar_parte_superior_do_cara:
    PUSH HL                                          ; $4EF9
    DEC HL                                           ; $4EFA
    CALL desenhar_grupo_de_seis_celulas_do_cara      ; $4EFB  Draws head and arm at the top of the figure.
    LD A,(PRINT)                                     ; $4EFE
    CP B                                             ; $4F01
    JR Z,desenhar_parte_inferior_do_cara             ; $4F02

avancar_ate_o_quadro_das_pernas:
    INC DE                                           ; $4F04
    DEC A                                            ; $4F05
    JR NZ,avancar_ate_o_quadro_das_pernas            ; $4F06

desenhar_parte_inferior_do_cara:
    CALL desenhar_grupo_de_seis_celulas_do_cara      ; $4F08  Draws the bottom with the frame shift in PRINT.
    ; Notebook, p. 13 (PDF 016). Distinguish the delete mode at 4FA8.
    POP HL                                           ; $4F0B
    LD A,(PATCH_DESENHO_CARA)                        ; $4F0C
    CP $6                                            ; $4F0F
    RET Z                                            ; $4F11
    LD A,(TWO)                                       ; $4F12
    CP B                                             ; $4F15
    RET NZ                                           ; $4F16
    LD C,$84                                         ; $4F17
    ADD HL,BC                                        ; $4F19
    LD A,(HL)                                        ; $4F1A
    CP $94                                           ; $4F1B
    JR Z,marcar_cara_no_elevador                     ; $4F1D
    CP $96                                           ; $4F1F
    JR NZ,testar_apoio_abaixo_do_cara                ; $4F21

marcar_cara_no_elevador:
    LD (BANDEIRA_ELEVADOR),A                         ; $4F23

testar_apoio_abaixo_do_cara:
    LD A,(PATCH_DESENHO_CARA)                        ; $4F26
    CP B                                             ; $4F29
    RET Z                                            ; $4F2A
    LD A,(HL)                                        ; $4F2B
    CP B                                             ; $4F2C
    JR Z,tratar_queda_do_cara                        ; $4F2D
    CALL testar_bit_do_buraco_piscante               ; $4F2F
    RET NZ                                           ; $4F32
    DEC DE                                           ; $4F33
    NOP                                              ; $4F34
    NOP                                              ; $4F35
    NOP                                              ; $4F36
    NOP                                              ; $4F37
    NOP                                              ; $4F38
    LD A,(DE)                                        ; $4F39
    BIT $7,A                                         ; $4F3A
    LD A,(HL)                                        ; $4F3C
    JR NZ,testar_apoio_cinza                         ; $4F3D
    CP $80                                           ; $4F3F
    JR Z,tratar_queda_do_cara                        ; $4F41

testar_apoio_cinza:
    CP $8                                            ; $4F43
    JR Z,tratar_queda_do_cara                        ; $4F45
    CP $9                                            ; $4F47
    RET NZ                                           ; $4F49

tratar_queda_do_cara:
    POP BC                                           ; $4F4A
    CALL apagar_cara                                 ; $4F4B
    LD DE,(LINHA_DADOS_TELAS)                        ; $4F4E
    INC DE                                           ; $4F52
    INC DE                                           ; $4F53
    INC DE                                           ; $4F54
    LD A,(DE)                                        ; $4F55
    BIT $7,A                                         ; $4F56
    JR Z,verificar_obstaculo_abaixo_na_queda         ; $4F58
    ; Notebook, p. 14 (PDF 017). Test the bit 6 that the notebook associates to the color of the lake.
    BIT $6,A                                         ; $4F5A
    JR Z,verificar_obstaculo_abaixo_na_queda         ; $4F5C
    XOR A                                            ; $4F5E
    LD ($4FA0),A                                     ; $4F5F

verificar_obstaculo_abaixo_na_queda:
    LD BC,$83                                        ; $4F62
    ADD HL,BC                                        ; $4F65
    LD A,(HL)                                        ; $4F66
    CP $8A                                           ; $4F67
    JR Z,iniciar_piscadas_da_morte                   ; $4F69
    CP $94                                           ; $4F6B
    JR Z,iniciar_piscadas_da_morte                   ; $4F6D
    CP $96                                           ; $4F6F
    JR Z,iniciar_piscadas_da_morte                   ; $4F71
    PUSH HL                                          ; $4F73
    CALL RESERVA_CARACTERES                          ; $4F74
    LD HL,(CARA)                                     ; $4F77
    LD C,$21                                         ; $4F7A
    ADD HL,BC                                        ; $4F7C
    LD (CARA),HL                                     ; $4F7D
    CALL imprimir_cara                               ; $4F80
    LD A,$7                                          ; $4F83
    CALL tempo_2                                     ; $4F85
    CALL apagar_cara                                 ; $4F88
    POP HL                                           ; $4F8B
    LD DE,$4E9E                                      ; $4F8C
    CALL IMPRIME_CARACTERES                          ; $4F8F
    LD HL,(CARA)                                     ; $4F92
    JR verificar_obstaculo_abaixo_na_queda           ; $4F95

desenhar_grupo_de_seis_celulas_do_cara:
    LD C,$2                                          ; $4F97  Draws a group of two rows of three cells.

iniciar_linha_do_grupo_do_cara:
    LD B,$3                                          ; $4F99

tratar_celula_do_cara:
    PUSH BC                                          ; $4F9B
    LD A,(DE)                                        ; $4F9C
    CP $0                                            ; $4F9D
    JR Z,avancar_celula_do_cara                      ; $4F9F
    LD B,A                                           ; $4FA1
    ; Notebook, p. 15 (PDF 018). Tests screen characters during character drawing.
    LD A,(HL)                                        ; $4FA2
    CP $0                                            ; $4FA3
    JR Z,PATCH_DESENHO_CARA                          ; $4FA5
    CP B                                             ; $4FA7

    ; Modified RAM code by 0x4ED0. The mode decides which two bytes will be executed here.
PATCH_DESENHO_CARA:
    JR NZ,iniciar_sequencia_de_morte                 ; $4FA8
    LD (HL),B                                        ; $4FAA

avancar_celula_do_cara:
    NOP                                              ; $4FAB
    INC HL                                           ; $4FAC
    INC DE                                           ; $4FAD
    POP BC                                           ; $4FAE
    DJNZ tratar_celula_do_cara                       ; $4FAF
    PUSH BC                                          ; $4FB1
    LD C,$1E                                         ; $4FB2  Add 30 to the three INC HL: move to the following line below.
    ADD HL,BC                                        ; $4FB4
    POP BC                                           ; $4FB5
    DEC C                                            ; $4FB6
    JR NZ,iniciar_linha_do_grupo_do_cara             ; $4FB7
    RET                                              ; $4FB9

iniciar_sequencia_de_morte:
    POP BC                                           ; $4FBA
    POP BC                                           ; $4FBB
    POP HL                                           ; $4FBC
    POP BC                                           ; $4FBD
    LD HL,$3601                                      ; $4FBE
    CALL alterar_retorno_no_desenho_do_cara          ; $4FC1
    CALL selecionar_grafico_do_cara                  ; $4FC4
    LD A,$70                                         ; $4FC7
    LD ($4FAA),A                                     ; $4FC9
    CALL restaurar_retorno_condicional_do_cara       ; $4FCC
    ADD HL,BC                                        ; $4FCF
    CALL RESERVA_CARACTERES                          ; $4FD0

iniciar_piscadas_da_morte:
    LD B,$F                                          ; $4FD3

piscar_cara_morto:
    PUSH BC                                          ; $4FD5
    ; Notebook, p. 16 (PDF 019). Controls blinking time in the death sequence.
    LD A,$A                                          ; $4FD6
    CALL tempo_2                                     ; $4FD8
    CALL imprimir_cara_e_carregar_posicao            ; $4FDB
    LD (HL),$95                                      ; $4FDE
    LD BC,$62                                        ; $4FE0
    ADD HL,BC                                        ; $4FE3
    LD A,$A                                          ; $4FE4
    CALL tempo_2                                     ; $4FE6
    LD DE,$4E9E                                      ; $4FE9
    CALL IMPRIME_CARACTERES                          ; $4FEC
    POP BC                                           ; $4FEF
    DJNZ piscar_cara_morto                           ; $4FF0
    LD A,$A                                          ; $4FF2
    LD ($4FA0),A                                     ; $4FF4
    CALL tempo_2                                     ; $4FF7
    LD A,(ONE)                                       ; $4FFA
    CP $0                                            ; $4FFD
    LD DE,MORTE_DIREITA                              ; $4FFF  First frame of the death characters to the right (pages 1–2).
    JR Z,iniciar_animacao_de_morte                   ; $5002
    LD DE,MORTE_ESQUERDA                             ; $5004  First frame of the death characters to the left.

iniciar_animacao_de_morte:
    LD B,$B                                          ; $5007

imprimir_quadro_de_morte:
    CALL IMPRIME_CARACTERES                          ; $5009
    LD A,$F                                          ; $500C
    CALL tempo_2                                     ; $500E
    LD A,(DE)                                        ; $5011
    CP $48                                           ; $5012  48 is the repeat marker of the death pictures.
    JR NZ,contar_quadros_de_morte                    ; $5014

recuar_para_primeiro_quadro_de_morte:
    DEC DE                                           ; $5016  Fall back 72 bytes, four frames of 18 bytes.
    DEC A                                            ; $5017
    JR NZ,recuar_para_primeiro_quadro_de_morte       ; $5018

contar_quadros_de_morte:
    DJNZ imprimir_quadro_de_morte                    ; $501A
    LD HL,(DOIS)                                     ; $501C
    LD DE,$317                                       ; $501F
    ADD HL,DE                                        ; $5022
    LD B,$1                                          ; $5023
    CALL decrementar_digitos_do_rodape               ; $5025
    LD HL,(D_FILE)                                   ; $5028
    ADD HL,DE                                        ; $502B
    INC B                                            ; $502C
    CALL decrementar_digitos_do_rodape               ; $502D
    LD A,$FF                                         ; $5030
    CALL tempo_2                                     ; $5032
    LD A,(THREE)                                     ; $5035
    CP $0                                            ; $5038
    JP NZ,fim_de_jogo                                ; $503A
    LD A,(HL)                                        ; $503D
    CP $9C                                           ; $503E
    JR Z,fim_de_jogo                                 ; $5040
    ; Notebook, p. 86 (PDF 090). Calls the two variants of the spiral CLS, 22 lines.
    CALL cls_espiral_invertido_22_linhas             ; $5042
    CALL cls_espiral_normal_22_linhas                ; $5045
    LD HL,(DOIS)                                     ; $5048
    LD BC,(MORTE_DO_CARA)                            ; $504B
    ADD HL,BC                                        ; $504F
    LD (CARA),HL                                     ; $5050
    LD A,(ZERO)                                      ; $5053
    LD (ONE),A                                       ; $5056
    XOR A                                            ; $5059
    LD (TWO),A                                       ; $505A
    LD (PRINT),A                                     ; $505D
    LD (BANDEIRA_PULO),A                             ; $5060
    CALL montar_tela_na_segunda_pagina               ; $5063
    LD A,$64                                         ; $5066
    CALL tempo_2                                     ; $5068
    CALL imprimir_cara                               ; $506B
    CALL trocar_paginas_de_video                     ; $506E
    LD A,$F                                          ; $5071
    CALL tempo_2                                     ; $5073

aguardar_tecla_apos_morte:
    LD A,(LAST_K)                                    ; $5076
    CP $FF                                           ; $5079
    JR Z,aguardar_tecla_apos_morte                   ; $507B
    JP atualizar_objetos_da_tela                     ; $507D
    ; $5080–$50BF: bytes of the RAM image.
    db $5D,$60,$64,$32,$5B,$5C,$32,$61,$66,$5E,$66,$FF,$67,$69,$5C,$6A
    db $6A,$60,$66,$65,$5C,$32,$6C,$64,$58,$32,$6B,$5C,$5A,$63,$58,$32
    db $67,$4A,$32,$61,$66,$5E,$58,$69,$FF,$66,$6C,$32,$3D,$60,$3D,$32
    db $67,$58,$69,$58,$32,$60,$65,$6A,$6B,$69,$6C,$5A,$66,$5C,$6A,$FF

fim_de_jogo:
    ; Notebook, p. 87 (PDF 091). Wait before printing “Game End”.
    LD A,$FF                                         ; $50C0
    CALL esperar_e_desativar_chamada_do_rodape       ; $50C2
    LD HL,(D_FILE)                                   ; $50C5
    LD BC,$21B                                       ; $50C8
    ADD HL,BC                                        ; $50CB
    LD DE,$5080                                      ; $50CC
    CALL imprimir_texto_com_pausa_por_caractere      ; $50CF
    LD BC,$2F                                        ; $50D2
    ADD HL,BC                                        ; $50D5
    INC DE                                           ; $50D6
    LD A,$C8                                         ; $50D7
    CALL tempo_2                                     ; $50D9
    CALL imprimir_texto_com_pausa_por_caractere      ; $50DC
    LD C,$29                                         ; $50DF
    ADD HL,BC                                        ; $50E1
    INC DE                                           ; $50E2
    LD A,$32                                         ; $50E3
    CALL tempo_2                                     ; $50E5
    CALL imprimir_texto_com_pausa_por_caractere      ; $50E8
    LD D,$2                                          ; $50EB

fim_de_jogo_recarregar_c:
    LD C,$FF                                         ; $50ED

fim_de_jogo_recarregar_b:
    LD B,$FF                                         ; $50EF

fim_de_jogo_ler_teclado:
    LD HL,(LAST_K)                                   ; $50F1
    LD A,L                                           ; $50F4
    CP $DF                                           ; $50F5
    JR NZ,fim_de_jogo_testar_outra_tecla             ; $50F7
    LD A,H                                           ; $50F9
    CP $F7                                           ; $50FA
    JP Z,MOSTRA_INSTRUCOES                           ; $50FC

fim_de_jogo_testar_outra_tecla:
    CP $FF                                           ; $50FF
    JP NZ,INICIO_JOGO_REAL                           ; $5101
    ; Notebook, p. 88 (PDF 092).
    DJNZ fim_de_jogo_ler_teclado                     ; $5104
    DEC C                                            ; $5106
    JR NZ,fim_de_jogo_recarregar_b                   ; $5107
    DEC D                                            ; $5109
    JR NZ,fim_de_jogo_recarregar_c                   ; $510A
    JP INICIO_DEMONSTRACAO                           ; $510C

trocar_paginas_de_video:
    LD HL,(DOIS)                                     ; $510F
    LD (D_FILE),HL                                   ; $5112
    PUSH HL                                          ; $5115
    CALL copiar_rodape_e_restaurar_pagina_normal     ; $5116
    LD (DOIS),HL                                     ; $5119
    POP HL                                           ; $511C
    LD (UM),HL                                       ; $511D
    RET                                              ; $5120

    ; Test entry of the generic design.
TESTA_TESOURO:
    ; Notebook, p. 17 (PDF 020). After death, note spiral CLS and demonstration test.
    ; Generic drawing entries: 5121 tests treasures, 5127 erases characters, 512D prints.
    ; excerpt installs different bytes in point 5150: JR NZ, LD B,0 or two NOPs.
    PUSH HL                                          ; $5121
    LD HL,$1A20                                      ; $5122  The routine records 20 1A in 5150 to test treasure (page 17).
    JR aplicar_modo_do_desenho_generico              ; $5125

    ; Clear entry of the generic design.
APAGA_CARACTERES:
    PUSH HL                                          ; $5127
    LD HL,$6                                         ; $5128  Record 06 00, or LD B.0, in delete mode.
    JR aplicar_modo_do_desenho_generico              ; $512B

    ; Printing input of the generic design.
IMPRIME_CARACTERES:
    PUSH HL                                          ; $512D
    LD HL,$0                                         ; $512E  Record 00 00, two NOPs, in print mode.
    XOR A                                            ; $5131
    LD ($5148),A                                     ; $5132  In printing, zeros the displacement of the JR in $5147 to draw the spaces as well.

aplicar_modo_do_desenho_generico:
    LD (PATCH_DESENHO_CARACTERES),HL                 ; $5135  Select the 5150 operation by writing its two bytes in RAM.
    POP HL                                           ; $5138
    PUSH HL                                          ; $5139
    PUSH BC                                          ; $513A
    LD A,(DE)                                        ; $513B
    LD B,A                                           ; $513C  First byte of a frame: width.
    INC DE                                           ; $513D
    LD A,(DE)                                        ; $513E
    LD C,A                                           ; $513F  Second byte of a painting: height.

iniciar_linha_do_desenho_generico:
    PUSH BC                                          ; $5140
    PUSH HL                                          ; $5141

tratar_celula_do_desenho_generico:
    PUSH BC                                          ; $5142
    INC DE                                           ; $5143
    LD A,(DE)                                        ; $5144
    CP $0                                            ; $5145  Test the ZX81 space character, $00.
    JR Z,avancar_coluna_do_desenho_generico          ; $5147  Testing and cleaning skip spaces. In print mode, the jump drops at $5149.
    ; Notebook, p. 18 (PDF 021). Screen cell test.
    LD B,A                                           ; $5149
    LD A,(HL)                                        ; $514A
    CP $0                                            ; $514B
    JR Z,PATCH_DESENHO_CARACTERES                    ; $514D
    CP B                                             ; $514F

    ; 0x5135 writes two bytes here. According to the input, runs JR NZ, LD B,0 or two NOPs.
PATCH_DESENHO_CARACTERES:
    JR NZ,sair_do_desenho_com_colisao                ; $5150
    LD (HL),B                                        ; $5152

avancar_coluna_do_desenho_generico:
    NOP                                              ; $5153
    INC HL                                           ; $5154
    LD A,(HL)                                        ; $5155
    CP $76                                           ; $5156
    JR NZ,contar_colunas_do_desenho_generico         ; $5158
    LD BC,$FFE0                                      ; $515A
    ADD HL,BC                                        ; $515D

contar_colunas_do_desenho_generico:
    POP BC                                           ; $515E
    DJNZ tratar_celula_do_desenho_generico           ; $515F
    POP HL                                           ; $5161  Recovers the initial column of the line already drawn.
    LD BC,$FFDF                                      ; $5162  −33 in the expanded video file: up a row, in the same column.
    ADD HL,BC                                        ; $5165
    POP BC                                           ; $5166
    DEC C                                            ; $5167
    JR NZ,iniciar_linha_do_desenho_generico          ; $5168
    JR finalizar_desenho_generico                    ; $516A

sair_do_desenho_com_colisao:
    POP BC                                           ; $516C
    POP HL                                           ; $516D
    POP BC                                           ; $516E

finalizar_desenho_generico:
    INC DE                                           ; $516F
    POP BC                                           ; $5170
    POP HL                                           ; $5171
    CALL restaurar_salto_sobre_espacos               ; $5172
    RET                                              ; $5175
    ; $5176–$526A: bytes of the RAM image.
    db $00,$00,$00,$80,$0D,$31,$5F,$35,$46,$4D,$31,$5F,$35,$4D,$35,$82
    db $05,$46,$31,$5F,$35,$46,$31,$5F,$35,$4D,$35,$81,$0D,$35,$46,$31
    db $5F,$36,$4D,$35,$4D,$35,$82,$05,$4D,$35,$4D,$35,$4D,$35,$4D,$35
    db $81,$0D,$35,$4D,$35,$31,$5F,$3D,$35,$4D,$35,$82,$05,$4D,$35,$35
    db $4D,$35,$4D,$3D,$35,$81,$0D,$35,$35,$4D,$35,$35,$4D,$35,$35,$82
    db $05,$4D,$3D,$35,$35,$4D,$3D,$35,$35,$81,$0D,$3D,$35,$35,$4D,$3D
    db $35,$35,$35,$82,$05,$35,$35,$4D,$3D,$3D,$35,$35,$35,$81,$0D,$3D
    db $3D,$3D,$35,$35,$35,$35,$35,$82,$05,$35,$35,$35,$35,$35,$35,$35
    db $35,$81,$0D,$3D,$3D,$3D,$25,$35,$35,$35,$35,$82,$05,$35,$35,$3D
    db $3D,$3D,$25,$35,$35,$81,$0D,$3D,$25,$35,$3D,$3D,$25,$35,$35,$82
    db $05,$3D,$3D,$25,$35,$3D,$3D,$25,$35,$81,$0D,$25,$35,$3D,$25,$35
    db $3D,$25,$35,$82,$05,$3D,$25,$35,$3D,$25,$3D,$3D,$25,$81,$0D,$25
    db $3D,$25,$3E,$3D,$25,$3D,$25,$82,$05,$3D,$25,$3D,$25,$3D,$25,$3D
    db $25,$81,$0D,$25,$32,$14,$3E,$32,$14,$3D,$25,$3D,$25,$82,$05,$32
    db $14,$3E,$25,$32,$14,$3E,$25,$3D,$25,$81,$0D,$2E,$25,$32,$14,$3D
    db $2E,$25,$3D,$25,$80

    ; Video position of the rope.
    ; Pp. 20–21. CORDA holds the display address, END_CORDA points to the data, CONTADOR_CORDA is
    ; the shift from the beginning of the page and OMO selects the direction of update.
CORDA:
    ; $526B–$526C: word
    dw $0000

    ; Pointer for the rope animation data.
END_CORDA:
    ; $526D–$526E: word
    dw $0000

    ; Displacement used to calculate the position of the rope.
CONTADOR_CORDA:
    ; $526F–$526F: byte
    db $00

    ; A sense of updating the rope and the counter.
OMO:
    ; $5270–$5270: byte
    db $00

    ; Rope entry to the second page.
DESENHA_CORDA_SEGUNDA_PAGINA:
    ; Notebook, p. 21 (PDF 024). The top half contains scratched boot. The bottom half
    ; starts at 5271 and calculates the position of the rope on the second page. At the normal screen entry on
    ; 527E, seven INC HL reach byte 8. Bit 2 indicates the presence of the rope.
    LD HL,(DOIS)                                     ; $5271  String on the second page: part of TWO (page 21).
    LD A,(CONTADOR_CORDA)                            ; $5274

calcular_coluna_da_corda:
    INC HL                                           ; $5277
    DEC A                                            ; $5278
    JR NZ,calcular_coluna_da_corda                   ; $5279
    LD (CORDA),HL                                    ; $527B

atualizar_corda_na_tela_normal:
    XOR A                                            ; $527E  Rope on normal screen: test byte 8, bit 2.
    LD ($536F),A                                     ; $527F
    LD HL,(LINHA_DADOS_TELAS)                        ; $5282
    INC HL                                           ; $5285
    INC HL                                           ; $5286
    INC HL                                           ; $5287
    INC HL                                           ; $5288
    INC HL                                           ; $5289
    INC HL                                           ; $528A
    INC HL                                           ; $528B
    LD A,(HL)                                        ; $528C
    BIT $2,A                                         ; $528D
    JR Z,desenhar_e_restaurar_glifo_da_corda         ; $528F
    LD A,$70                                         ; $5291
    LD ($536F),A                                     ; $5293

desenhar_e_restaurar_glifo_da_corda:
    CALL desenhar_segmentos_da_corda                 ; $5296
    LD A,$77                                         ; $5299
    LD ($536F),A                                     ; $529B
    LD A,(OMO)                                       ; $529E
    ; Notebook, p. 22 (PDF 025).
    CP B                                             ; $52A1
    JR Z,tratar_extremo_da_corda                     ; $52A2
    CALL recuar_ate_marcador_da_corda                ; $52A4
    RES $7,A                                         ; $52A7
    CP B                                             ; $52A9
    JR Z,inverter_sentido_da_corda                   ; $52AA
    CALL recuar_ate_marcador_da_corda                ; $52AC
    RES $7,A                                         ; $52AF
    CP B                                             ; $52B1
    JR NZ,guardar_proximo_passo_da_corda             ; $52B2
    XOR A                                            ; $52B4
    CALL guardar_estado_e_ajustar_posicao_da_corda   ; $52B5
    JR guardar_proximo_passo_da_corda                ; $52B8

tratar_extremo_da_corda:
    LD A,(DE)                                        ; $52BA
    RES $7,A                                         ; $52BB
    CP B                                             ; $52BD
    JR NZ,guardar_proximo_passo_da_corda             ; $52BE
    INC A                                            ; $52C0
    LD (OMO),A                                       ; $52C1
    INC A                                            ; $52C4
    LD ($52E8),A                                     ; $52C5
    CALL recuar_ate_marcador_da_corda                ; $52C8
    CALL recuar_ate_marcador_da_corda                ; $52CB
    JR guardar_proximo_passo_da_corda                ; $52CE

inverter_sentido_da_corda:
    XOR A                                            ; $52D0
    LD (OMO),A                                       ; $52D1
    INC A                                            ; $52D4
    LD ($52E8),A                                     ; $52D5

procurar_marcador_da_corda:
    INC DE                                           ; $52D8
    LD A,(DE)                                        ; $52D9
    BIT $7,A                                         ; $52DA
    ; Notebook, p. 23 (PDF 026).
    JR Z,procurar_marcador_da_corda                  ; $52DC

guardar_proximo_passo_da_corda:
    INC DE                                           ; $52DE
    LD (END_CORDA),DE                                ; $52DF
    DEC DE                                           ; $52E3
    LD A,(DE)                                        ; $52E4
    RES $7,A                                         ; $52E5
    CP $1                                            ; $52E7
    CALL NZ,ajustar_posicao_da_corda                 ; $52E9
    JR testar_corda_no_registro_da_tela              ; $52EC

guardar_estado_e_ajustar_posicao_da_corda:
    LD ($52E8),A                                     ; $52EE

ajustar_posicao_da_corda:
    LD HL,(CORDA)                                    ; $52F1
    INC HL                                           ; $52F4
    LD A,(CONTADOR_CORDA)                            ; $52F5
    LD C,A                                           ; $52F8
    INC C                                            ; $52F9
    LD A,(OMO)                                       ; $52FA
    CP B                                             ; $52FD
    CALL ajustar_corda_se_posicao_diferente          ; $52FE
    RET                                              ; $5301
    ; $5302–$5304: bytes of the RAM image.
    db $00,$00,$00

testar_corda_no_registro_da_tela:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5305
    INC HL                                           ; $5308
    INC HL                                           ; $5309
    INC HL                                           ; $530A
    INC HL                                           ; $530B
    INC HL                                           ; $530C
    INC HL                                           ; $530D
    INC HL                                           ; $530E
    LD A,(HL)                                        ; $530F
    BIT $2,A                                         ; $5310
    RET Z                                            ; $5312

desenhar_corda_e_testar_cara:
    CALL desenhar_segmentos_da_corda                 ; $5313
    LD A,(TWO)                                       ; $5316
    CP $2                                            ; $5319
    RET Z                                            ; $531B
    DEC HL                                           ; $531C
    LD A,(HL)                                        ; $531D
    CP B                                             ; $531E
    JR NZ,alinhar_cara_a_esquerda_da_corda           ; $531F
    DEC HL                                           ; $5321
    LD A,(HL)                                        ; $5322
    ; Notebook, p. 24 (PDF 027). Continuation of tests around the rope.
    CP B                                             ; $5323
    JR NZ,guardar_posicao_na_corda_para_direita      ; $5324
    INC HL                                           ; $5326
    INC HL                                           ; $5327
    INC HL                                           ; $5328
    LD A,(HL)                                        ; $5329
    CP B                                             ; $532A
    JR NZ,alinhar_cara_a_direita_da_corda            ; $532B
    INC HL                                           ; $532D
    LD A,(HL)                                        ; $532E
    CP B                                             ; $532F
    JR NZ,guardar_posicao_na_corda_para_esquerda     ; $5330
    RET                                              ; $5332

alinhar_cara_a_esquerda_da_corda:
    DEC HL                                           ; $5333

guardar_posicao_na_corda_para_direita:
    PUSH HL                                          ; $5334
    XOR A                                            ; $5335
    JR prender_cara_na_corda                         ; $5336

alinhar_cara_a_direita_da_corda:
    INC HL                                           ; $5338

guardar_posicao_na_corda_para_esquerda:
    PUSH HL                                          ; $5339

prender_cara_na_corda:
    PUSH AF                                          ; $533A
    CALL apagar_cara                                 ; $533B
    POP AF                                           ; $533E
    POP HL                                           ; $533F
    LD (ONE),A                                       ; $5340
    LD (CARA),HL                                     ; $5343
    LD A,$2                                          ; $5346
    LD (TWO),A                                       ; $5348
    XOR A                                            ; $534B
    LD (PRINT),A                                     ; $534C
    CALL imprimir_cara                               ; $534F
    JR desenhar_corda_e_testar_cara                  ; $5352

desenhar_segmentos_da_corda:
    LD HL,(CORDA)                                    ; $5354
    LD DE,(END_CORDA)                                ; $5357
    ; Notebook, p. 25 (PDF 028). Read a byte of the shape of the rope and isolate the high nibble.
    LD BC,$21                                        ; $535B
    LD A,(DE)                                        ; $535E

interpretar_deslocamento_do_segmento:
    AND $F0                                          ; $535F
    CALL decodificar_passo_da_corda                  ; $5361
    LD A,(DE)                                        ; $5364
    AND $F                                           ; $5365
    BIT $3,A                                         ; $5367
    JR Z,escrever_glifo_da_corda                     ; $5369
    RES $3,A                                         ; $536B
    ADD A,$80                                        ; $536D

escrever_glifo_da_corda:
    LD (HL),A                                        ; $536F
    INC DE                                           ; $5370
    LD A,(DE)                                        ; $5371
    BIT $7,A                                         ; $5372
    JR Z,interpretar_deslocamento_do_segmento        ; $5374
    RET                                              ; $5376

recuar_ate_marcador_da_corda:
    DEC DE                                           ; $5377
    LD A,(DE)                                        ; $5378
    BIT $7,A                                         ; $5379
    JR Z,recuar_ate_marcador_da_corda                ; $537B
    RET                                              ; $537D

decodificar_passo_da_corda:
    CP B                                             ; $537E
    RET Z                                            ; $537F
    CP $10                                           ; $5380
    JR NZ,corda_testar_diagonal_direita              ; $5382
    INC HL                                           ; $5384
    RET                                              ; $5385

corda_testar_diagonal_direita:
    CP $20                                           ; $5386
    JR NZ,corda_testar_passo_vertical_ou_esquerdo    ; $5388
    INC HL                                           ; $538A

corda_descer_linha:
    ADD HL,BC                                        ; $538B
    RET                                              ; $538C

corda_testar_passo_vertical_ou_esquerdo:
    ; Notebook, p. 26 (PDF 029). Decodes the step of the drawing of the rope.
    CP $30                                           ; $538D
    JR Z,corda_descer_linha                          ; $538F
    CP $40                                           ; $5391
    JR NZ,corda_recuar_coluna                        ; $5393
    ADD HL,BC                                        ; $5395

corda_recuar_coluna:
    DEC HL                                           ; $5396
    RET                                              ; $5397
    ; $5398–$53AB: bytes of the RAM image.
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    db $00,$00,$00,$00

    ; Initializes and draws the four creature slots.
DESENHA_CRIATURAS:
    LD HL,$5399                                      ; $53AC
    LD B,$4                                          ; $53AF

zerar_posicoes_das_criaturas:
    LD (HL),$0                                       ; $53B1
    INC HL                                           ; $53B3
    INC HL                                           ; $53B4
    INC HL                                           ; $53B5
    INC HL                                           ; $53B6
    DJNZ zerar_posicoes_das_criaturas                ; $53B7
    ; Notebook, p. 27 (PDF 030). Calculates the creature drawing position on the second page.
    LD HL,(DOIS)                                     ; $53B9
    LD BC,$18D                                       ; $53BC
    ADD HL,BC                                        ; $53BF
    LD BC,(LINHA_DADOS_TELAS)                        ; $53C0  BC starts at the first byte of the screen record (page 27–28).
    PUSH HL                                          ; $53C4
    CALL testar_tipo_e_posicionar_criatura           ; $53C5
    JR Z,preparar_segunda_criatura_superior          ; $53C8
    LD ($5398),HL                                    ; $53CA
    LD ($539A),DE                                    ; $53CD
    CALL IMPRIME_CARACTERES                          ; $53D1

preparar_segunda_criatura_superior:
    POP HL                                           ; $53D4
    INC BC                                           ; $53D5  Advance to the second slot in the upper region.
    PUSH HL                                          ; $53D6
    CALL testar_tipo_e_posicionar_criatura           ; $53D7
    JR Z,preparar_regiao_inferior_das_criaturas      ; $53DA
    LD ($539C),HL                                    ; $53DC
    LD ($539E),DE                                    ; $53DF
    CALL IMPRIME_CARACTERES                          ; $53E3

preparar_regiao_inferior_das_criaturas:
    POP HL                                           ; $53E6
    LD DE,$129                                       ; $53E7  Move the source to the lower region.
    ADD HL,DE                                        ; $53EA
    INC BC                                           ; $53EB
    PUSH BC                                          ; $53EC
    INC BC                                           ; $53ED
    INC BC                                           ; $53EE
    INC BC                                           ; $53EF
    INC BC                                           ; $53F0
    INC BC                                           ; $53F1
    INC BC                                           ; $53F2
    PUSH HL                                          ; $53F3
    CALL testar_tipo_e_posicionar_criatura           ; $53F4
    JR Z,preparar_segunda_criatura_inferior          ; $53F7
    LD ($53A0),HL                                    ; $53F9
    LD ($53A2),DE                                    ; $53FC
    CALL IMPRIME_CARACTERES                          ; $5400

preparar_segunda_criatura_inferior:
    POP HL                                           ; $5403
    INC BC                                           ; $5404
    CALL testar_tipo_e_posicionar_criatura           ; $5405
    ; Notebook, p. 28 (PDF 031). Saves address of the fourth creature and comments the two nibbles of the
    ; byte.
    JR Z,guardar_movimentos_das_duas_regioes         ; $5408
    LD ($53A4),HL                                    ; $540A
    LD ($53A6),DE                                    ; $540D
    CALL IMPRIME_CARACTERES                          ; $5411

guardar_movimentos_das_duas_regioes:
    POP BC                                           ; $5414
    LD A,(BC)                                        ; $5415  Byte 3 provides the two motion selectors (pages 1-A and 29).
    CALL selecionar_movimento_das_criaturas_superiores ; $5416
    LD ($53A8),HL                                    ; $5419
    LD A,(BC)                                        ; $541C
    CALL selecionar_movimento_pelo_nibble_baixo      ; $541D
    LD ($53AA),HL                                    ; $5420
    RET                                              ; $5423

testar_tipo_e_posicionar_criatura:
    LD A,(BC)                                        ; $5424
    AND $F                                           ; $5425  Low Nibble: type of creature, from 0 to 15 (page 1-A and 133).
    CP $0                                            ; $5427
    RET Z                                            ; $5429  Type zero leaves the slot empty.
    LD DE,$5FFF                                      ; $542A  Base of the creature character table (page 89).

contar_tipos_ate_a_criatura:
    DEC A                                            ; $542D
    JR Z,ler_nibble_de_posicao_da_criatura           ; $542E
    PUSH AF                                          ; $5430

procurar_separador_ret_z:
    INC DE                                           ; $5431
    LD A,(DE)                                        ; $5432
    CP $C8                                           ; $5433  C8 separates the types in the table of creatures.
    JR NZ,procurar_separador_ret_z                   ; $5435
    INC DE                                           ; $5437
    POP AF                                           ; $5438
    JR contar_tipos_ate_a_criatura                   ; $5439

ler_nibble_de_posicao_da_criatura:
    LD A,(BC)                                        ; $543B
    AND $F0                                          ; $543C  High Nibble: horizontal position of creature.
    RRC A                                            ; $543E
    RRC A                                            ; $5440
    RRC A                                            ; $5442
    RRC A                                            ; $5444
    INC A                                            ; $5446

avancar_duas_colunas_por_posicao:
    DEC A                                            ; $5447
    JR Z,finalizar_posicionamento_da_criatura        ; $5448
    INC HL                                           ; $544A  Each horizontal position corresponds to two columns.
    INC HL                                           ; $544B
    JR avancar_duas_colunas_por_posicao              ; $544C

finalizar_posicionamento_da_criatura:
    CP D                                             ; $544E
    RET                                              ; $544F

selecionar_movimento_das_criaturas_superiores:
    ; Notebook, p. 29 (PDF 032). Rotation to select the nibble of movements.
    RRC A                                            ; $5450  Four rotations bring the movement of the creatures superior to the low nibble.
    RRC A                                            ; $5452
    RRC A                                            ; $5454
    RRC A                                            ; $5456

selecionar_movimento_pelo_nibble_baixo:
    AND $F                                           ; $5458  The low nibble selects the movement of the lower creatures.
    NOP                                              ; $545A
    NOP                                              ; $545B
    INC A                                            ; $545C
    LD HL,$6349                                      ; $545D  Base of the table of movements (page 91–92).

contar_sequencias_de_movimento:
    DEC A                                            ; $5460
    RET Z                                            ; $5461
    PUSH AF                                          ; $5462

procurar_terminador_de_movimento_ret:
    INC HL                                           ; $5463
    LD A,(HL)                                        ; $5464
    CP $C9                                           ; $5465  C9 is the delimiter of movement in the table.
    JR NZ,procurar_terminador_de_movimento_ret       ; $5467
    INC HL                                           ; $5469
    INC HL                                           ; $546A
    POP AF                                           ; $546B
    JR contar_sequencias_de_movimento                ; $546C

atualizar_as_quatro_criaturas:
    LD HL,($5398)                                    ; $546E
    LD A,H                                           ; $5471
    CP $0                                            ; $5472
    JR Z,atualizar_segunda_criatura_superior         ; $5474
    LD DE,($539A)                                    ; $5476
    LD BC,($53A8)                                    ; $547A
    CALL apagar_e_mover_criatura                     ; $547E
    LD ($5398),HL                                    ; $5481
    LD ($539A),DE                                    ; $5484
    CALL IMPRIME_CARACTERES                          ; $5488

atualizar_segunda_criatura_superior:
    LD HL,($539C)                                    ; $548B
    LD A,H                                           ; $548E
    CP $0                                            ; $548F
    ; Notebook, p. 30 (PDF 033). Continuation of the movement of creatures.
    JR Z,atualizar_primeira_criatura_inferior        ; $5491
    LD DE,($539E)                                    ; $5493
    LD BC,($53A8)                                    ; $5497
    CALL apagar_e_mover_criatura                     ; $549B
    LD ($539C),HL                                    ; $549E
    LD ($539E),DE                                    ; $54A1
    CALL IMPRIME_CARACTERES                          ; $54A5

atualizar_primeira_criatura_inferior:
    LD ($53A8),BC                                    ; $54A8
    LD HL,($53A0)                                    ; $54AC
    LD A,H                                           ; $54AF
    CP $0                                            ; $54B0
    JR Z,atualizar_segunda_criatura_inferior         ; $54B2
    LD DE,($53A2)                                    ; $54B4
    LD BC,($53AA)                                    ; $54B8
    CALL apagar_e_mover_criatura                     ; $54BC
    LD ($53A0),HL                                    ; $54BF
    LD ($53A2),DE                                    ; $54C2
    CALL IMPRIME_CARACTERES                          ; $54C6

atualizar_segunda_criatura_inferior:
    LD HL,($53A4)                                    ; $54C9
    LD A,H                                           ; $54CC
    CP $0                                            ; $54CD
    JR Z,guardar_movimento_da_regiao_inferior        ; $54CF
    LD DE,($53A6)                                    ; $54D1
    LD BC,($53AA)                                    ; $54D5
    CALL apagar_e_mover_criatura                     ; $54D9
    LD ($53A4),HL                                    ; $54DC
    LD ($53A6),DE                                    ; $54DF
    CALL IMPRIME_CARACTERES                          ; $54E3

guardar_movimento_da_regiao_inferior:
    LD ($53AA),BC                                    ; $54E6
    RET                                              ; $54EA

apagar_e_mover_criatura:
    LD A,(BC)                                        ; $54EB
    ; Notebook, p. 31 (PDF 034). Test to draw the creature.
    CP $0                                            ; $54EC
    JR NZ,apagar_criatura_antes_de_mover             ; $54EE
    CALL IMPRIME_CARACTERES                          ; $54F0
    JR ler_deslocamento_da_criatura                  ; $54F3

apagar_criatura_antes_de_mover:
    CALL APAGA_CARACTERES                            ; $54F5

ler_deslocamento_da_criatura:
    LD A,(BC)                                        ; $54F8
    PUSH BC                                          ; $54F9
    LD B,$0                                          ; $54FA
    LD C,A                                           ; $54FC
    CP $64                                           ; $54FD
    JR C,aplicar_deslocamento_da_criatura            ; $54FF
    DEC B                                            ; $5501

aplicar_deslocamento_da_criatura:
    ADD HL,BC                                        ; $5502
    POP BC                                           ; $5503
    LD A,(BC)                                        ; $5504
    CP $DF                                           ; $5505
    JR Z,avancar_depois_do_controle_do_quadro        ; $5507
    CP $0                                            ; $5509
    JR Z,avancar_depois_do_controle_do_quadro        ; $550B
    CP $21                                           ; $550D
    JR Z,avancar_depois_do_controle_do_quadro        ; $550F
    CP $DE                                           ; $5511
    JR Z,tratar_movimento_para_esquerda              ; $5513
    CP $FF                                           ; $5515
    JR Z,tratar_movimento_para_esquerda              ; $5517
    CP $20                                           ; $5519
    JR Z,tratar_movimento_para_esquerda              ; $551B
    LD A,(HL)                                        ; $551D
    CP $76                                           ; $551E
    JR NZ,testar_direcao_do_quadro_da_criatura       ; $5520
    PUSH BC                                          ; $5522
    ; Notebook, p. 32 (PDF 035). Displacement of -32 on screen page.
    LD BC,$FFE0                                      ; $5523
    ADD HL,BC                                        ; $5526
    POP BC                                           ; $5527

testar_direcao_do_quadro_da_criatura:
    LD A,(DE)                                        ; $5528
    BIT $7,A                                         ; $5529
    JR NZ,avancar_depois_do_controle_do_quadro       ; $552B

avancar_quadro_na_direcao_direita:
    INC DE                                           ; $552D
    DEC A                                            ; $552E
    JR NZ,avancar_quadro_na_direcao_direita          ; $552F
    JR testar_fim_da_animacao_da_criatura            ; $5531

tratar_movimento_para_esquerda:
    LD A,(HL)                                        ; $5533
    CP $76                                           ; $5534
    JR NZ,testar_direcao_esquerda_do_quadro          ; $5536
    PUSH BC                                          ; $5538
    LD BC,$20                                        ; $5539
    ADD HL,BC                                        ; $553C
    POP BC                                           ; $553D

testar_direcao_esquerda_do_quadro:
    LD A,(DE)                                        ; $553E
    BIT $7,A                                         ; $553F
    JR Z,avancar_depois_do_controle_do_quadro        ; $5541
    RES $7,A                                         ; $5543

recuar_para_quadro_da_criatura:
    DEC DE                                           ; $5545
    DEC A                                            ; $5546
    JR NZ,recuar_para_quadro_da_criatura             ; $5547
    DEC DE                                           ; $5549

avancar_depois_do_controle_do_quadro:
    INC DE                                           ; $554A

testar_fim_da_animacao_da_criatura:
    LD A,(DE)                                        ; $554B
    CP $C9                                           ; $554C
    JR NZ,avancar_passo_de_movimento_da_criatura     ; $554E
    INC DE                                           ; $5550
    LD A,(DE)                                        ; $5551

rebobinar_animacao_da_criatura:
    ; Notebook, p. 33 (PDF 036)
    DEC DE                                           ; $5552
    DEC A                                            ; $5553
    JR NZ,rebobinar_animacao_da_criatura             ; $5554

avancar_passo_de_movimento_da_criatura:
    INC BC                                           ; $5556
    LD A,(BC)                                        ; $5557
    CP $C9                                           ; $5558
    RET NZ                                           ; $555A
    INC BC                                           ; $555B
    LD A,(BC)                                        ; $555C

rebobinar_sequencia_de_movimento:
    DEC BC                                           ; $555D
    DEC A                                            ; $555E
    JR NZ,rebobinar_sequencia_de_movimento           ; $555F
    RET                                              ; $5561
    ; $5562–$5585: bytes of the RAM image.
    db $03,$70,$35,$57,$0D,$DC,$D5,$55,$37,$37,$55,$55,$DC,$0D,$55,$D5
    db $70,$03,$57,$35,$C0,$00,$5C,$CD,$00,$00,$73,$73,$00,$C0,$CD,$5C
    db $C9,$00,$00,$00

desenhar_lago_na_segunda_pagina:
    ; Notebook, p. 34 (PDF 037). Test on the second page. Three increments reach the fourth byte,
    ; The one from the lake.
    LD HL,(LINHA_DADOS_TELAS)                        ; $5586
    INC HL                                           ; $5589
    INC HL                                           ; $558A
    INC HL                                           ; $558B
    LD A,(HL)                                        ; $558C  Byte 4: Lake and treasure (pages 1-A, 34 and 48-A).
    BIT $7,A                                         ; $558D  Bit 7 clear: no lake.
    RET Z                                            ; $558F
    LD HL,(DOIS)                                     ; $5590
    LD BC,$1F0                                       ; $5593
    BIT $5,A                                         ; $5596  Clean Bit 5 puts the lake on top; on, down.
    JR Z,selecionar_cor_de_fundo_do_lago             ; $5598
    LD BC,$253                                       ; $559A

selecionar_cor_de_fundo_do_lago:
    ADD HL,BC                                        ; $559D
    BIT $6,A                                         ; $559E  Bit 6 chooses grey or black lake.
    LD D,$8                                          ; $55A0  Character of the gray lake.
    JR Z,preencher_celula_do_lago                    ; $55A2
    LD D,$80                                         ; $55A4  Black lake character.

preencher_celula_do_lago:
    LD (HL),D                                        ; $55A6
    INC HL                                           ; $55A7
    LD A,(HL)                                        ; $55A8
    CP $76                                           ; $55A9
    JR NZ,preencher_celula_do_lago                   ; $55AB
    INC HL                                           ; $55AD
    LD A,(HL)                                        ; $55AE
    CP $8A                                           ; $55AF
    JR NZ,preencher_celula_do_lago                   ; $55B1
    LD HL,(DOIS)                                     ; $55B3
    JR testar_lago_e_desenhar_ondas                  ; $55B6

ondas_do_lago_na_tela_normal:
    LD HL,(D_FILE)                                   ; $55B8

testar_lago_e_desenhar_ondas:
    LD DE,(LINHA_DADOS_TELAS)                        ; $55BB
    INC DE                                           ; $55BF
    INC DE                                           ; $55C0
    INC DE                                           ; $55C1
    LD A,(DE)                                        ; $55C2
    BIT $7,A                                         ; $55C3
    ; Notebook, p. 35 (PDF 038). Continuation of the lake.
    ; daqui».
    RET Z                                            ; $55C5
    LD BC,$1AE                                       ; $55C6
    BIT $5,A                                         ; $55C9
    JR Z,guardar_atributos_do_lago                   ; $55CB
    LD BC,$211                                       ; $55CD

guardar_atributos_do_lago:
    LD ($5585),A                                     ; $55D0
    ADD HL,BC                                        ; $55D3
    LD B,$4                                          ; $55D4

iniciar_grupo_de_ondas:
    PUSH BC                                          ; $55D6
    LD C,$2                                          ; $55D7
    LD DE,($5583)                                    ; $55D9

desenhar_par_de_bytes_de_onda:
    CALL desenhar_quatro_celulas_de_onda             ; $55DD
    CALL desenhar_quatro_celulas_de_onda             ; $55E0
    PUSH BC                                          ; $55E3
    LD C,$19                                         ; $55E4
    ADD HL,BC                                        ; $55E6
    POP BC                                           ; $55E7
    DEC C                                            ; $55E8
    JR NZ,desenhar_par_de_bytes_de_onda              ; $55E9
    LD BC,$FFC6                                      ; $55EB
    ADD HL,BC                                        ; $55EE
    POP BC                                           ; $55EF
    DJNZ iniciar_grupo_de_ondas                      ; $55F0
    LD A,(DE)                                        ; $55F2
    CP $C9                                           ; $55F3
    JR NZ,guardar_quadro_das_ondas                   ; $55F5
    LD DE,$5562                                      ; $55F7

guardar_quadro_das_ondas:
    LD ($5583),DE                                    ; $55FA
    RET                                              ; $55FE

desenhar_quatro_celulas_de_onda:
    LD B,$4                                          ; $55FF

decodificar_par_de_bits_da_onda:
    LD A,(DE)                                        ; $5601
    ; Notebook, p. 36 (PDF 039). Wheel and record the drawing byte.
    RLC A                                            ; $5602
    RLC A                                            ; $5604
    LD (DE),A                                        ; $5606
    AND $F                                           ; $5607
    RES $2,A                                         ; $5609
    RES $3,A                                         ; $560B
    CP $0                                            ; $560D
    JR NZ,selecionar_glifo_da_onda_tipo_um           ; $560F
    XOR A                                            ; $5611
    JR testar_celula_antes_de_escrever_onda          ; $5612

selecionar_glifo_da_onda_tipo_um:
    CP $1                                            ; $5614
    JR NZ,selecionar_glifo_da_onda_tipo_dois         ; $5616
    LD A,($5585)                                     ; $5618
    BIT $6,A                                         ; $561B
    LD A,$8                                          ; $561D
    JR Z,testar_celula_antes_de_escrever_onda        ; $561F
    LD A,$80                                         ; $5621
    JR testar_celula_antes_de_escrever_onda          ; $5623

selecionar_glifo_da_onda_tipo_dois:
    LD A,($5585)                                     ; $5625
    BIT $6,A                                         ; $5628
    LD A,$9                                          ; $562A
    JR Z,testar_celula_antes_de_escrever_onda        ; $562C
    LD A,$83                                         ; $562E

testar_celula_antes_de_escrever_onda:
    PUSH AF                                          ; $5630
    LD A,($5585)                                     ; $5631
    BIT $6,A                                         ; $5634
    LD A,(HL)                                        ; $5636
    JR NZ,preservar_chao_cinza_durante_onda          ; $5637
    CP $80                                           ; $5639
    JR Z,avancar_celula_da_onda                      ; $563B

preservar_chao_cinza_durante_onda:
    CP $88                                           ; $563D
    ; Notebook, p. 37 (PDF 040). Continuation of the drawing code.
    JR Z,avancar_celula_da_onda                      ; $563F
    POP AF                                           ; $5641
    PUSH AF                                          ; $5642
    LD (HL),A                                        ; $5643

avancar_celula_da_onda:
    POP AF                                           ; $5644
    INC HL                                           ; $5645
    DJNZ decodificar_par_de_bits_da_onda             ; $5646
    INC DE                                           ; $5648
    RET                                              ; $5649
    ; $564A–$564E: bytes of the RAM image.
    db $00,$00,$00,$00,$00

desenhar_tesouro_disponivel:
    XOR A                                            ; $564F
    LD ($564E),A                                     ; $5650
    LD HL,(LINHA_DADOS_TELAS)                        ; $5653
    INC HL                                           ; $5656
    INC HL                                           ; $5657
    INC HL                                           ; $5658
    LD A,(HL)                                        ; $5659
    BIT $4,A                                         ; $565A  Byte 4, bit 4: treasure already collected (page 48-A).
    RET NZ                                           ; $565C
    AND $F                                           ; $565D
    RES $3,A                                         ; $565F  Isolates the type of treasure in bits 2–0.
    CP $0                                            ; $5661
    RET Z                                            ; $5663  Type zero: no treasure.
    LD ($564E),A                                     ; $5664
    ; Notebook, p. 38 (PDF 041). Loads the address of the characters of the first treasure.
    LD DE,$64AA                                      ; $5667  Base of the characters of the first treasure (p. 38).

contar_tipos_de_tesouro:
    DEC A                                            ; $566A
    JR Z,guardar_grafico_e_posicionar_tesouro        ; $566B
    LD B,$C                                          ; $566D

avancar_doze_bytes_por_tesouro:
    INC DE                                           ; $566F
    DJNZ avancar_doze_bytes_por_tesouro              ; $5670
    JR contar_tipos_de_tesouro                       ; $5672
    ; $5674–$5675: bytes of the RAM image.
    db $00,$00

guardar_grafico_e_posicionar_tesouro:
    LD ($564A),DE                                    ; $5676
    LD A,(HL)                                        ; $567A
    LD HL,(DOIS)                                     ; $567B
    LD BC,$1A7                                       ; $567E
    BIT $3,A                                         ; $5681  Byte 4, bit 3: treasure on top if zero, below if one.
    JR Z,guardar_posicao_e_imprimir_tesouro          ; $5683
    LD BC,$2D0                                       ; $5685

guardar_posicao_e_imprimir_tesouro:
    ADD HL,BC                                        ; $5688
    LD ($564C),HL                                    ; $5689
    CALL IMPRIME_CARACTERES                          ; $568C
    RET                                              ; $568F

testar_e_coletar_tesouro:
    LD A,($564E)                                     ; $5690
    CP $0                                            ; $5693
    RET Z                                            ; $5695
    LD B,A                                           ; $5696
    LD HL,($564C)                                    ; $5697
    LD DE,($564A)                                    ; $569A
    CALL TESTA_TESOURO                               ; $569E  Tests if the character has reached the treasure.
    RET Z                                            ; $56A1
    XOR A                                            ; $56A2
    LD ($564E),A                                     ; $56A3
    LD DE,($564A)                                    ; $56A6
    ; Notebook, p. 39 (PDF 042). Delete the characters and reach the byte of the treasure.
    CALL APAGA_CARACTERES                            ; $56AA
    LD HL,(LINHA_DADOS_TELAS)                        ; $56AD
    INC HL                                           ; $56B0
    INC HL                                           ; $56B1
    INC HL                                           ; $56B2
    LD A,(HL)                                        ; $56B3
    SET $4,A                                         ; $56B4  Mark the treasure as collected in the screen log.
    LD (HL),A                                        ; $56B6
    PUSH BC                                          ; $56B7
    CALL imprimir_cara                               ; $56B8
    POP BC                                           ; $56BB
    LD HL,(D_FILE)                                   ; $56BC
    LD DE,$301                                       ; $56BF
    ADD HL,DE                                        ; $56C2
    PUSH BC                                          ; $56C3
    CALL incrementar_digitos_do_rodape               ; $56C4
    POP BC                                           ; $56C7
    LD HL,(DOIS)                                     ; $56C8
    ADD HL,DE                                        ; $56CB
    CALL incrementar_digitos_do_rodape               ; $56CC
    RET                                              ; $56CF
    ; $56D0–$56F1: bytes of the RAM image.
    db $04,$08,$03,$01,$03,$01,$83,$04,$83,$04,$05,$80,$05,$05,$03,$01
    db $03,$01,$83,$04,$83,$04,$05,$80,$05,$05,$03,$01,$03,$01,$83,$04
    db $83,$04

paredes_comuns_na_segunda_pagina:
    LD HL,(DOIS)                                     ; $56F2
    JR ler_byte_e_desenhar_paredes_comuns            ; $56F5

paredes_comuns_na_tela_normal:
    LD HL,(D_FILE)                                   ; $56F7

ler_byte_e_desenhar_paredes_comuns:
    LD BC,(LINHA_DADOS_TELAS)                        ; $56FA
    INC BC                                           ; $56FE
    INC BC                                           ; $56FF
    INC BC                                           ; $5700
    INC BC                                           ; $5701
    INC BC                                           ; $5702
    LD DE,$18E                                       ; $5703
    ADD HL,DE                                        ; $5706
    ; Notebook, p. 40 (PDF 043). Loads the base of the wall characters.
    LD DE,$56D0                                      ; $5707
    PUSH DE                                          ; $570A
    LD A,(BC)                                        ; $570B
    BIT $3,A                                         ; $570C
    JR Z,testar_parede_superior_direita              ; $570E
    CALL IMPRIME_CARACTERES                          ; $5710

testar_parede_superior_direita:
    LD DE,$1A                                        ; $5713
    ADD HL,DE                                        ; $5716
    POP DE                                           ; $5717
    PUSH DE                                          ; $5718
    LD A,(BC)                                        ; $5719
    BIT $2,A                                         ; $571A
    JR Z,testar_parede_inferior_esquerda             ; $571C
    CALL IMPRIME_CARACTERES                          ; $571E

testar_parede_inferior_esquerda:
    LD DE,$10F                                       ; $5721
    ADD HL,DE                                        ; $5724
    POP DE                                           ; $5725
    PUSH DE                                          ; $5726
    LD A,(BC)                                        ; $5727
    BIT $1,A                                         ; $5728
    JR Z,testar_parede_inferior_direita              ; $572A
    CALL IMPRIME_CARACTERES                          ; $572C

testar_parede_inferior_direita:
    LD DE,$1A                                        ; $572F
    ADD HL,DE                                        ; $5732
    POP DE                                           ; $5733
    LD A,(BC)                                        ; $5734
    BIT $0,A                                         ; $5735
    RET Z                                            ; $5737
    CALL IMPRIME_CARACTERES                          ; $5738
    RET                                              ; $573B

    ; Pointer for the elevator characters.
MAL:
    ; $573C–$573D: word
    dw $0000

    ; Unlike zero when the character's in the elevator.
BANDEIRA_ELEVADOR:
    ; $573E–$573E: byte
    db $00
    ; $573F–$5741: bytes of the RAM image.
    db $94,$96,$94  ; elevator characters │⟨inv:=⟩⟨inv:-⟩⟨inv:=⟩│

    ; Initialize the elevator and draw on the second page.
DESENHA_ELEVADOR_SEGUNDA_PAGINA:
    XOR A                                            ; $5742
    LD (BANDEIRA_ELEVADOR),A                         ; $5743
    LD HL,$573F                                      ; $5746
    LD (MAL),HL                                      ; $5749
    LD HL,(DOIS)                                     ; $574C
    JR testar_presenca_do_elevador                   ; $574F

atualizar_elevador_na_tela_normal:
    LD HL,(D_FILE)                                   ; $5751

testar_presenca_do_elevador:
    LD BC,(LINHA_DADOS_TELAS)                        ; $5754
    INC BC                                           ; $5758
    INC BC                                           ; $5759
    INC BC                                           ; $575A
    INC BC                                           ; $575B
    INC BC                                           ; $575C
    LD A,(BC)                                        ; $575D  Byte 6: floor rotation, elevator and common walls (pages 41 and 142-A).
    BIT $5,A                                         ; $575E  Bit 5 clear: no elevator.
    RET Z                                            ; $5760
    PUSH AF                                          ; $5761
    LD DE,(MAL)                                      ; $5762
    INC DE                                           ; $5766
    LD A,(DE)                                        ; $5767
    CP $94                                           ; $5768
    JR NZ,guardar_caracteres_do_elevador             ; $576A
    DEC DE                                           ; $576C
    DEC DE                                           ; $576D

guardar_caracteres_do_elevador:
    LD (MAL),DE                                      ; $576E
    LD A,(DE)                                        ; $5772
    LD B,A                                           ; $5773
    INC DE                                           ; $5774
    ; Notebook, p. 42 (PDF 045).
    LD A,(DE)                                        ; $5775
    LD C,A                                           ; $5776
    POP AF                                           ; $5777
    LD DE,$1BC                                       ; $5778
    ADD HL,DE                                        ; $577B
    BIT $4,A                                         ; $577C
    LD A,(BANDEIRA_ELEVADOR)                         ; $577E
    JR NZ,desenhar_elevador_inferior                 ; $5781
    CP $0                                            ; $5783
    JR NZ,procurar_elevador_na_coluna                ; $5785

desenhar_elevador_superior:
    INC HL                                           ; $5787
    INC HL                                           ; $5788
    INC HL                                           ; $5789
    INC HL                                           ; $578A
    LD A,(HL)                                        ; $578B
    DEC HL                                           ; $578C
    CP $88                                           ; $578D
    JR Z,copiar_chao_ao_lado_direito_do_elevador     ; $578F
    CP $80                                           ; $5791
    JR NZ,procurar_chao_ao_lado_esquerdo_do_elevador ; $5793

copiar_chao_ao_lado_direito_do_elevador:
    LD (HL),A                                        ; $5795

procurar_chao_ao_lado_esquerdo_do_elevador:
    DEC HL                                           ; $5796
    DEC HL                                           ; $5797
    DEC HL                                           ; $5798
    DEC HL                                           ; $5799
    DEC HL                                           ; $579A
    LD A,(HL)                                        ; $579B
    INC HL                                           ; $579C
    CP $88                                           ; $579D
    JR Z,copiar_chao_ao_lado_esquerdo_do_elevador    ; $579F
    CP $80                                           ; $57A1
    JR NZ,avancar_para_centro_do_elevador            ; $57A3

copiar_chao_ao_lado_esquerdo_do_elevador:
    LD (HL),A                                        ; $57A5

avancar_para_centro_do_elevador:
    INC HL                                           ; $57A6

escrever_tres_caracteres_do_elevador:
    LD (HL),B                                        ; $57A7
    INC HL                                           ; $57A8
    LD (HL),C                                        ; $57A9
    INC HL                                           ; $57AA
    LD (HL),B                                        ; $57AB
    INC HL                                           ; $57AC
    LD A,(HL)                                        ; $57AD
    CP $8A                                           ; $57AE
    RET Z                                            ; $57B0
    LD DE,$1F                                        ; $57B1
    ADD HL,DE                                        ; $57B4
    INC DE                                           ; $57B5
    INC DE                                           ; $57B6

desenhar_haste_do_elevador:
    LD A,(HL)                                        ; $57B7
    CP $8A                                           ; $57B8
    RET Z                                            ; $57BA
    ; Notebook, p. 43 (PDF 046). Write character 83 and adjust HL.
    LD (HL),$83                                      ; $57BB
    ADD HL,DE                                        ; $57BD
    JR desenhar_haste_do_elevador                    ; $57BE

procurar_elevador_na_coluna:
    LD DE,$21                                        ; $57C0

testar_linha_da_coluna_do_elevador:
    LD A,(HL)                                        ; $57C3
    CP C                                             ; $57C4
    JR Z,testar_fundo_antes_de_mover_elevador        ; $57C5
    ADD HL,DE                                        ; $57C7
    JR testar_linha_da_coluna_do_elevador            ; $57C8

testar_fundo_antes_de_mover_elevador:
    DEC HL                                           ; $57CA
    LD A,(HL)                                        ; $57CB
    CP $8A                                           ; $57CC
    JR Z,avancar_para_centro_do_elevador             ; $57CE

apagar_cinco_celulas_do_elevador:
    XOR A                                            ; $57D0
    LD (HL),A                                        ; $57D1
    INC HL                                           ; $57D2
    LD (HL),A                                        ; $57D3
    INC HL                                           ; $57D4
    LD (HL),A                                        ; $57D5
    INC HL                                           ; $57D6
    LD (HL),A                                        ; $57D7
    INC HL                                           ; $57D8
    LD (HL),A                                        ; $57D9
    ADD HL,DE                                        ; $57DA
    DEC HL                                           ; $57DB
    DEC HL                                           ; $57DC
    DEC HL                                           ; $57DD

mover_elevador_e_ajustar_cara:
    PUSH BC                                          ; $57DE
    PUSH HL                                          ; $57DF
    PUSH DE                                          ; $57E0
    CALL apagar_cara                                 ; $57E1
    POP DE                                           ; $57E4
    LD A,(TWO)                                       ; $57E5
    CP B                                             ; $57E8
    JR NZ,redesenhar_cara_no_elevador                ; $57E9
    ADD HL,DE                                        ; $57EB
    LD (CARA),HL                                     ; $57EC

redesenhar_cara_no_elevador:
    CALL imprimir_cara                               ; $57EF
    POP HL                                           ; $57F2
    POP BC                                           ; $57F3
    JR escrever_tres_caracteres_do_elevador          ; $57F4

desenhar_elevador_inferior:
    ; Notebook, p. 44 (PDF 047).
    LD DE,$129                                       ; $57F6
    ADD HL,DE                                        ; $57F9
    CP $0                                            ; $57FA
    JR Z,escrever_tres_caracteres_do_elevador        ; $57FC
    LD A,$8A                                         ; $57FE
    LD (HL),A                                        ; $5800
    INC HL                                           ; $5801
    LD (HL),A                                        ; $5802
    INC HL                                           ; $5803
    LD (HL),A                                        ; $5804
    LD DE,$FFDF                                      ; $5805
    ADD HL,DE                                        ; $5808
    DEC HL                                           ; $5809
    DEC HL                                           ; $580A
    LD A,$8                                          ; $580B

procurar_elevador_inferior:
    PUSH AF                                          ; $580D
    LD A,(HL)                                        ; $580E
    CP C                                             ; $580F
    JR Z,preparar_limpeza_do_elevador_inferior       ; $5810
    ADD HL,DE                                        ; $5812
    POP AF                                           ; $5813
    DEC A                                            ; $5814
    JR NZ,procurar_elevador_inferior                 ; $5815
    JP ajustar_posicao_ao_fim_do_elevador            ; $5817

preparar_limpeza_do_elevador_inferior:
    POP AF                                           ; $581A
    DEC HL                                           ; $581B
    JR apagar_cinco_celulas_do_elevador              ; $581C
    ; $581E–$584D: bytes of the RAM image.
    db $05,$04,$03,$03,$03,$03,$00,$86,$86,$86,$86,$80,$83,$83,$83,$81
    db $9B,$00,$00,$00,$00,$00,$05,$04,$03,$03,$03,$01,$00,$04,$04,$04
    db $83,$80,$01,$01,$01,$84,$9B,$83,$83,$83,$04,$00,$C9,$00,$00,$00

desenhar_jacares_na_segunda_pagina:
    LD HL,(DOIS)                                     ; $584E
    JR ler_quantidade_de_jacares                     ; $5851

desenhar_jacares_na_tela_normal:
    LD HL,(D_FILE)                                   ; $5853

ler_quantidade_de_jacares:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5856
    INC DE                                           ; $585A
    INC DE                                           ; $585B
    INC DE                                           ; $585C
    INC DE                                           ; $585D
    INC DE                                           ; $585E
    INC DE                                           ; $585F
    INC DE                                           ; $5860
    LD A,(DE)                                        ; $5861
    AND $F                                           ; $5862  Byte 8 bits 1–0 give the number of alligators (pages 46 and 142-A).
    RES $2,A                                         ; $5864
    RES $3,A                                         ; $5866
    CP $0                                            ; $5868
    JR Z,atualizar_contador_dos_jacares              ; $586A
    LD BC,$1F6                                       ; $586C
    ; Notebook, p. 46 (PDF 049). Distinguish the case of three alligators (low bits 11).
    ADD HL,BC                                        ; $586F
    CP $3                                            ; $5870  Select the case of three alligators.
    JR NZ,testar_dois_jacares                        ; $5872
    LD BC,$308                                       ; $5874
    JR imprimir_jacare_e_avancar                     ; $5877

testar_dois_jacares:
    CP $2                                            ; $5879
    JR NZ,posicionar_jacare_unico                    ; $587B
    INC HL                                           ; $587D
    INC HL                                           ; $587E
    INC HL                                           ; $587F
    LD BC,$209                                       ; $5880
    JR imprimir_jacare_e_avancar                     ; $5883

posicionar_jacare_unico:
    LD BC,$8                                         ; $5885
    ADD HL,BC                                        ; $5888
    INC B                                            ; $5889

imprimir_jacare_e_avancar:
    LD DE,($584B)                                    ; $588A
    CALL IMPRIME_CARACTERES                          ; $588E
    PUSH BC                                          ; $5891
    LD B,$0                                          ; $5892
    ADD HL,BC                                        ; $5894
    POP BC                                           ; $5895
    DJNZ imprimir_jacare_e_avancar                   ; $5896
    NOP                                              ; $5898
    NOP                                              ; $5899
    NOP                                              ; $589A

atualizar_contador_dos_jacares:
    LD A,($584D)                                     ; $589B
    DEC A                                            ; $589E
    JR NZ,guardar_contador_dos_jacares               ; $589F
    LD HL,($584B)                                    ; $58A1
    LD BC,$16                                        ; $58A4
    ADD HL,BC                                        ; $58A7
    LD A,(HL)                                        ; $58A8
    CP $C9                                           ; $58A9
    JR NZ,guardar_quadro_dos_jacares                 ; $58AB
    LD HL,$581E                                      ; $58AD

guardar_quadro_dos_jacares:
    ; Notebook, p. 47 (PDF 050). Initializes pointer and counter of alligator animation.
    LD ($584B),HL                                    ; $58B0
    LD A,$11                                         ; $58B3

guardar_contador_dos_jacares:
    LD ($584D),A                                     ; $58B5
    RET                                              ; $58B8
    ; $58B9–$58BA: bytes of the RAM image.
    db $00,$00

buraco_movel_na_segunda_pagina:
    LD HL,(DOIS)                                     ; $58BB
    JR testar_e_desenhar_buraco_movel                ; $58BE

buraco_movel_na_tela_normal:
    LD HL,(D_FILE)                                   ; $58C0

testar_e_desenhar_buraco_movel:
    LD DE,(LINHA_DADOS_TELAS)                        ; $58C3
    INC DE                                           ; $58C7
    INC DE                                           ; $58C8
    INC DE                                           ; $58C9
    INC DE                                           ; $58CA
    INC DE                                           ; $58CB
    INC DE                                           ; $58CC
    LD A,(DE)                                        ; $58CD
    ; Notebook, p. 48 (PDF 051). Zera bit 7 and test the floor or hole index.
    RES $7,A                                         ; $58CE
    CP $0                                            ; $58D0
    RET NZ                                           ; $58D2
    NOP                                              ; $58D3
    LD BC,$1AD                                       ; $58D4
    ADD HL,BC                                        ; $58D7
    LD A,(DE)                                        ; $58D8
    BIT $7,A                                         ; $58D9
    LD A,$88                                         ; $58DB
    JR Z,preparar_duas_linhas_do_buraco              ; $58DD
    LD A,$80                                         ; $58DF

preparar_duas_linhas_do_buraco:
    INC B                                            ; $58E1

iniciar_linha_do_buraco_movel:
    LD DE,($407B)                                    ; $58E2
    PUSH DE                                          ; $58E6

desenhar_chao_a_esquerda_do_buraco:
    INC HL                                           ; $58E7
    LD (HL),A                                        ; $58E8
    DEC D                                            ; $58E9
    JR NZ,desenhar_chao_a_esquerda_do_buraco         ; $58EA
    POP DE                                           ; $58EC

limpar_celula_dentro_do_buraco:
    INC HL                                           ; $58ED
    DEC E                                            ; $58EE
    JR Z,desenhar_chao_a_direita_do_buraco           ; $58EF
    LD (HL),$0                                       ; $58F1
    JR limpar_celula_dentro_do_buraco                ; $58F3

desenhar_chao_a_direita_do_buraco:
    LD (HL),A                                        ; $58F5
    INC HL                                           ; $58F6
    DEC D                                            ; $58F7
    JR NZ,desenhar_chao_a_direita_do_buraco          ; $58F8
    DJNZ iniciar_linha_do_buraco_movel               ; $58FA
    CALL imprimir_cara                               ; $58FC
    LD A,($58BA)                                     ; $58FF
    DEC A                                            ; $5902
    ; Notebook, p. 49 (PDF 053). Updates WAIT counter.
    LD ($58BA),A                                     ; $5903
    RET NZ                                           ; $5906
    INC A                                            ; $5907
    LD ($58BA),A                                     ; $5908
    LD DE,($407B)                                    ; $590B
    LD A,($58B9)                                     ; $590F
    CP $0                                            ; $5912
    JR NZ,reduzir_largura_do_buraco                  ; $5914
    INC E                                            ; $5916
    INC E                                            ; $5917
    INC E                                            ; $5918
    INC E                                            ; $5919
    DEC D                                            ; $591A
    DEC D                                            ; $591B
    LD A,D                                           ; $591C
    CP $E                                            ; $591D
    JR Z,reiniciar_medidas_do_buraco                 ; $591F
    CP $5                                            ; $5921
    JR NZ,guardar_medidas_do_buraco                  ; $5923
    LD A,$F                                          ; $5925
    LD ($58BA),A                                     ; $5927
    JR guardar_sentido_do_buraco                     ; $592A

reduzir_largura_do_buraco:
    INC D                                            ; $592C
    INC D                                            ; $592D
    DEC E                                            ; $592E
    DEC E                                            ; $592F
    DEC E                                            ; $5930
    DEC E                                            ; $5931
    LD A,D                                           ; $5932
    CP $11                                           ; $5933
    JR Z,preparar_proximo_ciclo_do_buraco            ; $5935
    CP $12                                           ; $5937
    JR NZ,guardar_medidas_do_buraco                  ; $5939

reiniciar_medidas_do_buraco:
    LD DE,$F03                                       ; $593B

encerrar_fase_de_fechamento_do_buraco:
    XOR A                                            ; $593E

guardar_sentido_do_buraco:
    LD ($58B9),A                                     ; $593F

guardar_medidas_do_buraco:
    LD ($407B),DE                                    ; $5942
    RET                                              ; $5946

preparar_proximo_ciclo_do_buraco:
    LD DE,$1001                                      ; $5947
    LD A,$12                                         ; $594A
    ; Notebook, p. 50 (PDF 054). Continuation of the hole that opens and closes.
    LD ($58BA),A                                     ; $594C
    JR encerrar_fase_de_fechamento_do_buraco         ; $594F
    ; $5951–$5951: bytes of the RAM image.
    db $00

rodar_chao_na_tela_normal:
    LD HL,(D_FILE)                                   ; $5952
    LD BC,$1AE                                       ; $5955
    ADD HL,BC                                        ; $5958
    LD BC,(LINHA_DADOS_TELAS)                        ; $5959
    INC BC                                           ; $595D
    INC BC                                           ; $595E
    INC BC                                           ; $595F
    PUSH BC                                          ; $5960
    INC BC                                           ; $5961
    INC BC                                           ; $5962
    INC BC                                           ; $5963
    LD A,(BC)                                        ; $5964
    LD E,$88                                         ; $5965
    BIT $7,A                                         ; $5967  The color is read in bit 7 of byte 7 (page 142-A).
    JR Z,ler_sentido_da_rotacao_do_chao              ; $5969
    LD E,$80                                         ; $596B

ler_sentido_da_rotacao_do_chao:
    DEC BC                                           ; $596D
    LD A,(BC)                                        ; $596E
    BIT $7,A                                         ; $596F  Byte 6 bit 7 selects the rotation of the floor to the left.
    JR Z,testar_rotacao_do_chao_para_direita         ; $5971
    LD D,$2                                          ; $5973

iniciar_linha_da_rotacao_esquerda:
    LD B,$1F                                         ; $5975
    LD C,(HL)                                        ; $5977

ler_celula_seguinte_do_chao:
    INC HL                                           ; $5978
    LD A,(HL)                                        ; $5979
    CP E                                             ; $597A
    JR Z,copiar_celula_do_chao_para_esquerda         ; $597B
    CP $0                                            ; $597D
    ; Notebook, p. 51 (PDF 055). Part of the floor rotation.
    JR NZ,avancar_coluna_da_rotacao_esquerda         ; $597F

copiar_celula_do_chao_para_esquerda:
    DEC HL                                           ; $5981
    LD (HL),A                                        ; $5982
    INC HL                                           ; $5983

avancar_coluna_da_rotacao_esquerda:
    DJNZ ler_celula_seguinte_do_chao                 ; $5984
    LD (HL),C                                        ; $5986
    INC HL                                           ; $5987
    INC HL                                           ; $5988
    DEC D                                            ; $5989
    JR NZ,iniciar_linha_da_rotacao_esquerda          ; $598A
    POP BC                                           ; $598C
    RET                                              ; $598D

testar_rotacao_do_chao_para_direita:
    BIT $6,A                                         ; $598E
    POP BC                                           ; $5990
    RET Z                                            ; $5991
    PUSH BC                                          ; $5992
    LD BC,$1F                                        ; $5993
    ADD HL,BC                                        ; $5996
    LD D,$2                                          ; $5997

iniciar_linha_da_rotacao_direita:
    LD B,$1F                                         ; $5999
    LD C,(HL)                                        ; $599B

ler_celula_anterior_do_chao:
    DEC HL                                           ; $599C
    LD A,(HL)                                        ; $599D
    CP E                                             ; $599E
    JR Z,copiar_celula_do_chao_para_direita          ; $599F
    CP $0                                            ; $59A1
    ; Notebook, p. 52 (PDF 056).
    JR NZ,avancar_coluna_da_rotacao_direita          ; $59A3

copiar_celula_do_chao_para_direita:
    INC HL                                           ; $59A5
    LD (HL),A                                        ; $59A6
    DEC HL                                           ; $59A7

avancar_coluna_da_rotacao_direita:
    DJNZ ler_celula_anterior_do_chao                 ; $59A8
    LD (HL),C                                        ; $59AA
    LD BC,$40                                        ; $59AB
    ADD HL,BC                                        ; $59AE
    DEC D                                            ; $59AF
    JR NZ,iniciar_linha_da_rotacao_direita           ; $59B0
    POP BC                                           ; $59B2
    RET                                              ; $59B3

restaurar_chamada_do_rodape:
    LD A,$C4                                         ; $59B4
    JR gravar_opcode_da_chamada_do_rodape            ; $59B6

esperar_e_desativar_chamada_do_rodape:
    CALL tempo_2                                     ; $59B8
    LD A,$CC                                         ; $59BB

gravar_opcode_da_chamada_do_rodape:
    LD ($4A8D),A                                     ; $59BD
    RET                                              ; $59C0
    ; $59C1–$5A0F: bytes of the RAM image.
    db $00,$00,$00,$09,$04,$08,$09,$09,$08,$08,$08,$08,$09,$09,$0A,$0A
    db $00,$00,$09,$09,$00,$0A,$08,$0A,$00,$1B,$00,$0A,$08,$0A,$00,$09
    db $08,$08,$0A,$08,$08,$08,$08,$08,$08,$09,$04,$80,$83,$83,$80,$80
    db $80,$80,$83,$83,$03,$03,$00,$00,$83,$83,$00,$03,$80,$03,$00,$1B
    db $00,$03,$80,$03,$00,$83,$80,$80,$03,$80,$80,$80,$80,$80,$80

desenhar_carapeba_na_segunda_pagina:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5A10
    LD BC,$7                                         ; $5A13
    ADD HL,BC                                        ; $5A16
    LD A,(HL)                                        ; $5A17
    BIT $3,A                                         ; $5A18
    RET Z                                            ; $5A1A
    DEC HL                                           ; $5A1B
    DEC HL                                           ; $5A1C
    DEC HL                                           ; $5A1D
    DEC HL                                           ; $5A1E
    LD A,(HL)                                        ; $5A1F
    LD HL,(DOIS)                                     ; $5A20
    LD BC,$28B                                       ; $5A23
    BIT $5,A                                         ; $5A26
    JR Z,posicionar_e_selecionar_cor_da_carapeba     ; $5A28
    LD BC,$2CD                                       ; $5A2A

posicionar_e_selecionar_cor_da_carapeba:
    ADD HL,BC                                        ; $5A2D
    LD DE,$59C4                                      ; $5A2E  9 × 4 characters carap for the grey lake.
    BIT $6,A                                         ; $5A31
    JR Z,imprimir_carapeba                           ; $5A33
    LD DE,$59EA                                      ; $5A35  Variant to the black lake.

imprimir_carapeba:
    CALL IMPRIME_CARACTERES                          ; $5A38
    RET                                              ; $5A3B

mover_carapeba_na_tela_normal:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5A3C
    LD BC,$7                                         ; $5A3F
    ADD HL,BC                                        ; $5A42
    LD A,(HL)                                        ; $5A43
    BIT $3,A                                         ; $5A44
    ; Notebook, p. 57 (PDF 061).
    RET Z                                            ; $5A46
    DEC HL                                           ; $5A47
    DEC HL                                           ; $5A48
    DEC HL                                           ; $5A49
    DEC HL                                           ; $5A4A
    LD A,(HL)                                        ; $5A4B
    LD HL,(D_FILE)                                   ; $5A4C
    LD BC,$211                                       ; $5A4F
    BIT $5,A                                         ; $5A52
    JR Z,posicionar_regiao_da_carapeba               ; $5A54
    LD BC,$253                                       ; $5A56

posicionar_regiao_da_carapeba:
    ADD HL,BC                                        ; $5A59
    LD D,$4                                          ; $5A5A  Spins four lines of the lake, one column per step.
    CALL deslocar_linhas_para_esquerda               ; $5A5C
    RET                                              ; $5A5F

deslocar_linhas_para_esquerda:
    LD B,$1F                                         ; $5A60
    LD A,(HL)                                        ; $5A62

deslocar_celula_para_esquerda:
    INC HL                                           ; $5A63
    LD C,(HL)                                        ; $5A64
    DEC HL                                           ; $5A65
    LD (HL),C                                        ; $5A66
    INC HL                                           ; $5A67
    DJNZ deslocar_celula_para_esquerda               ; $5A68
    LD (HL),A                                        ; $5A6A
    DEC D                                            ; $5A6B
    RET Z                                            ; $5A6C
    INC HL                                           ; $5A6D
    INC HL                                           ; $5A6E
    JR deslocar_linhas_para_esquerda                 ; $5A6F

deslocar_linhas_para_direita:
    ; Notebook, p. 58 (PDF 062). Rotation to the right, with width of 31 positions.
    LD BC,$1F                                        ; $5A71
    ADD HL,BC                                        ; $5A74
    LD B,$1F                                         ; $5A75
    LD A,(HL)                                        ; $5A77

deslocar_celula_para_direita:
    DEC HL                                           ; $5A78
    LD C,(HL)                                        ; $5A79
    INC HL                                           ; $5A7A
    LD (HL),C                                        ; $5A7B
    DEC HL                                           ; $5A7C
    DJNZ deslocar_celula_para_direita                ; $5A7D
    LD (HL),A                                        ; $5A7F
    DEC D                                            ; $5A80
    RET Z                                            ; $5A81
    LD C,$21                                         ; $5A82
    ADD HL,BC                                        ; $5A84
    JR deslocar_linhas_para_direita                  ; $5A85

animar_nuvens_na_tela_normal:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5A87
    INC HL                                           ; $5A8A
    INC HL                                           ; $5A8B
    INC HL                                           ; $5A8C
    INC HL                                           ; $5A8D
    LD A,(HL)                                        ; $5A8E
    BIT $7,A                                         ; $5A8F
    RET Z                                            ; $5A91
    LD HL,(D_FILE)                                   ; $5A92
    INC HL                                           ; $5A95
    LD D,$5                                          ; $5A96
    BIT $6,A                                         ; $5A98
    JR Z,animar_nuvens_para_esquerda                 ; $5A9A
    ; Notebook, p. 59 (PDF 063). Alternative direction of cloud rotation and explains the 32 patterns.
    CALL deslocar_linhas_para_direita                ; $5A9C
    RET                                              ; $5A9F

animar_nuvens_para_esquerda:
    CALL deslocar_linhas_para_esquerda               ; $5AA0
    RET                                              ; $5AA3

desenhar_nuvens_na_segunda_pagina:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5AA4
    INC HL                                           ; $5AA7
    INC HL                                           ; $5AA8
    INC HL                                           ; $5AA9
    INC HL                                           ; $5AAA
    LD A,(HL)                                        ; $5AAB  Byte 5: clouds, spiders and special cases (pages 48-A and 55).
    BIT $6,A                                         ; $5AAC
    JR NZ,selecionar_indice_do_padrao_de_nuvens      ; $5AAE
    BIT $7,A                                         ; $5AB0  Without bits 6 and 7, it comes out of the drawing of clouds.
    RET Z                                            ; $5AB2

selecionar_indice_do_padrao_de_nuvens:
    PUSH AF                                          ; $5AB3
    RES $5,A                                         ; $5AB4  Removes color and mode to get the index of the pattern in bits 4–0.
    RES $6,A                                         ; $5AB6
    RES $7,A                                         ; $5AB8
    INC A                                            ; $5ABA
    LD HL,$668B                                      ; $5ABB
    LD DE,$28                                        ; $5ABE  Each cloud pattern occupies 40 bytes (p. 60).
    ; Notebook, p. 60 (PDF 064). Selection of cloud pattern, with step 40.
    LD C,E                                           ; $5AC1

avancar_quarenta_bytes_por_padrao_de_nuvens:
    DEC A                                            ; $5AC2
    JR Z,posicionar_destino_das_nuvens               ; $5AC3
    ADD HL,DE                                        ; $5AC5
    JR avancar_quarenta_bytes_por_padrao_de_nuvens   ; $5AC6

posicionar_destino_das_nuvens:
    EX DE,HL                                         ; $5AC8
    LD HL,(DOIS)                                     ; $5AC9
    INC HL                                           ; $5ACC

desenhar_quatro_celulas_de_nuvem:
    LD B,$4                                          ; $5ACD

ler_par_de_bits_das_nuvens:
    LD A,(DE)                                        ; $5ACF
    RLC A                                            ; $5AD0
    RLC A                                            ; $5AD2
    LD (DE),A                                        ; $5AD4
    AND $F                                           ; $5AD5
    RES $2,A                                         ; $5AD7
    RES $3,A                                         ; $5AD9
    CP $0                                            ; $5ADB
    JR NZ,selecionar_glifo_inteiro_da_nuvem          ; $5ADD
    XOR A                                            ; $5ADF
    JR gravar_celula_da_nuvem                        ; $5AE0

selecionar_glifo_inteiro_da_nuvem:
    CP $1                                            ; $5AE2
    JR NZ,selecionar_glifo_da_metade_superior_da_nuvem ; $5AE4
    POP AF                                           ; $5AE6
    PUSH AF                                          ; $5AE7
    BIT $5,A                                         ; $5AE8  Bit 5 clean: gray clouds; connected: black clouds (pages 55 and 61).
    LD A,$8                                          ; $5AEA
    JR Z,gravar_celula_da_nuvem                      ; $5AEC
    LD A,$80                                         ; $5AEE
    JR gravar_celula_da_nuvem                        ; $5AF0

selecionar_glifo_da_metade_superior_da_nuvem:
    CP $2                                            ; $5AF2
    JR NZ,selecionar_glifo_da_metade_inferior_da_nuvem ; $5AF4
    POP AF                                           ; $5AF6
    ; Notebook, p. 61 (PDF 065). Bit 5 chooses the color of clouds.
    PUSH AF                                          ; $5AF7
    BIT $5,A                                         ; $5AF8
    LD A,$A                                          ; $5AFA
    JR Z,gravar_celula_da_nuvem                      ; $5AFC
    LD A,$3                                          ; $5AFE
    JR gravar_celula_da_nuvem                        ; $5B00

selecionar_glifo_da_metade_inferior_da_nuvem:
    POP AF                                           ; $5B02
    PUSH AF                                          ; $5B03
    BIT $5,A                                         ; $5B04
    LD A,$9                                          ; $5B06
    JR Z,gravar_celula_da_nuvem                      ; $5B08
    LD A,$83                                         ; $5B0A

gravar_celula_da_nuvem:
    LD (HL),A                                        ; $5B0C
    INC HL                                           ; $5B0D
    DJNZ ler_par_de_bits_das_nuvens                  ; $5B0E
    INC DE                                           ; $5B10
    LD A,(HL)                                        ; $5B11
    CP $76                                           ; $5B12
    JR NZ,contar_bytes_do_padrao_de_nuvens           ; $5B14
    INC HL                                           ; $5B16

contar_bytes_do_padrao_de_nuvens:
    DEC C                                            ; $5B17
    JR NZ,desenhar_quatro_celulas_de_nuvem           ; $5B18
    POP AF                                           ; $5B1A
    RET                                              ; $5B1B
    ; $5B1C–$5B38: bytes of the RAM image.
    db $00,$00,$00  ; animation status: FIRST pointer and SECOND counter
    ; $5B1F | flashing wall, phase 1
    db $03,$02  ; 3 columns × 2 rows
    db $80,$08,$80  ; │█▒█│
    db $08,$80,$08  ; │▒█▒│
    ; $5B27 | flashing wall, phase 2
    db $03,$02  ; 3 columns × 2 rows
    db $08,$80,$08  ; │▒█▒│
    db $80,$08,$80  ; │█▒█│
    db $C8  ; marker $C8, end of visible sequence
    ; $5B30 | flashing wall, phase erased
    db $03,$02  ; 3 columns × 2 rows
    db $00,$00,$00  ; │␠␠␠│
    db $00,$00,$00  ; │␠␠␠│
    db $C9  ; marker $C9, end of sequence deleted

    ; Please refer to byte 8 of the screen record.
PAREDES_PISCANTES:
    LD HL,$5B1F                                      ; $5B39
    LD ($5B1C),HL                                    ; $5B3C
    LD A,$E                                          ; $5B3F
    LD ($5B1E),A                                     ; $5B41
    LD HL,(DOIS)                                     ; $5B44
    JR ler_atributos_das_paredes_piscantes           ; $5B47

paredes_piscantes_na_tela_normal:
    LD HL,(D_FILE)                                   ; $5B49

ler_atributos_das_paredes_piscantes:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5B4C
    INC DE                                           ; $5B50
    INC DE                                           ; $5B51
    INC DE                                           ; $5B52
    INC DE                                           ; $5B53
    INC DE                                           ; $5B54
    INC DE                                           ; $5B55
    INC DE                                           ; $5B56
    LD A,(DE)                                        ; $5B57
    BIT $6,A                                         ; $5B58  Byte 8, bit 6: enables blinking walls (pages 62 and 152).
    RET Z                                            ; $5B5A
    LD DE,$193                                       ; $5B5B
    LD B,$3                                          ; $5B5E
    BIT $4,A                                         ; $5B60  Bit 4 clean gives two walls; on gives three.
    JR NZ,posicionar_paredes_piscantes               ; $5B62
    LD DE,$197                                       ; $5B64
    DEC B                                            ; $5B67

posicionar_paredes_piscantes:
    ADD HL,DE                                        ; $5B68
    BIT $5,A                                         ; $5B69  Clean Bit 5 puts the walls on top; on, down.
    JR Z,iniciar_parede_piscante                     ; $5B6B
    LD DE,$129                                       ; $5B6D
    ADD HL,DE                                        ; $5B70

iniciar_parede_piscante:
    PUSH BC                                          ; $5B71
    PUSH HL                                          ; $5B72
    ; Notebook, p. 63 (PDF 067). Draws characters from the walls.
    LD B,$3                                          ; $5B73

desenhar_segmento_da_parede_piscante:
    LD DE,($5B1C)                                    ; $5B75
    CALL IMPRIME_CARACTERES                          ; $5B79
    LD DE,$FFBE                                      ; $5B7C
    ADD HL,DE                                        ; $5B7F
    DJNZ desenhar_segmento_da_parede_piscante        ; $5B80
    POP HL                                           ; $5B82
    LD C,$8                                          ; $5B83
    ADD HL,BC                                        ; $5B85
    POP BC                                           ; $5B86
    DJNZ iniciar_parede_piscante                     ; $5B87
    LD HL,($5B1C)                                    ; $5B89
    LD C,$8                                          ; $5B8C
    ADD HL,BC                                        ; $5B8E
    LD A,(HL)                                        ; $5B8F
    CP $C9                                           ; $5B90
    JR Z,contar_tempo_da_parede_piscante             ; $5B92
    CP $C8                                           ; $5B94
    JR NZ,guardar_quadro_da_parede_piscante          ; $5B96

voltar_ao_primeiro_quadro_da_parede:
    LD HL,$5B1F                                      ; $5B98

guardar_quadro_da_parede_piscante:
    LD ($5B1C),HL                                    ; $5B9B

contar_tempo_da_parede_piscante:
    LD A,($5B1E)                                     ; $5B9E
    DEC A                                            ; $5BA1
    LD ($5B1E),A                                     ; $5BA2
    RET NZ                                           ; $5BA5
    LD A,$F                                          ; $5BA6
    LD ($5B1E),A                                     ; $5BA8
    LD A,(HL)                                        ; $5BAB
    CP $C9                                           ; $5BAC
    JR Z,voltar_ao_primeiro_quadro_da_parede         ; $5BAE
    LD HL,$5B30                                      ; $5BB0
    JR guardar_quadro_da_parede_piscante             ; $5BB3
    ; $5BB5–$5BCB: bytes of the RAM image.
    db $01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0B,$0A,$09,$08
    db $07,$06,$05,$04,$03,$02,$C9

    ; Pointer for the movement of walls 1, 3 and 5.
FIRST_ESMAGADORAS:
    ; $5BCC–$5BCD: word
    dw $0000

    ; Pointer for the movement of walls 2 and 4.
SECOND_ESMAGADORAS:
    ; $5BCE–$5BCF: word
    dw $0000

    ; Please refer to the byte 5 of the screen record.
PAREDES_ESMAGADORAS:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5BD0
    INC HL                                           ; $5BD3
    INC HL                                           ; $5BD4
    INC HL                                           ; $5BD5
    INC HL                                           ; $5BD6
    LD A,(HL)                                        ; $5BD7
    BIT $7,A                                         ; $5BD8
    RET NZ                                           ; $5BDA
    BIT $6,A                                         ; $5BDB
    RET NZ                                           ; $5BDD
    RES $5,A                                         ; $5BDE  Ignores the color when comparing cases 04 and 05 (page 64).
    LD B,$2                                          ; $5BE0
    CP $4                                            ; $5BE2  Case 04: overwhelming walls on top.
    JR Z,selecionar_cor_das_paredes_esmagadoras      ; $5BE4
    CP $5                                            ; $5BE6  Case 05: overwhelming walls below.
    RET NZ                                           ; $5BE8
    LD B,$B                                          ; $5BE9

selecionar_cor_das_paredes_esmagadoras:
    LD C,$8                                          ; $5BEB
    BIT $5,(HL)                                      ; $5BED  Use the original byte bit 5 to choose the color without changing it.
    JR Z,iniciar_trajetorias_das_paredes_esmagadoras ; $5BEF
    ; Notebook, p. 65 (PDF 069). Selects the black character and the initial reference of the animation.
    LD C,$80                                         ; $5BF1

iniciar_trajetorias_das_paredes_esmagadoras:
    LD HL,$5BC0                                      ; $5BF3
    LD (FIRST_ESMAGADORAS),HL                        ; $5BF6
    LD HL,$5BB5                                      ; $5BF9
    LD (SECOND_ESMAGADORAS),HL                       ; $5BFC
    LD HL,(DOIS)                                     ; $5BFF
    PUSH HL                                          ; $5C02

iniciar_linha_das_paredes_esmagadoras:
    LD D,$20                                         ; $5C03

preencher_celula_das_paredes_esmagadoras:
    INC HL                                           ; $5C05
    LD (HL),C                                        ; $5C06
    DEC D                                            ; $5C07
    JR NZ,preencher_celula_das_paredes_esmagadoras   ; $5C08
    INC HL                                           ; $5C0A
    DJNZ iniciar_linha_das_paredes_esmagadoras       ; $5C0B
    POP HL                                           ; $5C0D
    JR ler_atributos_das_paredes_esmagadoras         ; $5C0E

paredes_esmagadoras_na_tela_normal:
    LD HL,(D_FILE)                                   ; $5C10

ler_atributos_das_paredes_esmagadoras:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5C13
    INC DE                                           ; $5C17
    INC DE                                           ; $5C18
    INC DE                                           ; $5C19
    INC DE                                           ; $5C1A
    LD A,(DE)                                        ; $5C1B
    BIT $7,A                                         ; $5C1C
    RET NZ                                           ; $5C1E
    BIT $6,A                                         ; $5C1F
    RET NZ                                           ; $5C21
    RES $5,A                                         ; $5C22
    LD BC,$49                                        ; $5C24
    CP $4                                            ; $5C27
    JR Z,posicionar_paredes_esmagadoras              ; $5C29
    LD BC,$172                                       ; $5C2B
    CP $5                                            ; $5C2E
    RET NZ                                           ; $5C30

posicionar_paredes_esmagadoras:
    ; Notebook, p. 66 (PDF 070). Continuation of the overwhelming walls.
    ADD HL,BC                                        ; $5C31
    LD A,(DE)                                        ; $5C32
    LD C,$8                                          ; $5C33
    BIT $5,A                                         ; $5C35
    JR Z,mover_primeiro_grupo_de_paredes_esmagadoras ; $5C37
    LD C,$80                                         ; $5C39

mover_primeiro_grupo_de_paredes_esmagadoras:
    LD DE,(FIRST_ESMAGADORAS)                        ; $5C3B
    LD B,$3                                          ; $5C3F
    PUSH HL                                          ; $5C41
    CALL desenhar_parede_na_altura_da_trajetoria     ; $5C42
    LD (FIRST_ESMAGADORAS),DE                        ; $5C45
    POP HL                                           ; $5C49
    INC HL                                           ; $5C4A
    INC HL                                           ; $5C4B
    INC HL                                           ; $5C4C
    INC HL                                           ; $5C4D
    LD DE,(SECOND_ESMAGADORAS)                       ; $5C4E
    LD B,$2                                          ; $5C52
    CALL desenhar_parede_na_altura_da_trajetoria     ; $5C54
    LD (SECOND_ESMAGADORAS),DE                       ; $5C57
    RET                                              ; $5C5B

desenhar_parede_na_altura_da_trajetoria:
    PUSH DE                                          ; $5C5C
    PUSH HL                                          ; $5C5D
    LD A,(DE)                                        ; $5C5E

avancar_linhas_ate_altura_da_parede:
    DEC A                                            ; $5C5F
    JR Z,obter_glifo_da_parede_esmagadora            ; $5C60
    PUSH BC                                          ; $5C62
    LD BC,$21                                        ; $5C63
    ADD HL,BC                                        ; $5C66
    POP BC                                           ; $5C67
    JR avancar_linhas_ate_altura_da_parede           ; $5C68

obter_glifo_da_parede_esmagadora:
    LD A,(DE)                                        ; $5C6A
    CP $C                                            ; $5C6B
    LD A,(HL)                                        ; $5C6D
    ; Notebook, p. 67 (PDF 071). Continuation of wall design.
    JR Z,escrever_faixa_da_parede_esmagadora         ; $5C6E
    XOR A                                            ; $5C70

escrever_faixa_da_parede_esmagadora:
    LD (HL),A                                        ; $5C71
    INC HL                                           ; $5C72
    LD (HL),A                                        ; $5C73
    INC HL                                           ; $5C74
    LD (HL),A                                        ; $5C75
    INC HL                                           ; $5C76
    LD (HL),A                                        ; $5C77
    LD DE,$FFDC                                      ; $5C78
    ADD HL,DE                                        ; $5C7B
    LD A,(HL)                                        ; $5C7C
    CP C                                             ; $5C7D
    LD A,C                                           ; $5C7E
    JR NZ,escrever_faixa_da_parede_esmagadora        ; $5C7F
    POP HL                                           ; $5C81
    LD DE,$8                                         ; $5C82
    ADD HL,DE                                        ; $5C85
    POP DE                                           ; $5C86
    DJNZ desenhar_parede_na_altura_da_trajetoria     ; $5C87
    INC DE                                           ; $5C89
    LD A,(DE)                                        ; $5C8A
    CP $C9                                           ; $5C8B
    RET NZ                                           ; $5C8D
    LD DE,$5BB5                                      ; $5C8E
    RET                                              ; $5C91
    ; $5C92–$5C93: bytes of the RAM image.
    db $00,$00

    ; Initiates the counters of the blinking hole.
BURACO_PISCANTE:
    ; Notebook, p. 68 (PDF 072). Initializes blinking hole counters.
    LD HL,$803                                       ; $5C94
    LD ($5C92),HL                                    ; $5C97
    LD HL,(DOIS)                                     ; $5C9A
    JR testar_presenca_do_buraco_piscante            ; $5C9D

buraco_piscante_na_tela_normal:
    LD HL,(D_FILE)                                   ; $5C9F

testar_presenca_do_buraco_piscante:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5CA2
    INC DE                                           ; $5CA6
    INC DE                                           ; $5CA7
    INC DE                                           ; $5CA8
    INC DE                                           ; $5CA9
    INC DE                                           ; $5CAA
    INC DE                                           ; $5CAB
    INC DE                                           ; $5CAC
    LD A,(DE)                                        ; $5CAD
    BIT $7,A                                         ; $5CAE  Byte 8, bit 7: enables the blinking hole (page 152).
    RET Z                                            ; $5CB0
    LD BC,$1B3                                       ; $5CB1
    ADD HL,BC                                        ; $5CB4
    DEC DE                                           ; $5CB5
    LD A,(DE)                                        ; $5CB6
    LD C,$88                                         ; $5CB7
    BIT $7,A                                         ; $5CB9
    JR NZ,preparar_largura_e_pausa_do_buraco_piscante ; $5CBB
    LD C,$80                                         ; $5CBD

preparar_largura_e_pausa_do_buraco_piscante:
    LD B,$16                                         ; $5CBF
    LD A,($5C93)                                     ; $5CC1
    DEC A                                            ; $5CC4
    JR Z,atualizar_contador_da_fase_apagada          ; $5CC5
    LD ($5C93),A                                     ; $5CC7
    JR escrever_celula_do_buraco_piscante            ; $5CCA

atualizar_contador_da_fase_apagada:
    LD A,($5C92)                                     ; $5CCC  WAIT 1 regulates the phase deleted (page 128).
    DEC A                                            ; $5CCF
    JR NZ,selecionar_espaco_para_buraco_piscante     ; $5CD0
    LD HL,$703                                       ; $5CD2
    LD ($5C92),HL                                    ; $5CD5
    JR escrever_celula_do_buraco_piscante            ; $5CD8

selecionar_espaco_para_buraco_piscante:
    LD C,$0                                          ; $5CDA
    ; Notebook, p. 69 (PDF 073). Updates the blinking hole counter and writes the character.
    LD ($5C92),A                                     ; $5CDC

escrever_celula_do_buraco_piscante:
    LD (HL),C                                        ; $5CDF
    INC HL                                           ; $5CE0
    DJNZ escrever_celula_do_buraco_piscante          ; $5CE1
    RET                                              ; $5CE3
    ; $5CE4–$5DDF: bytes from the RAM image.
    ; $5CE4 | Skull, head
    db $18,$09  ; 24 columns × 9 rows
    db $00,$00,$00,$03,$03,$03,$03,$03,$03,$80,$00,$00,$00,$05,$05,$05,$05,$07,$80,$80,$80,$80,$07,$00  ; │␠␠␠▀▀▀▀▀▀█␠␠␠▌▌▌▌▛████▛␠│
    db $00,$02,$84,$04,$00,$00,$00,$00,$00,$87,$81,$01,$00,$81,$80,$80,$80,$80,$80,$80,$80,$80,$80,$05  ; │␠▝▜▖␠␠␠␠␠▗▟▘␠▟█████████▌│
    db $02,$82,$00,$00,$2F,$34,$2C,$34,$1B,$00,$00,$81,$00,$00,$80,$80,$80,$80,$AF,$B4,$AC,$B4,$80,$07  ; │▝▙␠␠JOGO.␠␠▟␠␠████⟨inv:J⟩⟨inv:O⟩⟨inv:G⟩⟨inv:O⟩█▛│
    db $85,$00,$26,$34,$00,$2B,$2E,$32,$00,$29,$34,$85,$02,$84,$80,$04,$87,$80,$80,$80,$80,$80,$80,$80  ; │▐␠AO␠FIM␠DO▐▝▜█▖▗███████│
    db $85,$00,$28,$2D,$2A,$2C,$26,$38,$39,$2A,$00,$85,$87,$80,$82,$00,$00,$80,$A9,$B4,$80,$80,$80,$80  ; │▐␠CHEGASTE␠▐▗█▙␠␠█⟨inv:D⟩⟨inv:O⟩████│
    db $85,$00,$35,$26,$37,$26,$27,$2A,$33,$38,$1B,$85,$00,$81,$05,$00,$84,$80,$80,$80,$80,$80,$80,$82  ; │▐␠PARABENS.▐␠▟▌␠▜██████▙│
    db $87,$07,$00,$00,$00,$00,$00,$00,$00,$00,$03,$82,$00,$85,$07,$84,$80,$80,$AB,$AE,$B2,$80,$80,$04  ; │▗▛␠␠␠␠␠␠␠␠▀▙␠▐▛▜██⟨inv:F⟩⟨inv:I⟩⟨inv:M⟩██▖│
    db $00,$87,$83,$83,$83,$83,$83,$83,$83,$83,$04,$00,$00,$00,$81,$80,$80,$80,$80,$80,$80,$80,$82,$00  ; │␠▗▄▄▄▄▄▄▄▄▖␠␠␠▟███████▙␠│
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$87,$81,$80,$80,$80,$80,$83,$00,$00  ; │␠␠␠␠␠␠␠␠␠␠␠␠␠␠␠▗▟████▄␠␠│
    ; $5DBE | detail next to the character
    db $03,$02  ; 3 columns × 2 rows
    db $00,$84,$83  ; │␠▜▄│
    db $85,$04,$00  ; │▐▖␠│
    ; $5DC6 | mandible, p. 70
    db $02,$05  ; 2 columns × 5 rows
    db $80,$00  ; │█␠│
    db $80,$05  ; │█▌│
    db $80,$07  ; │█▛│
    db $80,$80  ; │██│
    db $80,$80  ; │██│
    ; $5DD2 | lower teeth, p. 70
    db $06,$02  ; 6 columns × 2 rows
    db $85,$80,$80,$80,$07,$03  ; │▐███▛▀│
    db $00,$05,$05,$05,$82,$80  ; │␠▌▌▌▙█│

    ; Draws the final screen when byte 5 signals case 07.
DESENHA_CAVEIRA:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5DE0
    INC HL                                           ; $5DE3
    INC HL                                           ; $5DE4
    INC HL                                           ; $5DE5
    INC HL                                           ; $5DE6
    LD A,(HL)                                        ; $5DE7
    BIT $7,A                                         ; $5DE8
    RET NZ                                           ; $5DEA
    BIT $6,A                                         ; $5DEB
    RET NZ                                           ; $5DED
    RES $5,A                                         ; $5DEE  Discard the color bit in the comparison by the final screen (page 70).
    CP $7                                            ; $5DF0  Byte 5 equals 07, after mask: skull screen.
    RET NZ                                           ; $5DF2
    LD HL,(DOIS)                                     ; $5DF3
    LD BC,$109                                       ; $5DF6
    ADD HL,BC                                        ; $5DF9
    LD DE,$5CE4                                      ; $5DFA  Skull head data.
    CALL IMPRIME_CARACTERES                          ; $5DFD
    LD BC,$22                                        ; $5E00
    ADD HL,BC                                        ; $5E03
    LD (CARA),HL                                     ; $5E04  Repositions the character in the final scene.
    LD C,$13                                         ; $5E07
    ADD HL,BC                                        ; $5E09
    LD (HL),$3                                       ; $5E0A
    INC HL                                           ; $5E0C
    LD (HL),$1                                       ; $5E0D
    ; Notebook, p. 71 (PDF 075). Positions and draws part of the skull.
    LD C,$15                                         ; $5E0F
    ADD HL,BC                                        ; $5E11
    CALL IMPRIME_CARACTERES                          ; $5E12
    LD C,$4A                                         ; $5E15
    ADD HL,BC                                        ; $5E17
    LD (HL),$87                                      ; $5E18
    LD C,$22                                         ; $5E1A
    ADD HL,BC                                        ; $5E1C
    CALL IMPRIME_CARACTERES                          ; $5E1D
    LD C,$1B                                         ; $5E20
    ADD HL,BC                                        ; $5E22
    CALL IMPRIME_CARACTERES                          ; $5E23
    XOR A                                            ; $5E26
    LD (ONE),A                                       ; $5E27
    LD (TWO),A                                       ; $5E2A
    LD (PRINT),A                                     ; $5E2D
    INC A                                            ; $5E30
    LD (BANDEIRA_PULO),A                             ; $5E31
    RET                                              ; $5E34

tratar_caveira_na_tela_normal:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5E35
    INC HL                                           ; $5E38
    INC HL                                           ; $5E39
    INC HL                                           ; $5E3A
    INC HL                                           ; $5E3B
    LD A,(HL)                                        ; $5E3C
    BIT $7,A                                         ; $5E3D
    RET NZ                                           ; $5E3F
    BIT $6,A                                         ; $5E40
    RET NZ                                           ; $5E42
    RES $5,A                                         ; $5E43
    CP $7                                            ; $5E45
    RET NZ                                           ; $5E47
    LD BC,$1                                         ; $5E48

animar_ondas_durante_a_caveira:
    PUSH BC                                          ; $5E4B
    ; Notebook, p. 72 (PDF 076). Calls waves of the lake and waits during the final screen.
    CALL ondas_do_lago_na_tela_normal                ; $5E4C
    LD A,$A                                          ; $5E4F
    CALL tempo_2                                     ; $5E51
    POP BC                                           ; $5E54
    DJNZ animar_ondas_durante_a_caveira              ; $5E55
    LD B,$23                                         ; $5E57

contar_espera_apos_a_caveira:
    CALL tempo_2_com_a_igual_a_15                    ; $5E59
    DJNZ contar_espera_apos_a_caveira                ; $5E5C
    CALL preencher_ou_inverter_tela_normal           ; $5E5E
    CALL preencher_ou_inverter_tela_normal           ; $5E61
    LD HL,(D_FILE)                                   ; $5E64
    LD BC,$317                                       ; $5E67
    ADD HL,BC                                        ; $5E6A
    LD (HL),$A5                                      ; $5E6B
    LD HL,(DOIS)                                     ; $5E6D
    ADD HL,BC                                        ; $5E70
    LD (HL),$A5                                      ; $5E71
    NOP                                              ; $5E73
    NOP                                              ; $5E74
    NOP                                              ; $5E75
    CALL restaurar_chamada_do_rodape                 ; $5E76
    POP HL                                           ; $5E79
    JP INICIO_JOGO_REAL                              ; $5E7A
    ; $5E7D–$5E7D: bytes of the RAM image.
    db $00

    ; Consult byte 7 and select a four-byte mask.
DESENHA_CHAO:
    ; Notebook, p. 73 (PDF 077). Read the seventh byte of the record, concerning the ground and the holes.
    LD HL,(LINHA_DADOS_TELAS)                        ; $5E7E
    INC HL                                           ; $5E81
    INC HL                                           ; $5E82
    INC HL                                           ; $5E83
    INC HL                                           ; $5E84
    INC HL                                           ; $5E85
    INC HL                                           ; $5E86
    LD A,(HL)                                        ; $5E87  Byte 7: floor mask and holes (pages 73 and 142-A).
    RES $7,A                                         ; $5E88  Removes the color to extract the mask index.
    CP $0                                            ; $5E8A
    RET Z                                            ; $5E8C  Zero index is in charge of the routine of the hole that opens and closes.
    LD BC,formas_chao                                ; $5E8D  Base of 127 masks, 27531 decimal.

avancar_quatro_bytes_por_mascara_de_chao:
    DEC A                                            ; $5E90
    JR Z,posicionar_e_escolher_cor_do_chao           ; $5E91
    INC BC                                           ; $5E93  Advance four bytes by floor pattern.
    INC BC                                           ; $5E94
    INC BC                                           ; $5E95
    INC BC                                           ; $5E96
    JR avancar_quatro_bytes_por_mascara_de_chao      ; $5E97

posicionar_e_escolher_cor_do_chao:
    LD A,(HL)                                        ; $5E99
    LD HL,(DOIS)                                     ; $5E9A
    LD DE,$1AE                                       ; $5E9D
    ADD HL,DE                                        ; $5EA0
    LD D,$88                                         ; $5EA1
    BIT $7,A                                         ; $5EA3  Go back to complete byte 7: bit 7 chooses gray or black.
    JR Z,preparar_duas_linhas_da_mascara_de_chao     ; $5EA5
    LD D,$80                                         ; $5EA7

preparar_duas_linhas_da_mascara_de_chao:
    LD E,$2                                          ; $5EA9

iniciar_linha_da_mascara_de_chao:
    PUSH DE                                          ; $5EAB
    PUSH BC                                          ; $5EAC

ler_byte_da_mascara_de_chao:
    LD A,(BC)                                        ; $5EAD
    LD E,$8                                          ; $5EAE

desenhar_chao_se_bit_ativo:
    BIT $7,A                                         ; $5EB0  Each bit of the mask decides if the floor character is written.
    JR Z,avancar_bit_da_mascara_de_chao              ; $5EB2
    LD (HL),D                                        ; $5EB4

avancar_bit_da_mascara_de_chao:
    INC HL                                           ; $5EB5
    RLC A                                            ; $5EB6
    DEC E                                            ; $5EB8
    JR NZ,desenhar_chao_se_bit_ativo                 ; $5EB9
    ; Notebook, p. 74 (PDF 078). Continuation of the floor design, with end-of-line test.
    INC BC                                           ; $5EBB
    LD A,(HL)                                        ; $5EBC
    CP $76                                           ; $5EBD
    JR NZ,ler_byte_da_mascara_de_chao                ; $5EBF
    INC HL                                           ; $5EC1
    POP BC                                           ; $5EC2
    POP DE                                           ; $5EC3
    DEC E                                            ; $5EC4
    JR NZ,iniciar_linha_da_mascara_de_chao           ; $5EC5
    RET                                              ; $5EC7

incrementar_digitos_do_rodape:
    LD A,(THREE)                                     ; $5EC8
    CP $0                                            ; $5ECB
    RET NZ                                           ; $5ECD

iniciar_incremento_de_digito:
    PUSH HL                                          ; $5ECE

propagar_vai_um_no_rodape:
    LD A,(HL)                                        ; $5ECF
    INC A                                            ; $5ED0
    CP $A6                                           ; $5ED1
    JR NZ,gravar_digito_incrementado                 ; $5ED3
    LD (HL),$9C                                      ; $5ED5
    DEC HL                                           ; $5ED7
    ; Notebook, p. 75 (PDF 079).
    JR propagar_vai_um_no_rodape                     ; $5ED8

gravar_digito_incrementado:
    LD (HL),A                                        ; $5EDA
    POP HL                                           ; $5EDB
    DJNZ iniciar_incremento_de_digito                ; $5EDC
    RET                                              ; $5EDE

decrementar_digitos_do_rodape:
    LD A,(THREE)                                     ; $5EDF
    CP $0                                            ; $5EE2
    RET NZ                                           ; $5EE4

iniciar_decremento_de_digito:
    PUSH HL                                          ; $5EE5
    LD A,(HL)                                        ; $5EE6

propagar_emprestimo_no_rodape:
    DEC A                                            ; $5EE7
    CP $9B                                           ; $5EE8
    JR NZ,gravar_digito_decrementado                 ; $5EEA
    LD (HL),$A5                                      ; $5EEC
    DEC HL                                           ; $5EEE
    LD A,(HL)                                        ; $5EEF
    CP $80                                           ; $5EF0
    JR NZ,propagar_emprestimo_no_rodape              ; $5EF2
    LD B,$6                                          ; $5EF4

zerar_seis_digitos_apos_decremento:
    INC HL                                           ; $5EF6
    LD (HL),$9C                                      ; $5EF7
    DJNZ zerar_seis_digitos_apos_decremento          ; $5EF9
    POP HL                                           ; $5EFB
    RET                                              ; $5EFC

gravar_digito_decrementado:
    LD (HL),A                                        ; $5EFD
    POP HL                                           ; $5EFE
    DJNZ iniciar_decremento_de_digito                ; $5EFF
    RET                                              ; $5F01
    ; $5F02–$5F62: bytes of the RAM image.
    ; Giant Spider in order of canvas. The body is fixed, and the mouth alternates with each step.
    ; The wire uses $85. The table in $5F4E gives the 18 lengths up to $C9.
    ; $5F02 + $5F22 ? Giant Spider, pose 01
    ; │                            ████                        │
    ; │                            ████                        │
    ; │                            ████                        │
    ; │                            ████                        │
    ; │            ████            ████            ████        │
    ; │            ████            ████            ████        │
    ; │            ████            ████            ████        │
    ; │            ████            ████            ████        │
    ; │    ████    ████████        ████        ████████    ████│
    ; │    ████    ████████        ████        ████████    ████│
    ; │    ████        ████████    ████    ████████        ████│
    ; │    ████        ████████    ████    ████████        ████│
    ; │    ████████        ████████████████████        ████████│
    ; │    ████████        ████████████████████        ████████│
    ; │        ████████████████████████████████████████████    │
    ; │        ████████████████████████████████████████████    │
    ; │                    ████████████████████                │
    ; │                    ████████████████████                │
    ; │        ████████████████    ████    ████████████████    │
    ; │        ████████████████    ████    ████████████████    │
    ; │    ████████        ████████████████████        ████████│
    ; │    ████████        ████████████████████        ████████│
    ; │    ████        ████████            ████████        ████│
    ; │    ████        ████████            ████████        ████│
    ; │    ████        ████                    ████        ████│
    ; │    ████        ████                    ████        ████│
    ; │                ████████            ████████            │
    ; │                ████████            ████████            │
    ; │                                                        │
    ; │                                                        │
    ; │                                                        │
    ; │                                                        │
    ; $5F12 + $5F22 ? Giant Spider, pose 02
    ; │                            ████                        │
    ; │                            ████                        │
    ; │                            ████                        │
    ; │                            ████                        │
    ; │            ████            ████            ████        │
    ; │            ████            ████            ████        │
    ; │            ████            ████            ████        │
    ; │            ████            ████            ████        │
    ; │    ████    ████████        ████        ████████    ████│
    ; │    ████    ████████        ████        ████████    ████│
    ; │    ████        ████████    ████    ████████        ████│
    ; │    ████        ████████    ████    ████████        ████│
    ; │    ████████        ████████████████████        ████████│
    ; │    ████████        ████████████████████        ████████│
    ; │        ████████████████████████████████████████████    │
    ; │        ████████████████████████████████████████████    │
    ; │                    ████████████████████                │
    ; │                    ████████████████████                │
    ; │        ████████████████    ████    ████████████████    │
    ; │        ████████████████    ████    ████████████████    │
    ; │    ████████        ████████████████████        ████████│
    ; │    ████████        ████████████████████        ████████│
    ; │    ████        ████████            ████████        ████│
    ; │    ████        ████████            ████████        ████│
    ; │    ████    ████████                    ████████    ████│
    ; │    ████    ████████                    ████████    ████│
    ; │            ████                            ████        │
    ; │            ████                            ████        │
    ; │                                                        │
    ; │                                                        │
    ; │                                                        │
    ; │                                                        │
    ; $5F02 | spider, first mouth
    db $07,$02  ; 7 columns × 2 rows
    db $00,$00,$00,$00,$00,$00,$00  ; │␠␠␠␠␠␠␠│
    db $02,$00,$82,$00,$87,$05,$02  ; │▝␠▙␠▗▌▝│
    ; $5F12 | spider, second mouth
    db $07,$02  ; 7 columns × 2 rows
    db $00,$00,$00,$00,$00,$00,$00  ; │␠␠␠␠␠␠␠│
    db $02,$85,$01,$00,$00,$84,$02  ; │▝▐▘␠␠▜▝│
    ; $5F22 | Giant Spider, body
    db $07,$06  ; 7 columns × 6 rows
    db $85,$01,$81,$03,$84,$04,$84  ; │▐▘▟▀▜▖▜│
    db $00,$83,$81,$84,$84,$83,$04  ; │␠▄▟▜▜▄▖│
    db $02,$82,$81,$80,$80,$83,$07  ; │▝▙▟██▄▛│
    db $85,$02,$82,$85,$87,$07,$85  ; │▐▝▙▐▗▛▐│
    db $00,$85,$00,$85,$00,$85,$00  ; │␠▐␠▐␠▐␠│
    db $00,$00,$00,$85,$00,$00,$00  ; │␠␠␠▐␠␠␠│
    db $06,$06,$06,$05,$04,$03,$02,$01,$01,$01,$01,$01,$01,$01,$02,$03,$04,$05  ; ascent and descent steps, p. 53
    db $C9,$00,$00  ; bookmark $C9 and two bytes of reserve

    ; Pointer for the characters in the spider's mouth.
BEM:
    ; $5F63–$5F64: word
    dw $0000

    ; Pointer for the spider's motion data.
BOM:
    ; $5F65–$5F66: word
    dw $0000

    ; Initiate spider data to the second page.
ARANHAS_SEGUNDA_PAGINA:
    LD HL,$5F02                                      ; $5F67
    LD (BEM),HL                                      ; $5F6A
    LD HL,$5F4E                                      ; $5F6D
    LD (BOM),HL                                      ; $5F70
    LD HL,(DOIS)                                     ; $5F73
    JR ler_quantidade_e_posicao_das_aranhas          ; $5F76

animar_aranhas_na_tela_normal:
    LD HL,(D_FILE)                                   ; $5F78

ler_quantidade_e_posicao_das_aranhas:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5F7B
    INC DE                                           ; $5F7F
    INC DE                                           ; $5F80
    INC DE                                           ; $5F81
    INC DE                                           ; $5F82
    LD A,(DE)                                        ; $5F83  Read the byte 5 of the log to test spiders (pages 48-A and 53).
    BIT $7,A                                         ; $5F84  Any active cloud mode bit excludes the spiders.
    RET NZ                                           ; $5F86
    BIT $6,A                                         ; $5F87
    RET NZ                                           ; $5F89
    ; Notebook, p. 54 (PDF 058). Bit 4 test in spider routine.
    BIT $4,A                                         ; $5F8A  Bits 4–3 code from zero to three spiders.
    JR NZ,testar_quantidade_maior_que_uma_aranha     ; $5F8C
    BIT $3,A                                         ; $5F8E
    RET Z                                            ; $5F90
    LD BC,$10                                        ; $5F91
    ADD HL,BC                                        ; $5F94
    INC B                                            ; $5F95
    JR iniciar_desenho_de_uma_aranha                 ; $5F96

testar_quantidade_maior_que_uma_aranha:
    BIT $3,A                                         ; $5F98
    JR NZ,posicionar_tres_aranhas                    ; $5F9A
    LD BC,$A                                         ; $5F9C
    ADD HL,BC                                        ; $5F9F
    LD BC,$20D                                       ; $5FA0
    JR iniciar_desenho_de_uma_aranha                 ; $5FA3

posicionar_tres_aranhas:
    LD BC,$7                                         ; $5FA5
    ADD HL,BC                                        ; $5FA8
    LD BC,$30A                                       ; $5FA9

iniciar_desenho_de_uma_aranha:
    PUSH HL                                          ; $5FAC
    PUSH AF                                          ; $5FAD
    LD DE,(BOM)                                      ; $5FAE
    BIT $2,A                                         ; $5FB2  Position bit: zero on top, one on the bottom.
    LD A,(DE)                                        ; $5FB4
    JR Z,preparar_passo_vertical_do_fio              ; $5FB5
    ADD A,$9                                         ; $5FB7

preparar_passo_vertical_do_fio:
    LD DE,$21                                        ; $5FB9

desenhar_fio_da_aranha:
    LD (HL),$85                                      ; $5FBC
    ADD HL,DE                                        ; $5FBE
    DEC A                                            ; $5FBF
    JR NZ,desenhar_fio_da_aranha                     ; $5FC0
    LD E,$81                                         ; $5FC2
    ADD HL,DE                                        ; $5FC4
    LD DE,$5F22                                      ; $5FC5
    CALL IMPRIME_CARACTERES                          ; $5FC8
    LD DE,$42                                        ; $5FCB
    ADD HL,DE                                        ; $5FCE
    LD DE,(BEM)                                      ; $5FCF
    CALL IMPRIME_CARACTERES                          ; $5FD3
    POP AF                                           ; $5FD6
    ; Notebook, p. 55 (PDF 059). Margin explains color of clouds and the shared use of byte 5 with
    ; The spiders.
    POP HL                                           ; $5FD7
    PUSH BC                                          ; $5FD8
    LD B,$0                                          ; $5FD9
    ADD HL,BC                                        ; $5FDB
    POP BC                                           ; $5FDC
    RLC A                                            ; $5FDD
    DJNZ iniciar_desenho_de_uma_aranha               ; $5FDF
    INC DE                                           ; $5FE1
    LD A,(DE)                                        ; $5FE2
    DEC DE                                           ; $5FE3
    CP $6                                            ; $5FE4
    JR NZ,guardar_grafico_da_boca_da_aranha          ; $5FE6
    LD DE,$5F02                                      ; $5FE8

guardar_grafico_da_boca_da_aranha:
    LD (BEM),DE                                      ; $5FEB
    LD HL,(BOM)                                      ; $5FEF
    INC HL                                           ; $5FF2
    LD A,(HL)                                        ; $5FF3
    CP $C9                                           ; $5FF4
    JR NZ,guardar_passo_das_aranhas                  ; $5FF6
    LD HL,$5F4E                                      ; $5FF8

guardar_passo_das_aranhas:
    LD (BOM),HL                                      ; $5FFB
    RET                                              ; $5FFE
    ; CREATURES ($5FFF–$6348). Notebook, pp. 89–91.
    ; The drawings show the frame from top to bottom, as it appears on the screen.
    ; Each symbol shows two vertical pixels of a ROM glyph.
    ; The DB follow the original order: width, height, lines from base to top
    ; (from left to right) and an animation control byte.
    ; C9 is followed by the retreat of the sequence. C8 separates the types of creature.

    ; Creature 01 — Rolling Stone
    ; $5FFF | Table 01, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████████    ████████│
    ; │████████████    ████████│
    ; │████████    ████████████│
    ; │████████    ████████████│
    ; │████    ████████████████│
    ; │████    ████████████████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$80,$07         ; base
    db $07,$81,$80         ; line 2, from the base
    db $81,$07,$82         ; topo
    db $01                 ; animation control

    ; $600B | Table 02, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████    ████████████████│
    ; │████    ████████████████│
    ; │████████    ████████████│
    ; │████████    ████████████│
    ; │████████████    ████████│
    ; │████████████    ████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$82,$07         ; base
    db $82,$84,$80         ; line 2, from the base
    db $81,$80,$82         ; topo
    db $01                 ; animation control

    ; $6017 | Table 03, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████████████████    ████│
    ; │████████████████    ████│
    ; │████████████    ████████│
    ; │████████████    ████████│
    ; │████████    ████████████│
    ; │████████    ████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$81,$07         ; base
    db $80,$07,$81         ; line 2, from the base
    db $81,$80,$82         ; topo
    db $01                 ; animation control

    ; $6023 | Table 04, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████    ████████████│
    ; │████████    ████████████│
    ; │████████████    ████████│
    ; │████████████    ████████│
    ; │████████████████    ████│
    ; │████████████████    ████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$80,$07         ; base
    db $80,$82,$84         ; line 2, from the base
    db $81,$84,$82         ; topo
    db $01                 ; animation control
    db $C9,$31             ; $602F, end of sequence and retreat
    db $C8                 ; $6031, end of creature 01

    ; Creature 02 — Giant Rolling Stone
    ; $6032 | Table 01, 4 × 4 characters
    ; │        ████████████████        │
    ; │        ████████████████        │
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │████████████████    ████████████│
    ; │████████████████    ████████████│
    ; │████████████    ████████████████│
    ; │████████████    ████████████████│
    ; │████████    ████████████████████│
    ; │████████    ████████████████████│
    ; │████████████████████████████████│
    ; │████████████████████████████████│
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │        ████████████████        │
    ; │        ████████████████        │
    db $04,$04             ; width, height
    db $02,$80,$80,$01     ; base
    db $80,$81,$80,$80     ; line 2, from the base
    db $80,$07,$81,$80     ; line 3, from base
    db $87,$80,$80,$04     ; topo
    db $01                 ; animation control

    ; $6045 | Table 02, 4 × 4 characters
    ; │        ████████████████        │
    ; │        ████████████████        │
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │████████████████████████████████│
    ; │████████████████████████████████│
    ; │████████    ████████████████████│
    ; │████████    ████████████████████│
    ; │████████████    ████████████████│
    ; │████████████    ████████████████│
    ; │████████████████    ████████████│
    ; │████████████████    ████████████│
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │        ████████████████        │
    ; │        ████████████████        │
    db $04,$04             ; width, height
    db $02,$80,$80,$01     ; base
    db $80,$82,$84,$80     ; line 2, from the base
    db $80,$84,$80,$80     ; line 3, from base
    db $87,$80,$80,$04     ; topo
    db $01                 ; animation control

    ; $6058 | Table 03, 4 × 4 characters
    ; │        ████████████████        │
    ; │        ████████████████        │
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │████████████████████████████████│
    ; │████████████████████████████████│
    ; │████████████████████    ████████│
    ; │████████████████████    ████████│
    ; │████████████████    ████████████│
    ; │████████████████    ████████████│
    ; │████████████    ████████████████│
    ; │████████████    ████████████████│
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │        ████████████████        │
    ; │        ████████████████        │
    db $04,$04             ; width, height
    db $02,$80,$80,$01     ; base
    db $80,$07,$81,$80     ; line 2, from the base
    db $80,$80,$07,$80     ; line 3, from base
    db $87,$80,$80,$04     ; topo
    db $01                 ; animation control

    ; $606B | Table 04, 4 × 4 characters
    ; │        ████████████████        │
    ; │        ████████████████        │
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │████████████    ████████████████│
    ; │████████████    ████████████████│
    ; │████████████████    ████████████│
    ; │████████████████    ████████████│
    ; │████████████████████    ████████│
    ; │████████████████████    ████████│
    ; │████████████████████████████████│
    ; │████████████████████████████████│
    ; │    ████████████████████████    │
    ; │    ████████████████████████    │
    ; │        ████████████████        │
    ; │        ████████████████        │
    db $04,$04             ; width, height
    db $02,$80,$80,$01     ; base
    db $80,$80,$82,$80     ; line 2, from the base
    db $80,$82,$84,$80     ; line 3, from base
    db $87,$80,$80,$04     ; topo
    db $01                 ; animation control
    db $C9,$4D             ; $607E, end of sequence and retreat
    db $C8                 ; $6080, end of creature 02

    ; Creature 03 — Firefire
    ; $6081 | Table 01, 3 × 4 characters
    ; │        ████            │
    ; │        ████            │
    ; │                        │
    ; │                        │
    ; │████        ████    ████│
    ; │████        ████    ████│
    ; │        ████            │
    ; │        ████            │
    ; │████                ████│
    ; │████                ████│
    ; │    ████        ████    │
    ; │    ████        ████    │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    db $03,$04             ; width, height
    db $09,$08,$09         ; base
    db $86,$00,$06         ; line 2, from the base
    db $01,$06,$02         ; line 3, from base
    db $00,$01,$00         ; topo
    db $01                 ; animation control

    ; $6090 | Table 02, 3 × 4 characters
    ; │            ████        │
    ; │            ████        │
    ; │        ████            │
    ; │        ████            │
    ; │                ████    │
    ; │                ████    │
    ; │    ████                │
    ; │    ████                │
    ; │        ████        ████│
    ; │        ████        ████│
    ; │████            ████    │
    ; │████            ████    │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    db $03,$04             ; width, height
    db $09,$08,$09         ; base
    db $04,$01,$06         ; line 2, from the base
    db $87,$00,$01         ; line 3, from base
    db $00,$06,$00         ; topo
    db $01                 ; animation control

    ; $609F | Table 03, 3 × 4 characters
    ; │            ████        │
    ; │            ████        │
    ; │                        │
    ; │                        │
    ; │        ████            │
    ; │        ████            │
    ; │████        ████    ████│
    ; │████        ████    ████│
    ; │                        │
    ; │                        │
    ; │    ████        ████    │
    ; │    ████        ████    │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    db $03,$04             ; width, height
    db $09,$08,$09         ; base
    db $87,$00,$04         ; line 2, from the base
    db $04,$86,$87         ; line 3, from base
    db $00,$02,$00         ; topo
    db $01                 ; animation control

    ; $60AE | Table 04, 3 × 4 characters
    ; │        ████            │
    ; │        ████            │
    ; │            ████        │
    ; │            ████        │
    ; │    ████            ████│
    ; │    ████            ████│
    ; │████            ████    │
    ; │████            ████    │
    ; │        ████            │
    ; │        ████            │
    ; │    ████        ████    │
    ; │    ████        ████    │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │        ▀▄▀▄▀▄▀▄        │
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    ; │▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄│
    db $03,$04             ; width, height
    db $09,$08,$09         ; base
    db $87,$01,$04         ; line 2, from the base
    db $06,$00,$06         ; line 3, from base
    db $00,$86,$00         ; topo
    db $01                 ; animation control
    db $C9,$3D             ; $60BD, end of sequence and retreat
    db $C8                 ; $60BF, end of creature 03

    ; Creature 04 — Jumping Snake
    ; $60C0 | Table 01, 2 × 4 characters
    ; │██▀██▀██        │
    ; │██▄██▄██        │
    ; │████████████    │
    ; │████████████    │
    ; │        ████████│
    ; │        ████████│
    ; │            ████│
    ; │            ████│
    ; │████████████████│
    ; │████████████████│
    ; │████            │
    ; │████            │
    ; │████████████████│
    ; │████████████████│
    ; │                │
    ; │                │
    db $02,$04             ; width, height
    db $03,$03             ; base
    db $07,$03             ; line 2, from the base
    db $00,$84             ; line 3, from base
    db $8B,$04             ; topo
    db $19                 ; animation control

    ; $60CB | Table 02, 2 × 4 characters
    ; │                │
    ; │                │
    ; │                │
    ; │                │
    ; │██▀██▀██        │
    ; │██▄██▄██        │
    ; │████████████████│
    ; │████████████████│
    ; │            ████│
    ; │            ████│
    ; │████████████████│
    ; │████████████████│
    ; │████            │
    ; │████            │
    ; │████████████████│
    ; │████████████████│
    db $02,$04             ; width, height
    db $82,$83             ; base
    db $83,$81             ; line 2, from the base
    db $8B,$83             ; line 3, from base
    db $00,$00             ; topo
    db $03                 ; animation control
    db $C9,$17             ; $60D6, end of sequence and indentation

    ; $60D8 | Table 03, 2 × 4 characters
    ; │        ██▀██▀██│
    ; │        ██▄██▄██│
    ; │    ████████████│
    ; │    ████████████│
    ; │████████        │
    ; │████████        │
    ; │████            │
    ; │████            │
    ; │████████████████│
    ; │████████████████│
    ; │            ████│
    ; │            ████│
    ; │████████████████│
    ; │████████████████│
    ; │                │
    ; │                │
    db $02,$04             ; width, height
    db $03,$03             ; base
    db $03,$84             ; line 2, from the base
    db $07,$00             ; line 3, from base
    db $87,$8B             ; topo
    db $97                 ; animation control

    ; $60E3 | Table 04, 2 × 4 characters
    ; │                │
    ; │                │
    ; │                │
    ; │                │
    ; │        ██▀██▀██│
    ; │        ██▄██▄██│
    ; │████████████████│
    ; │████████████████│
    ; │████            │
    ; │████            │
    ; │████████████████│
    ; │████████████████│
    ; │            ████│
    ; │            ████│
    ; │████████████████│
    ; │████████████████│
    db $02,$04             ; width, height
    db $83,$81             ; base
    db $82,$83             ; line 2, from the base
    db $83,$8B             ; line 3, from base
    db $00,$00             ; topo
    db $AD                 ; animation control
    db $C9,$17             ; $60EE, end of sequence and retreat
    db $C8                 ; $60F0, end of creature 04

    ; Creature 05 — Scorpion Pinel
    ; $60F1 | Table 01, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │                ████████████    │
    ; │                ████████████    │
    ; │                ████    ████    │
    ; │                ████    ████    │
    ; │████████                ████    │
    ; │████████                ████    │
    ; │    ████████████████████████    │
    ; │    ██████▀▀▀▀▀█████████████    │
    ; │    ██████▀▀▀▀▀█████████        │
    ; │    ████████████████████        │
    ; │████████    ████    ████        │
    ; │████████    ████    ████        │
    ; │            ████    ████        │
    ; │            ████    ████        │
    db $04,$04             ; width, height
    db $03,$85,$85,$00     ; base
    db $85,$94,$80,$01     ; line 2, from the base
    db $83,$00,$01,$05     ; line 3, from base
    db $00,$00,$83,$04     ; topo
    db $29                 ; animation control

    ; $6104 | Table 02, 4 × 4 characters
    ; │                ████████████    │
    ; │                ████████████    │
    ; │████████                ████    │
    ; │████████                ████    │
    ; │    ████████████████████████    │
    ; │    ██████▀▀▀▀▀█████████████    │
    ; │    ██████▀▀▀▀▀█████████        │
    ; │    ████████████████████        │
    ; │████████    ████    ████        │
    ; │████████    ████    ████        │
    ; │            ████    ████        │
    ; │            ████    ████        │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04             ; width, height
    db $00,$00,$00,$00     ; base
    db $03,$85,$85,$00     ; line 2, from the base
    db $85,$94,$80,$01     ; line 3, from base
    db $83,$00,$03,$05     ; topo
    db $03                 ; animation control
    db $C9,$27             ; $6117, end of sequence and retreat

    ; $6119 | Table 03, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │    ████████████                │
    ; │    ████████████                │
    ; │    ████    ████                │
    ; │    ████    ████                │
    ; │    ████                ████████│
    ; │    ████                ████████│
    ; │    ████████████████████████    │
    ; │    ██████████████▀▀▀▀▀█████    │
    ; │        ██████████▀▀▀▀▀█████    │
    ; │        ████████████████████    │
    ; │        ████    ████    ████████│
    ; │        ████    ████    ████████│
    ; │        ████    ████            │
    ; │        ████    ████            │
    db $04,$04             ; width, height
    db $00,$05,$05,$03     ; base
    db $02,$80,$94,$05     ; line 2, from the base
    db $85,$02,$00,$83     ; line 3, from base
    db $87,$83,$00,$00     ; topo
    db $A7                 ; animation control

    ; $612C | Table 04, 4 × 4 characters
    ; │    ████████████                │
    ; │    ████████████                │
    ; │    ████                ████████│
    ; │    ████                ████████│
    ; │    ████████████████████████    │
    ; │    ██████████████▀▀▀▀▀█████    │
    ; │        ██████████▀▀▀▀▀█████    │
    ; │        ████████████████████    │
    ; │        ████    ████    ████████│
    ; │        ████    ████    ████████│
    ; │        ████    ████            │
    ; │        ████    ████            │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04             ; width, height
    db $00,$00,$00,$00     ; base
    db $00,$05,$05,$03     ; line 2, from the base
    db $02,$80,$94,$05     ; line 3, from base
    db $85,$03,$00,$83     ; topo
    db $CD                 ; animation control
    db $C9,$27             ; $613F, end of sequence and retreat
    db $C8                 ; $6141, creature's end 05

    ; Creature 06 — Alligator Skull fossil
    ; $6142 | Table 01, 3 × 3 characters
    ; │████████████████████    │
    ; │████████████████████    │
    ; │████    ████    ████████│
    ; │████    ████    ████████│
    ; │                ████████│
    ; │                ████ ███│
    ; │                ██▄▄ ▄▄█│
    ; │                ████▄███│
    ; │████    ████    ████████│
    ; │████    ████    ████████│
    ; │████████████████████    │
    ; │████████████████████    │
    db $03,$03             ; width, height
    db $82,$82,$07         ; base
    db $00,$00,$95         ; line 2, from the base
    db $07,$07,$82         ; topo
    db $01                 ; animation control

    ; $614E | Table 02, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████ ███████    │
    ; │██████████▄▄ ▄▄█████████│
    ; │████████████▄███████████│
    ; │████                ████│
    ; │████                ████│
    ; │████████        ████████│
    ; │████████        ████████│
    ; │████                ████│
    ; │████                ████│
    ; │████████        ████████│
    ; │████████        ████████│
    db $03,$03             ; width, height
    db $82,$00,$81         ; base
    db $82,$00,$81         ; line 2, from the base
    db $81,$95,$82         ; topo
    db $01                 ; animation control

    ; $615A | Table 03, 3 × 3 characters
    ; │    ████████████████████│
    ; │    ████████████████████│
    ; │████████    ████    ████│
    ; │████████    ████    ████│
    ; │████████                │
    ; │████ ███                │
    ; │██▄▄ ▄▄█                │
    ; │████▄███                │
    ; │████████    ████    ████│
    ; │████████    ████    ████│
    ; │    ████████████████████│
    ; │    ████████████████████│
    db $03,$03             ; width, height
    db $84,$81,$81         ; base
    db $95,$00,$00         ; line 2, from the base
    db $81,$84,$84         ; topo
    db $01                 ; animation control

    ; $6166 | Table 04, 3 × 3 characters
    ; │████████        ████████│
    ; │████████        ████████│
    ; │████                ████│
    ; │████                ████│
    ; │████████        ████████│
    ; │████████        ████████│
    ; │████                ████│
    ; │████                ████│
    ; │████████████████████████│
    ; │████████████ ███████████│
    ; │    ██████▄▄ ▄▄█████    │
    ; │    ████████▄███████    │
    db $03,$03             ; width, height
    db $84,$95,$07         ; base
    db $07,$00,$84         ; line 2, from the base
    db $07,$00,$84         ; topo
    db $01                 ; animation control
    db $C9,$31             ; $6172, end of sequence and retreat
    db $C8                 ; $6174, end of creature 06

    ; Creature 07 — Kanibal K. Beção
    ; $6175 | Table 01, 3 × 4 characters
    ; │        ██▀██▀██████████│
    ; │        ██▄██▄██████████│
    ; │        ████████████████│
    ; │        ████████████████│
    ; │            ████████████│
    ; │            ████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │            ████        │
    ; │        ████████        │
    ; │        ████████        │
    db $03,$04             ; width, height
    db $00,$81,$00         ; base
    db $00,$85,$00         ; line 2, from the base
    db $87,$81,$07         ; line 3, from base
    db $00,$8B,$80         ; topo
    db $30                 ; animation control

    ; $6184 | Table 02, 3 × 4 characters
    ; │        ██▀██▀██████████│
    ; │        ██▄██▄██████████│
    ; │        ████████████████│
    ; │        ████████████████│
    ; │            ████████████│
    ; │            ████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │            ████        │
    ; │            ████        │
    ; │        ████████████    │
    ; │        ████████████    │
    ; │        ████    ████████│
    ; │        ████    ████████│
    ; │    ████████        ████│
    ; │    ████████        ████│
    db $03,$04             ; width, height
    db $87,$05,$84         ; base
    db $00,$81,$04         ; line 2, from the base
    db $87,$81,$07         ; line 3, from base
    db $00,$8B,$80         ; topo
    db $30                 ; animation control

    ; $6193 | Table 03, 3 × 4 characters
    ; │        ██▀██▀██████████│
    ; │        ██▄██▄██████████│
    ; │        ████████████████│
    ; │        ████████████████│
    ; │            ████████████│
    ; │            ████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │            ████        │
    ; │            ████        │
    ; │████        ████        │
    ; │████        ████        │
    ; │████████████████████████│
    ; │████████████████████████│
    ; │                    ████│
    ; │                    ████│
    db $03,$04             ; width, height
    db $03,$03,$84         ; base
    db $04,$85,$00         ; line 2, from the base
    db $87,$81,$07         ; line 3, from base
    db $00,$8B,$80         ; topo
    db $03                 ; animation control
    db $C9,$2E             ; $61A2, end of sequence and retreat

    ; $61A4 | Table 04, 3 × 4 characters
    ; │██████████▀██▀██        │
    ; │██████████▄██▄██        │
    ; │████████████████        │
    ; │████████████████        │
    ; │████████████            │
    ; │████████████            │
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████            │
    ; │        ████████        │
    ; │        ████████        │
    db $03,$04             ; width, height
    db $00,$82,$00         ; base
    db $00,$05,$00         ; line 2, from the base
    db $84,$82,$04         ; line 3, from base
    db $80,$8B,$00         ; topo
    db $AE                 ; animation control

    ; $61B3 | Table 05, 3 × 4 characters
    ; │██████████▀██▀██        │
    ; │██████████▄██▄██        │
    ; │████████████████        │
    ; │████████████████        │
    ; │████████████            │
    ; │████████████            │
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │        ████            │
    ; │        ████            │
    ; │    ████████████        │
    ; │    ████████████        │
    ; │████████    ████        │
    ; │████████    ████        │
    ; │████        ████████    │
    ; │████        ████████    │
    db $03,$04             ; width, height
    db $07,$85,$04         ; base
    db $87,$82,$00         ; line 2, from the base
    db $84,$82,$04         ; line 3, from base
    db $80,$8B,$00         ; topo
    db $AE                 ; animation control

    ; $61C2 | Table 06, 3 × 4 characters
    ; │██████████▀██▀██        │
    ; │██████████▄██▄██        │
    ; │████████████████        │
    ; │████████████████        │
    ; │████████████            │
    ; │████████████            │
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │        ████            │
    ; │        ████            │
    ; │        ████        ████│
    ; │        ████        ████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████                    │
    ; │████                    │
    db $03,$04             ; width, height
    db $07,$03,$03         ; base
    db $00,$05,$87         ; line 2, from the base
    db $84,$82,$04         ; line 3, from base
    db $80,$8B,$00         ; topo
    db $DB                 ; animation control
    db $C9,$2E             ; $61D1, end of sequence and indentation
    db $C8                 ; $61D3, creature end 07

    ; Creature 08 — Alligator
    ; $61D4 | Table 01, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │████████████████████            │
    ; │████████████████████            │
    ; │████    ████    ████████████████│
    ; │████    ████    ████████████████│
    ; │                    ███████▀▀███│
    ; │                    ███████▄▄███│
    ; │                        ████████│
    ; │                        ████████│
    ; │████    ████    ████████████████│
    ; │████    ████    ████████████████│
    ; │████████████████████            │
    ; │████████████████████            │
    ; │                                │
    ; │                                │
    db $04,$04             ; width, height
    db $03,$03,$01,$00     ; base
    db $04,$04,$83,$80     ; line 2, from the base
    db $01,$01,$84,$9B     ; line 3, from base
    db $83,$83,$04,$00     ; topo
    db $29                 ; animation control

    ; $61E7 | Table 02, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                    ████████████│
    ; │                    ████████████│
    ; │███████████████████████████▀▀███│
    ; │███████████████████████████▄▄███│
    ; │████    ████    ████    ████████│
    ; │████    ████    ████    ████████│
    ; │    ████    ████    ████████████│
    ; │    ████    ████    ████████████│
    ; │████████████████████████        │
    ; │████████████████████████        │
    ; │                                │
    ; │                                │
    db $04,$04             ; width, height
    db $03,$03,$03,$00     ; base
    db $86,$86,$86,$80     ; line 2, from the base
    db $83,$83,$81,$9B     ; line 3, from base
    db $00,$00,$00,$00     ; topo
    db $03                 ; animation control
    db $C9,$27             ; $61FA, end of sequence and retreat

    ; $61FC | Table 03, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │            ████████████████████│
    ; │            ████████████████████│
    ; │████████████████    ████    ████│
    ; │████████████████    ████    ████│
    ; │███▀▀███████                    │
    ; │███▄▄███████                    │
    ; │████████                        │
    ; │████████                        │
    ; │████████████████    ████    ████│
    ; │████████████████    ████    ████│
    ; │            ████████████████████│
    ; │            ████████████████████│
    ; │                                │
    ; │                                │
    db $04,$04             ; width, height
    db $00,$02,$03,$03     ; base
    db $80,$83,$87,$87     ; line 2, from the base
    db $9B,$07,$02,$02     ; line 3, from base
    db $00,$87,$83,$83     ; topo
    db $A7                 ; animation control

    ; $620F | Table 04, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │████████████                    │
    ; │████████████                    │
    ; │███▀▀███████████████████████████│
    ; │███▄▄███████████████████████████│
    ; │████████    ████    ████    ████│
    ; │████████    ████    ████    ████│
    ; │████████████    ████    ████    │
    ; │████████████    ████    ████    │
    ; │        ████████████████████████│
    ; │        ████████████████████████│
    ; │                                │
    ; │                                │
    db $04,$04             ; width, height
    db $00,$03,$03,$03     ; base
    db $80,$06,$06,$06     ; line 2, from the base
    db $9B,$82,$83,$83     ; line 3, from base
    db $00,$00,$00,$00     ; topo
    db $CD                 ; animation control
    db $C9,$27             ; $6222, end of sequence and retreat
    db $C8                 ; $6224, end of creature 08.

    ; Creature 09 — Space Slayer Invader
    ; $6225 | Table 01, 3 × 4 characters
    ; │    ████████████        │
    ; │    ████████████        │
    ; │████████████████████    │
    ; │████████████████████    │
    ; │████    ████    ████    │
    ; │████    ████    ████    │
    ; │████████████████████    │
    ; │████████████████████    │
    ; │    ████    ████        │
    ; │    ████    ████        │
    ; │    ████    ████        │
    ; │    ████    ████        │
    ; │    ████    ████████    │
    ; │    ████    ████████    │
    ; │████████                │
    ; │████████                │
    db $03,$04             ; width, height
    db $81,$02,$01         ; base
    db $85,$85,$00         ; line 2, from the base
    db $82,$82,$05         ; line 3, from base
    db $81,$80,$04         ; topo
    db $01                 ; animation control

    ; $6234 | Table 02, 3 × 4 characters
    ; │    ████████████        │
    ; │    ████████████        │
    ; │████████████████████    │
    ; │████████████████████    │
    ; │████    ████    ████    │
    ; │████    ████    ████    │
    ; │████████████████████    │
    ; │████████████████████    │
    ; │    ████    ████        │
    ; │    ████    ████        │
    ; │    ████    ████        │
    ; │    ████    ████        │
    ; │████████    ████        │
    ; │████████    ████        │
    ; │            ████████    │
    ; │            ████████    │
    db $03,$04             ; width, height
    db $03,$85,$04         ; base
    db $85,$85,$00         ; line 2, from the base
    db $82,$82,$05         ; line 3, from base
    db $81,$80,$04         ; topo
    db $01                 ; animation control
    db $C9,$1F             ; $6243, end of sequence and retreat
    db $C8                 ; $6245, end of creature 09.

    ; Creature 10 — Crawling Fish
    ; $6246 | Table 01, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │        ████████        ████████│
    ; │        ████████        ████████│
    ; │    ██████▀██▀██        ████    │
    ; │    ██████▄██▄██        ████    │
    ; │████████████████████    ████    │
    ; │████████████████████    ████    │
    ; │                ████████████    │
    ; │                ████████████    │
    ; │████    ████    ████    ████    │
    ; │████    ████    ████    ████    │
    ; │████████████████████    ████    │
    ; │████████████████████    ████    │
    ; │    ████████████        ████████│
    ; │    ████████████        ████████│
    db $04,$04             ; width, height
    db $84,$80,$01,$82     ; base
    db $04,$04,$07,$05     ; line 2, from the base
    db $81,$8B,$04,$05     ; line 3, from base
    db $00,$83,$00,$83     ; topo
    db $29                 ; animation control

    ; $6259 | Table 02, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │        ████████                │
    ; │        ████████                │
    ; │    ██████▀██▀██        ████████│
    ; │    ██████▄██▄██        ████████│
    ; │████████████████████    ████    │
    ; │████████████████████    ████    │
    ; │████    ████    ████████████    │
    ; │████    ████    ████████████    │
    ; │                ████    ████    │
    ; │                ████    ████    │
    ; │████████████████████    ████████│
    ; │████████████████████    ████████│
    ; │    ████████████                │
    ; │    ████████████                │
    db $04,$04             ; width, height
    db $84,$80,$01,$03     ; base
    db $01,$01,$07,$05     ; line 2, from the base
    db $81,$8B,$04,$07     ; line 3, from base
    db $00,$83,$00,$00     ; topo
    db $03                 ; animation control
    db $C9,$27             ; $626C, end of sequence and retreat

    ; $626E | Table 03, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │████████        ████████        │
    ; │████████        ████████        │
    ; │    ████        ██▀██▀██████    │
    ; │    ████        ██▄██▄██████    │
    ; │    ████    ████████████████████│
    ; │    ████    ████████████████████│
    ; │    ████████████                │
    ; │    ████████████                │
    ; │    ████    ████    ████    ████│
    ; │    ████    ████    ████    ████│
    ; │    ████    ████████████████████│
    ; │    ████    ████████████████████│
    ; │████████        ████████████    │
    ; │████████        ████████████    │
    db $04,$04             ; width, height
    db $81,$02,$80,$07     ; base
    db $85,$84,$87,$87     ; line 2, from the base
    db $85,$87,$8B,$82     ; line 3, from base
    db $83,$00,$83,$00     ; topo
    db $A7                 ; animation control

    ; $6281 | Table 04, 4 × 4 characters
    ; │                                │
    ; │                                │
    ; │                ████████        │
    ; │                ████████        │
    ; │████████        ██▀██▀██████    │
    ; │████████        ██▄██▄██████    │
    ; │    ████    ████████████████████│
    ; │    ████    ████████████████████│
    ; │    ████████████    ████    ████│
    ; │    ████████████    ████    ████│
    ; │    ████    ████                │
    ; │    ████    ████                │
    ; │████████    ████████████████████│
    ; │████████    ████████████████████│
    ; │                ████████████    │
    ; │                ████████████    │
    db $04,$04             ; width, height
    db $03,$02,$80,$07     ; base
    db $85,$84,$02,$02     ; line 2, from the base
    db $84,$87,$8B,$82     ; line 3, from base
    db $00,$00,$83,$00     ; topo
    db $CD                 ; animation control
    db $C9,$27             ; $6294, end of sequence and retreat
    db $C8                 ; $6296, end of creature 10.

    ; Creature 11 — Mysterious Alien
    ; $6297 | Table 01, 3 × 3 characters
    ; │        ████████████    │
    ; │        ████████████    │
    ; │                ████████│
    ; │                ████████│
    ; │████        ████    ████│
    ; │████        ████    ████│
    ; │████    ████        ████│
    ; │████    ████        ████│
    ; │████████                │
    ; │████████                │
    ; │    ████████████        │
    ; │    ████████████        │
    db $03,$03             ; width, height
    db $84,$83,$00         ; base
    db $05,$06,$85         ; line 2, from the base
    db $00,$03,$82         ; topo
    db $01                 ; animation control

    ; $62A3 | Table 02, 3 × 3 characters
    ; │    ████████████        │
    ; │    ████████████        │
    ; │████████                │
    ; │████████                │
    ; │████    ████        ████│
    ; │████    ████        ████│
    ; │████        ████    ████│
    ; │████        ████    ████│
    ; │                ████████│
    ; │                ████████│
    ; │        ████████████    │
    ; │        ████████████    │
    db $03,$03             ; width, height
    db $00,$83,$07         ; base
    db $05,$86,$85         ; line 2, from the base
    db $81,$03,$00         ; topo
    db $01                 ; animation control
    db $C9,$19             ; $62AF, end of sequence and retreat
    db $C8                 ; $62B1, end of creature 11

    ; Creature 12 — Celluloid
    ; $62B2 | Table 01, 3 × 3 characters
    ; │                        │
    ; │                        │
    ; │        ████████        │
    ; │        ████████        │
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │                        │
    ; │                        │
    ; │        ████████        │
    ; │        ████████        │
    db $03,$03             ; width, height
    db $00,$83,$00         ; base
    db $05,$08,$85         ; line 2, from the base
    db $00,$83,$00         ; topo
    db $01                 ; animation control

    ; $62BE | Table 02, 3 × 3 characters
    ; │        ████████        │
    ; │        ████████        │
    ; │                        │
    ; │                        │
    ; │    ████▀▄▀▄▀▄▀▄    ████│
    ; │    ████▀▄▀▄▀▄▀▄    ████│
    ; │    ████▀▄▀▄▀▄▀▄    ████│
    ; │    ████▀▄▀▄▀▄▀▄    ████│
    ; │                        │
    ; │                        │
    ; │        ████████        │
    ; │        ████████        │
    db $03,$03             ; width, height
    db $00,$83,$00         ; base
    db $85,$08,$85         ; line 2, from the base
    db $00,$03,$00         ; topo
    db $01                 ; animation control

    ; $62CA | Table 03, 3 × 3 characters
    ; │        ████████        │
    ; │        ████████        │
    ; │                        │
    ; │                        │
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │████    ▀▄▀▄▀▄▀▄    ████│
    ; │        ████████        │
    ; │        ████████        │
    ; │                        │
    ; │                        │
    db $03,$03             ; width, height
    db $00,$03,$00         ; base
    db $05,$08,$85         ; line 2, from the base
    db $00,$03,$00         ; topo
    db $01                 ; animation control

    ; $62D6 | Table 04, 3 × 3 characters
    ; │        ████████        │
    ; │        ████████        │
    ; │                        │
    ; │                        │
    ; │████    ▀▄▀▄▀▄▀▄████    │
    ; │████    ▀▄▀▄▀▄▀▄████    │
    ; │████    ▀▄▀▄▀▄▀▄████    │
    ; │████    ▀▄▀▄▀▄▀▄████    │
    ; │                        │
    ; │                        │
    ; │        ████████        │
    ; │        ████████        │
    db $03,$03             ; width, height
    db $00,$83,$00         ; base
    db $05,$08,$05         ; line 2, from the base
    db $00,$03,$00         ; topo
    db $01                 ; animation control
    db $C9,$31             ; $62E2, end of sequence and retreat
    db $C8                 ; $62E4, creature's end 12

    ; Creature 13 — Flying Pine
    ; $62E5 | Table 01, 4 × 4 characters
    ; │                ████            │
    ; │                ████            │
    ; │                ████            │
    ; │                ████            │
    ; │            ████████████        │
    ; │            ████████████        │
    ; │            ████████████        │
    ; │            ████████████        │
    ; │        ████████████████████    │
    ; │        ████████████████████    │
    ; │        ████████████████████    │
    ; │        ████████████████████    │
    ; │    ████████████████████████████│
    ; │    ████████████████████████████│
    ; │                ████            │
    ; │                ████            │
    db $04,$04             ; width, height
    db $02,$03,$07,$03     ; base
    db $00,$80,$80,$05     ; line 2, from the base
    db $00,$85,$80,$00     ; line 3, from base
    db $00,$00,$05,$00     ; topo
    db $01                 ; animation control
    db $C9,$14             ; $62F8, end of sequence and retreat
    db $C8                 ; $62FA, end of creature 13

    ; Creature 14 — Mystic Swivel Mask
    ; $62FB | Table 01, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████    ████    ████████│
    ; │████    ████    ████████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████████        ████████│
    ; │████████        ████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$83,$07         ; base
    db $82,$82,$80         ; line 2, from the base
    db $81,$80,$82         ; topo
    db $01                 ; animation control

    ; $6307 | Table 02, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████████    ████    ████│
    ; │████████    ████    ████│
    ; │████████████████    ████│
    ; │████████████████    ████│
    ; │████████    ████████████│
    ; │████████    ████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$81,$07         ; base
    db $80,$81,$85         ; line 2, from the base
    db $81,$80,$82         ; topo
    db $01                 ; animation control

    ; $6313 | Table 03, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████        ████████│
    ; │████████        ████████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████████    ████    ████│
    ; │████████    ████    ████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$80,$07         ; base
    db $80,$84,$84         ; line 2, from the base
    db $81,$03,$82         ; topo
    db $01                 ; animation control

    ; $631F | Table 04, 3 × 3 characters
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████████    ████████│
    ; │████████████    ████████│
    ; │████    ████████████████│
    ; │████    ████████████████│
    ; │████    ████    ████████│
    ; │████    ████    ████████│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03             ; width, height
    db $84,$80,$07         ; base
    db $05,$07,$80         ; line 2, from the base
    db $81,$07,$82         ; topo
    db $01                 ; animation control
    db $C9,$31             ; $632B, end of sequence and retreat
    db $C8                 ; $632D, end of creature 14

    ; Creature 15 — Poisonous Carpicho
    ; $632E | Table 01, 3 × 3 characters
    ; │        ████████    ████│
    ; │        ████████    ████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████    ████████████│
    ; │████████    ████████████│
    ; │████████████    ████████│
    ; │████████████    ████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████    ████████        │
    ; │████    ████████        │
    db $03,$03             ; width, height
    db $06,$80,$01         ; base
    db $80,$06,$80         ; line 2, from the base
    db $87,$80,$06         ; topo
    db $01                 ; animation control

    ; $633A | Table 02, 3 × 3 characters
    ; │████    ████████        │
    ; │████    ████████        │
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████████    ████████│
    ; │████████████    ████████│
    ; │████████    ████████████│
    ; │████████    ████████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │        ████████    ████│
    ; │        ████████    ████│
    db $03,$03             ; width, height
    db $02,$80,$86         ; base
    db $80,$86,$80         ; line 2, from the base
    db $86,$80,$04         ; topo
    db $01                 ; animation control
    db $C9,$19             ; $6346, end of sequence and retreat
    db $C8                 ; $6348, creature's end 15

    ; $6349–$6482: 16 motion sequences, followed by eight zeros ($6483–$648A).
    ; C9 and indentation close each sequence. Index 6 and 7 repeat the last step.
    db $00,$C9,$02,$FF,$C9,$02,$01,$C9,$02,$DF,$DF,$DF,$DF,$00,$00,$00
    db $00,$00,$00,$21,$21,$21,$21,$C9,$0F,$DE,$DE,$DE,$DE,$FF,$FF,$FF
    db $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$20,$20,$20,$20,$C9,$15,$E0
    db $E0,$E0,$E0,$22,$22,$22,$22,$C9,$09,$E0,$E0,$E0,$01,$C9,$02,$DE
    db $DE,$DE,$DE,$FF,$C9,$02,$DF,$DF,$DF,$DF,$01,$01,$01,$01,$01,$01
    db $01,$21,$21,$21,$21,$01,$01,$01,$01,$01,$01,$01,$C9,$17,$DF,$DF
    db $DF,$DF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$21,$21,$21,$21,$FF,$FF,$FF
    db $FF,$FF,$FF,$FF,$C9,$17,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
    db $FF,$FF,$FF,$FF,$FF,$FF,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
    db $01,$01,$01,$01,$01,$01,$C9,$21,$DF,$DF,$DF,$DF,$21,$21,$21,$21
    db $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$C9,$15,$DF,$DF
    db $DF,$DF,$21,$21,$21,$21,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
    db $FF,$FF,$C9,$15,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
    db $01,$01,$01,$01,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
    db $FF,$FF,$FF,$FF,$C9,$21,$DF,$DF,$DF,$DF,$01,$01,$01,$01,$01,$01
    db $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$21,$21,$21,$21,$FF,$FF
    db $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$C9,$29
    db $DF,$DF,$DF,$DF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
    db $FF,$FF,$FF,$FF,$21,$21,$21,$21,$01,$01,$01,$01,$01,$01,$01,$01
    db $01,$01,$01,$01,$01,$01,$01,$01,$C9,$29,$00,$00,$00,$00,$00,$00
    db $00,$00

imprimir_texto_com_pausa_por_caractere:
    LD A,(DE)                                        ; $648B
    CP $FF                                           ; $648C
    RET Z                                            ; $648E
    SUB $32                                          ; $648F
    LD (HL),A                                        ; $6491
    INC HL                                           ; $6492
    INC DE                                           ; $6493
    CALL tempo_2_com_a_igual_a_15                    ; $6494
    JR imprimir_texto_com_pausa_por_caractere        ; $6497

preparar_tela_normal_e_salto_do_cara:
    ; Notebook, p. 93 (PDF 097). Adjust annotation, load D_FILE and change a byte in 4FA0.
    LD HL,(D_FILE)                                   ; $6499
    LD A,$A                                          ; $649C
    LD ($4FA0),A                                     ; $649E
    RET                                              ; $64A1

obter_deslocamento_entre_bordas:
    LD DE,$C                                         ; $64A2
    LD B,$1                                          ; $64A5
    RET                                              ; $64A7
    ; $64A8–$64FD: bytes of the RAM image.
    db $00,$00  ; bytes prior to the treasure table
    ; $64AA | Treasury 1 — Silver coin
    ; Design in order of display. The DBs of the frame begin at the base.
    ; │    ████████████████    │
    ; │    ████████████████    │
    ; │████████        ████████│
    ; │████████        ████████│
    ; │████        ▄       ████│
    ; │████      █▀█▀▀     ████│
    ; │████      ▀▀█▀█     ████│
    ; │████      ▀▀█▀▀     ████│
    ; │████████        ████████│
    ; │████████        ████████│
    ; │    ████████████████    │
    ; │    ████████████████    │
    db $03,$03  ; 3 columns × 3 rows
    db $84,$83,$07  ; │▜▄▛│
    db $05,$0D,$85  ; │▌$▐│
    db $81,$03,$82  ; │▟▀▙│
    db $C9  ; delimitador $C9
    ; $64B6 | Treasure 2 — Money bag
    ; Design in order of display. The DBs of the frame begin at the base.
    ; │████████████████████████│
    ; │████████████████████████│
    ; │        ████████        │
    ; │        ████████        │
    ; │    ████████▀███████    │
    ; │    ██████ ▄ ▄▄█████    │
    ; │██████████▄▄ ▄ █████████│
    ; │██████████▄▄ ▄▄█████████│
    ; │████████████▀███████████│
    ; │██████████ ▄ ▄▄█████████│
    ; │    ██████▄▄ ▄ █████    │
    ; │    ██████▄▄ ▄▄█████    │
    db $03,$03  ; 3 columns × 3 rows
    db $84,$8D,$07  ; │▜⟨inv:$⟩▛│
    db $81,$8D,$82  ; │▟⟨inv:$⟩▙│
    db $03,$80,$03  ; │▀█▀│
    db $C9  ; delimitador $C9
    ; $64C2 | Treasure 3 — Jewelry chest
    ; Design in order of display. The DBs of the frame begin at the base.
    ; │▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀│
    ; │▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │████▀███████▀███████▀███│
    ; │██ ▄ ▄▄███ ▄ ▄▄███ ▄ ▄▄█│
    ; │██▄▄ ▄ ███▄▄ ▄ ███▄▄ ▄ █│
    ; │██▄▄ ▄▄███▄▄ ▄▄███▄▄ ▄▄█│
    ; │████████████████████████│
    ; │████████████████████████│
    ; │▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀│
    ; │▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀▄▀│
    db $03,$03  ; 3 columns × 3 rows
    db $89,$89,$89  ; │🮑🮑🮑│
    db $8D,$8D,$8D  ; │⟨inv:$⟩⟨inv:$⟩⟨inv:$⟩│
    db $8A,$8A,$8A  ; │🮒🮒🮒│
    db $C9  ; delimitador $C9
    ; $64CE | Treasury 4 — Gold coin
    ; Design in order of display. The DBs of the frame begin at the base.
    ; │        ████▀███        │
    ; │        ██ ▄ ▄▄█        │
    ; │    ██████▄▄ ▄ █████    │
    ; │    ██████▄▄ ▄▄█████    │
    ; │████▀███        ████▀███│
    ; │██ ▄ ▄▄█        ██ ▄ ▄▄█│
    ; │██▄▄ ▄ █        ██▄▄ ▄ █│
    ; │██▄▄ ▄▄█        ██▄▄ ▄▄█│
    ; │    ████████▀███████    │
    ; │    ██████ ▄ ▄▄█████    │
    ; │        ██▄▄ ▄ █        │
    ; │        ██▄▄ ▄▄█        │
    db $03,$03  ; 3 columns × 3 rows
    db $02,$8D,$01  ; │▝⟨inv:$⟩▘│
    db $8D,$00,$8D  ; │⟨inv:$⟩␠⟨inv:$⟩│
    db $87,$8D,$04  ; │▗⟨inv:$⟩▖│
    db $C9  ; delimitador $C9
    ; $64DA | Treasure 5 — Medallion of Brightness
    ; Design in order of display. The DBs of the frame begin at the base.
    ; │████▀███        ████▀███│
    ; │██ ▄ ▄▄█        ██ ▄ ▄▄█│
    ; │██▄▄ ▄ █        ██▄▄ ▄ █│
    ; │██▄▄ ▄▄█        ██▄▄ ▄▄█│
    ; │        ████▀███        │
    ; │        ██ ▄ ▄▄█        │
    ; │        ██▄▄ ▄ █        │
    ; │        ██▄▄ ▄▄█        │
    ; │████▀███        ████▀███│
    ; │██ ▄ ▄▄█        ██ ▄ ▄▄█│
    ; │██▄▄ ▄ █        ██▄▄ ▄ █│
    ; │██▄▄ ▄▄█        ██▄▄ ▄▄█│
    db $03,$03  ; 3 columns × 3 rows
    db $8D,$00,$8D  ; │⟨inv:$⟩␠⟨inv:$⟩│
    db $00,$8D,$00  ; │␠⟨inv:$⟩␠│
    db $8D,$00,$8D  ; │⟨inv:$⟩␠⟨inv:$⟩│
    db $C9  ; delimitador $C9
    ; $64E6 | Treasure 6 — Valuable Cedula
    ; Design in order of display. The DBs of the frame begin at the base.
    ; │████▀███████████████▀███│
    ; │██ ▄ ▄▄███████████ ▄ ▄▄█│
    ; │██▄▄ ▄ █        ██▄▄ ▄ █│
    ; │██▄▄ ▄▄█        ██▄▄ ▄▄█│
    ; │████▀███████████████▀███│
    ; │██ ▄ ▄▄███████████ ▄ ▄▄█│
    ; │██▄▄ ▄ ███████████▄▄ ▄ █│
    ; │██▄▄ ▄▄███████████▄▄ ▄▄█│
    ; │████▀███        ████▀███│
    ; │██ ▄ ▄▄█        ██ ▄ ▄▄█│
    ; │██▄▄ ▄ ███████████▄▄ ▄ █│
    ; │██▄▄ ▄▄███████████▄▄ ▄▄█│
    db $03,$03  ; 3 columns × 3 rows
    db $8D,$83,$8D  ; │⟨inv:$⟩▄⟨inv:$⟩│
    db $8D,$80,$8D  ; │⟨inv:$⟩█⟨inv:$⟩│
    db $8D,$03,$8D  ; │⟨inv:$⟩▀⟨inv:$⟩│
    db $C9  ; delimitador $C9
    ; $64F2 | Treasure 7 — Precious Ark
    ; Design in order of display. The DBs of the frame begin at the base.
    ; │    ████████▀███████    │
    ; │    ██████ ▄ ▄▄█████    │
    ; │██████████▄▄ ▄ █████████│
    ; │██████████▄▄ ▄▄█████████│
    ; │████▀███████▀███████▀███│
    ; │██ ▄ ▄▄███ ▄ ▄▄███ ▄ ▄▄█│
    ; │██▄▄ ▄ ███▄▄ ▄ ███▄▄ ▄ █│
    ; │██▄▄ ▄▄███▄▄ ▄▄███▄▄ ▄▄█│
    ; │████▀███████▀███████▀███│
    ; │██ ▄ ▄▄███ ▄ ▄▄███ ▄ ▄▄█│
    ; │██▄▄ ▄ ███▄▄ ▄ ███▄▄ ▄ █│
    ; │██▄▄ ▄▄███▄▄ ▄▄███▄▄ ▄▄█│
    db $03,$03  ; 3 columns × 3 rows
    db $8D,$8D,$8D  ; │⟨inv:$⟩⟨inv:$⟩⟨inv:$⟩│
    db $8D,$8D,$8D  ; │⟨inv:$⟩⟨inv:$⟩⟨inv:$⟩│
    db $81,$8D,$82  ; │▟⟨inv:$⟩▙│
    db $C9  ; delimitador $C9

tempo_2_com_a_igual_a_15:
    LD A,$F                                          ; $64FE

tempo_2:
    PUSH HL                                          ; $6500  ‘Time 2’ entry, called in the presentation and in the game.
    LD HL,$0                                         ; $6501

aguardar_contador_tempo_2:
    CP H                                             ; $6504
    INC HL                                           ; $6505
    JR NZ,aguardar_contador_tempo_2                  ; $6506
    POP HL                                           ; $6508
    RET                                              ; $6509

copiar_rodape_e_restaurar_pagina_normal:
    LD DE,$2F8                                       ; $650A
    ADD HL,DE                                        ; $650D
    EX DE,HL                                         ; $650E
    LD HL,(UM)                                       ; $650F
    PUSH HL                                          ; $6512
    LD BC,$2D7                                       ; $6513
    ADD HL,BC                                        ; $6516
    LD B,$20                                         ; $6517

preencher_faixa_do_rodape_normal:
    LD (HL),$8A                                      ; $6519
    INC HL                                           ; $651B
    DJNZ preencher_faixa_do_rodape_normal            ; $651C
    LD B,$20                                         ; $651E

copiar_caractere_do_rodape_normal:
    INC HL                                           ; $6520
    LD A,(DE)                                        ; $6521
    LD (HL),A                                        ; $6522
    INC DE                                           ; $6523
    DJNZ copiar_caractere_do_rodape_normal           ; $6524
    POP HL                                           ; $6526
    RET                                              ; $6527

testar_borda_para_troca_de_tela:
    PUSH HL                                          ; $6528
    ADD HL,DE                                        ; $6529
    LD E,$42                                         ; $652A
    LD B,$3                                          ; $652C

procurar_separador_do_rodape_na_borda:
    LD A,(HL)                                        ; $652E
    CP $8A                                           ; $652F
    JR Z,sair_do_teste_de_borda                      ; $6531
    ADD HL,DE                                        ; $6533
    DJNZ procurar_separador_do_rodape_na_borda       ; $6534
    CP E                                             ; $6536

sair_do_teste_de_borda:
    POP HL                                           ; $6537
    RET                                              ; $6538

restaurar_retorno_condicional_do_cara:
    LD A,$C8                                         ; $6539
    LD ($4F11),A                                     ; $653B
    LD BC,$62                                        ; $653E
    RET                                              ; $6541

ajustar_corda_se_posicao_diferente:
    ; Notebook, p. 94-A (PDF 099). Two loose sequences, 25922 and 25936, with pointer adjustment
    ; and keyboard test.
    JR Z,guardar_posicao_e_contador_da_corda         ; $6542
    DEC C                                            ; $6544
    DEC C                                            ; $6545
    DEC HL                                           ; $6546
    DEC HL                                           ; $6547

guardar_posicao_e_contador_da_corda:
    LD A,C                                           ; $6548
    LD (CONTADOR_CORDA),A                            ; $6549
    LD (CORDA),HL                                    ; $654C
    RET                                              ; $654F

testar_comando_de_descida_na_corda:
    LD A,C                                           ; $6550
    CP $EF                                           ; $6551
    RET NZ                                           ; $6553
    LD A,B                                           ; $6554
    CP $DF                                           ; $6555
    RET                                              ; $6557

ajustar_posicao_ao_fim_do_elevador:
    LD A,(HL)                                        ; $6558
    CP C                                             ; $6559
    JP Z,desenhar_elevador_superior                  ; $655A
    PUSH DE                                          ; $655D
    LD DE,$108                                       ; $655E
    ADD HL,DE                                        ; $6561
    POP DE                                           ; $6562
    JP mover_elevador_e_ajustar_cara                 ; $6563

testar_bit_do_buraco_piscante:
    LD DE,(LINHA_DADOS_TELAS)                        ; $6566
    INC DE                                           ; $656A
    INC DE                                           ; $656B
    INC DE                                           ; $656C
    INC DE                                           ; $656D
    INC DE                                           ; $656E
    INC DE                                           ; $656F
    INC DE                                           ; $6570
    LD A,(DE)                                        ; $6571
    BIT $7,A                                         ; $6572
    RET                                              ; $6574

guardar_bandeira_e_reiniciar_desenho_do_cara:
    LD (BANDEIRA_PULO),A                             ; $6575
    LD A,(PRINT)                                     ; $6578
    CP $0                                            ; $657B
    RET Z                                            ; $657D
    XOR A                                            ; $657E
    LD ($4FA0),A                                     ; $657F
    RET                                              ; $6582
    ; $6583–$6B8A: bytes of the RAM image.
    db $EF,$F7,$2A,$EF,$F5,$01,$EF,$F7,$15,$EF,$F5,$01,$EF,$F7,$0F,$EF
    db $F5,$01,$EF,$F7,$0D,$EF,$F5,$01,$FF,$FF,$09,$EF,$FD,$01,$EF,$F7
    db $12,$EF,$F5,$01,$EF,$F7,$0C,$EF,$F5,$01,$EF,$F7,$08,$EF,$F5,$01
    db $EF,$F7,$07,$EF,$F5,$01,$EF,$F7,$0B,$FF,$FF,$25,$EF,$F7,$1E,$FF
    db $FF,$0F,$EF,$F5,$01,$FF,$FF,$1F,$EF,$DF,$01,$EF,$F7,$0A,$FF,$FF
    db $01,$EF,$F5,$01,$FF,$FF,$1E,$EF,$DF,$01,$EF,$F7,$0D,$FF,$FF,$03
    db $EF,$F5,$01,$EF,$F7,$08,$FF,$FF,$0E,$EF,$F5,$01,$EF,$F7,$0E,$EF
    db $F5,$01,$EF,$F7,$06,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01,$EF,$F7
    db $06,$EF,$F5,$01,$EF,$F7,$09,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01
    db $EF,$F7,$08,$EF,$F5,$01,$EF,$F7,$17,$FF,$FF,$08,$EF,$F7,$13,$EF
    db $F5,$01,$EF,$F7,$10,$EF,$F5,$01,$EF,$F7,$0A,$EF,$F5,$01,$EF,$F7
    db $07,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01
    db $EF,$F7,$0F,$EF,$F5,$01,$EF,$F7,$0D,$F7,$DF,$0B,$FF,$FF,$08,$EF
    db $F7,$06,$EF,$F5,$01,$EF,$F7,$0A,$EF,$F5,$01,$EF,$F7,$06,$EF,$F5
    db $01,$EF,$F7,$06,$EF,$F5,$01,$EF,$F7,$06,$EF,$F5,$01,$EF,$F7,$09
    db $FF,$FF,$07,$EF,$F5,$01,$EF,$F7,$09,$FF,$FF,$19,$EF,$F5,$01,$EF
    db $F7,$08,$EF,$F5,$01,$EF,$F7,$14,$55,$55,$95,$95,$59,$56,$56,$55
    db $56,$15,$26,$25,$52,$54,$20,$95,$54,$24,$08,$05,$40,$14,$00,$15
    db $50,$00,$00,$01,$80,$20,$00,$01,$20,$00,$00,$01,$00,$00,$00,$00
    db $55,$55,$95,$55,$95,$65,$55,$55,$15,$54,$15,$56,$25,$42,$55,$56
    db $25,$60,$25,$50,$09,$40,$25,$60,$09,$00,$02,$50,$02,$40,$06,$00
    db $02,$00,$00,$80,$00,$80,$00,$00,$55,$55,$95,$55,$55,$56,$55,$55
    db $55,$58,$29,$55,$55,$68,$25,$55,$55,$80,$02,$95,$56,$80,$02,$55
    db $58,$00,$00,$29,$68,$00,$00,$25,$80,$00,$00,$02,$80,$00,$00,$02
    db $55,$55,$55,$5A,$55,$55,$55,$55,$50,$55,$55,$50,$A5,$55,$55,$05
    db $50,$50,$55,$00,$05,$05,$55,$00,$50,$00,$5A,$00,$00,$05,$05,$00
    db $A0,$00,$A0,$00,$00,$0A,$00,$00,$00,$F0,$00,$03,$C0,$00,$00,$00
    db $0D,$57,$00,$D5,$5C,$00,$0D,$F0,$29,$58,$3D,$55,$55,$F0,$D5,$57
    db $00,$00,$0A,$55,$5A,$A0,$29,$58,$00,$00,$00,$0A,$00,$00,$00,$80
    db $56,$A9,$6A,$95,$56,$A9,$6A,$95,$10,$F0,$0F,$04,$10,$F0,$0F,$04
    db $24,$24,$18,$18,$24,$24,$18,$18,$07,$34,$1C,$D0,$07,$34,$1C,$D0
    db $02,$A0,$0A,$80,$02,$A0,$0A,$80,$00,$03,$C0,$00,$00,$00,$0F,$00
    db $00,$35,$57,$03,$5C,$03,$D5,$70,$03,$02,$68,$0D,$55,$70,$96,$00
    db $35,$60,$00,$95,$56,$80,$00,$00,$02,$00,$00,$02,$80,$00,$00,$00
    db $6A,$56,$A5,$A9,$5A,$96,$A5,$6A,$03,$13,$00,$0C,$4C,$00,$31,$30
    db $1A,$12,$90,$68,$4A,$41,$A1,$29,$27,$13,$60,$9C,$4D,$82,$71,$36
    db $02,$AA,$00,$0A,$A8,$00,$2A,$A0,$55,$55,$55,$55,$55,$55,$55,$55
    db $49,$96,$26,$25,$62,$62,$62,$26,$41,$04,$00,$01,$00,$40,$40,$04
    db $40,$04,$00,$01,$00,$00,$40,$00,$00,$08,$00,$02,$00,$00,$80,$00
    db $66,$56,$65,$55,$99,$59,$99,$99,$96,$46,$67,$41,$99,$19,$99,$A6
    db $06,$46,$67,$41,$59,$19,$9A,$05,$05,$86,$64,$00,$15,$19,$90,$00
    db $00,$0A,$A8,$00,$00,$2A,$A0,$00,$95,$59,$99,$95,$59,$99,$95,$5A
    db $1D,$D1,$55,$1D,$D1,$55,$1D,$D0,$06,$40,$74,$06,$40,$74,$06,$40
    db $09,$80,$98,$09,$80,$98,$09,$80,$01,$00,$10,$01,$00,$10,$01,$00
    db $A5,$6A,$9A,$A5,$6A,$9A,$A5,$6A,$01,$03,$57,$01,$03,$57,$01,$00
    db $35,$71,$21,$35,$71,$21,$35,$70,$11,$10,$00,$11,$10,$00,$11,$10
    db $20,$20,$00,$20,$20,$00,$20,$20,$55,$5A,$99,$5A,$56,$59,$55,$55
    db $58,$9C,$00,$9C,$90,$21,$01,$C1,$40,$19,$CC,$08,$16,$0D,$0A,$61
    db $76,$20,$5A,$00,$58,$D9,$70,$0A,$A0,$00,$80,$02,$80,$82,$AA,$00
    db $AA,$A5,$5A,$AA,$AA,$A5,$5A,$AA,$30,$31,$4C,$0C,$30,$31,$4C,$0C
    db $1D,$D1,$47,$74,$1D,$D1,$47,$74,$01,$C1,$43,$40,$01,$C1,$43,$40
    db $00,$AA,$AA,$00,$00,$AA,$AA,$00,$00,$00,$0F,$F5,$5F,$F0,$00,$00
    db $03,$F5,$55,$69,$55,$55,$5F,$C0,$29,$55,$57,$D5,$55,$55,$55,$68
    db $00,$0A,$A5,$55,$55,$5A,$A0,$00,$00,$00,$00,$0A,$A0,$00,$00,$00
    db $00,$35,$C3,$5C,$03,$03,$70,$3C,$37,$02,$0A,$5A,$35,$70,$80,$96
    db $08,$03,$5C,$03,$09,$80,$F7,$00,$5F,$25,$56,$25,$70,$C2,$55,$8D
    db $A8,$02,$80,$02,$82,$60,$28,$00,$6A,$9A,$A6,$A9,$AA,$6A,$9A,$A5
    db $0D,$99,$C0,$D9,$9C,$0D,$99,$C0,$18,$DC,$91,$8D,$C9,$18,$DC,$90
    db $24,$20,$62,$42,$06,$24,$20,$60,$09,$CD,$80,$9C,$D8,$09,$CD,$80
    db $F7,$7D,$DF,$77,$DD,$F7,$7D,$DD,$51,$14,$45,$11,$44,$51,$14,$44
    db $51,$14,$45,$11,$44,$51,$14,$44,$51,$14,$45,$11,$44,$51,$14,$44
    db $A2,$28,$8A,$22,$88,$A2,$28,$88,$9A,$AA,$A6,$6A,$AA,$99,$AA,$AA
    db $11,$AA,$44,$46,$A9,$11,$1A,$A4,$11,$24,$44,$44,$91,$11,$12,$44
    db $12,$A8,$44,$4A,$A1,$11,$2A,$84,$2A,$AA,$88,$AA,$AA,$22,$AA,$A8
    db $AA,$56,$AA,$A5,$6A,$AA,$56,$AA,$0D,$89,$C0,$D8,$9C,$0D,$89,$C0
    db $27,$03,$62,$70,$36,$27,$03,$60,$02,$76,$00,$27,$60,$02,$76,$00
    db $00,$20,$00,$02,$00,$00,$20,$00,$9A,$69,$A6,$9A,$69,$A6,$9A,$69
    db $DF,$7D,$F7,$DF,$7D,$F7,$DF,$7D,$41,$04,$10,$41,$04,$10,$41,$04
    db $A6,$9A,$69,$A6,$9A,$69,$A6,$9A,$F7,$DF,$7D,$F7,$DF,$7D,$F7,$DF
    db $40,$40,$04,$04,$40,$40,$04,$04,$55,$55,$55,$55,$55,$55,$55,$55
    db $40,$40,$04,$04,$40,$40,$04,$04,$44,$44,$44,$44,$44,$44,$44,$44
    db $A8,$A8,$A8,$A8,$A8,$A8,$A8,$A8,$00,$DA,$70,$36,$9C,$0D,$A7,$00
    db $71,$40,$14,$50,$05,$14,$01,$4D,$55,$05,$05,$41,$41,$50,$50,$55
    db $61,$40,$14,$50,$05,$14,$01,$49,$00,$9F,$60,$27,$D8,$09,$F6,$00
    db $03,$0F,$33,$32,$0C,$A3,$3C,$A3,$E0,$F0,$30,$83,$80,$C8,$C2,$33
    db $CB,$03,$82,$30,$CA,$0C,$CB,$0C,$30,$20,$28,$C8,$32,$80,$30,$20
    db $CA,$28,$B2,$0F,$0C,$E2,$82,$88,$59,$AA,$69,$AA,$65,$AA,$69,$AA
    db $65,$00,$69,$00,$59,$00,$69,$00,$59,$00,$69,$00,$65,$00,$69,$00
    db $65,$00,$69,$00,$59,$00,$69,$00,$AA,$00,$AA,$00,$AA,$00,$AA,$00
    db $50,$50,$50,$50,$50,$50,$50,$50,$05,$05,$05,$05,$05,$05,$05,$05
    db $05,$05,$05,$05,$05,$05,$05,$05,$50,$50,$50,$50,$50,$50,$50,$50
    db $50,$50,$50,$50,$50,$50,$50,$50,$1A,$86,$A1,$AA,$AA,$4A,$92,$A4
    db $A1,$A8,$6A,$1A,$A4,$A9,$2A,$4A,$6A,$1A,$86,$A1,$4A,$92,$A4,$A9
    db $86,$A1,$A8,$6A,$A9,$2A,$4A,$92,$A8,$AA,$2A,$8A,$A2,$A8,$AA,$2A
    db $55,$55,$6A,$4C,$6A,$55,$55,$55,$6A,$4C,$44,$44,$44,$4C,$6A,$55
    db $F4,$84,$44,$44,$44,$44,$44,$8F,$55,$57,$F4,$84,$44,$87,$F5,$55
    db $55,$55,$55,$57,$F5,$55,$55,$55,$FF,$FC,$FF,$FC,$FF,$FC,$FF,$FC
    db $40,$04,$40,$04,$40,$04,$40,$04,$54,$54,$54,$54,$54,$54,$54,$54
    db $04,$40,$04,$40,$04,$40,$04,$40,$A8,$AA,$A8,$AA,$A8,$AA,$A8,$AA
    db $50,$00,$00,$F0,$00,$01,$40,$00,$50,$01,$40,$50,$14,$31,$40,$40
    db $51,$41,$40,$54,$14,$11,$50,$50,$55,$45,$45,$54,$57,$51,$51,$55
    db $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$34,$70,$00,$34,$70,$00,$34,$70
    db $60,$24,$DC,$60,$24,$DC,$60,$24,$65,$66,$AA,$65,$66,$AA,$65,$66
    db $82,$09,$CD,$82,$09,$CD,$82,$09,$00,$00,$88,$00,$00,$88,$00,$00
    db $FF,$C0,$00,$00,$00,$00,$0F,$FF,$FF,$C9,$86,$45,$C6,$84,$4F,$FF
    db $FF,$C1,$07,$44,$47,$04,$4F,$FF,$FF,$C1,$04,$44,$46,$04,$4F,$FF
    db $FF,$C1,$04,$45,$87,$C7,$4F,$FF

    ; P. 142-A. The 127 four-byte masks correspond to indices 1–127 in byte 7. The
    ; value 0 has its own routine for the hole that opens and closes.
formas_chao:
    ; $6B8B–$6D86: byte[127][4]
    db $00,$00,$00,$00
    db $FF,$FF,$FF,$FF
    db $FF,$FC,$3F,$FF
    db $FC,$3F,$FC,$3F
    db $FC,$3C,$3C,$3F
    db $FE,$00,$00,$3F
    db $FF,$83,$C1,$FF
    db $F0,$E1,$C3,$87
    db $FF,$F8,$3F,$FF
    db $E0,$C1,$83,$07
    db $F8,$00,$00,$1F
    db $FF,$FE,$FF,$FF
    db $FB,$F7,$EF,$DF
    db $D5,$55,$55,$42
    db $F0,$00,$00,$0F
    db $E0,$00,$00,$00
    db $FF,$E0,$00,$3F
    db $FF,$F0,$0F,$FF
    db $F1,$1C,$47,$07
    db $C1,$06,$15,$43
    db $F8,$38,$38,$3F
    db $C0,$0F,$FF,$FF
    db $FF,$80,$00,$00
    db $C0,$00,$00,$03
    db $FB,$DD,$BB,$DF
    db $00,$00,$01,$83
    db $FF,$C0,$01,$FF
    db $FF,$FC,$00,$00
    db $00,$0E,$38,$00
    db $0F,$FF,$FF,$E0
    db $00,$0F,$F0,$00
    db $00,$00,$3F,$FF
    db $41,$04,$10,$42
    db $FE,$FF,$FB,$FF
    db $F8,$00,$0E,$0F
    db $F3,$39,$FF,$FF
    db $E0,$E0,$E0,$E2
    db $77,$3B,$9D,$CE
    db $AA,$AA,$AA,$AA
    db $FC,$00,$00,$0F
    db $FF,$FC,$7F,$FF
    db $5B,$BC,$3D,$DA
    db $FF,$FF,$F0,$00
    db $03,$83,$83,$80
    db $E0,$38,$0E,$03
    db $C0,$00,$3F,$FF
    db $48,$B9,$24,$C2
    db $02,$02,$00,$00
    db $FC,$00,$3F,$FF
    db $E0,$00,$00,$0F
    db $ED,$76,$BB,$57
    db $C1,$83,$FE,$0F
    db $E1,$0C,$10,$40
    db $FF,$00,$00,$7F
    db $00,$10,$04,$00
    db $00,$00,$01,$55
    db $FF,$C0,$FF,$FF
    db $7F,$83,$F8,$20
    db $60,$7F,$FE,$0F
    db $C1,$84,$18,$2F
    db $EA,$AA,$BA,$AA
    db $E0,$00,$00,$1F
    db $C0,$A8,$16,$0A
    db $FD,$FF,$EF,$FF
    db $FD,$FB,$F7,$FF
    db $FD,$EF,$7B,$FF
    db $FD,$DD,$DD,$FF
    db $F7,$77,$77,$7F
    db $FB,$6D,$B6,$FF
    db $C0,$03,$80,$03
    db $FF,$FC,$03,$FF
    db $C1,$84,$5F,$C0
    db $C2,$FF,$85,$FE
    db $EF,$F8,$3F,$F7
    db $FF,$FA,$BF,$AB
    db $C9,$A3,$07,$FF
    db $00,$00,$03,$FF
    db $CF,$FE,$7F,$E3
    db $EF,$8F,$8F,$93
    db $FF,$FF,$FF,$83
    db $C0,$80,$04,$3F
    db $FF,$FF,$FF,$C0
    db $FF,$FC,$00,$1F
    db $00,$01,$00,$00
    db $00,$00,$00,$3F
    db $FF,$C0,$03,$FF
    db $E3,$18,$C6,$33
    db $F1,$0D,$B0,$8F
    db $E0,$83,$82,$0F
    db $FF,$FC,$18,$3F
    db $40,$00,$FF,$FF
    db $0F,$FF,$FF,$00
    db $7B,$83,$83,$9E
    db $00,$38,$E8,$3E
    db $40,$C1,$03,$06
    db $C0,$08,$01,$FF
    db $C0,$10,$10,$13
    db $F0,$01,$01,$07
    db $FF,$83,$F8,$3E
    db $43,$18,$31,$86
    db $FF,$F3,$CF,$FF
    db $FF,$FF,$F0,$42
    db $FF,$F0,$FF,$FF
    db $FF,$F0,$FF,$DF
    db $FF,$83,$FB,$FE
    db $F4,$FF,$F9,$3E
    db $FF,$7F,$F7,$7E
    db $FF,$3F,$FF,$FF
    db $FF,$FD,$7F,$FF
    db $FF,$FF,$C7,$EF
    db $FF,$FF,$C0,$03
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    db $FF,$00,$FF,$00
    ; $6D87–$6D87: bytes of the RAM image.
    db $00

    ; Page 1-A, 48-A, 142, 142-A and 152. Each DB line below is a screen record of 10 bytes.
    ; Sheet 142 counts 313 screens from 001. Sheet 1-A also identifies the 000, which precedes
    ; ELDT.
    ; Bytes 1/2/9/10: creature, position in the high nibble and type on the bass.
    ; Byte 3: movement of the upper (high nibble) and lower (low).
    ; Byte 4: Lake bits 7–5; 4 treasure bit collected; 3 position bit; 2–0 type bits.
    ; Byte 5: clouds in the high bits, or spiders and special cases 04, 05 and 07.
    ; Byte 6: floor rotation, elevator and four common walls.
    ; Byte 7: color in bit 7; floor mask in bits 6–0.
    ; Byte 8: Alligators, rope, carap, blinking walls and blinking hole.
tabela_telas:
    ; $6D88–$79CB: RegistroTela[314]
    db $00,$00,$00,$00,$40,$0A,$06,$00,$75,$00  ; tela 000, $6D88

    ; Fixed screen base 001. Registration 000 starts at 0x6D88.
    ; Page 142. Screen 001 = 28050. Screens 002 and 003 begin at ELDT+10 and ELDT+20.
    ; two bytes at 49F8/49F9 saves the address of the current screen.
ELDT:
    db $00,$00,$00,$00,$41,$00,$02,$00,$75,$00  ; tela 001, $6D92
    db $00,$00,$00,$00,$42,$00,$03,$00,$75,$00  ; tela 002, $6D9C
    db $00,$00,$01,$00,$43,$00,$04,$00,$75,$00  ; tela 003, $6DA6
    db $D1,$00,$10,$00,$44,$00,$04,$00,$75,$00  ; tela 004, $6DB0
    db $00,$00,$01,$00,$45,$00,$05,$00,$71,$00  ; tela 005, $6DBA
    db $00,$00,$00,$01,$46,$00,$00,$00,$72,$00  ; tela 006, $6DC4
    db $00,$00,$01,$00,$00,$00,$06,$04,$72,$00  ; tela 007, $6DCE
    db $00,$00,$00,$A0,$00,$00,$06,$04,$00,$00  ; tela 008, $6DD8
    db $C2,$00,$10,$00,$47,$00,$07,$00,$71,$00  ; tela 009, $6DE2
    db $00,$00,$00,$A0,$48,$00,$88,$00,$00,$00  ; tela 010, $6DEC
    db $71,$00,$00,$02,$49,$00,$04,$00,$3D,$BD  ; tela 011, $6DF6
    db $00,$00,$00,$00,$4A,$26,$09,$00,$00,$00  ; tela 012, $6E00
    db $3D,$BD,$01,$00,$4B,$00,$02,$00,$79,$00  ; tela 013, $6E0A
    db $72,$00,$01,$00,$4C,$00,$02,$00,$42,$C2  ; tela 014, $6E14
    db $C4,$00,$00,$0B,$4D,$38,$09,$00,$00,$00  ; tela 015, $6E1E
    db $00,$00,$00,$00,$4E,$01,$8A,$00,$34,$94  ; tela 016, $6E28
    db $00,$00,$00,$A0,$4F,$00,$0B,$02,$00,$00  ; tela 017, $6E32
    db $35,$00,$10,$00,$70,$00,$0C,$00,$73,$00  ; tela 018, $6E3C
    db $00,$00,$00,$84,$00,$00,$86,$0C,$00,$00  ; tela 019, $6E46
    db $D5,$00,$12,$00,$51,$00,$00,$00,$25,$05  ; tela 020, $6E50
    db $00,$00,$00,$00,$08,$00,$02,$00,$44,$B4  ; tela 021, $6E5A
    db $82,$62,$21,$00,$72,$00,$07,$00,$62,$82  ; tela 022, $6E64
    db $53,$D3,$11,$00,$53,$00,$8D,$00,$53,$D3  ; tela 023, $6E6E
    db $54,$D4,$10,$00,$54,$00,$08,$00,$7D,$00  ; tela 024, $6E78
    db $72,$00,$30,$00,$55,$00,$04,$00,$B9,$D9  ; tela 025, $6E82
    db $00,$00,$00,$E0,$76,$00,$0E,$00,$00,$00  ; tela 026, $6E8C
    db $3C,$8C,$03,$05,$57,$00,$02,$00,$5D,$AD  ; tela 027, $6E96
    db $B2,$00,$AD,$00,$58,$00,$04,$00,$32,$00  ; tela 028, $6EA0
    db $4C,$AD,$00,$00,$59,$00,$00,$00,$4D,$AC  ; tela 029, $6EAA
    db $00,$00,$00,$00,$7A,$23,$09,$00,$00,$00  ; tela 030, $6EB4
    db $22,$72,$33,$00,$5B,$26,$09,$00,$93,$C3  ; tela 031, $6EBE
    db $0D,$ED,$07,$0E,$7C,$00,$0B,$00,$42,$00  ; tela 032, $6EC8
    db $6F,$8F,$00,$00,$5D,$00,$02,$00,$4F,$AF  ; tela 033, $6ED2
    db $00,$00,$00,$00,$16,$00,$01,$00,$00,$00  ; tela 034, $6EDC
    db $00,$00,$0D,$0F,$00,$00,$01,$00,$25,$00  ; tela 035, $6EE6
    db $43,$B3,$0D,$00,$5E,$00,$88,$00,$C2,$A1  ; tela 036, $6EF0
    db $39,$72,$00,$03,$65,$38,$09,$00,$AC,$D1  ; tela 037, $6EFA
    db $C5,$00,$A0,$00,$49,$31,$09,$00,$5D,$00  ; tela 038, $6F04
    db $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; tela 039, $6F0E
    db $00,$00,$00,$E0,$42,$00,$0F,$0B,$00,$00  ; tela 040, $6F18
    db $00,$00,$00,$09,$00,$22,$90,$04,$B6,$00  ; tela 041, $6F22
    db $00,$00,$00,$00,$00,$00,$82,$64,$00,$00  ; tela 042, $6F2C
    db $12,$32,$00,$00,$00,$30,$11,$04,$D4,$F4  ; tela 043, $6F36
    db $00,$00,$00,$A0,$A4,$00,$0B,$80,$00,$00  ; tela 044, $6F40
    db $00,$00,$01,$02,$48,$80,$92,$00,$6C,$8C  ; tela 045, $6F4A
    db $00,$00,$00,$00,$4B,$00,$13,$00,$77,$00  ; tela 046, $6F54
    db $2C,$4C,$01,$04,$6D,$00,$14,$00,$77,$00  ; tela 047, $6F5E
    db $57,$D7,$AA,$00,$CE,$00,$02,$00,$87,$A7  ; tela 048, $6F68
    db $52,$D2,$70,$C0,$80,$00,$15,$08,$00,$00  ; tela 049, $6F72
    db $86,$B6,$00,$07,$00,$00,$16,$04,$1D,$3D  ; tela 050, $6F7C
    db $22,$89,$3D,$00,$6F,$20,$17,$00,$95,$00  ; tela 051, $6F86
    db $04,$F4,$04,$00,$52,$00,$18,$00,$41,$C1  ; tela 052, $6F90
    db $3B,$7B,$00,$00,$74,$3C,$19,$00,$AB,$DB  ; tela 053, $6F9A
    db $00,$00,$00,$00,$00,$31,$1A,$04,$1C,$5B  ; tela 054, $6FA4
    db $27,$D7,$30,$E0,$63,$00,$9B,$01,$00,$00  ; tela 055, $6FAE
    db $B2,$00,$FE,$00,$56,$00,$15,$00,$32,$00  ; tela 056, $6FB8
    db $98,$00,$A1,$05,$73,$00,$15,$00,$58,$88  ; tela 057, $6FC2
    db $00,$00,$00,$AB,$18,$00,$82,$00,$00,$00  ; tela 058, $6FCC
    db $5B,$9B,$00,$A0,$5A,$00,$80,$08,$00,$00  ; tela 059, $6FD6
    db $7A,$00,$10,$00,$55,$00,$0A,$00,$5A,$8A  ; tela 060, $6FE0
    db $00,$00,$00,$00,$19,$20,$1C,$00,$3A,$94  ; tela 061, $6FEA
    db $6E,$9E,$00,$00,$00,$00,$1D,$00,$6E,$9E  ; tela 062, $6FF4
    db $00,$00,$00,$0E,$05,$00,$01,$00,$00,$00  ; tela 063, $6FFE
    db $2E,$4E,$D9,$00,$77,$00,$1E,$00,$BA,$00  ; tela 064, $7008
    db $85,$65,$20,$00,$C6,$40,$1F,$70,$24,$DE  ; tela 065, $7012
    db $B2,$D2,$17,$00,$6C,$30,$01,$00,$B2,$D2  ; tela 066, $701C
    db $00,$00,$00,$00,$14,$31,$20,$00,$00,$00  ; tela 067, $7026
    db $7C,$00,$00,$A0,$DC,$40,$8F,$00,$76,$00  ; tela 068, $7030
    db $B4,$D4,$10,$00,$4A,$03,$09,$00,$63,$73  ; tela 069, $703A
    db $4D,$CD,$CE,$00,$79,$00,$02,$00,$2F,$4F  ; tela 070, $7044
    db $4B,$BF,$11,$00,$D8,$00,$A1,$00,$4E,$B1  ; tela 071, $704E
    db $00,$00,$00,$C0,$BD,$00,$21,$00,$00,$00  ; tela 072, $7058
    db $00,$00,$00,$03,$00,$00,$82,$00,$00,$00  ; tela 073, $7062
    db $55,$C5,$33,$00,$5E,$00,$22,$00,$1A,$8A  ; tela 074, $706C
    db $64,$E7,$1D,$00,$7B,$00,$05,$00,$0A,$38  ; tela 075, $7076
    db $00,$00,$00,$87,$00,$00,$23,$0C,$00,$00  ; tela 076, $7080
    db $D9,$00,$05,$00,$00,$00,$00,$04,$09,$29  ; tela 077, $708A
    db $32,$B2,$33,$00,$48,$40,$09,$00,$08,$E8  ; tela 078, $7094
    db $7B,$00,$06,$00,$89,$80,$04,$00,$1B,$0B  ; tela 079, $709E
    db $AE,$00,$00,$03,$50,$00,$A4,$00,$A1,$D1  ; tela 080, $70A8
    db $27,$47,$54,$00,$71,$00,$25,$00,$23,$43  ; tela 081, $70B2
    db $E4,$00,$00,$C0,$62,$00,$26,$08,$00,$00  ; tela 082, $70BC
    db $A2,$00,$00,$01,$C1,$22,$89,$00,$32,$A7  ; tela 083, $70C6
    db $00,$00,$00,$0A,$1C,$30,$01,$00,$9C,$AC  ; tela 084, $70D0
    db $4A,$B8,$31,$00,$08,$00,$8B,$80,$62,$8C  ; tela 085, $70DA
    db $00,$00,$0B,$00,$6E,$40,$27,$00,$E5,$C5  ; tela 086, $70E4
    db $00,$00,$00,$00,$00,$30,$28,$04,$AD,$DD  ; tela 087, $70EE
    db $6F,$9B,$00,$00,$56,$39,$29,$00,$4E,$84  ; tela 088, $70F8
    db $00,$00,$0D,$00,$7E,$03,$19,$00,$3A,$00  ; tela 089, $7102
    db $B4,$D4,$90,$A9,$CC,$00,$8C,$00,$7F,$A1  ; tela 090, $710C
    db $00,$00,$00,$01,$00,$03,$21,$74,$5D,$9D  ; tela 091, $7116
    db $E5,$00,$33,$00,$85,$00,$95,$50,$E5,$00  ; tela 092, $7120
    db $00,$00,$03,$00,$4D,$00,$2A,$00,$78,$00  ; tela 093, $712A
    db $6E,$9E,$00,$00,$4F,$00,$00,$00,$6B,$96  ; tela 094, $7134
    db $22,$00,$EE,$00,$7D,$01,$00,$00,$0A,$3A  ; tela 095, $713E
    db $27,$00,$20,$A3,$44,$00,$02,$08,$00,$00  ; tela 096, $7148
    db $00,$00,$01,$00,$04,$26,$09,$00,$D3,$00  ; tela 097, $7152
    db $02,$00,$DF,$0E,$60,$00,$2B,$00,$93,$B2  ; tela 098, $715C
    db $34,$74,$00,$00,$41,$00,$AC,$70,$64,$A4  ; tela 099, $7166
    db $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; tela 100, $7170
    db $57,$A7,$00,$00,$1F,$00,$2D,$00,$00,$00  ; tela 101, $717A
    db $00,$00,$00,$04,$04,$38,$89,$00,$AC,$CD  ; tela 102, $7184
    db $9D,$BD,$00,$0C,$42,$04,$2E,$00,$1D,$4D  ; tela 103, $718E
    db $5C,$DC,$00,$00,$C5,$39,$09,$50,$2C,$4C  ; tela 104, $7198
    db $74,$AE,$00,$00,$00,$00,$AF,$04,$44,$54  ; tela 105, $71A2
    db $53,$BF,$30,$00,$43,$22,$09,$00,$83,$93  ; tela 106, $71AC
    db $00,$00,$00,$07,$67,$22,$09,$00,$DB,$00  ; tela 107, $71B6
    db $32,$00,$A0,$00,$0C,$00,$12,$00,$B4,$E4  ; tela 108, $71C0
    db $2D,$6D,$03,$0D,$44,$00,$B0,$00,$2D,$6D  ; tela 109, $71CA
    db $05,$EC,$0D,$00,$10,$30,$31,$00,$38,$68  ; tela 110, $71D4
    db $00,$00,$00,$A0,$00,$00,$32,$06,$61,$81  ; tela 111, $71DE
    db $58,$00,$7A,$03,$46,$00,$0F,$03,$58,$88  ; tela 112, $71E8
    db $00,$00,$00,$E0,$48,$00,$B3,$08,$00,$00  ; tela 113, $71F2
    db $52,$32,$55,$00,$69,$00,$00,$00,$52,$32  ; tela 114, $71FC
    db $3B,$00,$03,$02,$4A,$03,$8B,$80,$5A,$8A  ; tela 115, $7206
    db $A9,$C9,$E0,$80,$4B,$00,$B4,$08,$00,$00  ; tela 116, $7210
    db $1C,$E2,$00,$C0,$24,$00,$02,$00,$00,$00  ; tela 117, $721A
    db $BC,$EC,$00,$A0,$8C,$00,$B5,$50,$00,$00  ; tela 118, $7224
    db $C2,$E2,$00,$00,$00,$22,$36,$64,$83,$D3  ; tela 119, $722E
    db $6D,$8D,$00,$89,$54,$0C,$82,$00,$00,$00  ; tela 120, $7238
    db $02,$E2,$01,$00,$4F,$00,$02,$03,$BF,$00  ; tela 121, $7242
    db $59,$A9,$03,$00,$1B,$00,$37,$00,$32,$00  ; tela 122, $724C
    db $BC,$FC,$00,$0F,$00,$00,$38,$00,$BC,$F4  ; tela 123, $7256
    db $23,$D3,$00,$00,$00,$00,$01,$64,$23,$D3  ; tela 124, $7260
    db $02,$32,$FE,$00,$4E,$00,$39,$00,$92,$C2  ; tela 125, $726A
    db $00,$00,$03,$0F,$10,$38,$31,$00,$5B,$BB  ; tela 126, $7274
    db $2A,$8A,$30,$0F,$50,$00,$3A,$00,$00,$00  ; tela 127, $727E
    db $00,$00,$00,$0F,$00,$00,$BB,$04,$00,$00  ; tela 128, $7288
    db $26,$56,$00,$07,$F1,$41,$16,$00,$25,$45  ; tela 129, $7292
    db $87,$B7,$0C,$07,$92,$02,$00,$00,$87,$B7  ; tela 130, $729C
    db $21,$00,$C0,$A7,$73,$00,$02,$08,$00,$00  ; tela 131, $72A6
    db $A8,$D8,$70,$80,$75,$00,$3C,$00,$02,$22  ; tela 132, $72B0
    db $82,$62,$22,$00,$96,$00,$3D,$00,$82,$62  ; tela 133, $72BA
    db $00,$00,$00,$00,$00,$03,$BE,$05,$68,$88  ; tela 134, $72C4
    db $CC,$F4,$01,$A0,$00,$00,$BF,$04,$FE,$00  ; tela 135, $72CE
    db $49,$B9,$00,$00,$46,$00,$02,$00,$49,$B9  ; tela 136, $72D8
    db $3D,$AD,$00,$00,$44,$00,$02,$00,$3D,$AD  ; tela 137, $72E2
    db $41,$B1,$00,$00,$46,$00,$02,$00,$41,$B1  ; tela 138, $72EC
    db $46,$B6,$00,$00,$44,$00,$02,$00,$46,$B6  ; tela 139, $72F6
    db $43,$B3,$00,$00,$46,$00,$02,$00,$43,$B3  ; tela 140, $7300
    db $4B,$BB,$00,$00,$44,$00,$02,$00,$4B,$BB  ; tela 141, $730A
    db $44,$B4,$00,$00,$46,$00,$02,$00,$44,$B4  ; tela 142, $7314
    db $47,$B7,$00,$00,$44,$00,$02,$00,$47,$B7  ; tela 143, $731E
    db $4E,$BE,$00,$00,$46,$00,$02,$00,$4E,$BE  ; tela 144, $7328
    db $4C,$BC,$00,$00,$44,$00,$02,$00,$4C,$BC  ; tela 145, $7332
    db $4F,$BF,$00,$00,$46,$00,$02,$00,$4F,$BF  ; tela 146, $733C
    db $72,$00,$11,$00,$84,$00,$02,$00,$72,$00  ; tela 147, $7346
    db $75,$00,$11,$00,$86,$00,$02,$00,$75,$00  ; tela 148, $7350
    db $78,$00,$11,$00,$84,$00,$02,$00,$78,$00  ; tela 149, $735A
    db $7A,$00,$11,$00,$86,$00,$02,$00,$7A,$00  ; tela 150, $7364
    db $00,$00,$00,$09,$4F,$20,$09,$00,$00,$00  ; tela 151, $736E
    db $00,$00,$00,$01,$6E,$00,$0C,$00,$00,$00  ; tela 152, $7378
    db $00,$00,$00,$02,$4E,$00,$40,$00,$00,$00  ; tela 153, $7382
    db $00,$00,$00,$03,$6E,$00,$41,$00,$00,$00  ; tela 154, $738C
    db $00,$00,$00,$04,$4E,$00,$42,$00,$00,$00  ; tela 155, $7396
    db $00,$00,$00,$05,$6E,$00,$43,$00,$00,$00  ; tela 156, $73A0
    db $00,$00,$00,$06,$4E,$00,$44,$00,$00,$00  ; tela 157, $73AA
    db $00,$00,$00,$07,$6E,$00,$45,$00,$00,$00  ; tela 158, $73B4
    db $48,$A8,$03,$00,$4E,$04,$02,$61,$21,$C2  ; tela 159, $73BE
    db $00,$00,$00,$00,$25,$0C,$02,$00,$D4,$00  ; tela 160, $73C8
    db $02,$E2,$04,$00,$04,$00,$0F,$00,$B2,$D2  ; tela 161, $73D2
    db $7D,$F5,$00,$00,$00,$30,$46,$04,$73,$AD  ; tela 162, $73DC
    db $58,$98,$03,$00,$00,$00,$01,$03,$58,$98  ; tela 163, $73E6
    db $81,$B1,$03,$01,$B7,$31,$20,$00,$21,$51  ; tela 164, $73F0
    db $43,$D3,$00,$00,$00,$22,$47,$04,$9A,$BA  ; tela 165, $73FA
    db $BF,$00,$30,$A0,$58,$00,$48,$00,$00,$00  ; tela 166, $7404
    db $6E,$D4,$00,$C0,$00,$00,$49,$0C,$00,$00  ; tela 167, $740E
    db $5C,$9C,$00,$00,$5C,$03,$8B,$80,$5C,$9C  ; tela 168, $7418
    db $00,$00,$00,$00,$7A,$23,$CA,$00,$4D,$AD  ; tela 169, $7422
    db $52,$D2,$11,$00,$59,$00,$00,$00,$52,$D2  ; tela 170, $742C
    db $4A,$AA,$30,$00,$7B,$00,$4B,$00,$72,$F5  ; tela 171, $7436
    db $BC,$00,$05,$03,$5D,$00,$4C,$00,$2C,$0C  ; tela 172, $7440
    db $F4,$00,$00,$04,$00,$20,$98,$04,$5E,$8E  ; tela 173, $744A
    db $00,$00,$00,$8B,$18,$00,$01,$00,$00,$00  ; tela 174, $7454
    db $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; tela 175, $745E
    db $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; tela 176, $7468
    db $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; tela 177, $7472
    db $18,$48,$00,$00,$7E,$31,$4D,$00,$00,$00  ; tela 178, $747C
    db $4F,$AF,$00,$00,$5D,$00,$02,$00,$6F,$8F  ; tela 179, $7486
    db $42,$00,$70,$A6,$7C,$00,$00,$00,$00,$00  ; tela 180, $7490
    db $25,$00,$DD,$07,$41,$00,$15,$00,$25,$00  ; tela 181, $749A
    db $00,$00,$00,$A0,$10,$00,$CE,$08,$00,$00  ; tela 182, $74A4
    db $00,$00,$00,$E0,$46,$00,$4F,$58,$00,$00  ; tela 183, $74AE
    db $00,$00,$00,$81,$68,$80,$92,$08,$00,$00  ; tela 184, $74B8
    db $00,$00,$00,$00,$00,$03,$18,$07,$6D,$8D  ; tela 185, $74C2
    db $23,$53,$33,$00,$49,$26,$09,$00,$92,$D1  ; tela 186, $74CC
    db $8D,$B3,$03,$03,$54,$39,$09,$00,$24,$54  ; tela 187, $74D6
    db $2F,$5F,$00,$0D,$56,$26,$09,$00,$8B,$BB  ; tela 188, $74E0
    db $C8,$00,$A0,$00,$4B,$39,$09,$00,$36,$64  ; tela 189, $74EA
    db $22,$00,$DA,$00,$4D,$26,$09,$00,$C2,$00  ; tela 190, $74F4
    db $84,$B4,$09,$00,$50,$39,$09,$00,$92,$B2  ; tela 191, $74FE
    db $A6,$C6,$A3,$00,$51,$26,$09,$00,$36,$C6  ; tela 192, $7508
    db $9C,$BC,$03,$02,$52,$39,$09,$00,$29,$59  ; tela 193, $7512
    db $22,$00,$D0,$E0,$76,$00,$0E,$00,$00,$00  ; tela 194, $751C
    db $25,$00,$D0,$A0,$D9,$00,$80,$00,$00,$00  ; tela 195, $7526
    db $00,$00,$03,$03,$00,$00,$50,$00,$D7,$00  ; tela 196, $7530
    db $00,$00,$00,$0B,$00,$22,$D1,$04,$B5,$00  ; tela 197, $753A
    db $00,$00,$00,$C0,$04,$00,$52,$08,$00,$00  ; tela 198, $7544
    db $E9,$00,$00,$0D,$12,$22,$53,$00,$39,$59  ; tela 199, $754E
    db $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; tela 200, $7558
    db $77,$00,$00,$0F,$00,$00,$D4,$00,$77,$00  ; tela 201, $7562
    db $7C,$00,$00,$00,$00,$00,$01,$00,$00,$00  ; tela 202, $756C
    db $00,$00,$0C,$00,$00,$00,$01,$00,$42,$C2  ; tela 203, $7576
    db $00,$00,$0F,$00,$00,$00,$01,$00,$4A,$CA  ; tela 204, $7580
    db $00,$00,$04,$00,$00,$00,$01,$00,$48,$C8  ; tela 205, $758A
    db $00,$00,$09,$00,$00,$00,$01,$00,$45,$C5  ; tela 206, $7594
    db $00,$00,$0D,$00,$00,$00,$01,$00,$29,$A9  ; tela 207, $759E
    db $00,$00,$03,$00,$00,$00,$01,$00,$4D,$CD  ; tela 208, $75A8
    db $00,$00,$01,$00,$00,$00,$01,$00,$53,$D3  ; tela 209, $75B2
    db $00,$00,$00,$01,$00,$31,$55,$04,$00,$00  ; tela 210, $75BC
    db $00,$00,$00,$E0,$00,$00,$02,$04,$00,$00  ; tela 211, $75C6
    db $00,$00,$00,$A0,$08,$00,$02,$00,$00,$00  ; tela 212, $75D0
    db $00,$00,$00,$E0,$10,$00,$02,$00,$00,$00  ; tela 213, $75DA
    db $00,$00,$00,$A0,$18,$00,$02,$00,$00,$00  ; tela 214, $75E4
    db $00,$00,$00,$E0,$00,$00,$1B,$01,$00,$00  ; tela 215, $75EE
    db $00,$00,$00,$A0,$00,$00,$0B,$02,$00,$00  ; tela 216, $75F8
    db $00,$00,$00,$E0,$00,$00,$18,$03,$00,$00  ; tela 217, $7602
    db $00,$00,$00,$A0,$00,$00,$02,$40,$00,$00  ; tela 218, $760C
    db $00,$00,$00,$E0,$00,$00,$02,$50,$00,$00  ; tela 219, $7616
    db $00,$00,$00,$A0,$00,$00,$0B,$80,$00,$00  ; tela 220, $7620
    db $00,$00,$00,$E0,$00,$00,$8B,$80,$00,$00  ; tela 221, $762A
    db $00,$00,$00,$A0,$00,$00,$00,$00,$00,$00  ; tela 222, $7634
    db $00,$00,$00,$E0,$00,$00,$80,$00,$00,$00  ; tela 223, $763E
    db $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; tela 224, $7648
    db $00,$00,$00,$E0,$04,$00,$02,$00,$00,$00  ; tela 225, $7652
    db $00,$00,$00,$A0,$00,$00,$D6,$04,$00,$00  ; tela 226, $765C
    db $00,$00,$00,$E0,$00,$00,$56,$04,$00,$00  ; tela 227, $7666
    db $00,$00,$00,$80,$00,$00,$86,$0C,$00,$00  ; tela 228, $7670
    db $00,$00,$00,$C0,$00,$00,$06,$0C,$00,$00  ; tela 229, $767A
    db $00,$00,$00,$00,$00,$26,$09,$00,$00,$00  ; tela 230, $7684
    db $00,$00,$00,$00,$00,$39,$09,$00,$00,$00  ; tela 231, $768E
    db $00,$00,$00,$E0,$00,$80,$12,$00,$00,$00  ; tela 232, $7698
    db $00,$00,$00,$80,$00,$80,$EF,$08,$00,$00  ; tela 233, $76A2
    db $00,$00,$0A,$00,$41,$00,$57,$00,$A6,$C6  ; tela 234, $76AC
    db $76,$00,$13,$00,$E7,$00,$58,$00,$62,$82  ; tela 235, $76B6
    db $3A,$00,$76,$00,$48,$00,$59,$40,$2A,$0A  ; tela 236, $76C0
    db $21,$D1,$00,$00,$49,$00,$00,$00,$21,$D1  ; tela 237, $76CA
    db $BC,$00,$AA,$E0,$8D,$00,$00,$00,$BC,$00  ; tela 238, $76D4
    db $23,$53,$33,$01,$D6,$22,$5A,$00,$84,$93  ; tela 239, $76DE
    db $00,$00,$0D,$00,$00,$00,$10,$00,$72,$A2  ; tela 240, $76E8
    db $00,$00,$0F,$00,$74,$00,$01,$00,$82,$B2  ; tela 241, $76F2
    db $07,$00,$00,$0F,$24,$34,$5B,$00,$84,$AC  ; tela 242, $76FC
    db $79,$A9,$00,$0F,$57,$00,$01,$00,$79,$A9  ; tela 243, $7706
    db $6D,$9D,$00,$0F,$77,$00,$01,$00,$6D,$9D  ; tela 244, $7710
    db $71,$A1,$00,$0F,$57,$00,$01,$00,$71,$A1  ; tela 245, $771A
    db $76,$A6,$00,$0F,$77,$00,$01,$00,$76,$A6  ; tela 246, $7724
    db $73,$A3,$00,$0F,$57,$00,$01,$00,$73,$A3  ; tela 247, $772E
    db $7B,$AB,$00,$0F,$77,$00,$01,$00,$7B,$AB  ; tela 248, $7738
    db $74,$A4,$00,$0F,$57,$00,$01,$00,$74,$A4  ; tela 249, $7742
    db $77,$A7,$00,$0F,$77,$00,$01,$00,$77,$A7  ; tela 250, $774C
    db $7E,$AE,$00,$0F,$57,$00,$01,$00,$7E,$AE  ; tela 251, $7756
    db $7C,$AC,$00,$0F,$77,$00,$01,$00,$7C,$AC  ; tela 252, $7760
    db $7F,$AF,$00,$0F,$57,$00,$01,$00,$7F,$AF  ; tela 253, $776A
    db $22,$00,$DD,$0F,$7D,$00,$5C,$00,$22,$00  ; tela 254, $7774
    db $25,$00,$DD,$0F,$7D,$00,$5C,$00,$25,$00  ; tela 255, $777E
    db $28,$00,$DD,$0F,$7D,$00,$5C,$00,$28,$00  ; tela 256, $7788
    db $2A,$00,$DD,$0F,$7D,$00,$5C,$00,$2A,$00  ; tela 257, $7792
    db $00,$00,$00,$0F,$25,$00,$01,$00,$00,$00  ; tela 258, $779C
    db $00,$00,$03,$0F,$78,$0C,$5D,$50,$B2,$00  ; tela 259, $77A6
    db $53,$8F,$00,$07,$00,$31,$5E,$04,$64,$8C  ; tela 260, $77B0
    db $6C,$D4,$00,$00,$00,$00,$5F,$04,$4D,$FD  ; tela 261, $77BA
    db $D6,$00,$00,$00,$00,$00,$60,$04,$04,$D6  ; tela 262, $77C4
    db $51,$81,$0A,$00,$BA,$00,$8B,$80,$A4,$C5  ; tela 263, $77CE
    db $24,$44,$DA,$00,$5B,$03,$00,$00,$B4,$00  ; tela 264, $77D8
    db $9C,$00,$12,$00,$5C,$00,$61,$03,$7D,$00  ; tela 265, $77E2
    db $5C,$9C,$00,$A0,$50,$00,$62,$0A,$00,$00  ; tela 266, $77EC
    db $22,$82,$33,$01,$73,$00,$63,$00,$52,$B2  ; tela 267, $77F6
    db $A4,$C4,$FE,$00,$CF,$00,$64,$00,$24,$44  ; tela 268, $7800
    db $74,$84,$1D,$ED,$4C,$80,$65,$00,$00,$00  ; tela 269, $780A
    db $23,$33,$33,$00,$08,$02,$66,$00,$A3,$B3  ; tela 270, $7814
    db $2A,$AA,$30,$00,$52,$00,$67,$00,$2A,$AA  ; tela 271, $781E
    db $28,$A8,$30,$00,$72,$00,$67,$00,$28,$A8  ; tela 272, $7828
    db $25,$A5,$30,$00,$52,$00,$67,$00,$25,$A5  ; tela 273, $7832
    db $22,$A2,$30,$00,$72,$00,$67,$00,$22,$A2  ; tela 274, $783C
    db $2F,$AF,$30,$01,$5A,$00,$67,$00,$2F,$AF  ; tela 275, $7846
    db $2C,$AC,$30,$00,$7A,$00,$67,$00,$2C,$AC  ; tela 276, $7850
    db $21,$A1,$33,$00,$5A,$00,$67,$00,$21,$A1  ; tela 277, $785A
    db $27,$A7,$03,$02,$7A,$00,$67,$00,$27,$A7  ; tela 278, $7864
    db $44,$94,$33,$00,$54,$00,$68,$00,$44,$94  ; tela 279, $786E
    db $2B,$8B,$30,$00,$74,$00,$69,$00,$2B,$8B  ; tela 280, $7878
    db $53,$83,$30,$00,$54,$00,$6A,$00,$53,$83  ; tela 281, $7882
    db $26,$86,$33,$00,$74,$00,$6B,$00,$26,$86  ; tela 282, $788C
    db $A1,$D1,$33,$00,$56,$00,$6C,$00,$A1,$D1  ; tela 283, $7896
    db $2D,$CD,$03,$00,$76,$00,$6D,$00,$2D,$CD  ; tela 284, $78A0
    db $29,$59,$30,$03,$56,$00,$6E,$00,$29,$59  ; tela 285, $78AA
    db $52,$D2,$12,$00,$A8,$00,$02,$00,$52,$D2  ; tela 286, $78B4
    db $55,$D5,$12,$00,$88,$00,$02,$00,$55,$D5  ; tela 287, $78BE
    db $58,$D8,$12,$00,$A9,$00,$02,$00,$58,$D8  ; tela 288, $78C8
    db $5A,$DA,$12,$00,$89,$00,$02,$00,$5A,$DA  ; tela 289, $78D2
    db $39,$69,$21,$00,$4B,$00,$02,$00,$39,$69  ; tela 290, $78DC
    db $4D,$CD,$12,$00,$C2,$00,$02,$00,$5D,$DD  ; tela 291, $78E6
    db $51,$D1,$12,$00,$82,$00,$02,$00,$51,$D1  ; tela 292, $78F0
    db $56,$D6,$12,$00,$61,$00,$02,$00,$56,$D6  ; tela 293, $78FA
    db $53,$D3,$12,$00,$41,$00,$02,$00,$53,$D3  ; tela 294, $7904
    db $5B,$DB,$12,$00,$D4,$00,$02,$00,$5B,$DB  ; tela 295, $790E
    db $54,$D4,$12,$00,$94,$00,$02,$00,$54,$D4  ; tela 296, $7918
    db $57,$D7,$12,$00,$FB,$00,$02,$00,$57,$D7  ; tela 297, $7922
    db $5C,$9C,$21,$00,$5B,$00,$02,$00,$5C,$9C  ; tela 298, $792C
    db $5F,$DF,$12,$00,$5A,$00,$02,$00,$5F,$DF  ; tela 299, $7936
    db $00,$00,$00,$C0,$7F,$00,$02,$00,$00,$00  ; tela 300, $7940
    db $00,$00,$00,$81,$5F,$00,$82,$00,$00,$00  ; tela 301, $794A
    db $00,$00,$00,$C2,$7F,$00,$02,$00,$00,$00  ; tela 302, $7954
    db $00,$00,$00,$83,$5F,$00,$82,$00,$00,$00  ; tela 303, $795E
    db $00,$00,$00,$C4,$7F,$00,$02,$00,$00,$00  ; tela 304, $7968
    db $00,$00,$00,$85,$5F,$00,$82,$00,$00,$00  ; tela 305, $7972
    db $00,$00,$00,$C6,$7F,$00,$02,$00,$00,$00  ; tela 306, $797C
    db $00,$00,$00,$87,$5F,$00,$82,$00,$00,$00  ; tela 307, $7986
    db $00,$00,$00,$C7,$BF,$00,$02,$00,$00,$00  ; tela 308, $7990
    db $00,$00,$00,$87,$DF,$00,$82,$00,$00,$00  ; tela 309, $799A
    db $D1,$00,$10,$C0,$7F,$00,$02,$00,$00,$00  ; tela 310, $79A4
    db $00,$00,$00,$80,$5F,$00,$82,$08,$00,$00  ; tela 311, $79AE
    db $71,$00,$00,$C7,$7F,$00,$02,$00,$00,$00  ; tela 312, $79B8
    db $00,$00,$00,$A0,$07,$04,$12,$00,$00,$00  ; tela 313, $79C2
    ; $79CC–$7A88: bytes of the RAM image.
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00
    db $FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF,$00,$FF
    ASSERT $ == $7A89  ; terminator position of the REM line
    ; >> FIM <<

    db $76
Line1End:

; LINE 1: SAVE "IN BUSINESS OF THE TREASURES" (the last S is in reverse video).
    ; Snapshot's BASIC 1 line. The text is tokenized in ZX81 characters.
LineTitle:
    db $00, 1
    dw LineTitleEnd - LineTitleText
LineTitleText:
    db $F8,$0B                    ; token SAVE and initial quotes
    db $2A,$32,$00,$27,$3A,$38,$28,$26,$00,$29,$34,$38,$00  ; EM BUSCA DOS
    db $39,$2A,$38,$34,$3A,$37,$34,$B8  ; TESOURO⟨inv:S⟩
    db $0B,$76                    ; Final quotes and NEWLINE
LineTitleEnd:

; LINHA 2: 2 RAND USR 16514
; (No quotation marks, native numerical format)
Line2:
    db $00, 2
    dw Line2End - Line2Text
Line2Text:
    db $F9             ; RAND
    db $D4             ; USR
    
    ; Digits from the ZX81 set to LIST.
    db $1D,$22,$21,$1D,$20  ; 16514
    
    ; Internal Representation (Hidden Floating Point)
    db $7E             ; Number Marker
    db $8F             ; Exp ($80 + 15)
    db $01, $04, $00, $00 ; Mantissa (Calculated: 16514)
    
    db $76             ; Newline
Line2End:

BasicEnd:

; -----------------------------------------------------------
; 4. DISPLAY FILE (Expandido)
; -----------------------------------------------------------
    ; Normal video page. An initial $76, then 24 lines with 32 characters and a $76 per line.
DisplayFile:
    db $76
    DUP 24
        ds 32, $00  ; 32 ZX81 spaces
        db $76      ; NEWLINE
    EDUP

; -----------------------------------------------------------
; 5. VARIABLES
; -----------------------------------------------------------
Variables:
    db $80      ; End marker of BASIC variables

VariablesEnd:

; Fim
