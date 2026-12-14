; ===========================================================
; EM BUSCA DOS TESOUROS — fonte do snapshot original ebdt.p
; ===========================================================
; Comentários do caderno de Tadeu Curinga e da listagem Ghidra.
; Os endereços nos comentários são de RAM. “Pág.” é a numeração da folha.
; Referência para a numeração no PDF: docs/Caderno_Tadeu_Curinga_completo.md.
; Os bytes emitidos reproduzem golden/ebdt.p.

; Convenção para dados que viram caracteres no vídeo do ZX81 (ROM, tabela $1E00).
; DB emite os valores hexadecimais. A prévia Unicode está só no comentário.
; $00 ␠   $01 ▘   $02 ▝   $03 ▀   $04 ▖   $05 ▌   $06 ▞   $07 ▛
; $80 █   $81 ▟   $82 ▙   $83 ▄   $84 ▜   $85 ▐   $86 ▚   $87 ▗
; Quadriculados: $08 ▒ (U+2592) e $88 🮐 (U+1FB90), de fases opostas.
; $09 🮏 (U+1FB8F): branco em cima, quadriculado embaixo.
; $0A 🮎 (U+1FB8E): quadriculado em cima, branco embaixo.
; $89 🮑 (U+1FB91): preto em cima, quadriculado inverso embaixo.
; $8A 🮒 (U+1FB92): quadriculado inverso em cima, preto embaixo.
; Os glifos U+1FBxx pertencem ao bloco Symbols for Legacy Computing (Unicode 13.0).
; $1C–$25: 0–9. $26–$3F: A–Z. Bit 7 inverte os caracteres de vídeo.
; ⟨inv:X⟩ indica a versão invertida de X. $76 encerra uma linha de vídeo.
; Exemplo de PONTOS: db $35,$34,$33,$39,$34,$38
; Os bytes de dimensões, controle, movimento e registros de tela são dados numéricos.

    OUTPUT "ebdt_reconstruido.p"

    ORG $4009

; -----------------------------------------------------------
; 1. SYSTEM VARIABLES ($4009 - $403B)
; -----------------------------------------------------------
SysVars:
VERSN: db $00
E_PPC: dw $0001
D_FILE: dw DisplayFile  ; Ponteiro da página exibida (págs. 76 e 79).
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
LAST_K: dw $FFFF  ; Palavra de teclado usada tanto no jogo real como na demonstração (pág. 3).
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

; LINHA 0: 0 REM ...
Line1:
    db $00, 0
    dw Line1End - Line1Text
Line1Text:
    db $EA ; REM
    
    ; >> CÓDIGO ASSEMBLY ($4082 / 16514) <<
start_asm:
    ASSERT start_asm == $4082

    ; Código Z80 e símbolos da listagem anotada do Ghidra.
    ; DB preserva tabelas, lacunas e codificações que exigem bytes literais.
    ; Caderno, pág. 163 (PDF 169). «A nova apresentação». Começa no endereço de entrada 4082; as
    ; primeiras linhas incorporam a espera que falta na folha 153. A margem marca os pontos de
    ; ajuste de tempo antes e depois de desenhar as cortinas.
    CALL $0A2A                                       ; $4082  Entrada de RAND USR 16514. A apresentação executa uma única vez (págs. 153 e 163).
    LD A,$64                                         ; $4085  Tempo inicial da apresentação (pág. 163).
    CALL L_410D                                      ; $4087
    XOR A                                            ; $408A
    LD ($4022),A                                     ; $408B
    LD HL,(D_FILE)                                   ; $408E  HL aponta para o arquivo de vídeo normal.
    LD BC,$17B                                       ; $4091
    ADD HL,BC                                        ; $4094
    LD BC,$20C                                       ; $4095

L_4098:
    CALL L_40AF                                      ; $4098  Desenha o contorno cinza do quadrado que está se abrindo (pág. 153).
    LD DE,$21                                        ; $409B  Uma linha de vídeo: 32 caracteres mais o terminador.
    ADD HL,DE                                        ; $409E
    LD A,$1E                                         ; $409F
    CALL L_410D                                      ; $40A1
    DEC C                                            ; $40A4
    JR Z,L_40D7                                      ; $40A5
    CALL L_40B3                                      ; $40A7  Desenha o contorno preto antes de ampliar o quadrado.
    DEC HL                                           ; $40AA
    INC B                                            ; $40AB
    INC B                                            ; $40AC
    JR L_4098                                        ; $40AD

L_40AF:
    LD A,$8                                          ; $40AF  Caractere semigráfico cinza para o contorno.
    JR L_40B5                                        ; $40B1

L_40B3:
    LD A,$80                                         ; $40B3  Caractere de quadrado preto.

L_40B5:
    PUSH BC                                          ; $40B5

L_40B6:
    LD (HL),A                                        ; $40B6
    INC HL                                           ; $40B7
    DJNZ L_40B6                                      ; $40B8
    DEC HL                                           ; $40BA
    POP BC                                           ; $40BB
    PUSH BC                                          ; $40BC
    LD DE,$21                                        ; $40BD

L_40C0:
    LD (HL),A                                        ; $40C0
    ADD HL,DE                                        ; $40C1
    DJNZ L_40C0                                      ; $40C2
    LD DE,$FFDF                                      ; $40C4
    ADD HL,DE                                        ; $40C7
    POP BC                                           ; $40C8
    PUSH BC                                          ; $40C9

L_40CA:
    LD (HL),A                                        ; $40CA
    DEC HL                                           ; $40CB
    DJNZ L_40CA                                      ; $40CC
    INC HL                                           ; $40CE
    POP BC                                           ; $40CF
    PUSH BC                                          ; $40D0

L_40D1:
    LD (HL),A                                        ; $40D1
    ADD HL,DE                                        ; $40D2
    DJNZ L_40D1                                      ; $40D3
    POP BC                                           ; $40D5
    RET                                              ; $40D6

L_40D7:
    LD C,$17                                         ; $40D7

L_40D9:
    DEC HL                                           ; $40D9
    LD A,(HL)                                        ; $40DA
    CP $76                                           ; $40DB  Já alcançou a quebra de linha ZX81?
    JR Z,L_4117                                      ; $40DD
    PUSH HL                                          ; $40DF
    INC HL                                           ; $40E0
    ADD HL,DE                                        ; $40E1
    CALL L_40F4                                      ; $40E2
    POP HL                                           ; $40E5
    PUSH HL                                          ; $40E6
    INC C                                            ; $40E7
    INC C                                            ; $40E8
    CALL L_40FA                                      ; $40E9
    POP HL                                           ; $40EC
    LD A,$1E                                         ; $40ED
    CALL L_410D                                      ; $40EF
    JR L_40D9                                        ; $40F2

L_40F4:
    LD A,$80                                         ; $40F4  Traço preto da lista, com 22 linhas.
    LD B,$16                                         ; $40F6
    JR L_40FE                                        ; $40F8

L_40FA:
    LD A,$8                                          ; $40FA  Traço cinza da lista, com 24 linhas.
    LD B,$18                                         ; $40FC

L_40FE:
    PUSH HL                                          ; $40FE
    PUSH BC                                          ; $40FF
    LD (HL),A                                        ; $4100
    LD B,$0                                          ; $4101
    ADD HL,BC                                        ; $4103
    LD (HL),A                                        ; $4104
    POP BC                                           ; $4105
    POP HL                                           ; $4106
    ADD HL,DE                                        ; $4107
    DJNZ L_40FE                                      ; $4108
    RET                                              ; $410A

L_410B:
    LD A,$F                                          ; $410B

L_410D:
    PUSH HL                                          ; $410D  Entrada de espera com duração em A. HL é preservado.
    LD HL,$0                                         ; $410E

L_4111:
    CP H                                             ; $4111
    INC HL                                           ; $4112
    JR NZ,L_4111                                     ; $4113
    POP HL                                           ; $4115
    RET                                              ; $4116

L_4117:
    LD A,$96                                         ; $4117  Tempo antes de imprimir as cortinas (pág. 163).
    CALL L_410D                                      ; $4119
    PUSH HL                                          ; $411C
    LD BC,$18E                                       ; $411D
    ADD HL,BC                                        ; $4120
    LD B,$1E                                         ; $4121  Largura da faixa: 30 caracteres (págs. 98, 156 e 163).

L_4123:
    LD (HL),$8A                                      ; $4123
    INC HL                                           ; $4125
    DJNZ L_4123                                      ; $4126
    POP HL                                           ; $4128
    LD E,$31                                         ; $4129
    ADD HL,DE                                        ; $412B
    PUSH HL                                          ; $412C
    LD E,$1F                                         ; $412D
    LD C,$16                                         ; $412F

L_4131:
    LD B,$2                                          ; $4131

L_4133:
    LD (HL),D                                        ; $4133
    INC HL                                           ; $4134
    DJNZ L_4133                                      ; $4135
    ADD HL,DE                                        ; $4137
    DEC C                                            ; $4138
    JR NZ,L_4131                                     ; $4139
    POP HL                                           ; $413B
    LD E,$62                                         ; $413C
    ADD HL,DE                                        ; $413E
    PUSH HL                                          ; $413F
    LD BC,$4198                                      ; $4140
    LD DE,$1                                         ; $4143
    CALL L_4168                                      ; $4146
    POP HL                                           ; $4149
    INC HL                                           ; $414A
    INC HL                                           ; $414B
    INC HL                                           ; $414C
    PUSH HL                                          ; $414D
    INC BC                                           ; $414E
    LD DE,$FFFF                                      ; $414F
    CALL L_4168                                      ; $4152
    POP HL                                           ; $4155
    LD E,$8D                                         ; $4156
    ADD HL,DE                                        ; $4158
    LD B,$1E                                         ; $4159

L_415B:
    CALL L_410B                                      ; $415B  Espera depois de imprimir as cortinas (pág. 163).
    DJNZ L_415B                                      ; $415E
    LD C,$7                                          ; $4160
    CALL L_41C0                                      ; $4162
    JP L_4302                                        ; $4165

L_4168:
    LD A,(BC)                                        ; $4168

L_4169:
    BIT $5,A                                         ; $4169
    JR NZ,L_4174                                     ; $416B
    INC HL                                           ; $416D
    BIT $4,A                                         ; $416E
    JR NZ,L_4174                                     ; $4170
    DEC HL                                           ; $4172
    DEC HL                                           ; $4173

L_4174:
    AND $F                                           ; $4174
    BIT $3,A                                         ; $4176
    RES $3,A                                         ; $4178
    JR Z,L_417E                                      ; $417A
    ADD A,$80                                        ; $417C

L_417E:
    LD (HL),A                                        ; $417E
    PUSH HL                                          ; $417F

L_4180:
    ADD HL,DE                                        ; $4180
    LD A,(HL)                                        ; $4181
    CP $0                                            ; $4182
    JR Z,L_418A                                      ; $4184
    LD (HL),$0                                       ; $4186
    JR L_4180                                        ; $4188

L_418A:
    POP HL                                           ; $418A
    PUSH DE                                          ; $418B
    LD DE,$21                                        ; $418C
    ADD HL,DE                                        ; $418F
    ; Caderno, pág. 164 (PDF 170). Nova apresentação. Código ao lado de dados de desenho.
    POP DE                                           ; $4190
    INC BC                                           ; $4191
    LD A,(BC)                                        ; $4192
    CP $C9                                           ; $4193  C9 na tabela é um terminador lido como dado (págs. 100, 158 e 163).
    JR NZ,L_4169                                     ; $4195
    RET                                              ; $4197
    ; $4198–$41BF: bytes da imagem RAM.
    db $25,$25,$21,$20,$45,$20,$41,$41,$20,$20,$20,$20,$45,$25,$25,$25
    db $20,$20,$20,$C9,$2D,$2D,$22,$20,$1D,$20,$12,$12,$20,$20,$20,$20
    db $1D,$2D,$2D,$2D,$20,$20,$20,$C9

L_41C0:
    PUSH HL                                          ; $41C0
    LD B,$16                                         ; $41C1

L_41C3:
    LD DE,$1D                                        ; $41C3
    PUSH HL                                          ; $41C6

L_41C7:
    INC HL                                           ; $41C7
    LD A,(HL)                                        ; $41C8
    DEC HL                                           ; $41C9
    LD (HL),A                                        ; $41CA
    INC HL                                           ; $41CB
    CP D                                             ; $41CC
    JR NZ,L_41C7                                     ; $41CD
    POP HL                                           ; $41CF
    PUSH HL                                          ; $41D0
    ADD HL,DE                                        ; $41D1

L_41D2:
    DEC HL                                           ; $41D2
    LD A,(HL)                                        ; $41D3
    INC HL                                           ; $41D4
    LD (HL),A                                        ; $41D5
    DEC HL                                           ; $41D6
    CP D                                             ; $41D7
    JR NZ,L_41D2                                     ; $41D8
    POP HL                                           ; $41DA
    LD E,$21                                         ; $41DB
    ADD HL,DE                                        ; $41DD
    DJNZ L_41C3                                      ; $41DE
    LD A,$1E                                         ; $41E0
    CALL L_410D                                      ; $41E2
    POP HL                                           ; $41E5
    DEC C                                            ; $41E6
    JR NZ,L_41C0                                     ; $41E7
    RET                                              ; $41E9
    ; $41EA–$42F1: bytes da imagem RAM.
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

L_42F2:
    LD A,(DE)                                        ; $42F2
    CP $FF                                           ; $42F3
    RET Z                                            ; $42F5
    SUB $32                                          ; $42F6
    LD (HL),A                                        ; $42F8
    INC HL                                           ; $42F9
    INC DE                                           ; $42FA
    LD A,$F                                          ; $42FB
    CALL L_410D                                      ; $42FD
    JR L_42F2                                        ; $4300

L_4302:
    LD B,$19                                         ; $4302

L_4304:
    CALL L_410B                                      ; $4304
    DJNZ L_4304                                      ; $4307
    LD BC,$41EA                                      ; $4309

L_430C:
    LD A,(BC)                                        ; $430C
    CP D                                             ; $430D
    JR Z,L_4328                                      ; $430E
    BIT $7,A                                         ; $4310
    RES $7,A                                         ; $4312
    LD E,A                                           ; $4314
    JR Z,L_431C                                      ; $4315
    AND A                                            ; $4317
    SBC HL,DE                                        ; $4318
    JR L_431D                                        ; $431A

L_431C:
    ADD HL,DE                                        ; $431C

L_431D:
    INC BC                                           ; $431D
    LD A,(BC)                                        ; $431E
    LD (HL),A                                        ; $431F
    INC BC                                           ; $4320
    LD A,$F                                          ; $4321
    CALL L_410D                                      ; $4323
    JR L_430C                                        ; $4326

L_4328:
    LD B,$1E                                         ; $4328

L_432A:
    CALL L_410B                                      ; $432A
    DJNZ L_432A                                      ; $432D
    LD C,$5F                                         ; $432F
    ADD HL,BC                                        ; $4331
    LD (HL),$2A                                      ; $4332
    LD A,$32                                         ; $4334
    CALL L_410D                                      ; $4336
    LD C,$3C                                         ; $4339
    ADD HL,BC                                        ; $433B
    LD DE,$42E3                                      ; $433C
    CALL L_42F2                                      ; $433F
    LD A,$64                                         ; $4342
    CALL L_410D                                      ; $4344
    LD C,$3A                                         ; $4347
    ADD HL,BC                                        ; $4349
    LD DE,$42C1                                      ; $434A

L_434D:
    LD B,$3                                          ; $434D
    PUSH HL                                          ; $434F

L_4350:
    CALL L_439A                                      ; $4350
    INC HL                                           ; $4353
    CALL L_43A5                                      ; $4354
    INC DE                                           ; $4357
    PUSH BC                                          ; $4358
    LD BC,$20                                        ; $4359
    ADD HL,BC                                        ; $435C
    POP BC                                           ; $435D
    DJNZ L_4350                                      ; $435E
    LD A,$F                                          ; $4360
    CALL L_410D                                      ; $4362
    LD A,(DE)                                        ; $4365
    CP $88                                           ; $4366
    JR Z,L_43B2                                      ; $4368
    LD BC,$FFA7                                      ; $436A
    ADD HL,BC                                        ; $436D
    PUSH DE                                          ; $436E
    LD DE,$2B                                        ; $436F
    LD C,$3                                          ; $4372

L_4374:
    LD B,$A                                          ; $4374

L_4376:
    LD A,(HL)                                        ; $4376
    INC HL                                           ; $4377
    LD (HL),A                                        ; $4378
    DEC HL                                           ; $4379
    DEC HL                                           ; $437A
    DJNZ L_4376                                      ; $437B
    ADD HL,DE                                        ; $437D
    DEC C                                            ; $437E
    JR NZ,L_4374                                     ; $437F
    LD BC,$FF8A                                      ; $4381
    ADD HL,BC                                        ; $4384
    LD E,$17                                         ; $4385
    LD C,$3                                          ; $4387

L_4389:
    LD B,$A                                          ; $4389

L_438B:
    LD A,(HL)                                        ; $438B
    DEC HL                                           ; $438C
    LD (HL),A                                        ; $438D
    INC HL                                           ; $438E
    INC HL                                           ; $438F
    DJNZ L_438B                                      ; $4390
    ADD HL,DE                                        ; $4392
    DEC C                                            ; $4393
    JR NZ,L_4389                                     ; $4394
    POP DE                                           ; $4396
    POP HL                                           ; $4397
    JR L_434D                                        ; $4398

L_439A:
    LD A,(DE)                                        ; $439A
    RRC A                                            ; $439B
    RRC A                                            ; $439D
    RRC A                                            ; $439F
    RRC A                                            ; $43A1
    JR L_43A6                                        ; $43A3

L_43A5:
    LD A,(DE)                                        ; $43A5

L_43A6:
    AND $F                                           ; $43A6
    BIT $3,A                                         ; $43A8
    RES $3,A                                         ; $43AA
    JR Z,L_43B0                                      ; $43AC
    ADD A,$80                                        ; $43AE

L_43B0:
    LD (HL),A                                        ; $43B0
    RET                                              ; $43B1

L_43B2:
    POP HL                                           ; $43B2
    LD B,$19                                         ; $43B3

L_43B5:
    CALL L_410B                                      ; $43B5
    DJNZ L_43B5                                      ; $43B8
    LD HL,(D_FILE)                                   ; $43BA
    LD C,$23                                         ; $43BD
    ADD HL,BC                                        ; $43BF
    LD C,$7                                          ; $43C0
    CALL L_41C0                                      ; $43C2
    LD A,$32                                         ; $43C5
    CALL L_410D                                      ; $43C7
    JP L_452A                                        ; $43CA

L_43CD:
    LD HL,(D_FILE)                                   ; $43CD
    LD BC,$44                                        ; $43D0
    ADD HL,BC                                        ; $43D3
    LD C,$22                                         ; $43D4
    LD DE,$FFDF                                      ; $43D6
    LD A,(HL)                                        ; $43D9

L_43DA:
    ADD HL,DE                                        ; $43DA
    LD (HL),A                                        ; $43DB
    ADD HL,BC                                        ; $43DC
    LD A,(HL)                                        ; $43DD
    CP $8                                            ; $43DE
    JR NZ,L_43DA                                     ; $43E0
    INC HL                                           ; $43E2
    INC HL                                           ; $43E3
    INC HL                                           ; $43E4
    LD A,(HL)                                        ; $43E5
    CP $8                                            ; $43E6
    JR NZ,L_43DA                                     ; $43E8
    RET                                              ; $43EA

L_43EB:
    LD A,$A                                          ; $43EB
    LD ($5148),A                                     ; $43ED
    RET                                              ; $43F0

L_43F1:
    LD B,A                                           ; $43F1
    DEC DE                                           ; $43F2
    LD A,(DE)                                        ; $43F3
    SUB $32                                          ; $43F4
    RET                                              ; $43F6

L_43F7:
    CALL L_450A                                      ; $43F7
    LD A,$32                                         ; $43FA
    CALL L_6500                                      ; $43FC
    LD HL,(D_FILE)                                   ; $43FF
    RET                                              ; $4402

L_4403:
    CALL L_4ECD                                      ; $4403
    LD HL,(CARA)                                     ; $4406
    RET                                              ; $4409

L_440A:
    LD (HL),$0                                       ; $440A
    ADD HL,DE                                        ; $440C
    LD (HL),$17                                      ; $440D
    LD A,$3                                          ; $440F
    CALL L_410D                                      ; $4411
    DJNZ L_440A                                      ; $4414
    RET                                              ; $4416

L_4417:
    PUSH BC                                          ; $4417
    PUSH HL                                          ; $4418
    LD B,$2                                          ; $4419

L_441B:
    PUSH BC                                          ; $441B
    CALL L_439A                                      ; $441C
    LD BC,$21                                        ; $441F
    ADD HL,BC                                        ; $4422
    CALL L_43A5                                      ; $4423
    ADD HL,BC                                        ; $4426
    INC DE                                           ; $4427
    POP BC                                           ; $4428
    DJNZ L_441B                                      ; $4429
    POP HL                                           ; $442B
    LD A,$F                                          ; $442C
    CALL L_410D                                      ; $442E
    INC HL                                           ; $4431
    POP BC                                           ; $4432
    DJNZ L_4417                                      ; $4433
    RET                                              ; $4435
    ; $4436–$44A2: bytes da imagem RAM.
    db $DD,$D2,$88,$83,$3B,$03,$50,$41,$DD,$D2,$88,$83,$4C,$00,$9C,$D2
    db $00,$00,$00,$00,$DD,$D2,$88,$83,$C9,$D3,$41,$50,$DD,$D2,$88,$83
    db $00,$03,$55,$51,$DD,$F2,$88,$03,$3B,$83,$54,$51,$DD,$D2,$88,$83
    db $30,$03,$50,$41,$DD,$D2,$88,$83,$3B,$00,$55,$51,$DD,$D2,$88,$83
    db $AD,$91,$05,$10,$DD,$D2,$88,$83,$30,$03,$55,$51,$DD,$F2,$88,$03
    db $3B,$83,$54,$51,$D0,$00,$CD,$D2,$75,$51,$50,$00,$DD,$D2,$88,$83
    db $C9,$D2,$41,$51,$55,$01,$25,$45,$1D,$5D,$45,$25,$C9

L_44A3:
    LD C,$8                                          ; $44A3
    JR L_44A9                                        ; $44A5

L_44A7:
    LD C,$0                                          ; $44A7

L_44A9:
    PUSH HL                                          ; $44A9
    LD HL,(D_FILE)                                   ; $44AA
    LD DE,$295                                       ; $44AD
    ADD HL,DE                                        ; $44B0
    LD B,$4                                          ; $44B1

L_44B3:
    LD (HL),C                                        ; $44B3
    INC HL                                           ; $44B4
    LD A,(HL)                                        ; $44B5
    CP $76                                           ; $44B6
    JR NZ,L_44B3                                     ; $44B8
    INC HL                                           ; $44BA
    DJNZ L_44B3                                      ; $44BB
    POP HL                                           ; $44BD
    RET                                              ; $44BE

L_44BF:
    LD A,(PRINT)                                     ; $44BF
    ADD A,$6                                         ; $44C2
    CP $12                                           ; $44C4
    JR NZ,L_44C9                                     ; $44C6
    XOR A                                            ; $44C8

L_44C9:
    LD (PRINT),A                                     ; $44C9
    RET                                              ; $44CC
    ; $44CD–$4509: bytes da imagem RAM.
    db $6B,$66,$6B,$58,$63,$64,$5C,$65,$6B,$5C,$32,$5B,$5C,$6A,$5C,$65
    db $5F,$58,$5B,$66,$FF,$5C,$32,$67,$69,$66,$5E,$69,$58,$64,$58,$5B
    db $66,$32,$67,$66,$69,$FF,$EB,$D8,$D8,$ED,$DB,$E3,$DC,$E0,$EC,$EA
    db $B2,$B2,$DA,$D8,$EC,$DB,$E9,$B2,$E0,$D8,$E5,$DE,$FF

L_450A:
    LD C,$0                                          ; $450A

L_450C:
    LD HL,(D_FILE)                                   ; $450C
    INC HL                                           ; $450F
    LD B,$18                                         ; $4510

L_4512:
    LD A,C                                           ; $4512
    CP $0                                            ; $4513
    JR Z,L_451A                                      ; $4515
    LD A,(HL)                                        ; $4517
    ADD A,$80                                        ; $4518

L_451A:
    LD (HL),A                                        ; $451A
    INC HL                                           ; $451B
    LD A,(HL)                                        ; $451C
    CP $76                                           ; $451D
    JR NZ,L_4512                                     ; $451F
    INC HL                                           ; $4521
    LD A,$19                                         ; $4522
    CALL L_6500                                      ; $4524
    DJNZ L_4512                                      ; $4527
    RET                                              ; $4529

L_452A:
    LD B,$15                                         ; $452A

L_452C:
    PUSH BC                                          ; $452C
    CALL L_43CD                                      ; $452D
    LD A,$F                                          ; $4530
    CALL L_410D                                      ; $4532
    POP BC                                           ; $4535
    DJNZ L_452C                                      ; $4536
    LD A,$32                                         ; $4538
    CALL L_410D                                      ; $453A
    LD HL,(D_FILE)                                   ; $453D
    INC HL                                           ; $4540
    LD (HL),$17                                      ; $4541
    LD A,$3                                          ; $4543
    CALL L_410D                                      ; $4545
    LD DE,$1                                         ; $4548
    LD B,$1F                                         ; $454B
    CALL L_440A                                      ; $454D
    LD E,$21                                         ; $4550
    LD B,$17                                         ; $4552
    CALL L_440A                                      ; $4554
    LD DE,$FFFF                                      ; $4557
    LD B,$1F                                         ; $455A
    CALL L_440A                                      ; $455C
    LD E,$DF                                         ; $455F
    LD B,$16                                         ; $4561
    CALL L_440A                                      ; $4563
    LD (HL),B                                        ; $4566
    LD A,$1E                                         ; $4567
    CALL L_410D                                      ; $4569
    LD C,$22                                         ; $456C
    ADD HL,BC                                        ; $456E
    LD DE,$4436                                      ; $456F
    LD B,$1E                                         ; $4572
    CALL L_4417                                      ; $4574
    LD C,$B1                                         ; $4577
    ADD HL,BC                                        ; $4579
    LD B,$C                                          ; $457A
    LD A,$32                                         ; $457C
    CALL L_410D                                      ; $457E
    CALL L_4417                                      ; $4581
    LD A,$96                                         ; $4584
    CALL L_410D                                      ; $4586
    CALL L_44A3                                      ; $4589
    LD A,$FF                                         ; $458C
    CALL L_410D                                      ; $458E
    LD C,$CB                                         ; $4591
    ADD HL,BC                                        ; $4593
    PUSH HL                                          ; $4594
    LD C,$45                                         ; $4595
    ADD HL,BC                                        ; $4597
    LD (CARA),HL                                     ; $4598
    LD A,C                                           ; $459B
    LD BC,$449A                                      ; $459C

