; Defenda-se — Tadeu Curinga da Silva, Micro Sistemas nº 40, 1985.
; Desmontagem do .p preservado por Kelly Abrantes Murta, conferido com a revista.
; Arquivo .p com cinco chances e a área de trabalho inicial da listagem publicada.
; Montagem: sjasmplus --raw=defenda-se.p defenda-se.asm
; Os comentários finais mantêm endereços e bytes. Nos textos ZX81, ■ é o sentinela $C9.
; O bit 7 inverte os glifos. A prévia distingue os semigráficos e mantém letras e dígitos legíveis.

    ORG $4009

ROM_POSICIONAR_IMPRESSAO EQU $08F5
ROM_IMPRIMIR_TEXTO EQU $0B6B

; Variáveis de sistema do arquivo .p. A área anterior a $4009 é provida pelo ZX81.
    DB $00,$07,$00                                                    ; $4009
D_FILE:
    DB $7A,$4A,$7B,$4A,$93,$4D,$4A,$4E,$94,$4D,$67,$4A,$00,$C0,$94,$4D ; $400C
    DB $94,$4D,$00,$5D,$40,$00                                        ; $401C
DF_SZ:
    DB $02,$0A,$00                                                    ; $4022
LAST_K:
    DB $FF                                                            ; $4025
LAST_K_ALTO:
    DB $FF,$FF,$1F,$68,$4A,$0A,$00,$00,$6C,$D8,$8D,$0C,$02,$00,$E4,$D4 ; $4026
    DB $00,$00,$BC,$21,$18,$40,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4036
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4046
    DB $00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$82,$00,$00,$00 ; $4056
    DB $00,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$82,$96,$91,$90 ; $4066
    DB $00,$00,$00,$00,$00                                            ; $4076
PONTEIRO_ABERTURA:
    DB $90,$4D                                                        ; $407B

; BASIC 1 REM. Cada bloco tem cabeçalho BASIC, token REM ($EA), dados e fim de linha ($76).
    DB $00,$01,$D6,$01,$EA                                            ; $407D
CONTADOR_ABERTURA:
    DB $00                                                            ; $4082

; Desenha o título animado em caracteres semigráficos no D_FILE.
DESENHAR_TITULO:
    LD HL,(D_FILE)                         ; $4083  2A 0C 40
    LD BC,$C5                              ; $4086  01 C5 00
    ADD HL,BC                              ; $4089  09
    LD (PONTEIRO_ABERTURA),HL              ; $408A  22 7B 40
    LD DE,$21                              ; $408D  11 21 00
    CALL LETRA_D                           ; $4090  CD 22 41
    CALL LETRA_E                           ; $4093  CD 3A 41
    CALL ESPERA_CURTA                      ; $4096  CD 0C 41
    CALL LETRA_E                           ; $4099  CD 3A 41
    LD (HL),D                              ; $409C  72
    DEC HL                                 ; $409D  2B
    LD (HL),D                              ; $409E  72
    DEC HL                                 ; $409F  2B
    LD (HL),$5                             ; $40A0  36 05
    CALL ESPERA_CURTA                      ; $40A2  CD 0C 41
    CALL LETRA_E                           ; $40A5  CD 3A 41
    CALL AVANCAR_TITULO                    ; $40A8  CD 18 41
    CALL L_416C                            ; $40AB  CD 6C 41
    LD (HL),$82                            ; $40AE  36 82
    INC HL                                 ; $40B0  23
    CALL L_4102                            ; $40B1  CD 02 41
    LD (HL),$5                             ; $40B4  36 05
    INC HL                                 ; $40B6  23
    LD (HL),$86                            ; $40B7  36 86
    NOP                                    ; $40B9  00
    CALL L_4102                            ; $40BA  CD 02 41
    LD B,$5                                ; $40BD  06 05
    CALL L_4171                            ; $40BF  CD 71 41
    CALL LETRA_D                           ; $40C2  CD 22 41
    CALL AVANCAR_TITULO                    ; $40C5  CD 18 41
    CALL L_417A                            ; $40C8  CD 7A 41
    LD B,$4                                ; $40CB  06 04
    CALL L_4171                            ; $40CD  CD 71 41
    CALL L_417A                            ; $40D0  CD 7A 41
    LD B,$5                                ; $40D3  06 05
    CALL L_4171                            ; $40D5  CD 71 41
    CALL AVANCAR_TITULO                    ; $40D8  CD 18 41
    CALL AVANCAR_TITULO                    ; $40DB  CD 18 41
    CALL L_4153                            ; $40DE  CD 53 41
    LD (HL),$3                             ; $40E1  36 03
    INC HL                                 ; $40E3  23
    LD (HL),$3                             ; $40E4  36 03
    INC HL                                 ; $40E6  23
    LD (HL),$5                             ; $40E7  36 05
    ADD HL,DE                              ; $40E9  19
    CALL L_415E                            ; $40EA  CD 5E 41
    LD (HL),$5                             ; $40ED  36 05
    DEC HL                                 ; $40EF  2B
    LD (HL),$83                            ; $40F0  36 83
    DEC HL                                 ; $40F2  2B
    LD (HL),$83                            ; $40F3  36 83
    NOP                                    ; $40F5  00
    CALL ESPERA_CURTA                      ; $40F6  CD 0C 41
    CALL LETRA_E                           ; $40F9  CD 3A 41
    CALL ESPERA_CURTA                      ; $40FC  CD 0C 41
    JP ANIMAR_TRACO                        ; $40FF  C3 83 41
L_4102:
    INC HL                                 ; $4102  23
    LD (HL),$5                             ; $4103  36 05
    DEC HL                                 ; $4105  2B
    DEC HL                                 ; $4106  2B
    ADD HL,DE                              ; $4107  19
    CALL ESPERA_CURTA                      ; $4108  CD 0C 41
    RET                                    ; $410B  C9

; Espera com contador. O operando em $4111 (16657) contém a velocidade original, 15.
ESPERA_CURTA:
    PUSH HL                                ; $410C  E5
    LD HL,$0                               ; $410D  21 00 00
    LD A,$F                                ; $4110  3E 0F
L_4112:
    CP H                                   ; $4112  BC
    INC HL                                 ; $4113  23
    JR NZ,L_4112                           ; $4114  20 FC
    POP HL                                 ; $4116  E1
    RET                                    ; $4117  C9
AVANCAR_TITULO:
    LD HL,(PONTEIRO_ABERTURA)              ; $4118  2A 7B 40
    INC HL                                 ; $411B  23
    INC HL                                 ; $411C  23
    INC HL                                 ; $411D  23
    LD (PONTEIRO_ABERTURA),HL              ; $411E  22 7B 40
    RET                                    ; $4121  C9
LETRA_D:
    CALL AVANCAR_TITULO                    ; $4122  CD 18 41
    LD (HL),$7                             ; $4125  36 07
    INC HL                                 ; $4127  23
    LD (HL),$86                            ; $4128  36 86
    DEC HL                                 ; $412A  2B
    ADD HL,DE                              ; $412B  19
    LD B,$9                                ; $412C  06 09
    CALL L_416E                            ; $412E  CD 6E 41
    LD (HL),$82                            ; $4131  36 82
    INC HL                                 ; $4133  23
    LD (HL),$6                             ; $4134  36 06
    CALL ESPERA_CURTA                      ; $4136  CD 0C 41
    RET                                    ; $4139  C9
