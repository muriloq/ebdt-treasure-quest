; Kid em coordenadas de sala. X e a coluna central (1..30).
; Y e a primeira linha sob os pes, em linhas de video SG24.
KID_ALTURA      equ 32
KID_PISO        equ 104
KID_CHAO        equ 176
KID_GIRO_MORTE  equ 11
KID_TEMPO_MORTE equ 30+KID_GIRO_MORTE
; DP = $03 durante o jogo. X/Y formam a palavra inicial da posição.
kid_x         equ $03C7
kid_y         equ $03C8
kid_direcao   equ $03C9
kid_pose      equ $03CA
kid_pulo      equ $03CB
kid_dx        equ $03CD
kid_dy        equ $03CE
kid_teclas    equ $03CF
kid_grudado   equ $03D0
kid_trava_corda equ $03D1
kid_saida     equ $03D2
              ifdef KID_AUDIO
kid_bloqueio_pulo equ $031E
kid_fase_buraco equ $035C
              endc

kid_inicio:
              ifdef KID_AUDIO
              clr kid_fase_piso
              endc
              ldd #1*256+KID_PISO
              std <kid_x
              sta kid_entrada_x
              clr <kid_direcao
kid_limpar_movimento:
              bsr kid_zerar_movimento
kid_reiniciar_sala:
              bsr kid_reiniciar_estado
              jmp kid_invalidar_cache
kid_zerar_movimento:
              ifdef KID_AUDIO
              clr <kid_bloqueio_pulo
              endc
              clr <kid_pose
              ldd #0
              std <kid_pulo
              rts

kid_reiniciar_estado:
              ifdef KID_AUDIO
              jsr KID_INIMIGOS_INVALIDAR
              clr <kid_fase_buraco
              ; O original desenha os paineis duas vezes antes da primeira
              ; tecla: na montagem e na atualizacao da tela normal.
              lda #2
              sta <kid_fase_paineis
              endc
              clr <kid_grudado
              clr <kid_trava_corda
              clr <kid_saida
              clr kid_meio
              clr kid_subquadro
              ifdef KID_AUDIO
              else
              clr kid_fase_piso
              endc
              clr kid_morte
              clr kid_elevador_ativo
              clr kid_fase_queda
              clr kid_origem_queda
              ifdef KID_AUDIO
              else
              lda #$FF
              sta kid_elevador_anterior
              endc
              rts

kid_preparar_cenario:
              ldd #0
              std kid_mascara_piso
              lda #$FF
              sta kid_elevador_y
              sta kid_corda_y
              sta kid_agua_y
              clr kid_num_aranhas
              rts

; X ficou na coluna zero, uma linha abaixo do ultimo segmento desenhado.
kid_fim_corda:
              tfr x,d
              subd pagina_oculta
              bsr kid_linha_de_offset
              deca
              sta kid_corda_y
              ldu kid_corda_cursor
              ldd #0
              std ,u
              rts

; D = deslocamento de video. Retorna a linha em A.
kid_linha_de_offset:
              lslb
              rola
              lslb
              rola
              lslb
              rola
              rts

kid_ler_movimento:
              tst kid_subquadro
              beq kid_ler_passo
              rts
kid_ler_passo:
              clr kid_meio
              ldd <kid_x
              std kid_origem
              lda <kid_grudado
              sta kid_origem_corda
              ifdef KID_AUDIO
              tst <kid_demo_modo
              bne kid_testar_objetos_zx
              endc
              ldx #estado_teclas
              ldb #$7F
              jsr ler_controles
              ifdef KID_AUDIO
              tst <kid_entrada_teste
              bmi kid_controles_sem_entrada
kid_testar_objetos_zx:
              tst kid_morte
              bne kid_entrada_lida
              pshs a,b
              jsr kid_demo_testar_corda
              ; Teste a boca no mesmo quadro exibido antes da nova tecla.
              jsr kid_boca_jacare
              bcs kid_atingido_inimigo
              ; As aranhas ja avancaram no desenho anterior, como no ZX81.
              ; Teste antes da nova tecla, sem misturar Kid novo e aranha velha.
              jsr kid_colisao_aranhas
              bcs kid_atingido_inimigo
              ; O elevador original apaga e reimprime o Kid sem o teste
              ; de sobreposicao enquanto o transporta (ZX81 $57DE-$57F5).
              tst kid_elevador_ativo
              beq kid_testar_criaturas_zx
              lda fase_elevador
              cmpa #18
              bcs kid_objetos_lidos_zx
kid_testar_criaturas_zx:
              lda <kid_grudado
              ldx #kid_x
              jsr KID_INIMIGOS_COLISAO
              bcs kid_atingido_inimigo
kid_objetos_lidos_zx:
              puls a,b
              tst kid_demo_modo
              beq kid_entrada_lida
              jsr KID_COMANDO_DEMO
              bcc kid_entrada_lida
              lda #3
              sta kid_demo_modo
              rts
kid_atingido_inimigo:
              leas 2,s
              jmp kid_morrer
kid_controles_sem_entrada:
              anda #TECLA_ESQUERDA+TECLA_DIREITA
              cmpa #TECLA_ESQUERDA
              beq kid_virar_esquerda
              cmpa #TECLA_DIREITA
              bne kid_sem_virar
              clra
              bra kid_guardar_direcao
kid_virar_esquerda:
              lda #1
kid_guardar_direcao:
              sta <kid_direcao
kid_sem_virar:
              rts
