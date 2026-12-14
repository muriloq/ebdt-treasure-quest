; Cada pagina guarda o fundo do ultimo retangulo de 4 x 32 bytes do Kid.
KID_FUNDO_A    equ FIM_A
KID_FUNDO_B    equ FIM_A+128
KID_CORDA_A    equ FIM_A+256
KID_CORDA_B    equ KID_CORDA_A+240

kid_invalidar_cache:
              ldd #$FFFF
              std kid_cache_a
              std kid_cache_b
              rts

; X = inicio da pagina oculta, U = fim.
kid_renderizar_quadro:
              stx pagina_oculta
              lda kid_mensagem
              cmpa #2
              bne kid_renderizar_jogo
              jmp kid_desenhar_ajuda
kid_renderizar_jogo:
              clr kid_pagina_reutilizada
              pshs u
              ldd sala
              lslb
              rola
              pshs a,b
              lslb
              rola
              lslb
              rola
              addd ,s++
              ldu #registro_previa_zero
              leau d,u
              ifdef KID_AUDIO
              cmpu registro
              beq kid_cenario_mesma_sala
              jsr kid_piso_montar
kid_cenario_mesma_sala:
              endc
              stu registro
              ifdef KID_AUDIO
              ldd sala
              jsr KID_INIMIGOS_PREPARAR
              endc

              ldx #kid_cache_a
              tst pagina_visivel
              bne kid_cache_selecionado
              ldx #kid_cache_b
kid_cache_selecionado:
              stx kid_cache_atual
              ldd 6,x
              std kid_corda_salva
              tst kid_mensagem
              ifdef KID_AUDIO
              beq kid_buscar_cache
              ldd sala
              ora #$80
              cmpd ,x
              bne kid_buscar_cache
              puls u
              jmp kid_mensagem_no_cenario
              else
              bne kid_forcar_cenario
              lda 4,u
              bita #$C0
              bne kid_testar_caveira
              bita #$18
              bne kid_forcar_cenario
kid_testar_caveira:
              anda #$DF
              cmpa #7
              bne kid_buscar_cache
kid_forcar_cenario:
              bra kid_cenario_final
              endc

kid_buscar_cache:
              ldd sala
              cmpd ,x
              beq kid_restaurar_fundo
              std ,x
              puls u
              jsr kid_zerar_corda_salva
              jsr kid_desenhar_cenario
              ifdef KID_AUDIO
              lda <kid_entrada_teste
              cmpa #1
              lbne kid_salvar_fundo
              lda <kid_y
              pshs a
              jsr kid_procurar_borda
              puls a
              bcs kid_limpar_chegada
              sta <kid_y
              lda #31
              suba kid_entrada_x
              sta kid_entrada_x
              jsr kid_procurar_borda
              bcs kid_limpar_chegada
              lda #KID_PISO
              sta <kid_y
              lda #$FF             ; exiba a sala sem o Kid se ambas as bordas falharem
              sta <kid_entrada_teste
              bra kid_salvar_fundo
kid_limpar_chegada:
              clra
              ldx #kid_x
              jsr KID_INIMIGOS_COLISAO
              bcc kid_limpar_tesouro_chegada
              lda #$FF
              sta ,x               ; desative o slot e procure outras sobreposições
              bra kid_limpar_chegada
kid_limpar_tesouro_chegada:
              jsr kid_coletar_tesouro
              clr <kid_entrada_teste
              endc
              bra kid_salvar_fundo

kid_restaurar_fundo:
              inc kid_pagina_reutilizada
              ldu 4,x
              ldx 2,x
              ifdef KID_STACK_SPRITES
              jsr kid_restaurar_4x32
              else
              ldy #32
kid_restaurar_linha:
              ldd ,u++
              std ,x
              ldd ,u++
              std 2,x
              leax 32,x
              leay -1,y
              bne kid_restaurar_linha
              endc
kid_restaurar_objetos:
              jsr kid_restaurar_tesouro
              ifdef KID_AUDIO
              ldx pagina_oculta
              ldy #kid_contar_campo
              jsr KID_INIMIGOS_RESTAURAR
              endc
              jsr kid_restaurar_corda
              puls u
              jsr kid_atualizar_cenario
kid_salvar_fundo:
              ifdef KID_AUDIO
              ldx pagina_oculta
              ldu registro
              ldb kid_subquadro
              tst kid_morte
              beq kid_exibir_carapeba
              clrb
