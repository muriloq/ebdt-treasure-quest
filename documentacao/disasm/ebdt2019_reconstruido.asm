; Em Busca dos Tesouros, versão de 2019 para Sinclair ZX81
; Fonte reconstruído da listagem do Ghidra e da imagem de RAM de ebdt2019.p.
; Tadeu Curinga da Silva (jogo), Kelly Abrantes Murta (versão de 2019), Pedro Pimenta (música).
; Charlie Robson (player de efeitos) e Andy Rea (player de música), conforme o REM de créditos.
; Código do jogo original sob GPL-3.0-only. Escopo e termos dos demais componentes em LICENCA.md.
; Consulte docs/Comparacao_ebdt2019.md para o mapa de RAM, as rotinas AY e o carregamento.
; DB preserva as tabelas, o módulo PT3, o banco de efeitos e os dados ainda sem interpretação.
; Os endereços em comentários são de RAM. O cabeçalho de cada região fixa seu endereço.

    OUTPUT "ebdt2019_reconstruido.p"
    ORG $4009

ROM_SLOW EQU $0F2B
DESTINO_AUDIO_POR_QUADRO EQU CHAMADA_AUDIO_POR_QUADRO+1
    ; Operando de 16 bits em $64D7. Os modos de música e efeitos escrevem aqui.

; Variáveis de sistema salvas pelo ZX81. RAMTOP ($4004) está antes do início do arquivo.
VERSN: db $00
E_PPC: dw $0001
    ; No arquivo, aponta para a tela de apresentação em $74EE. Ponteiro do ZX81 para o arquivo de vídeo.
D_FILE: dw TELA_INICIAL_D_FILE
DF_CC: dw TELA_INICIAL_D_FILE+1
    ; Ponteiro para o terminador das variáveis BASIC.
VARS: dw VariaveisBASIC
DEST: dw $7DD2
    ; No snapshot, aponta para $998F.
E_LINE: dw FimSnapshot
CH_ADD: dw $0000
X_PTR: dw $C000
STKBOT: dw FimSnapshot
STKEND: dw FimSnapshot
BERG: db $00
MEM: dw $405D
SPARE1: db $00
DF_SZ: db $02
S_TOP: dw $0001
    ; Estado do teclado. O jogo pode substituir os valores pela leitura do joystick. Estado do teclado do ZX81. A rotina do jogo lê os dois bytes separadamente.
LAST_K: dw $FFFF
DB_ST: db $FF
MARGIN: db $1F
    ; Aponta para a linha BASIC 20 em $9883.
NXTLIN: dw BASIC_LINHA_20
OLDPPC: dw $0001
FLAGX: db $00
STRLEN: dw $D66B
T_ADDR: dw $0C8D
SEED: dw $903E
    ; Contador de quadros usado pela ROM e pela rotina de vídeo de 2019.
FRAMES: dw $DED9
COORDS: dw $0000
PR_CC: db $BC
S_POSN: dw $1821
CDFLAG: db $40

; RAM antes do programa BASIC, incluindo PRBUFF e MEMBOT.
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    db $76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$84,$20,$00,$00,$00
    db $80,$80,$80,$80,$80,$88,$93,$91,$91,$90,$00,$00,$00,$00,$00
MEDIDAS_BURACO_MOVEL:
    db $00,$00

; Linha BASIC 0 REM. A linha contém código, gráficos, som e a imagem de vídeo inicial.
    ASSERT $ == $407D
BASIC_LINHA_0_REM:
    db $00,$00  ; número da linha, big-endian
    dw BASIC_LINHA_20 - CorpoLinha0
CorpoLinha0:
    db $EA  ; REM

; Código da apresentação e do jogo.

    ; Entrada da apresentação, chamada pelo bootstrap de $5A0A.
APRESENTACAO:
program_entry_4082:
    XOR A                                            ; $4082
    LD (DF_SZ),A                                     ; $4083
    LD HL,(D_FILE)                                   ; $4086
    LD BC,$17B                                       ; $4089
    ADD HL,BC                                        ; $408C
    LD BC,$20C                                       ; $408D
    CALL $40AD                                       ; $4090
    LD DE,$21                                        ; $4093
    ADD HL,DE                                        ; $4096
    CALL TESTAR_TECLA_DURANTE_APRESENTACAO           ; $4097
    JP NZ,MOSTRA_INSTRUCOES                          ; $409A
    LD A,$A                                          ; $409D
    CALL $4111                                       ; $409F
    DEC C                                            ; $40A2
    JR Z,$40D5                                       ; $40A3
    CALL $40B1                                       ; $40A5
    DEC HL                                           ; $40A8
    INC B                                            ; $40A9
    INC B                                            ; $40AA
    JR $4090                                         ; $40AB
    LD A,$8                                          ; $40AD
    JR $40B3                                         ; $40AF
    LD A,$80                                         ; $40B1
    PUSH BC                                          ; $40B3
    LD (HL),A                                        ; $40B4
    INC HL                                           ; $40B5
    DJNZ $40B4                                       ; $40B6
    DEC HL                                           ; $40B8
    POP BC                                           ; $40B9
    PUSH BC                                          ; $40BA
    LD DE,$21                                        ; $40BB
    LD (HL),A                                        ; $40BE
    ADD HL,DE                                        ; $40BF
    DJNZ $40BE                                       ; $40C0
    LD DE,$FFDF                                      ; $40C2
    ADD HL,DE                                        ; $40C5
    POP BC                                           ; $40C6
    PUSH BC                                          ; $40C7
    LD (HL),A                                        ; $40C8
    DEC HL                                           ; $40C9
    DJNZ $40C8                                       ; $40CA
    INC HL                                           ; $40CC
    POP BC                                           ; $40CD
    PUSH BC                                          ; $40CE
    LD (HL),A                                        ; $40CF
    ADD HL,DE                                        ; $40D0
    DJNZ $40CF                                       ; $40D1
    POP BC                                           ; $40D3
    RET                                              ; $40D4
    LD C,$17                                         ; $40D5
    DEC HL                                           ; $40D7
    LD A,(HL)                                        ; $40D8
    CP $76                                           ; $40D9
    JR Z,$411B                                       ; $40DB
    PUSH HL                                          ; $40DD
    INC HL                                           ; $40DE
    ADD HL,DE                                        ; $40DF
    CALL $40F8                                       ; $40E0
    POP HL                                           ; $40E3
    PUSH HL                                          ; $40E4
    INC C                                            ; $40E5
    INC C                                            ; $40E6
    CALL $40FE                                       ; $40E7
    POP HL                                           ; $40EA
    CALL TESTAR_TECLA_DURANTE_APRESENTACAO           ; $40EB
    JP NZ,MOSTRA_INSTRUCOES                          ; $40EE
    LD A,$A                                          ; $40F1
    CALL $4111                                       ; $40F3
    JR $40D7                                         ; $40F6
    LD A,$80                                         ; $40F8
    LD B,$16                                         ; $40FA
    JR $4102                                         ; $40FC
    LD A,$8                                          ; $40FE
    LD B,$18                                         ; $4100
    PUSH HL                                          ; $4102
    PUSH BC                                          ; $4103
    LD (HL),A                                        ; $4104
    LD B,$0                                          ; $4105
    ADD HL,BC                                        ; $4107
    LD (HL),A                                        ; $4108
    POP BC                                           ; $4109
    POP HL                                           ; $410A
    ADD HL,DE                                        ; $410B
    DJNZ $4102                                       ; $410C
    RET                                              ; $410E
    LD A,$F                                          ; $410F
    PUSH HL                                          ; $4111
    LD HL,$0                                         ; $4112
    CP H                                             ; $4115
    INC HL                                           ; $4116
    JR NZ,$4115                                      ; $4117
    POP HL                                           ; $4119
    RET                                              ; $411A
    LD A,$22                                         ; $411B
    CALL $4111                                       ; $411D
    PUSH HL                                          ; $4120
    LD BC,$18E                                       ; $4121
    ADD HL,BC                                        ; $4124
    LD B,$1E                                         ; $4125
    LD (HL),$8A                                      ; $4127
    INC HL                                           ; $4129
    DJNZ $4127                                       ; $412A
    POP HL                                           ; $412C
    LD E,$31                                         ; $412D
    ADD HL,DE                                        ; $412F
    PUSH HL                                          ; $4130
    LD E,$1F                                         ; $4131
    LD C,$16                                         ; $4133
    LD B,$2                                          ; $4135
    LD (HL),D                                        ; $4137
    INC HL                                           ; $4138
    DJNZ $4137                                       ; $4139
    ADD HL,DE                                        ; $413B
    DEC C                                            ; $413C
    JR NZ,$4135                                      ; $413D
    POP HL                                           ; $413F
    LD E,$62                                         ; $4140
    ADD HL,DE                                        ; $4142
    PUSH HL                                          ; $4143
    LD BC,$4197                                      ; $4144
    LD DE,$1                                         ; $4147
    CALL $4167                                       ; $414A
    POP HL                                           ; $414D
    INC HL                                           ; $414E
    INC HL                                           ; $414F
    INC HL                                           ; $4150
    PUSH HL                                          ; $4151
    INC BC                                           ; $4152
    LD DE,$FFFF                                      ; $4153
    CALL $4167                                       ; $4156
    POP HL                                           ; $4159
    LD E,$8D                                         ; $415A
    ADD HL,DE                                        ; $415C
    LD B,$D                                          ; $415D
    LD C,$7                                          ; $415F
    CALL $41BF                                       ; $4161
    JP $4304                                         ; $4164
    LD A,(BC)                                        ; $4167
    BIT $5,A                                         ; $4168
    JR NZ,$4173                                      ; $416A
    INC HL                                           ; $416C
    BIT $4,A                                         ; $416D
    JR NZ,$4173                                      ; $416F
    DEC HL                                           ; $4171
    DEC HL                                           ; $4172
    AND $F                                           ; $4173
    BIT $3,A                                         ; $4175
    RES $3,A                                         ; $4177
    JR Z,$417D                                       ; $4179
    ADD A,$80                                        ; $417B
    LD (HL),A                                        ; $417D
    PUSH HL                                          ; $417E
    ADD HL,DE                                        ; $417F
    LD A,(HL)                                        ; $4180
    CP $0                                            ; $4181
    JR Z,$4189                                       ; $4183
    LD (HL),$0                                       ; $4185
    JR $417F                                         ; $4187
    POP HL                                           ; $4189
    PUSH DE                                          ; $418A
    LD DE,$21                                        ; $418B
    ADD HL,DE                                        ; $418E
    POP DE                                           ; $418F
    INC BC                                           ; $4190
    LD A,(BC)                                        ; $4191
    CP $C9                                           ; $4192
    JR NZ,$4168                                      ; $4194
    RET                                              ; $4196
    db $25,$25,$21,$20,$45,$20,$41,$41,$20,$20,$20,$20,$45,$25,$25,$25  ; $4197
    db $20,$20,$20,$C9,$2D,$2D,$22,$20,$1D,$20,$12,$12,$20,$20,$20,$20  ; $41A7
    db $1D,$2D,$2D,$2D,$20,$20,$20,$C9  ; $41B7
    PUSH HL                                          ; $41BF
    LD B,$16                                         ; $41C0
    LD DE,$1D                                        ; $41C2
    PUSH HL                                          ; $41C5
    INC HL                                           ; $41C6
    LD A,(HL)                                        ; $41C7
    DEC HL                                           ; $41C8
    LD (HL),A                                        ; $41C9
    INC HL                                           ; $41CA
    CP D                                             ; $41CB
    JR NZ,$41C6                                      ; $41CC
    POP HL                                           ; $41CE
    PUSH HL                                          ; $41CF
    ADD HL,DE                                        ; $41D0
    DEC HL                                           ; $41D1
    LD A,(HL)                                        ; $41D2
    INC HL                                           ; $41D3
    LD (HL),A                                        ; $41D4
    DEC HL                                           ; $41D5
    CP D                                             ; $41D6
    JR NZ,$41D1                                      ; $41D7
    POP HL                                           ; $41D9
    LD E,$21                                         ; $41DA
    ADD HL,DE                                        ; $41DC
    DJNZ $41C2                                       ; $41DD
    LD A,$1E                                         ; $41DF
    CALL $4111                                       ; $41E1
    POP HL                                           ; $41E4
    DEC C                                            ; $41E5
    JR NZ,$41BF                                      ; $41E6
    RET                                              ; $41E8
    db $2D,$87,$48,$85,$7C,$85,$6C,$02,$1B,$04,$FF,$83,$C6,$87,$C6,$85  ; $41E9
    db $BC,$87,$7C,$07,$49,$85,$5E,$03,$4A,$01,$E5,$85,$FF,$04,$C9,$85  ; $41F9
    db $40,$87,$06,$83,$7B,$05,$62,$03,$DE,$83,$BA,$05,$89,$85,$C4,$87  ; $4209
    db $FB,$87,$3F,$85,$E4,$87,$1B,$85,$45,$85,$45,$87,$44,$05,$7E,$05  ; $4219
    db $24,$03,$06,$03,$C5,$85,$41,$02,$C3,$85,$EA,$82,$B9,$04,$86,$87  ; $4229
    db $FD,$87,$84,$87,$83,$84,$25,$85,$67,$04,$3D,$85,$7F,$05,$9C,$83  ; $4239
    db $43,$02,$84,$01,$99,$85,$A2,$85,$E5,$02,$A6,$85,$FC,$85,$86,$81  ; $4249
    db $04,$81,$66,$83,$41,$05,$64,$84,$1E,$85,$1A,$03,$C4,$07,$F8,$83  ; $4259
    db $83,$05,$E3,$83,$A6,$87,$24,$81,$40,$83,$23,$85,$1B,$81,$6A,$85  ; $4269
    db $45,$02,$86,$03,$84,$01,$DE,$83,$DC,$05,$E5,$81,$AA,$85,$04,$85  ; $4279
    db $5E,$84,$2A,$82,$7B,$05,$28,$85,$A4,$82,$E5,$81,$9E,$85,$E4,$81  ; $4289
    db $C5,$84,$05,$81,$24,$85,$A2,$83,$84,$83,$24,$85,$7E,$85,$09,$05  ; $4299
    db $87,$85,$84,$05,$08,$82,$25,$82,$7A,$07,$82,$05,$9E,$05,$24,$85  ; $42A9
    db $06,$84,$85,$85,$03,$81,$00,$74,$A5,$55,$C0,$99,$D1,$F4,$D8,$D5  ; $42B9
    db $B4,$95,$05,$FB,$DB,$DA,$B4,$00,$00,$FB,$DD,$DD,$B4,$95,$B5,$F0  ; $42C9
    db $DA,$F2,$BF,$BD,$9D,$FB,$D9,$DB,$88,$59,$60,$6B,$65,$58,$64,$60  ; $42D9
    db $5A,$32,$6A,$66,$5D,$6B,$6E,$58,$69,$5C,$FF  ; $42E9
    LD A,(DE)                                        ; $42F4
    CP $FF                                           ; $42F5
    RET Z                                            ; $42F7
    SUB $32                                          ; $42F8
    LD (HL),A                                        ; $42FA
    INC HL                                           ; $42FB
    INC DE                                           ; $42FC
    LD A,$4                                          ; $42FD
    CALL $4111                                       ; $42FF
    JR $42F4                                         ; $4302
    LD BC,$41E9                                      ; $4304
    LD A,(BC)                                        ; $4307
    CP D                                             ; $4308
    JR Z,$4329                                       ; $4309
    BIT $7,A                                         ; $430B
    RES $7,A                                         ; $430D
    LD E,A                                           ; $430F
    JR Z,$4317                                       ; $4310
    AND A                                            ; $4312
    SBC HL,DE                                        ; $4313
    JR $4318                                         ; $4315
    ADD HL,DE                                        ; $4317
    INC BC                                           ; $4318
    LD A,(BC)                                        ; $4319
    LD (HL),A                                        ; $431A
    INC BC                                           ; $431B
    CALL TESTAR_TECLA_DURANTE_APRESENTACAO           ; $431C
    JP NZ,MOSTRA_INSTRUCOES                          ; $431F
    LD A,$3                                          ; $4322
    CALL $4111                                       ; $4324
    JR $4307                                         ; $4327
    LD A,$E                                          ; $4329
    CALL $5923                                       ; $432B
    LD BC,$5F                                        ; $432E
    ADD HL,BC                                        ; $4331
    LD (HL),$2A                                      ; $4332
    LD A,$19                                         ; $4334
    CALL $4111                                       ; $4336
    LD C,$3A                                         ; $4339
    ADD HL,BC                                        ; $433B
    LD DE,$42E2                                      ; $433C
    CALL $42F4                                       ; $433F
    LD A,$24                                         ; $4342
    CALL $4111                                       ; $4344
    LD C,$39                                         ; $4347
    ADD HL,BC                                        ; $4349
    LD DE,$42C0                                      ; $434A
    LD B,$3                                          ; $434D
    PUSH HL                                          ; $434F
    CALL $439A                                       ; $4350
    INC HL                                           ; $4353
    CALL $43A5                                       ; $4354
    INC DE                                           ; $4357
    PUSH BC                                          ; $4358
    LD BC,$20                                        ; $4359
    ADD HL,BC                                        ; $435C
    POP BC                                           ; $435D
    DJNZ $4350                                       ; $435E
    LD A,$8                                          ; $4360
    CALL $4111                                       ; $4362
    LD A,(DE)                                        ; $4365
    CP $88                                           ; $4366
    JR Z,$43B2                                       ; $4368
    LD BC,$FFA7                                      ; $436A
    ADD HL,BC                                        ; $436D
    PUSH DE                                          ; $436E
    LD DE,$2B                                        ; $436F
    LD C,$3                                          ; $4372
    LD B,$A                                          ; $4374
    LD A,(HL)                                        ; $4376
    INC HL                                           ; $4377
    LD (HL),A                                        ; $4378
    DEC HL                                           ; $4379
    DEC HL                                           ; $437A
    DJNZ $4376                                       ; $437B
    ADD HL,DE                                        ; $437D
    DEC C                                            ; $437E
    JR NZ,$4374                                      ; $437F
    LD BC,$FF8A                                      ; $4381
    ADD HL,BC                                        ; $4384
    LD E,$17                                         ; $4385
    LD C,$3                                          ; $4387
    LD B,$A                                          ; $4389
    LD A,(HL)                                        ; $438B
    DEC HL                                           ; $438C
    LD (HL),A                                        ; $438D
    INC HL                                           ; $438E
    INC HL                                           ; $438F
    DJNZ $438B                                       ; $4390
    ADD HL,DE                                        ; $4392
    DEC C                                            ; $4393
    JR NZ,$4389                                      ; $4394
    POP DE                                           ; $4396
    POP HL                                           ; $4397
    JR $434D                                         ; $4398
    LD A,(DE)                                        ; $439A
    RRC A                                            ; $439B
    RRC A                                            ; $439D
    RRC A                                            ; $439F
    RRC A                                            ; $43A1
    JR $43A6                                         ; $43A3
    LD A,(DE)                                        ; $43A5
    AND $F                                           ; $43A6
    BIT $3,A                                         ; $43A8
    RES $3,A                                         ; $43AA
    JR Z,$43B0                                       ; $43AC
    ADD A,$80                                        ; $43AE
    LD (HL),A                                        ; $43B0
    RET                                              ; $43B1
    POP HL                                           ; $43B2
    LD B,$4                                          ; $43B3
    CALL $410F                                       ; $43B5
    DJNZ $43B5                                       ; $43B8
    LD C,$23                                         ; $43BA
    LD HL,(D_FILE)                                   ; $43BC
    ADD HL,BC                                        ; $43BF
    LD C,$7                                          ; $43C0
    CALL $41BF                                       ; $43C2
    LD A,$E                                          ; $43C5
    CALL $4111                                       ; $43C7
    JP $4486                                         ; $43CA
    LD HL,(D_FILE)                                   ; $43CD
    LD BC,$44                                        ; $43D0
    ADD HL,BC                                        ; $43D3
    LD C,$22                                         ; $43D4
    LD DE,$FFDF                                      ; $43D6
    LD A,(HL)                                        ; $43D9
    ADD HL,DE                                        ; $43DA
    LD (HL),A                                        ; $43DB
    ADD HL,BC                                        ; $43DC
    LD A,(HL)                                        ; $43DD
    CP $8                                            ; $43DE
    JR NZ,$43DA                                      ; $43E0
    INC HL                                           ; $43E2
    INC HL                                           ; $43E3
    INC HL                                           ; $43E4
    LD A,(HL)                                        ; $43E5
    CP $8                                            ; $43E6
    JR NZ,$43DA                                      ; $43E8
    RET                                              ; $43EA
    LD A,$A                                          ; $43EB
    LD ($4D63),A                                     ; $43ED
    RET                                              ; $43F0
    LD B,A                                           ; $43F1
    DEC DE                                           ; $43F2
    LD A,(DE)                                        ; $43F3
    SUB $32                                          ; $43F4
    RET                                              ; $43F6
    CALL $4466                                       ; $43F7
    LD A,$50                                         ; $43FA
    CALL $5923                                       ; $43FC
    LD HL,(D_FILE)                                   ; $43FF
    RET                                              ; $4402
    CALL $4B1B                                       ; $4403
    LD HL,(CARA)                                     ; $4406
    RET                                              ; $4409
    LD (HL),$0                                       ; $440A
    ADD HL,DE                                        ; $440C
    LD (HL),$17                                      ; $440D
    LD A,$2                                          ; $440F
    CALL $4111                                       ; $4411
    DJNZ $440A                                       ; $4414
    RET                                              ; $4416
    PUSH BC                                          ; $4417
    PUSH HL                                          ; $4418
    LD B,$2                                          ; $4419
    PUSH BC                                          ; $441B
    CALL $439A                                       ; $441C
    LD BC,$21                                        ; $441F
    ADD HL,BC                                        ; $4422
    CALL $43A5                                       ; $4423
    ADD HL,BC                                        ; $4426
    INC DE                                           ; $4427
    POP BC                                           ; $4428
    DJNZ $441B                                       ; $4429
    POP HL                                           ; $442B
    LD A,$5                                          ; $442C
    CALL $4111                                       ; $442E
    CALL TESTAR_TECLA_DURANTE_APRESENTACAO           ; $4431
    JP NZ,MOSTRA_INSTRUCOES                          ; $4434
    INC HL                                           ; $4437
    POP BC                                           ; $4438
    DJNZ $4417                                       ; $4439
    RET                                              ; $443B
    LD C,$8                                          ; $443C
    JR $4442                                         ; $443E
    LD C,$0                                          ; $4440
    PUSH HL                                          ; $4442
    LD HL,(D_FILE)                                   ; $4443
    LD DE,$295                                       ; $4446
    ADD HL,DE                                        ; $4449
    LD B,$4                                          ; $444A
    LD (HL),C                                        ; $444C
    INC HL                                           ; $444D
    LD A,(HL)                                        ; $444E
    CP $76                                           ; $444F
    JR NZ,$444C                                      ; $4451
    INC HL                                           ; $4453
    DJNZ $444C                                       ; $4454
    POP HL                                           ; $4456
    RET                                              ; $4457
    LD A,(PRINT)                                     ; $4458
    ADD A,$6                                         ; $445B
    CP $12                                           ; $445D
    JR NZ,$4462                                      ; $445F
    XOR A                                            ; $4461
    LD (PRINT),A                                     ; $4462
    RET                                              ; $4465
    LD C,$0                                          ; $4466
    LD HL,(D_FILE)                                   ; $4468
    INC HL                                           ; $446B
    LD B,$18                                         ; $446C
    LD A,C                                           ; $446E
    CP $0                                            ; $446F
    JR Z,$4476                                       ; $4471
    LD A,(HL)                                        ; $4473
    ADD A,$80                                        ; $4474
    LD (HL),A                                        ; $4476
    INC HL                                           ; $4477
    LD A,(HL)                                        ; $4478
    CP $76                                           ; $4479
    JR NZ,$446E                                      ; $447B
    INC HL                                           ; $447D
    LD A,$5                                          ; $447E
    CALL $5923                                       ; $4480
    DJNZ $446E                                       ; $4483
    RET                                              ; $4485
    LD B,$15                                         ; $4486
    PUSH BC                                          ; $4488
    CALL $43CD                                       ; $4489
    LD A,$4                                          ; $448C
    CALL $4111                                       ; $448E
    POP BC                                           ; $4491
    DJNZ $4488                                       ; $4492
    LD A,$1C                                         ; $4494
    CALL $4111                                       ; $4496
    LD HL,(D_FILE)                                   ; $4499
    INC HL                                           ; $449C
    LD (HL),$17                                      ; $449D
    LD A,$2                                          ; $449F
    CALL $4111                                       ; $44A1
    LD DE,$1                                         ; $44A4
    LD B,$1F                                         ; $44A7
    CALL $440A                                       ; $44A9
    LD E,$21                                         ; $44AC
    LD B,$17                                         ; $44AE
    CALL $440A                                       ; $44B0
    LD DE,$FFFF                                      ; $44B3
    LD B,$1F                                         ; $44B6
    CALL $440A                                       ; $44B8
    LD E,$DF                                         ; $44BB
    LD B,$16                                         ; $44BD
    CALL $440A                                       ; $44BF
    LD (HL),B                                        ; $44C2
    LD A,$C                                          ; $44C3
    CALL $4111                                       ; $44C5
    LD C,$22                                         ; $44C8
    ADD HL,BC                                        ; $44CA
    LD DE,DADOS_APOS_TELA_INICIAL                    ; $44CB
    LD B,$1E                                         ; $44CE
    CALL $4417                                       ; $44D0
    LD C,$B1                                         ; $44D3
    ADD HL,BC                                        ; $44D5
    LD B,$C                                          ; $44D6
    LD A,$1D                                         ; $44D8
    CALL $4111                                       ; $44DA
    CALL $4417                                       ; $44DD
    LD A,$1D                                         ; $44E0
    CALL $4111                                       ; $44E2
    CALL $443C                                       ; $44E5
    LD A,$1D                                         ; $44E8
    CALL $4111                                       ; $44EA
    LD C,$CB                                         ; $44ED
    ADD HL,BC                                        ; $44EF
    PUSH HL                                          ; $44F0
    LD C,$45                                         ; $44F1
    ADD HL,BC                                        ; $44F3
    LD (CARA),HL                                     ; $44F4
    LD A,C                                           ; $44F7
    LD BC,$786B                                      ; $44F8
    LD (ONE),A                                       ; $44FB
    XOR A                                            ; $44FE
    LD (TWO),A                                       ; $44FF
    LD (PRINT),A                                     ; $4502
    LD ($442D),A                                     ; $4505
    LD DE,DADOS_APOS_TELA_INICIAL                    ; $4508
    LD A,(BC)                                        ; $450B
    DEC A                                            ; $450C
    JR Z,$4512                                       ; $450D
    INC DE                                           ; $450F
    JR $450C                                         ; $4510
    POP HL                                           ; $4512
    PUSH HL                                          ; $4513
    PUSH BC                                          ; $4514
    LD B,$4                                          ; $4515
    CALL $4417                                       ; $4517
    LD C,$21                                         ; $451A
    LD (HL),B                                        ; $451C
    ADD HL,BC                                        ; $451D
    LD (HL),B                                        ; $451E
    ADD HL,BC                                        ; $451F
    LD (HL),B                                        ; $4520
    ADD HL,BC                                        ; $4521
    LD (HL),B                                        ; $4522
    CALL $4B1B                                       ; $4523
    LD BC,$FF9C                                      ; $4526
    ADD HL,BC                                        ; $4529
    LD (HL),$86                                      ; $452A
    LD A,$9                                          ; $452C
    CALL $4111                                       ; $452E
    POP BC                                           ; $4531
    POP HL                                           ; $4532
    DEC HL                                           ; $4533
    LD A,(HL)                                        ; $4534
    CP $0                                            ; $4535
    JR NZ,$4548                                      ; $4537
    PUSH HL                                          ; $4539
    PUSH BC                                          ; $453A
    CALL $4B16                                       ; $453B
    DEC HL                                           ; $453E
    LD (CARA),HL                                     ; $453F
    CALL $4458                                       ; $4542
    POP BC                                           ; $4545
    JR $4508                                         ; $4546
    PUSH BC                                          ; $4548
    CALL $4B16                                       ; $4549
    XOR A                                            ; $454C
    LD (PRINT),A                                     ; $454D
    CALL $4B1B                                       ; $4550
    LD BC,$FF9C                                      ; $4553
    ADD HL,BC                                        ; $4556
    LD (HL),$86                                      ; $4557
    LD A,$3A                                         ; $4559
    CALL $4111                                       ; $455B
    CALL $4B16                                       ; $455E
    PUSH HL                                          ; $4561
    LD C,$20                                         ; $4562
    ADD HL,BC                                        ; $4564
    LD (HL),$1                                       ; $4565
    POP HL                                           ; $4567
    XOR A                                            ; $4568
    LD (ONE),A                                       ; $4569
    INC HL                                           ; $456C
    LD (CARA),HL                                     ; $456D
    CALL $4458                                       ; $4570
    CALL $4B1B                                       ; $4573
    LD A,$9                                          ; $4576
    CALL $4111                                       ; $4578
    CALL $4B16                                       ; $457B
    INC HL                                           ; $457E
    INC HL                                           ; $457F
    LD A,(HL)                                        ; $4580
    DEC HL                                           ; $4581
    CP $76                                           ; $4582
    JR NZ,$456D                                      ; $4584
    LD A,$50                                         ; $4586
    CALL $4111                                       ; $4588
    DEC HL                                           ; $458B
    LD (CARA),HL                                     ; $458C
    POP BC                                           ; $458F
    LD DE,$FFBA                                      ; $4590
    ADD HL,DE                                        ; $4593
    PUSH HL                                          ; $4594
    INC BC                                           ; $4595
    INC BC                                           ; $4596
    LD A,(BC)                                        ; $4597
    DEC BC                                           ; $4598
    CP $C9                                           ; $4599
    JP NZ,$44FB                                      ; $459B
    POP HL                                           ; $459E
    INC HL                                           ; $459F
    INC HL                                           ; $45A0
    LD DE,$782B                                      ; $45A1
    LD B,$4                                          ; $45A4
    CALL $4417                                       ; $45A6
    LD B,$A                                          ; $45A9
    CALL $410F                                       ; $45AB
    DJNZ $45AB                                       ; $45AE
    CALL $4440                                       ; $45B0
    LD A,$30                                         ; $45B3
    CALL $4111                                       ; $45B5
    LD C,$8B                                         ; $45B8
    ADD HL,BC                                        ; $45BA
    LD DE,$7874                                      ; $45BB
    CALL $42F4                                       ; $45BE
    INC DE                                           ; $45C1
    LD C,$F                                          ; $45C2
    ADD HL,BC                                        ; $45C4
    LD A,$40                                         ; $45C5
    CALL $4111                                       ; $45C7
    CALL $42F4                                       ; $45CA
    LD C,$D                                          ; $45CD
    ADD HL,BC                                        ; $45CF
    LD A,$7E                                         ; $45D0
    CALL $4111                                       ; $45D2
    LD C,$21                                         ; $45D5
    LD (HL),$7                                       ; $45D7
    ADD HL,BC                                        ; $45D9
    LD (HL),$5                                       ; $45DA
    ADD HL,BC                                        ; $45DC
    LD (HL),$82                                      ; $45DD
    LD DE,$FFBF                                      ; $45DF
    LD A,$16                                         ; $45E2
    ADD HL,DE                                        ; $45E4
    LD (HL),$3                                       ; $45E5
    ADD HL,BC                                        ; $45E7
    ADD HL,BC                                        ; $45E8
    LD (HL),$83                                      ; $45E9
    DEC A                                            ; $45EB
    JR NZ,$45E4                                      ; $45EC
    ADD HL,DE                                        ; $45EE
    LD (HL),$84                                      ; $45EF
    ADD HL,BC                                        ; $45F1
    LD (HL),$85                                      ; $45F2
    ADD HL,BC                                        ; $45F4
    LD (HL),$81                                      ; $45F5
    LD E,$C9                                         ; $45F7
    ADD HL,DE                                        ; $45F9
    LD C,$15                                         ; $45FA
    LD DE,$789A                                      ; $45FC
    PUSH HL                                          ; $45FF
    LD A,(DE)                                        ; $4600
    SUB $32                                          ; $4601
    LD (HL),A                                        ; $4603
    ADD HL,BC                                        ; $4604
    INC DE                                           ; $4605
    LD A,(DE)                                        ; $4606
    SUB $32                                          ; $4607
    LD (HL),A                                        ; $4609
    INC DE                                           ; $460A
    LD A,(DE)                                        ; $460B
    CP $FF                                           ; $460C
    JR Z,$461B                                       ; $460E
    DEC C                                            ; $4610
    DEC C                                            ; $4611
    POP HL                                           ; $4612
    INC HL                                           ; $4613
    LD A,$C                                          ; $4614
    CALL $4111                                       ; $4616
    JR $45FF                                         ; $4619
    POP HL                                           ; $461B
    LD B,$16                                         ; $461C
    CALL $410F                                       ; $461E
    DJNZ $461E                                       ; $4621
    CALL $4468                                       ; $4623
    LD A,$50                                         ; $4626
    CALL $4111                                       ; $4628
    CALL $4468                                       ; $462B
    LD A,$50                                         ; $462E
    CALL $4111                                       ; $4630
    JP MOSTRA_INSTRUCOES                             ; $4633
    PUSH BC                                          ; $4636
    LD B,$20                                         ; $4637
    DJNZ $4639                                       ; $4639
    POP BC                                           ; $463B
    RET                                              ; $463C
    PUSH AF                                          ; $463D
    ADD HL,DE                                        ; $463E
    CP $0                                            ; $463F
    JR Z,$4646                                       ; $4641
    LD A,(HL)                                        ; $4643
    ADD A,$80                                        ; $4644
    LD (HL),A                                        ; $4646
    CALL $4636                                       ; $4647
    POP AF                                           ; $464A
    RET                                              ; $464B
    XOR A                                            ; $464C
    LD B,$16                                         ; $464D
    JR $465D                                         ; $464F
    XOR A                                            ; $4651
    LD B,$18                                         ; $4652
    JR $465D                                         ; $4654
    LD B,$16                                         ; $4656
    JR $465C                                         ; $4658
    LD B,$18                                         ; $465A
    DEC A                                            ; $465C
    LD C,$20                                         ; $465D
    LD HL,(D_FILE)                                   ; $465F
    LD DE,$1                                         ; $4662
    PUSH BC                                          ; $4665
    CALL $463D                                       ; $4666
    DEC C                                            ; $4669
    JR NZ,$4666                                      ; $466A
    POP BC                                           ; $466C
    DEC B                                            ; $466D
    PUSH BC                                          ; $466E
    LD E,$21                                         ; $466F
    CALL $463D                                       ; $4671
    DJNZ $4671                                       ; $4674
    POP BC                                           ; $4676
    DEC C                                            ; $4677
    PUSH BC                                          ; $4678
    LD DE,$FFFF                                      ; $4679
    CALL $463D                                       ; $467C
    DEC C                                            ; $467F
    JR NZ,$467C                                      ; $4680
    POP BC                                           ; $4682
    DEC B                                            ; $4683
    RET Z                                            ; $4684
    PUSH BC                                          ; $4685
    LD E,$DF                                         ; $4686
    CALL $463D                                       ; $4688
    DJNZ $4688                                       ; $468B
    POP BC                                           ; $468D
    DEC C                                            ; $468E
    JR $4662                                         ; $468F

    ; Mostra as instruções. O jogador pode apertar I durante a demonstração. A apresentação também salta para cá ao detectar uma tecla.
MOSTRA_INSTRUCOES:
    CALL $43F7                                       ; $4691
    LD DE,$78B0                                      ; $4694
    INC DE                                           ; $4697
    INC HL                                           ; $4698
    LD A,(HL)                                        ; $4699
    CP $76                                           ; $469A
    JR NZ,$46A4                                      ; $469C
    LD A,$8                                          ; $469E
    CALL $5923                                       ; $46A0
    INC HL                                           ; $46A3
    LD A,(DE)                                        ; $46A4
    CP $FF                                           ; $46A5
    JR Z,INICIO_DO_JOGO                              ; $46A7
    SUB $32                                          ; $46A9
    LD (HL),A                                        ; $46AB
    INC HL                                           ; $46AC
    INC DE                                           ; $46AD
    LD A,(DE)                                        ; $46AE
    CP $30                                           ; $46AF
    JR NC,$4699                                      ; $46B1
    CALL $43F1                                       ; $46B3
    INC DE                                           ; $46B6
    INC DE                                           ; $46B7
    LD (HL),A                                        ; $46B8
    INC HL                                           ; $46B9
    DJNZ $46B8                                       ; $46BA
    JR $4699                                         ; $46BC

    ; Equivale ao original $495C após a apresentação. Prepara a segunda página. Uma entrada inicia o jogo. O fim da música leva à demonstração.
INICIO_DO_JOGO:
    LD HL,(D_FILE)                                   ; $46BE
    LD A,H                                           ; $46C1
    CP $40                                           ; $46C2
    JR Z,$46D9                                       ; $46C4
    LD (UM),HL                                       ; $46C6
    LD HL,APRESENTACAO                               ; $46C9
    LD (DOIS),HL                                     ; $46CC
    LD DE,$21                                        ; $46CF
    LD B,$19                                         ; $46D2
    LD (HL),$76                                      ; $46D4
    ADD HL,DE                                        ; $46D6
    DJNZ $46D4                                       ; $46D7
    LD HL,(DOIS)                                     ; $46D9
    CALL LIMPA_SEGUNDA_PAGINA                        ; $46DC
    CALL PREPARA_RODAPE                              ; $46DF
    CALL TESTAR_ENTRADA                              ; $46E2
    CP $BF                                           ; $46E5
    JR NZ,$46FE                                      ; $46E7
    LD A,H                                           ; $46E9
    CP $FA                                           ; $46EA
    JR NZ,$46FE                                      ; $46EC

    ; Muda o último glifo do rodapé e substitui as duas chamadas que decrementam vidas.
ATIVAR_VIDAS_ILIMITADAS:
    LD A,$C9                                         ; $46EE
    LD ($7AC5),A                                     ; $46F0
    LD HL,$118                                       ; $46F3
    LD ($4C8A),HL                                    ; $46F6
    LD ($4C92),HL                                    ; $46F9
    JR INICIO_JOGO_REAL                              ; $46FC
    CP $FF                                           ; $46FE
    JR NZ,INICIO_JOGO_REAL                           ; $4700
    LD HL,ESTADO_PT3                                 ; $4702
    BIT $7,(HL)                                      ; $4705
    JR Z,$46E2                                       ; $4707
    JR INICIO_DEMONSTRACAO                           ; $4709

    ; Prepara e copia as duas últimas linhas da segunda página.
PREPARA_RODAPE:
    LD HL,(DOIS)                                     ; $470B
    LD BC,$2D7                                       ; $470E
    ADD HL,BC                                        ; $4711
    LD B,$20                                         ; $4712
    LD (HL),$8A                                      ; $4714
    INC HL                                           ; $4716
    DJNZ $4714                                       ; $4717
    INC HL                                           ; $4719
    LD B,$20                                         ; $471A
    LD DE,DADOS_RODAPE                               ; $471C
    LD A,(DE)                                        ; $471F
    SUB $32                                          ; $4720
    LD (HL),A                                        ; $4722
    INC HL                                           ; $4723
    INC DE                                           ; $4724
    DJNZ $471F                                       ; $4725
    RET                                              ; $4727
    db $00,$00  ; $4728

    ; Limpa 22 linhas.
LIMPA_SEGUNDA_PAGINA:
    LD C,$16                                         ; $472A
    LD B,$20                                         ; $472C
    INC HL                                           ; $472E
    LD (HL),$0                                       ; $472F
    DJNZ $472E                                       ; $4731
    INC HL                                           ; $4733
    DEC C                                            ; $4734
    JR NZ,$472C                                      ; $4735
    RET                                              ; $4737

    ; ENDEREÇO no caderno. Ponteiro para o próximo par da trajetória do pulo.
ENDERECO_PULO:
    dw $0000

    ; Posição especial usada na sequência de morte.
MORTE_DO_CARA:
    dw $0000

    ; Preserva a direção de ONE para a sequência de morte.
ZERO:
    db $00  ; $473C

    ; Posição do personagem na página de vídeo.
CARA:
    dw $0000

    ; Direção. Zero para direita, diferente de zero para esquerda.
ONE:
    db $00  ; $473F

    ; Estado do personagem. 0 normal, 1 pulando, 2 na corda, 3 descendo da corda.
TWO:
    db $00  ; $4740

    ; Índice do quadro usado ao desenhar o personagem.
PRINT:
    db $00  ; $4741

    ; Zero permite pular. Um valor diferente de zero bloqueia o pulo.
BANDEIRA_PULO:
    db $00  ; $4742

    ; Zero indica jogo normal. Um valor diferente de zero indica demonstração.
THREE:
    db $00  ; $4743

    ; Ponteiro dos comandos da demonstração. Cada registro contém C, B e contador.
DEMONSTRA:
    dw $0000

    ; Contador de repetição do comando da demonstração.
FOUR:
    db $00  ; $4746

    ; Ponteiro para a página de vídeo normal.
UM:
    dw $0000

    ; Ponteiro para a segunda página de vídeo.
DOIS:
    dw $0000

    ; Endereço da tela atual. Avança ou recua em passos de 10 bytes.
LINHA_DADOS_TELAS:
    dw $0000

    ; Seleciona o modo de jogo normal.
INICIO_JOGO_REAL:
    XOR A                                            ; $474D
    JR $4752                                         ; $474E

    ; Seleciona o modo de demonstração.
INICIO_DEMONSTRACAO:
    LD A,$FF                                         ; $4750
    LD (THREE),A                                     ; $4752
    CALL SELECIONAR_EFEITOS_AY                       ; $4755
    LD HL,(DOIS)                                     ; $4758
    LD BC,$12B                                       ; $475B
    ADD HL,BC                                        ; $475E
    LD (CARA),HL                                     ; $475F
    LD (MORTE_DO_CARA),BC                            ; $4762
    XOR A                                            ; $4766
    LD (ZERO),A                                      ; $4767
    LD HL,ONE                                        ; $476A
    LD B,$4                                          ; $476D
    LD (HL),A                                        ; $476F
    INC HL                                           ; $4770
    DJNZ $476F                                       ; $4771

CARREGAR_COMANDOS_DEMONSTRACAO:
    LD HL,COMANDOS_DEMONSTRACAO                      ; $4773
    LD (DEMONSTRA),HL                                ; $4776
    INC HL                                           ; $4779
    INC HL                                           ; $477A
    LD A,(HL)                                        ; $477B
    LD (FOUR),A                                      ; $477C
    LD HL,ELDT                                       ; $477F
    LD (LINHA_DADOS_TELAS),HL                        ; $4782
    LD HL,(DOIS)                                     ; $4785
    LD BC,$B                                         ; $4788
    ADD HL,BC                                        ; $478B
    LD (CORDA),HL                                    ; $478C
    LD A,C                                           ; $478F
    LD (CONTADOR_CORDA),A                            ; $4790
    LD HL,$7C15                                      ; $4793
    LD (END_CORDA),HL                                ; $4796
    XOR A                                            ; $4799
    LD (OMO),A                                       ; $479A
    INC A                                            ; $479D
    LD ($4E0F),A                                     ; $479E
    LD HL,$7D06                                      ; $47A1
    LD ($7D27),HL                                    ; $47A4
    LD HL,$7D4C                                      ; $47A7
    LD ($5309),HL                                    ; $47AA
    LD A,$11                                         ; $47AD
    LD ($530B),A                                     ; $47AF
    LD HL,$1001                                      ; $47B2
    LD (MEDIDAS_BURACO_MOVEL),HL                     ; $47B5
    LD HL,$1100                                      ; $47B8
    LD ($5377),HL                                    ; $47BB
    LD HL,(LINHA_DADOS_TELAS)                        ; $47BE
    INC HL                                           ; $47C1
    INC HL                                           ; $47C2
    INC HL                                           ; $47C3
    LD A,(HL)                                        ; $47C4
    RES $4,A                                         ; $47C5
    LD (HL),A                                        ; $47C7
    INC HL                                           ; $47C8
    LD A,(HL)                                        ; $47C9
    INC HL                                           ; $47CA
    INC HL                                           ; $47CB
    INC HL                                           ; $47CC
    INC HL                                           ; $47CD
    INC HL                                           ; $47CE
    INC HL                                           ; $47CF
    BIT $7,A                                         ; $47D0
    JR NZ,$47C1                                      ; $47D2
    BIT $6,A                                         ; $47D4
    JR NZ,$47C1                                      ; $47D6
    RES $5,A                                         ; $47D8
    CP $7                                            ; $47DA
    JR NZ,$47C1                                      ; $47DC
    LD A,(THREE)                                     ; $47DE
    CP $0                                            ; $47E1
    CALL Z,PREPARA_RODAPE                            ; $47E3
    CALL MONTAR_TELA_SEGUNDA_PAGINA                  ; $47E6
    JR $482E                                         ; $47E9

    ; Redesenha os elementos do registro de tela na segunda página.
MONTAR_TELA_SEGUNDA_PAGINA:
    LD HL,(DOIS)                                     ; $47EB
    PUSH HL                                          ; $47EE
    LD BC,$2E5                                       ; $47EF
    ADD HL,BC                                        ; $47F2
    INC B                                            ; $47F3
    LD (HL),$8A                                      ; $47F4
    INC HL                                           ; $47F6
    DJNZ $47F4                                       ; $47F7
    POP HL                                           ; $47F9
    CALL LIMPA_SEGUNDA_PAGINA                        ; $47FA
    CALL $552A                                       ; $47FD
    CALL DESENHA_CHAO                                ; $4800
    CALL $5379                                       ; $4803
    CALL $508E                                       ; $4806
    CALL $5496                                       ; $4809
    CALL BURACO_PISCANTE                             ; $480C
    CALL DESENHA_ELEVADOR_SEGUNDA_PAGINA             ; $480F
    CALL ARANHAS_SEGUNDA_PAGINA                      ; $4812
    CALL DESENHA_CORDA_SEGUNDA_PAGINA                ; $4815
    CALL $530C                                       ; $4818
    CALL $51DD                                       ; $481B
    CALL PAREDES_PISCANTES                           ; $481E
    CALL PAREDES_ESMAGADORAS                         ; $4821
    CALL $5157                                       ; $4824
    CALL DESENHA_CRIATURAS                           ; $4827
    CALL DESENHA_CAVEIRA                             ; $482A
    RET                                              ; $482D
    LD A,(THREE)                                     ; $482E
    CP $0                                            ; $4831
    JR NZ,$483D                                      ; $4833
    CALL $465A                                       ; $4835
    CALL $4651                                       ; $4838
    JR $4843                                         ; $483B
    CALL $4656                                       ; $483D
    CALL $464C                                       ; $4840
    CALL $4D2A                                       ; $4843
    CALL $4B1B                                       ; $4846
    CALL $550D                                       ; $4849
    CALL $537E                                       ; $484C
    CALL $5424                                       ; $484F
    CALL $50C0                                       ; $4852
    CALL $54C2                                       ; $4855
    CALL $56F9                                       ; $4858
    CALL $523C                                       ; $485B
    CALL $5876                                       ; $485E
    CALL $4DA5                                       ; $4861
    CALL $5311                                       ; $4864
    CALL $51E2                                       ; $4867
    CALL $55B5                                       ; $486A
    CALL $566A                                       ; $486D
    CALL TESTAR_E_COLETAR_TESOURO                    ; $4870
    CALL $4F9A                                       ; $4873
    CALL $5796                                       ; $4876

    ; Chama o teste de morte antes de ler os comandos.
CICLO_PERSONAGEM:
    CALL TESTA_MORTE_DO_CARA                         ; $4879
    LD A,(THREE)                                     ; $487C
    CP $0                                            ; $487F
    JR Z,$48B6                                       ; $4881
    CALL TESTAR_ENTRADA                              ; $4883
    CP $DF                                           ; $4886
    JR NZ,$4890                                      ; $4888
    LD A,H                                           ; $488A
    CP $F7                                           ; $488B
    JP Z,MOSTRA_INSTRUCOES                           ; $488D
    CP $FF                                           ; $4890
    JP NZ,INICIO_JOGO_REAL                           ; $4892
    LD HL,(DEMONSTRA)                                ; $4895
    LD A,(FOUR)                                      ; $4898
    DEC A                                            ; $489B
    JR NZ,$48AE                                      ; $489C
    INC HL                                           ; $489E
    INC HL                                           ; $489F
    INC HL                                           ; $48A0
    LD (DEMONSTRA),HL                                ; $48A1
    LD C,(HL)                                        ; $48A4
    INC HL                                           ; $48A5
    LD B,(HL)                                        ; $48A6
    INC HL                                           ; $48A7
    LD A,(HL)                                        ; $48A8
    LD (FOUR),A                                      ; $48A9
    JR $48B9                                         ; $48AC
    LD (FOUR),A                                      ; $48AE
    LD C,(HL)                                        ; $48B1
    INC HL                                           ; $48B2
    LD B,(HL)                                        ; $48B3
    JR $48B9                                         ; $48B4
    CALL JOYSTICK_EMULA_TECLADO                      ; $48B6
    LD D,$0                                          ; $48B9
    LD A,(TWO)                                       ; $48BB
    CP $1                                            ; $48BE
    JP Z,$4965                                       ; $48C0
    CP $2                                            ; $48C3
    JP Z,$498B                                       ; $48C5
    CP $3                                            ; $48C8
    JP Z,$49D4                                       ; $48CA
    LD A,C                                           ; $48CD
    CP $F7                                           ; $48CE
    LD A,B                                           ; $48D0
    JR NZ,$48D7                                      ; $48D1
    CP $DF                                           ; $48D3
    JR Z,$4903                                       ; $48D5
    CP $DD                                           ; $48D7
    LD A,C                                           ; $48D9
    JR NZ,$48E0                                      ; $48DA
    CP $E7                                           ; $48DC
    JR Z,$493D                                       ; $48DE
    CP $EF                                           ; $48E0
    JR NZ,$4920                                      ; $48E2
    LD A,B                                           ; $48E4
    CP $F7                                           ; $48E5
    JR Z,$48F3                                       ; $48E7
    CP $F5                                           ; $48E9
    JR Z,$492E                                       ; $48EB
    CP $FD                                           ; $48ED
    JR Z,$494C                                       ; $48EF
    JR $4920                                         ; $48F1
    XOR A                                            ; $48F3
    LD (BANDEIRA_PULO),A                             ; $48F4
    LD A,$1                                          ; $48F7
    CALL DISPARAR_EFEITO_AY                          ; $48F9
    CALL $4B16                                       ; $48FC
    INC HL                                           ; $48FF
    XOR A                                            ; $4900
    JR $4912                                         ; $4901
    XOR A                                            ; $4903
    LD (BANDEIRA_PULO),A                             ; $4904
    LD A,$1                                          ; $4907
    CALL DISPARAR_EFEITO_AY                          ; $4909
    CALL $4B16                                       ; $490C
    DEC HL                                           ; $490F
    LD A,$FF                                         ; $4910
    LD (ONE),A                                       ; $4912
    LD A,(PRINT)                                     ; $4915
    ADD A,$6                                         ; $4918
    CP $12                                           ; $491A
    JR NZ,$4928                                      ; $491C
    JR $4927                                         ; $491E
    XOR A                                            ; $4920
    CALL $5998                                       ; $4921
    LD HL,(CARA)                                     ; $4924
    XOR A                                            ; $4927
    LD (PRINT),A                                     ; $4928
    JP $49EB                                         ; $492B
    LD A,(BANDEIRA_PULO)                             ; $492E
    CP D                                             ; $4931
    JR NZ,$48FC                                      ; $4932
    XOR A                                            ; $4934
    LD (ONE),A                                       ; $4935
    LD HL,PULO_DIREITA                               ; $4938
    JR $4955                                         ; $493B
    LD A,(BANDEIRA_PULO)                             ; $493D
    CP D                                             ; $4940
    JR NZ,$490C                                      ; $4941
    INC A                                            ; $4943
    LD (ONE),A                                       ; $4944
    LD HL,PULO_ESQUERDA                              ; $4947
    JR $4955                                         ; $494A
    LD A,(BANDEIRA_PULO)                             ; $494C
    CP D                                             ; $494F
    JR NZ,$4921                                      ; $4950
    LD HL,PULO_PARA_CIMA                             ; $4952
    LD A,$4                                          ; $4955
    CALL DISPARAR_EFEITO_AY                          ; $4957
    LD (ENDERECO_PULO),HL                            ; $495A
    LD A,$1                                          ; $495D
    LD (TWO),A                                       ; $495F
    LD (BANDEIRA_PULO),A                             ; $4962
    CALL $4B16                                       ; $4965
    PUSH HL                                          ; $4968
    LD HL,(ENDERECO_PULO)                            ; $4969
    LD D,$0                                          ; $496C
    LD E,(HL)                                        ; $496E
    LD A,E                                           ; $496F
    CP $64                                           ; $4970
    JR C,$4975                                       ; $4972
    DEC D                                            ; $4974
    INC HL                                           ; $4975
    LD A,(HL)                                        ; $4976
    LD (PRINT),A                                     ; $4977
    INC HL                                           ; $497A
    LD A,(HL)                                        ; $497B
    CP $C9                                           ; $497C
    JR NZ,$4984                                      ; $497E
    XOR A                                            ; $4980
    LD (TWO),A                                       ; $4981
    LD (ENDERECO_PULO),HL                            ; $4984
    POP HL                                           ; $4987
    ADD HL,DE                                        ; $4988
    JR $49EB                                         ; $4989
    PUSH BC                                          ; $498B
    CALL $4B16                                       ; $498C
    LD D,$0                                          ; $498F
    LD A,(ONE)                                       ; $4991
    CP D                                             ; $4994
    JR Z,$499D                                       ; $4995
    PUSH HL                                          ; $4997
    LD E,$1F                                         ; $4998
    ADD HL,DE                                        ; $499A
    LD (HL),D                                        ; $499B
    POP HL                                           ; $499C
    POP BC                                           ; $499D
    CALL $5973                                       ; $499E
    JR NZ,$49BA                                      ; $49A1
    NOP                                              ; $49A3
    NOP                                              ; $49A4
    NOP                                              ; $49A5
    LD A,$3                                          ; $49A6
    LD (TWO),A                                       ; $49A8
    LD A,$3                                          ; $49AB
    CALL DISPARAR_EFEITO_AY                          ; $49AD
    LD A,$18                                         ; $49B0
    LD (PRINT),A                                     ; $49B2
    LD E,$21                                         ; $49B5
    ADD HL,DE                                        ; $49B7
    JR $49E1                                         ; $49B8
    LD A,(ONE)                                       ; $49BA
    CP D                                             ; $49BD
    JR Z,$49CA                                       ; $49BE
    DEC HL                                           ; $49C0
    LD A,(HL)                                        ; $49C1
    CP $5                                            ; $49C2
    JR NZ,$49C0                                      ; $49C4
    INC HL                                           ; $49C6
    INC HL                                           ; $49C7
    JR $49D2                                         ; $49C8
    INC HL                                           ; $49CA
    LD A,(HL)                                        ; $49CB
    CP $5                                            ; $49CC
    JR NZ,$49CA                                      ; $49CE
    DEC HL                                           ; $49D0
    DEC HL                                           ; $49D1
    JR $49EB                                         ; $49D2
    CALL $4B16                                       ; $49D4
    XOR A                                            ; $49D7
    LD (PRINT),A                                     ; $49D8
    LD (BANDEIRA_PULO),A                             ; $49DB
    LD (TWO),A                                       ; $49DE
    LD A,(ONE)                                       ; $49E1
    CP $0                                            ; $49E4
    INC HL                                           ; $49E6
    JR Z,$49EB                                       ; $49E7
    DEC HL                                           ; $49E9
    DEC HL                                           ; $49EA
    LD DE,$84                                        ; $49EB
    INC HL                                           ; $49EE
    LD A,(HL)                                        ; $49EF
    CP $76                                           ; $49F0
    JR Z,$4A55                                       ; $49F2
    DEC HL                                           ; $49F4
    DEC HL                                           ; $49F5
    LD A,(HL)                                        ; $49F6
    CP $76                                           ; $49F7
    JR Z,$4A64                                       ; $49F9
    INC HL                                           ; $49FB
    LD (CARA),HL                                     ; $49FC
    CALL $4B1B                                       ; $49FF
    CALL $5910                                       ; $4A02
    LD DE,$1AE                                       ; $4A05
    ADD HL,DE                                        ; $4A08
    LD DE,(LINHA_DADOS_TELAS)                        ; $4A09
    INC DE                                           ; $4A0D
    INC DE                                           ; $4A0E
    INC DE                                           ; $4A0F
    INC DE                                           ; $4A10
    INC DE                                           ; $4A11
    INC DE                                           ; $4A12
    LD A,(DE)                                        ; $4A13
    LD C,$88                                         ; $4A14
    BIT $7,A                                         ; $4A16
    JR Z,$4A1C                                       ; $4A18
    LD C,$80                                         ; $4A1A
    LD B,$20                                         ; $4A1C
    PUSH HL                                          ; $4A1E
    LD A,(HL)                                        ; $4A1F
    LD DE,$21                                        ; $4A20
    CP C                                             ; $4A23
    JR Z,$4A35                                       ; $4A24
    CP D                                             ; $4A26
    JR Z,$4A35                                       ; $4A27
    POP HL                                           ; $4A29
    INC HL                                           ; $4A2A
    DJNZ $4A1E                                       ; $4A2B
    LD A,$8                                          ; $4A2D
    CALL $5923                                       ; $4A2F
    JP $4849                                         ; $4A32
    ADD HL,DE                                        ; $4A35
    LD D,A                                           ; $4A36
    LD A,(HL)                                        ; $4A37
    CP C                                             ; $4A38
    JR Z,$4A44                                       ; $4A39
    CP $0                                            ; $4A3B
    JR NZ,$4A29                                      ; $4A3D
    LD A,D                                           ; $4A3F
    CP $0                                            ; $4A40
    JR Z,$4A29                                       ; $4A42
    LD (HL),D                                        ; $4A44
    JR $4A29                                         ; $4A45
    LD ($4C09),HL                                    ; $4A47
    LD A,$C9                                         ; $4A4A
    LD ($4B5F),A                                     ; $4A4C
    RET                                              ; $4A4F
    db $00,$00,$00,$00,$00  ; $4A50
    DEC HL                                           ; $4A55
    CALL $594B                                       ; $4A56
    LD BC,$12B                                       ; $4A59
    JR NZ,$4A61                                      ; $4A5C
    LD BC,$254                                       ; $4A5E
    XOR A                                            ; $4A61
    JR $4A71                                         ; $4A62
    INC HL                                           ; $4A64
    CALL $594B                                       ; $4A65
    LD BC,$148                                       ; $4A68
    JR NZ,$4A70                                      ; $4A6B
    LD BC,$271                                       ; $4A6D
    LD A,B                                           ; $4A70
    LD (MORTE_DO_CARA),BC                            ; $4A71
    LD (ZERO),A                                      ; $4A75
    PUSH HL                                          ; $4A78
    CALL $4B1B                                       ; $4A79
    POP HL                                           ; $4A7C
    NOP                                              ; $4A7D
    LD DE,$21                                        ; $4A7E
    LD B,D                                           ; $4A81
    ADD HL,DE                                        ; $4A82
    INC B                                            ; $4A83
    LD A,(HL)                                        ; $4A84
    CP $8A                                           ; $4A85
    JR NZ,$4A82                                      ; $4A87
    LD HL,(DOIS)                                     ; $4A89
    LD DE,$2D8                                       ; $4A8C
    LD A,(ONE)                                       ; $4A8F
    CP $0                                            ; $4A92
    JR Z,$4A99                                       ; $4A94
    LD DE,$2F5                                       ; $4A96
    ADD HL,DE                                        ; $4A99
    LD DE,$FFDF                                      ; $4A9A
    ADD HL,DE                                        ; $4A9D
    DJNZ $4A9D                                       ; $4A9E
    LD (CARA),HL                                     ; $4AA0
    LD HL,(DOIS)                                     ; $4AA3
    LD DE,$302                                       ; $4AA6
    ADD HL,DE                                        ; $4AA9
    LD A,(ONE)                                       ; $4AAA
    CP B                                             ; $4AAD
    LD B,$1                                          ; $4AAE
    PUSH HL                                          ; $4AB0
    PUSH AF                                          ; $4AB1
    CALL Z,$5827                                     ; $4AB2
    POP AF                                           ; $4AB5
    PUSH AF                                          ; $4AB6
    CALL NZ,$583E                                    ; $4AB7
    POP AF                                           ; $4ABA
    POP HL                                           ; $4ABB
    CALL $5919                                       ; $4ABC
    ADD HL,DE                                        ; $4ABF
    NOP                                              ; $4AC0
    PUSH AF                                          ; $4AC1
    CALL Z,$5827                                     ; $4AC2
    POP AF                                           ; $4AC5
    PUSH AF                                          ; $4AC6
    CALL NZ,$583E                                    ; $4AC7

    ; A tabela avança ou recua dez bytes por tela.
MUDAR_TELA:
    LD HL,(LINHA_DADOS_TELAS)                        ; $4ACA
    LD BC,$A                                         ; $4ACD
    AND A                                            ; $4AD0
    SBC HL,BC                                        ; $4AD1
    POP AF                                           ; $4AD3
    JR NZ,$4AD8                                      ; $4AD4
    ADD HL,BC                                        ; $4AD6
    ADD HL,BC                                        ; $4AD7
    LD (LINHA_DADOS_TELAS),HL                        ; $4AD8
    CALL MONTAR_TELA_SEGUNDA_PAGINA                  ; $4ADB
    CALL $4B1B                                       ; $4ADE
    CALL $4D2A                                       ; $4AE1
    LD A,$3                                          ; $4AE4
    CALL $5923                                       ; $4AE6
    JP $4849                                         ; $4AE9
    db $03,$04,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $4AEC

    ; Copia três caracteres por linha, ao longo de quatro linhas.
RESERVA_CARACTERES:
    LD DE,$4AEE                                      ; $4AFA
    LD C,$4                                          ; $4AFD
    LD B,$3                                          ; $4AFF
    LD A,(HL)                                        ; $4B01
    LD (DE),A                                        ; $4B02
    INC HL                                           ; $4B03
    INC DE                                           ; $4B04
    DJNZ $4B01                                       ; $4B05
    PUSH BC                                          ; $4B07
    LD BC,$FFDC                                      ; $4B08
    ADD HL,BC                                        ; $4B0B
    POP BC                                           ; $4B0C
    DEC C                                            ; $4B0D
    JR NZ,$4AFF                                      ; $4B0E
    RET                                              ; $4B10

    ; Configura o teste de colisão durante o desenho do personagem.
TESTA_MORTE_DO_CARA:
    LD HL,$1020                                      ; $4B11
    JR $4B1E                                         ; $4B14
    LD HL,$6                                         ; $4B16
    JR $4B1E                                         ; $4B19
    LD HL,$0                                         ; $4B1B
    LD (PATCH_DESENHO_CARA),HL                       ; $4B1E
    LD HL,(CARA)                                     ; $4B21
    LD A,(TWO)                                       ; $4B24
    CP $2                                            ; $4B27
    JR NZ,$4B3A                                      ; $4B29
    LD DE,PERSONAGEM_CORDA_DIREITA                   ; $4B2B
    LD A,(ONE)                                       ; $4B2E
    CP $0                                            ; $4B31
    JR Z,$4B47                                       ; $4B33
    LD DE,PERSONAGEM_CORDA_ESQUERDA                  ; $4B35
    JR $4B47                                         ; $4B38
    LD DE,PERSONAGEM_DIREITA                         ; $4B3A
    LD A,(ONE)                                       ; $4B3D
    CP $0                                            ; $4B40
    JR Z,$4B47                                       ; $4B42
    LD DE,PERSONAGEM_ESQUERDA                        ; $4B44
    PUSH HL                                          ; $4B47
    DEC HL                                           ; $4B48
    CALL $4BF7                                       ; $4B49
    LD A,(PRINT)                                     ; $4B4C
    CP B                                             ; $4B4F
    JR Z,$4B56                                       ; $4B50
    INC DE                                           ; $4B52
    DEC A                                            ; $4B53
    JR NZ,$4B52                                      ; $4B54
    CALL $4BF7                                       ; $4B56
    POP HL                                           ; $4B59
    LD A,(PATCH_DESENHO_CARA)                        ; $4B5A
    CP $6                                            ; $4B5D
    RET Z                                            ; $4B5F
    LD A,(TWO)                                       ; $4B60
    CP B                                             ; $4B63
    RET NZ                                           ; $4B64
    LD C,$84                                         ; $4B65
    ADD HL,BC                                        ; $4B67
    LD A,(HL)                                        ; $4B68
    CP $94                                           ; $4B69
    JR Z,$4B71                                       ; $4B6B
    CP $96                                           ; $4B6D
    JR NZ,$4B81                                      ; $4B6F
    PUSH AF                                          ; $4B71
    LD A,(BANDEIRA_ELEVADOR)                         ; $4B72
    OR A                                             ; $4B75
    JR NZ,$4B7D                                      ; $4B76
    LD A,$9                                          ; $4B78
    CALL DISPARAR_EFEITO_AY                          ; $4B7A
    POP AF                                           ; $4B7D
    LD (BANDEIRA_ELEVADOR),A                         ; $4B7E
    LD A,(PATCH_DESENHO_CARA)                        ; $4B81
    CP B                                             ; $4B84
    RET Z                                            ; $4B85
    LD A,(HL)                                        ; $4B86
    CP B                                             ; $4B87
    JR Z,$4BA5                                       ; $4B88
    CALL $5989                                       ; $4B8A
    RET NZ                                           ; $4B8D
    DEC DE                                           ; $4B8E
    NOP                                              ; $4B8F
    NOP                                              ; $4B90
    NOP                                              ; $4B91
    NOP                                              ; $4B92
    NOP                                              ; $4B93
    LD A,(DE)                                        ; $4B94
    BIT $7,A                                         ; $4B95
    LD A,(HL)                                        ; $4B97
    JR NZ,$4B9E                                      ; $4B98
    CP $80                                           ; $4B9A
    JR Z,$4BA5                                       ; $4B9C
    CP $8                                            ; $4B9E
    JR Z,$4BA5                                       ; $4BA0
    CP $9                                            ; $4BA2
    RET NZ                                           ; $4BA4
    LD A,$6                                          ; $4BA5
    CALL DISPARAR_EFEITO_AY                          ; $4BA7
    POP BC                                           ; $4BAA
    CALL $4B16                                       ; $4BAB
    LD DE,(LINHA_DADOS_TELAS)                        ; $4BAE
    INC DE                                           ; $4BB2
    INC DE                                           ; $4BB3
    INC DE                                           ; $4BB4
    LD A,(DE)                                        ; $4BB5
    BIT $7,A                                         ; $4BB6
    JR Z,$4BC2                                       ; $4BB8
    BIT $6,A                                         ; $4BBA
    JR Z,$4BC2                                       ; $4BBC
    XOR A                                            ; $4BBE
    LD ($4C00),A                                     ; $4BBF
    LD BC,$83                                        ; $4BC2
    ADD HL,BC                                        ; $4BC5
    LD A,(HL)                                        ; $4BC6
    CP $8A                                           ; $4BC7
    JR Z,EFEITO_MORTE                                ; $4BC9
    CP $94                                           ; $4BCB
    JR Z,EFEITO_MORTE                                ; $4BCD
    CP $96                                           ; $4BCF
    JR Z,EFEITO_MORTE                                ; $4BD1
    PUSH HL                                          ; $4BD3
    CALL RESERVA_CARACTERES                          ; $4BD4
    LD HL,(CARA)                                     ; $4BD7
    LD C,$21                                         ; $4BDA
    ADD HL,BC                                        ; $4BDC
    LD (CARA),HL                                     ; $4BDD
    CALL $4B1B                                       ; $4BE0
    LD A,$7                                          ; $4BE3
    CALL $5923                                       ; $4BE5
    CALL $4B16                                       ; $4BE8
    POP HL                                           ; $4BEB
    LD DE,$4AEC                                      ; $4BEC
    CALL IMPRIME_CARACTERES                          ; $4BEF
    LD HL,(CARA)                                     ; $4BF2
    JR $4BC2                                         ; $4BF5
    LD C,$2                                          ; $4BF7
    LD B,$3                                          ; $4BF9
    PUSH BC                                          ; $4BFB
    LD A,(DE)                                        ; $4BFC
    CP $0                                            ; $4BFD
    JR Z,$4C0B                                       ; $4BFF
    LD B,A                                           ; $4C01
    LD A,(HL)                                        ; $4C02
    CP $0                                            ; $4C03
    JR Z,PATCH_DESENHO_CARA                          ; $4C05
    CP B                                             ; $4C07

    ; Código modificado em RAM por 0x4B1E. O modo decide quais dois bytes serão executados aqui.
PATCH_DESENHO_CARA:
    JR NZ,$4C1A                                      ; $4C08
    LD (HL),B                                        ; $4C0A
    NOP                                              ; $4C0B
    INC HL                                           ; $4C0C
    INC DE                                           ; $4C0D
    POP BC                                           ; $4C0E
    DJNZ $4BFB                                       ; $4C0F
    PUSH BC                                          ; $4C11
    LD C,$1E                                         ; $4C12
    ADD HL,BC                                        ; $4C14
    POP BC                                           ; $4C15
    DEC C                                            ; $4C16
    JR NZ,$4BF9                                      ; $4C17
    RET                                              ; $4C19
    POP BC                                           ; $4C1A
    POP BC                                           ; $4C1B
    POP HL                                           ; $4C1C
    POP BC                                           ; $4C1D
    LD HL,$3601                                      ; $4C1E
    CALL $4A47                                       ; $4C21
    CALL $4B21                                       ; $4C24
    LD A,$70                                         ; $4C27
    LD ($4C0A),A                                     ; $4C29
    CALL $595C                                       ; $4C2C
    ADD HL,BC                                        ; $4C2F
    CALL RESERVA_CARACTERES                          ; $4C30

EFEITO_MORTE:
    LD A,$7                                          ; $4C33
    CALL DISPARAR_EFEITO_AY                          ; $4C35
    LD B,$4                                          ; $4C38
    PUSH BC                                          ; $4C3A
    LD A,$A                                          ; $4C3B
    CALL $5923                                       ; $4C3D
    CALL $4403                                       ; $4C40
    LD (HL),$95                                      ; $4C43
    LD BC,$62                                        ; $4C45
    ADD HL,BC                                        ; $4C48
    LD A,$A                                          ; $4C49
    CALL $5923                                       ; $4C4B
    LD DE,$4AEC                                      ; $4C4E
    CALL IMPRIME_CARACTERES                          ; $4C51
    POP BC                                           ; $4C54
    DJNZ $4C3A                                       ; $4C55
    LD A,$A                                          ; $4C57
    LD ($4C00),A                                     ; $4C59
    CALL $5923                                       ; $4C5C
    LD A,(ONE)                                       ; $4C5F
    CP $0                                            ; $4C62
    LD DE,MORTE_DIREITA                              ; $4C64
    JR Z,$4C6C                                       ; $4C67
    LD DE,MORTE_ESQUERDA                             ; $4C69
    LD B,$7                                          ; $4C6C

IMPRIMIR_QUADRO_MORTE:
    CALL IMPRIME_CARACTERES                          ; $4C6E
    LD A,$F                                          ; $4C71
    CALL $5923                                       ; $4C73
    LD A,(DE)                                        ; $4C76
    CP $48                                           ; $4C77
    JR NZ,$4C7F                                      ; $4C79
    DEC DE                                           ; $4C7B
    DEC A                                            ; $4C7C
    JR NZ,$4C7B                                      ; $4C7D
    DJNZ IMPRIMIR_QUADRO_MORTE                       ; $4C7F
    LD HL,(DOIS)                                     ; $4C81
    LD DE,$317                                       ; $4C84
    ADD HL,DE                                        ; $4C87
    LD B,$1                                          ; $4C88
    CALL $583E                                       ; $4C8A
    LD HL,(D_FILE)                                   ; $4C8D
    ADD HL,DE                                        ; $4C90
    INC B                                            ; $4C91
    CALL $583E                                       ; $4C92
    LD A,$50                                         ; $4C95
    CALL $5923                                       ; $4C97
    LD A,(THREE)                                     ; $4C9A
    CP $0                                            ; $4C9D
    JP NZ,$4CE0                                      ; $4C9F
    LD A,(HL)                                        ; $4CA2
    CP $9C                                           ; $4CA3
    JR Z,$4CE0                                       ; $4CA5
    CALL $4656                                       ; $4CA7
    CALL $464C                                       ; $4CAA
    LD HL,(DOIS)                                     ; $4CAD
    LD BC,(MORTE_DO_CARA)                            ; $4CB0
    ADD HL,BC                                        ; $4CB4
    LD (CARA),HL                                     ; $4CB5
    LD A,(ZERO)                                      ; $4CB8
    LD (ONE),A                                       ; $4CBB
    XOR A                                            ; $4CBE
    LD (TWO),A                                       ; $4CBF
    LD (PRINT),A                                     ; $4CC2
    LD (BANDEIRA_PULO),A                             ; $4CC5
    CALL MONTAR_TELA_SEGUNDA_PAGINA                  ; $4CC8
    CALL $4B1B                                       ; $4CCB
    CALL $4D2A                                       ; $4CCE
    LD A,$F                                          ; $4CD1
    CALL $5923                                       ; $4CD3
    CALL TESTAR_ENTRADA                              ; $4CD6
    CP $FF                                           ; $4CD9
    JR Z,$4CD6                                       ; $4CDB
    JP $4849                                         ; $4CDD
    LD A,$FF                                         ; $4CE0
    CALL $548A                                       ; $4CE2
    LD HL,(D_FILE)                                   ; $4CE5
    LD BC,$21B                                       ; $4CE8
    ADD HL,BC                                        ; $4CEB
    LD DE,$7BD2                                      ; $4CEC
    CALL IMPRIMIR_TEXTO_COM_EFEITO                   ; $4CEF
    LD BC,$2F                                        ; $4CF2
    ADD HL,BC                                        ; $4CF5
    INC DE                                           ; $4CF6
    LD A,$64                                         ; $4CF7
    CALL $5923                                       ; $4CF9
    CALL IMPRIMIR_TEXTO_COM_EFEITO                   ; $4CFC
    LD C,$29                                         ; $4CFF
    ADD HL,BC                                        ; $4D01
    INC DE                                           ; $4D02
    LD A,$32                                         ; $4D03
    CALL $5923                                       ; $4D05
    CALL IMPRIMIR_TEXTO_COM_EFEITO                   ; $4D08
    CALL SELECIONAR_MUSICA_PT3                       ; $4D0B
    CALL TESTAR_ENTRADA                              ; $4D0E
    CP $DF                                           ; $4D11
    JR NZ,$4D1B                                      ; $4D13
    LD A,H                                           ; $4D15
    CP $F7                                           ; $4D16
    JP Z,MOSTRA_INSTRUCOES                           ; $4D18
    CP $FF                                           ; $4D1B
    JP NZ,INICIO_JOGO_REAL                           ; $4D1D
    LD HL,ESTADO_PT3                                 ; $4D20
    BIT $7,(HL)                                      ; $4D23
    JR Z,$4D0E                                       ; $4D25
    JP INICIO_DEMONSTRACAO                           ; $4D27
    LD HL,(DOIS)                                     ; $4D2A
    LD (D_FILE),HL                                   ; $4D2D
    PUSH HL                                          ; $4D30
    CALL $592D                                       ; $4D31
    LD (DOIS),HL                                     ; $4D34
    POP HL                                           ; $4D37
    LD (UM),HL                                       ; $4D38
    RET                                              ; $4D3B

    ; Entrada de teste do desenho genérico.
TESTA_TESOURO:
    PUSH HL                                          ; $4D3C
    LD HL,$1A20                                      ; $4D3D
    JR $4D50                                         ; $4D40

    ; Entrada de limpeza do desenho genérico.
APAGA_CARACTERES:
    PUSH HL                                          ; $4D42
    LD HL,$6                                         ; $4D43
    JR $4D50                                         ; $4D46

    ; Entrada de impressão do desenho genérico.
IMPRIME_CARACTERES:
    PUSH HL                                          ; $4D48
    LD HL,$0                                         ; $4D49
    XOR A                                            ; $4D4C
    LD ($4D63),A                                     ; $4D4D
    LD (PATCH_DESENHO_CARACTERES),HL                 ; $4D50
    POP HL                                           ; $4D53
    PUSH HL                                          ; $4D54
    PUSH BC                                          ; $4D55
    LD A,(DE)                                        ; $4D56
    LD B,A                                           ; $4D57
    INC DE                                           ; $4D58
    LD A,(DE)                                        ; $4D59
    LD C,A                                           ; $4D5A
    PUSH BC                                          ; $4D5B
    PUSH HL                                          ; $4D5C
    PUSH BC                                          ; $4D5D
    INC DE                                           ; $4D5E
    LD A,(DE)                                        ; $4D5F
    CP $0                                            ; $4D60
    JR Z,$4D6E                                       ; $4D62
    LD B,A                                           ; $4D64
    LD A,(HL)                                        ; $4D65
    CP $0                                            ; $4D66
    JR Z,PATCH_DESENHO_CARACTERES                    ; $4D68
    CP B                                             ; $4D6A

    ; 0x4D50 escreve dois bytes aqui. Conforme a entrada, executa JR NZ, LD B,0 ou dois NOPs.
PATCH_DESENHO_CARACTERES:
    JR NZ,$4D87                                      ; $4D6B
    LD (HL),B                                        ; $4D6D
    NOP                                              ; $4D6E
    INC HL                                           ; $4D6F
    LD A,(HL)                                        ; $4D70
    CP $76                                           ; $4D71
    JR NZ,$4D79                                      ; $4D73
    LD BC,$FFE0                                      ; $4D75
    ADD HL,BC                                        ; $4D78
    POP BC                                           ; $4D79
    DJNZ $4D5D                                       ; $4D7A
    POP HL                                           ; $4D7C

    ; O incremento de −33 sobe uma linha, na mesma coluna.
SUBIR_LINHA_DO_DESENHO:
    LD BC,$FFDF                                      ; $4D7D
    ADD HL,BC                                        ; $4D80
    POP BC                                           ; $4D81
    DEC C                                            ; $4D82
    JR NZ,$4D5B                                      ; $4D83
    JR $4D8A                                         ; $4D85
    POP BC                                           ; $4D87
    POP HL                                           ; $4D88
    POP BC                                           ; $4D89
    INC DE                                           ; $4D8A
    POP BC                                           ; $4D8B
    POP HL                                           ; $4D8C
    CALL $43EB                                       ; $4D8D
    RET                                              ; $4D90
    db $00  ; $4D91

    ; Posição de vídeo da corda.
CORDA:
    dw $0000

    ; Ponteiro para os dados da animação da corda.
END_CORDA:
    dw $0000

    ; Deslocamento usado para calcular a posição da corda.
CONTADOR_CORDA:
    db $00  ; $4D96

    ; Sentido de atualização da corda e do contador.
OMO:
    db $00  ; $4D97

    ; Entrada de corda para a segunda página.
DESENHA_CORDA_SEGUNDA_PAGINA:
    LD HL,(DOIS)                                     ; $4D98
    LD A,(CONTADOR_CORDA)                            ; $4D9B
    INC HL                                           ; $4D9E
    DEC A                                            ; $4D9F
    JR NZ,$4D9E                                      ; $4DA0
    LD (CORDA),HL                                    ; $4DA2
    XOR A                                            ; $4DA5
    LD ($4E9B),A                                     ; $4DA6
    LD HL,(LINHA_DADOS_TELAS)                        ; $4DA9
    INC HL                                           ; $4DAC
    INC HL                                           ; $4DAD
    INC HL                                           ; $4DAE
    INC HL                                           ; $4DAF
    INC HL                                           ; $4DB0
    INC HL                                           ; $4DB1
    INC HL                                           ; $4DB2
    LD A,(HL)                                        ; $4DB3
    BIT $2,A                                         ; $4DB4
    JR Z,$4DBD                                       ; $4DB6
    LD A,$70                                         ; $4DB8
    LD ($4E9B),A                                     ; $4DBA
    CALL $4E80                                       ; $4DBD
    LD A,$77                                         ; $4DC0
    LD ($4E9B),A                                     ; $4DC2
    LD A,(OMO)                                       ; $4DC5
    CP B                                             ; $4DC8
    JR Z,$4DE1                                       ; $4DC9
    CALL $4EA3                                       ; $4DCB
    RES $7,A                                         ; $4DCE
    CP B                                             ; $4DD0
    JR Z,$4DF7                                       ; $4DD1
    CALL $4EA3                                       ; $4DD3
    RES $7,A                                         ; $4DD6
    CP B                                             ; $4DD8
    JR NZ,$4E05                                      ; $4DD9
    XOR A                                            ; $4DDB
    CALL $4E15                                       ; $4DDC
    JR $4E05                                         ; $4DDF
    LD A,(DE)                                        ; $4DE1
    RES $7,A                                         ; $4DE2
    CP B                                             ; $4DE4
    JR NZ,$4E05                                      ; $4DE5
    INC A                                            ; $4DE7
    LD (OMO),A                                       ; $4DE8
    INC A                                            ; $4DEB
    LD ($4E0F),A                                     ; $4DEC
    CALL $4EA3                                       ; $4DEF
    CALL $4EA3                                       ; $4DF2
    JR $4E05                                         ; $4DF5
    XOR A                                            ; $4DF7
    LD (OMO),A                                       ; $4DF8
    INC A                                            ; $4DFB
    LD ($4E0F),A                                     ; $4DFC
    INC DE                                           ; $4DFF
    LD A,(DE)                                        ; $4E00
    BIT $7,A                                         ; $4E01
    JR Z,$4DFF                                       ; $4E03
    INC DE                                           ; $4E05
    LD (END_CORDA),DE                                ; $4E06
    DEC DE                                           ; $4E0A
    LD A,(DE)                                        ; $4E0B
    RES $7,A                                         ; $4E0C
    CP $1                                            ; $4E0E
    CALL NZ,$4E18                                    ; $4E10
    JR $4E2C                                         ; $4E13
    LD ($4E0F),A                                     ; $4E15
    LD HL,(CORDA)                                    ; $4E18
    INC HL                                           ; $4E1B
    LD A,(CONTADOR_CORDA)                            ; $4E1C
    LD C,A                                           ; $4E1F
    INC C                                            ; $4E20
    LD A,(OMO)                                       ; $4E21
    CP B                                             ; $4E24
    CALL $5965                                       ; $4E25
    RET                                              ; $4E28
    db $00,$00,$00  ; $4E29
    LD HL,(LINHA_DADOS_TELAS)                        ; $4E2C
    INC HL                                           ; $4E2F
    INC HL                                           ; $4E30
    INC HL                                           ; $4E31
    INC HL                                           ; $4E32
    INC HL                                           ; $4E33
    INC HL                                           ; $4E34
    INC HL                                           ; $4E35
    LD A,(HL)                                        ; $4E36
    BIT $2,A                                         ; $4E37
    RET Z                                            ; $4E39
    CALL $4E80                                       ; $4E3A
    LD A,(TWO)                                       ; $4E3D
    CP $2                                            ; $4E40
    RET Z                                            ; $4E42
    DEC HL                                           ; $4E43
    LD A,(HL)                                        ; $4E44
    CP B                                             ; $4E45
    JR NZ,$4E5A                                      ; $4E46
    DEC HL                                           ; $4E48
    LD A,(HL)                                        ; $4E49
    CP B                                             ; $4E4A
    JR NZ,$4E5B                                      ; $4E4B
    INC HL                                           ; $4E4D
    INC HL                                           ; $4E4E
    INC HL                                           ; $4E4F
    LD A,(HL)                                        ; $4E50
    CP B                                             ; $4E51
    JR NZ,$4E5F                                      ; $4E52
    INC HL                                           ; $4E54
    LD A,(HL)                                        ; $4E55
    CP B                                             ; $4E56
    JR NZ,$4E60                                      ; $4E57
    RET                                              ; $4E59
    DEC HL                                           ; $4E5A
    PUSH HL                                          ; $4E5B
    XOR A                                            ; $4E5C
    JR $4E61                                         ; $4E5D
    INC HL                                           ; $4E5F
    PUSH HL                                          ; $4E60
    PUSH AF                                          ; $4E61
    CALL $4B16                                       ; $4E62
    POP AF                                           ; $4E65
    POP HL                                           ; $4E66
    LD (ONE),A                                       ; $4E67
    LD (CARA),HL                                     ; $4E6A
    LD A,$2                                          ; $4E6D
    LD (TWO),A                                       ; $4E6F
    LD A,$2                                          ; $4E72
    CALL DISPARAR_EFEITO_AY                          ; $4E74
    XOR A                                            ; $4E77
    LD (PRINT),A                                     ; $4E78
    CALL $4B1B                                       ; $4E7B
    JR $4E3A                                         ; $4E7E
    LD HL,(CORDA)                                    ; $4E80
    LD DE,(END_CORDA)                                ; $4E83
    LD BC,$21                                        ; $4E87
    LD A,(DE)                                        ; $4E8A
    AND $F0                                          ; $4E8B
    CALL $4EAA                                       ; $4E8D
    LD A,(DE)                                        ; $4E90
    AND $F                                           ; $4E91
    BIT $3,A                                         ; $4E93
    JR Z,$4E9B                                       ; $4E95
    RES $3,A                                         ; $4E97
    ADD A,$80                                        ; $4E99
    LD (HL),A                                        ; $4E9B
    INC DE                                           ; $4E9C
    LD A,(DE)                                        ; $4E9D
    BIT $7,A                                         ; $4E9E
    JR Z,$4E8B                                       ; $4EA0
    RET                                              ; $4EA2
    DEC DE                                           ; $4EA3
    LD A,(DE)                                        ; $4EA4
    BIT $7,A                                         ; $4EA5
    JR Z,$4EA3                                       ; $4EA7
    RET                                              ; $4EA9
    CP B                                             ; $4EAA
    RET Z                                            ; $4EAB
    CP $10                                           ; $4EAC
    JR NZ,$4EB2                                      ; $4EAE
    INC HL                                           ; $4EB0
    RET                                              ; $4EB1
    CP $20                                           ; $4EB2
    JR NZ,$4EB9                                      ; $4EB4
    INC HL                                           ; $4EB6
    ADD HL,BC                                        ; $4EB7
    RET                                              ; $4EB8
    CP $30                                           ; $4EB9
    JR Z,$4EB7                                       ; $4EBB
    CP $40                                           ; $4EBD
    JR NZ,$4EC2                                      ; $4EBF
    ADD HL,BC                                        ; $4EC1
    DEC HL                                           ; $4EC2
    RET                                              ; $4EC3
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $4EC4
    db $00,$00,$00,$00  ; $4ED4

    ; Inicializa e desenha os quatro slots de criaturas.
DESENHA_CRIATURAS:
    LD HL,$4EC5                                      ; $4ED8
    LD B,$4                                          ; $4EDB
    LD (HL),$0                                       ; $4EDD
    INC HL                                           ; $4EDF
    INC HL                                           ; $4EE0
    INC HL                                           ; $4EE1
    INC HL                                           ; $4EE2
    DJNZ $4EDD                                       ; $4EE3
    LD HL,(DOIS)                                     ; $4EE5
    LD BC,$18D                                       ; $4EE8
    ADD HL,BC                                        ; $4EEB
    LD BC,(LINHA_DADOS_TELAS)                        ; $4EEC
    PUSH HL                                          ; $4EF0
    CALL $4F50                                       ; $4EF1
    JR Z,$4F00                                       ; $4EF4
    LD ($4EC4),HL                                    ; $4EF6
    LD ($4EC6),DE                                    ; $4EF9
    CALL IMPRIME_CARACTERES                          ; $4EFD
    POP HL                                           ; $4F00
    INC BC                                           ; $4F01
    PUSH HL                                          ; $4F02
    CALL $4F50                                       ; $4F03
    JR Z,$4F12                                       ; $4F06
    LD ($4EC8),HL                                    ; $4F08
    LD ($4ECA),DE                                    ; $4F0B
    CALL IMPRIME_CARACTERES                          ; $4F0F
    POP HL                                           ; $4F12
    LD DE,$129                                       ; $4F13
    ADD HL,DE                                        ; $4F16
    INC BC                                           ; $4F17
    PUSH BC                                          ; $4F18
    INC BC                                           ; $4F19
    INC BC                                           ; $4F1A
    INC BC                                           ; $4F1B
    INC BC                                           ; $4F1C
    INC BC                                           ; $4F1D
    INC BC                                           ; $4F1E
    PUSH HL                                          ; $4F1F
    CALL $4F50                                       ; $4F20
    JR Z,$4F2F                                       ; $4F23
    LD ($4ECC),HL                                    ; $4F25
    LD ($4ECE),DE                                    ; $4F28
    CALL IMPRIME_CARACTERES                          ; $4F2C
    POP HL                                           ; $4F2F
    INC BC                                           ; $4F30
    CALL $4F50                                       ; $4F31
    JR Z,$4F40                                       ; $4F34
    LD ($4ED0),HL                                    ; $4F36
    LD ($4ED2),DE                                    ; $4F39
    CALL IMPRIME_CARACTERES                          ; $4F3D
    POP BC                                           ; $4F40
    LD A,(BC)                                        ; $4F41
    CALL $4F7C                                       ; $4F42
    LD ($4ED4),HL                                    ; $4F45
    LD A,(BC)                                        ; $4F48
    CALL $4F84                                       ; $4F49
    LD ($4ED6),HL                                    ; $4F4C
    RET                                              ; $4F4F
    LD A,(BC)                                        ; $4F50
    AND $F                                           ; $4F51
    CP $0                                            ; $4F53
    RET Z                                            ; $4F55
    LD DE,GRAFICOS_CRIATURAS                         ; $4F56
    DEC A                                            ; $4F59
    JR Z,$4F67                                       ; $4F5A
    PUSH AF                                          ; $4F5C

    ; O byte C8 separa os tipos de criatura.
procurar_separador_ret_z:
    INC DE                                           ; $4F5D
    LD A,(DE)                                        ; $4F5E
    CP $C8                                           ; $4F5F
    JR NZ,procurar_separador_ret_z                   ; $4F61
    INC DE                                           ; $4F63
    POP AF                                           ; $4F64
    JR $4F59                                         ; $4F65
    LD A,(BC)                                        ; $4F67
    AND $F0                                          ; $4F68
    RRC A                                            ; $4F6A
    RRC A                                            ; $4F6C
    RRC A                                            ; $4F6E
    RRC A                                            ; $4F70
    INC A                                            ; $4F72
    DEC A                                            ; $4F73
    JR Z,$4F7A                                       ; $4F74
    INC HL                                           ; $4F76
    INC HL                                           ; $4F77
    JR $4F73                                         ; $4F78
    CP D                                             ; $4F7A
    RET                                              ; $4F7B
    RRC A                                            ; $4F7C
    RRC A                                            ; $4F7E
    RRC A                                            ; $4F80
    RRC A                                            ; $4F82
    AND $F                                           ; $4F84
    NOP                                              ; $4F86
    NOP                                              ; $4F87
    INC A                                            ; $4F88
    LD HL,MOVIMENTOS_CRIATURAS                       ; $4F89
    DEC A                                            ; $4F8C
    RET Z                                            ; $4F8D
    PUSH AF                                          ; $4F8E

    ; O byte C9 encerra a lista de passos e precede a contagem de recuo.
procurar_terminador_de_movimento_ret:
    INC HL                                           ; $4F8F
    LD A,(HL)                                        ; $4F90
    CP $C9                                           ; $4F91
    JR NZ,procurar_terminador_de_movimento_ret       ; $4F93
    INC HL                                           ; $4F95
    INC HL                                           ; $4F96
    POP AF                                           ; $4F97
    JR $4F8C                                         ; $4F98
    LD HL,($4EC4)                                    ; $4F9A
    LD A,H                                           ; $4F9D
    CP $0                                            ; $4F9E
    JR Z,$4FB7                                       ; $4FA0
    LD DE,($4EC6)                                    ; $4FA2
    LD BC,($4ED4)                                    ; $4FA6
    CALL $5017                                       ; $4FAA
    LD ($4EC4),HL                                    ; $4FAD
    LD ($4EC6),DE                                    ; $4FB0
    CALL IMPRIME_CARACTERES                          ; $4FB4
    LD HL,($4EC8)                                    ; $4FB7
    LD A,H                                           ; $4FBA
    CP $0                                            ; $4FBB
    JR Z,$4FD4                                       ; $4FBD
    LD DE,($4ECA)                                    ; $4FBF
    LD BC,($4ED4)                                    ; $4FC3
    CALL $5017                                       ; $4FC7
    LD ($4EC8),HL                                    ; $4FCA
    LD ($4ECA),DE                                    ; $4FCD
    CALL IMPRIME_CARACTERES                          ; $4FD1
    LD ($4ED4),BC                                    ; $4FD4
    LD HL,($4ECC)                                    ; $4FD8
    LD A,H                                           ; $4FDB
    CP $0                                            ; $4FDC
    JR Z,$4FF5                                       ; $4FDE
    LD DE,($4ECE)                                    ; $4FE0
    LD BC,($4ED6)                                    ; $4FE4
    CALL $5017                                       ; $4FE8
    LD ($4ECC),HL                                    ; $4FEB
    LD ($4ECE),DE                                    ; $4FEE
    CALL IMPRIME_CARACTERES                          ; $4FF2
    LD HL,($4ED0)                                    ; $4FF5
    LD A,H                                           ; $4FF8
    CP $0                                            ; $4FF9
    JR Z,$5012                                       ; $4FFB
    LD DE,($4ED2)                                    ; $4FFD
    LD BC,($4ED6)                                    ; $5001
    CALL $5017                                       ; $5005
    LD ($4ED0),HL                                    ; $5008
    LD ($4ED2),DE                                    ; $500B
    CALL IMPRIME_CARACTERES                          ; $500F
    LD ($4ED6),BC                                    ; $5012
    RET                                              ; $5016
    LD A,(BC)                                        ; $5017
    CP $0                                            ; $5018
    JR NZ,$5021                                      ; $501A
    CALL IMPRIME_CARACTERES                          ; $501C
    JR $5024                                         ; $501F
    CALL APAGA_CARACTERES                            ; $5021
    LD A,(BC)                                        ; $5024
    PUSH BC                                          ; $5025
    LD B,$0                                          ; $5026
    LD C,A                                           ; $5028
    CP $64                                           ; $5029
    JR C,$502E                                       ; $502B
    DEC B                                            ; $502D
    ADD HL,BC                                        ; $502E
    POP BC                                           ; $502F
    LD A,(BC)                                        ; $5030
    CP $DF                                           ; $5031
    JR Z,$5076                                       ; $5033
    CP $0                                            ; $5035
    JR Z,$5076                                       ; $5037
    CP $21                                           ; $5039
    JR Z,$5076                                       ; $503B
    CP $DE                                           ; $503D
    JR Z,$505F                                       ; $503F
    CP $FF                                           ; $5041
    JR Z,$505F                                       ; $5043
    CP $20                                           ; $5045
    JR Z,$505F                                       ; $5047
    LD A,(HL)                                        ; $5049
    CP $76                                           ; $504A
    JR NZ,$5054                                      ; $504C
    PUSH BC                                          ; $504E
    LD BC,$FFE0                                      ; $504F
    ADD HL,BC                                        ; $5052
    POP BC                                           ; $5053
    LD A,(DE)                                        ; $5054
    BIT $7,A                                         ; $5055
    JR NZ,$5076                                      ; $5057
    INC DE                                           ; $5059
    DEC A                                            ; $505A
    JR NZ,$5059                                      ; $505B
    JR $5077                                         ; $505D
    LD A,(HL)                                        ; $505F
    CP $76                                           ; $5060
    JR NZ,$506A                                      ; $5062
    PUSH BC                                          ; $5064
    LD BC,$20                                        ; $5065
    ADD HL,BC                                        ; $5068
    POP BC                                           ; $5069
    LD A,(DE)                                        ; $506A
    BIT $7,A                                         ; $506B
    JR Z,$5076                                       ; $506D
    RES $7,A                                         ; $506F
    DEC DE                                           ; $5071
    DEC A                                            ; $5072
    JR NZ,$5071                                      ; $5073
    DEC DE                                           ; $5075
    INC DE                                           ; $5076
    LD A,(DE)                                        ; $5077
    CP $C9                                           ; $5078
    JR NZ,$5082                                      ; $507A
    INC DE                                           ; $507C
    LD A,(DE)                                        ; $507D
    DEC DE                                           ; $507E
    DEC A                                            ; $507F
    JR NZ,$507E                                      ; $5080
    INC BC                                           ; $5082
    LD A,(BC)                                        ; $5083
    CP $C9                                           ; $5084
    RET NZ                                           ; $5086
    INC BC                                           ; $5087
    LD A,(BC)                                        ; $5088
    DEC BC                                           ; $5089
    DEC A                                            ; $508A
    JR NZ,$5089                                      ; $508B
    RET                                              ; $508D
    LD HL,(LINHA_DADOS_TELAS)                        ; $508E
    INC HL                                           ; $5091
    INC HL                                           ; $5092
    INC HL                                           ; $5093
    LD A,(HL)                                        ; $5094
    BIT $7,A                                         ; $5095
    RET Z                                            ; $5097
    LD HL,(DOIS)                                     ; $5098
    LD BC,$1F0                                       ; $509B
    BIT $5,A                                         ; $509E
    JR Z,$50A5                                       ; $50A0
    LD BC,$253                                       ; $50A2
    ADD HL,BC                                        ; $50A5
    BIT $6,A                                         ; $50A6
    LD D,$8                                          ; $50A8
    JR Z,$50AE                                       ; $50AA
    LD D,$80                                         ; $50AC
    LD (HL),D                                        ; $50AE
    INC HL                                           ; $50AF
    LD A,(HL)                                        ; $50B0
    CP $76                                           ; $50B1
    JR NZ,$50AE                                      ; $50B3
    INC HL                                           ; $50B5
    LD A,(HL)                                        ; $50B6
    CP $8A                                           ; $50B7
    JR NZ,$50AE                                      ; $50B9
    LD HL,(DOIS)                                     ; $50BB
    JR $50C3                                         ; $50BE
    LD HL,(D_FILE)                                   ; $50C0
    LD DE,(LINHA_DADOS_TELAS)                        ; $50C3
    INC DE                                           ; $50C7
    INC DE                                           ; $50C8
    INC DE                                           ; $50C9
    LD A,(DE)                                        ; $50CA
    BIT $7,A                                         ; $50CB
    RET Z                                            ; $50CD
    LD BC,$1AE                                       ; $50CE
    BIT $5,A                                         ; $50D1
    JR Z,$50D8                                       ; $50D3
    LD BC,$211                                       ; $50D5
    LD ($7D29),A                                     ; $50D8
    ADD HL,BC                                        ; $50DB
    LD B,$4                                          ; $50DC
    PUSH BC                                          ; $50DE
    LD C,$2                                          ; $50DF
    LD DE,($7D27)                                    ; $50E1
    CALL $5107                                       ; $50E5
    CALL $5107                                       ; $50E8
    PUSH BC                                          ; $50EB
    LD C,$19                                         ; $50EC
    ADD HL,BC                                        ; $50EE
    POP BC                                           ; $50EF
    DEC C                                            ; $50F0
    JR NZ,$50E5                                      ; $50F1
    LD BC,$FFC6                                      ; $50F3
    ADD HL,BC                                        ; $50F6
    POP BC                                           ; $50F7
    DJNZ $50DE                                       ; $50F8
    LD A,(DE)                                        ; $50FA
    CP $C9                                           ; $50FB
    JR NZ,$5102                                      ; $50FD
    LD DE,$7D06                                      ; $50FF
    LD ($7D27),DE                                    ; $5102
    RET                                              ; $5106
    LD B,$4                                          ; $5107
    LD A,(DE)                                        ; $5109
    RLC A                                            ; $510A
    RLC A                                            ; $510C
    LD (DE),A                                        ; $510E
    AND $F                                           ; $510F
    RES $2,A                                         ; $5111
    RES $3,A                                         ; $5113
    CP $0                                            ; $5115
    JR NZ,$511C                                      ; $5117
    XOR A                                            ; $5119
    JR $5138                                         ; $511A
    CP $1                                            ; $511C
    JR NZ,$512D                                      ; $511E
    LD A,($7D29)                                     ; $5120
    BIT $6,A                                         ; $5123
    LD A,$8                                          ; $5125
    JR Z,$5138                                       ; $5127
    LD A,$80                                         ; $5129
    JR $5138                                         ; $512B
    LD A,($7D29)                                     ; $512D
    BIT $6,A                                         ; $5130
    LD A,$9                                          ; $5132
    JR Z,$5138                                       ; $5134
    LD A,$83                                         ; $5136
    PUSH AF                                          ; $5138
    LD A,($7D29)                                     ; $5139
    BIT $6,A                                         ; $513C
    LD A,(HL)                                        ; $513E
    JR NZ,$5145                                      ; $513F
    CP $80                                           ; $5141
    JR Z,$514C                                       ; $5143
    CP $88                                           ; $5145
    JR Z,$514C                                       ; $5147
    POP AF                                           ; $5149
    PUSH AF                                          ; $514A
    LD (HL),A                                        ; $514B
    POP AF                                           ; $514C
    INC HL                                           ; $514D
    DJNZ $5109                                       ; $514E
    INC DE                                           ; $5150
    RET                                              ; $5151
    db $00,$00,$00,$00,$00  ; $5152
    XOR A                                            ; $5157
    LD ($5156),A                                     ; $5158

DESENHAR_TESOURO:
    LD HL,(LINHA_DADOS_TELAS)                        ; $515B
    INC HL                                           ; $515E
    INC HL                                           ; $515F
    INC HL                                           ; $5160
    LD A,(HL)                                        ; $5161
    BIT $4,A                                         ; $5162
    RET NZ                                           ; $5164
    AND $F                                           ; $5165
    RES $3,A                                         ; $5167
    CP $0                                            ; $5169
    RET Z                                            ; $516B
    LD ($5156),A                                     ; $516C
    LD DE,GRAFICOS_TESOUROS                          ; $516F
    DEC A                                            ; $5172
    JR Z,$517E                                       ; $5173
    LD B,$C                                          ; $5175
    INC DE                                           ; $5177
    DJNZ $5177                                       ; $5178
    JR $5172                                         ; $517A
    db $00,$00  ; $517C
    LD ($5152),DE                                    ; $517E
    LD A,(HL)                                        ; $5182
    LD HL,(DOIS)                                     ; $5183
    LD BC,$1A7                                       ; $5186
    BIT $3,A                                         ; $5189
    JR Z,$5190                                       ; $518B
    LD BC,$2D0                                       ; $518D
    ADD HL,BC                                        ; $5190
    LD ($5154),HL                                    ; $5191
    CALL IMPRIME_CARACTERES                          ; $5194
    RET                                              ; $5197

TESTAR_E_COLETAR_TESOURO:
    LD A,($5156)                                     ; $5198
    CP $0                                            ; $519B
    RET Z                                            ; $519D
    LD B,A                                           ; $519E
    LD HL,($5154)                                    ; $519F
    LD DE,($5152)                                    ; $51A2
    CALL TESTA_TESOURO                               ; $51A6
    RET Z                                            ; $51A9
    LD A,$5                                          ; $51AA
    CALL DISPARAR_EFEITO_AY                          ; $51AC
    XOR A                                            ; $51AF
    LD ($5156),A                                     ; $51B0
    LD DE,($5152)                                    ; $51B3
    CALL APAGA_CARACTERES                            ; $51B7
    LD HL,(LINHA_DADOS_TELAS)                        ; $51BA
    INC HL                                           ; $51BD
    INC HL                                           ; $51BE
    INC HL                                           ; $51BF
    LD A,(HL)                                        ; $51C0
    SET $4,A                                         ; $51C1
    LD (HL),A                                        ; $51C3
    PUSH BC                                          ; $51C4
    CALL $4B1B                                       ; $51C5
    POP BC                                           ; $51C8
    LD HL,(D_FILE)                                   ; $51C9
    LD DE,$301                                       ; $51CC
    ADD HL,DE                                        ; $51CF
    PUSH BC                                          ; $51D0
    CALL $5827                                       ; $51D1
    POP BC                                           ; $51D4
    LD HL,(DOIS)                                     ; $51D5
    ADD HL,DE                                        ; $51D8
    CALL $5827                                       ; $51D9
    RET                                              ; $51DC
    LD HL,(DOIS)                                     ; $51DD
    JR $51E5                                         ; $51E0
    LD HL,(D_FILE)                                   ; $51E2
    LD BC,(LINHA_DADOS_TELAS)                        ; $51E5
    INC BC                                           ; $51E9
    INC BC                                           ; $51EA
    INC BC                                           ; $51EB
    INC BC                                           ; $51EC
    INC BC                                           ; $51ED
    LD DE,$18E                                       ; $51EE
    ADD HL,DE                                        ; $51F1
    LD DE,$7D2A                                      ; $51F2
    PUSH DE                                          ; $51F5
    LD A,(BC)                                        ; $51F6
    BIT $3,A                                         ; $51F7
    JR Z,$51FE                                       ; $51F9
    CALL IMPRIME_CARACTERES                          ; $51FB
    LD DE,$1A                                        ; $51FE
    ADD HL,DE                                        ; $5201
    POP DE                                           ; $5202
    PUSH DE                                          ; $5203
    LD A,(BC)                                        ; $5204
    BIT $2,A                                         ; $5205
    JR Z,$520C                                       ; $5207
    CALL IMPRIME_CARACTERES                          ; $5209
    LD DE,$10F                                       ; $520C
    ADD HL,DE                                        ; $520F
    POP DE                                           ; $5210
    PUSH DE                                          ; $5211
    LD A,(BC)                                        ; $5212
    BIT $1,A                                         ; $5213
    JR Z,$521A                                       ; $5215
    CALL IMPRIME_CARACTERES                          ; $5217
    LD DE,$1A                                        ; $521A
    ADD HL,DE                                        ; $521D
    POP DE                                           ; $521E
    LD A,(BC)                                        ; $521F
    BIT $0,A                                         ; $5220
    RET Z                                            ; $5222
    CALL IMPRIME_CARACTERES                          ; $5223
    RET                                              ; $5226

    ; Ponteiro para os caracteres do elevador.
MAL:
    dw $0000

    ; Diferente de zero quando o personagem está no elevador.
BANDEIRA_ELEVADOR:
    db $00,$94,$96,$94  ; $5229

    ; Inicializa o elevador e desenha na segunda página.
DESENHA_ELEVADOR_SEGUNDA_PAGINA:
    XOR A                                            ; $522D
    LD (BANDEIRA_ELEVADOR),A                         ; $522E
    LD HL,$522A                                      ; $5231
    LD (MAL),HL                                      ; $5234
    LD HL,(DOIS)                                     ; $5237
    JR $523F                                         ; $523A
    LD HL,(D_FILE)                                   ; $523C
    LD BC,(LINHA_DADOS_TELAS)                        ; $523F
    INC BC                                           ; $5243
    INC BC                                           ; $5244
    INC BC                                           ; $5245
    INC BC                                           ; $5246
    INC BC                                           ; $5247
    LD A,(BC)                                        ; $5248
    BIT $5,A                                         ; $5249
    RET Z                                            ; $524B
    PUSH AF                                          ; $524C
    LD DE,(MAL)                                      ; $524D
    INC DE                                           ; $5251
    LD A,(DE)                                        ; $5252
    CP $94                                           ; $5253
    JR NZ,$5259                                      ; $5255
    DEC DE                                           ; $5257
    DEC DE                                           ; $5258
    LD (MAL),DE                                      ; $5259
    LD A,(DE)                                        ; $525D
    LD B,A                                           ; $525E
    INC DE                                           ; $525F
    LD A,(DE)                                        ; $5260
    LD C,A                                           ; $5261
    POP AF                                           ; $5262
    LD DE,$1BC                                       ; $5263
    ADD HL,DE                                        ; $5266
    BIT $4,A                                         ; $5267
    LD A,(BANDEIRA_ELEVADOR)                         ; $5269
    JR NZ,$52E1                                      ; $526C
    CP $0                                            ; $526E
    JR NZ,$52AB                                      ; $5270
    INC HL                                           ; $5272
    INC HL                                           ; $5273
    INC HL                                           ; $5274
    INC HL                                           ; $5275
    LD A,(HL)                                        ; $5276
    DEC HL                                           ; $5277
    CP $88                                           ; $5278
    JR Z,$5280                                       ; $527A
    CP $80                                           ; $527C
    JR NZ,$5281                                      ; $527E
    LD (HL),A                                        ; $5280
    DEC HL                                           ; $5281
    DEC HL                                           ; $5282
    DEC HL                                           ; $5283
    DEC HL                                           ; $5284
    DEC HL                                           ; $5285
    LD A,(HL)                                        ; $5286
    INC HL                                           ; $5287
    CP $88                                           ; $5288
    JR Z,$5290                                       ; $528A
    CP $80                                           ; $528C
    JR NZ,$5291                                      ; $528E
    LD (HL),A                                        ; $5290
    INC HL                                           ; $5291
    LD (HL),B                                        ; $5292
    INC HL                                           ; $5293
    LD (HL),C                                        ; $5294
    INC HL                                           ; $5295
    LD (HL),B                                        ; $5296
    INC HL                                           ; $5297
    LD A,(HL)                                        ; $5298
    CP $8A                                           ; $5299
    RET Z                                            ; $529B
    LD DE,$1F                                        ; $529C
    ADD HL,DE                                        ; $529F
    INC DE                                           ; $52A0
    INC DE                                           ; $52A1
    LD A,(HL)                                        ; $52A2
    CP $8A                                           ; $52A3
    RET Z                                            ; $52A5
    LD (HL),$83                                      ; $52A6
    ADD HL,DE                                        ; $52A8
    JR $52A2                                         ; $52A9
    LD DE,$21                                        ; $52AB
    LD A,(HL)                                        ; $52AE
    CP C                                             ; $52AF
    JR Z,$52B5                                       ; $52B0
    ADD HL,DE                                        ; $52B2
    JR $52AE                                         ; $52B3
    DEC HL                                           ; $52B5
    LD A,(HL)                                        ; $52B6
    CP $8A                                           ; $52B7
    JR Z,$5291                                       ; $52B9
    XOR A                                            ; $52BB
    LD (HL),A                                        ; $52BC
    INC HL                                           ; $52BD
    LD (HL),A                                        ; $52BE
    INC HL                                           ; $52BF
    LD (HL),A                                        ; $52C0
    INC HL                                           ; $52C1
    LD (HL),A                                        ; $52C2
    INC HL                                           ; $52C3
    LD (HL),A                                        ; $52C4
    ADD HL,DE                                        ; $52C5
    DEC HL                                           ; $52C6
    DEC HL                                           ; $52C7
    DEC HL                                           ; $52C8
    PUSH BC                                          ; $52C9
    PUSH HL                                          ; $52CA
    PUSH DE                                          ; $52CB
    CALL $4B16                                       ; $52CC
    POP DE                                           ; $52CF
    LD A,(TWO)                                       ; $52D0
    CP B                                             ; $52D3
    JR NZ,$52DA                                      ; $52D4
    ADD HL,DE                                        ; $52D6
    LD (CARA),HL                                     ; $52D7
    CALL $4B1B                                       ; $52DA
    POP HL                                           ; $52DD
    POP BC                                           ; $52DE
    JR $5292                                         ; $52DF
    LD DE,$129                                       ; $52E1
    ADD HL,DE                                        ; $52E4
    CP $0                                            ; $52E5
    JR Z,$5292                                       ; $52E7
    LD A,$8A                                         ; $52E9
    LD (HL),A                                        ; $52EB
    INC HL                                           ; $52EC
    LD (HL),A                                        ; $52ED
    INC HL                                           ; $52EE
    LD (HL),A                                        ; $52EF
    LD DE,$FFDF                                      ; $52F0
    ADD HL,DE                                        ; $52F3
    DEC HL                                           ; $52F4
    DEC HL                                           ; $52F5
    LD A,$8                                          ; $52F6
    PUSH AF                                          ; $52F8
    LD A,(HL)                                        ; $52F9
    CP C                                             ; $52FA
    JR Z,$5305                                       ; $52FB
    ADD HL,DE                                        ; $52FD
    POP AF                                           ; $52FE
    DEC A                                            ; $52FF
    JR NZ,$52F8                                      ; $5300
    JP $597B                                         ; $5302
    POP AF                                           ; $5305
    DEC HL                                           ; $5306
    JR $52BB                                         ; $5307
    db $00,$00,$00  ; $5309
    LD HL,(DOIS)                                     ; $530C
    JR $5314                                         ; $530F
    LD HL,(D_FILE)                                   ; $5311
    LD DE,(LINHA_DADOS_TELAS)                        ; $5314
    INC DE                                           ; $5318
    INC DE                                           ; $5319
    INC DE                                           ; $531A
    INC DE                                           ; $531B
    INC DE                                           ; $531C
    INC DE                                           ; $531D
    INC DE                                           ; $531E
    LD A,(DE)                                        ; $531F
    AND $F                                           ; $5320
    RES $2,A                                         ; $5322
    RES $3,A                                         ; $5324
    CP $0                                            ; $5326
    JR Z,$5359                                       ; $5328
    LD BC,$1F6                                       ; $532A
    ADD HL,BC                                        ; $532D
    CP $3                                            ; $532E
    JR NZ,$5337                                      ; $5330
    LD BC,$308                                       ; $5332
    JR $5348                                         ; $5335
    CP $2                                            ; $5337
    JR NZ,$5343                                      ; $5339
    INC HL                                           ; $533B
    INC HL                                           ; $533C
    INC HL                                           ; $533D
    LD BC,$209                                       ; $533E
    JR $5348                                         ; $5341
    LD BC,$8                                         ; $5343
    ADD HL,BC                                        ; $5346
    INC B                                            ; $5347
    LD DE,($5309)                                    ; $5348
    CALL IMPRIME_CARACTERES                          ; $534C
    PUSH BC                                          ; $534F
    LD B,$0                                          ; $5350
    ADD HL,BC                                        ; $5352
    POP BC                                           ; $5353
    DJNZ $5348                                       ; $5354
    NOP                                              ; $5356
    NOP                                              ; $5357
    NOP                                              ; $5358
    LD A,($530B)                                     ; $5359
    DEC A                                            ; $535C
    JR NZ,$5373                                      ; $535D
    LD HL,($5309)                                    ; $535F
    LD BC,$16                                        ; $5362
    ADD HL,BC                                        ; $5365
    LD A,(HL)                                        ; $5366
    CP $C9                                           ; $5367
    JR NZ,$536E                                      ; $5369
    LD HL,$7D4C                                      ; $536B
    LD ($5309),HL                                    ; $536E
    LD A,$11                                         ; $5371
    LD ($530B),A                                     ; $5373
    RET                                              ; $5376
    db $00,$00  ; $5377
    LD HL,(DOIS)                                     ; $5379
    JR $5381                                         ; $537C
    LD HL,(D_FILE)                                   ; $537E
    LD DE,(LINHA_DADOS_TELAS)                        ; $5381
    INC DE                                           ; $5385
    INC DE                                           ; $5386
    INC DE                                           ; $5387
    INC DE                                           ; $5388
    INC DE                                           ; $5389
    INC DE                                           ; $538A
    LD A,(DE)                                        ; $538B
    RES $7,A                                         ; $538C
    CP $0                                            ; $538E
    RET NZ                                           ; $5390
    NOP                                              ; $5391
    LD BC,$1AD                                       ; $5392
    ADD HL,BC                                        ; $5395
    LD A,(DE)                                        ; $5396
    BIT $7,A                                         ; $5397
    LD A,$88                                         ; $5399
    JR Z,$539F                                       ; $539B
    LD A,$80                                         ; $539D
    INC B                                            ; $539F
    LD DE,(MEDIDAS_BURACO_MOVEL)                     ; $53A0
    PUSH DE                                          ; $53A4
    INC HL                                           ; $53A5
    LD (HL),A                                        ; $53A6
    DEC D                                            ; $53A7
    JR NZ,$53A5                                      ; $53A8
    POP DE                                           ; $53AA
    INC HL                                           ; $53AB
    DEC E                                            ; $53AC
    JR Z,$53B3                                       ; $53AD
    LD (HL),$0                                       ; $53AF
    JR $53AB                                         ; $53B1
    LD (HL),A                                        ; $53B3
    INC HL                                           ; $53B4
    DEC D                                            ; $53B5
    JR NZ,$53B3                                      ; $53B6
    DJNZ $53A0                                       ; $53B8
    CALL $4B1B                                       ; $53BA
    LD A,($5378)                                     ; $53BD
    DEC A                                            ; $53C0
    LD ($5378),A                                     ; $53C1
    RET NZ                                           ; $53C4
    INC A                                            ; $53C5
    LD ($5378),A                                     ; $53C6
    LD DE,(MEDIDAS_BURACO_MOVEL)                     ; $53C9
    LD A,($5377)                                     ; $53CD
    CP $0                                            ; $53D0
    JR NZ,$53F4                                      ; $53D2
    LD A,D                                           ; $53D4
    CP $10                                           ; $53D5
    JR NZ,$53DE                                      ; $53D7
    LD A,$A                                          ; $53D9
    CALL DISPARAR_EFEITO_AY                          ; $53DB
    INC E                                            ; $53DE
    INC E                                            ; $53DF
    INC E                                            ; $53E0
    INC E                                            ; $53E1
    DEC D                                            ; $53E2
    DEC D                                            ; $53E3
    LD A,D                                           ; $53E4
    CP $E                                            ; $53E5
    JR Z,$540D                                       ; $53E7
    CP $5                                            ; $53E9
    JR NZ,$5414                                      ; $53EB
    LD A,$F                                          ; $53ED
    LD ($5378),A                                     ; $53EF
    JR $5411                                         ; $53F2
    LD A,D                                           ; $53F4
    CP $5                                            ; $53F5
    JR NZ,$53FE                                      ; $53F7
    LD A,$B                                          ; $53F9
    CALL DISPARAR_EFEITO_AY                          ; $53FB
    INC D                                            ; $53FE
    INC D                                            ; $53FF
    DEC E                                            ; $5400
    DEC E                                            ; $5401
    DEC E                                            ; $5402
    DEC E                                            ; $5403
    LD A,D                                           ; $5404
    CP $11                                           ; $5405
    JR Z,$5419                                       ; $5407
    CP $12                                           ; $5409
    JR NZ,$5414                                      ; $540B
    LD DE,$F03                                       ; $540D
    XOR A                                            ; $5410
    LD ($5377),A                                     ; $5411
    LD (MEDIDAS_BURACO_MOVEL),DE                     ; $5414
    RET                                              ; $5418
    LD DE,$1001                                      ; $5419
    LD A,$12                                         ; $541C
    LD ($5378),A                                     ; $541E
    JR $5410                                         ; $5421
    db $00  ; $5423
    LD HL,(D_FILE)                                   ; $5424
    LD BC,$1AE                                       ; $5427
    ADD HL,BC                                        ; $542A
    LD BC,(LINHA_DADOS_TELAS)                        ; $542B
    INC BC                                           ; $542F
    INC BC                                           ; $5430
    INC BC                                           ; $5431
    PUSH BC                                          ; $5432
    INC BC                                           ; $5433
    INC BC                                           ; $5434
    INC BC                                           ; $5435
    LD A,(BC)                                        ; $5436
    LD E,$88                                         ; $5437
    BIT $7,A                                         ; $5439
    JR Z,$543F                                       ; $543B
    LD E,$80                                         ; $543D
    DEC BC                                           ; $543F
    LD A,(BC)                                        ; $5440
    BIT $7,A                                         ; $5441
    JR Z,$5460                                       ; $5443
    LD D,$2                                          ; $5445
    LD B,$1F                                         ; $5447
    LD C,(HL)                                        ; $5449
    INC HL                                           ; $544A
    LD A,(HL)                                        ; $544B
    CP E                                             ; $544C
    JR Z,$5453                                       ; $544D
    CP $0                                            ; $544F
    JR NZ,$5456                                      ; $5451
    DEC HL                                           ; $5453
    LD (HL),A                                        ; $5454
    INC HL                                           ; $5455
    DJNZ $544A                                       ; $5456
    LD (HL),C                                        ; $5458
    INC HL                                           ; $5459
    INC HL                                           ; $545A
    DEC D                                            ; $545B
    JR NZ,$5447                                      ; $545C
    POP BC                                           ; $545E
    RET                                              ; $545F
    BIT $6,A                                         ; $5460
    POP BC                                           ; $5462
    RET Z                                            ; $5463
    PUSH BC                                          ; $5464
    LD BC,$1F                                        ; $5465
    ADD HL,BC                                        ; $5468
    LD D,$2                                          ; $5469
    LD B,$1F                                         ; $546B
    LD C,(HL)                                        ; $546D
    DEC HL                                           ; $546E
    LD A,(HL)                                        ; $546F
    CP E                                             ; $5470
    JR Z,$5477                                       ; $5471
    CP $0                                            ; $5473
    JR NZ,$547A                                      ; $5475
    INC HL                                           ; $5477
    LD (HL),A                                        ; $5478
    DEC HL                                           ; $5479
    DJNZ $546E                                       ; $547A
    LD (HL),C                                        ; $547C
    LD BC,$40                                        ; $547D
    ADD HL,BC                                        ; $5480
    DEC D                                            ; $5481
    JR NZ,$546B                                      ; $5482
    POP BC                                           ; $5484
    RET                                              ; $5485
    LD A,$C4                                         ; $5486
    JR $548F                                         ; $5488
    CALL $5923                                       ; $548A
    LD A,$CC                                         ; $548D
    LD ($47E3),A                                     ; $548F
    RET                                              ; $5492
    db $00,$00,$00  ; $5493
    LD HL,(LINHA_DADOS_TELAS)                        ; $5496
    LD BC,$7                                         ; $5499
    ADD HL,BC                                        ; $549C
    LD A,(HL)                                        ; $549D
    BIT $3,A                                         ; $549E
    RET Z                                            ; $54A0
    DEC HL                                           ; $54A1
    DEC HL                                           ; $54A2
    DEC HL                                           ; $54A3
    DEC HL                                           ; $54A4
    LD A,(HL)                                        ; $54A5
    LD HL,(DOIS)                                     ; $54A6
    LD BC,$28B                                       ; $54A9
    BIT $5,A                                         ; $54AC
    JR Z,$54B3                                       ; $54AE
    LD BC,$2CD                                       ; $54B0
    ADD HL,BC                                        ; $54B3
    LD DE,$7D79                                      ; $54B4  Carapeba de 9 × 4 caracteres para o lago cinza.
    BIT $6,A                                         ; $54B7
    JR Z,$54BE                                       ; $54B9
    LD DE,$7D9F                                      ; $54BB  Variante para o lago preto.
    CALL IMPRIME_CARACTERES                          ; $54BE
    RET                                              ; $54C1
    LD HL,(LINHA_DADOS_TELAS)                        ; $54C2
    LD BC,$7                                         ; $54C5
    ADD HL,BC                                        ; $54C8
    LD A,(HL)                                        ; $54C9
    BIT $3,A                                         ; $54CA
    RET Z                                            ; $54CC
    DEC HL                                           ; $54CD
    DEC HL                                           ; $54CE
    DEC HL                                           ; $54CF
    DEC HL                                           ; $54D0
    LD A,(HL)                                        ; $54D1
    LD HL,(D_FILE)                                   ; $54D2
    LD BC,$211                                       ; $54D5
    BIT $5,A                                         ; $54D8
    JR Z,$54DF                                       ; $54DA
    LD BC,$253                                       ; $54DC
    ADD HL,BC                                        ; $54DF
    LD D,$4                                          ; $54E0
    CALL $54E6                                       ; $54E2
    RET                                              ; $54E5
    LD B,$1F                                         ; $54E6
    LD A,(HL)                                        ; $54E8
    INC HL                                           ; $54E9
    LD C,(HL)                                        ; $54EA
    DEC HL                                           ; $54EB
    LD (HL),C                                        ; $54EC
    INC HL                                           ; $54ED
    DJNZ $54E9                                       ; $54EE
    LD (HL),A                                        ; $54F0
    DEC D                                            ; $54F1
    RET Z                                            ; $54F2
    INC HL                                           ; $54F3
    INC HL                                           ; $54F4
    JR $54E6                                         ; $54F5
    LD BC,$1F                                        ; $54F7
    ADD HL,BC                                        ; $54FA
    LD B,$1F                                         ; $54FB
    LD A,(HL)                                        ; $54FD
    DEC HL                                           ; $54FE
    LD C,(HL)                                        ; $54FF
    INC HL                                           ; $5500
    LD (HL),C                                        ; $5501
    DEC HL                                           ; $5502
    DJNZ $54FE                                       ; $5503
    LD (HL),A                                        ; $5505
    DEC D                                            ; $5506
    RET Z                                            ; $5507
    LD C,$21                                         ; $5508
    ADD HL,BC                                        ; $550A
    JR $54F7                                         ; $550B
    LD HL,(LINHA_DADOS_TELAS)                        ; $550D
    INC HL                                           ; $5510
    INC HL                                           ; $5511
    INC HL                                           ; $5512
    INC HL                                           ; $5513
    LD A,(HL)                                        ; $5514
    BIT $7,A                                         ; $5515
    RET Z                                            ; $5517
    LD HL,(D_FILE)                                   ; $5518
    INC HL                                           ; $551B
    LD D,$5                                          ; $551C
    BIT $6,A                                         ; $551E
    JR Z,$5526                                       ; $5520
    CALL $54F7                                       ; $5522
    RET                                              ; $5525
    CALL $54E6                                       ; $5526
    RET                                              ; $5529
    LD HL,(LINHA_DADOS_TELAS)                        ; $552A
    INC HL                                           ; $552D
    INC HL                                           ; $552E
    INC HL                                           ; $552F
    INC HL                                           ; $5530
    LD A,(HL)                                        ; $5531
    BIT $6,A                                         ; $5532
    JR NZ,$5539                                      ; $5534
    BIT $7,A                                         ; $5536
    RET Z                                            ; $5538
    PUSH AF                                          ; $5539
    RES $5,A                                         ; $553A
    RES $6,A                                         ; $553C
    RES $7,A                                         ; $553E
    INC A                                            ; $5540
    LD HL,PADROES_DE_NUVENS                          ; $5541
    LD DE,$28                                        ; $5544
    LD C,E                                           ; $5547
    DEC A                                            ; $5548
    JR Z,$554E                                       ; $5549
    ADD HL,DE                                        ; $554B
    JR $5548                                         ; $554C
    EX DE,HL                                         ; $554E
    LD HL,(DOIS)                                     ; $554F
    INC HL                                           ; $5552
    LD B,$4                                          ; $5553
    LD A,(DE)                                        ; $5555
    RLC A                                            ; $5556
    RLC A                                            ; $5558
    LD (DE),A                                        ; $555A
    AND $F                                           ; $555B
    RES $2,A                                         ; $555D
    RES $3,A                                         ; $555F
    CP $0                                            ; $5561
    JR NZ,$5568                                      ; $5563
    XOR A                                            ; $5565
    JR $5592                                         ; $5566
    CP $1                                            ; $5568
    JR NZ,$5578                                      ; $556A
    POP AF                                           ; $556C
    PUSH AF                                          ; $556D
    BIT $5,A                                         ; $556E
    LD A,$8                                          ; $5570
    JR Z,$5592                                       ; $5572
    LD A,$80                                         ; $5574
    JR $5592                                         ; $5576
    CP $2                                            ; $5578
    JR NZ,$5588                                      ; $557A
    POP AF                                           ; $557C
    PUSH AF                                          ; $557D
    BIT $5,A                                         ; $557E
    LD A,$A                                          ; $5580
    JR Z,$5592                                       ; $5582
    LD A,$3                                          ; $5584
    JR $5592                                         ; $5586
    POP AF                                           ; $5588
    PUSH AF                                          ; $5589
    BIT $5,A                                         ; $558A
    LD A,$9                                          ; $558C
    JR Z,$5592                                       ; $558E
    LD A,$83                                         ; $5590
    LD (HL),A                                        ; $5592
    INC HL                                           ; $5593
    DJNZ $5555                                       ; $5594
    INC DE                                           ; $5596
    LD A,(HL)                                        ; $5597
    CP $76                                           ; $5598
    JR NZ,$559D                                      ; $559A
    INC HL                                           ; $559C
    DEC C                                            ; $559D
    JR NZ,$5553                                      ; $559E
    POP AF                                           ; $55A0
    RET                                              ; $55A1
    db $00,$00,$00  ; $55A2

    ; Consulta o byte 8 do registro de tela.
PAREDES_PISCANTES:
    LD HL,$7DC5                                      ; $55A5
    LD ($55A2),HL                                    ; $55A8
    LD A,$E                                          ; $55AB
    LD ($55A4),A                                     ; $55AD
    LD HL,(DOIS)                                     ; $55B0
    JR $55B8                                         ; $55B3
    LD HL,(D_FILE)                                   ; $55B5
    LD DE,(LINHA_DADOS_TELAS)                        ; $55B8
    INC DE                                           ; $55BC
    INC DE                                           ; $55BD
    INC DE                                           ; $55BE
    INC DE                                           ; $55BF
    INC DE                                           ; $55C0
    INC DE                                           ; $55C1
    INC DE                                           ; $55C2
    LD A,(DE)                                        ; $55C3
    BIT $6,A                                         ; $55C4
    RET Z                                            ; $55C6
    LD DE,$193                                       ; $55C7
    LD B,$3                                          ; $55CA
    BIT $4,A                                         ; $55CC
    JR NZ,$55D4                                      ; $55CE
    LD DE,$197                                       ; $55D0
    DEC B                                            ; $55D3
    ADD HL,DE                                        ; $55D4
    BIT $5,A                                         ; $55D5
    JR Z,$55DD                                       ; $55D7
    LD DE,$129                                       ; $55D9
    ADD HL,DE                                        ; $55DC
    PUSH BC                                          ; $55DD
    PUSH HL                                          ; $55DE
    LD B,$3                                          ; $55DF
    LD DE,($55A2)                                    ; $55E1
    CALL IMPRIME_CARACTERES                          ; $55E5
    LD DE,$FFBE                                      ; $55E8
    ADD HL,DE                                        ; $55EB
    DJNZ $55E1                                       ; $55EC
    POP HL                                           ; $55EE
    LD C,$8                                          ; $55EF
    ADD HL,BC                                        ; $55F1
    POP BC                                           ; $55F2
    DJNZ $55DD                                       ; $55F3
    LD HL,($55A2)                                    ; $55F5
    LD C,$8                                          ; $55F8
    ADD HL,BC                                        ; $55FA
    LD A,(HL)                                        ; $55FB
    CP $C9                                           ; $55FC
    JR Z,$560F                                       ; $55FE
    CP $C8                                           ; $5600
    JR NZ,$5607                                      ; $5602
    LD HL,$7DC5                                      ; $5604
    LD ($55A2),HL                                    ; $5607
    LD A,$C                                          ; $560A
    CALL DISPARAR_EFEITO_AY                          ; $560C
    LD A,($55A4)                                     ; $560F
    DEC A                                            ; $5612
    LD ($55A4),A                                     ; $5613
    RET NZ                                           ; $5616
    LD A,$F                                          ; $5617
    LD ($55A4),A                                     ; $5619
    LD A,(HL)                                        ; $561C
    CP $C9                                           ; $561D
    JR Z,$5604                                       ; $561F
    LD HL,$7DD6                                      ; $5621
    JR $5607                                         ; $5624

    ; Ponteiro para o movimento das paredes 1, 3 e 5.
FIRST_ESMAGADORAS:
    dw $0000

    ; Ponteiro para o movimento das paredes 2 e 4.
SECOND_ESMAGADORAS:
    dw $0000

    ; Consulta o byte 5 do registro de tela.
PAREDES_ESMAGADORAS:
    LD HL,(LINHA_DADOS_TELAS)                        ; $562A
    INC HL                                           ; $562D
    INC HL                                           ; $562E
    INC HL                                           ; $562F
    INC HL                                           ; $5630
    LD A,(HL)                                        ; $5631
    BIT $7,A                                         ; $5632
    RET NZ                                           ; $5634
    BIT $6,A                                         ; $5635
    RET NZ                                           ; $5637
    RES $5,A                                         ; $5638
    LD B,$2                                          ; $563A
    CP $4                                            ; $563C
    JR Z,$5645                                       ; $563E
    CP $5                                            ; $5640
    RET NZ                                           ; $5642
    LD B,$B                                          ; $5643
    LD C,$8                                          ; $5645
    BIT $5,(HL)                                      ; $5647
    JR Z,$564D                                       ; $5649
    LD C,$80                                         ; $564B
    LD HL,$7DEA                                      ; $564D
    LD (FIRST_ESMAGADORAS),HL                        ; $5650
    LD HL,$7DDF                                      ; $5653
    LD (SECOND_ESMAGADORAS),HL                       ; $5656
    LD HL,(DOIS)                                     ; $5659
    PUSH HL                                          ; $565C
    LD D,$20                                         ; $565D
    INC HL                                           ; $565F
    LD (HL),C                                        ; $5660
    DEC D                                            ; $5661
    JR NZ,$565F                                      ; $5662
    INC HL                                           ; $5664
    DJNZ $565D                                       ; $5665
    POP HL                                           ; $5667
    JR $566D                                         ; $5668
    LD HL,(D_FILE)                                   ; $566A
    LD DE,(LINHA_DADOS_TELAS)                        ; $566D
    INC DE                                           ; $5671
    INC DE                                           ; $5672
    INC DE                                           ; $5673
    INC DE                                           ; $5674
    LD A,(DE)                                        ; $5675
    BIT $7,A                                         ; $5676
    RET NZ                                           ; $5678
    BIT $6,A                                         ; $5679
    RET NZ                                           ; $567B
    RES $5,A                                         ; $567C
    LD BC,$49                                        ; $567E
    CP $4                                            ; $5681
    JR Z,$568B                                       ; $5683
    LD BC,$172                                       ; $5685
    CP $5                                            ; $5688
    RET NZ                                           ; $568A
    ADD HL,BC                                        ; $568B
    LD A,(DE)                                        ; $568C
    LD C,$8                                          ; $568D
    BIT $5,A                                         ; $568F
    JR Z,$5695                                       ; $5691
    LD C,$80                                         ; $5693
    LD DE,(FIRST_ESMAGADORAS)                        ; $5695
    LD B,$3                                          ; $5699
    PUSH HL                                          ; $569B
    CALL $56B6                                       ; $569C
    LD (FIRST_ESMAGADORAS),DE                        ; $569F
    POP HL                                           ; $56A3
    INC HL                                           ; $56A4
    INC HL                                           ; $56A5
    INC HL                                           ; $56A6
    INC HL                                           ; $56A7
    LD DE,(SECOND_ESMAGADORAS)                       ; $56A8
    LD B,$2                                          ; $56AC
    CALL $56B6                                       ; $56AE
    LD (SECOND_ESMAGADORAS),DE                       ; $56B1
    RET                                              ; $56B5
    PUSH DE                                          ; $56B6
    PUSH HL                                          ; $56B7
    LD A,(DE)                                        ; $56B8
    DEC A                                            ; $56B9
    JR Z,$56C4                                       ; $56BA
    PUSH BC                                          ; $56BC
    LD BC,$21                                        ; $56BD
    ADD HL,BC                                        ; $56C0
    POP BC                                           ; $56C1
    JR $56B9                                         ; $56C2
    LD A,(DE)                                        ; $56C4
    CP $C                                            ; $56C5
    LD A,(HL)                                        ; $56C7
    JR Z,$56CB                                       ; $56C8
    XOR A                                            ; $56CA
    LD (HL),A                                        ; $56CB
    INC HL                                           ; $56CC
    LD (HL),A                                        ; $56CD
    INC HL                                           ; $56CE
    LD (HL),A                                        ; $56CF
    INC HL                                           ; $56D0
    LD (HL),A                                        ; $56D1
    LD DE,$FFDC                                      ; $56D2
    ADD HL,DE                                        ; $56D5
    LD A,(HL)                                        ; $56D6
    CP C                                             ; $56D7
    LD A,C                                           ; $56D8
    JR NZ,$56CB                                      ; $56D9
    POP HL                                           ; $56DB
    LD DE,$8                                         ; $56DC
    ADD HL,DE                                        ; $56DF
    POP DE                                           ; $56E0
    DJNZ $56B6                                       ; $56E1
    INC DE                                           ; $56E3
    LD A,(DE)                                        ; $56E4
    CP $C9                                           ; $56E5
    RET NZ                                           ; $56E7
    LD DE,$7DDF                                      ; $56E8
    RET                                              ; $56EB
    db $00,$00  ; $56EC

    ; Inicializa os contadores do buraco piscante.
BURACO_PISCANTE:
    LD HL,$803                                       ; $56EE
    LD ($56EC),HL                                    ; $56F1
    LD HL,(DOIS)                                     ; $56F4
    JR $56FC                                         ; $56F7
    LD HL,(D_FILE)                                   ; $56F9
    LD DE,(LINHA_DADOS_TELAS)                        ; $56FC
    INC DE                                           ; $5700
    INC DE                                           ; $5701
    INC DE                                           ; $5702
    INC DE                                           ; $5703
    INC DE                                           ; $5704
    INC DE                                           ; $5705
    INC DE                                           ; $5706
    LD A,(DE)                                        ; $5707
    BIT $7,A                                         ; $5708
    RET Z                                            ; $570A
    LD BC,$1B3                                       ; $570B
    ADD HL,BC                                        ; $570E
    DEC DE                                           ; $570F
    LD A,(DE)                                        ; $5710
    LD C,$88                                         ; $5711
    BIT $7,A                                         ; $5713
    JR NZ,$5719                                      ; $5715
    LD C,$80                                         ; $5717
    LD B,$16                                         ; $5719
    LD A,($56ED)                                     ; $571B
    DEC A                                            ; $571E
    JR Z,$5726                                       ; $571F
    LD ($56ED),A                                     ; $5721
    JR $5739                                         ; $5724
    LD A,($56EC)                                     ; $5726
    DEC A                                            ; $5729
    JR NZ,$5734                                      ; $572A
    LD HL,$703                                       ; $572C
    LD ($56EC),HL                                    ; $572F
    JR $5739                                         ; $5732
    LD C,$0                                          ; $5734
    LD ($56EC),A                                     ; $5736
    LD (HL),C                                        ; $5739
    INC HL                                           ; $573A
    DJNZ $5739                                       ; $573B
    RET                                              ; $573D

    ; Desenha a tela final quando o byte 5 sinaliza o caso 07.
DESENHA_CAVEIRA:
    LD HL,(LINHA_DADOS_TELAS)                        ; $573E
    INC HL                                           ; $5741
    INC HL                                           ; $5742
    INC HL                                           ; $5743
    INC HL                                           ; $5744
    LD A,(HL)                                        ; $5745
    BIT $7,A                                         ; $5746
    RET NZ                                           ; $5748
    BIT $6,A                                         ; $5749
    RET NZ                                           ; $574B
    RES $5,A                                         ; $574C
    CP $7                                            ; $574E
    RET NZ                                           ; $5750
    LD HL,(DOIS)                                     ; $5751
    LD BC,$109                                       ; $5754
    ADD HL,BC                                        ; $5757
    LD DE,$7DF6                                      ; $5758
    CALL IMPRIME_CARACTERES                          ; $575B
    LD BC,$22                                        ; $575E
    ADD HL,BC                                        ; $5761
    LD (CARA),HL                                     ; $5762
    LD C,$13                                         ; $5765
    ADD HL,BC                                        ; $5767
    LD (HL),$3                                       ; $5768
    INC HL                                           ; $576A
    LD (HL),$1                                       ; $576B
    LD C,$15                                         ; $576D
    ADD HL,BC                                        ; $576F
    CALL IMPRIME_CARACTERES                          ; $5770
    LD C,$4A                                         ; $5773
    ADD HL,BC                                        ; $5775
    LD (HL),$87                                      ; $5776
    LD C,$22                                         ; $5778
    ADD HL,BC                                        ; $577A
    CALL IMPRIME_CARACTERES                          ; $577B
    LD C,$1B                                         ; $577E
    ADD HL,BC                                        ; $5780
    CALL IMPRIME_CARACTERES                          ; $5781
    XOR A                                            ; $5784
    LD (ONE),A                                       ; $5785
    LD (TWO),A                                       ; $5788
    LD (PRINT),A                                     ; $578B
    INC A                                            ; $578E
    LD (BANDEIRA_PULO),A                             ; $578F

MUSICA_DA_TELA_FINAL:
    CALL SELECIONAR_MUSICA_PT3                       ; $5792
    RET                                              ; $5795
    LD HL,(LINHA_DADOS_TELAS)                        ; $5796
    INC HL                                           ; $5799
    INC HL                                           ; $579A
    INC HL                                           ; $579B
    INC HL                                           ; $579C
    LD A,(HL)                                        ; $579D
    BIT $7,A                                         ; $579E
    RET NZ                                           ; $57A0
    BIT $6,A                                         ; $57A1
    RET NZ                                           ; $57A3
    RES $5,A                                         ; $57A4
    CP $7                                            ; $57A6
    RET NZ                                           ; $57A8
    CALL $50C0                                       ; $57A9
    LD A,$A                                          ; $57AC
    CALL $5923                                       ; $57AE
    CALL TESTAR_TECLA_DURANTE_APRESENTACAO           ; $57B1
    JR NZ,$57BD                                      ; $57B4
    LD HL,ESTADO_PT3                                 ; $57B6
    BIT $7,(HL)                                      ; $57B9
    JR Z,$57A9                                       ; $57BB
    CALL $4468                                       ; $57BD
    CALL $4468                                       ; $57C0
    LD HL,(D_FILE)                                   ; $57C3
    LD BC,$317                                       ; $57C6
    ADD HL,BC                                        ; $57C9
    LD (HL),$A5                                      ; $57CA
    LD HL,(DOIS)                                     ; $57CC
    ADD HL,BC                                        ; $57CF
    LD (HL),$A5                                      ; $57D0
    NOP                                              ; $57D2
    NOP                                              ; $57D3
    NOP                                              ; $57D4
    CALL $5486                                       ; $57D5
    POP HL                                           ; $57D8
    JP INICIO_JOGO_REAL                              ; $57D9
    db $00  ; $57DC

    ; Consulta o byte 7 e seleciona uma máscara de quatro bytes.
DESENHA_CHAO:
    LD HL,(LINHA_DADOS_TELAS)                        ; $57DD
    INC HL                                           ; $57E0
    INC HL                                           ; $57E1
    INC HL                                           ; $57E2
    INC HL                                           ; $57E3
    INC HL                                           ; $57E4
    INC HL                                           ; $57E5
    LD A,(HL)                                        ; $57E6
    RES $7,A                                         ; $57E7
    CP $0                                            ; $57E9
    RET Z                                            ; $57EB
    LD BC,FORMAS_CHAO                                ; $57EC
    DEC A                                            ; $57EF
    JR Z,$57F8                                       ; $57F0
    INC BC                                           ; $57F2
    INC BC                                           ; $57F3
    INC BC                                           ; $57F4
    INC BC                                           ; $57F5
    JR $57EF                                         ; $57F6
    LD A,(HL)                                        ; $57F8
    LD HL,(DOIS)                                     ; $57F9
    LD DE,$1AE                                       ; $57FC
    ADD HL,DE                                        ; $57FF
    LD D,$88                                         ; $5800
    BIT $7,A                                         ; $5802
    JR Z,$5808                                       ; $5804
    LD D,$80                                         ; $5806
    LD E,$2                                          ; $5808
    PUSH DE                                          ; $580A
    PUSH BC                                          ; $580B
    LD A,(BC)                                        ; $580C
    LD E,$8                                          ; $580D
    BIT $7,A                                         ; $580F
    JR Z,$5814                                       ; $5811
    LD (HL),D                                        ; $5813
    INC HL                                           ; $5814
    RLC A                                            ; $5815
    DEC E                                            ; $5817
    JR NZ,$580F                                      ; $5818
    INC BC                                           ; $581A
    LD A,(HL)                                        ; $581B
    CP $76                                           ; $581C
    JR NZ,$580C                                      ; $581E
    INC HL                                           ; $5820
    POP BC                                           ; $5821
    POP DE                                           ; $5822
    DEC E                                            ; $5823
    JR NZ,$580A                                      ; $5824
    RET                                              ; $5826
    LD A,(THREE)                                     ; $5827
    CP $0                                            ; $582A
    RET NZ                                           ; $582C
    PUSH HL                                          ; $582D
    LD A,(HL)                                        ; $582E
    INC A                                            ; $582F
    CP $A6                                           ; $5830
    JR NZ,$5839                                      ; $5832
    LD (HL),$9C                                      ; $5834
    DEC HL                                           ; $5836
    JR $582E                                         ; $5837
    LD (HL),A                                        ; $5839
    POP HL                                           ; $583A
    DJNZ $582D                                       ; $583B
    RET                                              ; $583D
    LD A,(THREE)                                     ; $583E
    CP $0                                            ; $5841
    RET NZ                                           ; $5843
    PUSH HL                                          ; $5844
    LD A,(HL)                                        ; $5845
    DEC A                                            ; $5846
    CP $9B                                           ; $5847
    JR NZ,$585C                                      ; $5849
    LD (HL),$A5                                      ; $584B
    DEC HL                                           ; $584D
    LD A,(HL)                                        ; $584E
    CP $80                                           ; $584F
    JR NZ,$5846                                      ; $5851
    LD B,$6                                          ; $5853
    INC HL                                           ; $5855
    LD (HL),$9C                                      ; $5856
    DJNZ $5855                                       ; $5858
    POP HL                                           ; $585A
    RET                                              ; $585B
    LD (HL),A                                        ; $585C
    POP HL                                           ; $585D
    DJNZ $5844                                       ; $585E
    RET                                              ; $5860

    ; Ponteiro para os caracteres da boca da aranha.
BEM:
    dw $0000

    ; Ponteiro para os dados de movimento da aranha.
BOM:
    dw $0000

    ; Inicializa os dados das aranhas para a segunda página.
ARANHAS_SEGUNDA_PAGINA:
    LD HL,$7EF2                                      ; $5865
    LD (BEM),HL                                      ; $5868
    LD HL,$7F3E                                      ; $586B
    LD (BOM),HL                                      ; $586E
    LD HL,(DOIS)                                     ; $5871
    JR $5879                                         ; $5874
    LD HL,(D_FILE)                                   ; $5876
    LD DE,(LINHA_DADOS_TELAS)                        ; $5879
    INC DE                                           ; $587D
    INC DE                                           ; $587E
    INC DE                                           ; $587F
    INC DE                                           ; $5880
    LD A,(DE)                                        ; $5881
    BIT $7,A                                         ; $5882
    RET NZ                                           ; $5884
    BIT $6,A                                         ; $5885
    RET NZ                                           ; $5887
    BIT $4,A                                         ; $5888
    JR NZ,$5896                                      ; $588A
    BIT $3,A                                         ; $588C
    RET Z                                            ; $588E
    LD BC,$10                                        ; $588F
    ADD HL,BC                                        ; $5892
    INC B                                            ; $5893
    JR $58AA                                         ; $5894
    BIT $3,A                                         ; $5896
    JR NZ,$58A3                                      ; $5898
    LD BC,$A                                         ; $589A
    ADD HL,BC                                        ; $589D
    LD BC,$20D                                       ; $589E
    JR $58AA                                         ; $58A1
    LD BC,$7                                         ; $58A3
    ADD HL,BC                                        ; $58A6
    LD BC,$30A                                       ; $58A7
    PUSH HL                                          ; $58AA
    PUSH AF                                          ; $58AB
    LD DE,(BOM)                                      ; $58AC
    BIT $2,A                                         ; $58B0
    LD A,(DE)                                        ; $58B2
    JR Z,$58B7                                       ; $58B3
    ADD A,$9                                         ; $58B5
    LD DE,$21                                        ; $58B7
    LD (HL),$85                                      ; $58BA
    ADD HL,DE                                        ; $58BC
    DEC A                                            ; $58BD
    JR NZ,$58BA                                      ; $58BE
    LD E,$81                                         ; $58C0
    ADD HL,DE                                        ; $58C2
    LD DE,$7F12                                      ; $58C3
    CALL IMPRIME_CARACTERES                          ; $58C6
    LD DE,$42                                        ; $58C9
    ADD HL,DE                                        ; $58CC
    LD DE,(BEM)                                      ; $58CD
    CALL IMPRIME_CARACTERES                          ; $58D1
    POP AF                                           ; $58D4
    POP HL                                           ; $58D5
    PUSH BC                                          ; $58D6
    LD B,$0                                          ; $58D7
    ADD HL,BC                                        ; $58D9
    POP BC                                           ; $58DA
    RLC A                                            ; $58DB
    DJNZ $58AA                                       ; $58DD
    INC DE                                           ; $58DF
    LD A,(DE)                                        ; $58E0
    DEC DE                                           ; $58E1
    CP $6                                            ; $58E2
    JR NZ,$58E9                                      ; $58E4
    LD DE,$7EF2                                      ; $58E6
    LD (BEM),DE                                      ; $58E9
    LD HL,(BOM)                                      ; $58ED
    INC HL                                           ; $58F0
    LD A,(HL)                                        ; $58F1
    CP $C9                                           ; $58F2
    JR NZ,$58F9                                      ; $58F4
    LD HL,$7F3E                                      ; $58F6
    LD (BOM),HL                                      ; $58F9
    RET                                              ; $58FC

IMPRIMIR_TEXTO_COM_EFEITO:
    LD A,(DE)                                        ; $58FD
    CP $FF                                           ; $58FE
    RET Z                                            ; $5900
    SUB $32                                          ; $5901
    LD (HL),A                                        ; $5903
    INC HL                                           ; $5904
    INC DE                                           ; $5905
    LD A,$8                                          ; $5906
    CALL DISPARAR_EFEITO_AY                          ; $5908
    CALL $5921                                       ; $590B
    JR IMPRIMIR_TEXTO_COM_EFEITO                     ; $590E
    LD HL,(D_FILE)                                   ; $5910
    LD A,$A                                          ; $5913
    LD ($4C00),A                                     ; $5915
    RET                                              ; $5918
    LD DE,$C                                         ; $5919
    LD B,$1                                          ; $591C
    RET                                              ; $591E
    db $00,$00  ; $591F
    LD A,$F                                          ; $5921
    PUSH HL                                          ; $5923
    LD HL,$0                                         ; $5924
    CP H                                             ; $5927
    INC HL                                           ; $5928
    JR NZ,$5927                                      ; $5929
    POP HL                                           ; $592B
    RET                                              ; $592C
    LD DE,$2F8                                       ; $592D
    ADD HL,DE                                        ; $5930
    EX DE,HL                                         ; $5931
    LD HL,(UM)                                       ; $5932
    PUSH HL                                          ; $5935
    LD BC,$2D7                                       ; $5936
    ADD HL,BC                                        ; $5939
    LD B,$20                                         ; $593A
    LD (HL),$8A                                      ; $593C
    INC HL                                           ; $593E
    DJNZ $593C                                       ; $593F
    LD B,$20                                         ; $5941
    INC HL                                           ; $5943
    LD A,(DE)                                        ; $5944
    LD (HL),A                                        ; $5945
    INC DE                                           ; $5946
    DJNZ $5943                                       ; $5947
    POP HL                                           ; $5949
    RET                                              ; $594A
    PUSH HL                                          ; $594B
    ADD HL,DE                                        ; $594C
    LD E,$42                                         ; $594D
    LD B,$3                                          ; $594F
    LD A,(HL)                                        ; $5951
    CP $8A                                           ; $5952
    JR Z,$595A                                       ; $5954
    ADD HL,DE                                        ; $5956
    DJNZ $5951                                       ; $5957
    CP E                                             ; $5959
    POP HL                                           ; $595A
    RET                                              ; $595B
    LD A,$C8                                         ; $595C
    LD ($4B5F),A                                     ; $595E
    LD BC,$62                                        ; $5961
    RET                                              ; $5964
    JR Z,$596B                                       ; $5965
    DEC C                                            ; $5967
    DEC C                                            ; $5968
    DEC HL                                           ; $5969
    DEC HL                                           ; $596A
    LD A,C                                           ; $596B
    LD (CONTADOR_CORDA),A                            ; $596C
    LD (CORDA),HL                                    ; $596F
    RET                                              ; $5972
    LD A,C                                           ; $5973
    CP $EF                                           ; $5974
    RET NZ                                           ; $5976
    LD A,B                                           ; $5977
    CP $DF                                           ; $5978
    RET                                              ; $597A
    LD A,(HL)                                        ; $597B
    CP C                                             ; $597C
    JP Z,$5272                                       ; $597D
    PUSH DE                                          ; $5980
    LD DE,$108                                       ; $5981
    ADD HL,DE                                        ; $5984
    POP DE                                           ; $5985
    JP $52C9                                         ; $5986
    LD DE,(LINHA_DADOS_TELAS)                        ; $5989
    INC DE                                           ; $598D
    INC DE                                           ; $598E
    INC DE                                           ; $598F
    INC DE                                           ; $5990
    INC DE                                           ; $5991
    INC DE                                           ; $5992
    INC DE                                           ; $5993
    LD A,(DE)                                        ; $5994
    BIT $7,A                                         ; $5995
    RET                                              ; $5997
    LD (BANDEIRA_PULO),A                             ; $5998
    LD A,(PRINT)                                     ; $599B
    CP $0                                            ; $599E
    RET Z                                            ; $59A0
    XOR A                                            ; $59A1
    LD ($4C00),A                                     ; $59A2
    RET                                              ; $59A5

; Entrada por joystick ZXpand.
    ASSERT $ == $59A6

    ; Converte o joystick em combinações usadas pelo jogo e escreve LAST_K.
JOYSTICK_EMULA_TECLADO:
    CALL LER_JOYSTICK_ZXPAND                         ; $59A6
    LD BC,(LAST_K)                                   ; $59A9
    AND $F8                                          ; $59AD
    CP $F8                                           ; $59AF
    JR Z,$59ED                                       ; $59B1
    LD L,A                                           ; $59B3
    AND $40                                          ; $59B4
    JR NZ,$59BD                                      ; $59B6
    LD BC,$DFEF                                      ; $59B8
    JR $59ED                                         ; $59BB
    LD A,L                                           ; $59BD
    AND $28                                          ; $59BE
    JR NZ,$59C7                                      ; $59C0
    LD BC,$DDE7                                      ; $59C2
    JR $59ED                                         ; $59C5
    LD A,L                                           ; $59C7
    AND $20                                          ; $59C8
    JR NZ,$59D1                                      ; $59CA
    LD BC,$DFF7                                      ; $59CC
    JR $59ED                                         ; $59CF
    LD A,L                                           ; $59D1
    AND $18                                          ; $59D2
    JR NZ,$59DB                                      ; $59D4
    LD BC,$F5EF                                      ; $59D6
    JR $59ED                                         ; $59D9
    LD A,L                                           ; $59DB
    AND $10                                          ; $59DC
    JR NZ,$59E5                                      ; $59DE
    LD BC,$F7EF                                      ; $59E0
    JR $59ED                                         ; $59E3
    LD A,L                                           ; $59E5
    AND $8                                           ; $59E6
    JR NZ,$59ED                                      ; $59E8
    LD BC,$FDEF                                      ; $59EA
    LD (LAST_K),BC                                   ; $59ED
    RET                                              ; $59F1

    ; Combina leitura do joystick e do teclado para testar se há entrada.
TESTAR_ENTRADA:
    CALL LER_JOYSTICK_ZXPAND                         ; $59F2
    OR $7                                            ; $59F5
    LD HL,(LAST_K)                                   ; $59F7
    AND L                                            ; $59FA
    RET                                              ; $59FB

    ; Escreve $A0 na porta $E007 e lê o estado pela mesma porta.
LER_JOYSTICK_ZXPAND:
    PUSH BC                                          ; $59FC
    LD A,$A0                                         ; $59FD
    LD BC,$E007                                      ; $59FF
    OUT (C),A                                        ; $5A02
    EX (SP),HL                                       ; $5A04
    EX (SP),HL                                       ; $5A05
    IN A,(C)                                         ; $5A06
    POP BC                                           ; $5A08
    RET                                              ; $5A09

; Entrada do BASIC em código de máquina, RAND USR 23050.
    ASSERT $ == $5A0A

    ; Entrada de RAND USR 23050. Instala a rotina de vídeo, prepara a música e salta para $4082.
BOOTSTRAP_BASIC:
    CALL ROM_SLOW                                    ; $5A0A
    CALL INSTALAR_ROTINA_VIDEO                       ; $5A0D
    LD B,$64                                         ; $5A10
    CALL ESPERAR_B_QUADROS                           ; $5A12
    CALL SELECIONAR_MUSICA_PT3                       ; $5A15
    LD HL,$FFFF                                      ; $5A18
    LD (FRAMES),HL                                   ; $5A1B
    LD DE,$FF35                                      ; $5A1E
    LD HL,(FRAMES)                                   ; $5A21
    SBC HL,DE                                        ; $5A24
    JR NZ,$5A21                                      ; $5A26
    LD A,$E                                          ; $5A28
    LD ($4A2E),A                                     ; $5A2A
    LD ($4BE4),A                                     ; $5A2D
    JP APRESENTACAO                                  ; $5A30

TESTAR_TECLA_DURANTE_APRESENTACAO:
    LD A,(LAST_K)                                    ; $5A33
    CP $FF                                           ; $5A36
    RET                                              ; $5A38

    ; Roteia o hook de vídeo a $5AB0 e inicializa o banco de efeitos.
SELECIONAR_EFEITOS_AY:
    CALL ESPERAR_QUADRO                              ; $5A39
    CALL SILENCIAR_PT3_PRESERVANDO_IY                ; $5A3C
    LD HL,EFEITOS_AY_POR_QUADRO                      ; $5A3F
    LD (DESTINO_AUDIO_POR_QUADRO),HL                 ; $5A42
    LD HL,BANCO_EFEITOS_AY                           ; $5A45
    CALL INICIALIZAR_EFEITOS_AY                      ; $5A48
    RET                                              ; $5A4B

    ; Roteia o hook de vídeo a $5B85 e inicializa o módulo em $653B.
SELECIONAR_MUSICA_PT3:
    CALL ESPERAR_QUADRO                              ; $5A4C
    CALL SILENCIAR_PT3_PRESERVANDO_IY                ; $5A4F
    LD HL,PT3_TOCAR_QUADRO                           ; $5A52
    LD (DESTINO_AUDIO_POR_QUADRO),HL                 ; $5A55
    PUSH IY                                          ; $5A58
    LD HL,MODULO_PT3                                 ; $5A5A
    CALL PT3_INICIALIZAR                             ; $5A5D
    POP IY                                           ; $5A60
    RET                                              ; $5A62

SILENCIAR_PT3_PRESERVANDO_IY:
    PUSH IY                                          ; $5A63
    CALL PT3_SILENCIAR                               ; $5A65
    POP IY                                           ; $5A68
    RET                                              ; $5A6A

ESPERAR_B_QUADROS:
    CALL ESPERAR_QUADRO                              ; $5A6B
    DJNZ ESPERAR_B_QUADROS                           ; $5A6E
    RET                                              ; $5A70

    ; Espera o byte baixo de FRAMES mudar.
ESPERAR_QUADRO:
    LD HL,FRAMES                                     ; $5A71
    LD A,(HL)                                        ; $5A74
    CP (HL)                                          ; $5A75
    JR Z,$5A75                                       ; $5A76
    RET                                              ; $5A78
    db $00  ; $5A79

; Player de efeitos AY.
    ASSERT $ == $5A7A

    ; Três registros de estado de quatro bytes. A seleção de efeitos usa os dois primeiros.
ESTADO_EFEITOS_AY:
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $5A7A

    ; Configura estados de efeitos e limpa registradores do AY.
INICIALIZAR_EFEITOS_AY:
    INC HL                                           ; $5A86
    LD ($5B51),HL                                    ; $5A87
    LD HL,ESTADO_EFEITOS_AY                          ; $5A8A
    LD DE,$FF                                        ; $5A8D
    LD BC,$300                                       ; $5A90
    LD (HL),D                                        ; $5A93
    INC HL                                           ; $5A94
    LD (HL),D                                        ; $5A95
    INC HL                                           ; $5A96
    LD (HL),E                                        ; $5A97
    INC HL                                           ; $5A98
    LD (HL),E                                        ; $5A99
    INC HL                                           ; $5A9A
    DJNZ $5A93                                       ; $5A9B
    LD HL,$CF0F                                      ; $5A9D
    LD E,$F                                          ; $5AA0
    DEC E                                            ; $5AA2
    LD C,H                                           ; $5AA3
    OUT (C),E                                        ; $5AA4
    LD C,L                                           ; $5AA6
    OUT (C),D                                        ; $5AA7
    JR NZ,$5AA2                                      ; $5AA9
    LD ($5B34),DE                                    ; $5AAB
    RET                                              ; $5AAF

    ; Atualiza os efeitos sonoros e escreve no AY via $CF/$0F.
EFEITOS_AY_POR_QUADRO:
    LD BC,$300                                       ; $5AB0
    LD IY,ESTADO_EFEITOS_AY                          ; $5AB3
    PUSH BC                                          ; $5AB7
    LD A,$B                                          ; $5AB8
    LD H,(IY+$1)                                     ; $5ABA
    CP H                                             ; $5ABD
    JR NC,$5B28                                      ; $5ABE
    LD L,(IY+$0)                                     ; $5AC0
    LD E,(HL)                                        ; $5AC3
    INC HL                                           ; $5AC4
    SUB B                                            ; $5AC5
    LD D,B                                           ; $5AC6
    LD C,$CF                                         ; $5AC7
    OUT (C),A                                        ; $5AC9
    LD A,E                                           ; $5ACB
    AND $F                                           ; $5ACC
    LD C,$F                                          ; $5ACE
    OUT (C),A                                        ; $5AD0
    BIT $5,E                                         ; $5AD2
    JR Z,$5AEF                                       ; $5AD4
    LD A,$3                                          ; $5AD6
    SUB D                                            ; $5AD8
    ADD A,A                                          ; $5AD9
    LD C,$CF                                         ; $5ADA
    OUT (C),A                                        ; $5ADC
    LD D,(HL)                                        ; $5ADE
    INC HL                                           ; $5ADF
    LD C,$F                                          ; $5AE0
    OUT (C),D                                        ; $5AE2
    INC A                                            ; $5AE4
    LD C,$CF                                         ; $5AE5
    OUT (C),A                                        ; $5AE7
    LD D,(HL)                                        ; $5AE9
    INC HL                                           ; $5AEA
    LD C,$F                                          ; $5AEB
    OUT (C),D                                        ; $5AED
    BIT $6,E                                         ; $5AEF
    JR Z,$5B02                                       ; $5AF1
    LD A,(HL)                                        ; $5AF3
    SUB $20                                          ; $5AF4
    JR C,$5AFE                                       ; $5AF6
    LD H,A                                           ; $5AF8
    LD B,$FF                                         ; $5AF9
    LD B,C                                           ; $5AFB
    JR $5B1C                                         ; $5AFC
    INC HL                                           ; $5AFE
    LD ($5B34),A                                     ; $5AFF
    POP BC                                           ; $5B02
    PUSH BC                                          ; $5B03
    INC B                                            ; $5B04
    LD A,$6F                                         ; $5B05
    RRC E                                            ; $5B07
    RRCA                                             ; $5B09
    DJNZ $5B07                                       ; $5B0A
    LD D,A                                           ; $5B0C
    LD BC,$5B35                                      ; $5B0D
    LD A,(BC)                                        ; $5B10
    XOR E                                            ; $5B11
    AND D                                            ; $5B12
    XOR E                                            ; $5B13
    LD (BC),A                                        ; $5B14
    LD C,(IY+$2)                                     ; $5B15
    LD B,(IY+$3)                                     ; $5B18
    INC BC                                           ; $5B1B
    LD (IY+$2),C                                     ; $5B1C
    LD (IY+$3),B                                     ; $5B1F
    LD (IY+$0),L                                     ; $5B22
    LD (IY+$1),H                                     ; $5B25
    LD BC,$4                                         ; $5B28
    ADD IY,BC                                        ; $5B2B
    POP BC                                           ; $5B2D
    DJNZ $5AB7                                       ; $5B2E
    LD HL,$CF0F                                      ; $5B30
    LD DE,$0                                         ; $5B33
    LD A,$6                                          ; $5B36
    LD C,H                                           ; $5B38
    OUT (C),A                                        ; $5B39
    LD C,L                                           ; $5B3B
    OUT (C),E                                        ; $5B3C
    INC A                                            ; $5B3E
    LD C,H                                           ; $5B3F
    OUT (C),A                                        ; $5B40
    LD C,L                                           ; $5B42
    OUT (C),D                                        ; $5B43
    RET                                              ; $5B45

    ; A contém o número do efeito. Procura a entrada no banco e escolhe um dos dois slots.
DISPARAR_EFEITO_AY:
    PUSH HL                                          ; $5B46
    PUSH BC                                          ; $5B47
    PUSH DE                                          ; $5B48
    DEC A                                            ; $5B49
    LD DE,$0                                         ; $5B4A
    LD H,E                                           ; $5B4D
    LD L,A                                           ; $5B4E
    ADD HL,HL                                        ; $5B4F
    LD BC,$0                                         ; $5B50
    ADD HL,BC                                        ; $5B53
    LD C,(HL)                                        ; $5B54
    INC HL                                           ; $5B55
    LD B,(HL)                                        ; $5B56
    ADD HL,BC                                        ; $5B57
    PUSH HL                                          ; $5B58
    LD HL,ESTADO_EFEITOS_AY                          ; $5B59
    LD B,$2                                          ; $5B5C
    INC HL                                           ; $5B5E
    INC HL                                           ; $5B5F
    LD A,(HL)                                        ; $5B60
    INC HL                                           ; $5B61
    CP E                                             ; $5B62
    JR C,$5B6F                                       ; $5B63
    LD C,A                                           ; $5B65
    LD A,(HL)                                        ; $5B66
    CP D                                             ; $5B67
    JR C,$5B6F                                       ; $5B68
    LD E,C                                           ; $5B6A
    LD D,A                                           ; $5B6B
    LD ($5B81),HL                                    ; $5B6C
    INC HL                                           ; $5B6F
    DJNZ $5B5E                                       ; $5B70
    POP DE                                           ; $5B72
    LD HL,($5B81)                                    ; $5B73
    LD (HL),B                                        ; $5B76
    DEC HL                                           ; $5B77
    LD (HL),B                                        ; $5B78
    DEC HL                                           ; $5B79
    LD (HL),D                                        ; $5B7A
    DEC HL                                           ; $5B7B
    LD (HL),E                                        ; $5B7C
    POP DE                                           ; $5B7D
    POP BC                                           ; $5B7E
    POP HL                                           ; $5B7F
    RET                                              ; $5B80
    db $00,$00  ; $5B81

; Player VTII PT3 R.7.
    ASSERT $ == $5B83

    ; Entrada de inicialização do player.
PT3_INICIALIZAR:
    JR $5BBF                                         ; $5B83

    ; Entrada do player usada pelo hook de vídeo. Salta para $6065.
PT3_TOCAR_QUADRO:
    JP PT3_PROCESSAR_QUADRO                          ; $5B85

    ; Entrada de silêncio do player.
PT3_SILENCIAR:
    JR $5BB3                                         ; $5B88

    ; O bit 7 sinaliza que a música chegou ao fim ou ao ponto de repetir.
ESTADO_PT3:
    db $01,$00,$00  ; $5B8A

    ; Identificação ASCII do player VTII PT3 R.7.
IDENTIFICACAO_PLAYER_PT3:
    db $3D,$56,$54,$49,$49,$20,$50,$54,$33,$20,$50,$4C,$41,$59,$45,$52  ; $5B8D
    db $20,$52,$2E,$37,$3D  ; $5B9D
    LD HL,ESTADO_PT3                                 ; $5BA2
    SET $7,(HL)                                      ; $5BA5
    BIT $0,(HL)                                      ; $5BA7
    RET Z                                            ; $5BA9
    POP HL                                           ; $5BAA
    LD HL,$6266                                      ; $5BAB
    INC (HL)                                         ; $5BAE
    LD HL,$622A                                      ; $5BAF
    INC (HL)                                         ; $5BB2
    XOR A                                            ; $5BB3
    LD H,A                                           ; $5BB4
    LD L,A                                           ; $5BB5
    LD ($6274),A                                     ; $5BB6
    LD ($6275),HL                                    ; $5BB9
    JP PT3_ESCREVER_AY                               ; $5BBC
    LD ($5D28),HL                                    ; $5BBF
    LD ($5ED3),HL                                    ; $5BC2
    PUSH HL                                          ; $5BC5
    LD DE,$64                                        ; $5BC6
    ADD HL,DE                                        ; $5BC9
    LD A,(HL)                                        ; $5BCA
    LD ($6103),A                                     ; $5BCB
    PUSH HL                                          ; $5BCE
    POP IY                                           ; $5BCF
    ADD HL,DE                                        ; $5BD1
    LD ($5B8B),HL                                    ; $5BD2
    LD E,(IY+$2)                                     ; $5BD5
    ADD HL,DE                                        ; $5BD8
    INC HL                                           ; $5BD9
    LD ($609E),HL                                    ; $5BDA
    POP DE                                           ; $5BDD
    LD L,(IY+$3)                                     ; $5BDE
    LD H,(IY+$4)                                     ; $5BE1
    ADD HL,DE                                        ; $5BE4
    LD ($60AB),HL                                    ; $5BE5
    LD HL,$A9                                        ; $5BE8
    ADD HL,DE                                        ; $5BEB
    LD ($5ECC),HL                                    ; $5BEC
    LD HL,$69                                        ; $5BEF
    ADD HL,DE                                        ; $5BF2
    LD ($5D21),HL                                    ; $5BF3
    LD HL,ESTADO_PT3                                 ; $5BF6
    RES $7,(HL)                                      ; $5BF9
    LD DE,$61DA                                      ; $5BFB
    LD BC,$62DD                                      ; $5BFE
    LD A,(DE)                                        ; $5C01
    INC DE                                           ; $5C02
    CP $1E                                           ; $5C03
    JR NC,$5C0D                                      ; $5C05
    LD H,A                                           ; $5C07
    LD A,(DE)                                        ; $5C08
    LD L,A                                           ; $5C09
    INC DE                                           ; $5C0A
    JR $5C14                                         ; $5C0B
    PUSH DE                                          ; $5C0D
    LD D,$0                                          ; $5C0E
    LD E,A                                           ; $5C10
    ADD HL,DE                                        ; $5C11
    ADD HL,DE                                        ; $5C12
    POP DE                                           ; $5C13
    LD A,H                                           ; $5C14
    LD (BC),A                                        ; $5C15
    DEC BC                                           ; $5C16
    LD A,L                                           ; $5C17
    LD (BC),A                                        ; $5C18
    DEC BC                                           ; $5C19
    SUB $F0                                          ; $5C1A
    JR NZ,$5C01                                      ; $5C1C
    LD HL,AREA_DE_TRABALHO_PT3                       ; $5C1E
    LD (HL),A                                        ; $5C21
    LD DE,$6210                                      ; $5C22
    LD BC,$6C                                        ; $5C25
    LDIR                                             ; $5C28
    INC A                                            ; $5C2A
    LD ($6266),A                                     ; $5C2B
    LD HL,$F001                                      ; $5C2E
    LD ($622A),HL                                    ; $5C31
    LD ($6247),HL                                    ; $5C34
    LD ($6264),HL                                    ; $5C37
    LD HL,$61D6                                      ; $5C3A
    LD ($6088),HL                                    ; $5C3D
    LD ($621C),HL                                    ; $5C40
    LD ($6239),HL                                    ; $5C43
    LD ($6256),HL                                    ; $5C46
    LD ($621E),HL                                    ; $5C49
    LD ($623B),HL                                    ; $5C4C
    LD ($6258),HL                                    ; $5C4F
    LD A,(IY-$57)                                    ; $5C52
    SUB $30                                          ; $5C55
    JR C,$5C5D                                       ; $5C57
    CP $A                                            ; $5C59
    JR C,$5C5F                                       ; $5C5B
    LD A,$6                                          ; $5C5D
    LD ($5E10),A                                     ; $5C5F
    PUSH AF                                          ; $5C62
    CP $4                                            ; $5C63
    LD A,(IY-$1)                                     ; $5C65
    RLA                                              ; $5C68
    AND $7                                           ; $5C69
    LD HL,$6186                                      ; $5C6B
    PUSH DE                                          ; $5C6E
    LD D,B                                           ; $5C6F
    ADD A,A                                          ; $5C70
    LD E,A                                           ; $5C71
    ADD HL,DE                                        ; $5C72
    LD E,(HL)                                        ; $5C73
    INC HL                                           ; $5C74
    SRL E                                            ; $5C75
    SBC A,A                                          ; $5C77
    AND $A7                                          ; $5C78
    LD ($5CA0),A                                     ; $5C7A
    EX DE,HL                                         ; $5C7D
    POP BC                                           ; $5C7E
    ADD HL,BC                                        ; $5C7F
    LD A,(DE)                                        ; $5C80
    ADD A,$96                                        ; $5C81
    LD C,A                                           ; $5C83
    ADC A,$61                                        ; $5C84
    SUB C                                            ; $5C86
    LD B,A                                           ; $5C87
    PUSH BC                                          ; $5C88
    LD DE,$636C                                      ; $5C89
    PUSH DE                                          ; $5C8C
    LD B,$C                                          ; $5C8D
    PUSH BC                                          ; $5C8F
    LD C,(HL)                                        ; $5C90
    INC HL                                           ; $5C91
    PUSH HL                                          ; $5C92
    LD B,(HL)                                        ; $5C93
    PUSH DE                                          ; $5C94
    EX DE,HL                                         ; $5C95
    LD DE,$17                                        ; $5C96
    LD IYH,$8                                        ; $5C99
    SRL B                                            ; $5C9C
    RR C                                             ; $5C9E
    ADD HL,DE                                        ; $5CA0
    LD A,C                                           ; $5CA1
    ADC A,D                                          ; $5CA2
    LD (HL),A                                        ; $5CA3
    INC HL                                           ; $5CA4
    LD A,B                                           ; $5CA5
    ADC A,D                                          ; $5CA6
    LD (HL),A                                        ; $5CA7
    ADD HL,DE                                        ; $5CA8
    DEC IYH                                          ; $5CA9
    JR NZ,$5C9C                                      ; $5CAB
    POP DE                                           ; $5CAD
    INC DE                                           ; $5CAE
    INC DE                                           ; $5CAF
    POP HL                                           ; $5CB0
    INC HL                                           ; $5CB1
    POP BC                                           ; $5CB2
    DJNZ $5C8F                                       ; $5CB3
    POP HL                                           ; $5CB5
    POP DE                                           ; $5CB6
    LD A,E                                           ; $5CB7
    CP $A2                                           ; $5CB8
    JR NZ,$5CC1                                      ; $5CBA
    LD A,$FD                                         ; $5CBC
    LD ($639A),A                                     ; $5CBE
    LD A,(DE)                                        ; $5CC1
    AND A                                            ; $5CC2
    JR Z,$5CD6                                       ; $5CC3
    RRA                                              ; $5CC5
    PUSH AF                                          ; $5CC6
    ADD A,A                                          ; $5CC7
    LD C,A                                           ; $5CC8
    ADD HL,BC                                        ; $5CC9
    POP AF                                           ; $5CCA
    JR NC,$5CCF                                      ; $5CCB
    DEC (HL)                                         ; $5CCD
    DEC (HL)                                         ; $5CCE
    INC (HL)                                         ; $5CCF
    AND A                                            ; $5CD0
    SBC HL,BC                                        ; $5CD1
    INC DE                                           ; $5CD3
    JR $5CC1                                         ; $5CD4
    POP AF                                           ; $5CD6
    CP $5                                            ; $5CD7
    LD HL,$11                                        ; $5CD9
    LD D,H                                           ; $5CDC
    LD E,H                                           ; $5CDD
    LD A,$17                                         ; $5CDE
    JR NC,$5CE5                                      ; $5CE0
    DEC L                                            ; $5CE2
    LD E,L                                           ; $5CE3
    XOR A                                            ; $5CE4
    LD ($5CF4),A                                     ; $5CE5
    LD IY,$627C                                      ; $5CE8
    LD C,$10                                         ; $5CEC
    PUSH HL                                          ; $5CEE
    ADD HL,DE                                        ; $5CEF
    EX DE,HL                                         ; $5CF0
    SBC HL,HL                                        ; $5CF1
    LD A,L                                           ; $5CF3
    LD A,L                                           ; $5CF4
    LD A,H                                           ; $5CF5
    ADC A,$0                                         ; $5CF6
    LD (IY+$0),A                                     ; $5CF8
    INC IY                                           ; $5CFB
    ADD HL,DE                                        ; $5CFD
    INC C                                            ; $5CFE
    LD A,C                                           ; $5CFF
    AND $F                                           ; $5D00
    JR NZ,$5CF3                                      ; $5D02
    POP HL                                           ; $5D04
    LD A,E                                           ; $5D05
    CP $77                                           ; $5D06
    JR NZ,$5D0B                                      ; $5D08
    INC E                                            ; $5D0A
    LD A,C                                           ; $5D0B
    AND A                                            ; $5D0C
    JR NZ,$5CEE                                      ; $5D0D
    JP PT3_ESCREVER_AY                               ; $5D0F
    LD (IY+$8),$0                                    ; $5D12
    CALL $5EC4                                       ; $5D16
    LD A,(BC)                                        ; $5D19
    INC BC                                           ; $5D1A
    RRCA                                             ; $5D1B
    ADD A,A                                          ; $5D1C
    LD E,A                                           ; $5D1D
    LD D,$0                                          ; $5D1E
    LD HL,$2121                                      ; $5D20
    ADD HL,DE                                        ; $5D23
    LD E,(HL)                                        ; $5D24
    INC HL                                           ; $5D25
    LD D,(HL)                                        ; $5D26
    LD HL,$2121                                      ; $5D27
    ADD HL,DE                                        ; $5D2A
    LD (IY+$3),L                                     ; $5D2B
    LD (IY+$4),H                                     ; $5D2E
    JR $5D74                                         ; $5D31
    RLCA                                             ; $5D33
    RLCA                                             ; $5D34
    RLCA                                             ; $5D35
    RLCA                                             ; $5D36
    LD (IY+$10),A                                    ; $5D37
    JR $5D77                                         ; $5D3A
    LD (IY+$8),A                                     ; $5D3C
    LD (IY-$C),A                                     ; $5D3F
    JR $5D77                                         ; $5D42
    DEC A                                            ; $5D44
    JR NZ,$5D4E                                      ; $5D45
    LD A,(BC)                                        ; $5D47
    INC BC                                           ; $5D48
    LD (IY+$5),A                                     ; $5D49
    JR $5D77                                         ; $5D4C
    CALL $5EA8                                       ; $5D4E
    JR $5D77                                         ; $5D51
    CALL $5EC4                                       ; $5D53
    JR $5D74                                         ; $5D56
    LD (IY+$8),A                                     ; $5D58
    LD (IY-$C),A                                     ; $5D5B
    CALL NZ,$5EA8                                    ; $5D5E
    LD A,(BC)                                        ; $5D61
    INC BC                                           ; $5D62
    JR $5D1D                                         ; $5D63
    LD A,(IY+$6)                                     ; $5D65
    LD ($5DF4),A                                     ; $5D68
    LD L,(IY-$6)                                     ; $5D6B
    LD H,(IY-$5)                                     ; $5D6E
    LD ($5E16),HL                                    ; $5D71
    LD DE,$2010                                      ; $5D74
    LD A,(BC)                                        ; $5D77
    INC BC                                           ; $5D78
    ADD A,E                                          ; $5D79
    JR C,$5D12                                       ; $5D7A
    ADD A,D                                          ; $5D7C
    JR Z,$5DCB                                       ; $5D7D
    JR C,$5D1C                                       ; $5D7F
    ADD A,E                                          ; $5D81
    JR Z,$5DA9                                       ; $5D82
    JR C,$5D33                                       ; $5D84
    ADD A,E                                          ; $5D86
    JR Z,$5D3C                                       ; $5D87
    JR C,$5D44                                       ; $5D89
    ADD A,$60                                        ; $5D8B
    JR C,$5DAF                                       ; $5D8D
    ADD A,E                                          ; $5D8F
    JR C,$5D53                                       ; $5D90
    ADD A,D                                          ; $5D92
    JR C,$5DA4                                       ; $5D93
    ADD A,E                                          ; $5D95
    JR C,$5D58                                       ; $5D96
    ADD A,A                                          ; $5D98
    LD E,A                                           ; $5D99
    LD HL,$3DFD                                      ; $5D9A
    ADD HL,DE                                        ; $5D9D
    LD E,(HL)                                        ; $5D9E
    INC HL                                           ; $5D9F
    LD D,(HL)                                        ; $5DA0
    PUSH DE                                          ; $5DA1
    JR $5D74                                         ; $5DA2
    LD ($626A),A                                     ; $5DA4
    JR $5D77                                         ; $5DA7
    RES $0,(IY+$9)                                   ; $5DA9
    JR $5DB7                                         ; $5DAD
    LD (IY+$6),A                                     ; $5DAF
    SET $0,(IY+$9)                                   ; $5DB2
    XOR A                                            ; $5DB6
    LD ($5DC9),IY                                    ; $5DB7
    LD H,$C                                          ; $5DBB
    DEC IY                                           ; $5DBD
    LD (IY+$0),A                                     ; $5DBF
    DEC H                                            ; $5DC2
    JR NZ,$5DBD                                      ; $5DC3
    LD H,A                                           ; $5DC5
    LD L,A                                           ; $5DC6
    LD IY,$3131                                      ; $5DC7
    LD A,(IY+$5)                                     ; $5DCB
    LD (IY+$F),A                                     ; $5DCE
    RET                                              ; $5DD1
    db $FD,$CB,$09,$96,$0A,$03,$03,$03,$FD,$77,$0A,$FD,$77,$F9,$11,$6C  ; $5DD2
    db $63,$FD,$7E,$06,$FD,$77,$07,$87,$6F,$26,$00,$19,$7E,$23,$66,$6F  ; $5DE2
    db $E5,$3E,$3E,$FD,$77,$06,$87,$6F,$26,$00,$19,$5E,$23,$56,$E1,$ED  ; $5DF2
    db $52,$FD,$75,$0D,$FD,$74,$0E,$FD,$5E,$FA,$FD,$56,$FB,$3E,$3E,$FE  ; $5E02
    db $06,$38,$09,$11,$11,$11,$FD,$73,$FA,$FD,$72,$FB,$0A,$03,$D9,$F5  ; $5E12
    db $E3,$F1,$D9,$0A,$03,$A7,$28,$01,$EB,$ED,$52,$F2,$3B,$5E,$2F,$D9  ; $5E22
    db $F5,$E3,$F1,$ED,$44,$F5,$E3,$F1,$D9,$FD,$77,$0C,$D9,$F5,$E3,$F1  ; $5E32
    db $D9,$FD,$77,$0B,$FD,$36,$FE,$00,$C9,$FD,$CB,$09,$D6,$0A,$03,$FD  ; $5E42
    db $77,$0A,$A7,$20,$07,$3A,$10,$5E,$FE,$07,$9F,$3C,$FD,$77,$F9,$0A  ; $5E52
    db $03,$D9,$F5,$E3,$F1,$D9,$0A,$03,$18,$CF,$0A,$03,$FD,$77,$F5,$C9  ; $5E62
    db $0A,$03,$FD,$77,$F4,$C9,$0A,$03,$FD,$77,$FF,$FD,$77,$FE,$0A,$03  ; $5E72
    db $FD,$77,$00,$AF,$FD,$77,$F9,$FD,$77,$FA,$FD,$77,$FB,$C9,$0A,$03  ; $5E82
    db $32,$5F,$61,$32,$69,$62,$0A,$03,$6F,$0A,$03,$67,$22,$62,$61,$C9  ; $5E92
    db $0A,$03,$32,$03,$61,$C9  ; $5EA2
    LD (IY+$8),E                                     ; $5EA8
    LD ($6279),A                                     ; $5EAB
    LD A,(BC)                                        ; $5EAE
    INC BC                                           ; $5EAF
    LD H,A                                           ; $5EB0
    LD A,(BC)                                        ; $5EB1
    INC BC                                           ; $5EB2
    LD L,A                                           ; $5EB3
    LD ($627A),HL                                    ; $5EB4
    XOR A                                            ; $5EB7
    LD (IY-$C),A                                     ; $5EB8
    LD ($6269),A                                     ; $5EBB
    LD H,A                                           ; $5EBE
    LD L,A                                           ; $5EBF
    LD ($6267),HL                                    ; $5EC0
    RET                                              ; $5EC3
    ADD A,A                                          ; $5EC4
    LD E,A                                           ; $5EC5
    LD D,$0                                          ; $5EC6
    LD (IY-$C),D                                     ; $5EC8
    LD HL,$2121                                      ; $5ECB
    ADD HL,DE                                        ; $5ECE
    LD E,(HL)                                        ; $5ECF
    INC HL                                           ; $5ED0
    LD D,(HL)                                        ; $5ED1
    LD HL,$2121                                      ; $5ED2
    ADD HL,DE                                        ; $5ED5
    LD (IY+$1),L                                     ; $5ED6
    LD (IY+$2),H                                     ; $5ED9
    RET                                              ; $5EDC
    db $C3,$5E,$4B,$5E,$D2,$5D,$6C,$5E,$72,$5E,$78,$5E,$C3,$5E,$C3,$5E  ; $5EDD
    db $90,$5E,$A2,$5E,$C3,$5E,$C3,$5E,$C3,$5E,$C3,$5E,$C3,$5E,$C3,$5E  ; $5EED
    XOR A                                            ; $5EFD
    LD ($6276),A                                     ; $5EFE
    BIT $0,(IY+$15)                                  ; $5F01
    PUSH HL                                          ; $5F05
    JP Z,$6042                                       ; $5F06
    LD L,(IY+$D)                                     ; $5F09
    LD H,(IY+$E)                                     ; $5F0C
    LD E,(HL)                                        ; $5F0F
    INC HL                                           ; $5F10
    LD D,(HL)                                        ; $5F11
    INC HL                                           ; $5F12
    LD B,H                                           ; $5F13
    LD C,L                                           ; $5F14
    LD H,A                                           ; $5F15
    LD A,(IY+$0)                                     ; $5F16
    LD L,A                                           ; $5F19
    ADD HL,BC                                        ; $5F1A
    INC A                                            ; $5F1B
    CP D                                             ; $5F1C
    JR C,$5F20                                       ; $5F1D
    LD A,E                                           ; $5F1F
    LD (IY+$0),A                                     ; $5F20
    LD A,(IY+$12)                                    ; $5F23
    ADD A,(HL)                                       ; $5F26
    JP P,$5F2B                                       ; $5F27
    XOR A                                            ; $5F2A
    CP $60                                           ; $5F2B
    JR C,$5F31                                       ; $5F2D
    LD A,$5F                                         ; $5F2F
    ADD A,A                                          ; $5F31
    EXX                                              ; $5F32
    PUSH AF                                          ; $5F33
    EX (SP),HL                                       ; $5F34
    POP AF                                           ; $5F35
    EXX                                              ; $5F36
    LD L,(IY+$F)                                     ; $5F37
    LD H,(IY+$10)                                    ; $5F3A
    LD E,(HL)                                        ; $5F3D
    INC HL                                           ; $5F3E
    LD D,(HL)                                        ; $5F3F
    INC HL                                           ; $5F40
    LD B,H                                           ; $5F41
    LD C,L                                           ; $5F42
    LD H,$0                                          ; $5F43
    LD A,(IY+$1)                                     ; $5F45
    LD ($5F50),A                                     ; $5F48
    ADD A,A                                          ; $5F4B
    ADD A,A                                          ; $5F4C
    LD L,A                                           ; $5F4D
    ADD HL,BC                                        ; $5F4E
    LD A,$1                                          ; $5F4F
    INC A                                            ; $5F51
    CP D                                             ; $5F52
    JR C,$5F56                                       ; $5F53
    LD A,E                                           ; $5F55
    LD (IY+$1),A                                     ; $5F56
    LD C,(HL)                                        ; $5F59
    INC HL                                           ; $5F5A
    LD B,(HL)                                        ; $5F5B
    INC HL                                           ; $5F5C
    LD E,(HL)                                        ; $5F5D
    INC HL                                           ; $5F5E
    LD H,(HL)                                        ; $5F5F
    LD L,E                                           ; $5F60
    LD E,(IY+$8)                                     ; $5F61
    LD D,(IY+$9)                                     ; $5F64
    ADD HL,DE                                        ; $5F67
    BIT $6,B                                         ; $5F68
    JR Z,$5F72                                       ; $5F6A
    LD (IY+$8),L                                     ; $5F6C
    LD (IY+$9),H                                     ; $5F6F
    EX DE,HL                                         ; $5F72
    EXX                                              ; $5F73
    PUSH AF                                          ; $5F74
    EX (SP),HL                                       ; $5F75
    POP AF                                           ; $5F76
    EXX                                              ; $5F77
    LD H,$0                                          ; $5F78
    LD HL,$636C                                      ; $5F7A
    ADD A,L                                          ; $5F7D
    LD L,A                                           ; $5F7E
    LD A,H                                           ; $5F7F
    ADC A,$0                                         ; $5F80
    LD H,A                                           ; $5F82
    LD A,(HL)                                        ; $5F83
    INC HL                                           ; $5F84
    LD H,(HL)                                        ; $5F85
    LD L,A                                           ; $5F86
    ADD HL,DE                                        ; $5F87
    LD E,(IY+$6)                                     ; $5F88
    LD D,(IY+$7)                                     ; $5F8B
    ADD HL,DE                                        ; $5F8E
    EX (SP),HL                                       ; $5F8F
    XOR A                                            ; $5F90
    OR (IY+$5)                                       ; $5F91
    JR Z,$5FD4                                       ; $5F94
    DEC (IY+$5)                                      ; $5F96
    JR NZ,$5FD4                                      ; $5F99
    LD A,(IY+$16)                                    ; $5F9B
    LD (IY+$5),A                                     ; $5F9E
    LD L,(IY+$17)                                    ; $5FA1
    LD H,(IY+$18)                                    ; $5FA4
    LD A,H                                           ; $5FA7
    ADD HL,DE                                        ; $5FA8
    LD (IY+$6),L                                     ; $5FA9
    LD (IY+$7),H                                     ; $5FAC
    BIT $2,(IY+$15)                                  ; $5FAF
    JR NZ,$5FD4                                      ; $5FB3
    LD E,(IY+$19)                                    ; $5FB5
    LD D,(IY+$1A)                                    ; $5FB8
    AND A                                            ; $5FBB
    JR Z,$5FBF                                       ; $5FBC
    EX DE,HL                                         ; $5FBE
    SBC HL,DE                                        ; $5FBF
    JP M,$5FD4                                       ; $5FC1
    LD A,(IY+$13)                                    ; $5FC4
    LD (IY+$12),A                                    ; $5FC7
    XOR A                                            ; $5FCA
    LD (IY+$5),A                                     ; $5FCB
    LD (IY+$6),A                                     ; $5FCE
    LD (IY+$7),A                                     ; $5FD1
    LD A,(IY+$2)                                     ; $5FD4
    BIT $7,C                                         ; $5FD7
    JR Z,$5FEE                                       ; $5FD9
    BIT $6,C                                         ; $5FDB
    JR Z,$5FE6                                       ; $5FDD
    CP $F                                            ; $5FDF
    JR Z,$5FEE                                       ; $5FE1
    INC A                                            ; $5FE3
    JR $5FEB                                         ; $5FE4
    CP $F1                                           ; $5FE6
    JR Z,$5FEE                                       ; $5FE8
    DEC A                                            ; $5FEA
    LD (IY+$2),A                                     ; $5FEB
    LD L,A                                           ; $5FEE
    LD A,B                                           ; $5FEF
    AND $F                                           ; $5FF0
    ADD A,L                                          ; $5FF2
    JP P,$5FF7                                       ; $5FF3
    XOR A                                            ; $5FF6
    CP $10                                           ; $5FF7
    JR C,$5FFD                                       ; $5FF9
    LD A,$F                                          ; $5FFB
    OR (IY+$1C)                                      ; $5FFD
    LD L,A                                           ; $6000
    LD H,$0                                          ; $6001
    LD DE,$626C                                      ; $6003
    ADD HL,DE                                        ; $6006
    LD A,(HL)                                        ; $6007
    BIT $0,C                                         ; $6008
    JR NZ,$600F                                      ; $600A
    OR (IY+$14)                                      ; $600C
    LD ($6276),A                                     ; $600F
    BIT $7,B                                         ; $6012
    LD A,C                                           ; $6014
    JR Z,$6030                                       ; $6015
    RLA                                              ; $6017
    RLA                                              ; $6018
    SRA A                                            ; $6019
    SRA A                                            ; $601B
    SRA A                                            ; $601D
    ADD A,(IY+$4)                                    ; $601F
    BIT $5,B                                         ; $6022
    JR Z,$6029                                       ; $6024
    LD (IY+$4),A                                     ; $6026
    LD HL,$6143                                      ; $6029
    ADD A,(HL)                                       ; $602C
    LD (HL),A                                        ; $602D
    JR $603E                                         ; $602E
    RRA                                              ; $6030
    ADD A,(IY+$3)                                    ; $6031
    LD ($626B),A                                     ; $6034
    BIT $5,B                                         ; $6037
    JR Z,$603E                                       ; $6039
    LD (IY+$3),A                                     ; $603B
    LD A,B                                           ; $603E
    RRA                                              ; $603F
    AND $48                                          ; $6040
    LD HL,$6273                                      ; $6042
    OR (HL)                                          ; $6045
    RRCA                                             ; $6046
    LD (HL),A                                        ; $6047
    POP HL                                           ; $6048
    XOR A                                            ; $6049
    OR (IY+$A)                                       ; $604A
    RET Z                                            ; $604D
    DEC (IY+$A)                                      ; $604E
    RET NZ                                           ; $6051
    XOR (IY+$15)                                     ; $6052
    LD (IY+$15),A                                    ; $6055
    RRA                                              ; $6058
    LD A,(IY+$B)                                     ; $6059
    JR C,$6061                                       ; $605C
    LD A,(IY+$C)                                     ; $605E
    LD (IY+$A),A                                     ; $6061
    RET                                              ; $6064

PT3_PROCESSAR_QUADRO:
    EXX                                              ; $6065
    PUSH HL                                          ; $6066
    EXX                                              ; $6067
    CALL $606F                                       ; $6068
    EXX                                              ; $606B
    POP HL                                           ; $606C
    EXX                                              ; $606D
    RET                                              ; $606E
    XOR A                                            ; $606F
    LD ($6143),A                                     ; $6070
    LD ($6273),A                                     ; $6073
    DEC A                                            ; $6076
    LD ($6279),A                                     ; $6077
    LD HL,$6266                                      ; $607A
    DEC (HL)                                         ; $607D
    JP NZ,$6107                                      ; $607E
    LD HL,$622A                                      ; $6081
    DEC (HL)                                         ; $6084
    JR NZ,$60DA                                      ; $6085
    LD BC,$101                                       ; $6087
    LD A,(BC)                                        ; $608A
    AND A                                            ; $608B
    JR NZ,$60CF                                      ; $608C
    LD D,A                                           ; $608E
    LD ($626A),A                                     ; $608F
    LD HL,($5B8B)                                    ; $6092
    INC HL                                           ; $6095
    LD A,(HL)                                        ; $6096
    INC A                                            ; $6097
    JR NZ,$60A2                                      ; $6098
    CALL $5BA2                                       ; $609A
    LD HL,$2121                                      ; $609D
    LD A,(HL)                                        ; $60A0
    INC A                                            ; $60A1
    LD ($5B8B),HL                                    ; $60A2
    DEC A                                            ; $60A5
    ADD A,A                                          ; $60A6
    LD E,A                                           ; $60A7
    RL D                                             ; $60A8
    LD HL,$2121                                      ; $60AA
    ADD HL,DE                                        ; $60AD
    LD DE,($5D28)                                    ; $60AE
    INC HL                                           ; $60B2
    INC HL                                           ; $60B3
    INC HL                                           ; $60B4
    INC HL                                           ; $60B5
    INC HL                                           ; $60B6
    LD A,$3                                          ; $60B7
    LD B,(HL)                                        ; $60B9
    DEC HL                                           ; $60BA
    LD C,(HL)                                        ; $60BB
    DEC HL                                           ; $60BC
    PUSH BC                                          ; $60BD
    DEC A                                            ; $60BE
    JR NZ,$60B9                                      ; $60BF
    POP HL                                           ; $60C1
    ADD HL,DE                                        ; $60C2
    LD B,H                                           ; $60C3
    LD C,L                                           ; $60C4
    POP HL                                           ; $60C5
    ADD HL,DE                                        ; $60C6
    LD ($60E5),HL                                    ; $60C7
    POP HL                                           ; $60CA
    ADD HL,DE                                        ; $60CB
    LD ($60F9),HL                                    ; $60CC
    LD IY,$621B                                      ; $60CF
    CALL $5D65                                       ; $60D3
    LD ($6088),BC                                    ; $60D6
    LD HL,$6247                                      ; $60DA
    DEC (HL)                                         ; $60DD
    JR NZ,$60EE                                      ; $60DE
    LD IY,$6238                                      ; $60E0
    LD BC,$101                                       ; $60E4
    CALL $5D65                                       ; $60E7
    LD ($60E5),BC                                    ; $60EA
    LD HL,$6264                                      ; $60EE
    DEC (HL)                                         ; $60F1
    JR NZ,$6102                                      ; $60F2
    LD IY,$6255                                      ; $60F4
    LD BC,$101                                       ; $60F8
    CALL $5D65                                       ; $60FB
    LD ($60F9),BC                                    ; $60FE
    LD A,$3E                                         ; $6102
    LD ($6266),A                                     ; $6104
    LD IY,AREA_DE_TRABALHO_PT3                       ; $6107
    LD HL,($626C)                                    ; $610B
    CALL $5EFD                                       ; $610E
    LD ($626C),HL                                    ; $6111
    LD A,($6276)                                     ; $6114
    LD ($6274),A                                     ; $6117
    LD IY,$622C                                      ; $611A
    LD HL,($626E)                                    ; $611E
    CALL $5EFD                                       ; $6121
    LD ($626E),HL                                    ; $6124
    LD A,($6276)                                     ; $6127
    LD ($6275),A                                     ; $612A
    LD IY,$6249                                      ; $612D
    LD HL,($6270)                                    ; $6131
    CALL $5EFD                                       ; $6134
    LD ($6270),HL                                    ; $6137
    LD HL,($626A)                                    ; $613A
    LD A,H                                           ; $613D
    ADD A,L                                          ; $613E
    LD ($6272),A                                     ; $613F
    LD A,$3E                                         ; $6142
    LD E,A                                           ; $6144
    ADD A,A                                          ; $6145
    SBC A,A                                          ; $6146
    LD D,A                                           ; $6147
    LD HL,($627A)                                    ; $6148
    ADD HL,DE                                        ; $614B
    LD DE,($6267)                                    ; $614C
    ADD HL,DE                                        ; $6150
    LD ($6277),HL                                    ; $6151
    XOR A                                            ; $6154
    LD HL,$6269                                      ; $6155
    OR (HL)                                          ; $6158
    JR Z,PT3_ESCREVER_AY                             ; $6159
    DEC (HL)                                         ; $615B
    JR NZ,$6168                                      ; $615C
    LD A,$3E                                         ; $615E
    LD (HL),A                                        ; $6160
    LD HL,$2121                                      ; $6161
    ADD HL,DE                                        ; $6164
    LD ($6267),HL                                    ; $6165
    XOR A                                            ; $6168

    ; Seleciona registradores por $DF e escreve os valores por $1F.
PT3_ESCREVER_AY:
    LD DE,$DF1F                                      ; $6169
    LD BC,$FFDF                                      ; $616C
    LD HL,$626C                                      ; $616F
    OUT (C),A                                        ; $6172
    LD C,E                                           ; $6174
    OUTI                                             ; $6175
    LD C,D                                           ; $6177
    INC A                                            ; $6178
    CP $D                                            ; $6179
    JR NZ,$6172                                      ; $617B
    OUT (C),A                                        ; $617D
    LD A,(HL)                                        ; $617F
    AND A                                            ; $6180
    RET M                                            ; $6181
    LD C,E                                           ; $6182
    OUT (C),A                                        ; $6183
    RET                                              ; $6185
    db $64,$2A,$65,$00,$01,$0C,$01,$0C,$94,$35,$30,$0E,$60,$20,$60,$21  ; $6186
    db $01,$05,$09,$0B,$0D,$0F,$13,$15,$19,$25,$3D,$00,$5D,$00,$31,$37  ; $6196
    db $4D,$53,$5F,$71,$82,$8C,$9C,$9E,$A0,$A6,$A8,$AA,$AC,$AE,$AE,$00  ; $61A6
    db $57,$1F,$23,$25,$29,$2D,$2F,$33,$BF,$00,$1D,$21,$23,$27,$2B,$2D  ; $61B6
    db $31,$55,$BD,$BF,$00,$1B,$21,$25,$29,$2B,$3B,$4D,$5F,$BB,$BD,$BF  ; $61C6
    db $00,$01,$00,$90,$0D,$D8,$69,$70,$76,$7D,$85,$8D,$95,$9D,$A8,$B1  ; $61D6
    db $BB,$0C,$DA,$62,$68,$6D,$75,$7B,$83,$8A,$92,$9C,$A4,$AF,$B8,$0E  ; $61E6
    db $08,$6A,$72,$78,$7E,$86,$90,$96,$A0,$AA,$B4,$BE,$0F,$C0,$78,$88  ; $61F6
    db $80,$90,$98,$A0,$B0,$A8,$E0,$B0,$E8  ; $6206

; Área de trabalho do player de música.
    ASSERT $ == $620F

    ; Buffers e tabelas geradas pelo player em RAM.
AREA_DE_TRABALHO_PT3:
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $620F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $621F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $622F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $623F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $624F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $625F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $626F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $627F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $628F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $629F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $62AF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $62BF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $62CF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $62DF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $62EF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $62FF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $630F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $631F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $632F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $633F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $634F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $635F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $636F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $637F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $638F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $639F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $63AF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $63BF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $63CF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $63DF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $63EF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $63FF
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $640F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $641F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $642F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $643F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $644F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $645F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $646F
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $647F
    db $00  ; $648F

; Rotinas de vídeo com uma chamada de áudio por quadro.
    ASSERT $ == $6490

    ; Espera IXL=$8F e aponta IX para $649B.
INSTALAR_ROTINA_VIDEO:
    LD A,IXL                                         ; $6490
    CP $8F                                           ; $6492
    JR NZ,INSTALAR_ROTINA_VIDEO                      ; $6494
    LD IX,VIDEO_ENTRADA_IX                           ; $6496
    RET                                              ; $649A

    ; Entrada alcançada pelo fluxo de vídeo da ROM via IX.
VIDEO_ENTRADA_IX:
    LD HL,VIDEO_RESTAURAR_IY                         ; $649B
    POP AF                                           ; $649E
    POP DE                                           ; $649F
    POP BC                                           ; $64A0
    EX (SP),IY                                       ; $64A1
    PUSH HL                                          ; $64A3
    PUSH IY                                          ; $64A4
    PUSH BC                                          ; $64A6
    PUSH DE                                          ; $64A7
    PUSH AF                                          ; $64A8
    LD IY,$4000                                      ; $64A9
    JP VIDEO_ATUALIZAR_QUADRO                        ; $64AD

    ; Continuação que restaura IY e prepara a próxima entrada de vídeo.
VIDEO_RESTAURAR_IY:
    POP IY                                           ; $64B0
    EX AF,AF'                                        ; $64B2
    INC A                                            ; $64B3
    EX AF,AF'                                        ; $64B4
    LD IX,VIDEO_LINHAS_VISIVEIS                      ; $64B5
    RET                                              ; $64B9

    ; Chama rotinas de vídeo da ROM e executa um quadro de áudio.
VIDEO_LINHAS_VISIVEIS:
    LD A,R                                           ; $64BA
    LD BC,$1901                                      ; $64BC
    LD A,$F5                                         ; $64BF
    CALL $02B5                                       ; $64C1
    PUSH IY                                          ; $64C4
    LD A,(MARGIN)                                    ; $64C6
    NEG                                              ; $64C9
    INC A                                            ; $64CB
    EX AF,AF'                                        ; $64CC
    LD IX,VIDEO_ENTRADA_IX                           ; $64CD
    OUT ($FE),A                                      ; $64D1
    EXX                                              ; $64D3
    PUSH HL                                          ; $64D4
    EXX                                              ; $64D5

    ; O operando em $64D7 aponta para o player, o efeito ou um RET.
CHAMADA_AUDIO_POR_QUADRO:
    CALL $64E2                                       ; $64D6
    EXX                                              ; $64D9
    POP HL                                           ; $64DA
    EXX                                              ; $64DB
    POP IY                                           ; $64DC
    POP HL                                           ; $64DE
    POP DE                                           ; $64DF
    POP BC                                           ; $64E0
    POP AF                                           ; $64E1
    RET                                              ; $64E2

    ; Atualiza FRAMES e alcança as rotinas de vídeo e teclado da ROM.
VIDEO_ATUALIZAR_QUADRO:
    LD HL,(FRAMES)                                   ; $64E3
    DEC HL                                           ; $64E6
    LD A,$7F                                         ; $64E7
    AND H                                            ; $64E9
    OR L                                             ; $64EA
    LD A,H                                           ; $64EB
    JR NZ,$64F1                                      ; $64EC
    RLA                                              ; $64EE
    JR $64F3                                         ; $64EF
    LD B,(HL)                                        ; $64F1
    SCF                                              ; $64F2
    LD H,A                                           ; $64F3
    LD (FRAMES),HL                                   ; $64F4
    RET NC                                           ; $64F7
    CALL $02BB                                       ; $64F8
    LD BC,(LAST_K)                                   ; $64FB
    LD (LAST_K),HL                                   ; $64FF
    LD A,B                                           ; $6502
    ADD A,$2                                         ; $6503
    SBC HL,BC                                        ; $6505
    LD A,(DB_ST)                                     ; $6507
    OR H                                             ; $650A
    OR L                                             ; $650B
    LD E,B                                           ; $650C
    LD B,$B                                          ; $650D
    LD HL,CDFLAG                                     ; $650F
    RES $0,(HL)                                      ; $6512
    JR NZ,$651E                                      ; $6514
    BIT $7,(HL)                                      ; $6516
    SET $0,(HL)                                      ; $6518
    RET Z                                            ; $651A
    DEC B                                            ; $651B
    NOP                                              ; $651C
    SCF                                              ; $651D
    LD HL,DB_ST                                      ; $651E
    CCF                                              ; $6521
    RL B                                             ; $6522
    DJNZ $6524                                       ; $6524
    LD B,(HL)                                        ; $6526
    LD A,E                                           ; $6527
    CP $FE                                           ; $6528
    SBC A,A                                          ; $652A
    LD B,$1F                                         ; $652B
    OR (HL)                                          ; $652D
    AND B                                            ; $652E
    RRA                                              ; $652F
    LD (HL),A                                        ; $6530
    OUT ($FF),A                                      ; $6531
    LD A,$37                                         ; $6533
    LD (MARGIN),A                                    ; $6535
    CALL $0292                                       ; $6538

; Módulo ProTracker 3.7 e banco de efeitos AY.
    ASSERT $ == $653B

    ; Música com cabeçalho ProTracker 3.7 creditado a Pedro Pimenta.
MODULO_PT3:
    db $50,$72,$6F,$54,$72,$61,$63,$6B,$65,$72,$20,$33,$2E,$37,$20,$63  ; $653B
    db $6F,$6D,$70,$69,$6C,$61,$74,$69,$6F,$6E,$20,$6F,$66,$20,$45,$6D  ; $654B
    db $20,$42,$75,$73,$63,$61,$20,$64,$6F,$73,$20,$54,$65,$73,$6F,$75  ; $655B
    db $72,$6F,$73,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$62  ; $656B
    db $79,$20,$50,$65,$64,$72,$6F,$20,$50,$69,$6D,$65,$6E,$74,$61,$20  ; $657B
    db $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20  ; $658B
    db $20,$20,$20,$02,$07,$0E,$00,$D8,$00,$00,$00,$71,$07,$F3,$07,$09  ; $659B
    db $08,$33,$08,$3D,$08,$7F,$08,$A5,$08,$E7,$08,$25,$09,$4F,$09,$00  ; $65AB
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $65BB
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $65CB
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$25,$0A,$28,$0A,$2D,$0A,$33  ; $65DB
    db $0A,$39,$0A,$3F,$0A,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $65EB
    db $00,$00,$00,$00,$00,$00,$00,$45,$0A,$00,$03,$06,$09,$0C,$0F,$12  ; $65FB
    db $09,$0C,$15,$18,$1B,$1E,$21,$FF,$20,$01,$47,$01,$93,$01,$B9,$01  ; $660B
    db $E8,$01,$1B,$02,$4D,$02,$7C,$02,$B7,$02,$07,$03,$A6,$03,$29,$04  ; $661B
    db $36,$04,$A6,$03,$29,$04,$07,$03,$A6,$03,$1B,$02,$36,$04,$A6,$03  ; $662B
    db $B7,$02,$07,$03,$A6,$03,$D5,$04,$36,$04,$A6,$03,$1F,$05,$6B,$05  ; $663B
    db $91,$05,$EC,$05,$6B,$05,$71,$06,$BB,$06,$40,$07,$4B,$07,$69,$07  ; $664B
    db $B1,$04,$D0,$F0,$08,$B1,$06,$80,$B1,$02,$80,$B1,$04,$80,$80,$80  ; $665B
    db $B1,$02,$80,$80,$80,$B1,$06,$80,$80,$B1,$02,$80,$B1,$04,$80,$80  ; $666B
    db $80,$80,$B1,$02,$80,$80,$00,$D2,$B1,$03,$80,$B1,$01,$80,$B1,$04  ; $667B
    db $80,$B1,$02,$80,$80,$80,$B1,$01,$80,$80,$B1,$02,$80,$80,$80,$B1  ; $668B
    db $01,$80,$80,$B1,$02,$80,$80,$B1,$01,$80,$80,$80,$80,$B1,$03,$80  ; $669B
    db $B1,$01,$80,$B1,$04,$80,$B1,$02,$80,$80,$80,$B1,$01,$80,$80,$B1  ; $66AB
    db $02,$80,$80,$80,$B1,$01,$80,$80,$B1,$02,$80,$80,$B1,$01,$80,$80  ; $66BB
    db $80,$80,$00,$B1,$04,$D0,$D4,$B1,$06,$74,$B1,$02,$74,$B1,$04,$74  ; $66CB
    db $74,$74,$B1,$02,$74,$74,$74,$B1,$06,$74,$74,$B1,$02,$74,$B1,$04  ; $66DB
    db $74,$74,$74,$74,$B1,$02,$74,$74,$00,$D3,$CD,$B1,$04,$5E,$5E,$5E  ; $66EB
    db $B1,$01,$5E,$5E,$5E,$5E,$B1,$02,$5C,$5C,$5C,$B1,$06,$5C,$B1,$04  ; $66FB
    db $65,$66,$66,$66,$B1,$01,$66,$66,$66,$66,$B1,$02,$66,$63,$66,$B1  ; $670B
    db $04,$63,$B1,$02,$5E,$61,$5C,$00,$D2,$CF,$B1,$04,$80,$80,$80,$B1  ; $671B
    db $02,$80,$80,$B1,$04,$80,$80,$B1,$02,$80,$B1,$01,$80,$80,$B1,$02  ; $672B
    db $80,$80,$B1,$04,$80,$80,$80,$B1,$02,$80,$80,$B1,$04,$80,$80,$B1  ; $673B
    db $02,$80,$B1,$01,$80,$80,$B1,$02,$80,$80,$00,$D1,$41,$CE,$B1,$06  ; $674B
    db $7D,$B1,$01,$76,$79,$B1,$04,$7D,$82,$B1,$03,$80,$B1,$01,$7B,$B1  ; $675B
    db $0C,$7B,$B1,$06,$76,$B1,$01,$79,$78,$B1,$04,$76,$74,$B1,$03,$76  ; $676B
    db $B1,$01,$6F,$B1,$04,$76,$B1,$02,$78,$79,$71,$76,$00,$D3,$CC,$B1  ; $677B
    db $04,$5E,$5E,$5E,$B1,$01,$5E,$5E,$5E,$5E,$B1,$02,$5C,$5C,$5C,$B1  ; $678B
    db $06,$5C,$B1,$04,$65,$66,$66,$66,$B1,$01,$66,$66,$66,$66,$B1,$02  ; $679B
    db $66,$63,$66,$B1,$04,$63,$B1,$02,$5E,$61,$5C,$00,$D2,$CF,$B1,$04  ; $67AB
    db $80,$80,$80,$B1,$02,$80,$80,$80,$B1,$01,$80,$80,$B1,$02,$80,$B1  ; $67BB
    db $01,$80,$80,$B1,$02,$80,$B1,$01,$80,$80,$B1,$02,$80,$80,$B1,$04  ; $67CB
    db $80,$80,$80,$B1,$02,$80,$80,$B1,$04,$80,$80,$B1,$02,$80,$B1,$01  ; $67DB
    db $80,$80,$B1,$02,$80,$80,$00,$D1,$41,$CE,$B1,$06,$82,$B1,$01,$7D  ; $67EB
    db $84,$B1,$04,$85,$89,$B1,$03,$84,$B1,$01,$85,$B1,$02,$84,$80,$B1  ; $67FB
    db $04,$7D,$89,$B1,$06,$82,$B1,$01,$85,$84,$B1,$04,$82,$CD,$B1,$02  ; $680B
    db $8C,$90,$B1,$01,$91,$CA,$D0,$CD,$B1,$02,$8E,$B1,$01,$90,$CA,$D0  ; $681B
    db $CD,$B1,$02,$8C,$B1,$01,$8E,$CA,$D0,$CD,$B1,$02,$87,$B1,$01,$89  ; $682B
    db $CA,$D0,$CD,$B1,$02,$82,$00,$1E,$00,$2E,$06,$40,$CC,$B1,$03,$5E  ; $683B
    db $B0,$B1,$01,$C0,$BF,$00,$2E,$B1,$03,$5E,$B0,$B1,$01,$D0,$BF,$00  ; $684B
    db $2E,$B1,$03,$5E,$B0,$B1,$01,$D0,$BF,$00,$2E,$5E,$5E,$5E,$5E,$BF  ; $685B
    db $00,$34,$5C,$B0,$D0,$BF,$00,$34,$5C,$B0,$D0,$BF,$00,$34,$5C,$B0  ; $686B
    db $D0,$BF,$00,$34,$B1,$05,$5C,$B0,$B1,$01,$D0,$BF,$00,$3E,$B1,$03  ; $687B
    db $65,$B0,$B1,$01,$D0,$BF,$00,$3B,$B1,$03,$66,$B0,$B1,$01,$D0,$BF  ; $688B
    db $00,$3B,$B1,$03,$66,$B0,$B1,$01,$D0,$BF,$00,$3B,$B1,$03,$66,$B0  ; $689B
    db $B1,$01,$D0,$BF,$00,$3B,$66,$66,$66,$66,$66,$B0,$D0,$BF,$00,$46  ; $68AB
    db $63,$B0,$D0,$BF,$00,$3B,$66,$B0,$D0,$BF,$00,$46,$B1,$03,$63,$B0  ; $68BB
    db $B1,$01,$D0,$BF,$00,$2E,$5E,$B0,$D0,$BF,$00,$4E,$61,$B0,$D0,$BF  ; $68CB
    db $00,$34,$5C,$B0,$D0,$00,$D6,$CF,$B1,$01,$80,$D8,$CC,$80,$80,$80  ; $68DB
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$D6,$CF,$80,$D8,$CC,$80,$80,$80  ; $68EB
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$D6,$CF,$80,$D8,$CC,$80,$80,$80  ; $68FB
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$D6,$CF,$80,$D8,$CC,$80,$80,$80  ; $690B
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$D6,$CF,$80,$D8,$CC,$80,$80,$80  ; $691B
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$D6,$CF,$80,$D8,$CC,$80,$80,$80  ; $692B
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$D6,$CF,$80,$D8,$CC,$80,$80,$80  ; $693B
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$D6,$CF,$80,$D8,$CC,$80,$80,$80  ; $694B
    db $D7,$CF,$80,$D8,$CC,$80,$80,$80,$00,$F2,$0A,$CC,$B1,$10,$76,$43  ; $695B
    db $74,$44,$7E,$45,$7B,$00,$1E,$00,$2E,$06,$40,$CF,$B1,$03,$5E,$B0  ; $696B
    db $B1,$01,$C0,$BF,$00,$2E,$B1,$03,$5E,$B0,$B1,$01,$D0,$BF,$00,$2E  ; $697B
    db $B1,$03,$5E,$B0,$B1,$01,$D0,$BF,$00,$2E,$5E,$5E,$5E,$5E,$BF,$00  ; $698B
    db $29,$60,$B0,$D0,$BF,$00,$29,$60,$B0,$D0,$BF,$00,$29,$60,$B0,$D0  ; $699B
    db $BF,$00,$29,$B1,$05,$60,$B0,$B1,$01,$D0,$BF,$00,$23,$B1,$03,$63  ; $69AB
    db $B0,$B1,$01,$D0,$BF,$00,$3A,$B1,$03,$5A,$B0,$B1,$01,$D0,$BF,$00  ; $69BB
    db $3A,$B1,$03,$5A,$B0,$B1,$01,$D0,$BF,$00,$3A,$B1,$03,$5A,$B0,$B1  ; $69CB
    db $01,$D0,$BF,$00,$3A,$5A,$5A,$5A,$5A,$5A,$B0,$D0,$BF,$00,$3F,$59  ; $69DB
    db $B0,$D0,$BF,$00,$3A,$5A,$B0,$D0,$BF,$00,$3F,$B1,$03,$59,$B0,$B1  ; $69EB
    db $01,$D0,$BF,$00,$4E,$55,$B0,$D0,$BF,$00,$3F,$59,$B0,$D0,$BF,$00  ; $69FB
    db $2F,$52,$B0,$D0,$00,$D1,$41,$CE,$B1,$01,$7D,$82,$84,$B1,$03,$85  ; $6A0B
    db $B1,$01,$76,$79,$7D,$B1,$03,$84,$B1,$01,$82,$B1,$03,$80,$80,$B1  ; $6A1B
    db $01,$7B,$B1,$04,$7B,$B1,$01,$87,$84,$85,$82,$84,$80,$82,$7D,$B1  ; $6A2B
    db $03,$7D,$B1,$01,$7B,$B1,$08,$7D,$B1,$02,$7D,$82,$B1,$04,$80,$B1  ; $6A3B
    db $01,$84,$B1,$02,$82,$85,$84,$80,$B1,$01,$82,$B1,$02,$7D,$00,$D1  ; $6A4B
    db $41,$CE,$B1,$02,$82,$84,$85,$B1,$01,$87,$B1,$02,$89,$8C,$B1,$03  ; $6A5B
    db $89,$B1,$02,$8E,$B1,$04,$8C,$B1,$01,$90,$B1,$02,$91,$B1,$03,$90  ; $6A6B
    db $B1,$02,$8C,$8E,$89,$B1,$04,$95,$B1,$01,$89,$B1,$02,$87,$B1,$05  ; $6A7B
    db $89,$B1,$01,$87,$B1,$02,$85,$B1,$05,$87,$B1,$01,$85,$B1,$02,$84  ; $6A8B
    db $B1,$04,$85,$B1,$01,$82,$B1,$02,$80,$82,$00,$1E,$00,$2F,$14,$40  ; $6A9B
    db $CD,$B1,$10,$5E,$BF,$00,$27,$B1,$0C,$61,$BF,$00,$1F,$B1,$04,$65  ; $6AAB
    db $BF,$00,$23,$B1,$10,$63,$BF,$00,$1D,$B1,$08,$66,$BF,$00,$1A,$68  ; $6ABB
    db $00,$F0,$14,$CD,$B1,$08,$7D,$CC,$B1,$01,$D0,$CB,$D0,$CA,$D0,$C9  ; $6ACB
    db $D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$CD,$B1,$08,$74,$CC,$B1,$01  ; $6ADB
    db $D0,$CB,$D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$CD  ; $6AEB
    db $B1,$08,$76,$CC,$B1,$01,$D0,$CB,$D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7  ; $6AFB
    db $D0,$C6,$D0,$C5,$D0,$CD,$B1,$08,$79,$CC,$B1,$01,$78,$CB,$D0,$CA  ; $6B0B
    db $D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$00,$F0,$14,$CD,$B1  ; $6B1B
    db $01,$82,$CC,$D0,$CD,$80,$CC,$D0,$CD,$84,$CC,$D0,$CD,$82,$CC,$D0  ; $6B2B
    db $CB,$D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$C4,$D0  ; $6B3B
    db $CD,$87,$CC,$D0,$CD,$82,$CC,$D0,$CD,$87,$CC,$D0,$CD,$89,$CC,$D0  ; $6B4B
    db $CB,$D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$C4,$D0  ; $6B5B
    db $CD,$89,$CC,$D0,$CD,$85,$CC,$D0,$CD,$87,$CC,$D0,$CB,$82,$CA,$D0  ; $6B6B
    db $C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$C4,$D0,$C3,$D0,$C2,$D0  ; $6B7B
    db $CD,$87,$CC,$D0,$CD,$85,$CC,$D0,$CD,$87,$CC,$D0,$CD,$85,$CC,$D0  ; $6B8B
    db $CD,$84,$CC,$D0,$CD,$82,$CC,$D0,$CD,$84,$CC,$D0,$CD,$80,$CC,$D0  ; $6B9B
    db $00,$F0,$14,$CD,$B1,$08,$7D,$CC,$B1,$01,$D0,$CB,$D0,$CA,$D0,$C9  ; $6BAB
    db $D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$CD,$B1,$08,$74,$CC,$B1,$01  ; $6BBB
    db $D0,$CB,$D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$CD  ; $6BCB
    db $B1,$08,$76,$CC,$B1,$01,$D0,$CB,$D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7  ; $6BDB
    db $D0,$C6,$D0,$C5,$D0,$CD,$B1,$08,$79,$78,$00,$F0,$14,$CD,$B1,$01  ; $6BEB
    db $82,$CC,$D0,$CD,$80,$CC,$D0,$CD,$7B,$CC,$D0,$CD,$7D,$CC,$D0,$CB  ; $6BFB
    db $D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$C4,$D0,$CD  ; $6C0B
    db $87,$CC,$D0,$CD,$89,$CC,$D0,$CD,$84,$CC,$D0,$CD,$85,$CC,$D0,$CB  ; $6C1B
    db $D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$C4,$D0,$CD  ; $6C2B
    db $89,$CC,$D0,$CD,$8C,$CC,$D0,$CD,$87,$CC,$D0,$CD,$8E,$CC,$D0,$CB  ; $6C3B
    db $D0,$CA,$D0,$C9,$D0,$C8,$D0,$C7,$D0,$C6,$D0,$C5,$D0,$C4,$D0,$CD  ; $6C4B
    db $8E,$CC,$D0,$CD,$8C,$CC,$D0,$CD,$8E,$CC,$D0,$CD,$90,$CC,$D0,$CD  ; $6C5B
    db $91,$CC,$D0,$CD,$8C,$CC,$D0,$CD,$8E,$CC,$D0,$CD,$89,$CC,$D0,$00  ; $6C6B
    db $1E,$00,$2E,$06,$40,$CF,$B1,$10,$5E,$C0,$00,$D6,$B1,$10,$80,$FF  ; $6C7B
    db $12,$CF,$38,$B1,$02,$80,$39,$D0,$3A,$D0,$3B,$D0,$3C,$D0,$3D,$D0  ; $6C8B
    db $3E,$D0,$3F,$B1,$01,$D0,$20,$C0,$00,$F2,$02,$CF,$B1,$10,$82,$76  ; $6C9B
    db $00,$1F,$20,$00,$8E,$00,$00,$00,$8E,$00,$00,$00,$8E,$00,$00,$00  ; $6CAB
    db $8E,$00,$00,$00,$8D,$00,$00,$00,$8D,$00,$00,$00,$8C,$00,$00,$00  ; $6CBB
    db $8C,$00,$00,$00,$8C,$00,$00,$00,$8B,$00,$00,$00,$8B,$00,$00,$00  ; $6CCB
    db $8A,$00,$00,$00,$8A,$00,$00,$00,$89,$FE,$FF,$00,$89,$FC,$FF,$00  ; $6CDB
    db $88,$FE,$FF,$00,$88,$00,$00,$00,$87,$02,$00,$00,$87,$04,$00,$00  ; $6CEB
    db $86,$02,$00,$00,$86,$00,$00,$00,$85,$FE,$FF,$00,$85,$FC,$FF,$00  ; $6CFB
    db $84,$FE,$FF,$00,$84,$00,$00,$00,$83,$02,$00,$00,$83,$04,$00,$00  ; $6D0B
    db $82,$02,$00,$00,$81,$00,$00,$00,$80,$00,$00,$00,$80,$00,$00,$00  ; $6D1B
    db $00,$00,$00,$04,$05,$01,$0E,$80,$00,$01,$0E,$00,$01,$01,$0D,$80  ; $6D2B
    db $01,$03,$1C,$00,$00,$00,$90,$00,$00,$09,$0A,$00,$8E,$00,$00,$00  ; $6D3B
    db $8D,$00,$00,$00,$8C,$00,$00,$00,$8A,$00,$00,$00,$8A,$00,$00,$00  ; $6D4B
    db $8A,$00,$00,$00,$8A,$00,$00,$00,$8A,$00,$00,$00,$8A,$00,$00,$80  ; $6D5B
    db $8A,$00,$00,$00,$02,$00,$1A,$00,$00,$80,$1A,$00,$00,$00,$10,$01  ; $6D6B
    db $8E,$00,$00,$03,$8E,$00,$00,$05,$8E,$00,$00,$07,$8E,$00,$00,$01  ; $6D7B
    db $8E,$00,$00,$01,$8E,$00,$00,$01,$8E,$00,$00,$01,$8E,$00,$00,$01  ; $6D8B
    db $8E,$00,$00,$01,$8E,$00,$00,$01,$8E,$00,$00,$01,$8E,$00,$00,$01  ; $6D9B
    db $8E,$00,$00,$07,$8E,$00,$00,$05,$8E,$00,$00,$83,$8E,$00,$00,$08  ; $6DAB
    db $09,$0E,$0F,$90,$01,$00,$8F,$E8,$03,$00,$8E,$DC,$05,$00,$8E,$C4  ; $6DBB
    db $09,$00,$8B,$20,$0B,$00,$08,$40,$0C,$00,$04,$00,$0E,$00,$02,$00  ; $6DCB
    db $0F,$00,$00,$00,$00,$0F,$10,$12,$0F,$00,$00,$18,$0E,$D0,$00,$1E  ; $6DDB
    db $0D,$80,$00,$18,$0C,$00,$01,$12,$0B,$80,$00,$00,$0A,$80,$01,$00  ; $6DEB
    db $09,$00,$01,$00,$08,$00,$02,$00,$07,$80,$01,$00,$06,$80,$02,$00  ; $6DFB
    db $05,$00,$02,$00,$05,$00,$03,$00,$04,$80,$02,$00,$03,$80,$03,$00  ; $6E0B
    db $02,$00,$03,$00,$01,$00,$04,$0E,$0F,$00,$0E,$29,$FE,$00,$1B,$00  ; $6E1B
    db $00,$00,$19,$00,$00,$00,$97,$00,$00,$00,$96,$00,$00,$00,$95,$00  ; $6E2B
    db $00,$00,$95,$00,$00,$00,$94,$00,$00,$00,$93,$00,$00,$00,$93,$00  ; $6E3B
    db $00,$00,$93,$00,$00,$00,$92,$00,$00,$00,$92,$00,$00,$00,$91,$00  ; $6E4B
    db $00,$00,$80,$00,$00,$06,$0A,$13,$0F,$60,$00,$01,$0C,$00,$01,$0D  ; $6E5B
    db $1E,$00,$00,$01,$0B,$00,$00,$07,$1D,$00,$00,$01,$0A,$00,$00,$05  ; $6E6B
    db $1C,$00,$00,$01,$09,$00,$00,$03,$1C,$00,$00,$81,$09,$00,$00,$2F  ; $6E7B
    db $35,$00,$8B,$00,$00,$00,$8C,$00,$00,$00,$8C,$00,$00,$00,$8D,$00  ; $6E8B
    db $00,$00,$8E,$00,$00,$00,$8E,$00,$00,$00,$8E,$00,$00,$00,$8E,$00  ; $6E9B
    db $00,$00,$8E,$00,$00,$00,$8E,$00,$00,$00,$8E,$FE,$FF,$00,$8E,$00  ; $6EAB
    db $00,$00,$8D,$00,$00,$00,$8D,$02,$00,$00,$8C,$00,$00,$00,$8C,$00  ; $6EBB
    db $00,$00,$8C,$FE,$FF,$00,$8B,$00,$00,$00,$8B,$02,$00,$00,$8A,$00  ; $6ECB
    db $00,$00,$89,$FD,$FF,$00,$89,$00,$00,$00,$8A,$03,$00,$00,$89,$00  ; $6EDB
    db $00,$00,$89,$FD,$FF,$00,$89,$FD,$FF,$00,$89,$00,$00,$00,$89,$00  ; $6EEB
    db $00,$00,$89,$03,$00,$00,$89,$03,$00,$00,$89,$00,$00,$00,$89,$00  ; $6EFB
    db $00,$00,$89,$02,$00,$00,$89,$02,$00,$00,$89,$00,$00,$00,$89,$FD  ; $6F0B
    db $FF,$00,$89,$FD,$FF,$00,$89,$00,$00,$00,$89,$03,$00,$00,$89,$03  ; $6F1B
    db $00,$00,$89,$00,$00,$00,$88,$FD,$FF,$00,$88,$FD,$FF,$00,$88,$00  ; $6F2B
    db $00,$00,$88,$03,$00,$00,$88,$03,$00,$00,$88,$00,$00,$00,$88,$FD  ; $6F3B
    db $FF,$00,$88,$FD,$FF,$00,$88,$00,$00,$00,$88,$03,$00,$00,$88,$03  ; $6F4B
    db $00,$00,$88,$00,$00,$00,$01,$00,$02,$03,$00,$0C,$00,$00,$04,$00  ; $6F5B
    db $03,$07,$0C,$00,$04,$00,$04,$07,$0C,$00,$04,$00,$04,$09,$0C,$00  ; $6F6B
    db $04,$00,$03,$07,$0C,$00,$01,$00  ; $6F7B

    ; Quantidade de efeitos. O diretório começa no byte seguinte.
BANCO_EFEITOS_AY:
    db $0C  ; $6F83

    ; Cada palavra soma um deslocamento ao endereço do seu byte alto.
DIRETORIO_EFEITOS_AY:
    dw EFEITO_PASSO - ($+1)
    dw EFEITO_PEGACORDA - ($+1)
    dw EFEITO_DESCECORDA - ($+1)
    dw EFEITO_PULO - ($+1)
    dw EFEITO_TESOURO - ($+1)
    dw EFEITO_CAINDO - ($+1)
    dw EFEITO_MORREU - ($+1)
    dw EFEITO_TELETYPE - ($+1)
    dw EFEITO_ELEVADOR - ($+1)
    dw EFEITO_ABREBURACO - ($+1)
    dw EFEITO_FECHABURACO - ($+1)
    dw EFEITO_PAREDEPISCANTE - ($+1)

    ; Dados e nomes dos 12 efeitos sonoros.
DADOS_EFEITOS_AY:
EFEITO_PASSO:
    db $68,$03,$0A,$19,$45,$14,$43,$10,$42,$0C,$D0,$20,$70,$61,$73,$73  ; $6F9C
    db $6F,$00  ; $6FAC

EFEITO_PEGACORDA:
    db $EA,$2A,$00,$00,$8A,$89,$89,$AA,$35,$00,$8A,$89,$89,$AA,$2A,$00  ; $6FAE
    db $8A,$89,$89,$AA,$35,$00,$8A,$89,$89,$A8,$2A,$00,$88,$AA,$23,$00  ; $6FBE
    db $8A,$8A,$8A,$8A,$A9,$24,$00,$89,$89,$89,$89,$A9,$23,$00,$89,$89  ; $6FCE
    db $89,$89,$A8,$24,$00,$88,$88,$88,$88,$A7,$23,$00,$87,$87,$87,$87  ; $6FDE
    db $A6,$24,$00,$86,$86,$86,$86,$86,$A5,$23,$00,$85,$85,$85,$85,$85  ; $6FEE
    db $A4,$24,$00,$84,$84,$84,$84,$84,$84,$A3,$23,$00,$83,$83,$83,$83  ; $6FFE
    db $83,$83,$A8,$01,$00,$D0,$20,$70,$65,$67,$61,$63,$6F,$72,$64,$61  ; $700E
    db $00  ; $701E

EFEITO_DESCECORDA:
    db $EA,$2A,$00,$00,$8A,$88,$88,$AA,$35,$00,$8A,$88,$88,$AA,$23,$00  ; $701F
    db $8A,$8A,$8A,$8A,$A8,$24,$00,$88,$88,$88,$88,$A7,$23,$00,$87,$87  ; $702F
    db $87,$87,$A6,$24,$00,$86,$86,$86,$86,$A5,$23,$00,$85,$85,$85,$85  ; $703F
    db $A4,$24,$00,$84,$84,$84,$84,$A3,$23,$00,$83,$83,$83,$83,$A8,$01  ; $704F
    db $00,$D0,$20,$64,$65,$73,$63,$65,$63,$6F,$72,$64,$61,$00  ; $705F

EFEITO_PULO:
    db $EC,$F0,$02,$02,$AB,$B0,$02,$AB,$F0,$02,$AB,$B0,$02,$AB,$80,$02  ; $706D
    db $AB,$50,$02,$AB,$38,$02,$AB,$20,$02,$AB,$08,$02,$AB,$F0,$01,$AA  ; $707D
    db $D8,$01,$AA,$C0,$01,$AA,$20,$02,$AA,$08,$02,$AA,$F0,$01,$A9,$D8  ; $708D
    db $01,$A8,$C0,$01,$A8,$A8,$01,$A7,$90,$01,$A7,$F0,$01,$A6,$D8,$01  ; $709D
    db $A5,$C0,$01,$A4,$A8,$01,$A4,$90,$01,$A2,$00,$00,$D0,$20,$70,$75  ; $70AD
    db $6C,$6F,$00  ; $70BD

EFEITO_TESOURO:
    db $EF,$C2,$00,$00,$8F,$AF,$61,$00,$8F,$AE,$23,$01,$8E,$AE,$C2,$00  ; $70C0
    db $8E,$AD,$61,$00,$8D,$AD,$23,$01,$8D,$AC,$C2,$00,$8C,$AC,$61,$00  ; $70D0
    db $8C,$AB,$23,$01,$8B,$AB,$C2,$00,$8B,$AA,$61,$00,$8A,$AA,$23,$01  ; $70E0
    db $8A,$A9,$C2,$00,$89,$A9,$61,$00,$89,$A8,$23,$01,$88,$A8,$C2,$00  ; $70F0
    db $88,$A7,$61,$00,$87,$A7,$23,$01,$87,$A6,$C2,$00,$86,$A6,$61,$00  ; $7100
    db $86,$A5,$23,$01,$85,$A5,$C2,$00,$85,$A4,$61,$00,$84,$A4,$23,$01  ; $7110
    db $84,$A3,$C2,$00,$83,$A3,$61,$00,$83,$A2,$23,$01,$82,$A2,$C2,$00  ; $7120
    db $82,$82,$81,$81,$81,$81,$D0,$20,$74,$65,$73,$6F,$75,$72,$6F,$00  ; $7130

EFEITO_CAINDO:
    db $E8,$78,$00,$00,$A9,$7A,$00,$A9,$7C,$00,$A9,$7E,$00,$A9,$80,$00  ; $7140
    db $A9,$82,$00,$A9,$84,$00,$A9,$86,$00,$A9,$88,$00,$A9,$8A,$00,$A9  ; $7150
    db $8C,$00,$A9,$8E,$00,$A9,$90,$00,$A9,$92,$00,$A9,$94,$00,$A9,$96  ; $7160
    db $00,$A9,$98,$00,$A9,$9A,$00,$A9,$9C,$00,$A9,$9E,$00,$A9,$A0,$00  ; $7170
    db $A9,$A2,$00,$A9,$A4,$00,$A9,$A6,$00,$A9,$A8,$00,$A9,$AA,$00,$A9  ; $7180
    db $AC,$00,$A9,$AE,$00,$A9,$AF,$00,$A9,$B0,$00,$A8,$B2,$00,$A7,$B4  ; $7190
    db $00,$A6,$B6,$00,$A5,$B8,$00,$A5,$BA,$00,$A4,$BC,$00,$A4,$BE,$00  ; $71A0
    db $A3,$C0,$00,$A3,$C2,$00,$A2,$C4,$00,$A2,$C6,$00,$A2,$C8,$00,$A1  ; $71B0
    db $CA,$00,$A1,$CD,$00,$A1,$CF,$00,$D0,$20,$63,$61,$69,$6E,$64,$6F  ; $71C0
    db $00  ; $71D0

EFEITO_MORREU:
    db $6F,$48,$00,$0E,$2F,$53,$00,$2F,$42,$00,$2F,$5D,$00,$2F,$38,$00  ; $71D1
    db $2F,$67,$00,$2F,$2E,$00,$2F,$71,$00,$2F,$6A,$00,$2F,$75,$00,$2E  ; $71E1
    db $64,$00,$2E,$7F,$00,$2E,$5A,$00,$2E,$89,$00,$2D,$50,$00,$2D,$93  ; $71F1
    db $00,$2D,$8C,$00,$2D,$97,$00,$2D,$86,$00,$2D,$A1,$00,$2D,$7C,$00  ; $7201
    db $2C,$AB,$00,$2C,$72,$00,$2C,$B5,$00,$2C,$AE,$00,$2C,$B9,$00,$2C  ; $7211
    db $A8,$00,$2C,$C3,$00,$2B,$9E,$00,$2B,$CD,$00,$2B,$94,$00,$2B,$D7  ; $7221
    db $00,$2B,$D0,$00,$2B,$DB,$00,$2B,$CA,$00,$2B,$E5,$00,$2B,$C0,$00  ; $7231
    db $2B,$EF,$00,$2B,$B6,$00,$2B,$F9,$00,$2A,$F2,$00,$2A,$FD,$00,$2A  ; $7241
    db $EC,$00,$2A,$07,$01,$2A,$E2,$00,$2A,$11,$01,$2A,$D8,$00,$2A,$1B  ; $7251
    db $01,$2A,$14,$01,$2A,$1F,$01,$2A,$0E,$01,$2A,$29,$01,$29,$04,$01  ; $7261
    db $29,$33,$01,$29,$FA,$00,$29,$3D,$01,$29,$36,$01,$29,$41,$01,$29  ; $7271
    db $30,$01,$29,$4B,$01,$29,$26,$01,$29,$55,$01,$29,$1C,$01,$29,$5F  ; $7281
    db $01,$28,$58,$01,$28,$63,$01,$28,$52,$01,$28,$6D,$01,$28,$48,$01  ; $7291
    db $28,$77,$01,$28,$3E,$01,$28,$81,$01,$28,$7A,$01,$28,$85,$01,$28  ; $72A1
    db $74,$01,$28,$8F,$01,$27,$6A,$01,$27,$99,$01,$27,$60,$01,$27,$A3  ; $72B1
    db $01,$27,$9C,$01,$27,$A7,$01,$27,$96,$01,$27,$B1,$01,$27,$8C,$01  ; $72C1
    db $27,$BB,$01,$27,$82,$01,$27,$C5,$01,$27,$BE,$01,$27,$C9,$01,$27  ; $72D1
    db $B8,$01,$27,$D3,$01,$27,$AE,$01,$27,$DD,$01,$27,$A4,$01,$27,$E7  ; $72E1
    db $01,$27,$E0,$01,$27,$EB,$01,$26,$DA,$01,$D0,$20,$6D,$6F,$72,$72  ; $72F1
    db $65,$75,$00  ; $7301

EFEITO_TELETYPE:
    db $6F,$03,$0A,$19,$48,$13,$45,$1A,$6F,$F0,$05,$10,$45,$0C,$D0,$20  ; $7304
    db $74,$65,$6C,$65,$74,$79,$70,$65,$00  ; $7314

EFEITO_ELEVADOR:
    db $EA,$62,$0B,$00,$AD,$7C,$0B,$AC,$88,$0B,$AA,$56,$0B,$A9,$49,$0B  ; $731D
    db $AB,$62,$0B,$8D,$8D,$8B,$89,$8A,$AC,$6F,$0B,$AD,$7C,$0B,$8B,$89  ; $732D
    db $AA,$88,$0B,$AC,$7C,$0B,$8D,$8D,$8C,$8A,$A9,$95,$0B,$AB,$AE,$0B  ; $733D
    db $8C,$AD,$D4,$0B,$AD,$ED,$0B,$8B,$A9,$D4,$0B,$89,$AC,$7C,$0B,$AD  ; $734D
    db $95,$0B,$AD,$AE,$0B,$8C,$8A,$89,$8A,$8C,$8E,$AE,$95,$0B,$8E,$AC  ; $735D
    db $88,$0B,$8A,$A9,$7C,$0B,$AB,$6F,$0B,$8C,$8D,$8C,$8B,$AA,$7C,$0B  ; $736D
    db $AA,$A1,$0B,$8B,$8D,$AE,$7C,$0B,$8E,$AD,$88,$0B,$AC,$A1,$0B,$AB  ; $737D
    db $D4,$0B,$AA,$BA,$0B,$AC,$AE,$0B,$AD,$A1,$0B,$8C,$AA,$AE,$0B,$A8  ; $738D
    db $C7,$0B,$86,$84,$82,$D0,$20,$65,$6C,$65,$76,$61,$64,$6F,$72,$00  ; $739D

EFEITO_ABREBURACO:
    db $61,$5C,$07,$1F,$22,$11,$07,$22,$F8,$06,$23,$D2,$06,$64,$AC,$06  ; $73AD
    db $1D,$64,$54,$06,$1C,$24,$3B,$06,$66,$FC,$05,$1A,$27,$CA,$05,$67  ; $73BD
    db $7F,$05,$19,$28,$27,$05,$28,$0E,$05,$68,$CF,$04,$18,$69,$83,$04  ; $73CD
    db $17,$69,$1F,$04,$16,$6A,$D4,$03,$15,$6A,$A1,$03,$14,$2A,$7C,$03  ; $73DD
    db $2A,$30,$03,$2A,$FE,$02,$2B,$F1,$02,$6B,$BF,$02,$13,$6C,$80,$02  ; $73ED
    db $12,$2D,$41,$02,$4D,$11,$6D,$35,$02,$10,$6C,$03,$02,$0F,$6B,$DD  ; $73FD
    db $01,$0E,$6B,$B7,$01,$0D,$69,$6C,$01,$0C,$28,$46,$01,$46,$0A,$66  ; $740D
    db $2D,$01,$09,$65,$FB,$00,$07,$65,$E2,$00,$05,$65,$C9,$00,$03,$24  ; $741D
    db $A3,$00,$43,$02,$D0,$20,$61,$62,$72,$65,$62,$75,$72,$61,$63,$6F  ; $742D
    db $00  ; $743D

EFEITO_FECHABURACO:
    db $61,$A3,$00,$02,$42,$03,$22,$C9,$00,$63,$E2,$00,$05,$64,$FB,$00  ; $743E
    db $07,$64,$2D,$01,$09,$64,$46,$01,$0A,$46,$0C,$27,$6C,$01,$67,$B7  ; $744E
    db $01,$0D,$68,$DD,$01,$0E,$68,$03,$02,$0F,$68,$35,$02,$10,$69,$41  ; $745E
    db $02,$11,$49,$12,$2A,$80,$02,$6A,$BF,$02,$13,$6A,$F1,$02,$14,$2A  ; $746E
    db $FE,$02,$2A,$30,$03,$2B,$7C,$03,$2B,$A1,$03,$6C,$D4,$03,$15,$6D  ; $747E
    db $1F,$04,$16,$6D,$83,$04,$17,$6D,$9D,$04,$18,$6C,$0E,$05,$19,$2B  ; $748E
    db $27,$05,$2B,$7E,$05,$69,$CA,$05,$1A,$28,$FC,$05,$66,$3B,$06,$1C  ; $749E
    db $26,$54,$06,$65,$AC,$06,$1D,$65,$D2,$06,$1F,$25,$F8,$06,$24,$11  ; $74AE
    db $07,$23,$5C,$07,$D0,$20,$66,$65,$63,$68,$61,$62,$75,$72,$61,$63  ; $74BE
    db $6F,$00  ; $74CE

EFEITO_PAREDEPISCANTE:
    db $E9,$75,$07,$00,$39,$00,$00,$A9,$75,$07,$39,$00,$00,$D0,$20,$70  ; $74D0
    db $61,$72,$65,$64,$65,$70,$69,$73,$63,$61,$6E,$74,$65,$00  ; $74E0

; D_FILE do snapshot. A tela de abertura contém 24 linhas de 32 células.
    ASSERT $ == $74EE

    ; Imagem de vídeo de 793 bytes embutida na linha 0 REM.
TELA_INICIAL_D_FILE:
    db $76  ; NEWLINE anterior à primeira linha de vídeo
    db $83,$83,$83,$00,$00,$04,$00,$83,$83,$83,$83,$04,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$83,$83,$00,$00,$00,$00,$00,$76  ; linha de vídeo 01
    db $80,$80,$80,$82,$85,$80,$02,$80,$80,$80,$80,$07,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$06,$00,$00,$86,$00,$00,$00,$00,$76  ; linha de vídeo 02
    db $00,$00,$80,$07,$85,$80,$00,$00,$85,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$00,$00,$00,$00,$05,$00,$00,$00,$76  ; linha de vídeo 03
    db $80,$80,$80,$04,$85,$80,$00,$00,$85,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$00,$00,$00,$00,$05,$00,$00,$00,$76  ; linha de vídeo 04
    db $00,$00,$80,$80,$85,$80,$00,$00,$85,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$86,$00,$00,$06,$00,$00,$00,$00,$76  ; linha de vídeo 05
    db $80,$80,$80,$07,$85,$80,$00,$00,$85,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$07,$84,$00,$00,$00,$00,$00,$76  ; linha de vídeo 06
    db $03,$03,$03,$00,$00,$01,$00,$00,$00,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$05,$85,$00,$00,$00,$00,$00,$76  ; linha de vídeo 07
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$05,$85,$00,$00,$00,$00,$00,$76  ; linha de vídeo 08
    db $87,$04,$00,$87,$04,$00,$00,$00,$83,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$03,$03,$03,$05,$85,$03,$03,$03,$05,$00,$76  ; linha de vídeo 09
    db $05,$85,$00,$05,$85,$00,$00,$85,$80,$05,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$05,$00,$00,$06,$83,$83,$86,$00,$00,$85,$00,$76  ; linha de vídeo 10
    db $05,$00,$86,$05,$85,$00,$00,$00,$84,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$00,$08,$00,$86,$83,$83,$06,$00,$08,$00,$05,$76  ; linha de vídeo 11
    db $05,$00,$00,$00,$85,$00,$85,$82,$02,$80,$05,$00,$00,$83,$83,$83,$04,$00,$00,$00,$82,$83,$83,$83,$83,$83,$83,$83,$83,$83,$83,$81,$76  ; linha de vídeo 12
    db $05,$85,$86,$00,$85,$00,$80,$80,$82,$80,$82,$87,$03,$00,$83,$00,$02,$83,$00,$00,$05,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$76  ; linha de vídeo 13
    db $05,$85,$00,$05,$85,$85,$80,$07,$03,$80,$80,$00,$03,$03,$00,$05,$00,$00,$86,$00,$05,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$76  ; linha de vídeo 14
    db $02,$01,$00,$02,$02,$04,$03,$00,$00,$02,$01,$00,$87,$83,$03,$00,$87,$83,$06,$00,$05,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$76  ; linha de vídeo 15
    db $00,$00,$00,$00,$00,$86,$83,$83,$83,$83,$83,$83,$01,$00,$00,$00,$05,$00,$00,$00,$05,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$85,$76  ; linha de vídeo 16
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$02,$03,$04,$00,$03,$03,$03,$03,$03,$03,$07,$03,$03,$03,$03,$03,$76  ; linha de vídeo 17
    db $00,$00,$87,$83,$83,$83,$83,$04,$00,$04,$00,$00,$83,$83,$04,$00,$00,$87,$01,$00,$87,$83,$00,$00,$00,$00,$05,$00,$87,$03,$04,$00,$76  ; linha de vídeo 18
    db $00,$87,$80,$80,$80,$80,$80,$80,$85,$80,$00,$81,$80,$80,$07,$00,$00,$02,$83,$83,$01,$00,$05,$00,$00,$00,$02,$03,$01,$87,$01,$00,$76  ; linha de vídeo 19
    db $00,$81,$80,$01,$80,$07,$85,$80,$85,$80,$87,$80,$07,$00,$00,$00,$00,$00,$00,$00,$00,$00,$02,$83,$83,$83,$83,$83,$03,$01,$00,$00,$76  ; linha de vídeo 20
    db $00,$80,$07,$00,$80,$05,$85,$80,$85,$80,$85,$80,$05,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76  ; linha de vídeo 21
    db $85,$80,$05,$00,$80,$05,$85,$80,$85,$80,$02,$80,$82,$00,$00,$00,$00,$38,$00,$34,$00,$2B,$00,$39,$00,$3C,$00,$26,$00,$37,$00,$2A,$76  ; linha de vídeo 22
    db $80,$80,$00,$00,$80,$05,$85,$80,$85,$80,$00,$84,$80,$80,$82,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76  ; linha de vídeo 23
    db $02,$01,$00,$00,$02,$00,$00,$01,$00,$01,$00,$00,$03,$03,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$10,$28,$11,$1E,$1C,$1D,$25,$76  ; linha de vídeo 24

DADOS_APOS_TELA_INICIAL:
    db $DD,$D2,$88,$83,$3B,$03,$50,$41,$DD,$D2,$88,$83,$4C,$00,$9C,$D2  ; $7807
    db $00,$00,$00,$00,$DD,$D2,$88,$83,$C9,$D3,$41,$50,$DD,$D2,$88,$83  ; $7817
    db $00,$03,$55,$51,$DD,$F2,$88,$03,$3B,$83,$54,$51,$DD,$D2,$88,$83  ; $7827
    db $30,$03,$50,$41,$DD,$D2,$88,$83,$3B,$00,$55,$51,$DD,$D2,$88,$83  ; $7837
    db $AD,$91,$05,$10,$DD,$D2,$88,$83,$30,$03,$55,$51,$DD,$F2,$88,$03  ; $7847
    db $3B,$83,$54,$51,$D0,$00,$CD,$D2,$75,$51,$50,$00,$DD,$D2,$88,$83  ; $7857
    db $C9,$D2,$41,$51,$55,$01,$25,$45,$1D,$5D,$45,$25,$C9,$6B,$66,$6B  ; $7867
    db $58,$63,$64,$5C,$65,$6B,$5C,$32,$5B,$5C,$6A,$5C,$65,$5F,$58,$5B  ; $7877
    db $66,$FF,$5C,$32,$67,$69,$66,$5E,$69,$58,$64,$58,$5B,$66,$32,$67  ; $7887
    db $66,$69,$FF,$EB,$D8,$D8,$ED,$DB,$E3,$DC,$E0,$EC,$EA,$B2,$B2,$DA  ; $7897
    db $D8,$EC,$DB,$E9,$B2,$E0,$D8,$E5,$DE,$FF,$32,$5A,$66,$64,$58,$65  ; $78A7
    db $5B,$66,$6A,$40,$32,$61,$66,$70,$6A,$6B,$60,$5A,$62,$32,$66,$6C  ; $78B7
    db $32,$6B,$5C,$5A,$63,$58,$5B,$66,$32,$32,$32,$35,$07,$32,$16,$32  ; $78C7
    db $32,$45,$53,$44,$32,$5C,$6A,$68,$6C,$5C,$69,$5B,$58,$32,$03,$45  ; $78D7
    db $56,$44,$32,$5B,$60,$69,$5C,$60,$6B,$58,$32,$02,$45,$4E,$44,$32  ; $78E7
    db $67,$6C,$63,$58,$69,$32,$03,$45,$54,$44,$32,$5B,$5C,$6A,$5A,$5C  ; $78F7
    db $32,$5B,$58,$32,$5A,$66,$69,$5B,$58,$32,$32,$1F,$32,$06,$6B,$60  ; $7907
    db $67,$66,$6A,$32,$5B,$5C,$32,$6B,$5C,$6A,$66,$6C,$69,$66,$6A,$32  ; $7917
    db $07,$32,$06,$35,$10,$32,$07,$B3,$35,$B4,$32,$64,$66,$5C,$5B,$58  ; $7927
    db $32,$5B,$5C,$32,$05,$35,$B2,$35,$32,$6A,$58,$5A,$66,$32,$5B,$5C  ; $7937
    db $32,$02,$37,$3F,$B7,$32,$67,$69,$58,$6B,$58,$32,$08,$B3,$BF,$B4  ; $7947
    db $32,$5B,$60,$65,$5F,$5C,$60,$69,$66,$32,$32,$B6,$B5,$39,$32,$42  ; $7957
    db $4F,$4E,$02,$32,$67,$6B,$6A,$43,$32,$03,$B6,$BF,$39,$32,$42,$50  ; $7967
    db $4E,$02,$32,$67,$6B,$6A,$43,$32,$05,$4A,$32,$18,$BC,$02,$32,$59  ; $7977
    db $58,$6C,$32,$4A,$32,$08,$B9,$BF,$36,$32,$64,$66,$5C,$5B,$58,$32  ; $7987
    db $5B,$5C,$32,$32,$BF,$02,$32,$5B,$5C,$32,$61,$66,$60,$58,$6A,$32  ; $7997
    db $05,$BF,$32,$BF,$32,$66,$6C,$69,$66,$32,$05,$BB,$02,$32,$42,$51  ; $79A7
    db $4E,$02,$32,$67,$6B,$6A,$43,$32,$03,$34,$BF,$33,$32,$42,$52,$4E  ; $79B7
    db $02,$32,$67,$6B,$6A,$43,$32,$16,$4A,$32,$07,$BF,$32,$BF,$32,$64  ; $79C7
    db $5C,$5B,$58,$63,$5F,$58,$66,$32,$5B,$5C,$32,$02,$BF,$35,$BF,$32  ; $79D7
    db $5A,$5C,$5B,$6C,$63,$58,$32,$03,$32,$BF,$32,$32,$59,$69,$60,$63  ; $79E7
    db $5F,$58,$65,$6B,$5C,$6A,$32,$03,$BF,$B2,$BF,$32,$6D,$58,$63,$60  ; $79F7
    db $66,$6A,$58,$32,$02,$BF,$32,$BF,$32,$42,$53,$4E,$02,$32,$67,$6B  ; $7A07
    db $6A,$43,$32,$03,$BF,$B5,$BF,$32,$42,$54,$4E,$02,$32,$67,$6B,$6A  ; $7A17
    db $43,$32,$1F,$B3,$BF,$B4,$32,$58,$69,$5A,$58,$32,$67,$69,$5C,$48  ; $7A27
    db $32,$32,$37,$67,$58,$69,$58,$32,$3D,$67,$5C,$5E,$58,$69,$3D,$32  ; $7A37
    db $32,$6C,$64,$BF,$02,$32,$5A,$60,$66,$6A,$58,$32,$05,$37,$6B,$5C  ; $7A47
    db $6A,$66,$6C,$69,$66,$4C,$59,$58,$6A,$6B,$58,$32,$60,$69,$BF,$02  ; $7A57
    db $32,$42,$55,$4E,$02,$32,$67,$6B,$6A,$43,$32,$37,$5C,$64,$32,$6A  ; $7A67
    db $6C,$58,$32,$32,$5B,$60,$69,$5C,$5A,$58,$66,$4D,$32,$1F,$32,$67  ; $7A77
    db $69,$5C,$6A,$6A,$60,$66,$65,$5C,$32,$6C,$64,$58,$32,$6B,$5C,$5A  ; $7A87
    db $63,$58,$32,$67,$58,$69,$58,$32,$61,$66,$5E,$58,$69,$32,$FF  ; $7A97

; Rodapé, quadros do protagonista e demais dados de jogo.
    ASSERT $ == $7AA6

    ; Mesmo rodapé do original em $4997.
DADOS_RODAPE:
    db $E7,$E6,$E5,$EB,$E6,$EA,$B2,$CE,$CE,$CE,$CE,$CE,$CE,$B2,$B2,$EB  ; $7AA6
    db $DC,$E3,$D8,$B2,$CE,$CE,$CF,$B2,$B2,$ED,$E0,$DB,$D8,$EA,$B2,$D7  ; $7AB6
    db $FF  ; $7AC6

    ; Kid K. Sador. Gráficos em pé, corda, trajetórias de pulo e gráficos de morte.
    ; Cabeça e braço, seguidos de três quadros de pernas.
PERSONAGEM_DIREITA:
DADOS_DO_PROTAGONISTA:
    db $85,$9B,$00,$02,$82,$04,$00,$05,$00,$00,$82,$00,$87,$82,$00,$07  ; $7AC7
    db $85,$04,$00,$05,$87,$07,$03,$03  ; $7AD7

    ; Personagem na corda, voltado à direita.
PERSONAGEM_CORDA_DIREITA:
    db $85,$9B,$00,$02,$82,$81,$00,$82,$04,$00,$00,$82  ; $7ADF

    ; Cabeça e braço, seguidos de três quadros de pernas.
PERSONAGEM_ESQUERDA:
    db $00,$9B,$05,$87,$81,$01,$00,$85,$00,$00,$81,$00,$00,$81,$04,$87  ; $7AEB
    db $05,$84,$04,$85,$00,$03,$03,$84  ; $7AFB

    ; Personagem na corda, voltado à esquerda.
PERSONAGEM_CORDA_ESQUERDA:
    db $00,$9B,$05,$82,$81,$01,$87,$81,$00,$81,$00,$00  ; $7B03

    ; Trajetória do pulo. C9 é marcador lido pela rotina.
PULO_DIREITA:
    db $BF,$00,$BF,$06,$01,$0C,$01,$06,$43,$00,$43,$00,$C9,$00,$00  ; $7B0F

    ; Trajetória do pulo. C9 é marcador lido pela rotina.
PULO_ESQUERDA:
    db $BD,$00,$BD,$06,$FF,$0C,$FF,$06,$41,$00,$41,$00,$C9,$00,$00  ; $7B1E

    ; Trajetória do pulo. C9 é marcador lido pela rotina.
PULO_PARA_CIMA:
    db $BE,$00,$DF,$06,$DF,$0C,$00,$06,$00,$0C,$21,$06,$21,$00,$42,$00  ; $7B2D
    db $C9,$00,$00  ; $7B3D

    ; Quatro quadros de morte, seguidos do marcador 48.
MORTE_DIREITA:
    db $04,$04,$07,$03,$03,$00,$00,$05,$87,$00,$02,$82,$04,$00,$85,$97  ; $7B40
    db $00,$00,$04,$04,$00,$00,$00,$00,$85,$04,$01,$00,$85,$03,$07,$97  ; $7B50
    db $84,$00,$87,$83,$04,$04,$00,$97,$05,$00,$02,$84,$04,$00,$01,$85  ; $7B60
    db $00,$00,$83,$83,$81,$00,$04,$04,$00,$00,$00,$00,$03,$01,$00,$82  ; $7B70
    db $97,$81,$83,$05,$00,$87,$02,$05,$48  ; $7B80

    ; Quatro quadros de morte, seguidos do marcador 48.
MORTE_ESQUERDA:
    db $04,$04,$00,$03,$03,$84,$00,$04,$85,$00,$00,$87,$81,$01,$00,$00  ; $7B89
    db $97,$05,$04,$04,$00,$00,$00,$00,$00,$02,$87,$05,$97,$84,$03,$05  ; $7B99
    db $83,$04,$00,$07,$04,$04,$00,$85,$97,$00,$00,$87,$07,$01,$00,$00  ; $7BA9
    db $05,$02,$00,$82,$83,$83,$04,$04,$00,$00,$00,$00,$81,$00,$02,$03  ; $7BB9
    db $85,$83,$82,$97,$85,$01,$04,$00,$48,$5D,$60,$64,$32,$5B,$5C,$32  ; $7BC9
    db $61,$66,$5E,$66,$FF,$67,$69,$5C,$6A,$6A,$60,$66,$65,$5C,$32,$6C  ; $7BD9
    db $64,$58,$32,$6B,$5C,$5A,$63,$58,$32,$67,$4A,$32,$61,$66,$5E,$58  ; $7BE9
    db $69,$FF,$66,$6C,$32,$3D,$60,$3D,$32,$67,$58,$69,$58,$32,$60,$65  ; $7BF9
    db $6A,$6B,$69,$6C,$5A,$66,$5C,$6A,$FF,$00,$00,$80,$0D,$31,$5F,$35  ; $7C09
    db $46,$4D,$31,$5F,$35,$4D,$35,$82,$05,$46,$31,$5F,$35,$46,$31,$5F  ; $7C19
    db $35,$4D,$35,$81,$0D,$35,$46,$31,$5F,$36,$4D,$35,$4D,$35,$82,$05  ; $7C29
    db $4D,$35,$4D,$35,$4D,$35,$4D,$35,$81,$0D,$35,$4D,$35,$31,$5F,$3D  ; $7C39
    db $35,$4D,$35,$82,$05,$4D,$35,$35,$4D,$35,$4D,$3D,$35,$81,$0D,$35  ; $7C49
    db $35,$4D,$35,$35,$4D,$35,$35,$82,$05,$4D,$3D,$35,$35,$4D,$3D,$35  ; $7C59
    db $35,$81,$0D,$3D,$35,$35,$4D,$3D,$35,$35,$35,$82,$05,$35,$35,$4D  ; $7C69
    db $3D,$3D,$35,$35,$35,$81,$0D,$3D,$3D,$3D,$35,$35,$35,$35,$35,$82  ; $7C79
    db $05,$35,$35,$35,$35,$35,$35,$35,$35,$81,$0D,$3D,$3D,$3D,$25,$35  ; $7C89
    db $35,$35,$35,$82,$05,$35,$35,$3D,$3D,$3D,$25,$35,$35,$81,$0D,$3D  ; $7C99
    db $25,$35,$3D,$3D,$25,$35,$35,$82,$05,$3D,$3D,$25,$35,$3D,$3D,$25  ; $7CA9
    db $35,$81,$0D,$25,$35,$3D,$25,$35,$3D,$25,$35,$82,$05,$3D,$25,$35  ; $7CB9
    db $3D,$25,$3D,$3D,$25,$81,$0D,$25,$3D,$25,$3E,$3D,$25,$3D,$25,$82  ; $7CC9
    db $05,$3D,$25,$3D,$25,$3D,$25,$3D,$25,$81,$0D,$25,$32,$14,$3E,$32  ; $7CD9
    db $14,$3D,$25,$3D,$25,$82,$05,$32,$14,$3E,$25,$32,$14,$3E,$25,$3D  ; $7CE9
    db $25,$81,$0D,$2E,$25,$32,$14,$3D,$2E,$25,$3D,$25,$80,$03,$70,$35  ; $7CF9
    db $57,$0D,$DC,$D5,$55,$37,$37,$55,$55,$DC,$0D,$55,$D5,$70,$03,$57  ; $7D09
    db $35,$C0,$00,$5C,$CD,$00,$00,$73,$73,$00,$C0,$CD,$5C,$C9,$00,$00  ; $7D19
    db $00,$04,$08,$03,$01,$03,$01,$83,$04,$83,$04,$05,$80,$05,$05,$03  ; $7D29
    db $01,$03,$01,$83,$04,$83,$04,$05,$80,$05,$05,$03,$01,$03,$01,$83  ; $7D39
    db $04,$83,$04,$05,$04,$03,$03,$03,$03,$00,$86,$86,$86,$86,$80,$83  ; $7D49
    db $83,$83,$81,$9B,$00,$00,$00,$00,$00,$05,$04,$03,$03,$03,$01,$00  ; $7D59
    db $04,$04,$04,$83,$80,$01,$01,$01,$84,$9B,$83,$83,$83,$04,$00,$C9  ; $7D69
    db $09,$04,$08,$09,$09,$08,$08,$08,$08,$09,$09,$0A,$0A,$00,$00,$09  ; $7D79
    db $09,$00,$0A,$08,$0A,$00,$1B,$00,$0A,$08,$0A,$00,$09,$08,$08,$0A  ; $7D89
    db $08,$08,$08,$08,$08,$08,$09,$04,$80,$83,$83,$80,$80,$80,$80,$83  ; $7D99
    db $83,$03,$03,$00,$00,$83,$83,$00,$03,$80,$03,$00,$1B,$00,$03,$80  ; $7DA9
    db $03,$00,$83,$80,$80,$03,$80,$80,$80,$80,$80,$80,$03,$02,$80,$08  ; $7DB9
    db $80,$08,$80,$08,$03,$02,$08,$80,$08,$80,$08,$80,$C8,$03,$02,$00  ; $7DC9
    db $00,$00,$00,$00,$00,$C9,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A  ; $7DD9
    db $0B,$0C,$0B,$0A,$09,$08,$07,$06,$05,$04,$03,$02,$C9,$18,$09,$00  ; $7DE9
    db $00,$00,$03,$03,$03,$03,$03,$03,$80,$00,$00,$00,$05,$05,$05,$05  ; $7DF9
    db $07,$80,$80,$80,$80,$07,$00,$00,$02,$84,$04,$00,$00,$00,$00,$00  ; $7E09
    db $87,$81,$01,$00,$81,$80,$80,$80,$80,$80,$80,$80,$80,$80,$05,$02  ; $7E19
    db $82,$00,$00,$2F,$34,$2C,$34,$1B,$00,$00,$81,$00,$00,$80,$80,$80  ; $7E29
    db $80,$AF,$B4,$AC,$B4,$80,$07,$85,$00,$26,$34,$00,$2B,$2E,$32,$00  ; $7E39
    db $29,$34,$85,$02,$84,$80,$04,$87,$80,$80,$80,$80,$80,$80,$80,$85  ; $7E49
    db $00,$28,$2D,$2A,$2C,$26,$38,$39,$2A,$00,$85,$87,$80,$82,$00,$00  ; $7E59
    db $80,$A9,$B4,$80,$80,$80,$80,$85,$00,$35,$26,$37,$26,$27,$2A,$33  ; $7E69
    db $38,$1B,$85,$00,$81,$05,$00,$84,$80,$80,$80,$80,$80,$80,$82,$87  ; $7E79
    db $07,$00,$00,$00,$00,$00,$00,$00,$00,$03,$82,$00,$85,$07,$84,$80  ; $7E89
    db $80,$AB,$AE,$B2,$80,$80,$04,$00,$87,$83,$83,$83,$83,$83,$83,$83  ; $7E99
    db $83,$04,$00,$00,$00,$81,$80,$80,$80,$80,$80,$80,$80,$82,$00,$00  ; $7EA9
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$87,$81  ; $7EB9
    db $80,$80,$80,$80,$83,$00,$00,$03,$02,$00,$84,$83,$85,$04,$00,$02  ; $7EC9
    db $05,$80,$00,$80,$05,$80,$07,$80,$80,$80,$80,$06,$02,$85,$80,$80  ; $7ED9
    db $80,$07,$03,$00,$05,$05,$05,$82,$80 ; $7EE9
    ; Aranha Gigante em ordem de tela. O corpo é fixo, e a boca alterna a cada passo.
    ; O fio usa $85. A tabela em $7F3E dá os 18 comprimentos até $C9.
    ; $7EF2 + $7F12 | Aranha Gigante, pose 01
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
    ; $7F02 + $7F12 | Aranha Gigante, pose 02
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
    db $07,$02,$00,$00,$00,$00,$00,$00,$00,$02,$00,$82,$00,$87,$05,$02 ; $7EF2, boca 1
    db $07,$02,$00,$00,$00,$00,$00,$00,$00,$02,$85,$01,$00,$00,$84,$02 ; $7F02, boca 2
    db $07,$06,$85,$01,$81,$03,$84,$04,$84,$00,$83,$81,$84,$84,$83,$04 ; $7F12, corpo
    db $02,$82,$81,$80,$80,$83,$07,$85,$02,$82,$85,$87,$07,$85 ; $7F22
    db $00,$85,$00,$85,$00,$85,$00,$00,$00,$00,$85,$00,$00,$00 ; $7F30
    db $06,$06,$06,$05,$04,$03,$02,$01,$01,$01,$01,$01,$01,$01,$02,$03,$04,$05 ; $7F3E
    db $C9,$00,$00 ; $7F50, fim e dois bytes de reserva

    ; Mesmo bloco do original em $5FFF. Criatura 01 — Pedra Rolante, 4 quadros. Caderno, folhas 89–91.
GRAFICOS_CRIATURAS:
    db $03,$03,$84,$80,$07,$07,$81,$80,$81,$07,$82,$01,$03,$03,$84,$82  ; $7F53
    db $07,$82,$84,$80,$81,$80,$82,$01,$03,$03,$84,$81,$07,$80,$07,$81  ; $7F63
    db $81,$80,$82,$01,$03,$03,$84,$80,$07,$80,$82,$84,$81,$84,$82,$01  ; $7F73
    db $C9,$31,$C8  ; $7F83

    ; Criatura 02 — Pedra Rolante Gigante, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_02:
    db $04,$04,$02,$80,$80,$01,$80,$81,$80,$80,$80,$07,$81,$80,$87,$80  ; $7F86
    db $80,$04,$01,$04,$04,$02,$80,$80,$01,$80,$82,$84,$80,$80,$84,$80  ; $7F96
    db $80,$87,$80,$80,$04,$01,$04,$04,$02,$80,$80,$01,$80,$07,$81,$80  ; $7FA6
    db $80,$80,$07,$80,$87,$80,$80,$04,$01,$04,$04,$02,$80,$80,$01,$80  ; $7FB6
    db $80,$82,$80,$80,$82,$84,$80,$87,$80,$80,$04,$01,$C9,$4D,$C8  ; $7FC6

    ; Criatura 03 — Fogueira, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_03:
    db $03,$04,$09,$08,$09,$86,$00,$06,$01,$06,$02,$00,$01,$00,$01,$03  ; $7FD5
    db $04,$09,$08,$09,$04,$01,$06,$87,$00,$01,$00,$06,$00,$01,$03,$04  ; $7FE5
    db $09,$08,$09,$87,$00,$04,$04,$86,$87,$00,$02,$00,$01,$03,$04,$09  ; $7FF5
    db $08,$09,$87,$01,$04,$06,$00,$06,$00,$86,$00,$01,$C9,$3D,$C8  ; $8005

    ; Criatura 04 — Cobra Pula-Pula, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_04:
    db $02,$04,$03,$03,$07,$03,$00,$84,$8B,$04,$19,$02,$04,$82,$83,$83  ; $8014
    db $81,$8B,$83,$00,$00,$03,$C9,$17,$02,$04,$03,$03,$03,$84,$07,$00  ; $8024
    db $87,$8B,$97,$02,$04,$83,$81,$82,$83,$83,$8B,$00,$00,$AD,$C9,$17  ; $8034
    db $C8  ; $8044

    ; Criatura 05 — Escorpião Pinel, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_05:
    db $04,$04,$03,$85,$85,$00,$85,$94,$80,$01,$83,$00,$01,$05,$00,$00  ; $8045
    db $83,$04,$29,$04,$04,$00,$00,$00,$00,$03,$85,$85,$00,$85,$94,$80  ; $8055
    db $01,$83,$00,$03,$05,$03,$C9,$27,$04,$04,$00,$05,$05,$03,$02,$80  ; $8065
    db $94,$05,$85,$02,$00,$83,$87,$83,$00,$00,$A7,$04,$04,$00,$00,$00  ; $8075
    db $00,$00,$05,$05,$03,$02,$80,$94,$05,$85,$03,$00,$83,$CD,$C9,$27  ; $8085
    db $C8  ; $8095

    ; Criatura 06 — Fóssil de Crânio de Jacaré, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_06:
    db $03,$03,$82,$82,$07,$00,$00,$95,$07,$07,$82,$01,$03,$03,$82,$00  ; $8096
    db $81,$82,$00,$81,$81,$95,$82,$01,$03,$03,$84,$81,$81,$95,$00,$00  ; $80A6
    db $81,$84,$84,$01,$03,$03,$84,$95,$07,$07,$00,$84,$07,$00,$84,$01  ; $80B6
    db $C9,$31,$C8  ; $80C6

    ; Criatura 07 — Kanibal K. Beção, 6 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_07:
    db $03,$04,$00,$81,$00,$00,$85,$00,$87,$81,$07,$00,$8B,$80,$30,$03  ; $80C9
    db $04,$87,$05,$84,$00,$81,$04,$87,$81,$07,$00,$8B,$80,$30,$03,$04  ; $80D9
    db $03,$03,$84,$04,$85,$00,$87,$81,$07,$00,$8B,$80,$03,$C9,$2E,$03  ; $80E9
    db $04,$00,$82,$00,$00,$05,$00,$84,$82,$04,$80,$8B,$00,$AE,$03,$04  ; $80F9
    db $07,$85,$04,$87,$82,$00,$84,$82,$04,$80,$8B,$00,$AE,$03,$04,$07  ; $8109
    db $03,$03,$00,$05,$87,$84,$82,$04,$80,$8B,$00,$DB,$C9,$2E,$C8  ; $8119

    ; Criatura 08 — Jacaré, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_08:
    db $04,$04,$03,$03,$01,$00,$04,$04,$83,$80,$01,$01,$84,$9B,$83,$83  ; $8128
    db $04,$00,$29,$04,$04,$03,$03,$03,$00,$86,$86,$86,$80,$83,$83,$81  ; $8138
    db $9B,$00,$00,$00,$00,$03,$C9,$27,$04,$04,$00,$02,$03,$03,$80,$83  ; $8148
    db $87,$87,$9B,$07,$02,$02,$00,$87,$83,$83,$A7,$04,$04,$00,$03,$03  ; $8158
    db $03,$80,$06,$06,$06,$9B,$82,$83,$83,$00,$00,$00,$00,$CD,$C9,$27  ; $8168
    db $C8  ; $8178

    ; Criatura 09 — Invasor Cachaceiro do Espaço, 2 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_09:
    db $03,$04,$81,$02,$01,$85,$85,$00,$82,$82,$05,$81,$80,$04,$01,$03  ; $8179
    db $04,$03,$85,$04,$85,$85,$00,$82,$82,$05,$81,$80,$04,$01,$C9,$1F  ; $8189
    db $C8  ; $8199

    ; Criatura 10 — Peixe Rastejante, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_10:
    db $04,$04,$84,$80,$01,$82,$04,$04,$07,$05,$81,$8B,$04,$05,$00,$83  ; $819A
    db $00,$83,$29,$04,$04,$84,$80,$01,$03,$01,$01,$07,$05,$81,$8B,$04  ; $81AA
    db $07,$00,$83,$00,$00,$03,$C9,$27,$04,$04,$81,$02,$80,$07,$85,$84  ; $81BA
    db $87,$87,$85,$87,$8B,$82,$83,$00,$83,$00,$A7,$04,$04,$03,$02,$80  ; $81CA
    db $07,$85,$84,$02,$02,$84,$87,$8B,$82,$00,$00,$83,$00,$CD,$C9,$27  ; $81DA
    db $C8  ; $81EA

    ; Criatura 11 — Alien Misterioso, 2 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_11:
    db $03,$03,$84,$83,$00,$05,$06,$85,$00,$03,$82,$01,$03,$03,$00,$83  ; $81EB
    db $07,$05,$86,$85,$81,$03,$00,$01,$C9,$19,$C8  ; $81FB

    ; Criatura 12 — Celulóide, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_12:
    db $03,$03,$00,$83,$00,$05,$08,$85,$00,$83,$00,$01,$03,$03,$00,$83  ; $8206
    db $00,$85,$08,$85,$00,$03,$00,$01,$03,$03,$00,$03,$00,$05,$08,$85  ; $8216
    db $00,$03,$00,$01,$03,$03,$00,$83,$00,$05,$08,$05,$00,$03,$00,$01  ; $8226
    db $C9,$31,$C8  ; $8236

    ; Criatura 13 — Pinheiro Voador, 1 quadro. Caderno, folhas 89–91.
GRAFICO_CRIATURA_13:
    db $04,$04,$02,$03,$07,$03,$00,$80,$80,$05,$00,$85,$80,$00,$00,$00  ; $8239
    db $05,$00,$01,$C9,$14,$C8  ; $8249

    ; Criatura 14 — Máscara Giratória Mística, 4 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_14:
    db $03,$03,$84,$83,$07,$82,$82,$80,$81,$80,$82,$01,$03,$03,$84,$81  ; $824F
    db $07,$80,$81,$85,$81,$80,$82,$01,$03,$03,$84,$80,$07,$80,$84,$84  ; $825F
    db $81,$03,$82,$01,$03,$03,$84,$80,$07,$05,$07,$80,$81,$07,$82,$01  ; $826F
    db $C9,$31,$C8  ; $827F

    ; Criatura 15 — Carrapicho Venenoso, 2 quadros. Caderno, folhas 89–91.
GRAFICO_CRIATURA_15:
    db $03,$03,$06,$80,$01,$80,$06,$80,$87,$80,$06,$01,$03,$03,$02,$80  ; $8282
    db $86,$80,$86,$80,$86,$80,$04,$01,$C9,$19,$C8  ; $8292

    ; Mesmas 16 sequências do original em $6349. Seletor 0. O laço volta para $829D. Caderno, folhas 91–92.
MOVIMENTOS_CRIATURAS:
    db $00,$C9,$02  ; $829D

    ; Seletor 1. O laço volta para $82A0. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_01:
    db $FF,$C9,$02  ; $82A0

    ; Seletor 2. O laço volta para $82A3. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_02:
    db $01,$C9,$02  ; $82A3

    ; Seletor 3. O laço volta para $82A6. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_03:
    db $DF,$DF,$DF,$DF,$00,$00,$00,$00,$00,$00,$21,$21,$21,$21,$C9,$0F  ; $82A6

    ; Seletor 4. O laço volta para $82B6. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_04:
    db $DE,$DE,$DE,$DE,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $82B6
    db $20,$20,$20,$20,$C9,$15  ; $82C6

    ; Seletor 5. O laço volta para $82CC. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_05:
    db $E0,$E0,$E0,$E0,$22,$22,$22,$22,$C9,$09  ; $82CC

    ; Seletor 6. O laço volta para $82D9. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_06:
    db $E0,$E0,$E0,$01,$C9,$02  ; $82D6

    ; Seletor 7. O laço volta para $82E0. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_07:
    db $DE,$DE,$DE,$DE,$FF,$C9,$02  ; $82DC

    ; Seletor 8. O laço volta para $82E3. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_08:
    db $DF,$DF,$DF,$DF,$01,$01,$01,$01,$01,$01,$01,$21,$21,$21,$21,$01  ; $82E3
    db $01,$01,$01,$01,$01,$01,$C9,$17  ; $82F3

    ; Seletor 9. O laço volta para $82FB. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_09:
    db $DF,$DF,$DF,$DF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$21,$21,$21,$21,$FF  ; $82FB
    db $FF,$FF,$FF,$FF,$FF,$FF,$C9,$17  ; $830B

    ; Seletor 10. O laço volta para $8313. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_10:
    db $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $8313
    db $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01  ; $8323
    db $C9,$21  ; $8333

    ; Seletor 11. O laço volta para $8335. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_11:
    db $DF,$DF,$DF,$DF,$21,$21,$21,$21,$01,$01,$01,$01,$01,$01,$01,$01  ; $8335
    db $01,$01,$01,$01,$C9,$15  ; $8345

    ; Seletor 12. O laço volta para $834B. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_12:
    db $DF,$DF,$DF,$DF,$21,$21,$21,$21,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $834B
    db $FF,$FF,$FF,$FF,$C9,$15  ; $835B

    ; Seletor 13. O laço volta para $8361. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_13:
    db $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01  ; $8361
    db $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $8371
    db $C9,$21  ; $8381

    ; Seletor 14. O laço volta para $8383. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_14:
    db $DF,$DF,$DF,$DF,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01  ; $8383
    db $01,$01,$01,$01,$21,$21,$21,$21,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $8393
    db $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$C9,$29  ; $83A3

    ; Seletor 15. O laço volta para $83AD. Caderno, folhas 91–92.
MOVIMENTO_CRIATURAS_15:
    db $DF,$DF,$DF,$DF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $83AD
    db $FF,$FF,$FF,$FF,$21,$21,$21,$21,$01,$01,$01,$01,$01,$01,$01,$01  ; $83BD
    db $01,$01,$01,$01,$01,$01,$01,$01,$C9,$29,$00,$00,$00,$00,$00,$00  ; $83CD
    db $00,$00  ; $83DD

    ; Mesmos sete registros de 12 bytes do original em $64AA. Sete tesouros de 3 por 3, em registros de 12 bytes. Caderno, folha 38.
GRAFICOS_TESOUROS:
    db $03,$03,$84,$83,$07,$05,$0D,$85,$81,$03,$82,$C9  ; $83DF | tesouro 1 — Moeda de prata
    db $03,$03,$84,$8D,$07,$81,$8D,$82,$03,$80,$03,$C9  ; $83EB | tesouro 2 — Saco de dinheiro
    db $03,$03,$89,$89,$89,$8D,$8D,$8D,$8A,$8A,$8A,$C9  ; $83F7 | tesouro 3 — Baú de joias
    db $03,$03,$02,$8D,$01,$8D,$00,$8D,$87,$8D,$04,$C9  ; $8403 | tesouro 4 — Moeda de ouro
    db $03,$03,$8D,$00,$8D,$00,$8D,$00,$8D,$00,$8D,$C9  ; $840F | tesouro 5 — Medalhão de brilhantes
    db $03,$03,$8D,$83,$8D,$8D,$80,$8D,$8D,$03,$8D,$C9  ; $841B | tesouro 6 — Cédula valiosa
    db $03,$03,$8D,$8D,$8D,$8D,$8D,$8D,$81,$8D,$82,$C9  ; $8427 | tesouro 7 — Arca preciosa

    ; Ponteiro carregado durante a preparação da demonstração.
COMANDOS_DEMONSTRACAO:
    db $EF,$F7,$2A,$EF,$F5,$01,$EF,$F7,$15,$EF,$F5,$01,$EF,$F7,$0F,$EF  ; $8433
    db $F5,$01,$EF,$F7,$0D,$EF,$F5,$01,$FF,$FF,$09,$EF,$FD,$01,$EF,$F7  ; $8443
    db $12,$EF,$F5,$01,$EF,$F7,$0C,$EF,$F5,$01,$EF,$F7,$08,$EF,$F5,$01  ; $8453
    db $EF,$F7,$07,$EF,$F5,$01,$EF,$F7,$0B,$FF,$FF,$25,$EF,$F7,$1E,$FF  ; $8463
    db $FF,$0F,$EF,$F5,$01,$FF,$FF,$1F,$EF,$DF,$01,$EF,$F7,$0A,$FF,$FF  ; $8473
    db $01,$EF,$F5,$01,$FF,$FF,$1E,$EF,$DF,$01,$EF,$F7,$0D,$FF,$FF,$03  ; $8483
    db $EF,$F5,$01,$EF,$F7,$08,$FF,$FF,$0E,$EF,$F5,$01,$EF,$F7,$0E,$EF  ; $8493
    db $F5,$01,$EF,$F7,$06,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01,$EF,$F7  ; $84A3
    db $06,$EF,$F5,$01,$EF,$F7,$09,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01  ; $84B3
    db $EF,$F7,$08,$EF,$F5,$01,$EF,$F7,$17,$FF,$FF,$08,$EF,$F7,$13,$EF  ; $84C3
    db $F5,$01,$EF,$F7,$10,$EF,$F5,$01,$EF,$F7,$0A,$EF,$F5,$01,$EF,$F7  ; $84D3
    db $07,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01,$EF,$F7,$07,$EF,$F5,$01  ; $84E3
    db $EF,$F7,$0F,$EF,$F5,$01,$EF,$F7,$0D,$F7,$DF,$0B,$FF,$FF,$08,$EF  ; $84F3
    db $F7,$06,$EF,$F5,$01,$EF,$F7,$0A,$EF,$F5,$01,$EF,$F7,$06,$EF,$F5  ; $8503
    db $01,$EF,$F7,$06,$EF,$F5,$01,$EF,$F7,$06,$EF,$F5,$01,$EF,$F7,$09  ; $8513
    db $FF,$FF,$07,$EF,$F5,$01,$EF,$F7,$09,$FF,$FF,$19,$EF,$F5,$01,$EF  ; $8523
    db $F7,$08,$EF,$F5,$01,$EF,$F7,$14  ; $8533

    ; 32 padrões de nuvens, com 40 bytes por padrão.
PADROES_DE_NUVENS:
    db $55,$55,$95,$95,$59,$56,$56,$55,$56,$15,$26,$25,$52,$54,$20,$95,$54,$24,$08,$05,$40,$14,$00,$15,$50,$00,$00,$01,$80,$20,$00,$01,$20,$00,$00,$01,$00,$00,$00,$00  ; padrão de nuvens 00
    db $55,$55,$95,$55,$95,$65,$55,$55,$15,$54,$15,$56,$25,$42,$55,$56,$25,$60,$25,$50,$09,$40,$25,$60,$09,$00,$02,$50,$02,$40,$06,$00,$02,$00,$00,$80,$00,$80,$00,$00  ; padrão de nuvens 01
    db $55,$55,$95,$55,$55,$56,$55,$55,$55,$58,$29,$55,$55,$68,$25,$55,$55,$80,$02,$95,$56,$80,$02,$55,$58,$00,$00,$29,$68,$00,$00,$25,$80,$00,$00,$02,$80,$00,$00,$02  ; padrão de nuvens 02
    db $55,$55,$55,$5A,$55,$55,$55,$55,$50,$55,$55,$50,$A5,$55,$55,$05,$50,$50,$55,$00,$05,$05,$55,$00,$50,$00,$5A,$00,$00,$05,$05,$00,$A0,$00,$A0,$00,$00,$0A,$00,$00  ; padrão de nuvens 03
    db $00,$F0,$00,$03,$C0,$00,$00,$00,$0D,$57,$00,$D5,$5C,$00,$0D,$F0,$29,$58,$3D,$55,$55,$F0,$D5,$57,$00,$00,$0A,$55,$5A,$A0,$29,$58,$00,$00,$00,$0A,$00,$00,$00,$80  ; padrão de nuvens 04
    db $56,$A9,$6A,$95,$56,$A9,$6A,$95,$10,$F0,$0F,$04,$10,$F0,$0F,$04,$24,$24,$18,$18,$24,$24,$18,$18,$07,$34,$1C,$D0,$07,$34,$1C,$D0,$02,$A0,$0A,$80,$02,$A0,$0A,$80  ; padrão de nuvens 05
    db $00,$03,$C0,$00,$00,$00,$0F,$00,$00,$35,$57,$03,$5C,$03,$D5,$70,$03,$02,$68,$0D,$55,$70,$96,$00,$35,$60,$00,$95,$56,$80,$00,$00,$02,$00,$00,$02,$80,$00,$00,$00  ; padrão de nuvens 06
    db $6A,$56,$A5,$A9,$5A,$96,$A5,$6A,$03,$13,$00,$0C,$4C,$00,$31,$30,$1A,$12,$90,$68,$4A,$41,$A1,$29,$27,$13,$60,$9C,$4D,$82,$71,$36,$02,$AA,$00,$0A,$A8,$00,$2A,$A0  ; padrão de nuvens 07
    db $55,$55,$55,$55,$55,$55,$55,$55,$49,$96,$26,$25,$62,$62,$62,$26,$41,$04,$00,$01,$00,$40,$40,$04,$40,$04,$00,$01,$00,$00,$40,$00,$00,$08,$00,$02,$00,$00,$80,$00  ; padrão de nuvens 08
    db $66,$56,$65,$55,$99,$59,$99,$99,$96,$46,$67,$41,$99,$19,$99,$A6,$06,$46,$67,$41,$59,$19,$9A,$05,$05,$86,$64,$00,$15,$19,$90,$00,$00,$0A,$A8,$00,$00,$2A,$A0,$00  ; padrão de nuvens 09
    db $95,$59,$99,$95,$59,$99,$95,$5A,$1D,$D1,$55,$1D,$D1,$55,$1D,$D0,$06,$40,$74,$06,$40,$74,$06,$40,$09,$80,$98,$09,$80,$98,$09,$80,$01,$00,$10,$01,$00,$10,$01,$00  ; padrão de nuvens 10
    db $A5,$6A,$9A,$A5,$6A,$9A,$A5,$6A,$01,$03,$57,$01,$03,$57,$01,$00,$35,$71,$21,$35,$71,$21,$35,$70,$11,$10,$00,$11,$10,$00,$11,$10,$20,$20,$00,$20,$20,$00,$20,$20  ; padrão de nuvens 11
    db $55,$5A,$99,$5A,$56,$59,$55,$55,$58,$9C,$00,$9C,$90,$21,$01,$C1,$40,$19,$CC,$08,$16,$0D,$0A,$61,$76,$20,$5A,$00,$58,$D9,$70,$0A,$A0,$00,$80,$02,$80,$82,$AA,$00  ; padrão de nuvens 12
    db $AA,$A5,$5A,$AA,$AA,$A5,$5A,$AA,$30,$31,$4C,$0C,$30,$31,$4C,$0C,$1D,$D1,$47,$74,$1D,$D1,$47,$74,$01,$C1,$43,$40,$01,$C1,$43,$40,$00,$AA,$AA,$00,$00,$AA,$AA,$00  ; padrão de nuvens 13
    db $00,$00,$0F,$F5,$5F,$F0,$00,$00,$03,$F5,$55,$69,$55,$55,$5F,$C0,$29,$55,$57,$D5,$55,$55,$55,$68,$00,$0A,$A5,$55,$55,$5A,$A0,$00,$00,$00,$00,$0A,$A0,$00,$00,$00  ; padrão de nuvens 14
    db $00,$35,$C3,$5C,$03,$03,$70,$3C,$37,$02,$0A,$5A,$35,$70,$80,$96,$08,$03,$5C,$03,$09,$80,$F7,$00,$5F,$25,$56,$25,$70,$C2,$55,$8D,$A8,$02,$80,$02,$82,$60,$28,$00  ; padrão de nuvens 15
    db $6A,$9A,$A6,$A9,$AA,$6A,$9A,$A5,$0D,$99,$C0,$D9,$9C,$0D,$99,$C0,$18,$DC,$91,$8D,$C9,$18,$DC,$90,$24,$20,$62,$42,$06,$24,$20,$60,$09,$CD,$80,$9C,$D8,$09,$CD,$80  ; padrão de nuvens 16
    db $F7,$7D,$DF,$77,$DD,$F7,$7D,$DD,$51,$14,$45,$11,$44,$51,$14,$44,$51,$14,$45,$11,$44,$51,$14,$44,$51,$14,$45,$11,$44,$51,$14,$44,$A2,$28,$8A,$22,$88,$A2,$28,$88  ; padrão de nuvens 17
    db $9A,$AA,$A6,$6A,$AA,$99,$AA,$AA,$11,$AA,$44,$46,$A9,$11,$1A,$A4,$11,$24,$44,$44,$91,$11,$12,$44,$12,$A8,$44,$4A,$A1,$11,$2A,$84,$2A,$AA,$88,$AA,$AA,$22,$AA,$A8  ; padrão de nuvens 18
    db $AA,$56,$AA,$A5,$6A,$AA,$56,$AA,$0D,$89,$C0,$D8,$9C,$0D,$89,$C0,$27,$03,$62,$70,$36,$27,$03,$60,$02,$76,$00,$27,$60,$02,$76,$00,$00,$20,$00,$02,$00,$00,$20,$00  ; padrão de nuvens 19
    db $9A,$69,$A6,$9A,$69,$A6,$9A,$69,$DF,$7D,$F7,$DF,$7D,$F7,$DF,$7D,$41,$04,$10,$41,$04,$10,$41,$04,$A6,$9A,$69,$A6,$9A,$69,$A6,$9A,$F7,$DF,$7D,$F7,$DF,$7D,$F7,$DF  ; padrão de nuvens 20
    db $40,$40,$04,$04,$40,$40,$04,$04,$55,$55,$55,$55,$55,$55,$55,$55,$40,$40,$04,$04,$40,$40,$04,$04,$44,$44,$44,$44,$44,$44,$44,$44,$A8,$A8,$A8,$A8,$A8,$A8,$A8,$A8  ; padrão de nuvens 21
    db $00,$DA,$70,$36,$9C,$0D,$A7,$00,$71,$40,$14,$50,$05,$14,$01,$4D,$55,$05,$05,$41,$41,$50,$50,$55,$61,$40,$14,$50,$05,$14,$01,$49,$00,$9F,$60,$27,$D8,$09,$F6,$00  ; padrão de nuvens 22
    db $03,$0F,$33,$32,$0C,$A3,$3C,$A3,$E0,$F0,$30,$83,$80,$C8,$C2,$33,$CB,$03,$82,$30,$CA,$0C,$CB,$0C,$30,$20,$28,$C8,$32,$80,$30,$20,$CA,$28,$B2,$0F,$0C,$E2,$82,$88  ; padrão de nuvens 23
    db $59,$AA,$69,$AA,$65,$AA,$69,$AA,$65,$00,$69,$00,$59,$00,$69,$00,$59,$00,$69,$00,$65,$00,$69,$00,$65,$00,$69,$00,$59,$00,$69,$00,$AA,$00,$AA,$00,$AA,$00,$AA,$00  ; padrão de nuvens 24
    db $50,$50,$50,$50,$50,$50,$50,$50,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$50,$50,$50,$50,$50,$50,$50,$50,$50,$50,$50,$50,$50,$50,$50,$50  ; padrão de nuvens 25
    db $1A,$86,$A1,$AA,$AA,$4A,$92,$A4,$A1,$A8,$6A,$1A,$A4,$A9,$2A,$4A,$6A,$1A,$86,$A1,$4A,$92,$A4,$A9,$86,$A1,$A8,$6A,$A9,$2A,$4A,$92,$A8,$AA,$2A,$8A,$A2,$A8,$AA,$2A  ; padrão de nuvens 26
    db $55,$55,$6A,$4C,$6A,$55,$55,$55,$6A,$4C,$44,$44,$44,$4C,$6A,$55,$F4,$84,$44,$44,$44,$44,$44,$8F,$55,$57,$F4,$84,$44,$87,$F5,$55,$55,$55,$55,$57,$F5,$55,$55,$55  ; padrão de nuvens 27
    db $FF,$FC,$FF,$FC,$FF,$FC,$FF,$FC,$40,$04,$40,$04,$40,$04,$40,$04,$54,$54,$54,$54,$54,$54,$54,$54,$04,$40,$04,$40,$04,$40,$04,$40,$A8,$AA,$A8,$AA,$A8,$AA,$A8,$AA  ; padrão de nuvens 28
    db $50,$00,$00,$F0,$00,$01,$40,$00,$50,$01,$40,$50,$14,$31,$40,$40,$51,$41,$40,$54,$14,$11,$50,$50,$55,$45,$45,$54,$57,$51,$51,$55,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA  ; padrão de nuvens 29
    db $34,$70,$00,$34,$70,$00,$34,$70,$60,$24,$DC,$60,$24,$DC,$60,$24,$65,$66,$AA,$65,$66,$AA,$65,$66,$82,$09,$CD,$82,$09,$CD,$82,$09,$00,$00,$88,$00,$00,$88,$00,$00  ; padrão de nuvens 30
    db $FF,$C0,$00,$00,$00,$00,$0F,$FF,$FF,$C9,$86,$45,$C6,$84,$4F,$FF,$FF,$C1,$07,$44,$47,$04,$4F,$FF,$FF,$C1,$04,$44,$46,$04,$4F,$FF,$FF,$C1,$04,$45,$87,$C7,$4F,$FF  ; padrão de nuvens 31

; Formas do chão e registros de tela compartilhados com a versão original.
    ASSERT $ == $8A3B

    ; Mesmas 127 máscaras de quatro bytes do original em $6B8B.
FORMAS_CHAO:
    db $00,$00,$00,$00  ; máscara 001
    db $FF,$FF,$FF,$FF  ; máscara 002
    db $FF,$FC,$3F,$FF  ; máscara 003
    db $FC,$3F,$FC,$3F  ; máscara 004
    db $FC,$3C,$3C,$3F  ; máscara 005
    db $FE,$00,$00,$3F  ; máscara 006
    db $FF,$83,$C1,$FF  ; máscara 007
    db $F0,$E1,$C3,$87  ; máscara 008
    db $FF,$F8,$3F,$FF  ; máscara 009
    db $E0,$C1,$83,$07  ; máscara 010
    db $F8,$00,$00,$1F  ; máscara 011
    db $FF,$FE,$FF,$FF  ; máscara 012
    db $FB,$F7,$EF,$DF  ; máscara 013
    db $D5,$55,$55,$42  ; máscara 014
    db $F0,$00,$00,$0F  ; máscara 015
    db $E0,$00,$00,$00  ; máscara 016
    db $FF,$E0,$00,$3F  ; máscara 017
    db $FF,$F0,$0F,$FF  ; máscara 018
    db $F1,$1C,$47,$07  ; máscara 019
    db $C1,$06,$15,$43  ; máscara 020
    db $F8,$38,$38,$3F  ; máscara 021
    db $C0,$0F,$FF,$FF  ; máscara 022
    db $FF,$80,$00,$00  ; máscara 023
    db $C0,$00,$00,$03  ; máscara 024
    db $FB,$DD,$BB,$DF  ; máscara 025
    db $00,$00,$01,$83  ; máscara 026
    db $FF,$C0,$01,$FF  ; máscara 027
    db $FF,$FC,$00,$00  ; máscara 028
    db $00,$0E,$38,$00  ; máscara 029
    db $0F,$FF,$FF,$E0  ; máscara 030
    db $00,$0F,$F0,$00  ; máscara 031
    db $00,$00,$3F,$FF  ; máscara 032
    db $41,$04,$10,$42  ; máscara 033
    db $FE,$FF,$FB,$FF  ; máscara 034
    db $F8,$00,$0E,$0F  ; máscara 035
    db $F3,$39,$FF,$FF  ; máscara 036
    db $E0,$E0,$E0,$E2  ; máscara 037
    db $77,$3B,$9D,$CE  ; máscara 038
    db $AA,$AA,$AA,$AA  ; máscara 039
    db $FC,$00,$00,$0F  ; máscara 040
    db $FF,$FC,$7F,$FF  ; máscara 041
    db $5B,$BC,$3D,$DA  ; máscara 042
    db $FF,$FF,$F0,$00  ; máscara 043
    db $03,$83,$83,$80  ; máscara 044
    db $E0,$38,$0E,$03  ; máscara 045
    db $C0,$00,$3F,$FF  ; máscara 046
    db $48,$B9,$24,$C2  ; máscara 047
    db $02,$02,$00,$00  ; máscara 048
    db $FC,$00,$3F,$FF  ; máscara 049
    db $E0,$00,$00,$0F  ; máscara 050
    db $ED,$76,$BB,$57  ; máscara 051
    db $C1,$83,$FE,$0F  ; máscara 052
    db $E1,$0C,$10,$40  ; máscara 053
    db $FF,$00,$00,$7F  ; máscara 054
    db $00,$10,$04,$00  ; máscara 055
    db $00,$00,$01,$55  ; máscara 056
    db $FF,$C0,$FF,$FF  ; máscara 057
    db $7F,$83,$F8,$20  ; máscara 058
    db $60,$7F,$FE,$0F  ; máscara 059
    db $C1,$84,$18,$2F  ; máscara 060
    db $EA,$AA,$BA,$AA  ; máscara 061
    db $E0,$00,$00,$1F  ; máscara 062
    db $C0,$A8,$16,$0A  ; máscara 063
    db $FD,$FF,$EF,$FF  ; máscara 064
    db $FD,$FB,$F7,$FF  ; máscara 065
    db $FD,$EF,$7B,$FF  ; máscara 066
    db $FD,$DD,$DD,$FF  ; máscara 067
    db $F7,$77,$77,$7F  ; máscara 068
    db $FB,$6D,$B6,$FF  ; máscara 069
    db $C0,$03,$80,$03  ; máscara 070
    db $FF,$FC,$03,$FF  ; máscara 071
    db $C1,$84,$5F,$C0  ; máscara 072
    db $C2,$FF,$85,$FE  ; máscara 073
    db $EF,$F8,$3F,$F7  ; máscara 074
    db $FF,$FA,$BF,$AB  ; máscara 075
    db $C9,$A3,$07,$FF  ; máscara 076
    db $00,$00,$03,$FF  ; máscara 077
    db $CF,$FE,$7F,$E3  ; máscara 078
    db $EF,$8F,$8F,$93  ; máscara 079
    db $FF,$FF,$FF,$83  ; máscara 080
    db $C0,$80,$04,$3F  ; máscara 081
    db $FF,$FF,$FF,$C0  ; máscara 082
    db $FF,$FC,$00,$1F  ; máscara 083
    db $00,$01,$00,$00  ; máscara 084
    db $00,$00,$00,$3F  ; máscara 085
    db $FF,$C0,$03,$FF  ; máscara 086
    db $E3,$18,$C6,$33  ; máscara 087
    db $F1,$0D,$B0,$8F  ; máscara 088
    db $E0,$83,$82,$0F  ; máscara 089
    db $FF,$FC,$18,$3F  ; máscara 090
    db $40,$00,$FF,$FF  ; máscara 091
    db $0F,$FF,$FF,$00  ; máscara 092
    db $7B,$83,$83,$9E  ; máscara 093
    db $00,$38,$E8,$3E  ; máscara 094
    db $40,$C1,$03,$06  ; máscara 095
    db $C0,$08,$01,$FF  ; máscara 096
    db $C0,$10,$10,$13  ; máscara 097
    db $F0,$01,$01,$07  ; máscara 098
    db $FF,$83,$F8,$3E  ; máscara 099
    db $43,$18,$31,$86  ; máscara 100
    db $FF,$F3,$CF,$FF  ; máscara 101
    db $FF,$FF,$F0,$42  ; máscara 102
    db $FF,$F0,$FF,$FF  ; máscara 103
    db $FF,$F0,$FF,$DF  ; máscara 104
    db $FF,$83,$FB,$FE  ; máscara 105
    db $F4,$FF,$F9,$3E  ; máscara 106
    db $FF,$7F,$F7,$7E  ; máscara 107
    db $FF,$3F,$FF,$FF  ; máscara 108
    db $FF,$FD,$7F,$FF  ; máscara 109
    db $FF,$FF,$C7,$EF  ; máscara 110
    db $FF,$FF,$C0,$03  ; máscara 111
    db $FF,$00,$FF,$00  ; máscara 112
    db $FF,$00,$FF,$00  ; máscara 113
    db $FF,$00,$FF,$00  ; máscara 114
    db $FF,$00,$FF,$00  ; máscara 115
    db $FF,$00,$FF,$00  ; máscara 116
    db $FF,$00,$FF,$00  ; máscara 117
    db $FF,$00,$FF,$00  ; máscara 118
    db $FF,$00,$FF,$00  ; máscara 119
    db $FF,$00,$FF,$00  ; máscara 120
    db $FF,$00,$FF,$00  ; máscara 121
    db $FF,$00,$FF,$00  ; máscara 122
    db $FF,$00,$FF,$00  ; máscara 123
    db $FF,$00,$FF,$00  ; máscara 124
    db $FF,$00,$FF,$00  ; máscara 125
    db $FF,$00,$FF,$00  ; máscara 126
    db $FF,$00,$FF,$00  ; máscara 127
    db $00  ; $8C37

    ; Mesmos 314 registros do original. A tela 001 começa em $8C42.
TABELA_TELAS:
    db $00,$00,$00,$00,$40,$0A,$06,$00,$75,$00  ; tela 000

    ; Tela 001. Base fixa da tela 001. O registro 000 começa em 0x8C38.
ELDT:
    db $00,$00,$00,$00,$41,$00,$02,$00,$75,$00  ; tela 001
    db $00,$00,$00,$00,$42,$00,$03,$00,$75,$00  ; tela 002
    db $00,$00,$01,$00,$43,$00,$04,$00,$75,$00  ; tela 003
    db $D1,$00,$10,$00,$44,$00,$04,$00,$75,$00  ; tela 004
    db $00,$00,$01,$00,$45,$00,$05,$00,$71,$00  ; tela 005
    db $00,$00,$00,$01,$46,$00,$00,$00,$72,$00  ; tela 006
    db $00,$00,$01,$00,$00,$00,$06,$04,$72,$00  ; tela 007
    db $00,$00,$00,$A0,$00,$00,$06,$04,$00,$00  ; tela 008
    db $C2,$00,$10,$00,$47,$00,$07,$00,$71,$00  ; tela 009
    db $00,$00,$00,$A0,$48,$00,$88,$00,$00,$00  ; tela 010
    db $71,$00,$00,$02,$49,$00,$04,$00,$3D,$BD  ; tela 011
    db $00,$00,$00,$00,$4A,$26,$09,$00,$00,$00  ; tela 012
    db $3D,$BD,$01,$00,$4B,$00,$02,$00,$79,$00  ; tela 013
    db $72,$00,$01,$00,$4C,$00,$02,$00,$42,$C2  ; tela 014
    db $C4,$00,$00,$0B,$4D,$38,$09,$00,$00,$00  ; tela 015
    db $00,$00,$00,$00,$4E,$01,$8A,$00,$34,$94  ; tela 016
    db $00,$00,$00,$A0,$4F,$00,$0B,$02,$00,$00  ; tela 017
    db $35,$00,$10,$00,$70,$00,$0C,$00,$73,$00  ; tela 018
    db $00,$00,$00,$84,$00,$00,$86,$0C,$00,$00  ; tela 019
    db $D5,$00,$12,$00,$51,$00,$00,$00,$25,$05  ; tela 020
    db $00,$00,$00,$00,$08,$00,$02,$00,$44,$B4  ; tela 021
    db $82,$62,$21,$00,$72,$00,$07,$00,$62,$82  ; tela 022
    db $53,$D3,$11,$00,$53,$00,$8D,$00,$53,$D3  ; tela 023
    db $54,$D4,$10,$00,$54,$00,$08,$00,$7D,$00  ; tela 024
    db $72,$00,$30,$00,$55,$00,$04,$00,$B9,$D9  ; tela 025
    db $00,$00,$00,$E0,$76,$00,$0E,$00,$00,$00  ; tela 026
    db $3C,$8C,$03,$05,$57,$00,$02,$00,$5D,$AD  ; tela 027
    db $B2,$00,$AD,$00,$58,$00,$04,$00,$32,$00  ; tela 028
    db $4C,$AD,$00,$00,$59,$00,$00,$00,$4D,$AC  ; tela 029
    db $00,$00,$00,$00,$7A,$23,$09,$00,$00,$00  ; tela 030
    db $22,$72,$33,$00,$5B,$26,$09,$00,$93,$C3  ; tela 031
    db $0D,$ED,$07,$0E,$7C,$00,$0B,$00,$42,$00  ; tela 032
    db $6F,$8F,$00,$00,$5D,$00,$02,$00,$4F,$AF  ; tela 033
    db $00,$00,$00,$00,$16,$00,$01,$00,$00,$00  ; tela 034
    db $00,$00,$0D,$0F,$00,$00,$01,$00,$25,$00  ; tela 035
    db $43,$B3,$0D,$00,$5E,$00,$88,$00,$C2,$A1  ; tela 036
    db $39,$72,$00,$03,$65,$38,$09,$00,$AC,$D1  ; tela 037
    db $C5,$00,$A0,$00,$49,$31,$09,$00,$5D,$00  ; tela 038
    db $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; tela 039
    db $00,$00,$00,$E0,$42,$00,$0F,$0B,$00,$00  ; tela 040
    db $00,$00,$00,$09,$00,$22,$90,$04,$B6,$00  ; tela 041
    db $00,$00,$00,$00,$00,$00,$82,$64,$00,$00  ; tela 042
    db $12,$32,$00,$00,$00,$30,$11,$04,$D4,$F4  ; tela 043
    db $00,$00,$00,$A0,$A4,$00,$0B,$80,$00,$00  ; tela 044
    db $00,$00,$01,$02,$48,$80,$92,$00,$6C,$8C  ; tela 045
    db $00,$00,$00,$00,$4B,$00,$13,$00,$77,$00  ; tela 046
    db $2C,$4C,$01,$04,$6D,$00,$14,$00,$77,$00  ; tela 047
    db $57,$D7,$AA,$00,$CE,$00,$02,$00,$87,$A7  ; tela 048
    db $52,$D2,$70,$C0,$80,$00,$15,$08,$00,$00  ; tela 049
    db $86,$B6,$00,$07,$00,$00,$16,$04,$1D,$3D  ; tela 050
    db $22,$89,$3D,$00,$6F,$20,$17,$00,$95,$00  ; tela 051
    db $04,$F4,$04,$00,$52,$00,$18,$00,$41,$C1  ; tela 052
    db $3B,$7B,$00,$00,$74,$3C,$19,$00,$AB,$DB  ; tela 053
    db $00,$00,$00,$00,$00,$31,$1A,$04,$1C,$5B  ; tela 054
    db $27,$D7,$30,$E0,$63,$00,$9B,$01,$00,$00  ; tela 055
    db $B2,$00,$FE,$00,$56,$00,$15,$00,$32,$00  ; tela 056
    db $98,$00,$A1,$05,$73,$00,$15,$00,$58,$88  ; tela 057
    db $00,$00,$00,$AB,$18,$00,$82,$00,$00,$00  ; tela 058
    db $5B,$9B,$00,$A0,$5A,$00,$80,$08,$00,$00  ; tela 059
    db $7A,$00,$10,$00,$55,$00,$0A,$00,$5A,$8A  ; tela 060
    db $00,$00,$00,$00,$19,$20,$1C,$00,$3A,$94  ; tela 061
    db $6E,$9E,$00,$00,$00,$00,$1D,$00,$6E,$9E  ; tela 062
    db $00,$00,$00,$0E,$05,$00,$01,$00,$00,$00  ; tela 063
    db $2E,$4E,$D9,$00,$77,$00,$1E,$00,$BA,$00  ; tela 064
    db $85,$65,$20,$00,$C6,$40,$1F,$70,$24,$DE  ; tela 065
    db $B2,$D2,$17,$00,$6C,$30,$01,$00,$B2,$D2  ; tela 066
    db $00,$00,$00,$00,$14,$31,$20,$00,$00,$00  ; tela 067
    db $7C,$00,$00,$A0,$DC,$40,$8F,$00,$76,$00  ; tela 068
    db $B4,$D4,$10,$00,$4A,$03,$09,$00,$63,$73  ; tela 069
    db $4D,$CD,$CE,$00,$79,$00,$02,$00,$2F,$4F  ; tela 070
    db $4B,$BF,$11,$00,$D8,$00,$A1,$00,$4E,$B1  ; tela 071
    db $00,$00,$00,$C0,$BD,$00,$21,$00,$00,$00  ; tela 072
    db $00,$00,$00,$03,$00,$00,$82,$00,$00,$00  ; tela 073
    db $55,$C5,$33,$00,$5E,$00,$22,$00,$1A,$8A  ; tela 074
    db $64,$E7,$1D,$00,$7B,$00,$05,$00,$0A,$38  ; tela 075
    db $00,$00,$00,$87,$00,$00,$23,$0C,$00,$00  ; tela 076
    db $D9,$00,$05,$00,$00,$00,$00,$04,$09,$29  ; tela 077
    db $32,$B2,$33,$00,$48,$40,$09,$00,$08,$E8  ; tela 078
    db $7B,$00,$06,$00,$89,$80,$04,$00,$1B,$0B  ; tela 079
    db $AE,$00,$00,$03,$50,$00,$A4,$00,$A1,$D1  ; tela 080
    db $27,$47,$54,$00,$71,$00,$25,$00,$23,$43  ; tela 081
    db $E4,$00,$00,$C0,$62,$00,$26,$08,$00,$00  ; tela 082
    db $A2,$00,$00,$01,$C1,$22,$89,$00,$32,$A7  ; tela 083
    db $00,$00,$00,$0A,$1C,$30,$01,$00,$9C,$AC  ; tela 084
    db $4A,$B8,$31,$00,$08,$00,$8B,$80,$62,$8C  ; tela 085
    db $00,$00,$0B,$00,$6E,$40,$27,$00,$E5,$C5  ; tela 086
    db $00,$00,$00,$00,$00,$30,$28,$04,$AD,$DD  ; tela 087
    db $6F,$9B,$00,$00,$56,$39,$29,$00,$4E,$84  ; tela 088
    db $00,$00,$0D,$00,$7E,$03,$19,$00,$3A,$00  ; tela 089
    db $B4,$D4,$90,$A9,$CC,$00,$8C,$00,$7F,$A1  ; tela 090
    db $00,$00,$00,$01,$00,$03,$21,$74,$5D,$9D  ; tela 091
    db $E5,$00,$33,$00,$85,$00,$95,$50,$E5,$00  ; tela 092
    db $00,$00,$03,$00,$4D,$00,$2A,$00,$78,$00  ; tela 093
    db $6E,$9E,$00,$00,$4F,$00,$00,$00,$6B,$96  ; tela 094
    db $22,$00,$EE,$00,$7D,$01,$00,$00,$0A,$3A  ; tela 095
    db $27,$00,$20,$A3,$44,$00,$02,$08,$00,$00  ; tela 096
    db $00,$00,$01,$00,$04,$26,$09,$00,$D3,$00  ; tela 097
    db $02,$00,$DF,$0E,$60,$00,$2B,$00,$93,$B2  ; tela 098
    db $34,$74,$00,$00,$41,$00,$AC,$70,$64,$A4  ; tela 099
    db $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; tela 100
    db $57,$A7,$00,$00,$1F,$00,$2D,$00,$00,$00  ; tela 101
    db $00,$00,$00,$04,$04,$38,$89,$00,$AC,$CD  ; tela 102
    db $9D,$BD,$00,$0C,$42,$04,$2E,$00,$1D,$4D  ; tela 103
    db $5C,$DC,$00,$00,$C5,$39,$09,$50,$2C,$4C  ; tela 104
    db $74,$AE,$00,$00,$00,$00,$AF,$04,$44,$54  ; tela 105
    db $53,$BF,$30,$00,$43,$22,$09,$00,$83,$93  ; tela 106
    db $00,$00,$00,$07,$67,$22,$09,$00,$DB,$00  ; tela 107
    db $32,$00,$A0,$00,$0C,$00,$12,$00,$B4,$E4  ; tela 108
    db $2D,$6D,$03,$0D,$44,$00,$B0,$00,$2D,$6D  ; tela 109
    db $05,$EC,$0D,$00,$10,$30,$31,$00,$38,$68  ; tela 110
    db $00,$00,$00,$A0,$00,$00,$32,$06,$61,$81  ; tela 111
    db $58,$00,$7A,$03,$46,$00,$0F,$03,$58,$88  ; tela 112
    db $00,$00,$00,$E0,$48,$00,$B3,$08,$00,$00  ; tela 113
    db $52,$32,$55,$00,$69,$00,$00,$00,$52,$32  ; tela 114
    db $3B,$00,$03,$02,$4A,$03,$8B,$80,$5A,$8A  ; tela 115
    db $A9,$C9,$E0,$80,$4B,$00,$B4,$08,$00,$00  ; tela 116
    db $1C,$E2,$00,$C0,$24,$00,$02,$00,$00,$00  ; tela 117
    db $BC,$EC,$00,$A0,$8C,$00,$B5,$50,$00,$00  ; tela 118
    db $C2,$E2,$00,$00,$00,$22,$36,$64,$83,$D3  ; tela 119
    db $6D,$8D,$00,$89,$54,$0C,$82,$00,$00,$00  ; tela 120
    db $02,$E2,$01,$00,$4F,$00,$02,$03,$BF,$00  ; tela 121
    db $59,$A9,$03,$00,$1B,$00,$37,$00,$32,$00  ; tela 122
    db $BC,$FC,$00,$0F,$00,$00,$38,$00,$BC,$F4  ; tela 123
    db $23,$D3,$00,$00,$00,$00,$01,$64,$23,$D3  ; tela 124
    db $02,$32,$FE,$00,$4E,$00,$39,$00,$92,$C2  ; tela 125
    db $00,$00,$03,$0F,$10,$38,$31,$00,$5B,$BB  ; tela 126
    db $2A,$8A,$30,$0F,$50,$00,$3A,$00,$00,$00  ; tela 127
    db $00,$00,$00,$0F,$00,$00,$BB,$04,$00,$00  ; tela 128
    db $26,$56,$00,$07,$F1,$41,$16,$00,$25,$45  ; tela 129
    db $87,$B7,$0C,$07,$92,$02,$00,$00,$87,$B7  ; tela 130
    db $21,$00,$C0,$A7,$73,$00,$02,$08,$00,$00  ; tela 131
    db $A8,$D8,$70,$80,$75,$00,$3C,$00,$02,$22  ; tela 132
    db $82,$62,$22,$00,$96,$00,$3D,$00,$82,$62  ; tela 133
    db $00,$00,$00,$00,$00,$03,$BE,$05,$68,$88  ; tela 134
    db $CC,$F4,$01,$A0,$00,$00,$BF,$04,$FE,$00  ; tela 135
    db $49,$B9,$00,$00,$46,$00,$02,$00,$49,$B9  ; tela 136
    db $3D,$AD,$00,$00,$44,$00,$02,$00,$3D,$AD  ; tela 137
    db $41,$B1,$00,$00,$46,$00,$02,$00,$41,$B1  ; tela 138
    db $46,$B6,$00,$00,$44,$00,$02,$00,$46,$B6  ; tela 139
    db $43,$B3,$00,$00,$46,$00,$02,$00,$43,$B3  ; tela 140
    db $4B,$BB,$00,$00,$44,$00,$02,$00,$4B,$BB  ; tela 141
    db $44,$B4,$00,$00,$46,$00,$02,$00,$44,$B4  ; tela 142
    db $47,$B7,$00,$00,$44,$00,$02,$00,$47,$B7  ; tela 143
    db $4E,$BE,$00,$00,$46,$00,$02,$00,$4E,$BE  ; tela 144
    db $4C,$BC,$00,$00,$44,$00,$02,$00,$4C,$BC  ; tela 145
    db $4F,$BF,$00,$00,$46,$00,$02,$00,$4F,$BF  ; tela 146
    db $72,$00,$11,$00,$84,$00,$02,$00,$72,$00  ; tela 147
    db $75,$00,$11,$00,$86,$00,$02,$00,$75,$00  ; tela 148
    db $78,$00,$11,$00,$84,$00,$02,$00,$78,$00  ; tela 149
    db $7A,$00,$11,$00,$86,$00,$02,$00,$7A,$00  ; tela 150
    db $00,$00,$00,$09,$4F,$20,$09,$00,$00,$00  ; tela 151
    db $00,$00,$00,$01,$6E,$00,$0C,$00,$00,$00  ; tela 152
    db $00,$00,$00,$02,$4E,$00,$40,$00,$00,$00  ; tela 153
    db $00,$00,$00,$03,$6E,$00,$41,$00,$00,$00  ; tela 154
    db $00,$00,$00,$04,$4E,$00,$42,$00,$00,$00  ; tela 155
    db $00,$00,$00,$05,$6E,$00,$43,$00,$00,$00  ; tela 156
    db $00,$00,$00,$06,$4E,$00,$44,$00,$00,$00  ; tela 157
    db $00,$00,$00,$07,$6E,$00,$45,$00,$00,$00  ; tela 158
    db $48,$A8,$03,$00,$4E,$04,$02,$61,$21,$C2  ; tela 159
    db $00,$00,$00,$00,$25,$0C,$02,$00,$D4,$00  ; tela 160
    db $02,$E2,$04,$00,$04,$00,$0F,$00,$B2,$D2  ; tela 161
    db $7D,$F5,$00,$00,$00,$30,$46,$04,$73,$AD  ; tela 162
    db $58,$98,$03,$00,$00,$00,$01,$03,$58,$98  ; tela 163
    db $81,$B1,$03,$01,$B7,$31,$20,$00,$21,$51  ; tela 164
    db $43,$D3,$00,$00,$00,$22,$47,$04,$9A,$BA  ; tela 165
    db $BF,$00,$30,$A0,$58,$00,$48,$00,$00,$00  ; tela 166
    db $6E,$D4,$00,$C0,$00,$00,$49,$0C,$00,$00  ; tela 167
    db $5C,$9C,$00,$00,$5C,$03,$8B,$80,$5C,$9C  ; tela 168
    db $00,$00,$00,$00,$7A,$23,$CA,$00,$4D,$AD  ; tela 169
    db $52,$D2,$11,$00,$59,$00,$00,$00,$52,$D2  ; tela 170
    db $4A,$AA,$30,$00,$7B,$00,$4B,$00,$72,$F5  ; tela 171
    db $BC,$00,$05,$03,$5D,$00,$4C,$00,$2C,$0C  ; tela 172
    db $F4,$00,$00,$04,$00,$20,$98,$04,$5E,$8E  ; tela 173
    db $00,$00,$00,$8B,$18,$00,$01,$00,$00,$00  ; tela 174
    db $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; tela 175
    db $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; tela 176
    db $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; tela 177
    db $18,$48,$00,$00,$7E,$31,$4D,$00,$00,$00  ; tela 178
    db $4F,$AF,$00,$00,$5D,$00,$02,$00,$6F,$8F  ; tela 179
    db $42,$00,$70,$A6,$7C,$00,$00,$00,$00,$00  ; tela 180
    db $25,$00,$DD,$07,$41,$00,$15,$00,$25,$00  ; tela 181
    db $00,$00,$00,$A0,$10,$00,$CE,$08,$00,$00  ; tela 182
    db $00,$00,$00,$E0,$46,$00,$4F,$58,$00,$00  ; tela 183
    db $00,$00,$00,$81,$68,$80,$92,$08,$00,$00  ; tela 184
    db $00,$00,$00,$00,$00,$03,$18,$07,$6D,$8D  ; tela 185
    db $23,$53,$33,$00,$49,$26,$09,$00,$92,$D1  ; tela 186
    db $8D,$B3,$03,$03,$54,$39,$09,$00,$24,$54  ; tela 187
    db $2F,$5F,$00,$0D,$56,$26,$09,$00,$8B,$BB  ; tela 188
    db $C8,$00,$A0,$00,$4B,$39,$09,$00,$36,$64  ; tela 189
    db $22,$00,$DA,$00,$4D,$26,$09,$00,$C2,$00  ; tela 190
    db $84,$B4,$09,$00,$50,$39,$09,$00,$92,$B2  ; tela 191
    db $A6,$C6,$A3,$00,$51,$26,$09,$00,$36,$C6  ; tela 192
    db $9C,$BC,$03,$02,$52,$39,$09,$00,$29,$59  ; tela 193
    db $22,$00,$D0,$E0,$76,$00,$0E,$00,$00,$00  ; tela 194
    db $25,$00,$D0,$A0,$D9,$00,$80,$00,$00,$00  ; tela 195
    db $00,$00,$03,$03,$00,$00,$50,$00,$D7,$00  ; tela 196
    db $00,$00,$00,$0B,$00,$22,$D1,$04,$B5,$00  ; tela 197
    db $00,$00,$00,$C0,$04,$00,$52,$08,$00,$00  ; tela 198
    db $E9,$00,$00,$0D,$12,$22,$53,$00,$39,$59  ; tela 199
    db $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; tela 200
    db $77,$00,$00,$0F,$00,$00,$D4,$00,$77,$00  ; tela 201
    db $7C,$00,$00,$00,$00,$00,$01,$00,$00,$00  ; tela 202
    db $00,$00,$0C,$00,$00,$00,$01,$00,$42,$C2  ; tela 203
    db $00,$00,$0F,$00,$00,$00,$01,$00,$4A,$CA  ; tela 204
    db $00,$00,$04,$00,$00,$00,$01,$00,$48,$C8  ; tela 205
    db $00,$00,$09,$00,$00,$00,$01,$00,$45,$C5  ; tela 206
    db $00,$00,$0D,$00,$00,$00,$01,$00,$29,$A9  ; tela 207
    db $00,$00,$03,$00,$00,$00,$01,$00,$4D,$CD  ; tela 208
    db $00,$00,$01,$00,$00,$00,$01,$00,$53,$D3  ; tela 209
    db $00,$00,$00,$01,$00,$31,$55,$04,$00,$00  ; tela 210
    db $00,$00,$00,$E0,$00,$00,$02,$04,$00,$00  ; tela 211
    db $00,$00,$00,$A0,$08,$00,$02,$00,$00,$00  ; tela 212
    db $00,$00,$00,$E0,$10,$00,$02,$00,$00,$00  ; tela 213
    db $00,$00,$00,$A0,$18,$00,$02,$00,$00,$00  ; tela 214
    db $00,$00,$00,$E0,$00,$00,$1B,$01,$00,$00  ; tela 215
    db $00,$00,$00,$A0,$00,$00,$0B,$02,$00,$00  ; tela 216
    db $00,$00,$00,$E0,$00,$00,$18,$03,$00,$00  ; tela 217
    db $00,$00,$00,$A0,$00,$00,$02,$40,$00,$00  ; tela 218
    db $00,$00,$00,$E0,$00,$00,$02,$50,$00,$00  ; tela 219
    db $00,$00,$00,$A0,$00,$00,$0B,$80,$00,$00  ; tela 220
    db $00,$00,$00,$E0,$00,$00,$8B,$80,$00,$00  ; tela 221
    db $00,$00,$00,$A0,$00,$00,$00,$00,$00,$00  ; tela 222
    db $00,$00,$00,$E0,$00,$00,$80,$00,$00,$00  ; tela 223
    db $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; tela 224
    db $00,$00,$00,$E0,$04,$00,$02,$00,$00,$00  ; tela 225
    db $00,$00,$00,$A0,$00,$00,$D6,$04,$00,$00  ; tela 226
    db $00,$00,$00,$E0,$00,$00,$56,$04,$00,$00  ; tela 227
    db $00,$00,$00,$80,$00,$00,$86,$0C,$00,$00  ; tela 228
    db $00,$00,$00,$C0,$00,$00,$06,$0C,$00,$00  ; tela 229
    db $00,$00,$00,$00,$00,$26,$09,$00,$00,$00  ; tela 230
    db $00,$00,$00,$00,$00,$39,$09,$00,$00,$00  ; tela 231
    db $00,$00,$00,$E0,$00,$80,$12,$00,$00,$00  ; tela 232
    db $00,$00,$00,$80,$00,$80,$EF,$08,$00,$00  ; tela 233
    db $00,$00,$0A,$00,$41,$00,$57,$00,$A6,$C6  ; tela 234
    db $76,$00,$13,$00,$E7,$00,$58,$00,$62,$82  ; tela 235
    db $3A,$00,$76,$00,$48,$00,$59,$40,$2A,$0A  ; tela 236
    db $21,$D1,$00,$00,$49,$00,$00,$00,$21,$D1  ; tela 237
    db $BC,$00,$AA,$E0,$8D,$00,$00,$00,$BC,$00  ; tela 238
    db $23,$53,$33,$01,$D6,$22,$5A,$00,$84,$93  ; tela 239
    db $00,$00,$0D,$00,$00,$00,$10,$00,$72,$A2  ; tela 240
    db $00,$00,$0F,$00,$74,$00,$01,$00,$82,$B2  ; tela 241
    db $07,$00,$00,$0F,$24,$34,$5B,$00,$84,$AC  ; tela 242
    db $79,$A9,$00,$0F,$57,$00,$01,$00,$79,$A9  ; tela 243
    db $6D,$9D,$00,$0F,$77,$00,$01,$00,$6D,$9D  ; tela 244
    db $71,$A1,$00,$0F,$57,$00,$01,$00,$71,$A1  ; tela 245
    db $76,$A6,$00,$0F,$77,$00,$01,$00,$76,$A6  ; tela 246
    db $73,$A3,$00,$0F,$57,$00,$01,$00,$73,$A3  ; tela 247
    db $7B,$AB,$00,$0F,$77,$00,$01,$00,$7B,$AB  ; tela 248
    db $74,$A4,$00,$0F,$57,$00,$01,$00,$74,$A4  ; tela 249
    db $77,$A7,$00,$0F,$77,$00,$01,$00,$77,$A7  ; tela 250
    db $7E,$AE,$00,$0F,$57,$00,$01,$00,$7E,$AE  ; tela 251
    db $7C,$AC,$00,$0F,$77,$00,$01,$00,$7C,$AC  ; tela 252
    db $7F,$AF,$00,$0F,$57,$00,$01,$00,$7F,$AF  ; tela 253
    db $22,$00,$DD,$0F,$7D,$00,$5C,$00,$22,$00  ; tela 254
    db $25,$00,$DD,$0F,$7D,$00,$5C,$00,$25,$00  ; tela 255
    db $28,$00,$DD,$0F,$7D,$00,$5C,$00,$28,$00  ; tela 256
    db $2A,$00,$DD,$0F,$7D,$00,$5C,$00,$2A,$00  ; tela 257
    db $00,$00,$00,$0F,$25,$00,$01,$00,$00,$00  ; tela 258
    db $00,$00,$03,$0F,$78,$0C,$5D,$50,$B2,$00  ; tela 259
    db $53,$8F,$00,$07,$00,$31,$5E,$04,$64,$8C  ; tela 260
    db $6C,$D4,$00,$00,$00,$00,$5F,$04,$4D,$FD  ; tela 261
    db $D6,$00,$00,$00,$00,$00,$60,$04,$04,$D6  ; tela 262
    db $51,$81,$0A,$00,$BA,$00,$8B,$80,$A4,$C5  ; tela 263
    db $24,$44,$DA,$00,$5B,$03,$00,$00,$B4,$00  ; tela 264
    db $9C,$00,$12,$00,$5C,$00,$61,$03,$7D,$00  ; tela 265
    db $5C,$9C,$00,$A0,$50,$00,$62,$0A,$00,$00  ; tela 266
    db $22,$82,$33,$01,$73,$00,$63,$00,$52,$B2  ; tela 267
    db $A4,$C4,$FE,$00,$CF,$00,$64,$00,$24,$44  ; tela 268
    db $74,$84,$1D,$ED,$4C,$80,$65,$00,$00,$00  ; tela 269
    db $23,$33,$33,$00,$08,$02,$66,$00,$A3,$B3  ; tela 270
    db $2A,$AA,$30,$00,$52,$00,$67,$00,$2A,$AA  ; tela 271
    db $28,$A8,$30,$00,$72,$00,$67,$00,$28,$A8  ; tela 272
    db $25,$A5,$30,$00,$52,$00,$67,$00,$25,$A5  ; tela 273
    db $22,$A2,$30,$00,$72,$00,$67,$00,$22,$A2  ; tela 274
    db $2F,$AF,$30,$01,$5A,$00,$67,$00,$2F,$AF  ; tela 275
    db $2C,$AC,$30,$00,$7A,$00,$67,$00,$2C,$AC  ; tela 276
    db $21,$A1,$33,$00,$5A,$00,$67,$00,$21,$A1  ; tela 277
    db $27,$A7,$03,$02,$7A,$00,$67,$00,$27,$A7  ; tela 278
    db $44,$94,$33,$00,$54,$00,$68,$00,$44,$94  ; tela 279
    db $2B,$8B,$30,$00,$74,$00,$69,$00,$2B,$8B  ; tela 280
    db $53,$83,$30,$00,$54,$00,$6A,$00,$53,$83  ; tela 281
    db $26,$86,$33,$00,$74,$00,$6B,$00,$26,$86  ; tela 282
    db $A1,$D1,$33,$00,$56,$00,$6C,$00,$A1,$D1  ; tela 283
    db $2D,$CD,$03,$00,$76,$00,$6D,$00,$2D,$CD  ; tela 284
    db $29,$59,$30,$03,$56,$00,$6E,$00,$29,$59  ; tela 285
    db $52,$D2,$12,$00,$A8,$00,$02,$00,$52,$D2  ; tela 286
    db $55,$D5,$12,$00,$88,$00,$02,$00,$55,$D5  ; tela 287
    db $58,$D8,$12,$00,$A9,$00,$02,$00,$58,$D8  ; tela 288
    db $5A,$DA,$12,$00,$89,$00,$02,$00,$5A,$DA  ; tela 289
    db $39,$69,$21,$00,$4B,$00,$02,$00,$39,$69  ; tela 290
    db $4D,$CD,$12,$00,$C2,$00,$02,$00,$5D,$DD  ; tela 291
    db $51,$D1,$12,$00,$82,$00,$02,$00,$51,$D1  ; tela 292
    db $56,$D6,$12,$00,$61,$00,$02,$00,$56,$D6  ; tela 293
    db $53,$D3,$12,$00,$41,$00,$02,$00,$53,$D3  ; tela 294
    db $5B,$DB,$12,$00,$D4,$00,$02,$00,$5B,$DB  ; tela 295
    db $54,$D4,$12,$00,$94,$00,$02,$00,$54,$D4  ; tela 296
    db $57,$D7,$12,$00,$FB,$00,$02,$00,$57,$D7  ; tela 297
    db $5C,$9C,$21,$00,$5B,$00,$02,$00,$5C,$9C  ; tela 298
    db $5F,$DF,$12,$00,$5A,$00,$02,$00,$5F,$DF  ; tela 299
    db $00,$00,$00,$C0,$7F,$00,$02,$00,$00,$00  ; tela 300
    db $00,$00,$00,$81,$5F,$00,$82,$00,$00,$00  ; tela 301
    db $00,$00,$00,$C2,$7F,$00,$02,$00,$00,$00  ; tela 302
    db $00,$00,$00,$83,$5F,$00,$82,$00,$00,$00  ; tela 303
    db $00,$00,$00,$C4,$7F,$00,$02,$00,$00,$00  ; tela 304
    db $00,$00,$00,$85,$5F,$00,$82,$00,$00,$00  ; tela 305
    db $00,$00,$00,$C6,$7F,$00,$02,$00,$00,$00  ; tela 306
    db $00,$00,$00,$87,$5F,$00,$82,$00,$00,$00  ; tela 307
    db $00,$00,$00,$C7,$BF,$00,$02,$00,$00,$00  ; tela 308
    db $00,$00,$00,$87,$DF,$00,$82,$00,$00,$00  ; tela 309
    db $D1,$00,$10,$C0,$7F,$00,$02,$00,$00,$00  ; tela 310
    db $00,$00,$00,$80,$5F,$00,$82,$08,$00,$00  ; tela 311
    db $71,$00,$00,$C7,$7F,$00,$02,$00,$00,$00  ; tela 312
    db $00,$00,$00,$A0,$07,$04,$12,$00,$00,$00  ; tela 313

    ; Bytes finais da linha BASIC 0 após a tabela de telas.
PREENCHIMENTO_FINAL_REM:
    db $FF,$00,$FF,$00,$FF,$00  ; $987C

    ASSERT $ == $9882
    db $76  ; terminador do REM da linha 0

; Linha BASIC 20. Os dígitos exibidos por LIST usam o conjunto de caracteres do ZX81.
BASIC_LINHA_20:
    db $00,$14
    dw BASIC_LINHA_16000_REM - CorpoLinha20
CorpoLinha20:
    db $F9,$D4  ; RAND USR
    db $1E,$1F,$1C,$21,$1C  ; 23050
    db $7E,$8F,$34,$14,$00,$00  ; representação numérica do BASIC
    db $76

; Linha BASIC 16000 REM. Créditos em códigos de vídeo do ZX81.
BASIC_LINHA_16000_REM:
    db $3E,$80
    dw VariaveisBASIC - CorpoLinha16000
CorpoLinha16000:
    db $EA  ; REM
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$17,$2A,$32,$00
    db $27,$3A,$38,$28,$26,$00,$29,$34,$38,$00,$39,$2A,$38,$34,$3A,$37
    db $34,$38,$17,$00,$00,$00,$00,$00,$00,$00,$00,$27,$3E,$00,$39,$26
    db $29,$2A,$3A,$00,$28,$34,$37,$2E,$33,$2C,$26,$00,$29,$26,$00,$38
    db $2E,$31,$3B,$26,$00,$00,$00,$00,$00,$00,$1E,$1C,$1D,$25,$00,$3B
    db $2A,$37,$38,$2E,$34,$33,$00,$35,$37,$34,$2C,$37,$26,$32,$32,$2A
    db $29,$00,$27,$3E,$00,$00,$00,$00,$00,$00,$00,$00,$00,$30,$2A,$31
    db $31,$3E,$00,$26,$27,$37,$26,$33,$39,$2A,$38,$00,$32,$3A,$37,$39
    db $26,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$32,$3A,$38,$2E
    db $28,$00,$27,$3E,$00,$35,$2A,$29,$37,$34,$00,$35,$2E,$32,$2A,$33
    db $39,$26,$00,$00,$00,$00,$00,$00,$00,$38,$2B,$3D,$00,$35,$31,$26
    db $3E,$2A,$37,$00,$27,$3E,$00,$28,$2D,$26,$37,$31,$2E,$2A,$00,$37
    db $34,$27,$38,$34,$33,$00,$00,$00,$00,$00,$00,$32,$3A,$38,$2E,$28
    db $00,$35,$31,$26,$3E,$2A,$37,$00,$27,$3E,$00,$26,$33,$29,$3E,$00
    db $37,$2A,$26
    db $76  ; terminador do REM

VariaveisBASIC:
    db $80  ; fim das variáveis BASIC
FimSnapshot:
    ASSERT $ == $998F