kid_entrada_lida:
              endc
              bsr kid_atualizar
              ifdef KID_AUDIO
              lda kid_origem+1
              ldx #kid_x
              ifdef KID_RITMO_ZX81
              jmp KID_PREPARAR_SAIDA
              else
              jsr KID_PREPARAR_SAIDA
              endc
              endc
              ; A interpolacao usa somente dois pontos ja resolvidos pela fisica.
              ifdef KID_RITMO_ZX81
              else
              ifdef KID_AUDIO
              else
              tst kid_pagina_reutilizada
              beq kid_movimento_lido
              ldd sala
              cmpd kid_cache_a
              bne kid_movimento_lido
              cmpd kid_cache_b
              bne kid_movimento_lido
              endc
              lda kid_morte
              ora <kid_saida
              ora kid_mensagem
              ora <kid_grudado
              ora kid_origem_corda
              bne kid_movimento_lido
              tst kid_elevador_ativo
              beq kid_testar_meio
              lda fase_elevador
              cmpa #18
              bcs kid_movimento_lido
kid_testar_meio:
              ldd <kid_x
              cmpb kid_origem+1
              bne kid_movimento_lido
              suba kid_origem
              cmpa #1
              beq kid_meio_a_direita
              cmpa #$FF
              bne kid_movimento_lido
              lda <kid_x
              bra kid_guardar_meio
kid_meio_a_direita:
              lda kid_origem
kid_guardar_meio:
              deca
              sta kid_meio_coluna
              inc kid_meio
              endc
kid_movimento_lido:
              rts

; A = controles mantidos, B = controles que foram pressionados neste quadro.
kid_atualizar:
              sta <kid_teclas
              ifdef KID_AUDIO
              else
              stb kid_teclas_novas
              endc
              tst kid_morte
              beq kid_vivo
              dec kid_morte
              bne kid_atualizar_fim
              ifdef KID_AUDIO
              bra kid_fim_morte
              else
              ; O visualizador sem áudio tem um trecho maior antes do destino.
              jmp kid_fim_morte
              endc
kid_vivo:
              ifdef KID_AUDIO
              ; TWO=3 no ZX81: conclui a descida antes de aceitar outra tecla.
              lsr kid_trava_corda
              bcs kid_descer_corda_zx
              else
              jsr kid_seguir_elevador
              bcs kid_atualizar_fim
              endc
              tst <kid_grudado
              beq kid_andar_ou_pular
              lda <kid_teclas
              bita #TECLA_BAIXO
              bne kid_soltar_corda
              jsr kid_seguir_corda
              bra kid_checar_perigos
kid_soltar_corda:
              ifdef KID_AUDIO
              inc <kid_trava_corda
              lda #3
              jsr KID_EFEITO
              else
              jsr kid_seguir_corda
              clr <kid_grudado
              lda #1
              sta <kid_trava_corda
              clr kid_fase_queda
              clr kid_origem_queda
              lda kid_corda_amostra
              cmpa #16
              bcs kid_soltar_esquerda
              inca
              bra kid_soltar_posicao
kid_soltar_esquerda:
              deca
kid_soltar_posicao:
              sta <kid_x
              jsr kid_gravidade
              bra kid_checar_perigos
              endc
              ifdef KID_AUDIO
kid_descer_corda_zx:
              clr <kid_grudado
              clr <kid_bloqueio_pulo
              lda <kid_direcao
              bne kid_descer_corda_esquerda
              inc <kid_x
              bra kid_descer_corda_piso
kid_descer_corda_esquerda:
              dec <kid_x
kid_descer_corda_piso:
              lda #KID_PISO
              sta <kid_y
              ; A soltura forcada do ZX81 so embarca; o transporte comeca
              ; na leitura seguinte, diferente do embarque ao caminhar.
              bra kid_perigos_apos_elevador
              endc
kid_andar_ou_pular:
              jsr kid_movimento
              tst kid_morte
              bne kid_atualizar_fim
              ifdef KID_AUDIO
              else
              jsr kid_tentar_corda
              endc
kid_checar_perigos:
              ifdef KID_AUDIO
              ; O ZX81 le a tecla, move o Kid e so entao move o elevador.
              ; Inclui o primeiro transporte no proprio passo de embarque.
              jsr kid_seguir_elevador
              endc
kid_perigos_apos_elevador:
              ifdef KID_AUDIO
              else
              jsr kid_boca_jacare
              bcs kid_morrer
              endc
              ifdef KID_AUDIO
              else
              jsr kid_colisao_aranhas
              bcs kid_morrer
              endc
              lda <kid_y
              suba #28
              ldb <kid_x
              jsr kid_muros
              bcs kid_morrer
              lda <kid_y
              suba #4
              ldb <kid_x
              jsr kid_muros
              bcs kid_morrer
              lda <kid_y
              ldb <kid_x
              jsr kid_na_plataforma
              bcc kid_testar_coleta
              lda fase_elevador
              cmpa #18
              bcc kid_testar_coleta
              jsr kid_ativar_elevador
kid_testar_coleta:
              jmp kid_coletar_tesouro
kid_atualizar_fim:
              rts

kid_morrer:
              ifdef KID_AUDIO
              lda #7
              jsr KID_EFEITO
              endc
              lda #KID_TEMPO_MORTE
              sta kid_morte
              clr <kid_saida
              clr <kid_grudado
              rts

kid_fim_morte:
              ifdef KID_AUDIO
              lda <kid_codigo
              cmpa #KID_TESTES
              beq kid_reaparecer
              endc
              lda placar+31
              cmpa #$30
              beq kid_abrir_mensagem
              dec placar+31
              ifdef KID_AUDIO
              tst kid_demo_modo
              bne kid_abrir_mensagem
              endc
              lda placar+31
              cmpa #$30
              bne kid_reaparecer