kid_exibir_carapeba:
              lda fase_sala
              jsr KID_CARAPEBA
              ldx pagina_oculta
              ldy #kid_contar_campo
              lda kid_subquadro
              tst kid_morte
              beq kid_exibir_inimigos
              clra
kid_exibir_inimigos:
              jsr KID_INIMIGOS_DESENHAR
              else
              tst kid_mensagem
              bne kid_salvar_objetos
              jsr kid_ler_movimento
              endc
kid_salvar_objetos:
              jsr kid_desenhar_tesouro
              jsr kid_desenhar_pontos
              tst kid_mensagem
              beq kid_salvar_sprite
              ifdef KID_AUDIO
              ldx kid_cache_atual
              lda ,x
              ora #$80
              sta ,x
              endc
              jmp kid_mensagem_no_cenario
kid_salvar_sprite:
              jsr kid_retangulo_sprite
              ldu kid_cache_atual
              stx 2,u
              ldu 4,u
              ifdef KID_STACK_SPRITES
              ; Comece no fim para empilhar as linhas na ordem do cache.
              leau 128,u
              leax 28*32,x
              lda #8
              pshs a
kid_salvar_linhas:
              ldd 96,x
              ldy 98,x
              pshu d,y
              ldd 64,x
              ldy 66,x
              pshu d,y
              ldd 32,x
              ldy 34,x
              pshu d,y
              ldd ,x
              ldy 2,x
              pshu d,y
              leax -128,x
              dec ,s
              bne kid_salvar_linhas
              leas 1,s
              else
              ldy #32
kid_salvar_linha:
              ldd ,x
              std ,u++
              ldd 2,x
              std ,u++
              leax 32,x
              leay -1,y
              bne kid_salvar_linha
              endc
              jmp kid_desenhar

              ifdef KID_AUDIO
              else
kid_cenario_final:
              ldd #$FFFF
              std ,x
              puls u
              jsr kid_zerar_corda_salva
              bsr kid_desenhar_cenario
              bra kid_salvar_fundo
              endc

kid_desenhar_cenario:
              ldx pagina_oculta
              jsr limpar
              jsr kid_contar_campo
              ldx pagina_oculta
              ldu registro
              clr kid_so_ondas
              jsr renderizar_sala
              bra kid_desenhar_rodape

; Cada elemento móvel recompõe apenas a sua região.
kid_atualizar_cenario:
              ifdef KID_AUDIO
              inc kid_apagando_aranha
              jsr aranhas
              clr kid_apagando_aranha
              jsr ceu_atualizar
              endc
              ldy registro
              ifdef KID_AUDIO
              lda 5,y
              bita #$20
              beq kid_atualizar_paineis
              ldx pagina_oculta
              leax 3342,x          ; plataforma e haste, colunas 14–16
              lda #$80
              ldb #3
              ldy #72
              jsr retangulo
              lda #$DF             ; a plataforma inferior cobre a borda do rodapé
              ldy #4
              jsr retangulo
              ldy registro
kid_atualizar_paineis:
              else
              lda 5,y
              bita #$20
              bne kid_recompor_abaixo
              endc
              lda 7,y
              bita #$40
              beq kid_usar_faixas
              jsr kid_apagar_paineis
              ldy registro
kid_usar_faixas:
              bra kid_atualizar_faixas
              ifdef KID_AUDIO
kid_desenhar_rodape:
              jsr mostrar_numero
              jmp elevador
              else
kid_recompor_abaixo:
              ldx pagina_oculta
              leax 1536,x
              jsr limpar
              bsr kid_refazer_elementos
kid_desenhar_rodape:
              jsr mostrar_numero
              jmp elevador
kid_refazer_elementos:
              jsr kid_contar_campo
              clr kid_so_ondas
              jsr kid_preparar_cenario
              jmp renderizar_sala_elementos
              endc

; Em salas leves, apenas a faixa da onda, o piso movel e a corda mudam.
kid_atualizar_faixas:
              ifdef KID_AUDIO
              lda 7,y
              bita #3
              beq kid_atualizar_faixa_piso
              ldx pagina_oculta
              leax 3072,x          ; faixa de 32 linhas das bocas
              lda #$80
              ldy #32
              jsr kid_retangulo_largo
              ldy registro
              else
              ldd sala
              cmpd #17
              bne kid_atualizar_faixa_piso
              ldx pagina_oculta
              leax 3081,x          ; y=96, colunas 9..22, fora da faixa d'agua
              lda #$80
              ldb #14
              ldy #32
              jsr retangulo
              ldy registro
              endc