L_459F:
    LD (ONE),A                                       ; $459F
    XOR A                                            ; $45A2
    LD (TWO),A                                       ; $45A3
    LD (PRINT),A                                     ; $45A6
    ; Caderno, pág. 168 (PDF 174). Nova apresentação, código de seleção de dados e desenho.
    LD ($442D),A                                     ; $45A9

L_45AC:
    LD DE,$4436                                      ; $45AC
    LD A,(BC)                                        ; $45AF

L_45B0:
    DEC A                                            ; $45B0
    JR Z,L_45B6                                      ; $45B1
    INC DE                                           ; $45B3
    JR L_45B0                                        ; $45B4

L_45B6:
    POP HL                                           ; $45B6
    PUSH HL                                          ; $45B7
    PUSH BC                                          ; $45B8
    LD B,$4                                          ; $45B9
    CALL L_4417                                      ; $45BB
    LD C,$21                                         ; $45BE
    LD (HL),B                                        ; $45C0
    ADD HL,BC                                        ; $45C1
    LD (HL),B                                        ; $45C2
    ADD HL,BC                                        ; $45C3
    LD (HL),B                                        ; $45C4
    ADD HL,BC                                        ; $45C5
    LD (HL),B                                        ; $45C6
    CALL L_4ECD                                      ; $45C7
    LD BC,$FF9C                                      ; $45CA
    ADD HL,BC                                        ; $45CD
    LD (HL),$86                                      ; $45CE
    LD A,$F                                          ; $45D0
    CALL L_410D                                      ; $45D2
    POP BC                                           ; $45D5
    POP HL                                           ; $45D6
    DEC HL                                           ; $45D7
    LD A,(HL)                                        ; $45D8
    CP $0                                            ; $45D9
    JR NZ,L_45EC                                     ; $45DB
    PUSH HL                                          ; $45DD
    PUSH BC                                          ; $45DE
    CALL L_4EC8                                      ; $45DF
    DEC HL                                           ; $45E2
    LD (CARA),HL                                     ; $45E3
    CALL L_44BF                                      ; $45E6
    POP BC                                           ; $45E9
    JR L_45AC                                        ; $45EA

L_45EC:
    PUSH BC                                          ; $45EC
    CALL L_4EC8                                      ; $45ED
    XOR A                                            ; $45F0
    LD (PRINT),A                                     ; $45F1
    CALL L_4ECD                                      ; $45F4
    LD BC,$FF9C                                      ; $45F7
    ADD HL,BC                                        ; $45FA
    LD (HL),$86                                      ; $45FB
    LD A,$32                                         ; $45FD
    CALL L_410D                                      ; $45FF
    CALL L_4EC8                                      ; $4602
    PUSH HL                                          ; $4605
    LD C,$20                                         ; $4606
    ADD HL,BC                                        ; $4608
    LD (HL),$1                                       ; $4609
    POP HL                                           ; $460B
    XOR A                                            ; $460C
    LD (ONE),A                                       ; $460D
    INC HL                                           ; $4610

L_4611:
    LD (CARA),HL                                     ; $4611
    CALL L_44BF                                      ; $4614
    CALL L_4ECD                                      ; $4617
    LD A,$F                                          ; $461A
    CALL L_410D                                      ; $461C
    CALL L_4EC8                                      ; $461F
    INC HL                                           ; $4622
    INC HL                                           ; $4623
    LD A,(HL)                                        ; $4624
    DEC HL                                           ; $4625
    CP $76                                           ; $4626
    JR NZ,L_4611                                     ; $4628
    LD A,$50                                         ; $462A
    CALL L_410D                                      ; $462C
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
    JP NZ,L_459F                                     ; $463F
    POP HL                                           ; $4642
    INC HL                                           ; $4643
    INC HL                                           ; $4644
    LD DE,$445A                                      ; $4645
    ; Caderno, pág. 169 (PDF 175). Tempos após imprimir «Tesouros» e após apagar o chão.
    LD B,$4                                          ; $4648
    CALL L_4417                                      ; $464A
    LD B,$1E                                         ; $464D

L_464F:
    CALL L_410B                                      ; $464F
    DJNZ L_464F                                      ; $4652
    CALL L_44A7                                      ; $4654
    LD A,$C8                                         ; $4657
    CALL L_410D                                      ; $4659
    LD C,$8B                                         ; $465C
    ADD HL,BC                                        ; $465E
    LD DE,$44CD                                      ; $465F
    CALL L_42F2                                      ; $4662
    INC DE                                           ; $4665
    LD C,$F                                          ; $4666
    ADD HL,BC                                        ; $4668
    LD A,$32                                         ; $4669
    CALL L_410D                                      ; $466B
    CALL L_42F2                                      ; $466E
    LD C,$D                                          ; $4671
    ADD HL,BC                                        ; $4673
    LD A,$82                                         ; $4674
    CALL L_410D                                      ; $4676
    LD C,$21                                         ; $4679
    LD (HL),$7                                       ; $467B
    ADD HL,BC                                        ; $467D
    LD (HL),$5                                       ; $467E
    ADD HL,BC                                        ; $4680
    LD (HL),$82                                      ; $4681
    LD DE,$FFBF                                      ; $4683
    LD A,$16                                         ; $4686

L_4688:
    ADD HL,DE                                        ; $4688
    LD (HL),$3                                       ; $4689
    ADD HL,BC                                        ; $468B
    ADD HL,BC                                        ; $468C
    LD (HL),$83                                      ; $468D
    DEC A                                            ; $468F
    JR NZ,L_4688                                     ; $4690
    ADD HL,DE                                        ; $4692
    LD (HL),$84                                      ; $4693
    ADD HL,BC                                        ; $4695
    LD (HL),$85                                      ; $4696
    ADD HL,BC                                        ; $4698
    LD (HL),$81                                      ; $4699
    LD A,$C8                                         ; $469B
    CALL L_410D                                      ; $469D
    LD E,$C9                                         ; $46A0
    ADD HL,DE                                        ; $46A2
    LD C,$15                                         ; $46A3
    LD DE,$44F3                                      ; $46A5

L_46A8:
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
    JR Z,L_46C4                                      ; $46B7
    DEC C                                            ; $46B9
    DEC C                                            ; $46BA
    POP HL                                           ; $46BB
    INC HL                                           ; $46BC
    LD A,$1E                                         ; $46BD
    CALL L_410D                                      ; $46BF
    JR L_46A8                                        ; $46C2

L_46C4:
    POP HL                                           ; $46C4
    LD B,$23                                         ; $46C5

L_46C7:
    CALL L_410B                                      ; $46C7
    DJNZ L_46C7                                      ; $46CA
    CALL L_450C                                      ; $46CC
    LD A,$32                                         ; $46CF
    CALL L_410D                                      ; $46D1
    CALL L_450C                                      ; $46D4
    LD A,$32                                         ; $46D7
    CALL L_410D                                      ; $46D9
    JP MOSTRA_INSTRUCOES                             ; $46DC
    ; $46DF–$48D3: bytes da imagem RAM.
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

L_48D4:
    PUSH BC                                          ; $48D4
    LD B,$C8                                         ; $48D5

L_48D7:
    DJNZ L_48D7                                      ; $48D7
    POP BC                                           ; $48D9
    RET                                              ; $48DA

L_48DB:
    PUSH AF                                          ; $48DB
    ADD HL,DE                                        ; $48DC
    CP $0                                            ; $48DD
    JR Z,L_48E4                                      ; $48DF
    LD A,(HL)                                        ; $48E1
    ADD A,$80                                        ; $48E2

L_48E4:
    LD (HL),A                                        ; $48E4
    CALL L_48D4                                      ; $48E5
    POP AF                                           ; $48E8
    RET                                              ; $48E9

L_48EA:
    XOR A                                            ; $48EA
    LD B,$16                                         ; $48EB
    JR L_48FB                                        ; $48ED

L_48EF:
    XOR A                                            ; $48EF
    LD B,$18                                         ; $48F0
    JR L_48FB                                        ; $48F2

L_48F4:
    LD B,$16                                         ; $48F4
    JR L_48FA                                        ; $48F6

L_48F8:
    LD B,$18                                         ; $48F8

L_48FA:
    DEC A                                            ; $48FA

L_48FB:
    LD C,$20                                         ; $48FB
    LD HL,(D_FILE)                                   ; $48FD

L_4900:
    LD DE,$1                                         ; $4900
    PUSH BC                                          ; $4903

L_4904:
    CALL L_48DB                                      ; $4904
    DEC C                                            ; $4907
    JR NZ,L_4904                                     ; $4908
    POP BC                                           ; $490A
    DEC B                                            ; $490B
    PUSH BC                                          ; $490C
    LD E,$21                                         ; $490D

L_490F:
    CALL L_48DB                                      ; $490F
    DJNZ L_490F                                      ; $4912
    POP BC                                           ; $4914
    DEC C                                            ; $4915
    PUSH BC                                          ; $4916
    LD DE,$FFFF                                      ; $4917

L_491A:
    CALL L_48DB                                      ; $491A
    DEC C                                            ; $491D
    JR NZ,L_491A                                     ; $491E
    POP BC                                           ; $4920
    DEC B                                            ; $4921
    RET Z                                            ; $4922
    PUSH BC                                          ; $4923
    LD E,$DF                                         ; $4924

L_4926:
    CALL L_48DB                                      ; $4926
    DJNZ L_4926                                      ; $4929
    POP BC                                           ; $492B
    DEC C                                            ; $492C
    JR L_4900                                        ; $492D

    ; Entrada usada quando o jogador aperta I durante a demonstração.
MOSTRA_INSTRUCOES:
    CALL L_43F7                                      ; $492F  Entrada da tela de instruções (págs. 3 e 117).
    LD DE,$46DE                                      ; $4932
    INC DE                                           ; $4935
    INC HL                                           ; $4936

L_4937:
    LD A,(HL)                                        ; $4937
    CP $76                                           ; $4938
    JR NZ,L_4942                                     ; $493A
    LD A,$14                                         ; $493C
    CALL L_6500                                      ; $493E
    INC HL                                           ; $4941

L_4942:
    LD A,(DE)                                        ; $4942
    CP $FF                                           ; $4943
    JR Z,INICIO_DO_JOGO                              ; $4945
    SUB $32                                          ; $4947
    LD (HL),A                                        ; $4949
    INC HL                                           ; $494A
    INC DE                                           ; $494B
    LD A,(DE)                                        ; $494C
    CP $30                                           ; $494D
    JR NC,L_4937                                     ; $494F
    CALL L_43F1                                      ; $4951
    INC DE                                           ; $4954
    INC DE                                           ; $4955

L_4956:
    LD (HL),A                                        ; $4956
    INC HL                                           ; $4957
    DJNZ L_4956                                      ; $4958
    JR L_4937                                        ; $495A

    ; Depois da apresentação, prepara a segunda página e espera uma tecla.
INICIO_DO_JOGO:
    ; Caderno, pág. 76 (PDF 080). Transição da apresentação para o jogo. Os 59 bytes de código até
    ; 4996 e os nove primeiros do rodapé em 4997 já foram verificados integralmente.
    LD HL,(D_FILE)                                   ; $495C  D_FILE contém o ponteiro da página exibida (pág. 76).
    LD A,H                                           ; $495F
    CP $40                                           ; $4960  O byte alto $40 identifica a segunda página nesse fluxo.
    JR Z,L_4977                                      ; $4962  Se a segunda página já está selecionada, pula sua preparação.
    LD (UM),HL                                       ; $4964  UM guarda o endereço da página normal.
    LD HL,$4082                                      ; $4967  Reutiliza como página de vídeo a RAM ocupada pelo início da apresentação.
    LD (DOIS),HL                                     ; $496A  DOIS guarda o endereço da segunda página.
    LD DE,$21                                        ; $496D  Passo de 33 bytes entre linhas.
    LD B,$19                                         ; $4970  Um $76 inicial mais 24 terminadores de linha.

L_4972:
    LD (HL),$76                                      ; $4972  Escreve o terminador de linha do ZX81.
    ADD HL,DE                                        ; $4974
    DJNZ L_4972                                      ; $4975

L_4977:
    LD HL,(DOIS)                                     ; $4977
    CALL LIMPA_SEGUNDA_PAGINA                        ; $497A  Limpa as 22 linhas de jogo na segunda página.
    CALL PREPARA_RODAPE                              ; $497D  Prepara as duas últimas linhas, reservadas ao rodapé.
    LD D,$B                                          ; $4980  Contador externo de espera na tela de instruções.

L_4982:
    LD C,$FF                                         ; $4982  Contador intermediário de espera.

L_4984:
    LD B,$FF                                         ; $4984  Contador interno de espera.

L_4986:
    LD A,(LAST_K)                                    ; $4986  Consulta o primeiro byte de LAST_K.
    CP $FF                                           ; $4989  FF indica que nenhuma tecla foi detectada nesse teste.
    JR NZ,INICIO_JOGO_REAL                           ; $498B  Uma tecla inicia o jogo real.
    DJNZ L_4986                                      ; $498D
    DEC C                                            ; $498F
    JR NZ,L_4984                                     ; $4990
    DEC D                                            ; $4992
    JR NZ,L_4982                                     ; $4993
    JR INICIO_DEMONSTRACAO                           ; $4995  Tempo esgotado sem tecla: começa a demonstração.

    ; Págs. 76–77. São 32 caracteres armazenados para a última linha da tela. A rotina em $49CC lê
    ; exatamente 32 bytes. O $FF anotado depois da sequência fica em $49B7, fora da tabela copiada.
dados_rodape:
    ; $4997–$49B6: byte[32]
    ; Prévia do rodapé após SUB $32 em cada byte. Todas as letras e algarismos são invertidos.
    ; PONTOS█000000██TELA█001██VIDAS█9
    db $E7,$E6,$E5,$EB,$E6,$EA,$B2,$CE,$CE,$CE,$CE,$CE,$CE,$B2,$B2,$EB  ; bytes armazenados com deslocamento $32
    db $DC,$E3,$D8,$B2,$CE,$CE,$CF,$B2,$B2,$ED,$E0,$DB,$D8,$EA,$B2,$D7  ; bytes armazenados com deslocamento $32
    ; $49B7–$49B7: bytes da imagem RAM.
    db $FF

    ; Prepara e copia as duas últimas linhas da segunda página.
PREPARA_RODAPE:
    LD HL,(DOIS)                                     ; $49B8
    LD BC,$2D7                                       ; $49BB
    ADD HL,BC                                        ; $49BE
    LD B,$20                                         ; $49BF

L_49C1:
    LD (HL),$8A                                      ; $49C1
    INC HL                                           ; $49C3
    DJNZ L_49C1                                      ; $49C4
    INC HL                                           ; $49C6
    LD B,$20                                         ; $49C7
    LD DE,dados_rodape                               ; $49C9  Dados do rodapé, com pontuação e vidas (págs. 76–77).

L_49CC:
    LD A,(DE)                                        ; $49CC
    SUB $32                                          ; $49CD  Converte o byte armazenado para o caractere de vídeo.
    LD (HL),A                                        ; $49CF
    INC HL                                           ; $49D0
    INC DE                                           ; $49D1
    DJNZ L_49CC                                      ; $49D2
    RET                                              ; $49D4
    ; $49D5–$49D6: bytes da imagem RAM.
    db $00,$00

    ; Limpa 22 linhas.
LIMPA_SEGUNDA_PAGINA:
    LD C,$16                                         ; $49D7  A limpeza normal preserva as duas linhas do rodapé.

L_49D9:
    LD B,$20                                         ; $49D9

L_49DB:
    INC HL                                           ; $49DB
    LD (HL),$0                                       ; $49DC
    DJNZ L_49DB                                      ; $49DE
    INC HL                                           ; $49E0
    DEC C                                            ; $49E1
    JR NZ,L_49D9                                     ; $49E2
    RET                                              ; $49E4

    ; ENDEREÇO no caderno. Ponteiro para o próximo par da trajetória do pulo.
    ; Pág. 78. As variáveis contíguas até FOUR pertencem ao ciclo do personagem. UM, DOIS e
    ; LINHA_DADOS_TELAS são variáveis da dupla paginação, detalhadas nas págs. 79 e 142.
ENDERECO_PULO:
    ; $49E5–$49E6: word
    dw $0000

    ; Posição especial usada na sequência de morte.
MORTE_DO_CARA:
    ; $49E7–$49E8: word
    dw $0000

    ; Preserva a direção de ONE para a sequência de morte.
ZERO:
    ; $49E9–$49E9: byte
    db $00

    ; Posição do personagem na página de vídeo.
CARA:
    ; $49EA–$49EB: word
    dw $0000

    ; Direção. Zero para direita, diferente de zero para esquerda.
ONE:
    ; $49EC–$49EC: byte
    db $00

    ; Estado do personagem. 0 normal, 1 pulando, 2 na corda, 3 descendo da corda.
TWO:
    ; $49ED–$49ED: byte
    db $00

    ; Índice do quadro usado ao desenhar o personagem.
PRINT:
    ; $49EE–$49EE: byte
    db $00

    ; Zero permite pular. Um valor diferente de zero bloqueia o pulo.
BANDEIRA_PULO:
    ; $49EF–$49EF: byte
    db $00

    ; Zero indica jogo normal. Um valor diferente de zero indica demonstração.
THREE:
    ; $49F0–$49F0: byte
    db $00

    ; Ponteiro dos comandos da demonstração. Cada registro contém C, B e contador.
    ; Pág. 78. Os comandos da demonstração têm três bytes: C, B e repetição. FOUR decrementa em cada
    ; uso; só quando zera o ponteiro avança três bytes.
DEMONSTRA:
    ; $49F1–$49F2: word
    dw $0000

    ; Contador de repetição do comando da demonstração.
FOUR:
    ; $49F3–$49F3: byte
    db $00

    ; Ponteiro para a página de vídeo normal.
UM:
    ; $49F4–$49F5: word
    dw $0000

    ; Ponteiro para a segunda página de vídeo.
DOIS:
    ; $49F6–$49F7: word
    dw $0000

    ; Endereço da tela atual. Avança ou recua em passos de 10 bytes.
LINHA_DADOS_TELAS:
    ; $49F8–$49F9: word
    dw $0000

    ; Seleciona o modo de jogo normal.
INICIO_JOGO_REAL:
    XOR A                                            ; $49FA  THREE recebe zero para o jogo normal (págs. 78–79).
    JR L_49FF                                        ; $49FB

    ; Seleciona o modo de demonstração.
INICIO_DEMONSTRACAO:
    LD A,$FF                                         ; $49FD  THREE recebe FF para o modo de demonstração.

L_49FF:
    LD (THREE),A                                     ; $49FF
    LD HL,(DOIS)                                     ; $4A02
    LD BC,$12B                                       ; $4A05
    ADD HL,BC                                        ; $4A08
    LD (CARA),HL                                     ; $4A09  Posição inicial do personagem na segunda página.
    LD (MORTE_DO_CARA),BC                            ; $4A0C
    XOR A                                            ; $4A10
    LD (ZERO),A                                      ; $4A11
    LD HL,ONE                                        ; $4A14
    LD B,$4                                          ; $4A17

L_4A19:
    LD (HL),A                                        ; $4A19
    INC HL                                           ; $4A1A
    DJNZ L_4A19                                      ; $4A1B
    LD HL,$6583                                      ; $4A1D  Base dos comandos gravados da demonstração.
    LD (DEMONSTRA),HL                                ; $4A20
    INC HL                                           ; $4A23
    INC HL                                           ; $4A24
    LD A,(HL)                                        ; $4A25
    ; Caderno, pág. 80 (PDF 084). Inicializa FOUR e o ponteiro da primeira tela em 6D92.
    LD (FOUR),A                                      ; $4A26
    LD HL,ELDT                                       ; $4A29  ELDT é o endereço fixo da tela 001 (págs. 80 e 142).
    LD (LINHA_DADOS_TELAS),HL                        ; $4A2C  O ponteiro mutável da tela atual fica em 49F8/49F9.
    LD HL,(DOIS)                                     ; $4A2F
    LD BC,$B                                         ; $4A32
    ADD HL,BC                                        ; $4A35
    LD (CORDA),HL                                    ; $4A36  Posição inicial da corda na página de vídeo (págs. 20–21).
    LD A,C                                           ; $4A39
    LD (CONTADOR_CORDA),A                            ; $4A3A
    LD HL,$517A                                      ; $4A3D
    LD (END_CORDA),HL                                ; $4A40  Ponteiro da animação da corda, já depois do marcador inicial.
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
    LD HL,(LINHA_DADOS_TELAS)                        ; $4A68  Varre os registros a partir da tela 001 (pág. 81).

L_4A6B:
    INC HL                                           ; $4A6B
    INC HL                                           ; $4A6C
    INC HL                                           ; $4A6D
    LD A,(HL)                                        ; $4A6E
    RES $4,A                                         ; $4A6F  Byte 4, bit 4: limpa a marca de tesouro coletado.
    LD (HL),A                                        ; $4A71
    INC HL                                           ; $4A72
    ; Caderno, pág. 81 (PDF 085). Percorre o registro durante a inicialização.
    LD A,(HL)                                        ; $4A73  Lê o byte 5 para identificar a tela da caveira.
    INC HL                                           ; $4A74
    INC HL                                           ; $4A75
    INC HL                                           ; $4A76
    INC HL                                           ; $4A77
    INC HL                                           ; $4A78
    INC HL                                           ; $4A79
    BIT $7,A                                         ; $4A7A
    JR NZ,L_4A6B                                     ; $4A7C
    BIT $6,A                                         ; $4A7E
    JR NZ,L_4A6B                                     ; $4A80
    RES $5,A                                         ; $4A82  Ignora o bit de cor antes de comparar o caso especial.
    CP $7                                            ; $4A84  O marcador 07 encerra a varredura dos registros.
    JR NZ,L_4A6B                                     ; $4A86
    LD A,(THREE)                                     ; $4A88
    CP $0                                            ; $4A8B
    CALL Z,PREPARA_RODAPE                            ; $4A8D
    CALL L_4A95                                      ; $4A90
    JR L_4AD8                                        ; $4A93

L_4A95:
    LD HL,(DOIS)                                     ; $4A95
    PUSH HL                                          ; $4A98
    LD BC,$2E5                                       ; $4A99
    ADD HL,BC                                        ; $4A9C
    INC B                                            ; $4A9D

L_4A9E:
    LD (HL),$8A                                      ; $4A9E
    INC HL                                           ; $4AA0
    DJNZ L_4A9E                                      ; $4AA1
    POP HL                                           ; $4AA3
    CALL LIMPA_SEGUNDA_PAGINA                        ; $4AA4
    CALL L_5AA4                                      ; $4AA7  Desenha as nuvens na segunda página (pág. 82).
    CALL DESENHA_CHAO                                ; $4AAA  Desenha o padrão fixo do chão e dos buracos.
    CALL L_58BB                                      ; $4AAD  Desenha o buraco que abre e fecha.
    CALL L_5586                                      ; $4AB0  Desenha o lago.
    CALL L_5A10                                      ; $4AB3  Desenha a carapeba.
    CALL BURACO_PISCANTE                             ; $4AB6
    CALL DESENHA_ELEVADOR_SEGUNDA_PAGINA             ; $4AB9
    CALL ARANHAS_SEGUNDA_PAGINA                      ; $4ABC
    ; Caderno, pág. 82 (PDF 086). Despacha corda, jacarés e paredes comuns para a segunda página.
    CALL DESENHA_CORDA_SEGUNDA_PAGINA                ; $4ABF
    CALL L_584E                                      ; $4AC2  Desenha os jacarés na segunda página.
    CALL L_56F2                                      ; $4AC5  Desenha as paredes comuns na segunda página.
    CALL PAREDES_PISCANTES                           ; $4AC8
    CALL PAREDES_ESMAGADORAS                         ; $4ACB
    CALL L_564F                                      ; $4ACE  Desenha o tesouro ainda disponível.
    CALL DESENHA_CRIATURAS                           ; $4AD1  Desenha as criaturas nos quatro slots do registro.
    CALL DESENHA_CAVEIRA                             ; $4AD4  Trata a tela final da caveira.
    RET                                              ; $4AD7

L_4AD8:
    LD A,(THREE)                                     ; $4AD8
    CP $0                                            ; $4ADB
    JR NZ,L_4AEC                                     ; $4ADD
    CALL L_48F8                                      ; $4ADF
    LD A,$64                                         ; $4AE2
    CALL L_6500                                      ; $4AE4
    CALL L_48EF                                      ; $4AE7
    JR L_4AF7                                        ; $4AEA

L_4AEC:
    CALL L_48F4                                      ; $4AEC
    LD A,$64                                         ; $4AEF
    CALL L_6500                                      ; $4AF1
    CALL L_48EA                                      ; $4AF4

L_4AF7:
    LD A,$64                                         ; $4AF7
    CALL L_6500                                      ; $4AF9
    CALL L_510F                                      ; $4AFC
    CALL L_4ECD                                      ; $4AFF

L_4B02:
    CALL L_5A87                                      ; $4B02  Primeira rotina do ciclo na tela normal (págs. 83–85).
    CALL L_58C0                                      ; $4B05
    CALL L_5952                                      ; $4B08
    CALL L_55B8                                      ; $4B0B
    CALL L_5A3C                                      ; $4B0E
    CALL L_5C9F                                      ; $4B11
    ; Caderno, pág. 83 (PDF 087). Chama elevador e aranhas na tela normal.
    CALL L_5751                                      ; $4B14
    CALL L_5F78                                      ; $4B17
    CALL L_527E                                      ; $4B1A
    CALL L_5853                                      ; $4B1D
    CALL L_56F7                                      ; $4B20
    CALL L_5B49                                      ; $4B23
    CALL L_5C10                                      ; $4B26
    CALL L_5690                                      ; $4B29
    CALL L_546E                                      ; $4B2C
    CALL L_5E35                                      ; $4B2F

    ; Chama o teste de morte antes de ler os comandos.
CICLO_PERSONAGEM:
    CALL TESTA_MORTE_DO_CARA                         ; $4B32  Testa se o personagem morreu antes de ler o próximo comando (pág. 2).
    ; Caderno, pág. 3 (PDF 006). A folha registra 68 bytes. Em modo normal lê LAST_K (0x4025)
    ; diretamente. Na demonstração, os dados substituem BC e o contador FOUR decide quando avançar
    ; DEMONSTRA. O teste da tecla I leva a 492F. Consulte também a folha 78.
    LD A,(THREE)                                     ; $4B35  THREE distingue jogo normal de demonstração (pág. 3).
    CP $0                                            ; $4B38
    JR Z,L_4B70                                      ; $4B3A  No jogo normal, lê o teclado diretamente.
    LD HL,(LAST_K)                                   ; $4B3C  Na demonstração, ainda verifica se o jogador teclou.
    LD A,L                                           ; $4B3F
    CP $DF                                           ; $4B40
    JR NZ,L_4B4A                                     ; $4B42
    LD A,H                                           ; $4B44
    CP $F7                                           ; $4B45
    JP Z,MOSTRA_INSTRUCOES                           ; $4B47  A combinação testada acima corresponde à tecla I: mostra instruções.