kid_abrir_mensagem:
              lda #1
              sta kid_mensagem
              clr kid_mensagem_linhas
              clr kid_mensagem_tecla
              ifdef KID_AUDIO
              rts
              else
              jmp kid_invalidar_cache
              endc

kid_reaparecer:
              jsr kid_zerar_movimento
              jsr kid_reiniciar_estado
              clr fase_sala
              clr fase_elevador
              bsr kid_procurar_pisos
              bcs kid_entrada_pronta
kid_sem_entrada:
              lda #2
              sta <kid_saida        ; sala sem apoio seguro, retorna a 001
kid_entrada_pronta:
              lda #$FF
              sta fase_sala        ; o proximo quadro comeca na fase zero
              ifdef KID_AUDIO
              ldu registro
              bra kid_piso_montar
              else
              sta kid_fase_piso
              endc
              rts

; Procure apoio dentro da distância em Y, primeiro no piso preferido.
kid_procurar_pisos:
              ldy #30
              lda #KID_PISO
              sta <kid_y
kid_procurar_pisos_y:
              pshs y
              jsr kid_procurar_entrada
              puls y
              bcs kid_pisos_prontos
              lda <kid_y
              eora #$D8             ; 104 XOR 176: tente a outra altura
              sta <kid_y
              jmp kid_procurar_entrada
kid_pisos_prontos:
              rts

              ifdef KID_AUDIO
; Uma entrada de tela exige apoio na própria borda.
kid_procurar_borda:
              ldy #1
              bra kid_procurar_pisos_y
              endc

; O ciclo original avanca no passo do jogo, nunca no quadro intermediario.
kid_avancar_piso:
              ifdef KID_AUDIO
              ldu registro
              lda 6,u
              anda #$7F
              bne kid_som_parede
              tst <kid_saida        ; no ZX81 a saída já monta a sala de destino
              bne kid_som_piso_fim
              bsr kid_piso_avancar_fase
              cmpa #18
              beq kid_som_abriu
              cmpa #38
              beq kid_som_fechou
kid_som_parede:
              ; O ZX81 monta a tela com os painéis acesos e já avançou
              ; dois passos na fase. Depois alterna a cada 14 passos.
              lda 7,u
              bita #$40
              beq kid_som_piso_piscante
              lda <kid_fase_paineis
              inca
              cmpa #28
              bcs kid_guardar_fase_paineis
              clra
kid_guardar_fase_paineis:
              sta <kid_fase_paineis
              bne kid_som_piso_piscante
              lda #12
              jmp KID_EFEITO
kid_som_piso_piscante:
              lda 7,u
              bita #$80
              beq kid_som_piso_fim
              lda <kid_fase_buraco
              inca
              cmpa #9
              bcs kid_piscante_guardar
              clra
kid_piscante_guardar:
              sta <kid_fase_buraco
              cmpa #6
              beq kid_som_abriu
              tsta
              bne kid_som_piso_fim
kid_som_fechou:
              lda #11
              jmp KID_EFEITO
kid_som_abriu:
              lda #10
              jmp KID_EFEITO
kid_som_piso_fim:
              rts

; O ZX81 desenha uma vez na página de montagem e uma vez na página ativa
; antes de ler o teclado. O relógio continua de onde o último buraco parou.
kid_piso_montar:
              lda 6,u
              anda #$7F
              bne kid_som_piso_fim
              bsr kid_piso_avancar_fase
              endc
kid_piso_avancar_fase:
              inc kid_fase_piso
              lda kid_fase_piso
              cmpa #kid_larguras_piso_fim-kid_larguras_piso
              bcs kid_fase_piso_pronta
              clr kid_fase_piso
kid_fase_piso_pronta:
              rts

; Colunas solidas de cada lado. O WAIT do ZX81 mantem 18 passos
; fechado e 15 aberto, com as bordas avançando duas colunas por passo.
kid_larguras_piso:
              fcb 16,16,16,16,16,16,16,16,16
              fcb 16,16,16,16,16,16,16,16,16
              fcb 15,13,11,9,7
              fcb 5,5,5,5,5,5,5,5,5,5,5,5,5,5,5
              fcb 7,9,11,13,15
kid_larguras_piso_fim:

kid_procurar_entrada:
              lda kid_entrada_x
              sta <kid_x
              ldb #1
              cmpa #1
              beq kid_direcao_entrada
              negb
kid_direcao_entrada:
              stb <kid_dx
kid_testar_entrada:
              lda <kid_y
              suba #24
              ldb <kid_x
              jsr kid_muros
              bcs kid_proxima_entrada
              lda <kid_y
              cmpa #KID_CHAO
              bcc kid_tentar_piso_inferior
              ldb <kid_x
              jsr kid_terreno
              bcs kid_aprovar_entrada
kid_proxima_entrada:
              lda <kid_x
              adda <kid_dx
              sta <kid_x
              leay -1,y
              bne kid_testar_entrada
              lda kid_entrada_x
              sta <kid_x
              andcc #$FE
              rts
kid_aprovar_entrada:
              orcc #1
              rts
kid_tentar_piso_inferior:
              orcc #1             ; o piso inferior dá apoio mesmo submerso
              rts

kid_movimento:
              jsr kid_checar_agua
              bcs kid_direcao_movimento
              ldd <kid_pulo
              lbne kid_executar_pulo