kid_atualizar_faixa_piso:
              ifdef KID_AUDIO
              lda 5,y
              bita #$C0
              bne kid_apagar_piso
              endc
              lda 6,y
              anda #$7F
              beq kid_apagar_piso
              lda 7,y
              bita #$80
              beq kid_testar_lago
kid_apagar_piso:
              ldx pagina_oculta
              leax 3328,x
              lda #$80
              ldb #32
              ldy #ALTURA_PISO_SUPERIOR
              jsr retangulo
kid_testar_lago:
              ldu registro
              lda 3,u
              bita #$80
              beq kid_atualizar_piso
              ldx pagina_oculta
              leax 3328,x
              bita #$20
              beq kid_apagar_ondas
              leax 768,x
kid_apagar_ondas:
              lda #$80
              ldb #32
              ldy #14
              jsr retangulo
              inc kid_so_ondas
              ifdef KID_AUDIO
              jsr KID_LAGO_INTEIRO ; aranhas e peixes recompõem a água até o rodapé
              beq kid_fazer_ondas
              clr kid_so_ondas
kid_fazer_ondas:
              endc
              jsr lago
              clr kid_so_ondas
kid_atualizar_piso:
              ldu registro
              ifdef KID_AUDIO
              lda 7,u
              bita #$83
              bne kid_refazer_piso
              jsr KID_LAGO_INTEIRO
              bne kid_refazer_piso
              endc
              lda 3,u
              anda #$A0
              cmpa #$80
              beq kid_refazer_piso
              lda 6,u
              anda #$7F
              beq kid_refazer_piso
              ifdef KID_AUDIO
              lda 5,u
              bita #$C0
              else
              lda 7,u
              bita #$80
              endc
              beq kid_muros_afetados
kid_refazer_piso:
              jsr piso
kid_muros_afetados:
              ldu registro
              ifdef KID_AUDIO
              lda 7,u
              bita #3
              bne kid_refazer_muros
              jsr KID_LAGO_INTEIRO
              bne kid_refazer_muros
              endc
              lda 3,u
              anda #$A0
              cmpa #$A0
              bne kid_atualizar_objetos
              lda 5,u
              bita #3
              beq kid_atualizar_objetos
kid_refazer_muros:
              jsr paredes
kid_atualizar_objetos:
              jsr kid_contar_campo
              jsr corda
              ifdef KID_AUDIO
              jsr obstaculos
              jsr abrir_vao_elevador
              jsr jacares_do_lago
              jsr aranhas
              jsr caveira_grande
              jmp elevador
              else
              bsr kid_jacares_017
              jmp obstaculos
              endc

              ifdef KID_AUDIO
              else
kid_jacares_017:
              ldd sala
              cmpd #17
              bne kid_sem_jacares_017
              jmp jacares_do_lago
kid_sem_jacares_017:
              rts
              endc

; Restaura so as tres colunas ocupadas por cada painel. A onda, quando
; cruza a faixa inferior, e recomposta logo depois sobre esse fundo.
kid_apagar_paineis:
              ldx pagina_oculta
              leax 1792+6,x
              ldb #3
              bita #$10
              bne kid_art_painel_altura
              leax 4,x
              decb
kid_art_painel_altura:
              bita #$20
              beq kid_art_painel_vazio
              leax 2304,x
              lda 3,y
              bita #$80
              beq kid_art_painel_vazio
              bita #$40
              beq kid_art_painel_ciano
              lda #$AF
              bra kid_art_painel_fundo
kid_art_painel_ciano:
              lda #$DF
              bra kid_art_painel_fundo
kid_art_painel_vazio:
              lda #$80
kid_art_painel_fundo:
              pshs b
kid_apagar_painel:
              pshs x
              ldb #3
              ldy #48
              jsr retangulo
              puls x
              leax 8,x
              dec ,s
              bne kid_apagar_painel
              leas 1,s
              rts

; A pagina guarda somente os enderecos e os bytes cobertos pela corda.
kid_zerar_corda_salva:
              pshs u
              ldu kid_corda_salva
              ldd #0
              std ,u
              puls u,pc
kid_restaurar_corda:
              ldu kid_corda_salva
kid_restaurar_traco:
              ldx ,u++
              beq kid_restaurou_corda
              lda ,u+
              sta ,x
              bra kid_restaurar_traco
kid_restaurou_corda:
              rts
