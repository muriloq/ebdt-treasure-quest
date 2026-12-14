; Primeiro programa da fita de EBDT2019. Requer o ZX81 com 32 KiB de RAM.
; O BASIC desliga o NMI de vídeo com FAST antes de mover a pilha.

RAMTOP  EQU $4004
ERR_SP  EQU $4002
NOVO_TOPO EQU $A000

    OUTPUT "ebdt2019_carregador_fita.p"
    ORG $4009
    db 0                    ; VERSN
    dw 20                   ; E_PPC: linha selecionada
    dw tela, tela+1         ; D_FILE, DF_CC
    dw variaveis            ; VARS
    dw 0                    ; DEST
    dw fim, fim-1, 0        ; E_LINE, CH_ADD, X_PTR
    dw fim, fim             ; STKBOT, STKEND
    db 0                    ; BERG
    dw $405D                ; MEM: área de trabalho da calculadora
    db 0, 2                 ; SPARE1, DF_SZ
    dw 0, $FFFF             ; S_TOP, LAST_K
    db $FF, 55              ; DB_ST, MARGIN
    dw linha_20, 0          ; NXTLIN: autoexecução na linha 20, OLDPPC
    db 0                    ; FLAGX
    dw 0, $0C8D, 0, $FFFF   ; STRLEN, T_ADDR, SEED, FRAMES
    dw 0                    ; COORDS
    db $BC, $21, $18, $40   ; PR_CC, S_POSN, CDFLAG
    ds $407D - $, 0

    db 0, 10
    dw linha_20 - texto_rem
texto_rem:
    db $EA                  ; REM
mover_pilha:
    ld hl,(RAMTOP)
    ld a,h
    cp high NOVO_TOPO
    ld bc,0
    ret nc                  ; Limite já suficiente, BC = retorno de USR

    or a
    sbc hl,sp               ; Tamanho da pilha ativa, incluindo o retorno
    ld b,h
    ld c,l
    ld hl,(RAMTOP)
    dec hl
    ld de,NOVO_TOPO-1
    lddr                    ; Copia do topo para baixo e admite sobreposição
    inc de
    ex de,hl
    ld sp,hl

    ld hl,NOVO_TOPO
    ld de,(RAMTOP)
    or a
    sbc hl,de               ; Deslocamento da pilha
    ld de,(ERR_SP)
    add hl,de
    ld (ERR_SP),hl
    ld hl,NOVO_TOPO
    ld (RAMTOP),hl
    ret                     ; Retorna ao BASIC na pilha nova, com BC = 0
    db $76

linha_20:
    db 0, 20
    dw 2
    db $E5, $76             ; FAST

    db 0, 30
    dw 14
    db $F9, $D4             ; RAND USR 16514
    db $1D, $22, $21, $1D, $20
    db $7E, $8F, $01, $04, $00, $00
    db $76
    ASSERT mover_pilha == 16514

    db 0, 40
    dw 4
    db $EF, $0B, $0B, $76   ; LOAD "" (o bloco seguinte é EBDT2019)

tela:
    ds 25, $76
variaveis:
    db $80
fim:
