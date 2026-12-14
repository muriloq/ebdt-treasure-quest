; Demonstração SG24 para CoCo 1/2 com pelo menos 32 KiB.
; Entrada via CLOADM/EXEC em $4000. RESET volta ao BASIC.
VIDEO_A       equ $0400
VIDEO_B       equ $2400
VIDEO_SIZE    equ 32*192
WAIT_FIELDS   equ 6             ; o sétimo pulso é o da apresentação
ARANHA_AREA   equ 104*32
PIA_ROWS      equ $FF00
PIA_COLUMNS   equ $FF02
PIA_FIELD     equ $FF03
VDG_MODE      equ $FF22
SAM_PAGE_A    equ $FFCE
SAM_PAGE_B    equ $FFCF

; DP = $3C. As duas páginas de vídeo terminam antes daqui.
pagina        equ $3C00
visivel       equ $3C01
buffer        equ $3C02
tabela        equ $3C04
fim_buffer    equ $3C06
estado        equ $3C08
repeticoes    equ $3C0A
espera        equ $3C0B
espaco        equ $3C0C
fase_peixe    equ $3C0D
fonte_peixe   equ $3C0E
cursores      equ $3C10
passo_aranha  equ $3C40
fim_aranha    equ $3C42
ritmo_lento   equ $3C44
estado_teclas equ $3C60
              ifdef COMPILADA
copia_peixe   equ $3C45
              endc

              org $4000
              setdp $3C
              jmp inicio
              include "../port/teclado.asm"
inicio:
              orcc #$50
              lds #$4000
              lda #$3C
              tfr a,dp
              clr <pagina
              clr <visivel
              clr <espaco
              clr <estado_teclas
              ldd #VIDEO_B
              std <buffer

              lda PIA_FIELD
              anda #$3E
              ora #$06
              sta PIA_FIELD
              lda #$7F
              sta PIA_COLUMNS
              lda PIA_COLUMNS

              ; SAM em V2/V1/V0=110. Base inicial $0400, alinhada a 512.
              sta $FFC0
              sta $FFC3
              sta $FFC5
              sta $FFC6
              sta $FFC9
              sta $FFCA
              sta $FFCC
              sta SAM_PAGE_A
              sta $FFD0
              sta $FFD2
              lda VDG_MODE
              anda #$07
              sta VDG_MODE
              ifdef TOPOS
              jsr sky_install
              endc

nova_pagina:
              ifdef TOPOS
              lda <pagina
              bita #$FE
              beq pagina_sprites
              jmp sky_primeira
pagina_sprites:
              endc
              ldx #pagina_0
              tst <pagina
              beq escolheu
              ldx #pagina_1
escolheu:
              stx <tabela
              clr <fase_peixe
              clr <ritmo_lento
              ldu #aranha_passos
              stu <passo_aranha
              ldy 2,x
              ldx #cursores
inicia_cursor:
              ldd ,y
              bmi primeira
              ldd 2,y
              std ,x++
              leay 7,y
              bra inicia_cursor
primeira:
              ifdef SCROLL_DIRETO
              jsr fundo
              jsr animar
              tst <pagina
              beq scroll_direto_primeira_pronta
              jsr aranha
scroll_direto_primeira_pronta:
              jsr apresentar
              jmp scroll_direto_mostra
              else
              ifdef SCROLL
              jmp scroll_primeira
              else
              jsr fundo
              jsr animar
              tst <pagina
              beq primeira_pronta
              jsr aranha
primeira_pronta:
              jsr apresentar
              jsr fundo
              ifdef COMPILADA
              tst <pagina
              beq proximo_quadro
              jsr animar       ; inicialize os dois buffers, inclusive os lagos
              endc

proximo_quadro:
              tst <pagina
              bne quadro_suave
              jsr avanca
              jsr animar
              lda #WAIT_FIELDS
              bra espera_campos