LETRA_E:
    CALL AVANCAR_TITULO                    ; $413A  CD 18 41
    CALL L_4153                            ; $413D  CD 53 41
    LD (HL),$7                             ; $4140  36 07
    INC HL                                 ; $4142  23
    LD (HL),$3                             ; $4143  36 03
    DEC HL                                 ; $4145  2B
    ADD HL,DE                              ; $4146  19
    CALL L_415E                            ; $4147  CD 5E 41
    LD (HL),$82                            ; $414A  36 82
    INC HL                                 ; $414C  23
    LD (HL),$83                            ; $414D  36 83
    INC HL                                 ; $414F  23
    LD (HL),$4                             ; $4150  36 04
    RET                                    ; $4152  C9
L_4153:
    LD (HL),$7                             ; $4153  36 07
    INC HL                                 ; $4155  23
    LD (HL),$3                             ; $4156  36 03
    INC HL                                 ; $4158  23
    LD (HL),$1                             ; $4159  36 01
    DEC HL                                 ; $415B  2B
    DEC HL                                 ; $415C  2B
    ADD HL,DE                              ; $415D  19
L_415E:
    CALL ESPERA_CURTA                      ; $415E  CD 0C 41
    LD B,$4                                ; $4161  06 04
L_4163:
    LD (HL),$5                             ; $4163  36 05
    ADD HL,DE                              ; $4165  19
    CALL ESPERA_CURTA                      ; $4166  CD 0C 41
    DJNZ L_4163                            ; $4169  10 F8
    RET                                    ; $416B  C9
L_416C:
    LD B,$4                                ; $416C  06 04
L_416E:
    CALL ESPERA_CURTA                      ; $416E  CD 0C 41
L_4171:
    LD (HL),$5                             ; $4171  36 05
    INC HL                                 ; $4173  23
    CALL L_4102                            ; $4174  CD 02 41
    DJNZ L_4171                            ; $4177  10 F8
    RET                                    ; $4179  C9
L_417A:
    LD (HL),$7                             ; $417A  36 07
    INC HL                                 ; $417C  23
    LD (HL),$3                             ; $417D  36 03
    CALL L_4102                            ; $417F  CD 02 41
    RET                                    ; $4182  C9

; Desloca os caracteres do título com LDDR até completar o traço animado.
ANIMAR_TRACO:
    LD A,$16                               ; $4183  3E 16
    LD (CONTADOR_ABERTURA),A               ; $4185  32 82 40
    LD HL,(D_FILE)                         ; $4188  2A 0C 40
    LD C,$43                               ; $418B  0E 43
    ADD HL,BC                              ; $418D  09
    LD (HL),$82                            ; $418E  36 82
    INC HL                                 ; $4190  23
    LD (HL),$8A                            ; $4191  36 8A
    INC HL                                 ; $4193  23
    LD (HL),$83                            ; $4194  36 83
    LD C,$35                               ; $4196  0E 35
    ADD HL,BC                              ; $4198  09
    LD (PONTEIRO_ABERTURA),HL              ; $4199  22 7B 40
L_419C:
    CALL ESPERA_CURTA                      ; $419C  CD 0C 41
    LD HL,(D_FILE)                         ; $419F  2A 0C 40
    LD C,$61                               ; $41A2  0E 61
    ADD HL,BC                              ; $41A4  09
    LD C,$1F                               ; $41A5  0E 1F
    PUSH BC                                ; $41A7  C5
    PUSH HL                                ; $41A8  E5
    POP DE                                 ; $41A9  D1
    INC DE                                 ; $41AA  13
    LDDR                                   ; $41AB  ED B8
    INC HL                                 ; $41AD  23
    LD (HL),B                              ; $41AE  70
    POP BC                                 ; $41AF  C1
    LD A,(CONTADOR_ABERTURA)               ; $41B0  3A 82 40
    DEC A                                  ; $41B3  3D
    LD (CONTADOR_ABERTURA),A               ; $41B4  32 82 40
    JR NZ,L_419C                           ; $41B7  20 E3
    LD HL,(PONTEIRO_ABERTURA)              ; $41B9  2A 7B 40
    LD (HL),A                              ; $41BC  77
    INC HL                                 ; $41BD  23
    LD (HL),A                              ; $41BE  77
    LD C,$21                               ; $41BF  0E 21
    ADD HL,BC                              ; $41C1  09
    LD (HL),$3                             ; $41C2  36 03
    DEC HL                                 ; $41C4  2B
    LD (HL),$2                             ; $41C5  36 02
    LD (PONTEIRO_ABERTURA),HL              ; $41C7  22 7B 40
    INC HL                                 ; $41CA  23
    INC HL                                 ; $41CB  23
    INC HL                                 ; $41CC  23
    LD A,(HL)                              ; $41CD  7E
    CP $3                                  ; $41CE  FE 03
    JR Z,L_41D9                            ; $41D0  28 07
    LD A,$1                                ; $41D2  3E 01
    LD (CONTADOR_ABERTURA),A               ; $41D4  32 82 40
    JR L_419C                              ; $41D7  18 C3
L_41D9:
    LD HL,(D_FILE)                         ; $41D9  2A 0C 40
    LD C,$62                               ; $41DC  0E 62
    ADD HL,BC                              ; $41DE  09
    LD (HL),B                              ; $41DF  70
    DEC HL                                 ; $41E0  2B
    LD (HL),B                              ; $41E1  70
    DEC HL                                 ; $41E2  2B
    LD (HL),B                              ; $41E3  70
    CALL ESPERA_CURTA                      ; $41E4  CD 0C 41
    JP ANIMAR_CREDITOS                     ; $41E7  C3 5E 42

; Texto dos créditos desenhado um caractere por vez. $C9 termina a sequência.
CREDITOS:
    DB $83,$8A,$81,$85,$B5,$B7,$B4,$AC,$B7,$A6,$B2,$A6,$A9,$B4,$80,$B5 ; $41EA  |▄⟨8A⟩▟▐PROGRAMADO█P|
    DB $B4,$B7,$00,$00,$97,$97,$97,$80,$B9,$A6,$A9,$AA,$BA,$80,$A8,$BA ; $41FA  |OR␠␠***█TADEU█CU|
    DB $B7,$AE,$B3,$AC,$A6,$80,$A9,$A6,$80,$B8,$AE,$B1,$BB,$A6,$80,$97 ; $420A  |RINGA█DA█SILVA█*|
    DB $97,$97,$C9,$00                                                ; $421A  |**■␠|

; Moldura e texto MICRO SISTEMAS, em caracteres invertidos.
TEXTO_MICRO_SISTEMAS:
    DB $05,$97,$97,$97,$80,$B2,$AE,$A8,$B7,$B4,$80,$B8,$AE,$B8,$B9,$AA ; $421E  |▌***█MICRO█SISTE|
    DB $B2,$A6,$B8,$80,$97,$97,$97,$85                                ; $422E  |MAS█***▐|

; Painel. Os dígitos invertidos de 0 a 9 vão de $9C a $A5. $A1 (5) inicia o contador de naves.
TEXTO_PAINEL:
    DB $B0,$B2,$B8,$80,$9C,$9C,$9C,$9C,$80,$B3,$A6,$BB,$AA,$B8,$80,$A1 ; $4236  |KMS█0000█NAVES█5|
    DB $80,$80,$97,$80,$A9,$AA,$AB,$AA,$B3,$A9,$A6,$96,$B8,$AA,$80,$97 ; $4246  |██*█DEFENDA-SE█*|

; Fim da linha 1, cabeçalho da linha 2 REM e ponteiro de leitura dos créditos.
    DB $76,$00,$02,$D0,$00,$EA                                        ; $4256
PONTEIRO_CREDITOS:
    DB $1C,$42                                                        ; $425C
ANIMAR_CREDITOS:
    LD HL,CREDITOS                         ; $425E  21 EA 41
    LD (PONTEIRO_CREDITOS),HL              ; $4261  22 5C 42
    LD HL,(D_FILE)                         ; $4264  2A 0C 40
    LD BC,$293                             ; $4267  01 93 02
    ADD HL,BC                              ; $426A  09
    LD (PONTEIRO_ABERTURA),HL              ; $426B  22 7B 40
L_426E:
    LD HL,(PONTEIRO_ABERTURA)              ; $426E  2A 7B 40
    LD BC,$21                              ; $4271  01 21 00
    LD (HL),$3                             ; $4274  36 03
    ADD HL,BC                              ; $4276  09
    ADD HL,BC                              ; $4277  09
    LD (HL),$83                            ; $4278  36 83
    AND A                                  ; $427A  A7
    SBC HL,BC                              ; $427B  ED 42
    LD BC,(PONTEIRO_CREDITOS)              ; $427D  ED 4B 5C 42
    LD A,(BC)                              ; $4281  0A
    CP $C9                                 ; $4282  FE C9
    JR Z,L_429C                            ; $4284  28 16
    LD (HL),A                              ; $4286  77
    CALL ESPERA_CURTA                      ; $4287  CD 0C 41
    LD BC,$FFBF                            ; $428A  01 BF FF
    ADD HL,BC                              ; $428D  09
    LD A,$3                                ; $428E  3E 03
    CALL ROLAR_LINHAS                      ; $4290  CD FA 42
    LD HL,(PONTEIRO_CREDITOS)              ; $4293  2A 5C 42
    INC HL                                 ; $4296  23
    LD (PONTEIRO_CREDITOS),HL              ; $4297  22 5C 42
    JR L_426E                              ; $429A  18 D2
L_429C:
    CALL ESPERA_LONGA                      ; $429C  CD 0C 43
    LD HL,(D_FILE)                         ; $429F  2A 0C 40
    LD BC,$26                              ; $42A2  01 26 00
    ADD HL,BC                              ; $42A5  09
    LD (HL),$7                             ; $42A6  36 07
    CALL L_42BD                            ; $42A8  CD BD 42
    INC HL                                 ; $42AB  23
    LD (HL),$84                            ; $42AC  36 84
    LD C,$2B                               ; $42AE  0E 2B
    ADD HL,BC                              ; $42B0  09
    LD (HL),$82                            ; $42B1  36 82
    LD A,$83                               ; $42B3  3E 83
    CALL L_42BF                            ; $42B5  CD BF 42
    INC HL                                 ; $42B8  23
    LD (HL),$81                            ; $42B9  36 81
    JR MOSTRAR_REVISTA                     ; $42BB  18 09
L_42BD:
    LD A,$3                                ; $42BD  3E 03
L_42BF:
    LD B,$16                               ; $42BF  06 16
L_42C1:
    INC HL                                 ; $42C1  23
    LD (HL),A                              ; $42C2  77
    DJNZ L_42C1                            ; $42C3  10 FC
    RET                                    ; $42C5  C9
MOSTRAR_REVISTA:
    LD BC,$204                             ; $42C6  01 04 02
    CALL ROM_POSICIONAR_IMPRESSAO          ; $42C9  CD F5 08
    LD DE,TEXTO_MICRO_SISTEMAS             ; $42CC  11 1E 42
    LD BC,$18                              ; $42CF  01 18 00
    CALL ROM_IMPRIMIR_TEXTO                ; $42D2  CD 6B 0B
    CALL ESPERA_LONGA                      ; $42D5  CD 0C 43

; Apresenta o painel de distância e chances e limpa a área de jogo por rolagem.
MOSTRAR_PAINEL:
    LD HL,(D_FILE)                         ; $42D8  2A 0C 40
    LD BC,$2D6                             ; $42DB  01 D6 02
    ADD HL,BC                              ; $42DE  09
    LD B,$20                               ; $42DF  06 20
L_42E1:
    INC HL                                 ; $42E1  23
    LD (HL),$8A                            ; $42E2  36 8A
    DJNZ L_42E1                            ; $42E4  10 FB
    LD BC,$1700                            ; $42E6  01 00 17
    CALL ROM_POSICIONAR_IMPRESSAO          ; $42E9  CD F5 08
    LD DE,TEXTO_PAINEL                     ; $42EC  11 36 42
    LD BC,$20                              ; $42EF  01 20 00
    CALL ROM_IMPRIMIR_TEXTO                ; $42F2  CD 6B 0B
    CALL ESPERA_LONGA                      ; $42F5  CD 0C 43
    JR LIMPAR_ABERTURA_COM_SCROLL          ; $42F8  18 1C

; Desloca 31 células por linha com LDIR e limpa a célula que sobra. O passo é de 33 bytes com $76.
ROLAR_LINHAS:
    LD BC,$1F                              ; $42FA  01 1F 00
L_42FD:
    INC HL                                 ; $42FD  23
    PUSH HL                                ; $42FE  E5
    POP DE                                 ; $42FF  D1
    INC HL                                 ; $4300  23
    PUSH BC                                ; $4301  C5
    LDIR                                   ; $4302  ED B0
    DEC HL                                 ; $4304  2B
    LD (HL),B                              ; $4305  70
    POP BC                                 ; $4306  C1
    INC HL                                 ; $4307  23
    DEC A                                  ; $4308  3D
    JR NZ,L_42FD                           ; $4309  20 F2
    RET                                    ; $430B  C9
ESPERA_LONGA:
    LD HL,$0                               ; $430C  21 00 00
    LD A,$B4                               ; $430F  3E B4
L_4311:
    CP H                                   ; $4311  BC
    INC HL                                 ; $4312  23
    JR NZ,L_4311                           ; $4313  20 FC
    RET                                    ; $4315  C9
LIMPAR_ABERTURA_COM_SCROLL:
    LD B,$20                               ; $4316  06 20
L_4318:
    PUSH BC                                ; $4318  C5
    LD HL,(D_FILE)                         ; $4319  2A 0C 40
    LD A,$16                               ; $431C  3E 16
    CALL ROLAR_LINHAS                      ; $431E  CD FA 42
    CALL ESPERA_CURTA                      ; $4321  CD 0C 41
    POP BC                                 ; $4324  C1
    DJNZ L_4318                            ; $4325  10 F1
    JP MENU_CONTROLES                      ; $4327  C3 0E 47

; Fim da linha 2 e cabeçalho de BASIC 3 REM.
    DB $76,$00,$03,$E4,$01,$EA                                        ; $432A

; Alturas sucessivas do teto. $C8 sinaliza o tesouro e $C9 encerra o percurso.
PERFIL_TETO:
    DB $02,$02,$02,$02,$02,$01,$01,$01,$01,$01,$01,$02,$06,$08,$0A,$0B ; $4330
    DB $0B,$0B,$0B,$0D,$0E,$0F,$10,$0E,$0B,$0B,$0B,$03,$02,$01,$01,$02 ; $4340
    DB $01,$01,$01,$01,$01,$03,$03,$03,$09,$0B,$0D,$0F,$0F,$11,$12,$01 ; $4350
    DB $02,$05,$04,$02,$01,$04,$05,$08,$06,$05,$01,$07,$07,$07,$08,$07 ; $4360
    DB $05,$09,$09,$0B,$0B,$08,$05,$02,$01,$05,$03,$01,$05,$03,$01,$08 ; $4370
    DB $0A,$0A,$02,$01,$07,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0D,$0C,$0B ; $4380
    DB $09,$07,$05,$03,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01 ; $4390
    DB $11,$01,$02,$03,$04,$05,$04,$03,$02,$01,$01,$01,$01,$01,$01,$01 ; $43A0
    DB $01,$01,$01,$04,$07,$09,$0B,$0D,$0F,$11,$0F,$0F,$0F,$0F,$0F,$11 ; $43B0
    DB $0F,$0F,$0F,$0F,$0F,$11,$0F,$0D,$0B,$09,$07,$05,$03,$02,$02,$02 ; $43C0
    DB $02,$04,$02,$02,$02,$02,$02,$04,$02,$01,$01,$07,$02,$07,$02,$07 ; $43D0
    DB $02,$03,$04,$06,$08,$08,$0A,$0B,$0C,$0D,$01,$0C,$0D,$0C,$0D,$0B ; $43E0
    DB $0D,$0A,$0D,$0E,$09,$0D,$0C,$0C,$01,$06,$01,$06,$01,$06,$01,$06 ; $43F0
    DB $01,$02,$09,$05,$03,$01,$07,$07,$02,$04,$06,$08,$08,$07,$06,$07 ; $4400
    DB $09,$07,$06,$08,$0C,$0B,$0A,$09,$08,$07,$06,$05,$04,$03,$01,$01 ; $4410
    DB $05,$09,$0A,$08,$06,$06,$06,$06,$06,$08,$0A,$0B,$0B,$0D,$0F,$0E ; $4420
    DB $10,$10,$10,$11,$11,$12,$10,$0F,$0E,$0F,$02,$0D,$0C,$0D,$0D,$0F ; $4430
    DB $0E,$0F,$0E,$02,$01,$01,$01,$02,$02,$03,$03,$04,$04,$05,$03,$05 ; $4440
    DB $03,$07,$03,$05,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06 ; $4450
    DB $06,$08,$08,$0A,$0A,$0C,$0C,$0E,$0E,$0C,$0C,$0C,$0C,$0C,$0E,$0E ; $4460
    DB $10,$10,$07,$07,$07,$07,$07,$07,$07,$07,$01,$01,$01,$01,$01,$01 ; $4470
    DB $01,$01,$01,$01,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0E,$0E,$0E,$0F ; $4480
    DB $0F,$10,$10,$12,$12,$10,$0E,$0C,$0A,$08,$06,$05,$05,$02,$01,$03 ; $4490
    DB $09,$08,$07,$06,$05,$05,$06,$05,$05,$05,$05,$03,$01,$04,$05,$08 ; $44A0
    DB $09,$06,$06,$04,$03,$01,$02,$02,$03,$07,$08,$0B,$0E,$0F,$0C,$0B ; $44B0
    DB $0A,$09,$06,$05,$04,$06,$05,$03,$02,$02,$05,$06,$07,$05,$03,$02 ; $44C0
    DB $03,$02,$02,$03,$04,$06,$07,$0A,$05,$04,$03,$02,$01,$02,$01,$02 ; $44D0
    DB $02,$01,$01,$01,$02,$03,$05,$08,$0A,$0B,$0C,$0D,$0E,$11,$12,$02 ; $44E0
    DB $01,$02,$03,$04,$05,$06,$07,$06,$05,$05,$06,$07,$07,$07,$07,$07 ; $44F0
    DB $07,$07,$07,$02,$01,$02,$03,$02,$01,$C8,$02,$03,$02,$01,$02,$03 ; $4500
    DB $02,$C9                                                        ; $4510

; Fim da linha 3 e cabeçalho de BASIC 4 REM. O perfil do piso avança junto com o do teto.
    DB $76,$00,$04,$E2,$01,$EA                                        ; $4512
PERFIL_PISO:
    DB $10,$0E,$0C,$0A,$08,$07,$05,$03,$03,$08,$09,$09,$06,$05,$04,$04 ; $4518
    DB $02,$07,$08,$06,$04,$02,$02,$04,$07,$06,$03,$0A,$0B,$10,$11,$11 ; $4528
    DB $04,$02,$01,$0C,$0D,$0D,$0E,$10,$0A,$06,$03,$04,$04,$02,$01,$12 ; $4538
    DB $11,$0E,$0E,$0F,$0F,$0B,$09,$05,$06,$06,$09,$03,$03,$03,$01,$0B ; $4548
    DB $06,$08,$04,$02,$02,$08,$0D,$11,$10,$0D,$10,$10,$0D,$10,$0F,$05 ; $4558
    DB $01,$01,$10,$12,$02,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03 ; $4568
    DB $04,$09,$0C,$0B,$11,$12,$02,$12,$12,$12,$12,$12,$12,$12,$12,$12 ; $4578
    DB $02,$12,$11,$0E,$0B,$08,$07,$06,$05,$04,$02,$01,$01,$01,$11,$12 ; $4588
    DB $11,$12,$11,$0F,$0B,$0A,$08,$06,$04,$02,$04,$04,$02,$04,$04,$02 ; $4598
    DB $04,$04,$02,$04,$04,$01,$03,$05,$05,$05,$05,$05,$05,$04,$02,$04 ; $45A8
    DB $04,$02,$04,$04,$02,$04,$04,$01,$0F,$11,$12,$03,$10,$02,$0F,$01 ; $45B8
    DB $0E,$0C,$0A,$04,$0B,$05,$03,$03,$03,$03,$11,$02,$01,$03,$01,$05 ; $45C8
    DB $01,$07,$02,$04,$06,$02,$02,$02,$12,$0C,$12,$0B,$12,$0C,$12,$0B ; $45D8
    DB $12,$08,$08,$0D,$07,$07,$02,$0C,$0F,$0B,$07,$03,$03,$05,$07,$05 ; $45E8
    DB $01,$05,$07,$05,$01,$03,$05,$07,$09,$0B,$0D,$03,$0F,$10,$12,$12 ; $45F8
    DB $0A,$02,$02,$04,$05,$03,$01,$03,$05,$04,$02,$03,$05,$03,$02,$05 ; $4608
    DB $01,$03,$02,$02,$02,$01,$03,$04,$03,$01,$0E,$03,$02,$06,$03,$02 ; $4618
    DB $02,$02,$04,$11,$0E,$10,$0F,$0D,$0C,$0A,$07,$07,$06,$01,$09,$03 ; $4628
    DB $09,$01,$09,$03,$01,$02,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03 ; $4638
    DB $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$01,$03,$03,$03,$03 ; $4648
    DB $02,$02,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$12,$12,$12,$12,$01,$0A ; $4658
    DB $0A,$0A,$0A,$0A,$01,$09,$09,$09,$09,$09,$09,$09,$01,$02,$02,$02 ; $4668
    DB $02,$03,$03,$01,$01,$03,$04,$04,$04,$04,$04,$03,$01,$10,$12,$0E ; $4678
    DB $08,$02,$02,$02,$02,$02,$01,$02,$01,$02,$02,$08,$0B,$09,$0B,$08 ; $4688
    DB $06,$07,$05,$07,$04,$05,$08,$08,$0B,$09,$09,$07,$03,$02,$07,$07 ; $4698
    DB $05,$03,$04,$05,$05,$06,$06,$05,$04,$06,$03,$04,$02,$04,$05,$04 ; $46A8
    DB $02,$02,$03,$03,$0D,$0C,$0C,$09,$0D,$0C,$0A,$07,$03,$03,$03,$03 ; $46B8
    DB $02,$02,$01,$03,$04,$05,$05,$03,$02,$02,$07,$04,$05,$02,$01,$11 ; $46C8
    DB $12,$10,$0E,$0C,$0A,$08,$06,$06,$06,$05,$03,$01,$01,$01,$01,$01 ; $46D8
    DB $01,$01,$01,$11,$12,$11,$0F,$0F,$0B,$0F,$0F,$11,$12,$11,$10,$10 ; $46E8

; Fim da linha 4 e cabeçalho de BASIC 5 REM. Os primeiros 16 bytes são área de trabalho.
    DB $76,$00,$05,$F1,$01,$EA                                        ; $46F8
BASE_COLUNA_OBSTACULOS:
    DB $00,$00                                                        ; $46FE