kid_direcao_movimento:
              ifdef KID_AUDIO
              ldd #0
              std <kid_dx          ; dy=0: apoio do quadro atual ao iniciar o salto
              else
              clr <kid_dx
              endc
              lda <kid_teclas
              anda #TECLA_ESQUERDA+TECLA_DIREITA
              cmpa #TECLA_ESQUERDA
              beq kid_comando_esquerda
              cmpa #TECLA_DIREITA
              bne kid_testar_pulo
              clr <kid_direcao
              inc <kid_dx
              bra kid_testar_pulo
kid_comando_esquerda:
              lda #1
              sta <kid_direcao
              dec <kid_dx
kid_testar_pulo:
              jsr kid_checar_agua
              lbcs kid_nadar
              ifdef KID_AUDIO
              ; BANDEIRA_PULO só é liberada por uma leitura sem pulo
              ; fora da trajetória anterior, mesmo se Espaço já foi solto no ar.
              lda <kid_teclas
              bita #TECLA_ESPACO
              beq kid_liberar_pulo
              tst <kid_bloqueio_pulo
              bne kid_caminhar
              else
              lda kid_teclas_novas
              bita #TECLA_ESPACO
              beq kid_caminhar
              endc
              lda <kid_y
              ldb <kid_x
              jsr kid_apoio
              bcc kid_caminhar
kid_pulo_com_apoio:
              ldu #kid_pulo_vertical
              tst <kid_dx
              beq kid_iniciar_pulo
              ldu #kid_pulo_lateral
kid_iniciar_pulo:
              ifdef KID_AUDIO
              inc <kid_bloqueio_pulo
              lda #4
              jsr KID_EFEITO
              endc
              clr <kid_trava_corda
              clr kid_fase_queda
              clr kid_origem_queda
              stu <kid_pulo
              bra kid_executar_pulo
              ifdef KID_AUDIO
kid_liberar_pulo:
              clr <kid_bloqueio_pulo
              endc
kid_caminhar:
              tst <kid_dx
              beq kid_parado
              jsr kid_deslocar_x
              bcc kid_parado
              ifdef KID_AUDIO
              lda <kid_y
              ldb <kid_x
              jsr kid_apoio
              bcc kid_passo_sem_som
              lda #1
              jsr KID_EFEITO
kid_passo_sem_som:
              endc
              inc <kid_pose
              lda <kid_pose
              cmpa #3
              bcs kid_gravidade
kid_parado:
              clr <kid_pose
kid_gravidade:
              ifdef KID_AUDIO
              ; Durante o transporte o elevador resolve a altura depois do
              ; movimento lateral, inclusive no ultimo passo ate o piso.
              tst kid_elevador_ativo
              beq kid_gravidade_normal
              lda <kid_y
              cmpa kid_elevador_y
              bne kid_gravidade_normal
              lda fase_elevador
              cmpa #18
              bcs kid_movimento_fim
kid_gravidade_normal:
              endc
              tst kid_morte
              bne kid_movimento_fim
              ldb kid_fase_queda
              ldx #kid_queda_velocidades
              lda b,x
              cmpb #7
              bcc kid_aplicar_gravidade
              inc kid_fase_queda
kid_aplicar_gravidade:
              jmp kid_mover_vertical
kid_queda_velocidades:
              fcb 2,3,4,6,8,10,12,16
kid_movimento_fim:
              rts

kid_nadar:
              lda <kid_y
              cmpa #KID_CHAO
              lbne kid_morrer     ; só a entrada lateral pelo fundo permite nadar
              jsr kid_interromper_pulo
              bra kid_deslocar_x

kid_executar_pulo:
              ldu <kid_pulo
              lda ,u+
              cmpa #$7F
              beq kid_fim_pulo
              ldb ,u+
              stb <kid_pose
              ; No ZX81, o marcador encerra o pulo junto com seu último
              ; deslocamento. A próxima leitura já pode mover o Kid.
              ldb ,u
              cmpb #$7F
              bne kid_pulo_guardar
              ldu #0
kid_pulo_guardar:
              stu <kid_pulo
              pshs a
              bsr kid_deslocar_x
              puls a
              tst kid_morte
              bne kid_movimento_fim
              bra kid_mover_vertical
kid_fim_pulo:
              ldd #0
              std <kid_pulo
              bra kid_gravidade

; PULO_* do ZX81 (versao 2019, $7B0F, $7B1E e $7B2D).
; O deslocamento linear original usa passo de 33 bytes por linha.
; Aqui cada par guarda o delta vertical em pixels e a pose 0, 1 ou 2.
kid_pulo_lateral:
              fcb $F0,0,$F0,1,0,2,0,1,16,0,16,0,$7F
kid_pulo_vertical:
              fcb $F0,0,$F8,1,$F8,2,0,1,0,2,8,1,8,0,16,0,$7F

; C indica que houve deslocamento ou passagem de sala.
kid_deslocar_x:
              lda <kid_dx
              beq kid_imovel
              adda <kid_x
              pshs a
              tfr a,b
              addb <kid_dx          ; coluna adiante do centro do sprite
              cmpb #32
              bcc kid_pode_andar
              lda <kid_y
              suba #28
              jsr kid_muros
              bcs kid_lado_bloqueado
              ldb ,s
              addb <kid_dx
              lda <kid_y
              suba #4
              jsr kid_muros
              bcs kid_lado_bloqueado
kid_pode_andar:
              puls a
              tsta
              beq kid_sair_da_sala
              cmpa #31
              beq kid_sair_da_sala
              sta <kid_x
              orcc #1
              rts
kid_sair_da_sala:
              lda <kid_dx
              sta <kid_saida
              orcc #1
              rts
kid_lado_bloqueado:
              leas 1,s
              jsr kid_morrer
kid_imovel:
              andcc #$FE
              rts