quadro_suave:
              ifdef COMPILADA
              jsr atualiza_compilados
              jsr apresentar
              clr <espera
              bra verifica_tecla
              else
              ; A aranha avança a cada dois campos. Atualize as outras
              ; criaturas a cada quatro passos e espelhe no outro buffer.
              jsr avanca_aranha
              jsr aranha
              lda <ritmo_lento
              inca
              anda #3
              sta <ritmo_lento
              bne repete_lentos
              jsr avanca
              bra desenha_lentos
repete_lentos:
              cmpa #1
              bne quadro_suave_pronto
desenha_lentos:
              jsr animar
quadro_suave_pronto:
              lda #1
              endc
espera_campos:
              sta <espera
aguarda_quadro:
              jsr campo
verifica_tecla:
              ldx #estado_teclas
              ldb #$7F
              jsr ler_controles
              bitb #TECLA_DIREITA+TECLA_ESPACO
              bne proxima_pagina
              bitb #TECLA_ESQUERDA
              bne pagina_anterior
conta_campo:
              ifdef COMPILADA
              tst <espera
              beq proximo_quadro
              endc
              dec <espera
              bne aguarda_quadro
              jsr apresentar
              bra proximo_quadro
              endc
              endc

proxima_pagina:
              ifdef TOPOS
              inc <pagina
              lda <pagina
              ifdef SCROLL
              cmpa #18
              else
              cmpa #34
              endc
              bne pagina_escolhida
              clr <pagina
              bra pagina_escolhida
              else
              lda <pagina
              eora #1
              sta <pagina
              bra pagina_escolhida
              endc
pagina_anterior:
              ifdef TOPOS
              tst <pagina
              bne pagina_anterior_decrementa
              ifdef SCROLL
              lda #17
              else
              lda #33
              endc
              sta <pagina
              bra pagina_escolhida
pagina_anterior_decrementa:
              dec <pagina
              else
              lda <pagina
              eora #1
              sta <pagina
              endc
pagina_escolhida:
              jmp nova_pagina

campo:
              tst PIA_FIELD
              bpl campo
              lda PIA_COLUMNS
              rts

apresentar:
              ; A aranha e a carapeba podem deixar um pulso pendente enquanto
              ; desenham no buffer oculto. Descarte-o e espere o próximo campo.
              lda PIA_COLUMNS
              jsr campo
              tst <visivel
              bne mostra_a
              sta SAM_PAGE_B
              inc <visivel
              ldd #VIDEO_A
              bra troca_buffer
mostra_a:
              sta SAM_PAGE_A
              clr <visivel
              ldd #VIDEO_B
troca_buffer:
              std <buffer
              rts

fundo:
              ifdef TOPOS
              jsr limpar_buffer
              bra fundo_fixo
limpar_buffer:
              endc
              ldx <buffer
              leau VIDEO_SIZE,x
              stu <fim_buffer
              ldd #$8080
limpa:
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              cmpx <fim_buffer
              bne limpa
              ifdef TOPOS
              rts
fundo_fixo:
              endc

              ldx <tabela
              ldy ,x
fixo:
              ldd ,y
              bmi pronto
              addd <buffer
              tfr d,x
              ldu 2,y
              lda 4,y
              pshs y
              jsr desenho
              puls y
              leay 5,y
              bra fixo
pronto:
              rts

avanca:
              ldx <tabela
              ldy 2,x
              ldx #cursores
avanca_cursor:
              ldd ,y
              bmi avanca_peixe
              ldd ,x
              addd #2
              cmpd 4,y
              bne grava_cursor
              ldd 2,y
grava_cursor:
              std ,x++
              leay 7,y
              bra avanca_cursor
avanca_peixe:
              lda <fase_peixe
              inca
              anda #31
              sta <fase_peixe
              rts

animar:
              ifdef ANIMAR_SEPARADO
              jsr animar_sprites
              tst <pagina
              beq pronto
              jmp peixe
animar_sprites:
              endc
              ldx <tabela
              ldy 2,x
              ldd #cursores
              std <estado