L_4B4A:
    CP $FF                                           ; $4B4A
    JP NZ,INICIO_JOGO_REAL                           ; $4B4C  Outra tecla interrompe a demonstração e inicia jogo real.
    LD HL,(DEMONSTRA)                                ; $4B4F  DEMONSTRA aponta para a tripla atual: C, B e repetições (pág. 78).
    LD A,(FOUR)                                      ; $4B52  FOUR controla a repetição do comando gravado.
    DEC A                                            ; $4B55
    JR NZ,L_4B68                                     ; $4B56  Enquanto restarem repetições, reutiliza os mesmos bytes C e B.
    INC HL                                           ; $4B58
    INC HL                                           ; $4B59
    INC HL                                           ; $4B5A
    LD (DEMONSTRA),HL                                ; $4B5B  Passa para o próximo comando de três bytes.
    LD C,(HL)                                        ; $4B5E  Primeiro byte: substitui C da leitura de LAST_K.
    INC HL                                           ; $4B5F
    LD B,(HL)                                        ; $4B60  Segundo byte: substitui B da leitura de LAST_K.
    INC HL                                           ; $4B61
    LD A,(HL)                                        ; $4B62  Terceiro byte: contador de repetição do comando.
    LD (FOUR),A                                      ; $4B63
    JR L_4B74                                        ; $4B66

L_4B68:
    LD (FOUR),A                                      ; $4B68
    LD C,(HL)                                        ; $4B6B
    INC HL                                           ; $4B6C
    LD B,(HL)                                        ; $4B6D
    JR L_4B74                                        ; $4B6E

L_4B70:
    LD BC,(LAST_K)                                   ; $4B70  No jogo normal, os dois bytes de LAST_K vão para BC.

L_4B74:
    LD D,$0                                          ; $4B74
    LD A,(TWO)                                       ; $4B76  TWO é o estado do personagem (págs. 4 e 78).
    ; Caderno, pág. 4 (PDF 007). Distingue o estado de pulo e desvia para a rotina geral.
    CP $1                                            ; $4B79
    JP Z,L_4C11                                      ; $4B7B  Estado 1: continua a trajetória do pulo.
    CP $2                                            ; $4B7E
    JP Z,L_4C37                                      ; $4B80  Estado 2: personagem pendurado na corda.
    CP $3                                            ; $4B83
    JP Z,L_4C7B                                      ; $4B85  Estado 3: personagem descendo da corda.
    LD A,C                                           ; $4B88
    CP $F7                                           ; $4B89
    LD A,B                                           ; $4B8B
    JR NZ,L_4B92                                     ; $4B8C
    CP $DF                                           ; $4B8E
    JR Z,L_4BB9                                      ; $4B90  Tecla 5: anda para a esquerda.

L_4B92:
    CP $DD                                           ; $4B92
    LD A,C                                           ; $4B94
    JR NZ,L_4B9B                                     ; $4B95
    CP $E7                                           ; $4B97
    JR Z,L_4BEE                                      ; $4B99  Teclas 0 e 5: pula para a esquerda.

L_4B9B:
    CP $EF                                           ; $4B9B
    JR NZ,L_4BD1                                     ; $4B9D  Sem uma combinação reconhecida, segue para o teste sem movimento.
    LD A,B                                           ; $4B9F
    CP $F7                                           ; $4BA0
    JR Z,L_4BAE                                      ; $4BA2  Tecla 8: anda para a direita.
    CP $F5                                           ; $4BA4
    JR Z,L_4BDF                                      ; $4BA6  Teclas 0 e 8: pula para a direita.
    CP $FD                                           ; $4BA8
    JR Z,L_4BFD                                      ; $4BAA  Tecla 0: pula para cima.
    JR L_4BD1                                        ; $4BAC

L_4BAE:
    XOR A                                            ; $4BAE
    LD (BANDEIRA_PULO),A                             ; $4BAF  Limpa a bandeira de bloqueio do pulo.

L_4BB2:
    CALL L_4EC8                                      ; $4BB2  Apaga a imagem anterior do personagem.
    INC HL                                           ; $4BB5  Avança uma coluna para a direita.
    XOR A                                            ; $4BB6
    ; Caderno, pág. 5 (PDF 008). Continuação do controle de movimento.
    JR L_4BC3                                        ; $4BB7

L_4BB9:
    XOR A                                            ; $4BB9
    LD (BANDEIRA_PULO),A                             ; $4BBA

L_4BBD:
    CALL L_4EC8                                      ; $4BBD  Apaga a imagem anterior do personagem.
    DEC HL                                           ; $4BC0  Recua uma coluna para a esquerda.
    LD A,$FF                                         ; $4BC1

L_4BC3:
    LD (ONE),A                                       ; $4BC3  Guarda a direção em ONE (pág. 78).
    LD A,(PRINT)                                     ; $4BC6
    ADD A,$6                                         ; $4BC9  Cada quadro das pernas ocupa seis bytes (pág. 1).
    CP $12                                           ; $4BCB  Depois do terceiro quadro, volta ao primeiro.
    JR NZ,L_4BD9                                     ; $4BCD
    JR L_4BD8                                        ; $4BCF

L_4BD1:
    XOR A                                            ; $4BD1

L_4BD2:
    CALL L_6575                                      ; $4BD2
    LD HL,(CARA)                                     ; $4BD5

L_4BD8:
    XOR A                                            ; $4BD8

L_4BD9:
    LD (PRINT),A                                     ; $4BD9
    JP L_4C92                                        ; $4BDC  Testa quebra de linha e redesenha o personagem (pág. 5).

L_4BDF:
    LD A,(BANDEIRA_PULO)                             ; $4BDF
    CP D                                             ; $4BE2
    JR NZ,L_4BB2                                     ; $4BE3
    XOR A                                            ; $4BE5
    LD (ONE),A                                       ; $4BE6
    LD HL,PULO_DIREITA                               ; $4BE9  Seleciona a tabela do pulo para a direita.
    JR L_4C06                                        ; $4BEC

L_4BEE:
    LD A,(BANDEIRA_PULO)                             ; $4BEE
    CP D                                             ; $4BF1
    JR NZ,L_4BBD                                     ; $4BF2
    INC A                                            ; $4BF4
    LD (ONE),A                                       ; $4BF5
    LD HL,PULO_ESQUERDA                              ; $4BF8  Seleciona a tabela do pulo para a esquerda.
    ; Caderno, pág. 6 (PDF 009). Consulta a bandeira do pulo.
    JR L_4C06                                        ; $4BFB

L_4BFD:
    LD A,(BANDEIRA_PULO)                             ; $4BFD
    CP D                                             ; $4C00
    JR NZ,L_4BD2                                     ; $4C01
    LD HL,PULO_PARA_CIMA                             ; $4C03  Seleciona a tabela do pulo para cima (pág. 6).

L_4C06:
    LD (ENDERECO_PULO),HL                            ; $4C06  Guarda o ponteiro da trajetória selecionada.
    LD A,$1                                          ; $4C09
    LD (TWO),A                                       ; $4C0B  TWO = 1: pulo em andamento.
    LD (BANDEIRA_PULO),A                             ; $4C0E  Marca a bandeira de bloqueio ao iniciar o pulo.

L_4C11:
    CALL L_4EC8                                      ; $4C11  Entrada «Pulo geral»: apaga a imagem anterior (pág. 6).
    PUSH HL                                          ; $4C14
    LD HL,(ENDERECO_PULO)                            ; $4C15  Posiciona HL no próximo par da trajetória.
    LD D,$0                                          ; $4C18
    LD E,(HL)                                        ; $4C1A  Primeiro byte do par: deslocamento a aplicar à posição do personagem.
    LD A,E                                           ; $4C1B
    CP $64                                           ; $4C1C  O caderno anota o limiar 100 decimal para formar o deslocamento.
    JR C,L_4C21                                      ; $4C1E
    DEC D                                            ; $4C20  Para E >= 100, usa FF no byte alto do deslocamento.

L_4C21:
    INC HL                                           ; $4C21
    LD A,(HL)                                        ; $4C22
    LD (PRINT),A                                     ; $4C23  Segundo byte do par: quadro a desenhar.
    INC HL                                           ; $4C26
    LD A,(HL)                                        ; $4C27
    CP $C9                                           ; $4C28  C9 indica o fim da trajetória (págs. 1 e 6).
    JR NZ,L_4C30                                     ; $4C2A
    XOR A                                            ; $4C2C
    LD (TWO),A                                       ; $4C2D  Ao alcançar o marcador, TWO volta ao estado normal.

L_4C30:
    LD (ENDERECO_PULO),HL                            ; $4C30  Salva o ponteiro atualizado da trajetória.
    POP HL                                           ; $4C33
    ADD HL,DE                                        ; $4C34  Aplica à posição de vídeo o deslocamento lido da tabela.
    JR L_4C92                                        ; $4C35

L_4C37:
    ; Caderno, pág. 7 (PDF 010). Apaga o personagem e trata a corda.
    PUSH BC                                          ; $4C37  Entrada do estado pendurado na corda (pág. 7).
    CALL L_4EC8                                      ; $4C38
    LD D,$0                                          ; $4C3B
    LD A,(ONE)                                       ; $4C3D
    CP D                                             ; $4C40
    JR Z,L_4C49                                      ; $4C41
    PUSH HL                                          ; $4C43
    LD E,$1F                                         ; $4C44
    ADD HL,DE                                        ; $4C46
    LD (HL),D                                        ; $4C47
    POP HL                                           ; $4C48

L_4C49:
    POP BC                                           ; $4C49
    CALL L_6550                                      ; $4C4A
    JR NZ,L_4C61                                     ; $4C4D
    NOP                                              ; $4C4F
    NOP                                              ; $4C50
    NOP                                              ; $4C51
    LD A,$3                                          ; $4C52
    LD (TWO),A                                       ; $4C54  Seleciona o estado de descida da corda.
    LD A,$18                                         ; $4C57
    LD (PRINT),A                                     ; $4C59
    LD E,$21                                         ; $4C5C
    ADD HL,DE                                        ; $4C5E
    JR L_4C88                                        ; $4C5F

L_4C61:
    LD A,(ONE)                                       ; $4C61
    CP D                                             ; $4C64
    JR Z,L_4C71                                      ; $4C65

L_4C67:
    DEC HL                                           ; $4C67
    LD A,(HL)                                        ; $4C68
    CP $5                                            ; $4C69
    JR NZ,L_4C67                                     ; $4C6B
    INC HL                                           ; $4C6D
    INC HL                                           ; $4C6E
    ; Caderno, pág. 8 (PDF 011). Continuação do movimento.
    JR L_4C79                                        ; $4C6F

L_4C71:
    INC HL                                           ; $4C71
    LD A,(HL)                                        ; $4C72
    CP $5                                            ; $4C73
    JR NZ,L_4C71                                     ; $4C75
    DEC HL                                           ; $4C77
    DEC HL                                           ; $4C78

L_4C79:
    JR L_4C92                                        ; $4C79

L_4C7B:
    CALL L_4EC8                                      ; $4C7B  Entrada do estado de descida; apaga o personagem.
    XOR A                                            ; $4C7E
    LD (PRINT),A                                     ; $4C7F
    LD (BANDEIRA_PULO),A                             ; $4C82
    LD (TWO),A                                       ; $4C85  Volta ao estado normal de movimento.

L_4C88:
    LD A,(ONE)                                       ; $4C88
    CP $0                                            ; $4C8B
    INC HL                                           ; $4C8D
    JR Z,L_4C92                                      ; $4C8E
    DEC HL                                           ; $4C90
    DEC HL                                           ; $4C91

L_4C92:
    LD DE,$84                                        ; $4C92  Início do teste de quebra de linha e redesenho (pág. 5).
    INC HL                                           ; $4C95
    LD A,(HL)                                        ; $4C96
    CP $76                                           ; $4C97
    JR Z,L_4CFC                                      ; $4C99
    DEC HL                                           ; $4C9B
    DEC HL                                           ; $4C9C
    LD A,(HL)                                        ; $4C9D
    CP $76                                           ; $4C9E
    JR Z,L_4D0B                                      ; $4CA0
    INC HL                                           ; $4CA2
    LD (CARA),HL                                     ; $4CA3
    CALL L_4ECD                                      ; $4CA6
    CALL L_6499                                      ; $4CA9
    LD DE,$1AE                                       ; $4CAC
    ; Caderno, pág. 9 (PDF 012). Lê os dados da tela corrente.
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
    JR Z,L_4CC3                                      ; $4CBF
    LD C,$80                                         ; $4CC1

L_4CC3:
    LD B,$20                                         ; $4CC3

L_4CC5:
    PUSH HL                                          ; $4CC5
    LD A,(HL)                                        ; $4CC6
    LD DE,$21                                        ; $4CC7
    CP C                                             ; $4CCA
    JR Z,L_4CDC                                      ; $4CCB
    CP D                                             ; $4CCD
    JR Z,L_4CDC                                      ; $4CCE

L_4CD0:
    POP HL                                           ; $4CD0
    INC HL                                           ; $4CD1
    DJNZ L_4CC5                                      ; $4CD2
    LD A,$8                                          ; $4CD4
    CALL L_6500                                      ; $4CD6
    JP L_4B02                                        ; $4CD9

L_4CDC:
    ADD HL,DE                                        ; $4CDC
    LD D,A                                           ; $4CDD
    LD A,(HL)                                        ; $4CDE
    CP C                                             ; $4CDF
    JR Z,L_4CEB                                      ; $4CE0
    CP $0                                            ; $4CE2
    JR NZ,L_4CD0                                     ; $4CE4
    LD A,D                                           ; $4CE6
    CP $0                                            ; $4CE7
    JR Z,L_4CD0                                      ; $4CE9

L_4CEB:
    LD (HL),D                                        ; $4CEB
    JR L_4CD0                                        ; $4CEC

L_4CEE:
    ; Caderno, pág. 10 (PDF 013). Modifica em RAM o endereçamento de uma rotina e prepara o byte C9.
    LD ($4FA9),HL                                    ; $4CEE
    LD A,$C9                                         ; $4CF1
    LD ($4F11),A                                     ; $4CF3
    RET                                              ; $4CF6
    ; $4CF7–$4CFB: bytes da imagem RAM.
    db $00,$00,$00,$00,$00

L_4CFC:
    DEC HL                                           ; $4CFC
    CALL L_6528                                      ; $4CFD
    LD BC,$12B                                       ; $4D00
    JR NZ,L_4D08                                     ; $4D03
    LD BC,$254                                       ; $4D05

L_4D08:
    XOR A                                            ; $4D08
    JR L_4D18                                        ; $4D09

L_4D0B:
    INC HL                                           ; $4D0B
    CALL L_6528                                      ; $4D0C
    LD BC,$148                                       ; $4D0F
    JR NZ,L_4D17                                     ; $4D12
    LD BC,$271                                       ; $4D14

L_4D17:
    LD A,B                                           ; $4D17

L_4D18:
    LD (MORTE_DO_CARA),BC                            ; $4D18
    LD (ZERO),A                                      ; $4D1C
    PUSH HL                                          ; $4D1F
    CALL L_4ECD                                      ; $4D20
    POP HL                                           ; $4D23
    NOP                                              ; $4D24
    LD DE,$21                                        ; $4D25
    LD B,D                                           ; $4D28

L_4D29:
    ADD HL,DE                                        ; $4D29
    INC B                                            ; $4D2A
    LD A,(HL)                                        ; $4D2B
    CP $8A                                           ; $4D2C
    JR NZ,L_4D29                                     ; $4D2E
    LD HL,(DOIS)                                     ; $4D30
    LD DE,$2D8                                       ; $4D33
    LD A,(ONE)                                       ; $4D36
    CP $0                                            ; $4D39
    ; Caderno, pág. 84 (PDF 088). Ramo após teste, seguido de deslocamento de 757 bytes.
    JR Z,L_4D40                                      ; $4D3B
    LD DE,$2F5                                       ; $4D3D

L_4D40:
    ADD HL,DE                                        ; $4D40
    LD DE,$FFDF                                      ; $4D41

L_4D44:
    ADD HL,DE                                        ; $4D44
    DJNZ L_4D44                                      ; $4D45
    LD (CARA),HL                                     ; $4D47
    LD HL,(DOIS)                                     ; $4D4A
    LD DE,$302                                       ; $4D4D
    ADD HL,DE                                        ; $4D50
    LD A,(ONE)                                       ; $4D51
    CP B                                             ; $4D54
    LD B,$1                                          ; $4D55
    PUSH HL                                          ; $4D57
    PUSH AF                                          ; $4D58
    CALL Z,L_5EC8                                    ; $4D59
    POP AF                                           ; $4D5C
    PUSH AF                                          ; $4D5D
    CALL NZ,L_5EDF                                   ; $4D5E
    POP AF                                           ; $4D61
    POP HL                                           ; $4D62
    CALL L_64A2                                      ; $4D63
    ADD HL,DE                                        ; $4D66
    NOP                                              ; $4D67
    PUSH AF                                          ; $4D68
    CALL Z,L_5EC8                                    ; $4D69
    POP AF                                           ; $4D6C
    PUSH AF                                          ; $4D6D
    CALL NZ,L_5EDF                                   ; $4D6E
    LD HL,(LINHA_DADOS_TELAS)                        ; $4D71  Passagem de tela: carrega o ponteiro do registro atual (págs. 1-A e 142).
    LD BC,$A                                         ; $4D74  Cada registro de tela tem 10 bytes.
    AND A                                            ; $4D77
    SBC HL,BC                                        ; $4D78  Calcula inicialmente o endereço do registro anterior.
    POP AF                                           ; $4D7A
    JR NZ,L_4D7F                                     ; $4D7B
    ADD HL,BC                                        ; $4D7D  Neste ramo, dois ADD desfazem o recuo e avançam um registro.
    ADD HL,BC                                        ; $4D7E

L_4D7F:
    LD (LINHA_DADOS_TELAS),HL                        ; $4D7F  Grava o endereço do novo registro.
    CALL L_4A95                                      ; $4D82  Redesenha a segunda página com o novo registro.
    CALL L_4ECD                                      ; $4D85
    CALL L_510F                                      ; $4D88
    LD A,$3                                          ; $4D8B
    ; Caderno, pág. 85 (PDF 089). Espera e volta à primeira rotina do ciclo.
    CALL L_6500                                      ; $4D8D
    JP L_4B02                                        ; $4D90

    ; Cabeça e braço, seguidos de três quadros de pernas.
    ; Pág. 1. Cada sequência em pé contém quatro grupos de seis caracteres: cabeça e braço, depois
    ; três quadros das pernas.
PERSONAGEM_DIREITA:
    ; $4D93–$4DAA: byte[4][6]
    ; Prévia do cara em pé, do topo à base (pág. 1).
    ; 4F97 desenha duas linhas de três células em ordem descendente na tela.
    ; A parte superior é fixa. PRINT seleciona um dos três quadros das pernas.
    ; Espaços no desenho representam células vazias.
    ; Cara para a direita, quadro 1: cabeça $4D93, pernas $4D99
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
    ; Cara para a direita, quadro 2: cabeça $4D93, pernas $4D9F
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
    ; Cara para a direita, quadro 3: cabeça $4D93, pernas $4DA5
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
    ; Dados em RAM, cabeça e braço seguidos dos três quadros de pernas.
    ; $4D93 | cabeça e braço
    db $85,$9B,$00  ; │▐⟨inv:.⟩␠│
    db $02,$82,$04  ; │▝▙▖│
    ; $4D99 | pernas, quadro 1
    db $00,$05,$00  ; │␠▌␠│
    db $00,$82,$00  ; │␠▙␠│
    ; $4D9F | pernas, quadro 2
    db $87,$82,$00  ; │▗▙␠│
    db $07,$85,$04  ; │▛▐▖│
    ; $4DA5 | pernas, quadro 3
    db $00,$05,$87  ; │␠▌▗│
    db $07,$03,$03  ; │▛▀▀│

    ; Personagem na corda, voltado à direita.
PERSONAGEM_CORDA_DIREITA:
    ; $4DAB–$4DB6: byte[12]
    ; Cara pendurado na corda, voltado à direita (pág. 1).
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
    ; $4DAB | na corda, parte superior
    db $85,$9B,$00  ; │▐⟨inv:.⟩␠│
    db $02,$82,$81  ; │▝▙▟│
    ; $4DB1 | na corda, parte inferior
    db $00,$82,$04  ; │␠▙▖│
    db $00,$00,$82  ; │␠␠▙│

    ; Cabeça e braço, seguidos de três quadros de pernas.
PERSONAGEM_ESQUERDA:
    ; $4DB7–$4DCE: byte[4][6]
    ; Prévia do cara em pé, do topo à base (pág. 1).
    ; 4F97 desenha duas linhas de três células em ordem descendente na tela.
    ; A parte superior é fixa. PRINT seleciona um dos três quadros das pernas.
    ; Espaços no desenho representam células vazias.
    ; Cara para a esquerda, quadro 1: cabeça $4DB7, pernas $4DBD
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
    ; Cara para a esquerda, quadro 2: cabeça $4DB7, pernas $4DC3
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
    ; Cara para a esquerda, quadro 3: cabeça $4DB7, pernas $4DC9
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
    ; Dados em RAM, cabeça e braço seguidos dos três quadros de pernas.
    ; $4DB7 | cabeça e braço
    db $00,$9B,$05  ; │␠⟨inv:.⟩▌│
    db $87,$81,$01  ; │▗▟▘│
    ; $4DBD | pernas, quadro 1
    db $00,$85,$00  ; │␠▐␠│
    db $00,$81,$00  ; │␠▟␠│
    ; $4DC3 | pernas, quadro 2
    db $00,$81,$04  ; │␠▟▖│
    db $87,$05,$84  ; │▗▌▜│
    ; $4DC9 | pernas, quadro 3
    db $04,$85,$00  ; │▖▐␠│
    db $03,$03,$84  ; │▀▀▜│

    ; Personagem na corda, voltado à esquerda.
PERSONAGEM_CORDA_ESQUERDA:
    ; $4DCF–$4DDA: byte[12]
    ; Cara pendurado na corda, voltado à esquerda (pág. 1).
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
    ; $4DCF | na corda, parte superior
    db $00,$9B,$05  ; │␠⟨inv:.⟩▌│
    db $82,$81,$01  ; │▙▟▘│
    ; $4DD5 | na corda, parte inferior
    db $87,$81,$00  ; │▗▟␠│
    db $81,$00,$00  ; │▟␠␠│

    ; Trajetória do pulo. C9 é marcador lido pela rotina.
    ; Págs. 1 e 6. As três tabelas de pulo usam pares deslocamento/quadro. C9 termina a leitura; os
    ; dois zeros seguintes são reserva. O caderno descreve o alcance lateral como cinco colunas.
PULO_DIREITA:
    ; $4DDB–$4DE9: TrajetoriaPulo6
    db $BF,$00,$BF,$06,$01,$0C,$01,$06,$43,$00,$43,$00,$C9,$00,$00

    ; Trajetória do pulo. C9 é marcador lido pela rotina.
PULO_ESQUERDA:
    ; $4DEA–$4DF8: TrajetoriaPulo6
    db $BD,$00,$BD,$06,$FF,$0C,$FF,$06,$41,$00,$41,$00,$C9,$00,$00

    ; Trajetória do pulo. C9 é marcador lido pela rotina.
PULO_PARA_CIMA:
    ; $4DF9–$4E0B: TrajetoriaPulo8
    db $BE,$00,$DF,$06,$DF,$0C,$00,$06,$00,$0C,$21,$06,$21,$00,$42,$00
    db $C9,$00,$00

    ; Quatro quadros de morte, seguidos do marcador 48.
    ; Págs. 1–2. Quatro quadros de 18 bytes por direção: largura, altura e 16 caracteres. O byte 48
    ; após o último quadro faz o laço voltar 72 bytes.
MORTE_DIREITA:
    ; $4E0C–$4E54: AnimacaoMorte
    ; $4E0C | MD1
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
    ; │    ████████████                │
    ; │    ███████▀█▀██                │
    ; │    ██████▀▀ ▀▀█                │
    ; │    ███████▀▄▀██                │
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
    db $04,$04  ; 4 colunas × 4 linhas
    db $07,$03,$03,$00  ; │▛▀▀␠│
    db $00,$05,$87,$00  ; │␠▌▗␠│
    db $02,$82,$04,$00  ; │▝▙▖␠│
    db $85,$97,$00,$00  ; │▐⟨inv:*⟩␠␠│
    ; $4E1E | MD2
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
    ; │████████                        │
    ; │████████                        │
    ; │    ████            ████████████│
    ; │    ████            ████████████│
    ; │    ████████████████████████████│
    ; │    ███████████████████████▀█▀██│
    ; │    ████        ████    ██▀▀ ▀▀█│
    ; │    ████        ████    ███▀▄▀██│
    ; │    ████        ████            │
    ; │    ████        ████            │
    ; │    ████████                    │
    ; │    ████████                    │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 colunas × 4 linhas
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $85,$04,$01,$00  ; │▐▖▘␠│
    db $85,$03,$07,$97  ; │▐▀▛⟨inv:*⟩│
    db $84,$00,$87,$83  ; │▜␠▗▄│
    ; $4E30 | MD3
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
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
    ; │        ███▀█▀██████            │
    ; │        ██▀▀ ▀▀█████            │
    ; │        ███▀▄▀██████            │
    db $04,$04  ; 4 colunas × 4 linhas
    db $00,$97,$05,$00  ; │␠⟨inv:*⟩▌␠│
    db $02,$84,$04,$00  ; │▝▜▖␠│
    db $01,$85,$00,$00  ; │▘▐␠␠│
    db $83,$83,$81,$00  ; │▄▄▟␠│
    ; $4E42 | MD4
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
    ; │                    ████████    │
    ; │                    ████████    │
    ; │            ████        ████    │
    ; │            ████        ████    │
    ; │████████    ████        ████    │
    ; │███▀█▀██    ████        ████    │
    ; │██▀▀ ▀▀█████████████████████    │
    ; │███▀▄▀██████████████████████    │
    ; │████████████            ████    │
    ; │████████████            ████    │
    ; │                        ████████│
    ; │                        ████████│
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 colunas × 4 linhas
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $03,$01,$00,$82  ; │▀▘␠▙│
    db $97,$81,$83,$05  ; │⟨inv:*⟩▟▄▌│
    db $00,$87,$02,$05  ; │␠▗▝▌│
    db $48  ; marcador $48, reinicia a animação

    ; Quatro quadros de morte, seguidos do marcador 48.