; Varre as linhas do percurso, inclusive pisos de um unico traco.
kid_mover_vertical:
              tsta
              beq kid_vertical_fim
              bmi kid_subir
              sta <kid_dy
              tst kid_origem_queda
              bne kid_descer_linha
              lda <kid_y
              sta kid_origem_queda
kid_descer_linha:
              lda <kid_y
              ldb <kid_x
              jsr kid_apoio
              bcs kid_aterrissar
              ifdef KID_AUDIO
              lda <kid_y
              cmpa kid_origem_queda
              bne kid_queda_sem_som
              ldd <kid_pulo
              bne kid_queda_sem_som
              lda #6
              jsr KID_EFEITO
kid_queda_sem_som:
              endc
              inc <kid_y
              jsr kid_checar_agua
              lbcs kid_morrer     ; cruzar a superfície em queda é fatal
              ifdef KID_AUDIO
              else
              jsr kid_tentar_corda
              endc
              tst <kid_grudado
              bne kid_vertical_fim
              lda <kid_y
              cmpa #KID_CHAO
              bne kid_continuar_queda
              lda kid_origem_queda
              cmpa #144
              bcc kid_aterrissar    ; passo baixo ao sair da plataforma
              jmp kid_morrer
kid_continuar_queda:
              dec <kid_dy
              bne kid_descer_linha
kid_vertical_fim:
              rts
kid_subir:
              nega
              sta <kid_dy
kid_subir_linha:
              lda <kid_y
              cmpa #KID_ALTURA+1
              bcs kid_interromper_pulo
              suba #KID_ALTURA+1
              ldb <kid_x
              jsr kid_terreno
              bcs kid_bateu_teto
              dec <kid_y
              ifdef KID_AUDIO
              else
              jsr kid_tentar_corda
              endc
              tst <kid_grudado
              bne kid_vertical_fim
              dec <kid_dy
              bne kid_subir_linha
              rts
kid_bateu_teto:
              lda <kid_y
              suba #KID_ALTURA+1
              ldb <kid_x
              jsr kid_muros
              bcc kid_interromper_pulo
              jmp kid_morrer
kid_aterrissar:
              lda <kid_y
              ldb <kid_x
              jsr kid_muros
              bcc kid_interromper_pulo
              jmp kid_morrer
kid_interromper_pulo:
              clr kid_fase_queda
              clr kid_origem_queda
              ldd #0
              std <kid_pulo
              rts

kid_seguir_elevador:
              lda kid_elevador_y
              ifdef KID_AUDIO
              else
              ldb kid_elevador_anterior
              sta kid_elevador_anterior
              endc
              cmpa #$FF
              beq kid_elevador_fim
              tst kid_elevador_ativo
              beq kid_embarcar
              ifdef KID_AUDIO
              bra kid_elevador_zx_passo
              else
              cmpa <kid_y
              beq kid_elevador_fim
              cmpb <kid_y
              bne kid_elevador_fim
              bra kid_verificar_embarque
              endc
kid_embarcar:
              cmpa <kid_y
              bne kid_elevador_fim
kid_verificar_embarque:
              ldb <kid_x
              cmpb #14
              bcs kid_elevador_fim
              cmpb #17
              bcc kid_elevador_fim
              tst <kid_grudado
              bne kid_elevador_fim
              sta <kid_y
              bsr kid_ativar_elevador
              ifdef KID_AUDIO
              lda <kid_y
              bra kid_elevador_zx_passo
              else
              orcc #1
              rts
              endc
kid_elevador_fim:
              andcc #$FE
              rts

              ifdef KID_AUDIO
; No ZX81 o elevador percorre um caractere em cada passo logico.
kid_elevador_zx_passo:
              cmpa <kid_y
              bne kid_elevador_fim
              ldb fase_elevador
              cmpb #18
              bcc kid_elevador_fim
              addb #2
              stb fase_elevador
              ldx registro
              ldb 5,x
              bitb #$10
              beq kid_elevador_zx_descida
              suba #16
kid_elevador_zx_descida:
              adda #8
              sta <kid_y
              ; O movimento lateral ja foi processado por kid_movimento.
              ; Ao chegar ao piso, a proxima tecla volta a andar normalmente.
kid_elevador_transportado:
              orcc #1
              rts
              endc

kid_ativar_elevador:
              ifdef KID_AUDIO
              tst kid_elevador_ativo
              bne kid_elevador_ja_ativo
              lda #9
              jsr KID_EFEITO
kid_elevador_ja_ativo:
              endc
              lda #1
              sta kid_elevador_ativo
              ifdef KID_AUDIO
              else
              clr kid_teclas_novas
              endc
              clr <kid_pose
              bra kid_interromper_pulo

; A = linha sob os pes, B = coluna central. C = superficie de apoio.
kid_apoio:
              cmpa #KID_CHAO
              lbcc kid_solido
              bsr kid_apoio_jacare
              bcs kid_apoio_pronto
              bsr kid_na_plataforma
              bcc kid_terreno
kid_apoio_pronto:
              rts

; Os jacares completam a faixa de apoio em y=104.
; Conserve A e B, em particular quando a coluna nao tiver apoio.
kid_apoio_jacare:
              cmpa #KID_PISO
              bne kid_sem_plataforma
              ifdef KID_AUDIO
              pshs a
              bsr kid_faixa_jacare
              puls a,pc
              else
              ldx sala
              cmpx #17
              bne kid_sem_plataforma
              cmpb #9
              bcs kid_sem_plataforma
              cmpb #14
              bcs kid_apoio_pronto
              cmpb #18
              bcs kid_sem_plataforma
              cmpb #23
              rts
              endc