anima_cursor:
              ldd ,y
              bmi anima_fim
              ldx <estado
              ldu ,x++
              stx <estado
              ldu ,u
              ldd ,y
              addd <buffer
              tfr d,x
              ifdef SCROLL_SPRITES
              pshs y
              jsr ,u
              else
              lda 6,y
              pshs y
              jsr desenho
              endc
              puls y
              leay 7,y
              bra anima_cursor
anima_fim:
              ifdef ANIMAR_SEPARADO
              rts
              else
              tst <pagina
              beq pronto
              jmp peixe
              endc

; U aponta para grupos [repetições, bytes da linha], encerrados por zero.
; X aponta para a primeira linha do sprite no buffer oculto.
desenho:
              cmpa #8
              beq grupo8
grupo4:
              lda ,u+
              beq desenhou
              sta <repeticoes
              ldd ,u++
              ldy ,u++
linha4:
              std ,x
              sty 2,x
              leax 32,x
              dec <repeticoes
              bne linha4
              bra grupo4

grupo8:
              lda ,u+
              beq desenhou
              sta <repeticoes
linha8:
              ldd ,u
              std ,x
              ldd 2,u
              std 2,x
              ldd 4,u
              std 4,x
              ldd 6,u
              std 6,x
              leax 32,x
              dec <repeticoes
              bne linha8
              leau 8,u
              bra grupo8
desenhou:
              rts

avanca_aranha:
              ldu <passo_aranha
              leau 3,u
              cmpu #aranha_passos_fim
              bne salva_passo
              ldu #aranha_passos
salva_passo:
              stu <passo_aranha
              rts

aranha:
              ldx <buffer
              leay ARANHA_AREA,x
              sty <fim_aranha
              ldu <passo_aranha
              lda ,u+
              ldu ,u
              sta <repeticoes
              beq aranha_corpo
              ldd #$8080
              ldy #$80C5       ; fio bege na metade direita da coluna central
aranha_fio:
              std ,x
              sty 2,x
              std 4,x
              std 6,x
              leax 32,x
              dec <repeticoes
              bne aranha_fio
aranha_corpo:
              ifdef SPIDER_EXEC
              jsr ,u
              else
              lda #8
              jsr desenho
              endc
              ldd #$8080
              cmpx <fim_aranha
              beq aranha_pronta
aranha_abaixo:
              std ,x
              std 2,x
              std 4,x
              std 6,x
              leax 32,x
              cmpx <fim_aranha
              bne aranha_abaixo
aranha_pronta:
              rts

              ifdef COMPILADA
              include "aranha_compilada.inc"
              endc

; Cada linha de água está duplicada na tabela para que o scroll
; circular inteiro seja uma leitura contígua de 32 bytes.
peixe:
              ldx <buffer
              leax 120*32,x
              ldy #peixe_linhas
              sty <fonte_peixe
              lda #72
              sta <repeticoes
linha_peixe:
              ldy <fonte_peixe
              ldu ,y++
              sty <fonte_peixe
              clra
              ldb <fase_peixe
              leau d,u
              pulu a,b,y
              std ,x
              sty 2,x
              pulu a,b,y
              std 4,x
              sty 6,x
              pulu a,b,y
              std 8,x
              sty 10,x
              pulu a,b,y
              std 12,x
              sty 14,x
              pulu a,b,y
              std 16,x
              sty 18,x
              pulu a,b,y
              std 20,x
              sty 22,x
              pulu a,b,y
              std 24,x
              sty 26,x
              pulu a,b,y
              std 28,x
              sty 30,x
              leax 32,x
              dec <repeticoes
              bne linha_peixe
              rts

              ifdef SCROLL
              include "scroll.inc"
              endc
              ifdef SCROLL_DIRETO
              include "scroll_direto.inc"
              endc
              ifdef TOPOS
              include "topos.inc"
              endc

              include "galeria_dados.inc"
              end inicio