MORTE_ESQUERDA:
    ; $4E55–$4E9D: AnimacaoMorte
    ; $4E55 | ME1
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
    ; │                ████████████    │
    ; │                ███▀█▀██████    │
    ; │                ██▀▀ ▀▀█████    │
    ; │                ███▀▄▀██████    │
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
    db $04,$04  ; 4 colunas × 4 linhas
    db $00,$03,$03,$84  ; │␠▀▀▜│
    db $00,$04,$85,$00  ; │␠▖▐␠│
    db $00,$87,$81,$01  ; │␠▗▟▘│
    db $00,$00,$97,$05  ; │␠␠⟨inv:*⟩▌│
    ; $4E67 | ME2
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
    ; │                        ████████│
    ; │                        ████████│
    ; │████████████            ████    │
    ; │████████████            ████    │
    ; │████████████████████████████    │
    ; │███▀█▀██████████████████████    │
    ; │██▀▀ ▀▀█    ████        ████    │
    ; │███▀▄▀██    ████        ████    │
    ; │            ████        ████    │
    ; │            ████        ████    │
    ; │                    ████████    │
    ; │                    ████████    │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 colunas × 4 linhas
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $00,$02,$87,$05  ; │␠▝▗▌│
    db $97,$84,$03,$05  ; │⟨inv:*⟩▜▀▌│
    db $83,$04,$00,$07  ; │▄▖␠▛│
    ; $4E79 | ME3
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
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
    ; │            ███████▀█▀██        │
    ; │            ██████▀▀ ▀▀█        │
    ; │            ███████▀▄▀██        │
    db $04,$04  ; 4 colunas × 4 linhas
    db $00,$85,$97,$00  ; │␠▐⟨inv:*⟩␠│
    db $00,$87,$07,$01  ; │␠▗▛▘│
    db $00,$00,$05,$02  ; │␠␠▌▝│
    db $00,$82,$83,$83  ; │␠▙▄▄│
    ; $4E8B | ME4
    ; Quadro de morte do cara, ordem de exibição (DB da base ao topo).
    ; │    ████████                    │
    ; │    ████████                    │
    ; │    ████        ████            │
    ; │    ████        ████            │
    ; │    ████        ████    ████████│
    ; │    ████        ████    ███▀█▀██│
    ; │    ██████████████████████▀▀ ▀▀█│
    ; │    ███████████████████████▀▄▀██│
    ; │    ████            ████████████│
    ; │    ████            ████████████│
    ; │████████                        │
    ; │████████                        │
    ; │                                │
    ; │                                │
    ; │                                │
    ; │                                │
    db $04,$04  ; 4 colunas × 4 linhas
    db $00,$00,$00,$00  ; │␠␠␠␠│
    db $81,$00,$02,$03  ; │▟␠▝▀│
    db $85,$83,$82,$97  ; │▐▄▙⟨inv:*⟩│
    db $85,$01,$04,$00  ; │▐▘▖␠│
    db $48  ; marcador $48, reinicia a animação
    ; $4E9E–$4EAB: bytes da imagem RAM.
    db $03,$04,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

    ; Copia três caracteres por linha, ao longo de quatro linhas.
RESERVA_CARACTERES:
    LD DE,$4EA0                                      ; $4EAC  RESERVA: destino do buffer de caracteres (pág. 11).
    LD C,$4                                          ; $4EAF  C conta quatro linhas.

L_4EB1:
    LD B,$3                                          ; $4EB1  B conta três caracteres por linha.

L_4EB3:
    LD A,(HL)                                        ; $4EB3
    LD (DE),A                                        ; $4EB4
    INC HL                                           ; $4EB5
    INC DE                                           ; $4EB6
    DJNZ L_4EB3                                      ; $4EB7
    PUSH BC                                          ; $4EB9
    LD BC,$FFDC                                      ; $4EBA
    ADD HL,BC                                        ; $4EBD
    POP BC                                           ; $4EBE
    DEC C                                            ; $4EBF
    JR NZ,L_4EB1                                     ; $4EC0
    RET                                              ; $4EC2

    ; Configura o teste de colisão durante o desenho do personagem.
TESTA_MORTE_DO_CARA:
    ; Caderno, pág. 12 (PDF 015). Entradas do teste de morte e de apagar. Os valores em HL são
    ; usados para modificar instruções em RAM.
    LD HL,$1020                                      ; $4EC3  LD (4FA8),HL vai gravar 20 10: JR NZ para o ramo de morte (pág. 12).
    JR L_4ED0                                        ; $4EC6

L_4EC8:
    LD HL,$6                                         ; $4EC8  Grava 06 00 no ponto de alteração para apagar o personagem.
    JR L_4ED0                                        ; $4ECB

L_4ECD:
    LD HL,$0                                         ; $4ECD  Grava dois NOPs no ponto de alteração para imprimir o personagem.

L_4ED0:
    LD (PATCH_DESENHO_CARA),HL                       ; $4ED0  Altera os dois bytes executados em $4FA8 conforme o modo.

L_4ED3:
    LD HL,(CARA)                                     ; $4ED3  Recupera a posição de vídeo do personagem.
    LD A,(TWO)                                       ; $4ED6
    CP $2                                            ; $4ED9
    JR NZ,L_4EEC                                     ; $4EDB
    LD DE,PERSONAGEM_CORDA_DIREITA                   ; $4EDD  Seleciona os caracteres do personagem na corda, voltado à direita (pág. 1).
    LD A,(ONE)                                       ; $4EE0
    CP $0                                            ; $4EE3
    JR Z,L_4EF9                                      ; $4EE5
    LD DE,PERSONAGEM_CORDA_ESQUERDA                  ; $4EE7  Seleciona os caracteres do personagem na corda, voltado à esquerda.
    JR L_4EF9                                        ; $4EEA

L_4EEC:
    LD DE,PERSONAGEM_DIREITA                         ; $4EEC  Personagem em pé, voltado à direita.
    LD A,(ONE)                                       ; $4EEF
    CP $0                                            ; $4EF2
    JR Z,L_4EF9                                      ; $4EF4
    LD DE,PERSONAGEM_ESQUERDA                        ; $4EF6  Personagem em pé, voltado à esquerda.

L_4EF9:
    PUSH HL                                          ; $4EF9
    DEC HL                                           ; $4EFA
    CALL L_4F97                                      ; $4EFB  Desenha cabeça e braço na parte superior da figura.
    LD A,(PRINT)                                     ; $4EFE
    CP B                                             ; $4F01
    JR Z,L_4F08                                      ; $4F02

L_4F04:
    INC DE                                           ; $4F04
    DEC A                                            ; $4F05
    JR NZ,L_4F04                                     ; $4F06

L_4F08:
    CALL L_4F97                                      ; $4F08  Desenha a parte inferior com o deslocamento de quadro em PRINT.
    ; Caderno, pág. 13 (PDF 016). Distingue o modo de apagar pelo valor em 4FA8.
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
    JR Z,L_4F23                                      ; $4F1D
    CP $96                                           ; $4F1F
    JR NZ,L_4F26                                     ; $4F21

L_4F23:
    LD (BANDEIRA_ELEVADOR),A                         ; $4F23

L_4F26:
    LD A,(PATCH_DESENHO_CARA)                        ; $4F26
    CP B                                             ; $4F29
    RET Z                                            ; $4F2A
    LD A,(HL)                                        ; $4F2B
    CP B                                             ; $4F2C
    JR Z,L_4F4A                                      ; $4F2D
    CALL L_6566                                      ; $4F2F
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
    JR NZ,L_4F43                                     ; $4F3D
    CP $80                                           ; $4F3F
    JR Z,L_4F4A                                      ; $4F41

L_4F43:
    CP $8                                            ; $4F43
    JR Z,L_4F4A                                      ; $4F45
    CP $9                                            ; $4F47
    RET NZ                                           ; $4F49

L_4F4A:
    POP BC                                           ; $4F4A
    CALL L_4EC8                                      ; $4F4B
    LD DE,(LINHA_DADOS_TELAS)                        ; $4F4E
    INC DE                                           ; $4F52
    INC DE                                           ; $4F53
    INC DE                                           ; $4F54
    LD A,(DE)                                        ; $4F55
    BIT $7,A                                         ; $4F56
    JR Z,L_4F62                                      ; $4F58
    ; Caderno, pág. 14 (PDF 017). Testa o bit 6 que o caderno associa à tonalidade do lago.
    BIT $6,A                                         ; $4F5A
    JR Z,L_4F62                                      ; $4F5C
    XOR A                                            ; $4F5E
    LD ($4FA0),A                                     ; $4F5F

L_4F62:
    LD BC,$83                                        ; $4F62
    ADD HL,BC                                        ; $4F65
    LD A,(HL)                                        ; $4F66
    CP $8A                                           ; $4F67
    JR Z,L_4FD3                                      ; $4F69
    CP $94                                           ; $4F6B
    JR Z,L_4FD3                                      ; $4F6D
    CP $96                                           ; $4F6F
    JR Z,L_4FD3                                      ; $4F71
    PUSH HL                                          ; $4F73
    CALL RESERVA_CARACTERES                          ; $4F74
    LD HL,(CARA)                                     ; $4F77
    LD C,$21                                         ; $4F7A
    ADD HL,BC                                        ; $4F7C
    LD (CARA),HL                                     ; $4F7D
    CALL L_4ECD                                      ; $4F80
    LD A,$7                                          ; $4F83
    CALL L_6500                                      ; $4F85
    CALL L_4EC8                                      ; $4F88
    POP HL                                           ; $4F8B
    LD DE,$4E9E                                      ; $4F8C
    CALL IMPRIME_CARACTERES                          ; $4F8F
    LD HL,(CARA)                                     ; $4F92
    JR L_4F62                                        ; $4F95

L_4F97:
    LD C,$2                                          ; $4F97  Desenha um grupo de duas linhas de três células.

L_4F99:
    LD B,$3                                          ; $4F99

L_4F9B:
    PUSH BC                                          ; $4F9B
    LD A,(DE)                                        ; $4F9C
    CP $0                                            ; $4F9D
    JR Z,L_4FAB                                      ; $4F9F
    LD B,A                                           ; $4FA1
    ; Caderno, pág. 15 (PDF 018). Testa caracteres da tela durante o desenho do personagem.
    LD A,(HL)                                        ; $4FA2
    CP $0                                            ; $4FA3
    JR Z,PATCH_DESENHO_CARA                          ; $4FA5
    CP B                                             ; $4FA7

    ; Código modificado em RAM por 0x4ED0. O modo decide quais dois bytes serão executados aqui.
PATCH_DESENHO_CARA:
    JR NZ,L_4FBA                                     ; $4FA8
    LD (HL),B                                        ; $4FAA

L_4FAB:
    NOP                                              ; $4FAB
    INC HL                                           ; $4FAC
    INC DE                                           ; $4FAD
    POP BC                                           ; $4FAE
    DJNZ L_4F9B                                      ; $4FAF
    PUSH BC                                          ; $4FB1
    LD C,$1E                                         ; $4FB2  Soma 30 aos três INC HL: passa à linha seguinte abaixo.
    ADD HL,BC                                        ; $4FB4
    POP BC                                           ; $4FB5
    DEC C                                            ; $4FB6
    JR NZ,L_4F99                                     ; $4FB7
    RET                                              ; $4FB9

L_4FBA:
    POP BC                                           ; $4FBA
    POP BC                                           ; $4FBB
    POP HL                                           ; $4FBC
    POP BC                                           ; $4FBD
    LD HL,$3601                                      ; $4FBE
    CALL L_4CEE                                      ; $4FC1
    CALL L_4ED3                                      ; $4FC4
    LD A,$70                                         ; $4FC7
    LD ($4FAA),A                                     ; $4FC9
    CALL L_6539                                      ; $4FCC
    ADD HL,BC                                        ; $4FCF
    CALL RESERVA_CARACTERES                          ; $4FD0

L_4FD3:
    LD B,$F                                          ; $4FD3

L_4FD5:
    PUSH BC                                          ; $4FD5
    ; Caderno, pág. 16 (PDF 019). Controla o tempo da piscada na sequência de morte.
    LD A,$A                                          ; $4FD6
    CALL L_6500                                      ; $4FD8
    CALL L_4403                                      ; $4FDB
    LD (HL),$95                                      ; $4FDE
    LD BC,$62                                        ; $4FE0
    ADD HL,BC                                        ; $4FE3
    LD A,$A                                          ; $4FE4
    CALL L_6500                                      ; $4FE6
    LD DE,$4E9E                                      ; $4FE9
    CALL IMPRIME_CARACTERES                          ; $4FEC
    POP BC                                           ; $4FEF
    DJNZ L_4FD5                                      ; $4FF0
    LD A,$A                                          ; $4FF2
    LD ($4FA0),A                                     ; $4FF4
    CALL L_6500                                      ; $4FF7
    LD A,(ONE)                                       ; $4FFA
    CP $0                                            ; $4FFD
    LD DE,MORTE_DIREITA                              ; $4FFF  Primeiro quadro dos caracteres de morte para a direita (págs. 1–2).
    JR Z,L_5007                                      ; $5002
    LD DE,MORTE_ESQUERDA                             ; $5004  Primeiro quadro dos caracteres de morte para a esquerda.

L_5007:
    LD B,$B                                          ; $5007

L_5009:
    CALL IMPRIME_CARACTERES                          ; $5009
    LD A,$F                                          ; $500C
    CALL L_6500                                      ; $500E
    LD A,(DE)                                        ; $5011
    CP $48                                           ; $5012  48 é o marcador de repetição dos quadros de morte.
    JR NZ,L_501A                                     ; $5014

L_5016:
    DEC DE                                           ; $5016  Recua 72 bytes, quatro quadros de 18 bytes.
    DEC A                                            ; $5017
    JR NZ,L_5016                                     ; $5018

L_501A:
    DJNZ L_5009                                      ; $501A
    LD HL,(DOIS)                                     ; $501C
    LD DE,$317                                       ; $501F
    ADD HL,DE                                        ; $5022
    LD B,$1                                          ; $5023
    CALL L_5EDF                                      ; $5025
    LD HL,(D_FILE)                                   ; $5028
    ADD HL,DE                                        ; $502B
    INC B                                            ; $502C
    CALL L_5EDF                                      ; $502D
    LD A,$FF                                         ; $5030
    CALL L_6500                                      ; $5032
    LD A,(THREE)                                     ; $5035
    CP $0                                            ; $5038
    JP NZ,L_50C0                                     ; $503A
    LD A,(HL)                                        ; $503D
    CP $9C                                           ; $503E
    JR Z,L_50C0                                      ; $5040
    ; Caderno, pág. 86 (PDF 090). Chama as duas variantes do CLS espiral, de 22 linhas.
    CALL L_48F4                                      ; $5042
    CALL L_48EA                                      ; $5045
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
    CALL L_4A95                                      ; $5063
    LD A,$64                                         ; $5066
    CALL L_6500                                      ; $5068
    CALL L_4ECD                                      ; $506B
    CALL L_510F                                      ; $506E
    LD A,$F                                          ; $5071
    CALL L_6500                                      ; $5073

L_5076:
    LD A,(LAST_K)                                    ; $5076
    CP $FF                                           ; $5079
    JR Z,L_5076                                      ; $507B
    JP L_4B02                                        ; $507D
    ; $5080–$50BF: bytes da imagem RAM.
    db $5D,$60,$64,$32,$5B,$5C,$32,$61,$66,$5E,$66,$FF,$67,$69,$5C,$6A
    db $6A,$60,$66,$65,$5C,$32,$6C,$64,$58,$32,$6B,$5C,$5A,$63,$58,$32
    db $67,$4A,$32,$61,$66,$5E,$58,$69,$FF,$66,$6C,$32,$3D,$60,$3D,$32
    db $67,$58,$69,$58,$32,$60,$65,$6A,$6B,$69,$6C,$5A,$66,$5C,$6A,$FF

L_50C0:
    ; Caderno, pág. 87 (PDF 091). Espera antes de imprimir “Fim de jogo”.
    LD A,$FF                                         ; $50C0
    CALL L_59B8                                      ; $50C2
    LD HL,(D_FILE)                                   ; $50C5
    LD BC,$21B                                       ; $50C8
    ADD HL,BC                                        ; $50CB
    LD DE,$5080                                      ; $50CC
    CALL L_648B                                      ; $50CF
    LD BC,$2F                                        ; $50D2
    ADD HL,BC                                        ; $50D5
    INC DE                                           ; $50D6
    LD A,$C8                                         ; $50D7
    CALL L_6500                                      ; $50D9
    CALL L_648B                                      ; $50DC
    LD C,$29                                         ; $50DF
    ADD HL,BC                                        ; $50E1
    INC DE                                           ; $50E2
    LD A,$32                                         ; $50E3
    CALL L_6500                                      ; $50E5
    CALL L_648B                                      ; $50E8
    LD D,$2                                          ; $50EB

L_50ED:
    LD C,$FF                                         ; $50ED

L_50EF:
    LD B,$FF                                         ; $50EF

L_50F1:
    LD HL,(LAST_K)                                   ; $50F1
    LD A,L                                           ; $50F4
    CP $DF                                           ; $50F5
    JR NZ,L_50FF                                     ; $50F7
    LD A,H                                           ; $50F9
    CP $F7                                           ; $50FA
    JP Z,MOSTRA_INSTRUCOES                           ; $50FC

L_50FF:
    CP $FF                                           ; $50FF
    JP NZ,INICIO_JOGO_REAL                           ; $5101
    ; Caderno, pág. 88 (PDF 092). Contadores da sequência de fim de jogo.
    DJNZ L_50F1                                      ; $5104
    DEC C                                            ; $5106
    JR NZ,L_50EF                                     ; $5107
    DEC D                                            ; $5109
    JR NZ,L_50ED                                     ; $510A
    JP INICIO_DEMONSTRACAO                           ; $510C

L_510F:
    LD HL,(DOIS)                                     ; $510F
    LD (D_FILE),HL                                   ; $5112
    PUSH HL                                          ; $5115
    CALL L_650A                                      ; $5116
    LD (DOIS),HL                                     ; $5119
    POP HL                                           ; $511C
    LD (UM),HL                                       ; $511D
    RET                                              ; $5120

    ; Entrada de teste do desenho genérico.
TESTA_TESOURO:
    ; Caderno, pág. 17 (PDF 020). Depois da morte, anota CLS em espiral e teste de demonstração.
    ; Entradas do desenho genérico: 5121 testa tesouros, 5127 apaga caracteres, 512D imprime. O
    ; trecho instala bytes diferentes no ponto 5150: JR NZ, LD B,0 ou dois NOPs.
    PUSH HL                                          ; $5121
    LD HL,$1A20                                      ; $5122  A rotina grava 20 1A em 5150 para testar tesouro (pág. 17).
    JR L_5135                                        ; $5125

    ; Entrada de limpeza do desenho genérico.
APAGA_CARACTERES:
    PUSH HL                                          ; $5127
    LD HL,$6                                         ; $5128  Grava 06 00, ou LD B,0, no modo de apagar.
    JR L_5135                                        ; $512B

    ; Entrada de impressão do desenho genérico.
IMPRIME_CARACTERES:
    PUSH HL                                          ; $512D
    LD HL,$0                                         ; $512E  Grava 00 00, dois NOPs, no modo de imprimir.
    XOR A                                            ; $5131
    LD ($5148),A                                     ; $5132  Na impressão, zera o deslocamento do JR em $5147 para desenhar também os espaços.

L_5135:
    LD (PATCH_DESENHO_CARACTERES),HL                 ; $5135  Seleciona a operação de 5150 escrevendo seus dois bytes em RAM.
    POP HL                                           ; $5138
    PUSH HL                                          ; $5139
    PUSH BC                                          ; $513A
    LD A,(DE)                                        ; $513B
    LD B,A                                           ; $513C  Primeiro byte de um quadro: largura.
    INC DE                                           ; $513D
    LD A,(DE)                                        ; $513E
    LD C,A                                           ; $513F  Segundo byte de um quadro: altura.

L_5140:
    PUSH BC                                          ; $5140
    PUSH HL                                          ; $5141

L_5142:
    PUSH BC                                          ; $5142
    INC DE                                           ; $5143
    LD A,(DE)                                        ; $5144
    CP $0                                            ; $5145  Testa o código de espaço ZX81, $00.
    JR Z,L_5153                                      ; $5147  Teste e limpeza pulam espaços. No modo de impressão, o salto cai em $5149.
    ; Caderno, pág. 18 (PDF 021). Teste de célula da tela.
    LD B,A                                           ; $5149
    LD A,(HL)                                        ; $514A
    CP $0                                            ; $514B
    JR Z,PATCH_DESENHO_CARACTERES                    ; $514D
    CP B                                             ; $514F

    ; 0x5135 escreve dois bytes aqui. Conforme a entrada, executa JR NZ, LD B,0 ou dois NOPs.
PATCH_DESENHO_CARACTERES:
    JR NZ,L_516C                                     ; $5150
    LD (HL),B                                        ; $5152

L_5153:
    NOP                                              ; $5153
    INC HL                                           ; $5154
    LD A,(HL)                                        ; $5155
    CP $76                                           ; $5156
    JR NZ,L_515E                                     ; $5158
    LD BC,$FFE0                                      ; $515A
    ADD HL,BC                                        ; $515D

L_515E:
    POP BC                                           ; $515E
    DJNZ L_5142                                      ; $515F
    POP HL                                           ; $5161  Recupera a coluna inicial da linha já desenhada.
    LD BC,$FFDF                                      ; $5162  −33 no arquivo de vídeo expandido: sobe uma linha, na mesma coluna.
    ADD HL,BC                                        ; $5165
    POP BC                                           ; $5166
    DEC C                                            ; $5167
    JR NZ,L_5140                                     ; $5168
    JR L_516F                                        ; $516A

L_516C:
    POP BC                                           ; $516C
    POP HL                                           ; $516D
    POP BC                                           ; $516E

L_516F:
    INC DE                                           ; $516F
    POP BC                                           ; $5170
    POP HL                                           ; $5171
    CALL L_43EB                                      ; $5172
    RET                                              ; $5175
    ; $5176–$526A: bytes da imagem RAM.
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

    ; Posição de vídeo da corda.
    ; Págs. 20–21. CORDA guarda a posição de vídeo, END_CORDA aponta para os dados, CONTADOR_CORDA é
    ; o deslocamento desde o início da página e OMO seleciona o sentido de atualização.
CORDA:
    ; $526B–$526C: word
    dw $0000

    ; Ponteiro para os dados da animação da corda.
END_CORDA:
    ; $526D–$526E: word
    dw $0000

    ; Deslocamento usado para calcular a posição da corda.
CONTADOR_CORDA:
    ; $526F–$526F: byte
    db $00

    ; Sentido de atualização da corda e do contador.
OMO:
    ; $5270–$5270: byte
    db $00

    ; Entrada de corda para a segunda página.
DESENHA_CORDA_SEGUNDA_PAGINA:
    ; Caderno, pág. 21 (PDF 024). A metade de cima contém a inicialização riscada. A metade de baixo
    ; começa em 5271 e calcula a posição da corda na segunda página. Na entrada de tela normal em
    ; 527E, sete INC HL alcançam o byte 8. O bit 2 indica presença da corda.
    LD HL,(DOIS)                                     ; $5271  Corda na segunda página: parte de DOIS (pág. 21).
    LD A,(CONTADOR_CORDA)                            ; $5274

L_5277:
    INC HL                                           ; $5277
    DEC A                                            ; $5278
    JR NZ,L_5277                                     ; $5279
    LD (CORDA),HL                                    ; $527B

L_527E:
    XOR A                                            ; $527E  Corda na tela normal: testa o byte 8, bit 2.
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
    JR Z,L_5296                                      ; $528F
    LD A,$70                                         ; $5291
    LD ($536F),A                                     ; $5293

L_5296:
    CALL L_5354                                      ; $5296
    LD A,$77                                         ; $5299
    LD ($536F),A                                     ; $529B
    LD A,(OMO)                                       ; $529E
    ; Caderno, pág. 22 (PDF 025). Ramo da rotina da corda.
    CP B                                             ; $52A1
    JR Z,L_52BA                                      ; $52A2
    CALL L_5377                                      ; $52A4
    RES $7,A                                         ; $52A7
    CP B                                             ; $52A9
    JR Z,L_52D0                                      ; $52AA
    CALL L_5377                                      ; $52AC
    RES $7,A                                         ; $52AF
    CP B                                             ; $52B1
    JR NZ,L_52DE                                     ; $52B2
    XOR A                                            ; $52B4
    CALL L_52EE                                      ; $52B5
    JR L_52DE                                        ; $52B8

L_52BA:
    LD A,(DE)                                        ; $52BA
    RES $7,A                                         ; $52BB
    CP B                                             ; $52BD
    JR NZ,L_52DE                                     ; $52BE
    INC A                                            ; $52C0
    LD (OMO),A                                       ; $52C1
    INC A                                            ; $52C4
    LD ($52E8),A                                     ; $52C5
    CALL L_5377                                      ; $52C8
    CALL L_5377                                      ; $52CB
    JR L_52DE                                        ; $52CE

L_52D0:
    XOR A                                            ; $52D0
    LD (OMO),A                                       ; $52D1
    INC A                                            ; $52D4
    LD ($52E8),A                                     ; $52D5

L_52D8:
    INC DE                                           ; $52D8
    LD A,(DE)                                        ; $52D9
    BIT $7,A                                         ; $52DA
    ; Caderno, pág. 23 (PDF 026). Continuação da corda, avanço em DE.
    JR Z,L_52D8                                      ; $52DC

L_52DE:
    INC DE                                           ; $52DE
    LD (END_CORDA),DE                                ; $52DF
    DEC DE                                           ; $52E3
    LD A,(DE)                                        ; $52E4
    RES $7,A                                         ; $52E5
    CP $1                                            ; $52E7
    CALL NZ,L_52F1                                   ; $52E9
    JR L_5305                                        ; $52EC

L_52EE:
    LD ($52E8),A                                     ; $52EE

L_52F1:
    LD HL,(CORDA)                                    ; $52F1
    INC HL                                           ; $52F4
    LD A,(CONTADOR_CORDA)                            ; $52F5
    LD C,A                                           ; $52F8
    INC C                                            ; $52F9
    LD A,(OMO)                                       ; $52FA
    CP B                                             ; $52FD
    CALL L_6542                                      ; $52FE
    RET                                              ; $5301
    ; $5302–$5304: bytes da imagem RAM.
    db $00,$00,$00

L_5305:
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

L_5313:
    CALL L_5354                                      ; $5313
    LD A,(TWO)                                       ; $5316
    CP $2                                            ; $5319
    RET Z                                            ; $531B
    DEC HL                                           ; $531C
    LD A,(HL)                                        ; $531D
    CP B                                             ; $531E
    JR NZ,L_5333                                     ; $531F
    DEC HL                                           ; $5321
    LD A,(HL)                                        ; $5322
    ; Caderno, pág. 24 (PDF 027). Continuação dos testes ao redor da corda.
    CP B                                             ; $5323
    JR NZ,L_5334                                     ; $5324
    INC HL                                           ; $5326
    INC HL                                           ; $5327
    INC HL                                           ; $5328
    LD A,(HL)                                        ; $5329
    CP B                                             ; $532A
    JR NZ,L_5338                                     ; $532B
    INC HL                                           ; $532D
    LD A,(HL)                                        ; $532E
    CP B                                             ; $532F
    JR NZ,L_5339                                     ; $5330
    RET                                              ; $5332

L_5333:
    DEC HL                                           ; $5333

L_5334:
    PUSH HL                                          ; $5334
    XOR A                                            ; $5335
    JR L_533A                                        ; $5336

L_5338:
    INC HL                                           ; $5338

L_5339:
    PUSH HL                                          ; $5339

L_533A:
    PUSH AF                                          ; $533A
    CALL L_4EC8                                      ; $533B
    POP AF                                           ; $533E
    POP HL                                           ; $533F
    LD (ONE),A                                       ; $5340
    LD (CARA),HL                                     ; $5343
    LD A,$2                                          ; $5346
    LD (TWO),A                                       ; $5348
    XOR A                                            ; $534B
    LD (PRINT),A                                     ; $534C
    CALL L_4ECD                                      ; $534F
    JR L_5313                                        ; $5352

L_5354:
    LD HL,(CORDA)                                    ; $5354
    LD DE,(END_CORDA)                                ; $5357
    ; Caderno, pág. 25 (PDF 028). Lê um byte da forma da corda e isola o nibble alto.
    LD BC,$21                                        ; $535B
    LD A,(DE)                                        ; $535E

L_535F:
    AND $F0                                          ; $535F
    CALL L_537E                                      ; $5361
    LD A,(DE)                                        ; $5364
    AND $F                                           ; $5365
    BIT $3,A                                         ; $5367
    JR Z,L_536F                                      ; $5369
    RES $3,A                                         ; $536B
    ADD A,$80                                        ; $536D

L_536F:
    LD (HL),A                                        ; $536F
    INC DE                                           ; $5370
    LD A,(DE)                                        ; $5371
    BIT $7,A                                         ; $5372
    JR Z,L_535F                                      ; $5374
    RET                                              ; $5376

L_5377:
    DEC DE                                           ; $5377
    LD A,(DE)                                        ; $5378
    BIT $7,A                                         ; $5379
    JR Z,L_5377                                      ; $537B
    RET                                              ; $537D

L_537E:
    CP B                                             ; $537E
    RET Z                                            ; $537F
    CP $10                                           ; $5380
    JR NZ,L_5386                                     ; $5382
    INC HL                                           ; $5384
    RET                                              ; $5385

L_5386:
    CP $20                                           ; $5386
    JR NZ,L_538D                                     ; $5388
    INC HL                                           ; $538A

L_538B:
    ADD HL,BC                                        ; $538B
    RET                                              ; $538C

L_538D:
    ; Caderno, pág. 26 (PDF 029). Decodifica o passo do desenho da corda.
    CP $30                                           ; $538D
    JR Z,L_538B                                      ; $538F
    CP $40                                           ; $5391
    JR NZ,L_5396                                     ; $5393
    ADD HL,BC                                        ; $5395

L_5396:
    DEC HL                                           ; $5396
    RET                                              ; $5397
    ; $5398–$53AB: bytes da imagem RAM.
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    db $00,$00,$00,$00

    ; Inicializa e desenha os quatro slots de criaturas.
DESENHA_CRIATURAS:
    LD HL,$5399                                      ; $53AC
    LD B,$4                                          ; $53AF

L_53B1:
    LD (HL),$0                                       ; $53B1
    INC HL                                           ; $53B3
    INC HL                                           ; $53B4
    INC HL                                           ; $53B5
    INC HL                                           ; $53B6
    DJNZ L_53B1                                      ; $53B7
    ; Caderno, pág. 27 (PDF 030). Calcula a posição de desenho das criaturas na segunda página.
    LD HL,(DOIS)                                     ; $53B9
    LD BC,$18D                                       ; $53BC
    ADD HL,BC                                        ; $53BF
    LD BC,(LINHA_DADOS_TELAS)                        ; $53C0  BC começa no primeiro byte do registro de tela (págs. 27–28).
    PUSH HL                                          ; $53C4
    CALL L_5424                                      ; $53C5
    JR Z,L_53D4                                      ; $53C8
    LD ($5398),HL                                    ; $53CA
    LD ($539A),DE                                    ; $53CD
    CALL IMPRIME_CARACTERES                          ; $53D1

L_53D4:
    POP HL                                           ; $53D4
    INC BC                                           ; $53D5  Avança para o segundo slot da região superior.
    PUSH HL                                          ; $53D6
    CALL L_5424                                      ; $53D7
    JR Z,L_53E6                                      ; $53DA
    LD ($539C),HL                                    ; $53DC
    LD ($539E),DE                                    ; $53DF
    CALL IMPRIME_CARACTERES                          ; $53E3

L_53E6:
    POP HL                                           ; $53E6
    LD DE,$129                                       ; $53E7  Desloca a origem para a região inferior.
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
    CALL L_5424                                      ; $53F4
    JR Z,L_5403                                      ; $53F7
    LD ($53A0),HL                                    ; $53F9
    LD ($53A2),DE                                    ; $53FC
    CALL IMPRIME_CARACTERES                          ; $5400

L_5403:
    POP HL                                           ; $5403
    INC BC                                           ; $5404
    CALL L_5424                                      ; $5405
    ; Caderno, pág. 28 (PDF 031). Salva endereço da quarta criatura e comenta os dois nibbles do
    ; byte.
    JR Z,L_5414                                      ; $5408
    LD ($53A4),HL                                    ; $540A
    LD ($53A6),DE                                    ; $540D
    CALL IMPRIME_CARACTERES                          ; $5411

L_5414:
    POP BC                                           ; $5414
    LD A,(BC)                                        ; $5415  O byte 3 fornece os dois seletores de movimento (págs. 1-A e 29).
    CALL L_5450                                      ; $5416
    LD ($53A8),HL                                    ; $5419
    LD A,(BC)                                        ; $541C
    CALL L_5458                                      ; $541D
    LD ($53AA),HL                                    ; $5420
    RET                                              ; $5423

L_5424:
    LD A,(BC)                                        ; $5424
    AND $F                                           ; $5425  Nibble baixo: tipo de criatura, de 0 a 15 (págs. 1-A e 133).
    CP $0                                            ; $5427
    RET Z                                            ; $5429  Tipo zero deixa o slot vazio.
    LD DE,$5FFF                                      ; $542A  Base da tabela de caracteres das criaturas (pág. 89).

L_542D:
    DEC A                                            ; $542D
    JR Z,L_543B                                      ; $542E
    PUSH AF                                          ; $5430

L_5431:
    INC DE                                           ; $5431
    LD A,(DE)                                        ; $5432
    CP $C8                                           ; $5433  C8 separa os tipos na tabela de criaturas.
    JR NZ,L_5431                                     ; $5435
    INC DE                                           ; $5437
    POP AF                                           ; $5438
    JR L_542D                                        ; $5439

L_543B:
    LD A,(BC)                                        ; $543B
    AND $F0                                          ; $543C  Nibble alto: posição horizontal da criatura.
    RRC A                                            ; $543E
    RRC A                                            ; $5440
    RRC A                                            ; $5442
    RRC A                                            ; $5444
    INC A                                            ; $5446

L_5447:
    DEC A                                            ; $5447
    JR Z,L_544E                                      ; $5448
    INC HL                                           ; $544A  Cada posição horizontal corresponde a duas colunas.
    INC HL                                           ; $544B
    JR L_5447                                        ; $544C

L_544E:
    CP D                                             ; $544E
    RET                                              ; $544F

L_5450:
    ; Caderno, pág. 29 (PDF 032). Rotação para selecionar o nibble de movimentos.
    RRC A                                            ; $5450  Quatro rotações trazem o movimento das criaturas superiores ao nibble baixo.
    RRC A                                            ; $5452
    RRC A                                            ; $5454
    RRC A                                            ; $5456

L_5458:
    AND $F                                           ; $5458  O nibble baixo seleciona o movimento das criaturas inferiores.
    NOP                                              ; $545A
    NOP                                              ; $545B
    INC A                                            ; $545C
    LD HL,$6349                                      ; $545D  Base da tabela de movimentos (págs. 91–92).

L_5460:
    DEC A                                            ; $5460
    RET Z                                            ; $5461
    PUSH AF                                          ; $5462

L_5463:
    INC HL                                           ; $5463
    LD A,(HL)                                        ; $5464
    CP $C9                                           ; $5465  C9 é o delimitador do movimento na tabela.
    JR NZ,L_5463                                     ; $5467
    INC HL                                           ; $5469
    INC HL                                           ; $546A
    POP AF                                           ; $546B
    JR L_5460                                        ; $546C

L_546E:
    LD HL,($5398)                                    ; $546E
    LD A,H                                           ; $5471
    CP $0                                            ; $5472
    JR Z,L_548B                                      ; $5474
    LD DE,($539A)                                    ; $5476
    LD BC,($53A8)                                    ; $547A
    CALL L_54EB                                      ; $547E
    LD ($5398),HL                                    ; $5481
    LD ($539A),DE                                    ; $5484
    CALL IMPRIME_CARACTERES                          ; $5488

L_548B:
    LD HL,($539C)                                    ; $548B
    LD A,H                                           ; $548E
    CP $0                                            ; $548F
    ; Caderno, pág. 30 (PDF 033). Continuação da movimentação das criaturas.
    JR Z,L_54A8                                      ; $5491
    LD DE,($539E)                                    ; $5493
    LD BC,($53A8)                                    ; $5497
    CALL L_54EB                                      ; $549B
    LD ($539C),HL                                    ; $549E
    LD ($539E),DE                                    ; $54A1
    CALL IMPRIME_CARACTERES                          ; $54A5

L_54A8:
    LD ($53A8),BC                                    ; $54A8
    LD HL,($53A0)                                    ; $54AC
    LD A,H                                           ; $54AF
    CP $0                                            ; $54B0
    JR Z,L_54C9                                      ; $54B2
    LD DE,($53A2)                                    ; $54B4
    LD BC,($53AA)                                    ; $54B8
    CALL L_54EB                                      ; $54BC
    LD ($53A0),HL                                    ; $54BF
    LD ($53A2),DE                                    ; $54C2
    CALL IMPRIME_CARACTERES                          ; $54C6

L_54C9:
    LD HL,($53A4)                                    ; $54C9
    LD A,H                                           ; $54CC
    CP $0                                            ; $54CD
    JR Z,L_54E6                                      ; $54CF
    LD DE,($53A6)                                    ; $54D1
    LD BC,($53AA)                                    ; $54D5
    CALL L_54EB                                      ; $54D9
    LD ($53A4),HL                                    ; $54DC
    LD ($53A6),DE                                    ; $54DF
    CALL IMPRIME_CARACTERES                          ; $54E3

L_54E6:
    LD ($53AA),BC                                    ; $54E6
    RET                                              ; $54EA

L_54EB:
    LD A,(BC)                                        ; $54EB
    ; Caderno, pág. 31 (PDF 034). Teste para desenhar a criatura.
    CP $0                                            ; $54EC
    JR NZ,L_54F5                                     ; $54EE
    CALL IMPRIME_CARACTERES                          ; $54F0
    JR L_54F8                                        ; $54F3

L_54F5:
    CALL APAGA_CARACTERES                            ; $54F5

L_54F8:
    LD A,(BC)                                        ; $54F8
    PUSH BC                                          ; $54F9
    LD B,$0                                          ; $54FA
    LD C,A                                           ; $54FC
    CP $64                                           ; $54FD
    JR C,L_5502                                      ; $54FF
    DEC B                                            ; $5501

L_5502:
    ADD HL,BC                                        ; $5502
    POP BC                                           ; $5503
    LD A,(BC)                                        ; $5504
    CP $DF                                           ; $5505
    JR Z,L_554A                                      ; $5507
    CP $0                                            ; $5509
    JR Z,L_554A                                      ; $550B
    CP $21                                           ; $550D
    JR Z,L_554A                                      ; $550F
    CP $DE                                           ; $5511
    JR Z,L_5533                                      ; $5513
    CP $FF                                           ; $5515
    JR Z,L_5533                                      ; $5517
    CP $20                                           ; $5519
    JR Z,L_5533                                      ; $551B
    LD A,(HL)                                        ; $551D
    CP $76                                           ; $551E
    JR NZ,L_5528                                     ; $5520
    PUSH BC                                          ; $5522
    ; Caderno, pág. 32 (PDF 035). Deslocamento de -32 na página de tela.
    LD BC,$FFE0                                      ; $5523
    ADD HL,BC                                        ; $5526
    POP BC                                           ; $5527

L_5528:
    LD A,(DE)                                        ; $5528
    BIT $7,A                                         ; $5529
    JR NZ,L_554A                                     ; $552B

L_552D:
    INC DE                                           ; $552D
    DEC A                                            ; $552E
    JR NZ,L_552D                                     ; $552F
    JR L_554B                                        ; $5531

L_5533:
    LD A,(HL)                                        ; $5533
    CP $76                                           ; $5534
    JR NZ,L_553E                                     ; $5536
    PUSH BC                                          ; $5538
    LD BC,$20                                        ; $5539
    ADD HL,BC                                        ; $553C
    POP BC                                           ; $553D

L_553E:
    LD A,(DE)                                        ; $553E
    BIT $7,A                                         ; $553F
    JR Z,L_554A                                      ; $5541
    RES $7,A                                         ; $5543

L_5545:
    DEC DE                                           ; $5545
    DEC A                                            ; $5546
    JR NZ,L_5545                                     ; $5547
    DEC DE                                           ; $5549

L_554A:
    INC DE                                           ; $554A

L_554B:
    LD A,(DE)                                        ; $554B
    CP $C9                                           ; $554C
    JR NZ,L_5556                                     ; $554E
    INC DE                                           ; $5550
    LD A,(DE)                                        ; $5551

L_5552:
    ; Caderno, pág. 33 (PDF 036). Laço que decrementa DE e A.
    DEC DE                                           ; $5552
    DEC A                                            ; $5553
    JR NZ,L_5552                                     ; $5554

L_5556:
    INC BC                                           ; $5556
    LD A,(BC)                                        ; $5557
    CP $C9                                           ; $5558
    RET NZ                                           ; $555A
    INC BC                                           ; $555B
    LD A,(BC)                                        ; $555C

L_555D:
    DEC BC                                           ; $555D
    DEC A                                            ; $555E
    JR NZ,L_555D                                     ; $555F
    RET                                              ; $5561
    ; $5562–$5585: bytes da imagem RAM.
    db $03,$70,$35,$57,$0D,$DC,$D5,$55,$37,$37,$55,$55,$DC,$0D,$55,$D5
    db $70,$03,$57,$35,$C0,$00,$5C,$CD,$00,$00,$73,$73,$00,$C0,$CD,$5C
    db $C9,$00,$00,$00

L_5586:
    ; Caderno, pág. 34 (PDF 037). Teste na segunda página. Três incrementos alcançam o quarto byte,
    ; o do lago.
    LD HL,(LINHA_DADOS_TELAS)                        ; $5586
    INC HL                                           ; $5589
    INC HL                                           ; $558A
    INC HL                                           ; $558B
    LD A,(HL)                                        ; $558C  Byte 4: lago e tesouro (págs. 1-A, 34 e 48-A).
    BIT $7,A                                         ; $558D  Bit 7 limpo: não há lago.
    RET Z                                            ; $558F
    LD HL,(DOIS)                                     ; $5590
    LD BC,$1F0                                       ; $5593
    BIT $5,A                                         ; $5596  Bit 5 limpo coloca o lago em cima; ligado, embaixo.
    JR Z,L_559D                                      ; $5598
    LD BC,$253                                       ; $559A

L_559D:
    ADD HL,BC                                        ; $559D
    BIT $6,A                                         ; $559E  Bit 6 escolhe lago cinza ou preto.
    LD D,$8                                          ; $55A0  Caractere do lago cinza.
    JR Z,L_55A6                                      ; $55A2
    LD D,$80                                         ; $55A4  Caractere do lago preto.

L_55A6:
    LD (HL),D                                        ; $55A6
    INC HL                                           ; $55A7
    LD A,(HL)                                        ; $55A8
    CP $76                                           ; $55A9
    JR NZ,L_55A6                                     ; $55AB
    INC HL                                           ; $55AD
    LD A,(HL)                                        ; $55AE
    CP $8A                                           ; $55AF
    JR NZ,L_55A6                                     ; $55B1
    LD HL,(DOIS)                                     ; $55B3
    JR L_55BB                                        ; $55B6

L_55B8:
    LD HL,(D_FILE)                                   ; $55B8

L_55BB:
    LD DE,(LINHA_DADOS_TELAS)                        ; $55BB
    INC DE                                           ; $55BF
    INC DE                                           ; $55C0
    INC DE                                           ; $55C1
    LD A,(DE)                                        ; $55C2
    BIT $7,A                                         ; $55C3
    ; Caderno, pág. 35 (PDF 038). Continuação do lago. A folha contém a nota «acertar a partir
    ; daqui».
    RET Z                                            ; $55C5
    LD BC,$1AE                                       ; $55C6
    BIT $5,A                                         ; $55C9
    JR Z,L_55D0                                      ; $55CB
    LD BC,$211                                       ; $55CD

L_55D0:
    LD ($5585),A                                     ; $55D0
    ADD HL,BC                                        ; $55D3
    LD B,$4                                          ; $55D4

L_55D6:
    PUSH BC                                          ; $55D6
    LD C,$2                                          ; $55D7
    LD DE,($5583)                                    ; $55D9

L_55DD:
    CALL L_55FF                                      ; $55DD
    CALL L_55FF                                      ; $55E0
    PUSH BC                                          ; $55E3
    LD C,$19                                         ; $55E4
    ADD HL,BC                                        ; $55E6
    POP BC                                           ; $55E7
    DEC C                                            ; $55E8
    JR NZ,L_55DD                                     ; $55E9
    LD BC,$FFC6                                      ; $55EB
    ADD HL,BC                                        ; $55EE
    POP BC                                           ; $55EF
    DJNZ L_55D6                                      ; $55F0
    LD A,(DE)                                        ; $55F2
    CP $C9                                           ; $55F3
    JR NZ,L_55FA                                     ; $55F5
    LD DE,$5562                                      ; $55F7

L_55FA:
    LD ($5583),DE                                    ; $55FA
    RET                                              ; $55FE

L_55FF:
    LD B,$4                                          ; $55FF

L_5601:
    LD A,(DE)                                        ; $5601
    ; Caderno, pág. 36 (PDF 039). Roda e grava o byte de desenho.
    RLC A                                            ; $5602
    RLC A                                            ; $5604
    LD (DE),A                                        ; $5606
    AND $F                                           ; $5607
    RES $2,A                                         ; $5609
    RES $3,A                                         ; $560B
    CP $0                                            ; $560D
    JR NZ,L_5614                                     ; $560F
    XOR A                                            ; $5611
    JR L_5630                                        ; $5612

L_5614:
    CP $1                                            ; $5614
    JR NZ,L_5625                                     ; $5616
    LD A,($5585)                                     ; $5618
    BIT $6,A                                         ; $561B
    LD A,$8                                          ; $561D
    JR Z,L_5630                                      ; $561F
    LD A,$80                                         ; $5621
    JR L_5630                                        ; $5623

L_5625:
    LD A,($5585)                                     ; $5625
    BIT $6,A                                         ; $5628
    LD A,$9                                          ; $562A
    JR Z,L_5630                                      ; $562C
    LD A,$83                                         ; $562E

L_5630:
    PUSH AF                                          ; $5630
    LD A,($5585)                                     ; $5631
    BIT $6,A                                         ; $5634
    LD A,(HL)                                        ; $5636
    JR NZ,L_563D                                     ; $5637
    CP $80                                           ; $5639
    JR Z,L_5644                                      ; $563B

L_563D:
    CP $88                                           ; $563D
    ; Caderno, pág. 37 (PDF 040). Continuação do código de desenho.
    JR Z,L_5644                                      ; $563F
    POP AF                                           ; $5641
    PUSH AF                                          ; $5642
    LD (HL),A                                        ; $5643

L_5644:
    POP AF                                           ; $5644
    INC HL                                           ; $5645
    DJNZ L_5601                                      ; $5646
    INC DE                                           ; $5648
    RET                                              ; $5649
    ; $564A–$564E: bytes da imagem RAM.
    db $00,$00,$00,$00,$00

L_564F:
    XOR A                                            ; $564F
    LD ($564E),A                                     ; $5650
    LD HL,(LINHA_DADOS_TELAS)                        ; $5653
    INC HL                                           ; $5656
    INC HL                                           ; $5657
    INC HL                                           ; $5658
    LD A,(HL)                                        ; $5659
    BIT $4,A                                         ; $565A  Byte 4, bit 4: tesouro já coletado (pág. 48-A).
    RET NZ                                           ; $565C
    AND $F                                           ; $565D
    RES $3,A                                         ; $565F  Isola o tipo de tesouro nos bits 2–0.
    CP $0                                            ; $5661
    RET Z                                            ; $5663  Tipo zero: sem tesouro.
    LD ($564E),A                                     ; $5664
    ; Caderno, pág. 38 (PDF 041). Carrega o endereço dos caracteres do primeiro tesouro.
    LD DE,$64AA                                      ; $5667  Base dos caracteres do primeiro tesouro (pág. 38).

L_566A:
    DEC A                                            ; $566A
    JR Z,L_5676                                      ; $566B
    LD B,$C                                          ; $566D

L_566F:
    INC DE                                           ; $566F
    DJNZ L_566F                                      ; $5670
    JR L_566A                                        ; $5672
    ; $5674–$5675: bytes da imagem RAM.
    db $00,$00

L_5676:
    LD ($564A),DE                                    ; $5676
    LD A,(HL)                                        ; $567A
    LD HL,(DOIS)                                     ; $567B
    LD BC,$1A7                                       ; $567E
    BIT $3,A                                         ; $5681  Byte 4, bit 3: tesouro em cima se zero, embaixo se um.
    JR Z,L_5688                                      ; $5683
    LD BC,$2D0                                       ; $5685

L_5688:
    ADD HL,BC                                        ; $5688
    LD ($564C),HL                                    ; $5689
    CALL IMPRIME_CARACTERES                          ; $568C
    RET                                              ; $568F

L_5690:
    LD A,($564E)                                     ; $5690
    CP $0                                            ; $5693
    RET Z                                            ; $5695
    LD B,A                                           ; $5696
    LD HL,($564C)                                    ; $5697
    LD DE,($564A)                                    ; $569A
    CALL TESTA_TESOURO                               ; $569E  Testa se o personagem alcançou o tesouro.
    RET Z                                            ; $56A1
    XOR A                                            ; $56A2
    LD ($564E),A                                     ; $56A3
    LD DE,($564A)                                    ; $56A6
    ; Caderno, pág. 39 (PDF 042). Apaga os caracteres e alcança o byte do tesouro.
    CALL APAGA_CARACTERES                            ; $56AA
    LD HL,(LINHA_DADOS_TELAS)                        ; $56AD
    INC HL                                           ; $56B0
    INC HL                                           ; $56B1
    INC HL                                           ; $56B2
    LD A,(HL)                                        ; $56B3
    SET $4,A                                         ; $56B4  Marca o tesouro como coletado no registro da tela.
    LD (HL),A                                        ; $56B6
    PUSH BC                                          ; $56B7
    CALL L_4ECD                                      ; $56B8
    POP BC                                           ; $56BB
    LD HL,(D_FILE)                                   ; $56BC
    LD DE,$301                                       ; $56BF
    ADD HL,DE                                        ; $56C2
    PUSH BC                                          ; $56C3
    CALL L_5EC8                                      ; $56C4
    POP BC                                           ; $56C7
    LD HL,(DOIS)                                     ; $56C8
    ADD HL,DE                                        ; $56CB
    CALL L_5EC8                                      ; $56CC
    RET                                              ; $56CF
    ; $56D0–$56F1: bytes da imagem RAM.
    db $04,$08,$03,$01,$03,$01,$83,$04,$83,$04,$05,$80,$05,$05,$03,$01
    db $03,$01,$83,$04,$83,$04,$05,$80,$05,$05,$03,$01,$03,$01,$83,$04
    db $83,$04

L_56F2:
    LD HL,(DOIS)                                     ; $56F2
    JR L_56FA                                        ; $56F5

L_56F7:
    LD HL,(D_FILE)                                   ; $56F7

L_56FA:
    LD BC,(LINHA_DADOS_TELAS)                        ; $56FA
    INC BC                                           ; $56FE
    INC BC                                           ; $56FF
    INC BC                                           ; $5700
    INC BC                                           ; $5701
    INC BC                                           ; $5702
    LD DE,$18E                                       ; $5703
    ADD HL,DE                                        ; $5706
    ; Caderno, pág. 40 (PDF 043). Carrega a base dos caracteres da parede.
    LD DE,$56D0                                      ; $5707
    PUSH DE                                          ; $570A
    LD A,(BC)                                        ; $570B
    BIT $3,A                                         ; $570C
    JR Z,L_5713                                      ; $570E
    CALL IMPRIME_CARACTERES                          ; $5710

L_5713:
    LD DE,$1A                                        ; $5713
    ADD HL,DE                                        ; $5716
    POP DE                                           ; $5717
    PUSH DE                                          ; $5718
    LD A,(BC)                                        ; $5719
    BIT $2,A                                         ; $571A
    JR Z,L_5721                                      ; $571C
    CALL IMPRIME_CARACTERES                          ; $571E

L_5721:
    LD DE,$10F                                       ; $5721
    ADD HL,DE                                        ; $5724
    POP DE                                           ; $5725
    PUSH DE                                          ; $5726
    LD A,(BC)                                        ; $5727
    BIT $1,A                                         ; $5728
    JR Z,L_572F                                      ; $572A
    CALL IMPRIME_CARACTERES                          ; $572C

L_572F:
    LD DE,$1A                                        ; $572F
    ADD HL,DE                                        ; $5732
    POP DE                                           ; $5733
    LD A,(BC)                                        ; $5734
    BIT $0,A                                         ; $5735
    RET Z                                            ; $5737
    CALL IMPRIME_CARACTERES                          ; $5738
    RET                                              ; $573B

    ; Ponteiro para os caracteres do elevador.