; As tres primeiras colunas do quadro aberto sao a boca. O olho
; (ultima coluna) e a parte logo atras da boca servem de apoio.
kid_boca_jacare:
              ifdef KID_AUDIO
              bsr kid_fase_jacare
              else
              ldx sala
              cmpx #17
              bne kid_sem_plataforma
              lda fase_sala
              endc
              bita #4
              beq kid_sem_plataforma
              lda <kid_y
              cmpa #KID_PISO
              bne kid_sem_plataforma
              ldb <kid_x
              ifdef KID_AUDIO
              bsr kid_faixa_jacare
              bcc kid_sem_plataforma
              cmpa #3
              rts
              else
              cmpb #9
              bcs kid_sem_plataforma
              cmpb #12
              bcs kid_apoio_pronto
              cmpb #18
              bcs kid_sem_plataforma
              cmpb #21
              rts
              endc
kid_na_plataforma:
              cmpa kid_elevador_y
              bne kid_sem_plataforma
              cmpb #14
              bcs kid_sem_plataforma
              cmpb #17
              rts
kid_sem_plataforma:
              andcc #$FE
              rts
              ifdef KID_AUDIO
kid_fase_jacare:
              jmp KID_QUADRO_JACARE

; B = coluna. C ativa e A relativo à primeira coluna da criatura.
kid_faixa_jacare:
              ldx registro
              lda 7,x
              anda #3
              beq kid_sem_plataforma
              pshs a
              deca
              lsla
              ldx #jacares_ancoras
              ldx a,x
kid_procurar_jacare:
              tfr b,a
              suba ,x+
              cmpa #5
              bcs kid_encontrou_jacare
              dec ,s
              bne kid_procurar_jacare
kid_encontrou_jacare:
              leas 1,s
              rts
              endc
kid_terreno:
              cmpa #KID_PISO
              bcs kid_muros
              cmpa #KID_PISO+ALTURA_PISO_SUPERIOR
              bcc kid_muros
              ldu registro
              lda 5,u
              bita #$20
              beq kid_testar_piso_piscante
              cmpb #13
              beq kid_solido
              cmpb #17
              beq kid_solido
              cmpb #14
              bcs kid_testar_piso_piscante
              cmpb #17
              bcs kid_livre
kid_testar_piso_piscante:
              lda 7,u
              bita #$80
              beq kid_testar_mascara
              cmpb #5
              bcs kid_testar_mascara
              cmpb #27
              bcc kid_testar_mascara
              ifdef KID_AUDIO
              ; O original redesenha o piso antes de resolver esta gravidade.
              lda <kid_fase_buraco
              ldb <kid_dy          ; dy>0: gravidade usa o piso redesenhado
              jsr KID_PISO_PISCANTE
              else
              jsr kid_fase_piscante
              endc
              bcs kid_solido
              bra kid_livre
kid_testar_mascara:
              ldu kid_mascara_piso
              beq kid_testar_buraco
              tfr b,a
              anda #7
              ldx #kid_bits
              lda a,x
              lsrb
              lsrb
              lsrb
              bita b,u
              bne kid_solido
              bra kid_livre
kid_testar_buraco:
              cmpb kid_metade_piso
              bcs kid_solido
              negb
              addb #31
              cmpb kid_metade_piso
              bcs kid_solido
kid_livre:
              andcc #$FE
              rts
kid_solido:
              orcc #1
              rts

kid_bits:
              fcb $80,$40,$20,$10,8,4,2,1

; Muros tem colisao pelo contorno das fiadas. Os paineis magenta
; bloqueiam quando estao na fase visivel usada por obstaculo_painel.
kid_muros:
              ldu registro
              ifdef KID_AUDIO
              jsr KID_ESMAGADORAS_COLISAO
              bcs kid_solido
              tst 5,u
              beq kid_testar_painel
              endc
              ldx #kid_limites_muros
              pshs a
              lda 5,u
kid_proximo_muro:
              bita ,x
              beq kid_muro_seguinte
              lda ,s
              cmpa 1,x
              bcs kid_muro_recarregar
              cmpa 2,x
              bcc kid_muro_recarregar
              cmpb 3,x
              bcs kid_muro_recarregar
              cmpb 4,x
              bcc kid_muro_recarregar
              puls a
              bra kid_solido
kid_muro_recarregar:
              lda 5,u
kid_muro_seguinte:
              leax 5,x
              cmpx #kid_limites_muros_fim
              bne kid_proximo_muro
              puls a
kid_testar_painel:
              pshs a
              ifdef KID_AUDIO
              lda <kid_fase_paineis
              cmpa #14
              bcc kid_sem_painel
              else
              lda fase_sala
              bita #16
              beq kid_sem_painel
              endc
              lda 7,u
              bita #$40
              beq kid_sem_painel
              bita #$20
              bne kid_painel_inferior
              puls a
              cmpa #56
              bcs kid_livre
              cmpa #104
              bcc kid_livre
              bra kid_painel_colunas
kid_painel_inferior:
              puls a
              cmpa #128
              bcs kid_livre
              cmpa #176
              bcc kid_livre
kid_painel_colunas:
              lda 7,u
              bita #$10
              beq kid_dois_paineis
              subb #6
              cmpb #24
              bcc kid_livre
              bra kid_largura_painel
kid_dois_paineis:
              subb #10
              cmpb #16
              lbcc kid_livre
kid_largura_painel:
              andb #7
              cmpb #3
              lbcs kid_solido
              jmp kid_livre
kid_sem_painel:
              leas 1,s
              jmp kid_livre