POSICAO_NAVE:
    DB $00,$00                                                        ; $4700

; Conta os deslocamentos até avançar para o próximo par de alturas da tabela.
SUBPASSOS:
    DB $00                                                            ; $4702
POSICAO_DISTANCIA:
    DB $00,$00                                                        ; $4703
PONTEIRO_TETO:
    DB $00,$00                                                        ; $4705
PONTEIRO_PISO:
    DB $00,$00                                                        ; $4707
POSICAO_CHANCES:
    DB $00,$00                                                        ; $4709
FASE_PALETA:
    DB $00                                                            ; $470B
CARACTERE_OBSTACULO:
    DB $00                                                            ; $470C
MODO_ENTRADA:
    DB $00                                                            ; $470D

; Imprime as opções de controle. O código $BF em LAST_K seleciona joystick.
MENU_CONTROLES:
    LD BC,$100                             ; $470E  01 00 01
    CALL ROM_POSICIONAR_IMPRESSAO          ; $4711  CD F5 08
    LD DE,TEXTO_OPCOES                     ; $4714  11 A9 48
    LD BC,$20                              ; $4717  01 20 00
    CALL ROM_IMPRIMIR_TEXTO                ; $471A  CD 6B 0B
L_471D:
    LD A,(LAST_K)                          ; $471D  3A 25 40
    CP $FF                                 ; $4720  FE FF
    JR Z,L_471D                            ; $4722  28 F9
    CP $BF                                 ; $4724  FE BF
    JR Z,L_472E                            ; $4726  28 06
    SUB A                                  ; $4728  97
    LD (MODO_ENTRADA),A                    ; $4729  32 0D 47
    JR INICIAR_PARTIDA                     ; $472C  18 05
L_472E:
    LD A,$FF                               ; $472E  3E FF
    LD (MODO_ENTRADA),A                    ; $4730  32 0D 47

; Inicializa os ponteiros do painel, da nave e dos perfis a partir do D_FILE.
INICIAR_PARTIDA:
    CALL PREPARAR_TELA                     ; $4733  CD 09 49
    LD HL,(D_FILE)                         ; $4736  2A 0C 40
    LD C,$41                               ; $4739  0E 41
    ADD HL,BC                              ; $473B  09
    LD (BASE_COLUNA_OBSTACULOS),HL         ; $473C  22 FE 46
    LD BC,$235                             ; $473F  01 35 02
    ADD HL,BC                              ; $4742  09
    LD (POSICAO_NAVE),HL                   ; $4743  22 00 47
    LD A,B                                 ; $4746  78
    LD (SUBPASSOS),A                       ; $4747  32 02 47
    LD BC,$89                              ; $474A  01 89 00
    ADD HL,BC                              ; $474D  09
    LD (POSICAO_DISTANCIA),HL              ; $474E  22 03 47
    LD C,$8                                ; $4751  0E 08
    ADD HL,BC                              ; $4753  09
    LD (POSICAO_CHANCES),HL                ; $4754  22 09 47
    LD HL,PERFIL_TETO                      ; $4757  21 30 43
    LD (PONTEIRO_TETO),HL                  ; $475A  22 05 47
    LD HL,PERFIL_PISO                      ; $475D  21 18 45
    LD (PONTEIRO_PISO),HL                  ; $4760  22 07 47

; Monta a coluna de obstáculos usando a altura do teto e a do piso.
QUADRO:
    LD HL,(BASE_COLUNA_OBSTACULOS)         ; $4763  2A FE 46
    LD DE,$21                              ; $4766  11 21 00
    LD B,$14                               ; $4769  06 14
    LD A,(CARACTERE_OBSTACULO)             ; $476B  3A 0C 47
L_476E:
    ADD HL,DE                              ; $476E  19
    LD (HL),A                              ; $476F  77
    DJNZ L_476E                            ; $4770  10 FC
    LD HL,(PONTEIRO_TETO)                  ; $4772  2A 05 47
    LD A,(HL)                              ; $4775  7E
    LD HL,(BASE_COLUNA_OBSTACULOS)         ; $4776  2A FE 46
L_4779:
    ADD HL,DE                              ; $4779  19
    DEC A                                  ; $477A  3D
    JR NZ,L_4779                           ; $477B  20 FC
    LD BC,(PONTEIRO_PISO)                  ; $477D  ED 4B 07 47
    LD A,(BC)                              ; $4781  0A
L_4782:
    ADD HL,DE                              ; $4782  19
    LD (HL),D                              ; $4783  72
    DEC A                                  ; $4784  3D
    JR NZ,L_4782                           ; $4785  20 FB

; Incrementa os dígitos de distância no painel com transporte ao atingir $A6.
SOMAR_DISTANCIA:
    LD HL,(POSICAO_DISTANCIA)              ; $4787  2A 03 47
L_478A:
    LD A,(HL)                              ; $478A  7E
    INC A                                  ; $478B  3C
    CP $A6                                 ; $478C  FE A6
    JR NZ,L_4795                           ; $478E  20 05
    LD (HL),$9C                            ; $4790  36 9C
    DEC HL                                 ; $4792  2B
    JR L_478A                              ; $4793  18 F5
L_4795:
    LD (HL),A                              ; $4795  77
    CALL ESPERA_CURTA                      ; $4796  CD 0C 41
    LD HL,(POSICAO_NAVE)                   ; $4799  2A 00 47
    LD (HL),D                              ; $479C  72
    INC HL                                 ; $479D  23
    LD (HL),D                              ; $479E  72
    INC HL                                 ; $479F  23
    LD (HL),D                              ; $47A0  72
    DEC HL                                 ; $47A1  2B
    DEC HL                                 ; $47A2  2B
LER_CONTROLES:
    LD A,(MODO_ENTRADA)                    ; $47A3  3A 0D 47
    CP D                                   ; $47A6  BA
    JR NZ,LER_JOYSTICK                     ; $47A7  20 11

; Lê $F7 para 1 (sobe) e $EF para 0 (desce). DE vale 33, uma linha de vídeo.
LER_TECLADO:
    LD A,(LAST_K)                          ; $47A9  3A 25 40
    CP $F7                                 ; $47AC  FE F7
    JR NZ,L_47B3                           ; $47AE  20 03
    AND A                                  ; $47B0  A7
    SBC HL,DE                              ; $47B1  ED 52
L_47B3:
    CP $EF                                 ; $47B3  FE EF
    JR NZ,L_47B8                           ; $47B5  20 01
    ADD HL,DE                              ; $47B7  19
L_47B8:
    JR L_47C9                              ; $47B8  18 0F

; Lê o outro byte de LAST_K para os sinais de direção do joystick.
LER_JOYSTICK:
    LD A,(LAST_K_ALTO)                     ; $47BA  3A 26 40
    CP $EF                                 ; $47BD  FE EF
    JR NZ,L_47C4                           ; $47BF  20 03
    AND A                                  ; $47C1  A7
    SBC HL,DE                              ; $47C2  ED 52
L_47C4:
    CP $DF                                 ; $47C4  FE DF
    JR NZ,L_47C9                           ; $47C6  20 01
    ADD HL,DE                              ; $47C8  19
L_47C9:
    LD (POSICAO_NAVE),HL                   ; $47C9  22 00 47
ROLAR_PERCURSO:
    LD HL,(D_FILE)                         ; $47CC  2A 0C 40
    LD A,$16                               ; $47CF  3E 16
    CALL ROLAR_LINHAS                      ; $47D1  CD FA 42

; Verifica as três células ocupadas pela nave. Uma célula preenchida chama a colisão.
TESTAR_COLISAO:
    LD HL,(POSICAO_NAVE)                   ; $47D4  2A 00 47
    LD B,$3                                ; $47D7  06 03