MAL:
    ; $573C–$573D: word
    dw $0000

    ; Diferente de zero quando o personagem está no elevador.
BANDEIRA_ELEVADOR:
    ; $573E–$573E: byte
    db $00
    ; $573F–$5741: bytes da imagem RAM.
    db $94,$96,$94  ; caracteres do elevador │⟨inv:=⟩⟨inv:-⟩⟨inv:=⟩│

    ; Inicializa o elevador e desenha na segunda página.
DESENHA_ELEVADOR_SEGUNDA_PAGINA:
    XOR A                                            ; $5742
    LD (BANDEIRA_ELEVADOR),A                         ; $5743
    LD HL,$573F                                      ; $5746
    LD (MAL),HL                                      ; $5749
    LD HL,(DOIS)                                     ; $574C
    JR L_5754                                        ; $574F

L_5751:
    LD HL,(D_FILE)                                   ; $5751

L_5754:
    LD BC,(LINHA_DADOS_TELAS)                        ; $5754
    INC BC                                           ; $5758
    INC BC                                           ; $5759
    INC BC                                           ; $575A
    INC BC                                           ; $575B
    INC BC                                           ; $575C
    LD A,(BC)                                        ; $575D  Byte 6: rotação do chão, elevador e paredes comuns (págs. 41 e 142-A).
    BIT $5,A                                         ; $575E  Bit 5 limpo: não há elevador.
    RET Z                                            ; $5760
    PUSH AF                                          ; $5761
    LD DE,(MAL)                                      ; $5762
    INC DE                                           ; $5766
    LD A,(DE)                                        ; $5767
    CP $94                                           ; $5768
    JR NZ,L_576E                                     ; $576A
    DEC DE                                           ; $576C
    DEC DE                                           ; $576D

L_576E:
    LD (MAL),DE                                      ; $576E
    LD A,(DE)                                        ; $5772
    LD B,A                                           ; $5773
    INC DE                                           ; $5774
    ; Caderno, pág. 42 (PDF 045). Continuação do elevador.
    LD A,(DE)                                        ; $5775
    LD C,A                                           ; $5776
    POP AF                                           ; $5777
    LD DE,$1BC                                       ; $5778
    ADD HL,DE                                        ; $577B
    BIT $4,A                                         ; $577C
    LD A,(BANDEIRA_ELEVADOR)                         ; $577E
    JR NZ,L_57F6                                     ; $5781
    CP $0                                            ; $5783
    JR NZ,L_57C0                                     ; $5785

L_5787:
    INC HL                                           ; $5787
    INC HL                                           ; $5788
    INC HL                                           ; $5789
    INC HL                                           ; $578A
    LD A,(HL)                                        ; $578B
    DEC HL                                           ; $578C
    CP $88                                           ; $578D
    JR Z,L_5795                                      ; $578F
    CP $80                                           ; $5791
    JR NZ,L_5796                                     ; $5793

L_5795:
    LD (HL),A                                        ; $5795

L_5796:
    DEC HL                                           ; $5796
    DEC HL                                           ; $5797
    DEC HL                                           ; $5798
    DEC HL                                           ; $5799
    DEC HL                                           ; $579A
    LD A,(HL)                                        ; $579B
    INC HL                                           ; $579C
    CP $88                                           ; $579D
    JR Z,L_57A5                                      ; $579F
    CP $80                                           ; $57A1
    JR NZ,L_57A6                                     ; $57A3

L_57A5:
    LD (HL),A                                        ; $57A5

L_57A6:
    INC HL                                           ; $57A6

L_57A7:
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

L_57B7:
    LD A,(HL)                                        ; $57B7
    CP $8A                                           ; $57B8
    RET Z                                            ; $57BA
    ; Caderno, pág. 43 (PDF 046). Escreve o caractere 83 e ajusta HL.
    LD (HL),$83                                      ; $57BB
    ADD HL,DE                                        ; $57BD
    JR L_57B7                                        ; $57BE

L_57C0:
    LD DE,$21                                        ; $57C0

L_57C3:
    LD A,(HL)                                        ; $57C3
    CP C                                             ; $57C4
    JR Z,L_57CA                                      ; $57C5
    ADD HL,DE                                        ; $57C7
    JR L_57C3                                        ; $57C8

L_57CA:
    DEC HL                                           ; $57CA
    LD A,(HL)                                        ; $57CB
    CP $8A                                           ; $57CC
    JR Z,L_57A6                                      ; $57CE

L_57D0:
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

L_57DE:
    PUSH BC                                          ; $57DE
    PUSH HL                                          ; $57DF
    PUSH DE                                          ; $57E0
    CALL L_4EC8                                      ; $57E1
    POP DE                                           ; $57E4
    LD A,(TWO)                                       ; $57E5
    CP B                                             ; $57E8
    JR NZ,L_57EF                                     ; $57E9
    ADD HL,DE                                        ; $57EB
    LD (CARA),HL                                     ; $57EC

L_57EF:
    CALL L_4ECD                                      ; $57EF
    POP HL                                           ; $57F2
    POP BC                                           ; $57F3
    JR L_57A7                                        ; $57F4

L_57F6:
    ; Caderno, pág. 44 (PDF 047). Continuação do fluxo do elevador.
    LD DE,$129                                       ; $57F6
    ADD HL,DE                                        ; $57F9
    CP $0                                            ; $57FA
    JR Z,L_57A7                                      ; $57FC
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

L_580D:
    PUSH AF                                          ; $580D
    LD A,(HL)                                        ; $580E
    CP C                                             ; $580F
    JR Z,L_581A                                      ; $5810
    ADD HL,DE                                        ; $5812
    POP AF                                           ; $5813
    DEC A                                            ; $5814
    JR NZ,L_580D                                     ; $5815
    JP L_6558                                        ; $5817

L_581A:
    POP AF                                           ; $581A
    DEC HL                                           ; $581B
    JR L_57D0                                        ; $581C
    ; $581E–$584D: bytes da imagem RAM.
    db $05,$04,$03,$03,$03,$03,$00,$86,$86,$86,$86,$80,$83,$83,$83,$81
    db $9B,$00,$00,$00,$00,$00,$05,$04,$03,$03,$03,$01,$00,$04,$04,$04
    db $83,$80,$01,$01,$01,$84,$9B,$83,$83,$83,$04,$00,$C9,$00,$00,$00

L_584E:
    LD HL,(DOIS)                                     ; $584E
    JR L_5856                                        ; $5851

L_5853:
    LD HL,(D_FILE)                                   ; $5853

L_5856:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5856
    INC DE                                           ; $585A
    INC DE                                           ; $585B
    INC DE                                           ; $585C
    INC DE                                           ; $585D
    INC DE                                           ; $585E
    INC DE                                           ; $585F
    INC DE                                           ; $5860
    LD A,(DE)                                        ; $5861
    AND $F                                           ; $5862  Os bits 1–0 do byte 8 dão a quantidade de jacarés (págs. 46 e 142-A).
    RES $2,A                                         ; $5864
    RES $3,A                                         ; $5866
    CP $0                                            ; $5868
    JR Z,L_589B                                      ; $586A
    LD BC,$1F6                                       ; $586C
    ; Caderno, pág. 46 (PDF 049). Distingue o caso de três jacarés (bits baixos 11).
    ADD HL,BC                                        ; $586F
    CP $3                                            ; $5870  Seleciona o caso de três jacarés.
    JR NZ,L_5879                                     ; $5872
    LD BC,$308                                       ; $5874
    JR L_588A                                        ; $5877

L_5879:
    CP $2                                            ; $5879
    JR NZ,L_5885                                     ; $587B
    INC HL                                           ; $587D
    INC HL                                           ; $587E
    INC HL                                           ; $587F
    LD BC,$209                                       ; $5880
    JR L_588A                                        ; $5883

L_5885:
    LD BC,$8                                         ; $5885
    ADD HL,BC                                        ; $5888
    INC B                                            ; $5889

L_588A:
    LD DE,($584B)                                    ; $588A
    CALL IMPRIME_CARACTERES                          ; $588E
    PUSH BC                                          ; $5891
    LD B,$0                                          ; $5892
    ADD HL,BC                                        ; $5894
    POP BC                                           ; $5895
    DJNZ L_588A                                      ; $5896
    NOP                                              ; $5898
    NOP                                              ; $5899
    NOP                                              ; $589A

L_589B:
    LD A,($584D)                                     ; $589B
    DEC A                                            ; $589E
    JR NZ,L_58B5                                     ; $589F
    LD HL,($584B)                                    ; $58A1
    LD BC,$16                                        ; $58A4
    ADD HL,BC                                        ; $58A7
    LD A,(HL)                                        ; $58A8
    CP $C9                                           ; $58A9
    JR NZ,L_58B0                                     ; $58AB
    LD HL,$581E                                      ; $58AD

L_58B0:
    ; Caderno, pág. 47 (PDF 050). Inicializa ponteiro e contador da animação dos jacarés.
    LD ($584B),HL                                    ; $58B0
    LD A,$11                                         ; $58B3

L_58B5:
    LD ($584D),A                                     ; $58B5
    RET                                              ; $58B8
    ; $58B9–$58BA: bytes da imagem RAM.
    db $00,$00

L_58BB:
    LD HL,(DOIS)                                     ; $58BB
    JR L_58C3                                        ; $58BE

L_58C0:
    LD HL,(D_FILE)                                   ; $58C0

L_58C3:
    LD DE,(LINHA_DADOS_TELAS)                        ; $58C3
    INC DE                                           ; $58C7
    INC DE                                           ; $58C8
    INC DE                                           ; $58C9
    INC DE                                           ; $58CA
    INC DE                                           ; $58CB
    INC DE                                           ; $58CC
    LD A,(DE)                                        ; $58CD
    ; Caderno, pág. 48 (PDF 051). Zera bit 7 e testa o índice de chão ou buraco.
    RES $7,A                                         ; $58CE
    CP $0                                            ; $58D0
    RET NZ                                           ; $58D2
    NOP                                              ; $58D3
    LD BC,$1AD                                       ; $58D4
    ADD HL,BC                                        ; $58D7
    LD A,(DE)                                        ; $58D8
    BIT $7,A                                         ; $58D9
    LD A,$88                                         ; $58DB
    JR Z,L_58E1                                      ; $58DD
    LD A,$80                                         ; $58DF

L_58E1:
    INC B                                            ; $58E1

L_58E2:
    LD DE,($407B)                                    ; $58E2
    PUSH DE                                          ; $58E6

L_58E7:
    INC HL                                           ; $58E7
    LD (HL),A                                        ; $58E8
    DEC D                                            ; $58E9
    JR NZ,L_58E7                                     ; $58EA
    POP DE                                           ; $58EC

L_58ED:
    INC HL                                           ; $58ED
    DEC E                                            ; $58EE
    JR Z,L_58F5                                      ; $58EF
    LD (HL),$0                                       ; $58F1
    JR L_58ED                                        ; $58F3

L_58F5:
    LD (HL),A                                        ; $58F5
    INC HL                                           ; $58F6
    DEC D                                            ; $58F7
    JR NZ,L_58F5                                     ; $58F8
    DJNZ L_58E2                                      ; $58FA
    CALL L_4ECD                                      ; $58FC
    LD A,($58BA)                                     ; $58FF
    DEC A                                            ; $5902
    ; Caderno, pág. 49 (PDF 053). Atualiza o contador WAIT.
    LD ($58BA),A                                     ; $5903
    RET NZ                                           ; $5906
    INC A                                            ; $5907
    LD ($58BA),A                                     ; $5908
    LD DE,($407B)                                    ; $590B
    LD A,($58B9)                                     ; $590F
    CP $0                                            ; $5912
    JR NZ,L_592C                                     ; $5914
    INC E                                            ; $5916
    INC E                                            ; $5917
    INC E                                            ; $5918
    INC E                                            ; $5919
    DEC D                                            ; $591A
    DEC D                                            ; $591B
    LD A,D                                           ; $591C
    CP $E                                            ; $591D
    JR Z,L_593B                                      ; $591F
    CP $5                                            ; $5921
    JR NZ,L_5942                                     ; $5923
    LD A,$F                                          ; $5925
    LD ($58BA),A                                     ; $5927
    JR L_593F                                        ; $592A

L_592C:
    INC D                                            ; $592C
    INC D                                            ; $592D
    DEC E                                            ; $592E
    DEC E                                            ; $592F
    DEC E                                            ; $5930
    DEC E                                            ; $5931
    LD A,D                                           ; $5932
    CP $11                                           ; $5933
    JR Z,L_5947                                      ; $5935
    CP $12                                           ; $5937
    JR NZ,L_5942                                     ; $5939

L_593B:
    LD DE,$F03                                       ; $593B

L_593E:
    XOR A                                            ; $593E

L_593F:
    LD ($58B9),A                                     ; $593F

L_5942:
    LD ($407B),DE                                    ; $5942
    RET                                              ; $5946

L_5947:
    LD DE,$1001                                      ; $5947
    LD A,$12                                         ; $594A
    ; Caderno, pág. 50 (PDF 054). Continuação do buraco que abre e fecha.
    LD ($58BA),A                                     ; $594C
    JR L_593E                                        ; $594F
    ; $5951–$5951: bytes da imagem RAM.
    db $00

L_5952:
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
    BIT $7,A                                         ; $5967  A cor é lida no bit 7 do byte 7 (pág. 142-A).
    JR Z,L_596D                                      ; $5969
    LD E,$80                                         ; $596B

L_596D:
    DEC BC                                           ; $596D
    LD A,(BC)                                        ; $596E
    BIT $7,A                                         ; $596F  Bit 7 do byte 6 seleciona a rotação do chão para a esquerda.
    JR Z,L_598E                                      ; $5971
    LD D,$2                                          ; $5973

L_5975:
    LD B,$1F                                         ; $5975
    LD C,(HL)                                        ; $5977

L_5978:
    INC HL                                           ; $5978
    LD A,(HL)                                        ; $5979
    CP E                                             ; $597A
    JR Z,L_5981                                      ; $597B
    CP $0                                            ; $597D
    ; Caderno, pág. 51 (PDF 055). Parte da rotação do chão.
    JR NZ,L_5984                                     ; $597F

L_5981:
    DEC HL                                           ; $5981
    LD (HL),A                                        ; $5982
    INC HL                                           ; $5983

L_5984:
    DJNZ L_5978                                      ; $5984
    LD (HL),C                                        ; $5986
    INC HL                                           ; $5987
    INC HL                                           ; $5988
    DEC D                                            ; $5989
    JR NZ,L_5975                                     ; $598A
    POP BC                                           ; $598C
    RET                                              ; $598D

L_598E:
    BIT $6,A                                         ; $598E
    POP BC                                           ; $5990
    RET Z                                            ; $5991
    PUSH BC                                          ; $5992
    LD BC,$1F                                        ; $5993
    ADD HL,BC                                        ; $5996
    LD D,$2                                          ; $5997

L_5999:
    LD B,$1F                                         ; $5999
    LD C,(HL)                                        ; $599B

L_599C:
    DEC HL                                           ; $599C
    LD A,(HL)                                        ; $599D
    CP E                                             ; $599E
    JR Z,L_59A5                                      ; $599F
    CP $0                                            ; $59A1
    ; Caderno, pág. 52 (PDF 056). Ramo complementar da rotação do chão.
    JR NZ,L_59A8                                     ; $59A3

L_59A5:
    INC HL                                           ; $59A5
    LD (HL),A                                        ; $59A6
    DEC HL                                           ; $59A7

L_59A8:
    DJNZ L_599C                                      ; $59A8
    LD (HL),C                                        ; $59AA
    LD BC,$40                                        ; $59AB
    ADD HL,BC                                        ; $59AE
    DEC D                                            ; $59AF
    JR NZ,L_5999                                     ; $59B0
    POP BC                                           ; $59B2
    RET                                              ; $59B3

L_59B4:
    LD A,$C4                                         ; $59B4
    JR L_59BD                                        ; $59B6

L_59B8:
    CALL L_6500                                      ; $59B8
    LD A,$CC                                         ; $59BB

L_59BD:
    LD ($4A8D),A                                     ; $59BD
    RET                                              ; $59C0
    ; $59C1–$5A0F: bytes da imagem RAM.
    db $00,$00,$00,$09,$04,$08,$09,$09,$08,$08,$08,$08,$09,$09,$0A,$0A
    db $00,$00,$09,$09,$00,$0A,$08,$0A,$00,$1B,$00,$0A,$08,$0A,$00,$09
    db $08,$08,$0A,$08,$08,$08,$08,$08,$08,$09,$04,$80,$83,$83,$80,$80
    db $80,$80,$83,$83,$03,$03,$00,$00,$83,$83,$00,$03,$80,$03,$00,$1B
    db $00,$03,$80,$03,$00,$83,$80,$80,$03,$80,$80,$80,$80,$80,$80

L_5A10:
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
    JR Z,L_5A2D                                      ; $5A28
    LD BC,$2CD                                       ; $5A2A

L_5A2D:
    ADD HL,BC                                        ; $5A2D
    LD DE,$59C4                                      ; $5A2E
    BIT $6,A                                         ; $5A31
    JR Z,L_5A38                                      ; $5A33
    LD DE,$59EA                                      ; $5A35

L_5A38:
    CALL IMPRIME_CARACTERES                          ; $5A38
    RET                                              ; $5A3B

L_5A3C:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5A3C
    LD BC,$7                                         ; $5A3F
    ADD HL,BC                                        ; $5A42
    LD A,(HL)                                        ; $5A43
    BIT $3,A                                         ; $5A44
    ; Caderno, pág. 57 (PDF 061). Continuação da rotina da carapeba.
    RET Z                                            ; $5A46
    DEC HL                                           ; $5A47
    DEC HL                                           ; $5A48
    DEC HL                                           ; $5A49
    DEC HL                                           ; $5A4A
    LD A,(HL)                                        ; $5A4B
    LD HL,(D_FILE)                                   ; $5A4C
    LD BC,$211                                       ; $5A4F
    BIT $5,A                                         ; $5A52
    JR Z,L_5A59                                      ; $5A54
    LD BC,$253                                       ; $5A56

L_5A59:
    ADD HL,BC                                        ; $5A59
    LD D,$4                                          ; $5A5A
    CALL L_5A60                                      ; $5A5C
    RET                                              ; $5A5F

L_5A60:
    LD B,$1F                                         ; $5A60
    LD A,(HL)                                        ; $5A62

L_5A63:
    INC HL                                           ; $5A63
    LD C,(HL)                                        ; $5A64
    DEC HL                                           ; $5A65
    LD (HL),C                                        ; $5A66
    INC HL                                           ; $5A67
    DJNZ L_5A63                                      ; $5A68
    LD (HL),A                                        ; $5A6A
    DEC D                                            ; $5A6B
    RET Z                                            ; $5A6C
    INC HL                                           ; $5A6D
    INC HL                                           ; $5A6E
    JR L_5A60                                        ; $5A6F

L_5A71:
    ; Caderno, pág. 58 (PDF 062). Rotação para a direita, com largura de 31 posições.
    LD BC,$1F                                        ; $5A71
    ADD HL,BC                                        ; $5A74
    LD B,$1F                                         ; $5A75
    LD A,(HL)                                        ; $5A77

L_5A78:
    DEC HL                                           ; $5A78
    LD C,(HL)                                        ; $5A79
    INC HL                                           ; $5A7A
    LD (HL),C                                        ; $5A7B
    DEC HL                                           ; $5A7C
    DJNZ L_5A78                                      ; $5A7D
    LD (HL),A                                        ; $5A7F
    DEC D                                            ; $5A80
    RET Z                                            ; $5A81
    LD C,$21                                         ; $5A82
    ADD HL,BC                                        ; $5A84
    JR L_5A71                                        ; $5A85

L_5A87:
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
    JR Z,L_5AA0                                      ; $5A9A
    ; Caderno, pág. 59 (PDF 063). Alterna direção da rotação das nuvens e explica os 32 padrões.
    CALL L_5A71                                      ; $5A9C
    RET                                              ; $5A9F

L_5AA0:
    CALL L_5A60                                      ; $5AA0
    RET                                              ; $5AA3

L_5AA4:
    LD HL,(LINHA_DADOS_TELAS)                        ; $5AA4
    INC HL                                           ; $5AA7
    INC HL                                           ; $5AA8
    INC HL                                           ; $5AA9
    INC HL                                           ; $5AAA
    LD A,(HL)                                        ; $5AAB  Byte 5: nuvens, aranhas e casos especiais (págs. 48-A e 55).
    BIT $6,A                                         ; $5AAC
    JR NZ,L_5AB3                                     ; $5AAE
    BIT $7,A                                         ; $5AB0  Sem bits 6 e 7, sai do desenho de nuvens.
    RET Z                                            ; $5AB2

L_5AB3:
    PUSH AF                                          ; $5AB3
    RES $5,A                                         ; $5AB4  Remove cor e modo para obter o índice do padrão nos bits 4–0.
    RES $6,A                                         ; $5AB6
    RES $7,A                                         ; $5AB8
    INC A                                            ; $5ABA
    LD HL,$668B                                      ; $5ABB
    LD DE,$28                                        ; $5ABE  Cada padrão de nuvens ocupa 40 bytes (pág. 60).
    ; Caderno, pág. 60 (PDF 064). Seleção do padrão de nuvens, com passo 40.
    LD C,E                                           ; $5AC1

L_5AC2:
    DEC A                                            ; $5AC2
    JR Z,L_5AC8                                      ; $5AC3
    ADD HL,DE                                        ; $5AC5
    JR L_5AC2                                        ; $5AC6

L_5AC8:
    EX DE,HL                                         ; $5AC8
    LD HL,(DOIS)                                     ; $5AC9
    INC HL                                           ; $5ACC

L_5ACD:
    LD B,$4                                          ; $5ACD

L_5ACF:
    LD A,(DE)                                        ; $5ACF
    RLC A                                            ; $5AD0
    RLC A                                            ; $5AD2
    LD (DE),A                                        ; $5AD4
    AND $F                                           ; $5AD5
    RES $2,A                                         ; $5AD7
    RES $3,A                                         ; $5AD9
    CP $0                                            ; $5ADB
    JR NZ,L_5AE2                                     ; $5ADD
    XOR A                                            ; $5ADF
    JR L_5B0C                                        ; $5AE0

L_5AE2:
    CP $1                                            ; $5AE2
    JR NZ,L_5AF2                                     ; $5AE4
    POP AF                                           ; $5AE6
    PUSH AF                                          ; $5AE7
    BIT $5,A                                         ; $5AE8  Bit 5 limpo: nuvens cinza; ligado: nuvens pretas (págs. 55 e 61).
    LD A,$8                                          ; $5AEA
    JR Z,L_5B0C                                      ; $5AEC
    LD A,$80                                         ; $5AEE
    JR L_5B0C                                        ; $5AF0

L_5AF2:
    CP $2                                            ; $5AF2
    JR NZ,L_5B02                                     ; $5AF4
    POP AF                                           ; $5AF6
    ; Caderno, pág. 61 (PDF 065). Bit 5 escolhe a cor das nuvens.
    PUSH AF                                          ; $5AF7
    BIT $5,A                                         ; $5AF8
    LD A,$A                                          ; $5AFA
    JR Z,L_5B0C                                      ; $5AFC
    LD A,$3                                          ; $5AFE
    JR L_5B0C                                        ; $5B00

L_5B02:
    POP AF                                           ; $5B02
    PUSH AF                                          ; $5B03
    BIT $5,A                                         ; $5B04
    LD A,$9                                          ; $5B06
    JR Z,L_5B0C                                      ; $5B08
    LD A,$83                                         ; $5B0A

L_5B0C:
    LD (HL),A                                        ; $5B0C
    INC HL                                           ; $5B0D
    DJNZ L_5ACF                                      ; $5B0E
    INC DE                                           ; $5B10
    LD A,(HL)                                        ; $5B11
    CP $76                                           ; $5B12
    JR NZ,L_5B17                                     ; $5B14
    INC HL                                           ; $5B16

L_5B17:
    DEC C                                            ; $5B17
    JR NZ,L_5ACD                                     ; $5B18
    POP AF                                           ; $5B1A
    RET                                              ; $5B1B
    ; $5B1C–$5B38: bytes da imagem RAM.
    db $00,$00,$00  ; estado da animação: ponteiro FIRST e contador SECOND
    ; $5B1F | parede piscante, fase 1
    db $03,$02  ; 3 colunas × 2 linhas
    db $80,$08,$80  ; │█▒█│
    db $08,$80,$08  ; │▒█▒│
    ; $5B27 | parede piscante, fase 2
    db $03,$02  ; 3 colunas × 2 linhas
    db $08,$80,$08  ; │▒█▒│
    db $80,$08,$80  ; │█▒█│
    db $C8  ; marcador $C8, fim da sequência visível
    ; $5B30 | parede piscante, fase apagada
    db $03,$02  ; 3 colunas × 2 linhas
    db $00,$00,$00  ; │␠␠␠│
    db $00,$00,$00  ; │␠␠␠│
    db $C9  ; marcador $C9, fim da sequência apagada

    ; Consulta o byte 8 do registro de tela.
PAREDES_PISCANTES:
    LD HL,$5B1F                                      ; $5B39
    LD ($5B1C),HL                                    ; $5B3C
    LD A,$E                                          ; $5B3F
    LD ($5B1E),A                                     ; $5B41
    LD HL,(DOIS)                                     ; $5B44
    JR L_5B4C                                        ; $5B47

L_5B49:
    LD HL,(D_FILE)                                   ; $5B49

L_5B4C:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5B4C
    INC DE                                           ; $5B50
    INC DE                                           ; $5B51
    INC DE                                           ; $5B52
    INC DE                                           ; $5B53
    INC DE                                           ; $5B54
    INC DE                                           ; $5B55
    INC DE                                           ; $5B56
    LD A,(DE)                                        ; $5B57
    BIT $6,A                                         ; $5B58  Byte 8, bit 6: habilita as paredes piscantes (págs. 62 e 152).
    RET Z                                            ; $5B5A
    LD DE,$193                                       ; $5B5B
    LD B,$3                                          ; $5B5E
    BIT $4,A                                         ; $5B60  Bit 4 limpo dá duas paredes; ligado dá três.
    JR NZ,L_5B68                                     ; $5B62
    LD DE,$197                                       ; $5B64
    DEC B                                            ; $5B67

L_5B68:
    ADD HL,DE                                        ; $5B68
    BIT $5,A                                         ; $5B69  Bit 5 limpo coloca as paredes em cima; ligado, embaixo.
    JR Z,L_5B71                                      ; $5B6B
    LD DE,$129                                       ; $5B6D
    ADD HL,DE                                        ; $5B70

L_5B71:
    PUSH BC                                          ; $5B71
    PUSH HL                                          ; $5B72
    ; Caderno, pág. 63 (PDF 067). Desenha caracteres das paredes.
    LD B,$3                                          ; $5B73