kid_limites_muros:
              fcb 8,48,104,1,5
              fcb 4,48,104,27,31
              fcb 2,120,176,1,5
              fcb 1,120,176,27,31
kid_limites_muros_fim:

; O original fecha por seis passos e abre por tres (periodo de nove).
; O quadro de recarga dos contadores ainda conserva o vao apagado.
kid_fase_piscante:
              ifdef KID_AUDIO
              lda <kid_fase_buraco
              cmpa #6
              else
              lda fase_sala
              anda #31
              cmpa #24
              endc
              rts

; C = pés abaixo da superfície média. A ondulação só afeta o desenho.
kid_checar_agua:
              lda kid_agua_y
              cmpa <kid_y
              rts

; Testa as maos contra a linha correspondente a corda desenhada. A
; altura da pega permanece a mesma enquanto a corda balanca.
kid_tentar_corda:
              ifdef KID_AUDIO
              rts
kid_seguir_corda:
              bra kid_demo_seguir_corda
kid_corda_fim:
              rts
              else
              lda kid_corda_y
              cmpa #$FF
              lbeq kid_fora_da_corda
              tst <kid_grudado
              lbne kid_corda_fim
              lda <kid_teclas
              bita #TECLA_BAIXO
              bne kid_corda_fim
              lda <kid_y
              suba #28
              cmpa kid_corda_y
              bcs kid_testar_traco_corda
              suba kid_corda_y
              cmpa #8
              bcc kid_fora_da_corda
              lda kid_corda_y
kid_testar_traco_corda:
              sta kid_corda_candidata
              bsr kid_coluna_da_corda
              subb <kid_x
              addb #1
              cmpb #3
              bcc kid_fora_da_corda
              tst <kid_trava_corda
              bne kid_corda_fim
              lda <kid_y
              ldb <kid_x
              jsr kid_apoio
              bcs kid_corda_fim
              ifdef KID_AUDIO
              lda #2
              jsr KID_EFEITO
              endc
              lda #1
              sta <kid_grudado
              lda kid_corda_candidata
              sta kid_corda_altura
              clr kid_fase_queda
              clr kid_origem_queda
              ldd #0
              std <kid_pulo
kid_seguir_corda:
              lda kid_corda_altura
              cmpa kid_corda_y
              bcs kid_corda_altura_pronta
              lda kid_corda_y
kid_corda_altura_pronta:
              pshs a
              bsr kid_coluna_da_corda
              stb kid_corda_amostra
              lda <kid_direcao
              beq kid_pegar_com_direita
              incb
              bra kid_pegar_posicao
kid_pegar_com_direita:
              decb
kid_pegar_posicao:
              stb <kid_x
              puls a
              adda #28
              sta <kid_y
kid_corda_fim:
              rts
kid_fora_da_corda:
              clr <kid_trava_corda
              rts
              endc

              ifdef KID_AUDIO
; O ZX81 testa a ponta da corda antes de ler o teclado, no grid de 8 pixels.
kid_demo_testar_corda:
              tst <kid_grudado
              bne kid_corda_fim
              lda kid_corda_y
              cmpa #64
              bne kid_corda_fim
              lda <kid_y
              cmpa #72
              bcs kid_corda_fim
              cmpa #96
              bhi kid_corda_fim
              lda <kid_x
              suba kid_corda_x
              adda #3
              cmpa #6
              bhi kid_corda_fim
              clr <kid_direcao
              cmpa #3
              bcs kid_demo_agarrar_corda
              inc <kid_direcao
kid_demo_agarrar_corda:
              jsr kid_interromper_pulo
              inc <kid_grudado
              lda #2
              jsr KID_EFEITO
kid_demo_seguir_corda:
              ldb kid_corda_x
              tst <kid_direcao
              bne kid_demo_corda_esquerda
              subb #2
              bra kid_demo_corda_posicao
kid_demo_corda_esquerda:
              addb #2
kid_demo_corda_posicao:
              stb <kid_x
              lda #96
              sta <kid_y
              rts
              endc

; A = linha de video na corda, B = coluna. A lista do backbuffer
; tem dois tracos na ancora, seguidos de um registro por linha.
kid_coluna_da_corda:
              ldb #3
              mul
              ldx kid_corda_salva
              leax d,x
              ldb 4,x
              andb #31
              rts

              ifdef KID_AUDIO
kid_pular_sala:
              jsr kid_zerar_movimento
              lda #1
              sta <kid_entrada_teste
              ldb #30
              tst <kid_direcao
              beq kid_borda_saida
              ldb #1
kid_borda_saida:
              stb kid_entrada_x
              lda <kid_y
              cmpa #128
              lda #KID_PISO
              bcs kid_testar_borda_saida
              lda #KID_CHAO
kid_testar_borda_saida:
              sta <kid_y
              pshs a
              jsr kid_procurar_borda
              puls a
              bcs kid_saida_encontrada
              sta <kid_y
kid_saida_encontrada:
              tst <kid_direcao
              bne kid_sala_esquerda
              bra kid_sala_direita
              endc
; Troca pela borda depois de exibir o quadro da sala atual.
kid_trocar_sala:
              tst kid_mensagem
              bne kid_sala_fim
              lda <kid_saida
              beq kid_sala_fim
              ifdef KID_AUDIO
              ldx #kid_x
              jsr KID_CONCLUIR_SAIDA
              endc
              bmi kid_sala_esquerda
              cmpa #2
              beq kid_sala_recomecar
kid_sala_direita:
              lda #1
              sta <kid_x
              sta kid_entrada_x
              ldd sala
              addd #1
              cmpd limite_salas
              bcs kid_sala_pronta
              ldd #0
              bra kid_sala_pronta