kid_guardar_ancora_corda:
              pshs a,b,u
              ldu kid_corda_salva
              leax 15,x
              stx ,u++
              lda ,x+
              sta ,u+
              stx ,u++
              lda ,x
              sta ,u+
              leax -16,x
              stu kid_corda_cursor
              puls a,b,u,pc
kid_pintar_segmento_corda:
              pshs u
              ldu kid_corda_cursor
kid_pintar_traco_corda:
              stx ,u++
              ldb ,x
              stb ,u+
              sta ,x
              leax 32,x
              leay -1,y
              bne kid_pintar_traco_corda
              stu kid_corda_cursor
              puls u,pc

              ifdef KID_STACK_SPRITES
; U aponta para o fundo salvo, X para o retângulo de quatro bytes por 32 linhas.
kid_restaurar_4x32:
              lda #8
              pshs a
kid_restaurar_linhas:
              pulu d,y
              std ,x
              sty 2,x
              pulu d,y
              std 32,x
              sty 34,x
              pulu d,y
              std 64,x
              sty 66,x
              pulu d,y
              std 96,x
              sty 98,x
              leax 128,x
              dec ,s
              bne kid_restaurar_linhas
              leas 1,s
              rts
              endc

; Caminho para lago e rodapé. X = destino, A = cor, Y = altura.
kid_retangulo_largo:
              ifdef KID_STACK_SPRITES
              pshs cc,x,u
              pshs a
              tfr y,d
              lslb
              rola
              lslb
              rola
              lslb
              rola
              lslb
              rola
              lslb
              rola
              leax d,x
              tfr x,u
              puls a
              pshs x
              tfr a,b
              tfr d,x
              tfr d,y
kid_retangulo_linha:
              ; Cinco blocos de seis bytes e o par final completam a linha.
              pshu d,x,y
              pshu d,x,y
              pshu d,x,y
              pshu d,x,y
              pshu d,x,y
              pshu d
              cmpu 3,s
              bne kid_retangulo_linha
              puls x
              puls cc
              leas 2,s
              ldy #0
              ldb #32
              puls u,pc
              else
              tfr a,b
kid_retangulo_linha:
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              leay -1,y
              bne kid_retangulo_linha
              ldb #32
              rts
              endc

kid_cache_a:
              fdb $FFFF,0,KID_FUNDO_A,KID_CORDA_A,0,KID_TESOURO_A
kid_cache_b:
              fdb $FFFF,0,KID_FUNDO_B,KID_CORDA_B,0,KID_TESOURO_B
kid_cache_atual:
              fdb 0
kid_corda_salva:
              fdb 0
kid_corda_cursor:
              fdb 0
kid_so_ondas:
              fcb 0
kid_pagina_reutilizada:
              fcb 0

; O passo normal equivale aos seis campos da captura silenciosa.
; Reserve o ultimo campo para a recarga do SAM depois de programar F4.
kid_contar_campo:
              ifdef KID_FPS
              tst <kid_fps_pendente
              beq kid_contou_campo
              clr <kid_fps_pendente
              else
              tst PIA_CAMPO
              bpl kid_contou_campo
              tst TECLADO_COLUNAS
              endc
              inc kid_campos
              ifdef KID_AUDIO
              jmp KID_EFEITOS_CAMPO
              endc
kid_contou_campo:
              rts
kid_sincronizar:
              bsr kid_contar_campo
              ifdef KID_AUDIO
              lda #3
              tst kid_subquadro
              bne kid_cadencia_pronta
              endc
              lda #6
              ldb kid_morte
              beq kid_cadencia_movimento
              cmpb #KID_GIRO_MORTE+1
              bcc kid_cadencia_piscar
              lda #8
              bra kid_cadencia_pronta
kid_cadencia_piscar:
              lda #4
              bra kid_cadencia_pronta
kid_cadencia_movimento:
              ifdef KID_AUDIO
              tst kid_mensagem
              bne kid_cadencia_pronta
              else
              ldb kid_meio
              orb kid_subquadro
              beq kid_cadencia_pronta
              endc
              ifdef KID_RITMO_ZX81
              jsr KID_CADENCIA_ZX81
              else
              lda #3
              endc
kid_cadencia_pronta:
              ifdef KID_RITMO_ZX81
              suba <kid_fps_decorridos
              else
              suba kid_campos
              endc
              bcs kid_programar_pagina
              cmpa #2
              bcs kid_programar_pagina
              deca
kid_esperar_campo:
              pshs a
              jsr esperar_campo
              puls a
              deca
              bne kid_esperar_campo
kid_programar_pagina:
              rts
kid_campos:
              fcb 0