L_47D9:
    LD A,(HL)                              ; $47D9  7E
    CP $0                                  ; $47DA  FE 00
    JR NZ,EFEITO_COLISAO                   ; $47DC  20 37
    INC HL                                 ; $47DE  23
    DJNZ L_47D9                            ; $47DF  10 F8
    DEC HL                                 ; $47E1  2B
    LD (HL),$83                            ; $47E2  36 83
    DEC HL                                 ; $47E4  2B
    LD (HL),$8A                            ; $47E5  36 8A
    DEC HL                                 ; $47E7  2B
    LD (HL),$82                            ; $47E8  36 82

; Avança os dois perfis quando termina o contador de subpassos.
    LD A,(SUBPASSOS)                       ; $47EA  3A 02 47
    DEC A                                  ; $47ED  3D
    LD (SUBPASSOS),A                       ; $47EE  32 02 47
    JP NZ,QUADRO                           ; $47F1  C2 63 47
    LD A,$2                                ; $47F4  3E 02
    LD (SUBPASSOS),A                       ; $47F6  32 02 47
    LD HL,(PONTEIRO_PISO)                  ; $47F9  2A 07 47
    INC HL                                 ; $47FC  23
    LD (PONTEIRO_PISO),HL                  ; $47FD  22 07 47
    LD HL,(PONTEIRO_TETO)                  ; $4800  2A 05 47
    INC HL                                 ; $4803  23
    LD A,(HL)                              ; $4804  7E
    CP $C8                                 ; $4805  FE C8
    JP Z,DESENHAR_TESOURO                  ; $4807  CA 34 49
    CP $C9                                 ; $480A  FE C9
    JP Z,BONUS_E_PROXIMO_PERCURSO          ; $480C  CA 8C 49
    LD (PONTEIRO_TETO),HL                  ; $480F  22 05 47
    JP QUADRO                              ; $4812  C3 63 47

; Alterna o desenho da explosão e as células vazias.
EFEITO_COLISAO:
    CALL DESENHAR_EXPLOSAO                 ; $4815  CD 88 48
    CALL ESPERA_CURTA                      ; $4818  CD 0C 41
    CALL ESPERA_CURTA                      ; $481B  CD 0C 41
    LD B,$32                               ; $481E  06 32
L_4820:
    PUSH BC                                ; $4820  C5
    LD (HL),D                              ; $4821  72
    DEC HL                                 ; $4822  2B
    LD (HL),D                              ; $4823  72
    DEC HL                                 ; $4824  2B
    LD (HL),D                              ; $4825  72
    AND A                                  ; $4826  A7
    SBC HL,DE                              ; $4827  ED 52
    LD (HL),D                              ; $4829  72
    INC HL                                 ; $482A  23
    INC HL                                 ; $482B  23
    LD (HL),D                              ; $482C  72
    AND A                                  ; $482D  A7
    SBC HL,DE                              ; $482E  ED 52
    LD (HL),D                              ; $4830  72
    DEC HL                                 ; $4831  2B
    LD (HL),D                              ; $4832  72
    DEC HL                                 ; $4833  2B
    LD (HL),D                              ; $4834  72
    LD B,D                                 ; $4835  42
L_4836:
    DJNZ L_4836                            ; $4836  10 FE
    CALL DESENHAR_EXPLOSAO                 ; $4838  CD 88 48
    LD B,D                                 ; $483B  42
L_483C:
    DJNZ L_483C                            ; $483C  10 FE
    POP BC                                 ; $483E  C1
    DJNZ L_4820                            ; $483F  10 DF
    CALL ESPERA_CURTA                      ; $4841  CD 0C 41
    CALL ESPERA_CURTA                      ; $4844  CD 0C 41

; Diminui o algarismo de chances. Com zero, apresenta a tela de fim.
PERDER_CHANCE:
    LD HL,(POSICAO_CHANCES)                ; $4847  2A 09 47
    LD A,(HL)                              ; $484A  7E
    DEC A                                  ; $484B  3D
    LD (HL),A                              ; $484C  77
    CP $9C                                 ; $484D  FE 9C
    JP Z,FIM_DE_JOGO                       ; $484F  CA 2A 4A

; Recua até 30 posições nos dois perfis, verificando o limite da tabela.
RECUAR_NO_PERCURSO:
    LD B,$1E                               ; $4852  06 1E
L_4854:
    LD HL,(PONTEIRO_TETO)                  ; $4854  2A 05 47
    DEC HL                                 ; $4857  2B
    LD A,(HL)                              ; $4858  7E
    CP $EA                                 ; $4859  FE EA
    JR Z,L_486A                            ; $485B  28 0D
    NOP                                    ; $485D  00
    LD (PONTEIRO_TETO),HL                  ; $485E  22 05 47
    LD HL,(PONTEIRO_PISO)                  ; $4861  2A 07 47
    DEC HL                                 ; $4864  2B
    LD (PONTEIRO_PISO),HL                  ; $4865  22 07 47
    DJNZ L_4854                            ; $4868  10 EA
L_486A:
    LD HL,(D_FILE)                         ; $486A  2A 0C 40
    LD BC,$276                             ; $486D  01 76 02
    ADD HL,BC                              ; $4870  09
    LD (POSICAO_NAVE),HL                   ; $4871  22 00 47
    LD BC,$60                              ; $4874  01 60 00
    ADD HL,BC                              ; $4877  09
    LD B,$20                               ; $4878  06 20
L_487A:
    INC HL                                 ; $487A  23
    LD (HL),$8A                            ; $487B  36 8A
    DJNZ L_487A                            ; $487D  10 FB
    CALL PREPARAR_TELA                     ; $487F  CD 09 49
    CALL ESPERA_CURTA                      ; $4882  CD 0C 41
    JP QUADRO                              ; $4885  C3 63 47
DESENHAR_EXPLOSAO:
    LD HL,(POSICAO_NAVE)                   ; $4888  2A 00 47
    LD DE,$21                              ; $488B  11 21 00
    LD B,$80                               ; $488E  06 80
    LD (HL),B                              ; $4890  70
    INC HL                                 ; $4891  23
    LD (HL),D                              ; $4892  72
    INC HL                                 ; $4893  23
    LD (HL),B                              ; $4894  70
    AND A                                  ; $4895  A7
    SBC HL,DE                              ; $4896  ED 52
    LD (HL),$4                             ; $4898  36 04
    DEC HL                                 ; $489A  2B
    LD (HL),B                              ; $489B  70
    DEC HL                                 ; $489C  2B
    LD (HL),$87                            ; $489D  36 87
    ADD HL,DE                              ; $489F  19
    ADD HL,DE                              ; $48A0  19
    LD (HL),$2                             ; $48A1  36 02
    INC HL                                 ; $48A3  23
    LD (HL),B                              ; $48A4  70
    INC HL                                 ; $48A5  23
    LD (HL),$1                             ; $48A6  36 01
    RET                                    ; $48A8  C9

; Mensagem de seleção original. J/T aparecem entre parênteses.
TEXTO_OPCOES:
    DB $34,$35,$28,$34,$2A,$38,$0E,$00,$10,$2F,$11,$34,$3E,$38,$39,$2E ; $48A9  |OPCOES:␠(J)OYSTI|
    DB $28,$30,$00,$34,$3A,$00,$10,$39,$11,$2A,$28,$31,$26,$29,$34,$0F ; $48B9  |CK␠OU␠(T)ECLADO?|
TEXTO_FIM:
    DB $2B,$2E,$32,$00,$29,$2A,$00,$2F,$34,$2C,$34,$C9                ; $48C9  |FIM␠DE␠JOGO■|
TEXTO_PARABENS:
    DB $35,$26,$37,$26,$27,$2A,$33,$38,$C9                            ; $48D5  |PARABENS■|