kid_sala_esquerda:
              lda #30
              sta <kid_x
              sta kid_entrada_x
              ldd sala
              bne kid_sala_recuar
              ldd limite_salas
kid_sala_recuar:
              subd #1
kid_sala_pronta:
              std sala
              ifdef KID_AUDIO
              ; Montar a outra página também avança a corda no ZX81.
              jsr KID_AVANCAR_CORDA
              endc
kid_reiniciar_entrada:
              lda #$FF             ; entradas incrementa, portanto comeca em zero
              sta fase_sala
              clr fase_caveira
              clr fase_elevador
              jmp kid_reiniciar_sala
kid_sala_fim:
              rts
kid_sala_recomecar:
              ldd #1
              std sala
              jsr kid_inicio
              bra kid_reiniciar_entrada

kid_desenhar:
              ifdef KID_AUDIO
              tst <kid_entrada_teste
              bpl kid_desenhar_presente
              rts
kid_desenhar_presente:
              tst kid_morte
              bne kid_desenhar_terra
              lda <kid_y
              cmpa #KID_CHAO
              bne kid_desenhar_terra
              jsr kid_checar_agua
              bcc kid_desenhar_terra
              jsr kid_retangulo_sprite
              lda fase_sala
              ldb <kid_direcao
              lslb
              orb kid_meio
              jmp KID_DESENHAR_NADO
kid_desenhar_terra:
              endc
              tst kid_meio
              beq kid_desenhar_estado
              bra kid_desenhar_meio
kid_desenhar_estado:
              lda kid_morte
              beq kid_desenhar_vivo
              cmpa #KID_GIRO_MORTE+1
              bcs kid_desenhar_morte
              bita #1
              beq kid_fim_desenho
kid_desenhar_vivo:
              lda <kid_y
              suba #KID_ALTURA
              ldb #32
              mul
              ldx pagina_oculta
              leax d,x
              ldb <kid_x
              decb
              abx
              ldb <kid_pose
              tst <kid_grudado
              beq kid_pose_direcao
              ldb #3
kid_pose_direcao:
              tst <kid_direcao
              beq kid_pose_indice
              addb #4
kid_pose_indice:
              lslb
              ldu #kid_poses
              ldu b,u
              ldy #kid_linhas
              ldb #3
              tst kid_morte
              bne kid_desenhar_piscada
kid_pintar_vivo:
              ifdef KID_AUDIO
              jmp kid_pintar_grupos_compilados
              else
              jmp compor_sprite_grupos
              endc

kid_desenhar_piscada:
              pshs x
              ifdef KID_AUDIO
              jsr kid_pintar_grupos_compilados
              else
              jsr compor_sprite_grupos
              endc
              puls x
              leax 1,x
              ldu #kid_glifo_morte
              ldy #8
kid_linha_da_piscada:
              lda ,u+
              sta ,x
              leax 32,x
              leay -1,y
              bne kid_linha_da_piscada
              rts

kid_desenhar_morte:
              bsr kid_retangulo_sprite
              ldb #KID_GIRO_MORTE
              subb kid_morte
              andb #3
              tst <kid_direcao
              beq kid_quadro_morte
              addb #4
kid_quadro_morte:
              lslb
              ldu #kid_poses_morte
              ldu b,u
              ldy #kid_linhas_morte
              ldb #4
              ifdef KID_AUDIO
              jmp kid_pintar_grupos_compilados
              else
              jmp compor_sprite_grupos
              endc
kid_fim_desenho:
              rts

kid_desenhar_meio:
              bsr kid_retangulo_sprite
              ldb <kid_pose
              tst <kid_direcao
              beq kid_meio_indice
              addb #3
kid_meio_indice:
              lslb
              ldu #kid_poses_meio
              ldu b,u
              ldy #kid_linhas_meio
              ldb #4
              ifdef KID_AUDIO
              jmp kid_pintar_grupos_compilados
              else
              jmp compor_sprite_grupos
              endc

; Origem do retangulo que engloba as poses normais e de morte.
kid_retangulo_sprite:
              lda <kid_y
              suba #KID_ALTURA
              ldb #32
              mul
              ldx pagina_oculta
              leax d,x
              tst kid_meio
              beq kid_coluna_inteira
              ldb kid_meio_coluna
              bra kid_base_sprite
kid_coluna_inteira:
              ldb <kid_x
              decb
              cmpb #29
              bcs kid_base_sprite
              ldb #28
kid_base_sprite:
              abx
              rts

              include "kid_backbuffer.inc"
              include "kid_mensagem.inc"
              include "kid_tesouros.inc"
              include "kid_aranhas.inc"

              ifdef KID_AUDIO
              else
kid_teclas_novas:
              fcb 0
              endc
kid_mascara_piso:
              fdb 0
kid_metade_piso:
              fcb 0
kid_fase_piso:
              fcb 0
kid_elevador_y:
              fcb 0
kid_elevador_anterior:
              fcb 0
kid_corda_x:
              fcb 0
kid_corda_y:
              fcb 0
kid_corda_altura:
              fcb 0
kid_corda_candidata:
              fcb 0
kid_corda_amostra:
              fcb 0
kid_entrada_x:
              fcb 0
kid_morte:
              fcb 0
kid_elevador_ativo:
              fcb 0
kid_agua_y:
              fcb 0
kid_fase_queda:
              fcb 0
kid_origem_queda:
              fcb 0
kid_origem:
              fdb 0
kid_origem_corda:
              fcb 0
kid_meio:
              fcb 0
kid_meio_coluna:
              fcb 0
kid_subquadro:
              fcb 0