L_5B75:
    LD DE,($5B1C)                                    ; $5B75
    CALL IMPRIME_CARACTERES                          ; $5B79
    LD DE,$FFBE                                      ; $5B7C
    ADD HL,DE                                        ; $5B7F
    DJNZ L_5B75                                      ; $5B80
    POP HL                                           ; $5B82
    LD C,$8                                          ; $5B83
    ADD HL,BC                                        ; $5B85
    POP BC                                           ; $5B86
    DJNZ L_5B71                                      ; $5B87
    LD HL,($5B1C)                                    ; $5B89
    LD C,$8                                          ; $5B8C
    ADD HL,BC                                        ; $5B8E
    LD A,(HL)                                        ; $5B8F
    CP $C9                                           ; $5B90
    JR Z,L_5B9E                                      ; $5B92
    CP $C8                                           ; $5B94
    JR NZ,L_5B9B                                     ; $5B96

L_5B98:
    LD HL,$5B1F                                      ; $5B98

L_5B9B:
    LD ($5B1C),HL                                    ; $5B9B

L_5B9E:
    LD A,($5B1E)                                     ; $5B9E
    DEC A                                            ; $5BA1
    LD ($5B1E),A                                     ; $5BA2
    RET NZ                                           ; $5BA5
    LD A,$F                                          ; $5BA6
    LD ($5B1E),A                                     ; $5BA8
    LD A,(HL)                                        ; $5BAB
    CP $C9                                           ; $5BAC
    JR Z,L_5B98                                      ; $5BAE
    LD HL,$5B30                                      ; $5BB0
    JR L_5B9B                                        ; $5BB3
    ; $5BB5–$5BCB: bytes da imagem RAM.
    db $01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0B,$0A,$09,$08
    db $07,$06,$05,$04,$03,$02,$C9

    ; Ponteiro para o movimento das paredes 1, 3 e 5.
FIRST_ESMAGADORAS:
    ; $5BCC–$5BCD: word
    dw $0000

    ; Ponteiro para o movimento das paredes 2 e 4.
SECOND_ESMAGADORAS:
    ; $5BCE–$5BCF: word
    dw $0000

    ; Consulta o byte 5 do registro de tela.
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
    RES $5,A                                         ; $5BDE  Ignora a cor ao comparar os casos 04 e 05 (pág. 64).
    LD B,$2                                          ; $5BE0
    CP $4                                            ; $5BE2  Caso 04: paredes esmagadoras em cima.
    JR Z,L_5BEB                                      ; $5BE4
    CP $5                                            ; $5BE6  Caso 05: paredes esmagadoras embaixo.
    RET NZ                                           ; $5BE8
    LD B,$B                                          ; $5BE9

L_5BEB:
    LD C,$8                                          ; $5BEB
    BIT $5,(HL)                                      ; $5BED  Usa o bit 5 do byte original para escolher a cor, sem alterá-lo.
    JR Z,L_5BF3                                      ; $5BEF
    ; Caderno, pág. 65 (PDF 069). Seleciona o caractere preto e a referência inicial da animação.
    LD C,$80                                         ; $5BF1

L_5BF3:
    LD HL,$5BC0                                      ; $5BF3
    LD (FIRST_ESMAGADORAS),HL                        ; $5BF6
    LD HL,$5BB5                                      ; $5BF9
    LD (SECOND_ESMAGADORAS),HL                       ; $5BFC
    LD HL,(DOIS)                                     ; $5BFF
    PUSH HL                                          ; $5C02

L_5C03:
    LD D,$20                                         ; $5C03

L_5C05:
    INC HL                                           ; $5C05
    LD (HL),C                                        ; $5C06
    DEC D                                            ; $5C07
    JR NZ,L_5C05                                     ; $5C08
    INC HL                                           ; $5C0A
    DJNZ L_5C03                                      ; $5C0B
    POP HL                                           ; $5C0D
    JR L_5C13                                        ; $5C0E

L_5C10:
    LD HL,(D_FILE)                                   ; $5C10

L_5C13:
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
    JR Z,L_5C31                                      ; $5C29
    LD BC,$172                                       ; $5C2B
    CP $5                                            ; $5C2E
    RET NZ                                           ; $5C30

L_5C31:
    ; Caderno, pág. 66 (PDF 070). Continuação das paredes esmagadoras.
    ADD HL,BC                                        ; $5C31
    LD A,(DE)                                        ; $5C32
    LD C,$8                                          ; $5C33
    BIT $5,A                                         ; $5C35
    JR Z,L_5C3B                                      ; $5C37
    LD C,$80                                         ; $5C39

L_5C3B:
    LD DE,(FIRST_ESMAGADORAS)                        ; $5C3B
    LD B,$3                                          ; $5C3F
    PUSH HL                                          ; $5C41
    CALL L_5C5C                                      ; $5C42
    LD (FIRST_ESMAGADORAS),DE                        ; $5C45
    POP HL                                           ; $5C49
    INC HL                                           ; $5C4A
    INC HL                                           ; $5C4B
    INC HL                                           ; $5C4C
    INC HL                                           ; $5C4D
    LD DE,(SECOND_ESMAGADORAS)                       ; $5C4E
    LD B,$2                                          ; $5C52
    CALL L_5C5C                                      ; $5C54
    LD (SECOND_ESMAGADORAS),DE                       ; $5C57
    RET                                              ; $5C5B

L_5C5C:
    PUSH DE                                          ; $5C5C
    PUSH HL                                          ; $5C5D
    LD A,(DE)                                        ; $5C5E

L_5C5F:
    DEC A                                            ; $5C5F
    JR Z,L_5C6A                                      ; $5C60
    PUSH BC                                          ; $5C62
    LD BC,$21                                        ; $5C63
    ADD HL,BC                                        ; $5C66
    POP BC                                           ; $5C67
    JR L_5C5F                                        ; $5C68

L_5C6A:
    LD A,(DE)                                        ; $5C6A
    CP $C                                            ; $5C6B
    LD A,(HL)                                        ; $5C6D
    ; Caderno, pág. 67 (PDF 071). Continuação do desenho das paredes.
    JR Z,L_5C71                                      ; $5C6E
    XOR A                                            ; $5C70

L_5C71:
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
    JR NZ,L_5C71                                     ; $5C7F
    POP HL                                           ; $5C81
    LD DE,$8                                         ; $5C82
    ADD HL,DE                                        ; $5C85
    POP DE                                           ; $5C86
    DJNZ L_5C5C                                      ; $5C87
    INC DE                                           ; $5C89
    LD A,(DE)                                        ; $5C8A
    CP $C9                                           ; $5C8B
    RET NZ                                           ; $5C8D
    LD DE,$5BB5                                      ; $5C8E
    RET                                              ; $5C91
    ; $5C92–$5C93: bytes da imagem RAM.
    db $00,$00

    ; Inicializa os contadores do buraco piscante.
BURACO_PISCANTE:
    ; Caderno, pág. 68 (PDF 072). Inicializa os contadores do buraco piscante.
    LD HL,$803                                       ; $5C94
    LD ($5C92),HL                                    ; $5C97
    LD HL,(DOIS)                                     ; $5C9A
    JR L_5CA2                                        ; $5C9D

L_5C9F:
    LD HL,(D_FILE)                                   ; $5C9F

L_5CA2:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5CA2
    INC DE                                           ; $5CA6
    INC DE                                           ; $5CA7
    INC DE                                           ; $5CA8
    INC DE                                           ; $5CA9
    INC DE                                           ; $5CAA
    INC DE                                           ; $5CAB
    INC DE                                           ; $5CAC
    LD A,(DE)                                        ; $5CAD
    BIT $7,A                                         ; $5CAE  Byte 8, bit 7: habilita o buraco piscante (pág. 152).
    RET Z                                            ; $5CB0
    LD BC,$1B3                                       ; $5CB1
    ADD HL,BC                                        ; $5CB4
    DEC DE                                           ; $5CB5
    LD A,(DE)                                        ; $5CB6
    LD C,$88                                         ; $5CB7
    BIT $7,A                                         ; $5CB9
    JR NZ,L_5CBF                                     ; $5CBB
    LD C,$80                                         ; $5CBD

L_5CBF:
    LD B,$16                                         ; $5CBF
    LD A,($5C93)                                     ; $5CC1
    DEC A                                            ; $5CC4
    JR Z,L_5CCC                                      ; $5CC5
    LD ($5C93),A                                     ; $5CC7
    JR L_5CDF                                        ; $5CCA

L_5CCC:
    LD A,($5C92)                                     ; $5CCC  WAIT 1 regula a fase apagada (pág. 128).
    DEC A                                            ; $5CCF
    JR NZ,L_5CDA                                     ; $5CD0
    LD HL,$703                                       ; $5CD2
    LD ($5C92),HL                                    ; $5CD5
    JR L_5CDF                                        ; $5CD8

L_5CDA:
    LD C,$0                                          ; $5CDA
    ; Caderno, pág. 69 (PDF 073). Atualiza o contador do buraco piscante e escreve o caractere.
    LD ($5C92),A                                     ; $5CDC

L_5CDF:
    LD (HL),C                                        ; $5CDF
    INC HL                                           ; $5CE0
    DJNZ L_5CDF                                      ; $5CE1
    RET                                              ; $5CE3
    ; $5CE4–$5DDF: bytes da imagem RAM.
    ; $5CE4 | caveira, cabeça
    db $18,$09  ; 24 colunas × 9 linhas
    db $00,$00,$00,$03,$03,$03,$03,$03,$03,$80,$00,$00,$00,$05,$05,$05,$05,$07,$80,$80,$80,$80,$07,$00  ; │␠␠␠▀▀▀▀▀▀█␠␠␠▌▌▌▌▛████▛␠│
    db $00,$02,$84,$04,$00,$00,$00,$00,$00,$87,$81,$01,$00,$81,$80,$80,$80,$80,$80,$80,$80,$80,$80,$05  ; │␠▝▜▖␠␠␠␠␠▗▟▘␠▟█████████▌│
    db $02,$82,$00,$00,$2F,$34,$2C,$34,$1B,$00,$00,$81,$00,$00,$80,$80,$80,$80,$AF,$B4,$AC,$B4,$80,$07  ; │▝▙␠␠JOGO.␠␠▟␠␠████⟨inv:J⟩⟨inv:O⟩⟨inv:G⟩⟨inv:O⟩█▛│
    db $85,$00,$26,$34,$00,$2B,$2E,$32,$00,$29,$34,$85,$02,$84,$80,$04,$87,$80,$80,$80,$80,$80,$80,$80  ; │▐␠AO␠FIM␠DO▐▝▜█▖▗███████│
    db $85,$00,$28,$2D,$2A,$2C,$26,$38,$39,$2A,$00,$85,$87,$80,$82,$00,$00,$80,$A9,$B4,$80,$80,$80,$80  ; │▐␠CHEGASTE␠▐▗█▙␠␠█⟨inv:D⟩⟨inv:O⟩████│
    db $85,$00,$35,$26,$37,$26,$27,$2A,$33,$38,$1B,$85,$00,$81,$05,$00,$84,$80,$80,$80,$80,$80,$80,$82  ; │▐␠PARABENS.▐␠▟▌␠▜██████▙│
    db $87,$07,$00,$00,$00,$00,$00,$00,$00,$00,$03,$82,$00,$85,$07,$84,$80,$80,$AB,$AE,$B2,$80,$80,$04  ; │▗▛␠␠␠␠␠␠␠␠▀▙␠▐▛▜██⟨inv:F⟩⟨inv:I⟩⟨inv:M⟩██▖│
    db $00,$87,$83,$83,$83,$83,$83,$83,$83,$83,$04,$00,$00,$00,$81,$80,$80,$80,$80,$80,$80,$80,$82,$00  ; │␠▗▄▄▄▄▄▄▄▄▖␠␠␠▟███████▙␠│
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$87,$81,$80,$80,$80,$80,$83,$00,$00  ; │␠␠␠␠␠␠␠␠␠␠␠␠␠␠␠▗▟████▄␠␠│
    ; $5DBE | detalhe ao lado do personagem
    db $03,$02  ; 3 colunas × 2 linhas
    db $00,$84,$83  ; │␠▜▄│
    db $85,$04,$00  ; │▐▖␠│
    ; $5DC6 | mandíbula, pág. 70
    db $02,$05  ; 2 colunas × 5 linhas
    db $80,$00  ; │█␠│
    db $80,$05  ; │█▌│
    db $80,$07  ; │█▛│
    db $80,$80  ; │██│
    db $80,$80  ; │██│
    ; $5DD2 | dentes inferiores, pág. 70
    db $06,$02  ; 6 colunas × 2 linhas
    db $85,$80,$80,$80,$07,$03  ; │▐███▛▀│
    db $00,$05,$05,$05,$82,$80  ; │␠▌▌▌▙█│

    ; Desenha a tela final quando o byte 5 sinaliza o caso 07.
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
    RES $5,A                                         ; $5DEE  Descarta o bit de cor na comparação pela tela final (pág. 70).
    CP $7                                            ; $5DF0  Byte 5 igual a 07, após a máscara: tela da caveira.
    RET NZ                                           ; $5DF2
    LD HL,(DOIS)                                     ; $5DF3
    LD BC,$109                                       ; $5DF6
    ADD HL,BC                                        ; $5DF9
    LD DE,$5CE4                                      ; $5DFA  Dados da cabeça da caveira.
    CALL IMPRIME_CARACTERES                          ; $5DFD
    LD BC,$22                                        ; $5E00
    ADD HL,BC                                        ; $5E03
    LD (CARA),HL                                     ; $5E04  Reposiciona o personagem na cena final.
    LD C,$13                                         ; $5E07
    ADD HL,BC                                        ; $5E09
    LD (HL),$3                                       ; $5E0A
    INC HL                                           ; $5E0C
    LD (HL),$1                                       ; $5E0D
    ; Caderno, pág. 71 (PDF 075). Posiciona e desenha parte da caveira.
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

L_5E35:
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

L_5E4B:
    PUSH BC                                          ; $5E4B
    ; Caderno, pág. 72 (PDF 076). Chama ondas do lago e espera durante a tela final.
    CALL L_55B8                                      ; $5E4C
    LD A,$A                                          ; $5E4F
    CALL L_6500                                      ; $5E51
    POP BC                                           ; $5E54
    DJNZ L_5E4B                                      ; $5E55
    LD B,$23                                         ; $5E57

L_5E59:
    CALL L_64FE                                      ; $5E59
    DJNZ L_5E59                                      ; $5E5C
    CALL L_450C                                      ; $5E5E
    CALL L_450C                                      ; $5E61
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
    CALL L_59B4                                      ; $5E76
    POP HL                                           ; $5E79
    JP INICIO_JOGO_REAL                              ; $5E7A
    ; $5E7D–$5E7D: bytes da imagem RAM.
    db $00

    ; Consulta o byte 7 e seleciona uma máscara de quatro bytes.
DESENHA_CHAO:
    ; Caderno, pág. 73 (PDF 077). Lê o sétimo byte do registro, relativo ao chão e aos buracos.
    LD HL,(LINHA_DADOS_TELAS)                        ; $5E7E
    INC HL                                           ; $5E81
    INC HL                                           ; $5E82
    INC HL                                           ; $5E83
    INC HL                                           ; $5E84
    INC HL                                           ; $5E85
    INC HL                                           ; $5E86
    LD A,(HL)                                        ; $5E87  Byte 7: máscara de chão e buracos (págs. 73 e 142-A).
    RES $7,A                                         ; $5E88  Retira a cor para extrair o índice da máscara.
    CP $0                                            ; $5E8A
    RET Z                                            ; $5E8C  Índice zero fica a cargo da rotina do buraco que abre e fecha.
    LD BC,formas_chao                                ; $5E8D  Base das 127 máscaras, em 27531 decimal.

L_5E90:
    DEC A                                            ; $5E90
    JR Z,L_5E99                                      ; $5E91
    INC BC                                           ; $5E93  Avança quatro bytes por padrão de chão.
    INC BC                                           ; $5E94
    INC BC                                           ; $5E95
    INC BC                                           ; $5E96
    JR L_5E90                                        ; $5E97

L_5E99:
    LD A,(HL)                                        ; $5E99
    LD HL,(DOIS)                                     ; $5E9A
    LD DE,$1AE                                       ; $5E9D
    ADD HL,DE                                        ; $5EA0
    LD D,$88                                         ; $5EA1
    BIT $7,A                                         ; $5EA3  Volta a usar o byte 7 completo: bit 7 escolhe cinza ou preto.
    JR Z,L_5EA9                                      ; $5EA5
    LD D,$80                                         ; $5EA7

L_5EA9:
    LD E,$2                                          ; $5EA9

L_5EAB:
    PUSH DE                                          ; $5EAB
    PUSH BC                                          ; $5EAC

L_5EAD:
    LD A,(BC)                                        ; $5EAD
    LD E,$8                                          ; $5EAE

L_5EB0:
    BIT $7,A                                         ; $5EB0  Cada bit da máscara decide se o caractere de chão é escrito.
    JR Z,L_5EB5                                      ; $5EB2
    LD (HL),D                                        ; $5EB4

L_5EB5:
    INC HL                                           ; $5EB5
    RLC A                                            ; $5EB6
    DEC E                                            ; $5EB8
    JR NZ,L_5EB0                                     ; $5EB9
    ; Caderno, pág. 74 (PDF 078). Continuação do desenho do chão, com teste de fim de linha.
    INC BC                                           ; $5EBB
    LD A,(HL)                                        ; $5EBC
    CP $76                                           ; $5EBD
    JR NZ,L_5EAD                                     ; $5EBF
    INC HL                                           ; $5EC1
    POP BC                                           ; $5EC2
    POP DE                                           ; $5EC3
    DEC E                                            ; $5EC4
    JR NZ,L_5EAB                                     ; $5EC5
    RET                                              ; $5EC7

L_5EC8:
    LD A,(THREE)                                     ; $5EC8
    CP $0                                            ; $5ECB
    RET NZ                                           ; $5ECD

L_5ECE:
    PUSH HL                                          ; $5ECE

L_5ECF:
    LD A,(HL)                                        ; $5ECF
    INC A                                            ; $5ED0
    CP $A6                                           ; $5ED1
    JR NZ,L_5EDA                                     ; $5ED3
    LD (HL),$9C                                      ; $5ED5
    DEC HL                                           ; $5ED7
    ; Caderno, pág. 75 (PDF 079). Continuação de rotina de pontuação.
    JR L_5ECF                                        ; $5ED8

L_5EDA:
    LD (HL),A                                        ; $5EDA
    POP HL                                           ; $5EDB
    DJNZ L_5ECE                                      ; $5EDC
    RET                                              ; $5EDE

L_5EDF:
    LD A,(THREE)                                     ; $5EDF
    CP $0                                            ; $5EE2
    RET NZ                                           ; $5EE4

L_5EE5:
    PUSH HL                                          ; $5EE5
    LD A,(HL)                                        ; $5EE6

L_5EE7:
    DEC A                                            ; $5EE7
    CP $9B                                           ; $5EE8
    JR NZ,L_5EFD                                     ; $5EEA
    LD (HL),$A5                                      ; $5EEC
    DEC HL                                           ; $5EEE
    LD A,(HL)                                        ; $5EEF
    CP $80                                           ; $5EF0
    JR NZ,L_5EE7                                     ; $5EF2
    LD B,$6                                          ; $5EF4

L_5EF6:
    INC HL                                           ; $5EF6
    LD (HL),$9C                                      ; $5EF7
    DJNZ L_5EF6                                      ; $5EF9
    POP HL                                           ; $5EFB
    RET                                              ; $5EFC

L_5EFD:
    LD (HL),A                                        ; $5EFD
    POP HL                                           ; $5EFE
    DJNZ L_5EE5                                      ; $5EFF
    RET                                              ; $5F01
    ; $5F02–$5F62: bytes da imagem RAM.
    ; $5F02 | aranha, primeira boca
    db $07,$02  ; 7 colunas × 2 linhas
    db $00,$00,$00,$00,$00,$00,$00  ; │␠␠␠␠␠␠␠│
    db $02,$00,$82,$00,$87,$05,$02  ; │▝␠▙␠▗▌▝│
    ; $5F12 | aranha, segunda boca
    db $07,$02  ; 7 colunas × 2 linhas
    db $00,$00,$00,$00,$00,$00,$00  ; │␠␠␠␠␠␠␠│
    db $02,$85,$01,$00,$00,$84,$02  ; │▝▐▘␠␠▜▝│
    ; $5F22 | aranha, corpo
    db $07,$06  ; 7 colunas × 6 linhas
    db $85,$01,$81,$03,$84,$04,$84  ; │▐▘▟▀▜▖▜│
    db $00,$83,$81,$84,$84,$83,$04  ; │␠▄▟▜▜▄▖│
    db $02,$82,$81,$80,$80,$83,$07  ; │▝▙▟██▄▛│
    db $85,$02,$82,$85,$87,$07,$85  ; │▐▝▙▐▗▛▐│
    db $00,$85,$00,$85,$00,$85,$00  ; │␠▐␠▐␠▐␠│
    db $00,$00,$00,$85,$00,$00,$00  ; │␠␠␠▐␠␠␠│
    db $06,$06,$06,$05,$04,$03,$02,$01,$01,$01,$01,$01,$01,$01,$02,$03,$04,$05  ; passos de subida e descida, pág. 53
    db $C9,$00,$00  ; marcador $C9 e dois bytes de reserva

    ; Ponteiro para os caracteres da boca da aranha.
BEM:
    ; $5F63–$5F64: word
    dw $0000

    ; Ponteiro para os dados de movimento da aranha.
BOM:
    ; $5F65–$5F66: word
    dw $0000

    ; Inicializa os dados das aranhas para a segunda página.
ARANHAS_SEGUNDA_PAGINA:
    LD HL,$5F02                                      ; $5F67
    LD (BEM),HL                                      ; $5F6A
    LD HL,$5F4E                                      ; $5F6D
    LD (BOM),HL                                      ; $5F70
    LD HL,(DOIS)                                     ; $5F73
    JR L_5F7B                                        ; $5F76

L_5F78:
    LD HL,(D_FILE)                                   ; $5F78

L_5F7B:
    LD DE,(LINHA_DADOS_TELAS)                        ; $5F7B
    INC DE                                           ; $5F7F
    INC DE                                           ; $5F80
    INC DE                                           ; $5F81
    INC DE                                           ; $5F82
    LD A,(DE)                                        ; $5F83  Lê o byte 5 do registro para testar aranhas (págs. 48-A e 53).
    BIT $7,A                                         ; $5F84  Qualquer bit de modo de nuvens ativo exclui as aranhas.
    RET NZ                                           ; $5F86
    BIT $6,A                                         ; $5F87
    RET NZ                                           ; $5F89
    ; Caderno, pág. 54 (PDF 058). Teste do bit 4 na rotina das aranhas.
    BIT $4,A                                         ; $5F8A  Bits 4–3 codificam de zero a três aranhas.
    JR NZ,L_5F98                                     ; $5F8C
    BIT $3,A                                         ; $5F8E
    RET Z                                            ; $5F90
    LD BC,$10                                        ; $5F91
    ADD HL,BC                                        ; $5F94
    INC B                                            ; $5F95
    JR L_5FAC                                        ; $5F96

L_5F98:
    BIT $3,A                                         ; $5F98
    JR NZ,L_5FA5                                     ; $5F9A
    LD BC,$A                                         ; $5F9C
    ADD HL,BC                                        ; $5F9F
    LD BC,$20D                                       ; $5FA0
    JR L_5FAC                                        ; $5FA3

L_5FA5:
    LD BC,$7                                         ; $5FA5
    ADD HL,BC                                        ; $5FA8
    LD BC,$30A                                       ; $5FA9

L_5FAC:
    PUSH HL                                          ; $5FAC
    PUSH AF                                          ; $5FAD
    LD DE,(BOM)                                      ; $5FAE
    BIT $2,A                                         ; $5FB2  Bit de posição: zero em cima, um embaixo.
    LD A,(DE)                                        ; $5FB4
    JR Z,L_5FB9                                      ; $5FB5
    ADD A,$9                                         ; $5FB7

L_5FB9:
    LD DE,$21                                        ; $5FB9

L_5FBC:
    LD (HL),$85                                      ; $5FBC
    ADD HL,DE                                        ; $5FBE
    DEC A                                            ; $5FBF
    JR NZ,L_5FBC                                     ; $5FC0
    LD E,$81                                         ; $5FC2
    ADD HL,DE                                        ; $5FC4
    LD DE,$5F22                                      ; $5FC5
    CALL IMPRIME_CARACTERES                          ; $5FC8
    LD DE,$42                                        ; $5FCB
    ADD HL,DE                                        ; $5FCE
    LD DE,(BEM)                                      ; $5FCF
    CALL IMPRIME_CARACTERES                          ; $5FD3
    POP AF                                           ; $5FD6
    ; Caderno, pág. 55 (PDF 059). Margem explica cor das nuvens e o uso compartilhado do byte 5 com
    ; as aranhas.
    POP HL                                           ; $5FD7
    PUSH BC                                          ; $5FD8
    LD B,$0                                          ; $5FD9
    ADD HL,BC                                        ; $5FDB
    POP BC                                           ; $5FDC
    RLC A                                            ; $5FDD
    DJNZ L_5FAC                                      ; $5FDF
    INC DE                                           ; $5FE1
    LD A,(DE)                                        ; $5FE2
    DEC DE                                           ; $5FE3
    CP $6                                            ; $5FE4
    JR NZ,L_5FEB                                     ; $5FE6
    LD DE,$5F02                                      ; $5FE8

L_5FEB:
    LD (BEM),DE                                      ; $5FEB
    LD HL,(BOM)                                      ; $5FEF
    INC HL                                           ; $5FF2
    LD A,(HL)                                        ; $5FF3
    CP $C9                                           ; $5FF4
    JR NZ,L_5FFB                                     ; $5FF6
    LD HL,$5F4E                                      ; $5FF8