TEXTO_BONUS:
    DB $27,$34,$33,$3A,$38,$00,$1D,$1C,$1C,$1C,$00,$30,$32,$38,$C9    ; $48DE  |BONUS␠1000␠KMS■|

; Fim da linha 5 e cabeçalho de BASIC 6 REM.
    DB $76,$00,$06,$64,$01,$EA                                        ; $48ED

; Apaga 22 linhas, preservando o marcador $76 de fim de linha.
APAGAR_AREA_DE_JOGO:
    LD HL,(D_FILE)                         ; $48F3  2A 0C 40
    INC HL                                 ; $48F6  23
    LD B,$16                               ; $48F7  06 16
L_48F9:
    LD C,$21                               ; $48F9  0E 21
L_48FB:
    LD A,(HL)                              ; $48FB  7E
    CP $76                                 ; $48FC  FE 76
    JR Z,L_4902                            ; $48FE  28 02
    LD (HL),$0                             ; $4900  36 00
L_4902:
    INC HL                                 ; $4902  23
    DEC C                                  ; $4903  0D
    JR NZ,L_48FB                           ; $4904  20 F5
    DJNZ L_48F9                            ; $4906  10 F1
    RET                                    ; $4908  C9

; Limpa a área e preenche duas bordas horizontais com o caractere do percurso.
PREPARAR_TELA:
    CALL APAGAR_AREA_DE_JOGO               ; $4909  CD F3 48
    DEC HL                                 ; $490C  2B
    CALL PREENCHER_BORDA                   ; $490D  CD 19 49
    LD BC,$FDAD                            ; $4910  01 AD FD
    ADD HL,BC                              ; $4913  09
    NOP                                    ; $4914  00
    CALL PREENCHER_BORDA                   ; $4915  CD 19 49
    RET                                    ; $4918  C9
PREENCHER_BORDA:
    LD A,(CARACTERE_OBSTACULO)             ; $4919  3A 0C 47
    LD B,$20                               ; $491C  06 20
L_491E:
    DEC HL                                 ; $491E  2B
    LD (HL),A                              ; $491F  77
    DJNZ L_491E                            ; $4920  10 FC
    RET                                    ; $4922  C9

; Entrada chamada por RAND USR 18723. Inicializa DF_SZ, a fase e o caractere de obstáculo.
ENTRADA:
    SUB A                                  ; $4923  97
    LD (DF_SZ),A                           ; $4924  32 22 40
    LD A,$3                                ; $4927  3E 03
    LD (FASE_PALETA),A                     ; $4929  32 0B 47
    LD A,$AD                               ; $492C  3E AD
    LD (CARACTERE_OBSTACULO),A             ; $492E  32 0C 47
    JP DESENHAR_TITULO                     ; $4931  C3 83 40

; Desenha a figura do tesouro após o marcador $C8 do perfil do teto.
DESENHAR_TESOURO:
    INC HL                                 ; $4934  23
    LD (PONTEIRO_TETO),HL                  ; $4935  22 05 47
    LD HL,(D_FILE)                         ; $4938  2A 0C 40
    LD BC,$167                             ; $493B  01 67 01
    ADD HL,BC                              ; $493E  09
    LD (HL),$87                            ; $493F  36 87
    INC HL                                 ; $4941  23
    LD (HL),$7                             ; $4942  36 07
    INC HL                                 ; $4944  23
    LD (HL),$84                            ; $4945  36 84
    INC HL                                 ; $4947  23
    LD (HL),$4                             ; $4948  36 04
    LD BC,$21                              ; $494A  01 21 00
    ADD HL,BC                              ; $494D  09
    LD (HL),$84                            ; $494E  36 84
    DEC HL                                 ; $4950  2B
    LD (HL),$D                             ; $4951  36 0D
    DEC HL                                 ; $4953  2B
    LD (HL),$D                             ; $4954  36 0D
    DEC HL                                 ; $4956  2B
    LD (HL),$7                             ; $4957  36 07
    ADD HL,BC                              ; $4959  09
    LD (HL),$5                             ; $495A  36 05
    INC HL                                 ; $495C  23
    LD (HL),$D                             ; $495D  36 0D
    INC HL                                 ; $495F  23
    LD (HL),$D                             ; $4960  36 0D
    INC HL                                 ; $4962  23
    LD (HL),$85                            ; $4963  36 85
    ADD HL,BC                              ; $4965  09
    LD (HL),$81                            ; $4966  36 81
    DEC HL                                 ; $4968  2B
    LD (HL),$83                            ; $4969  36 83
    DEC HL                                 ; $496B  2B
    LD (HL),$83                            ; $496C  36 83
    DEC HL                                 ; $496E  2B
    LD (HL),$82                            ; $496F  36 82
    LD DE,$C9                              ; $4971  11 C9 00
    ADD HL,DE                              ; $4974  19
    LD A,(CARACTERE_OBSTACULO)             ; $4975  3A 0C 47
    LD (HL),A                              ; $4978  77
    ADD HL,BC                              ; $4979  09
    LD (HL),A                              ; $497A  77
    ADD HL,BC                              ; $497B  09
    LD (HL),A                              ; $497C  77
    LD HL,(D_FILE)                         ; $497D  2A 0C 40
    LD BC,$14A                             ; $4980  01 4A 01
    ADD HL,BC                              ; $4983  09
    LD A,$C                                ; $4984  3E 0C
    CALL ROLAR_LINHAS                      ; $4986  CD FA 42
    JP QUADRO                              ; $4989  C3 63 47

; Mostra PARABENS e BONUS 1000 KMS. Reinicia os perfis e roda a textura dos obstáculos.
BONUS_E_PROXIMO_PERCURSO:
    CALL ESPERA_LONGA                      ; $498C  CD 0C 43
    LD B,$B                                ; $498F  06 0B
L_4991:
    PUSH BC                                ; $4991  C5
    LD HL,(POSICAO_NAVE)                   ; $4992  2A 00 47
    LD BC,$1C                              ; $4995  01 1C 00
    ADD HL,BC                              ; $4998  09
    LD C,$1F                               ; $4999  0E 1F
    PUSH BC                                ; $499B  C5
    PUSH HL                                ; $499C  E5
    POP DE                                 ; $499D  D1
    INC DE                                 ; $499E  13
    LDDR                                   ; $499F  ED B8
    INC HL                                 ; $49A1  23
    LD (HL),B                              ; $49A2  70
    POP BC                                 ; $49A3  C1
    CALL ESPERA_CURTA                      ; $49A4  CD 0C 41
    POP BC                                 ; $49A7  C1
    DJNZ L_4991                            ; $49A8  10 E7
    CALL ESPERA_LONGA                      ; $49AA  CD 0C 43
    LD HL,(D_FILE)                         ; $49AD  2A 0C 40
    LD C,$B2                               ; $49B0  0E B2
    ADD HL,BC                              ; $49B2  09
    LD BC,TEXTO_PARABENS                   ; $49B3  01 D5 48
L_49B6:
    LD A,(BC)                              ; $49B6  0A
    CP $C9                                 ; $49B7  FE C9
    JR Z,L_49C3                            ; $49B9  28 08
    LD (HL),A                              ; $49BB  77
    INC HL                                 ; $49BC  23
    INC BC                                 ; $49BD  03
    CALL ESPERA_CURTA                      ; $49BE  CD 0C 41
    JR L_49B6                              ; $49C1  18 F3
L_49C3:
    PUSH HL                                ; $49C3  E5
    CALL ESPERA_LONGA                      ; $49C4  CD 0C 43
    POP HL                                 ; $49C7  E1
    INC BC                                 ; $49C8  03
    LD DE,$37                              ; $49C9  11 37 00
    ADD HL,DE                              ; $49CC  19
