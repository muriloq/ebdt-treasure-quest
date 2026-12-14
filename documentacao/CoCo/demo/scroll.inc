; Área de composição sem deslocamento, entre o programa e o fim de 32 KiB.
SCROLL_RAM    equ $6800
scroll_fase   equ $3C46
scroll_video  equ $3C47
scroll_src    equ $3C49
scroll_a      equ $3C4B
scroll_b      equ $3C4D
scroll_impar  equ $3C4F
scroll_fatias equ $3C50
scroll_linhas equ $3C51
scroll_tecla  equ $3C52

scroll_primeira:
              clr <scroll_fase
              jsr scroll_compor
              jsr fundo
              jsr animar        ; desenhe a carapeba no fundo uma vez
              jsr scroll_aranha
              bra scroll_mostra

scroll_passo:
              jsr scroll_compor
              jsr avanca
              jsr animar_sprites
              tst <pagina
              beq scroll_avanca_x
              jsr peixe
              jsr avanca_aranha
              jsr aranha
scroll_avanca_x:
              lda <scroll_fase
              inca
              anda #31
              sta <scroll_fase

scroll_mostra:
              jsr scroll_copiar
              jsr apresentar
              lda <scroll_tecla
              ifdef TOPOS
              beq scroll_sem_tecla
              bmi scroll_anterior
scroll_proxima:
              inc <pagina
              lda <pagina
              cmpa #18
              bne scroll_pagina_ok
              clr <pagina
              bra scroll_pagina_ok
scroll_anterior:
              tst <pagina
              bne scroll_anterior_decrementa
              lda #17
              sta <pagina
              bra scroll_pagina_ok
scroll_anterior_decrementa:
              dec <pagina
scroll_pagina_ok:
              jmp nova_pagina
scroll_sem_tecla:
              lda <pagina
              bita #$FE
              beq scroll_passo
              jsr scroll_compor
              bra scroll_avanca_x
              else
              beq scroll_passo
              lda <pagina
              eora #1
              sta <pagina
              endc
              jmp nova_pagina

scroll_aranha:
              tst <pagina
              beq scroll_pronto
              jmp aranha
scroll_pronto:
              rts

scroll_compor:
              ldd <buffer
              std <scroll_video
              ldd #SCROLL_RAM
              std <buffer
              rts

scroll_copiar:
              ; Para p colunas à direita, copie o fim da linha (p bytes)
              ; seguido do começo (32-p). Prepare as duas chamadas uma vez.
              lda #32
              suba <scroll_fase
              tfr a,b
              clra
              std <scroll_src
              andb #$FE
              ldu #scroll_tabela
              ldx d,u
              stx <scroll_b
              ldb <scroll_fase
              andb #$FE
              ldx d,u
              stx <scroll_a
              lda <scroll_fase
              anda #1
              sta <scroll_impar

              ldx <scroll_video
              stx <buffer
              ldy #SCROLL_RAM
              lda #6
              sta <scroll_fatias
              clr <scroll_tecla
              lda PIA_COLUMNS
scroll_fatia:
              ; Termine cada fatia no buffer oculto antes de começar a próxima.
              jsr campo
              pshs x              ; o scanner do teclado usa X para seu estado
              jsr scroll_le_tecla
              puls x              ; restaure o destino corrente da cópia
              lda #32
              sta <scroll_linhas
scroll_linha:
              tfr y,d
              addd <scroll_src
              tfr d,u
              jsr [scroll_a]
              tst <scroll_impar
              beq scroll_primeiro_par
              lda ,u+
              sta ,x+
scroll_primeiro_par:
              tfr y,u
              jsr [scroll_b]
              tst <scroll_impar
              beq scroll_segundo_par
              lda ,u+
              sta ,x+
scroll_segundo_par:
              leay 32,y
              dec <scroll_linhas
              bne scroll_linha
              dec <scroll_fatias
              bne scroll_fatia
              rts

scroll_le_tecla:
              ldx #estado_teclas
              ldb #$7F
              jsr ler_controles
              bitb #TECLA_DIREITA+TECLA_ESPACO
              bne scroll_avanca_pagina
              bitb #TECLA_ESQUERDA
              bne scroll_retrocede_pagina
              rts
scroll_avanca_pagina:
              lda #1
              sta <scroll_tecla
              rts
scroll_retrocede_pagina:
              lda #$FF
              sta <scroll_tecla
              rts

scroll_tabela:
              fdb scroll_00,scroll_02,scroll_04,scroll_06
              fdb scroll_08,scroll_10,scroll_12,scroll_14
              fdb scroll_16,scroll_18,scroll_20,scroll_22
              fdb scroll_24,scroll_26,scroll_28,scroll_30,scroll_32
scroll_32:
              ldd ,u++
              std ,x++
scroll_30:
              ldd ,u++
              std ,x++
scroll_28:
              ldd ,u++
              std ,x++
scroll_26:
              ldd ,u++
              std ,x++
scroll_24:
              ldd ,u++
              std ,x++
scroll_22:
              ldd ,u++
              std ,x++
scroll_20:
              ldd ,u++
              std ,x++
scroll_18:
              ldd ,u++
              std ,x++
scroll_16:
              ldd ,u++
              std ,x++
scroll_14:
              ldd ,u++
              std ,x++
scroll_12:
              ldd ,u++
              std ,x++
scroll_10:
              ldd ,u++
              std ,x++
scroll_08:
              ldd ,u++
              std ,x++
scroll_06:
              ldd ,u++
              std ,x++
scroll_04:
              ldd ,u++
              std ,x++
scroll_02:
              ldd ,u++
              std ,x++
scroll_00:
              rts