L_5FFB:
    LD (BOM),HL                                      ; $5FFB
    RET                                              ; $5FFE
    ; CRIATURAS ($5FFF–$6348). Caderno, págs. 89–91.
    ; Os desenhos mostram o quadro de cima para baixo, como aparece na tela.
    ; Cada símbolo mostra dois pixels verticais de um glifo da ROM.
    ; Os DB seguem a ordem original: largura, altura, linhas da base ao topo
    ; (da esquerda para a direita) e um byte de controle da animação.
    ; C9 vem seguido do recuo da sequência. C8 separa os tipos de criatura.

    ; Criatura 01
    ; $5FFF | quadro 01, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$80,$07         ; base
    db $07,$81,$80         ; linha 2, a contar da base
    db $81,$07,$82         ; topo
    db $01                 ; controle da animação

    ; $600B | quadro 02, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$82,$07         ; base
    db $82,$84,$80         ; linha 2, a contar da base
    db $81,$80,$82         ; topo
    db $01                 ; controle da animação

    ; $6017 | quadro 03, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$81,$07         ; base
    db $80,$07,$81         ; linha 2, a contar da base
    db $81,$80,$82         ; topo
    db $01                 ; controle da animação

    ; $6023 | quadro 04, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$80,$07         ; base
    db $80,$82,$84         ; linha 2, a contar da base
    db $81,$84,$82         ; topo
    db $01                 ; controle da animação
    db $C9,$31             ; $602F, fim da sequência e recuo
    db $C8                 ; $6031, fim da criatura 01

    ; Criatura 02
    ; $6032 | quadro 01, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $02,$80,$80,$01     ; base
    db $80,$81,$80,$80     ; linha 2, a contar da base
    db $80,$07,$81,$80     ; linha 3, a contar da base
    db $87,$80,$80,$04     ; topo
    db $01                 ; controle da animação

    ; $6045 | quadro 02, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $02,$80,$80,$01     ; base
    db $80,$82,$84,$80     ; linha 2, a contar da base
    db $80,$84,$80,$80     ; linha 3, a contar da base
    db $87,$80,$80,$04     ; topo
    db $01                 ; controle da animação

    ; $6058 | quadro 03, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $02,$80,$80,$01     ; base
    db $80,$07,$81,$80     ; linha 2, a contar da base
    db $80,$80,$07,$80     ; linha 3, a contar da base
    db $87,$80,$80,$04     ; topo
    db $01                 ; controle da animação

    ; $606B | quadro 04, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $02,$80,$80,$01     ; base
    db $80,$80,$82,$80     ; linha 2, a contar da base
    db $80,$82,$84,$80     ; linha 3, a contar da base
    db $87,$80,$80,$04     ; topo
    db $01                 ; controle da animação
    db $C9,$4D             ; $607E, fim da sequência e recuo
    db $C8                 ; $6080, fim da criatura 02

    ; Criatura 03
    ; $6081 | quadro 01, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $09,$08,$09         ; base
    db $86,$00,$06         ; linha 2, a contar da base
    db $01,$06,$02         ; linha 3, a contar da base
    db $00,$01,$00         ; topo
    db $01                 ; controle da animação

    ; $6090 | quadro 02, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $09,$08,$09         ; base
    db $04,$01,$06         ; linha 2, a contar da base
    db $87,$00,$01         ; linha 3, a contar da base
    db $00,$06,$00         ; topo
    db $01                 ; controle da animação

    ; $609F | quadro 03, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $09,$08,$09         ; base
    db $87,$00,$04         ; linha 2, a contar da base
    db $04,$86,$87         ; linha 3, a contar da base
    db $00,$02,$00         ; topo
    db $01                 ; controle da animação

    ; $60AE | quadro 04, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $09,$08,$09         ; base
    db $87,$01,$04         ; linha 2, a contar da base
    db $06,$00,$06         ; linha 3, a contar da base
    db $00,$86,$00         ; topo
    db $01                 ; controle da animação
    db $C9,$3D             ; $60BD, fim da sequência e recuo
    db $C8                 ; $60BF, fim da criatura 03

    ; Criatura 04 — provável Cobra Pula-Pula, pela forma.
    ; $60C0 | quadro 01, 2 × 4 caracteres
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
    db $02,$04             ; largura, altura
    db $03,$03             ; base
    db $07,$03             ; linha 2, a contar da base
    db $00,$84             ; linha 3, a contar da base
    db $8B,$04             ; topo
    db $19                 ; controle da animação

    ; $60CB | quadro 02, 2 × 4 caracteres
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
    db $02,$04             ; largura, altura
    db $82,$83             ; base
    db $83,$81             ; linha 2, a contar da base
    db $8B,$83             ; linha 3, a contar da base
    db $00,$00             ; topo
    db $03                 ; controle da animação
    db $C9,$17             ; $60D6, fim da sequência e recuo

    ; $60D8 | quadro 03, 2 × 4 caracteres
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
    db $02,$04             ; largura, altura
    db $03,$03             ; base
    db $03,$84             ; linha 2, a contar da base
    db $07,$00             ; linha 3, a contar da base
    db $87,$8B             ; topo
    db $97                 ; controle da animação

    ; $60E3 | quadro 04, 2 × 4 caracteres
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
    db $02,$04             ; largura, altura
    db $83,$81             ; base
    db $82,$83             ; linha 2, a contar da base
    db $83,$8B             ; linha 3, a contar da base
    db $00,$00             ; topo
    db $AD                 ; controle da animação
    db $C9,$17             ; $60EE, fim da sequência e recuo
    db $C8                 ; $60F0, fim da criatura 04

    ; Criatura 05
    ; $60F1 | quadro 01, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $03,$85,$85,$00     ; base
    db $85,$94,$80,$01     ; linha 2, a contar da base
    db $83,$00,$01,$05     ; linha 3, a contar da base
    db $00,$00,$83,$04     ; topo
    db $29                 ; controle da animação

    ; $6104 | quadro 02, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $00,$00,$00,$00     ; base
    db $03,$85,$85,$00     ; linha 2, a contar da base
    db $85,$94,$80,$01     ; linha 3, a contar da base
    db $83,$00,$03,$05     ; topo
    db $03                 ; controle da animação
    db $C9,$27             ; $6117, fim da sequência e recuo

    ; $6119 | quadro 03, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $00,$05,$05,$03     ; base
    db $02,$80,$94,$05     ; linha 2, a contar da base
    db $85,$02,$00,$83     ; linha 3, a contar da base
    db $87,$83,$00,$00     ; topo
    db $A7                 ; controle da animação

    ; $612C | quadro 04, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $00,$00,$00,$00     ; base
    db $00,$05,$05,$03     ; linha 2, a contar da base
    db $02,$80,$94,$05     ; linha 3, a contar da base
    db $85,$03,$00,$83     ; topo
    db $CD                 ; controle da animação
    db $C9,$27             ; $613F, fim da sequência e recuo
    db $C8                 ; $6141, fim da criatura 05

    ; Criatura 06
    ; $6142 | quadro 01, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $82,$82,$07         ; base
    db $00,$00,$95         ; linha 2, a contar da base
    db $07,$07,$82         ; topo
    db $01                 ; controle da animação

    ; $614E | quadro 02, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $82,$00,$81         ; base
    db $82,$00,$81         ; linha 2, a contar da base
    db $81,$95,$82         ; topo
    db $01                 ; controle da animação

    ; $615A | quadro 03, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$81,$81         ; base
    db $95,$00,$00         ; linha 2, a contar da base
    db $81,$84,$84         ; topo
    db $01                 ; controle da animação

    ; $6166 | quadro 04, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$95,$07         ; base
    db $07,$00,$84         ; linha 2, a contar da base
    db $07,$00,$84         ; topo
    db $01                 ; controle da animação
    db $C9,$31             ; $6172, fim da sequência e recuo
    db $C8                 ; $6174, fim da criatura 06

    ; Criatura 07
    ; $6175 | quadro 01, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $00,$81,$00         ; base
    db $00,$85,$00         ; linha 2, a contar da base
    db $87,$81,$07         ; linha 3, a contar da base
    db $00,$8B,$80         ; topo
    db $30                 ; controle da animação

    ; $6184 | quadro 02, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $87,$05,$84         ; base
    db $00,$81,$04         ; linha 2, a contar da base
    db $87,$81,$07         ; linha 3, a contar da base
    db $00,$8B,$80         ; topo
    db $30                 ; controle da animação

    ; $6193 | quadro 03, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $03,$03,$84         ; base
    db $04,$85,$00         ; linha 2, a contar da base
    db $87,$81,$07         ; linha 3, a contar da base
    db $00,$8B,$80         ; topo
    db $03                 ; controle da animação
    db $C9,$2E             ; $61A2, fim da sequência e recuo

    ; $61A4 | quadro 04, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $00,$82,$00         ; base
    db $00,$05,$00         ; linha 2, a contar da base
    db $84,$82,$04         ; linha 3, a contar da base
    db $80,$8B,$00         ; topo
    db $AE                 ; controle da animação

    ; $61B3 | quadro 05, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $07,$85,$04         ; base
    db $87,$82,$00         ; linha 2, a contar da base
    db $84,$82,$04         ; linha 3, a contar da base
    db $80,$8B,$00         ; topo
    db $AE                 ; controle da animação

    ; $61C2 | quadro 06, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $07,$03,$03         ; base
    db $00,$05,$87         ; linha 2, a contar da base
    db $84,$82,$04         ; linha 3, a contar da base
    db $80,$8B,$00         ; topo
    db $DB                 ; controle da animação
    db $C9,$2E             ; $61D1, fim da sequência e recuo
    db $C8                 ; $61D3, fim da criatura 07

    ; Criatura 08
    ; $61D4 | quadro 01, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $03,$03,$01,$00     ; base
    db $04,$04,$83,$80     ; linha 2, a contar da base
    db $01,$01,$84,$9B     ; linha 3, a contar da base
    db $83,$83,$04,$00     ; topo
    db $29                 ; controle da animação

    ; $61E7 | quadro 02, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $03,$03,$03,$00     ; base
    db $86,$86,$86,$80     ; linha 2, a contar da base
    db $83,$83,$81,$9B     ; linha 3, a contar da base
    db $00,$00,$00,$00     ; topo
    db $03                 ; controle da animação
    db $C9,$27             ; $61FA, fim da sequência e recuo

    ; $61FC | quadro 03, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $00,$02,$03,$03     ; base
    db $80,$83,$87,$87     ; linha 2, a contar da base
    db $9B,$07,$02,$02     ; linha 3, a contar da base
    db $00,$87,$83,$83     ; topo
    db $A7                 ; controle da animação

    ; $620F | quadro 04, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $00,$03,$03,$03     ; base
    db $80,$06,$06,$06     ; linha 2, a contar da base
    db $9B,$82,$83,$83     ; linha 3, a contar da base
    db $00,$00,$00,$00     ; topo
    db $CD                 ; controle da animação
    db $C9,$27             ; $6222, fim da sequência e recuo
    db $C8                 ; $6224, fim da criatura 08

    ; Criatura 09
    ; $6225 | quadro 01, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $81,$02,$01         ; base
    db $85,$85,$00         ; linha 2, a contar da base
    db $82,$82,$05         ; linha 3, a contar da base
    db $81,$80,$04         ; topo
    db $01                 ; controle da animação

    ; $6234 | quadro 02, 3 × 4 caracteres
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
    db $03,$04             ; largura, altura
    db $03,$85,$04         ; base
    db $85,$85,$00         ; linha 2, a contar da base
    db $82,$82,$05         ; linha 3, a contar da base
    db $81,$80,$04         ; topo
    db $01                 ; controle da animação
    db $C9,$1F             ; $6243, fim da sequência e recuo
    db $C8                 ; $6245, fim da criatura 09

    ; Criatura 10
    ; $6246 | quadro 01, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $84,$80,$01,$82     ; base
    db $04,$04,$07,$05     ; linha 2, a contar da base
    db $81,$8B,$04,$05     ; linha 3, a contar da base
    db $00,$83,$00,$83     ; topo
    db $29                 ; controle da animação

    ; $6259 | quadro 02, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $84,$80,$01,$03     ; base
    db $01,$01,$07,$05     ; linha 2, a contar da base
    db $81,$8B,$04,$07     ; linha 3, a contar da base
    db $00,$83,$00,$00     ; topo
    db $03                 ; controle da animação
    db $C9,$27             ; $626C, fim da sequência e recuo

    ; $626E | quadro 03, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $81,$02,$80,$07     ; base
    db $85,$84,$87,$87     ; linha 2, a contar da base
    db $85,$87,$8B,$82     ; linha 3, a contar da base
    db $83,$00,$83,$00     ; topo
    db $A7                 ; controle da animação

    ; $6281 | quadro 04, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $03,$02,$80,$07     ; base
    db $85,$84,$02,$02     ; linha 2, a contar da base
    db $84,$87,$8B,$82     ; linha 3, a contar da base
    db $00,$00,$83,$00     ; topo
    db $CD                 ; controle da animação
    db $C9,$27             ; $6294, fim da sequência e recuo
    db $C8                 ; $6296, fim da criatura 10

    ; Criatura 11
    ; $6297 | quadro 01, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$83,$00         ; base
    db $05,$06,$85         ; linha 2, a contar da base
    db $00,$03,$82         ; topo
    db $01                 ; controle da animação

    ; $62A3 | quadro 02, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $00,$83,$07         ; base
    db $05,$86,$85         ; linha 2, a contar da base
    db $81,$03,$00         ; topo
    db $01                 ; controle da animação
    db $C9,$19             ; $62AF, fim da sequência e recuo
    db $C8                 ; $62B1, fim da criatura 11

    ; Criatura 12
    ; $62B2 | quadro 01, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $00,$83,$00         ; base
    db $05,$08,$85         ; linha 2, a contar da base
    db $00,$83,$00         ; topo
    db $01                 ; controle da animação

    ; $62BE | quadro 02, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $00,$83,$00         ; base
    db $85,$08,$85         ; linha 2, a contar da base
    db $00,$03,$00         ; topo
    db $01                 ; controle da animação

    ; $62CA | quadro 03, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $00,$03,$00         ; base
    db $05,$08,$85         ; linha 2, a contar da base
    db $00,$03,$00         ; topo
    db $01                 ; controle da animação

    ; $62D6 | quadro 04, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $00,$83,$00         ; base
    db $05,$08,$05         ; linha 2, a contar da base
    db $00,$03,$00         ; topo
    db $01                 ; controle da animação
    db $C9,$31             ; $62E2, fim da sequência e recuo
    db $C8                 ; $62E4, fim da criatura 12

    ; Criatura 13
    ; $62E5 | quadro 01, 4 × 4 caracteres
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
    db $04,$04             ; largura, altura
    db $02,$03,$07,$03     ; base
    db $00,$80,$80,$05     ; linha 2, a contar da base
    db $00,$85,$80,$00     ; linha 3, a contar da base
    db $00,$00,$05,$00     ; topo
    db $01                 ; controle da animação
    db $C9,$14             ; $62F8, fim da sequência e recuo
    db $C8                 ; $62FA, fim da criatura 13

    ; Criatura 14
    ; $62FB | quadro 01, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$83,$07         ; base
    db $82,$82,$80         ; linha 2, a contar da base
    db $81,$80,$82         ; topo
    db $01                 ; controle da animação

    ; $6307 | quadro 02, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$81,$07         ; base
    db $80,$81,$85         ; linha 2, a contar da base
    db $81,$80,$82         ; topo
    db $01                 ; controle da animação

    ; $6313 | quadro 03, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$80,$07         ; base
    db $80,$84,$84         ; linha 2, a contar da base
    db $81,$03,$82         ; topo
    db $01                 ; controle da animação

    ; $631F | quadro 04, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $84,$80,$07         ; base
    db $05,$07,$80         ; linha 2, a contar da base
    db $81,$07,$82         ; topo
    db $01                 ; controle da animação
    db $C9,$31             ; $632B, fim da sequência e recuo
    db $C8                 ; $632D, fim da criatura 14

    ; Criatura 15
    ; $632E | quadro 01, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $06,$80,$01         ; base
    db $80,$06,$80         ; linha 2, a contar da base
    db $87,$80,$06         ; topo
    db $01                 ; controle da animação

    ; $633A | quadro 02, 3 × 3 caracteres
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
    db $03,$03             ; largura, altura
    db $02,$80,$86         ; base
    db $80,$86,$80         ; linha 2, a contar da base
    db $86,$80,$04         ; topo
    db $01                 ; controle da animação
    db $C9,$19             ; $6346, fim da sequência e recuo
    db $C8                 ; $6348, fim da criatura 15

    ; $6349–$648A: tabela de movimentos das criaturas e bytes seguintes.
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

L_648B:
    LD A,(DE)                                        ; $648B
    CP $FF                                           ; $648C
    RET Z                                            ; $648E
    SUB $32                                          ; $648F
    LD (HL),A                                        ; $6491
    INC HL                                           ; $6492
    INC DE                                           ; $6493
    CALL L_64FE                                      ; $6494
    JR L_648B                                        ; $6497

L_6499:
    ; Caderno, pág. 93 (PDF 097). Anotação de ajuste, carrega D_FILE e altera um byte em 4FA0.
    LD HL,(D_FILE)                                   ; $6499
    LD A,$A                                          ; $649C
    LD ($4FA0),A                                     ; $649E
    RET                                              ; $64A1

L_64A2:
    LD DE,$C                                         ; $64A2
    LD B,$1                                          ; $64A5
    RET                                              ; $64A7
    ; $64A8–$64FD: bytes da imagem RAM.
    db $00,$00  ; bytes anteriores à tabela de tesouros
    ; $64AA | tesouro 1
    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.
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
    db $03,$03  ; 3 colunas × 3 linhas
    db $84,$83,$07  ; │▜▄▛│
    db $05,$0D,$85  ; │▌$▐│
    db $81,$03,$82  ; │▟▀▙│
    db $C9  ; delimitador $C9
    ; $64B6 | tesouro 2
    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.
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
    db $03,$03  ; 3 colunas × 3 linhas
    db $84,$8D,$07  ; │▜⟨inv:$⟩▛│
    db $81,$8D,$82  ; │▟⟨inv:$⟩▙│
    db $03,$80,$03  ; │▀█▀│
    db $C9  ; delimitador $C9
    ; $64C2 | tesouro 3
    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.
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
    db $03,$03  ; 3 colunas × 3 linhas
    db $89,$89,$89  ; │🮑🮑🮑│
    db $8D,$8D,$8D  ; │⟨inv:$⟩⟨inv:$⟩⟨inv:$⟩│
    db $8A,$8A,$8A  ; │🮒🮒🮒│
    db $C9  ; delimitador $C9
    ; $64CE | tesouro 4
    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.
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
    db $03,$03  ; 3 colunas × 3 linhas
    db $02,$8D,$01  ; │▝⟨inv:$⟩▘│
    db $8D,$00,$8D  ; │⟨inv:$⟩␠⟨inv:$⟩│
    db $87,$8D,$04  ; │▗⟨inv:$⟩▖│
    db $C9  ; delimitador $C9
    ; $64DA | tesouro 5
    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.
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
    db $03,$03  ; 3 colunas × 3 linhas
    db $8D,$00,$8D  ; │⟨inv:$⟩␠⟨inv:$⟩│
    db $00,$8D,$00  ; │␠⟨inv:$⟩␠│
    db $8D,$00,$8D  ; │⟨inv:$⟩␠⟨inv:$⟩│
    db $C9  ; delimitador $C9
    ; $64E6 | tesouro 6
    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.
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
    db $03,$03  ; 3 colunas × 3 linhas
    db $8D,$83,$8D  ; │⟨inv:$⟩▄⟨inv:$⟩│
    db $8D,$80,$8D  ; │⟨inv:$⟩█⟨inv:$⟩│
    db $8D,$03,$8D  ; │⟨inv:$⟩▀⟨inv:$⟩│
    db $C9  ; delimitador $C9
    ; $64F2 | tesouro 7
    ; Desenho em ordem de exibição. Os DB do quadro começam pela base.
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
    db $03,$03  ; 3 colunas × 3 linhas
    db $8D,$8D,$8D  ; │⟨inv:$⟩⟨inv:$⟩⟨inv:$⟩│
    db $8D,$8D,$8D  ; │⟨inv:$⟩⟨inv:$⟩⟨inv:$⟩│
    db $81,$8D,$82  ; │▟⟨inv:$⟩▙│
    db $C9  ; delimitador $C9

L_64FE:
    LD A,$F                                          ; $64FE

L_6500:
    PUSH HL                                          ; $6500  Entrada «Tempo 2», chamada na apresentação e no jogo.
    LD HL,$0                                         ; $6501

L_6504:
    CP H                                             ; $6504
    INC HL                                           ; $6505
    JR NZ,L_6504                                     ; $6506
    POP HL                                           ; $6508
    RET                                              ; $6509

L_650A:
    LD DE,$2F8                                       ; $650A
    ADD HL,DE                                        ; $650D
    EX DE,HL                                         ; $650E
    LD HL,(UM)                                       ; $650F
    PUSH HL                                          ; $6512
    LD BC,$2D7                                       ; $6513
    ADD HL,BC                                        ; $6516
    LD B,$20                                         ; $6517

L_6519:
    LD (HL),$8A                                      ; $6519
    INC HL                                           ; $651B
    DJNZ L_6519                                      ; $651C
    LD B,$20                                         ; $651E

L_6520:
    INC HL                                           ; $6520
    LD A,(DE)                                        ; $6521
    LD (HL),A                                        ; $6522
    INC DE                                           ; $6523
    DJNZ L_6520                                      ; $6524
    POP HL                                           ; $6526
    RET                                              ; $6527

L_6528:
    PUSH HL                                          ; $6528
    ADD HL,DE                                        ; $6529
    LD E,$42                                         ; $652A
    LD B,$3                                          ; $652C

L_652E:
    LD A,(HL)                                        ; $652E
    CP $8A                                           ; $652F
    JR Z,L_6537                                      ; $6531
    ADD HL,DE                                        ; $6533
    DJNZ L_652E                                      ; $6534
    CP E                                             ; $6536

L_6537:
    POP HL                                           ; $6537
    RET                                              ; $6538

L_6539:
    LD A,$C8                                         ; $6539
    LD ($4F11),A                                     ; $653B
    LD BC,$62                                        ; $653E
    RET                                              ; $6541

L_6542:
    ; Caderno, pág. 94-A (PDF 099). Duas sequências soltas, em 25922 e 25936, com ajuste de ponteiro
    ; e teste de teclado.
    JR Z,L_6548                                      ; $6542
    DEC C                                            ; $6544
    DEC C                                            ; $6545
    DEC HL                                           ; $6546
    DEC HL                                           ; $6547

L_6548:
    LD A,C                                           ; $6548
    LD (CONTADOR_CORDA),A                            ; $6549
    LD (CORDA),HL                                    ; $654C
    RET                                              ; $654F

L_6550:
    LD A,C                                           ; $6550
    CP $EF                                           ; $6551
    RET NZ                                           ; $6553
    LD A,B                                           ; $6554
    CP $DF                                           ; $6555
    RET                                              ; $6557

L_6558:
    LD A,(HL)                                        ; $6558
    CP C                                             ; $6559
    JP Z,L_5787                                      ; $655A
    PUSH DE                                          ; $655D
    LD DE,$108                                       ; $655E
    ADD HL,DE                                        ; $6561
    POP DE                                           ; $6562
    JP L_57DE                                        ; $6563

L_6566:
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

L_6575:
    LD (BANDEIRA_PULO),A                             ; $6575
    LD A,(PRINT)                                     ; $6578
    CP $0                                            ; $657B
    RET Z                                            ; $657D
    XOR A                                            ; $657E
    LD ($4FA0),A                                     ; $657F
    RET                                              ; $6582
    ; $6583–$6B8A: bytes da imagem RAM.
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

    ; Pág. 142-A. São 127 máscaras de quatro bytes. Elas correspondem aos índices 1–127 do byte 7. O
    ; valor 0 tem uma rotina própria para o buraco que abre e fecha.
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
    ; $6D87–$6D87: bytes da imagem RAM.
    db $00

    ; Págs. 1-A, 48-A, 142, 142-A e 152. Cada linha de DB abaixo é um registro de tela de 10 bytes.
    ; A folha 142 conta 313 telas a partir da 001. A folha 1-A também identifica a 000, que precede
    ; ELDT.
    ; Bytes 1/2/9/10: criatura, posição no nibble alto e tipo no baixo.
    ; Byte 3: movimentos da região superior (nibble alto) e inferior (baixo).
    ; Byte 4: bits 7–5 do lago; bit 4 tesouro coletado; bit 3 posição; bits 2–0 tipo.
    ; Byte 5: nuvens nos bits altos, ou aranhas e casos especiais 04, 05 e 07.
    ; Byte 6: rotação do chão, elevador e quatro paredes comuns.
    ; Byte 7: cor no bit 7; máscara de chão nos bits 6–0.
    ; Byte 8: jacarés, corda, carapeba, paredes piscantes e buraco piscante.
tabela_telas:
    ; $6D88–$79CB: RegistroTela[314]
    db $00,$00,$00,$00,$40,$0A,$06,$00,$75,$00  ; tela 000, $6D88

    ; Base fixa da tela 001. O registro 000 começa em 0x6D88.
    ; Pág. 142. Tela 001 = 28050. As telas 002 e 003 começam em ELDT+10 e ELDT+20. A variável de
    ; dois bytes em 49F8/49F9 guarda o endereço da tela corrente.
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
    ; $79CC–$7A88: bytes da imagem RAM.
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
    ASSERT $ == $7A89  ; posição do terminador da linha REM
    ; >> FIM <<

    db $76
Line1End:

; LINHA 1: SAVE "EM BUSCA DOS TESOUROS" (o último S está em vídeo inverso).
    ; Linha BASIC 1 do snapshot. O texto fica tokenizado em caracteres ZX81.
LineTitle:
    db $00, 1
    dw LineTitleEnd - LineTitleText
LineTitleText:
    db $F8,$0B                    ; token SAVE e aspas iniciais
    db $2A,$32,$00,$27,$3A,$38,$28,$26,$00,$29,$34,$38,$00  ; EM BUSCA DOS
    db $39,$2A,$38,$34,$3A,$37,$34,$B8  ; TESOURO⟨inv:S⟩
    db $0B,$76                    ; aspas finais e NEWLINE
LineTitleEnd:

; LINHA 2: 2 RAND USR 16514
; (Sem aspas, formato numérico nativo)
Line2:
    db $00, 2
    dw Line2End - Line2Text
Line2Text:
    db $F9             ; RAND
    db $D4             ; USR
    
    ; Dígitos do conjunto ZX81 para LIST.
    db $1D,$22,$21,$1D,$20  ; 16514
    
    ; Representação Interna (Hidden Floating Point)
    db $7E             ; Marcador de Número
    db $8F             ; Exp ($80 + 15)
    db $01, $04, $00, $00 ; Mantissa (Calculado: 16514)
    
    db $76             ; Newline
Line2End:

BasicEnd:

; -----------------------------------------------------------
; 4. DISPLAY FILE (Expandido)
; -----------------------------------------------------------
    ; Página de vídeo normal. Um $76 inicial, depois 24 linhas com 32 caracteres e um $76 por linha.
DisplayFile:
    db $76
    DUP 24
        ds 32, $00  ; 32 espaços ZX81
        db $76      ; NEWLINE
    EDUP

; -----------------------------------------------------------
; 5. VARIABLES
; -----------------------------------------------------------
Variables:
    db $80      ; marcador de fim das variáveis BASIC

VariablesEnd:

; Fim