L_49CD:
    LD A,(BC)                              ; $49CD  0A
    CP $C9                                 ; $49CE  FE C9
    JR Z,L_49DA                            ; $49D0  28 08
    LD (HL),A                              ; $49D2  77
    INC HL                                 ; $49D3  23
    INC BC                                 ; $49D4  03
    CALL ESPERA_CURTA                      ; $49D5  CD 0C 41
    JR L_49CD                              ; $49D8  18 F3
L_49DA:
    LD HL,(POSICAO_DISTANCIA)              ; $49DA  2A 03 47
    DEC HL                                 ; $49DD  2B
    DEC HL                                 ; $49DE  2B
    DEC HL                                 ; $49DF  2B
    LD A,(HL)                              ; $49E0  7E
    INC A                                  ; $49E1  3C
    CP $A6                                 ; $49E2  FE A6
    JR NZ,L_49E8                           ; $49E4  20 02
    LD A,$9C                               ; $49E6  3E 9C
L_49E8:
    LD (HL),A                              ; $49E8  77
    LD HL,(POSICAO_CHANCES)                ; $49E9  2A 09 47
    NOP                                    ; $49EC  00
    NOP                                    ; $49ED  00
    LD HL,PERFIL_TETO                      ; $49EE  21 30 43
    LD (PONTEIRO_TETO),HL                  ; $49F1  22 05 47
    LD HL,PERFIL_PISO                      ; $49F4  21 18 45
    LD (PONTEIRO_PISO),HL                  ; $49F7  22 07 47
    LD A,(FASE_PALETA)                     ; $49FA  3A 0B 47
    DEC A                                  ; $49FD  3D
    LD (FASE_PALETA),A                     ; $49FE  32 0B 47
    CP $2                                  ; $4A01  FE 02
    JR NZ,L_4A0C                           ; $4A03  20 07
    LD A,$8                                ; $4A05  3E 08
    LD (CARACTERE_OBSTACULO),A             ; $4A07  32 0C 47
    JR L_4A21                              ; $4A0A  18 15
L_4A0C:
    CP $1                                  ; $4A0C  FE 01
    JR NZ,L_4A17                           ; $4A0E  20 07
    LD A,$80                               ; $4A10  3E 80
    LD (CARACTERE_OBSTACULO),A             ; $4A12  32 0C 47
    JR L_4A21                              ; $4A15  18 0A
L_4A17:
    LD A,$3                                ; $4A17  3E 03
    LD (FASE_PALETA),A                     ; $4A19  32 0B 47
    LD A,$AD                               ; $4A1C  3E AD
    LD (CARACTERE_OBSTACULO),A             ; $4A1E  32 0C 47
L_4A21:
    CALL ESPERA_LONGA                      ; $4A21  CD 0C 43
    CALL PREPARAR_TELA                     ; $4A24  CD 09 49
    JP QUADRO                              ; $4A27  C3 63 47

; Mostra FIM DE JOGO, espera uma tecla e volta ao início da sequência de partida.
FIM_DE_JOGO:
    LD HL,(D_FILE)                         ; $4A2A  2A 0C 40
    LD BC,$155                             ; $4A2D  01 55 01
    ADD HL,BC                              ; $4A30  09
    LD BC,TEXTO_FIM                        ; $4A31  01 C9 48
L_4A34:
    LD A,(BC)                              ; $4A34  0A
    CP $C9                                 ; $4A35  FE C9
    JR Z,L_4A41                            ; $4A37  28 08
    LD (HL),A                              ; $4A39  77
    INC HL                                 ; $4A3A  23
    INC BC                                 ; $4A3B  03
    CALL ESPERA_CURTA                      ; $4A3C  CD 0C 41
    JR L_4A34                              ; $4A3F  18 F3
L_4A41:
    LD A,(LAST_K)                          ; $4A41  3A 25 40
    CP $FF                                 ; $4A44  FE FF
    JR Z,L_4A41                            ; $4A46  28 F9
    LD A,$3                                ; $4A48  3E 03
    LD (FASE_PALETA),A                     ; $4A4A  32 0B 47
    LD A,$AD                               ; $4A4D  3E AD
    LD (CARACTERE_OBSTACULO),A             ; $4A4F  32 0C 47
    JP MOSTRAR_PAINEL                      ; $4A52  C3 D8 42
    DB $76                                                            ; $4A55

; BASIC 10 SAVE "DEFENDA-SE". O snapshot começa na linha 20.
BASIC_LINHA_10:
    DB $00,$0A,$0E,$00,$F8,$0B,$29,$2A,$2B,$2A,$33,$29,$26,$16,$38,$AA ; $4A56
    DB $0B,$76                                                        ; $4A66

; BASIC 20 RAND USR 18723. Número em caracteres ZX81 seguido da representação numérica.
BASIC_LINHA_20:
    DB $00,$14,$0E,$00,$F9,$D4,$1D,$24,$23,$1E,$1F,$7E,$8F,$12,$46,$00 ; $4A68
    DB $00,$76                                                        ; $4A78

; D_FILE expandido. Cada linha termina em $76. Os gráficos iniciais vêm deste arquivo ou são desenhados pelo código.
TELA_INICIAL:
    DB $76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4A7A  |↵␠␠␠␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4A8A
    DB $00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4A9A  |␠↵␠␠␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4AAA
    DB $00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4ABA  |␠␠↵␠␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4ACA
    DB $00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4ADA  |␠␠␠↵␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4AEA
    DB $00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4AFA  |␠␠␠␠↵␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B0A
    DB $00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B1A  |␠␠␠␠␠↵␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B2A
    DB $00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B3A  |␠␠␠␠␠␠↵␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B4A
    DB $00,$00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B5A  |␠␠␠␠␠␠␠↵␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B6A
    DB $00,$00,$00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00 ; $4B7A  |␠␠␠␠␠␠␠␠↵␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4B8A
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00 ; $4B9A  |␠␠␠␠␠␠␠␠␠↵␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4BAA
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00 ; $4BBA  |␠␠␠␠␠␠␠␠␠␠↵␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4BCA
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00 ; $4BDA  |␠␠␠␠␠␠␠␠␠␠␠↵␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4BEA
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76,$00,$00,$00 ; $4BFA  |␠␠␠␠␠␠␠␠␠␠␠␠↵␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4C0A
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76,$00,$00 ; $4C1A  |␠␠␠␠␠␠␠␠␠␠␠␠␠↵␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4C2A
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76,$00 ; $4C3A  |␠␠␠␠␠␠␠␠␠␠␠␠␠␠↵␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4C4A
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$76 ; $4C5A  |␠␠␠␠␠␠␠␠␠␠␠␠␠␠␠↵|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4C6A
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4C7A
    DB $76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4C8A  |↵␠␠␠␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4C9A
    DB $00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4CAA  |␠↵␠␠␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4CBA
    DB $00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4CCA  |␠␠↵␠␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4CDA
    DB $00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4CEA  |␠␠␠↵␠␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4CFA
    DB $00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D0A  |␠␠␠␠↵␠␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D1A
    DB $00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D2A  |␠␠␠␠␠↵␠␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D3A
    DB $00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D4A  |␠␠␠␠␠␠↵␠␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D5A
    DB $00,$00,$00,$00,$00,$00,$00,$76,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D6A  |␠␠␠␠␠␠␠↵␠␠␠␠␠␠␠␠|
    DB $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $4D7A
    DB $00,$00,$00,$00,$00,$00,$00,$00,$76                            ; $4D8A  |␠␠␠␠␠␠␠␠↵|

; Marcador de fim das variáveis BASIC.
VARIAVEIS_BASIC:
    DB $80                                                            ; $4D93
    ASSERT $ == $4D94
