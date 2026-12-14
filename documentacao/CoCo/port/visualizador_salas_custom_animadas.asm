; SPDX-FileCopyrightText: Murilo Saraiva de Queiroz
; SPDX-License-Identifier: GPL-3.0-only
; Jogo original de Tadeu Curinga da Silva. Créditos e escopo em LICENCA.md.
; Visualizador SG24 com os registros de tabela_salas.asm.
; Topos fixos e quadros de criaturas compilados. Entrada em $4000.
; Monte com lwasm --6809 --format=raw --output=visualizador.bin visualizador_salas_custom_animadas.asm

; Visualizador SG24. CLOADM / EXEC.
; QUADROS_SG24 seleciona um pacote indexado no lugar dos registros de teste.
PAGINA_A       equ $0400
PAGINA_B       equ $2400
FIM_A          equ $1C00
FIM_B          equ $3C00
onda_sg24_par  equ FIM_B
onda_sg24_impar equ onda_sg24_par+64
PIA_CAMPO      equ $FF03
VDG_MODO       equ $FF22
TAMANHO_SALA   equ 10
ALTURA_PISO_SUPERIOR equ 4
SALAS          equ 313
              ifdef KID_AUDIO
KID_MENU       equ $801E
KID_EFEITO     equ $8021
KID_EFEITOS_CAMPO equ $801B
KID_COMANDO_DEMO equ $8024
KID_FORMA_CORDA equ $8027
KID_AVANCAR_CORDA equ $802A
KID_QUADRO_JACARE equ $802D
KID_INIMIGOS_INVALIDAR equ $8030
KID_INIMIGOS_PREPARAR equ $8033
KID_INIMIGOS_AVANCAR equ $8036
KID_INIMIGOS_DESENHAR equ $8039
KID_INIMIGOS_RESTAURAR equ $803C
KID_INIMIGOS_COLISAO equ $803F
KID_RELOGIO_INICIAR equ $8042
KID_ARANHA_PASSO equ $8045
KID_CARAPEBA equ $8048
KID_JOYSTICK_EIXOS equ $8057
KID_MENU_EVENTO equ $805A
KID_DESENHAR_NADO equ $805D
KID_GIRAR_PISO equ $8060
KID_PISO_PISCANTE equ $8063
KID_PONTOS_DEMO equ $8066
KID_FINAL      equ $8069
KID_CENARIO    equ $806C
KID_ESMAGADORAS_COLISAO equ $806F
KID_LAGO_INTEIRO equ $8072
KID_CHEAT_SAIR equ $8075
KID_PREPARAR_SAIDA equ $8078
KID_CONCLUIR_SAIDA equ $807B
KID_FPS_QUADRO equ $807E
KID_CADENCIA_ZX81 equ $8081
KID_FPS_ESPERAR equ $8084
KID_TECLADO_JOGO equ $8087
KID_PISO_COLUNA equ $808A
KID_COPIAR_TEXTO equ $808D
              ifdef KID_FPS
KID_ANIMAIS_DESENHAR equ $8090
KID_ARANHA_DESENHAR_FIO equ $8093
              else
KID_ANIMAIS_DESENHAR equ $807E
KID_ARANHA_DESENHAR_FIO equ $8081
              endc
; Identifica a aranha para os visualizadores que chamam o pintor genérico.
linhas_aranha equ KID_ANIMAIS_DESENHAR
linhas_jacares_lago_sg24 equ KID_ANIMAIS_DESENHAR
kid_fps_decorridos equ $03C3
kid_fps_pendente equ $03C4
kid_peixe_liberto equ $03C5
kid_demo_modo  equ $0378
kid_joystick   equ $031F
kid_fase_paineis equ $0357
kid_codigo     equ $0370
kid_menu_teclado equ $0373
kid_menu_neutro equ $03C6
kid_entrada_teste equ $036E
kid_enter_estado equ $036F
KID_TESTES     equ 9
              endc

              org $4000
              jmp inicio
              ifdef KID_AUDIO
              ; O menu na RAM alta usa o mesmo desenhista de tesouros.
              jmp kid_pintar_tesouro
              jmp kid_joystick_botao
              jmp ler_teclado
              jmp kid_teclado_menu
              jmp kid_teclado_menu_musica ; $400F: instruções, com IRQ de áudio
              ifdef KID_STACK_SPRITES
              jmp kid_restaurar_4x32 ; $4012: restauração compartilhada com os inimigos
              endc
              endc

; teclado.asm
; Entrada de jogo para o teclado do CoCo 1/2.
; Chame uma vez por quadro com X apontando para um byte de estado
; (zerado no início) e B com a coluna a restaurar, normalmente $7F.
; Retorna A = teclas mantidas, B = teclas recém pressionadas.
; Usa a PIA do teclado inicializada pelo Color BASIC.

TECLA_ESPACO   equ 1
TECLA_ESQUERDA equ 2
TECLA_DIREITA  equ 4
TECLA_BAIXO    equ 8
TECLA_CIMA     equ 16
TECLA_SHIFT    equ $20
TECLA_D        equ $40
TECLA_I        equ $80
TECLADO_LINHAS equ $FF00
TECLADO_COLUNAS equ $FF02
TECLADO_CONTROLE_COLUNAS equ $FF03

ler_controles:
              pshs cc,b
              orcc #$50
              ifdef KID_FPS
              jsr KID_TECLADO_JOGO
              else
              bsr ler_teclado
              endc
              bita #TECLA_SHIFT
              beq controles_sem_shift
              eora #TECLA_SHIFT+TECLA_ESPACO
              ora #TECLA_ESPACO
controles_sem_shift:
              ifdef KID_AUDIO
              jsr kid_joystick_botao
              tst <kid_joystick
              beq guardar_controles
              jsr KID_JOYSTICK_EIXOS
guardar_controles:
              endc
              ldb 1,s
              stb TECLADO_COLUNAS
              puls cc,b
              tfr a,b
              eorb ,x
              sta ,x
              andb ,x
              rts

ler_teclado:
              ; Setas e Espaço fecham a mesma linha. Ative somente a
              ; saída da coluna testada, em nível baixo. Nas demais,
              ; os pull-ups definem o nível sem disputar com a saída.
              ldb TECLADO_CONTROLE_COLUNAS
              pshs b
              andb #$FB
              stb TECLADO_CONTROLE_COLUNAS
              ldb TECLADO_COLUNAS    ; DDRB
              pshs b
              clrb
              stb TECLADO_COLUNAS    ; todas em alta impedância
              ldb 1,s
              stb TECLADO_CONTROLE_COLUNAS
              clrb
              stb TECLADO_COLUNAS    ; latch de saída, com DDRB ainda zerado
              ldb 1,s
              andb #$FB
              stb TECLADO_CONTROLE_COLUNAS
              clra
              ldb #$80
              stb TECLADO_COLUNAS
              nop
              nop
              ldb TECLADO_LINHAS
              bitb #$40
              bne ler_espaco
              ora #TECLA_SHIFT
ler_espaco:
              bitb #$08
              bne ler_esquerda
              ora #TECLA_ESPACO
ler_esquerda:
              ldb #$20
              stb TECLADO_COLUNAS
              nop
              nop
              ldb TECLADO_LINHAS
              bitb #$08
              bne ler_direita
              ora #TECLA_ESQUERDA
ler_direita:
              ldb #$40
              stb TECLADO_COLUNAS
              nop
              nop
              ldb TECLADO_LINHAS
              bitb #$08
              bne ler_baixo
              ora #TECLA_DIREITA
ler_baixo:
              ldb #$10
              stb TECLADO_COLUNAS
              nop
              nop
              ldb TECLADO_LINHAS
              bitb #$08
              ifdef TESTE_KID
              bne ler_cima
              ora #TECLA_BAIXO
ler_cima:
              ldb #$08
              stb TECLADO_COLUNAS
              nop
              nop
              ldb TECLADO_LINHAS
              bitb #$08
              bne teclado_lido
              ora #TECLA_CIMA
              else
              bne teclado_lido
              ora #TECLA_BAIXO
              endc
teclado_lido:
              ldb 1,s
              stb TECLADO_CONTROLE_COLUNAS
              ldb #$7F
              stb TECLADO_COLUNAS
              ldb 1,s
              andb #$FB
              stb TECLADO_CONTROLE_COLUNAS
              puls b
              stb TECLADO_COLUNAS
              puls b
              stb TECLADO_CONTROLE_COLUNAS
              rts

              ifdef KID_AUDIO
; Nenhuma coluna baixa: as linhas 0 e 1 indicam apenas os botões.
; Memorize a porta usada. Com os dois acionados, priorize a direita.
kid_joystick_botao:
              ldb #$FF
              stb TECLADO_COLUNAS
              ldb TECLADO_LINHAS
              comb
              andb #3
              beq kid_joystick_sem_botao
              stb <kid_joystick
              ora #TECLA_ESPACO
kid_joystick_sem_botao:
              rts

; O bit 5 distingue o Espaço físico do botão do joystick para o cheat.
kid_teclado_menu:
              pshs cc
              orcc #$50
              bsr kid_teclado_menu_musica
              puls cc,pc
kid_teclado_menu_musica:
              ; Termine a varredura principal dentro do campo, mesmo com áudio.
              pshs cc
              orcc #$50
              jsr ler_teclado
              puls cc
              ; As leituras restantes de teclas podem ser interrompidas.
              anda #$DF          ; Shift é o pulo durante a partida.
              bita #TECLA_ESPACO
              beq kid_menu_ler_d
              ora #$20
kid_menu_ler_d:
              ldb #$EF
              stb TECLADO_COLUNAS
              ldb TECLADO_LINHAS
              bitb #1
              bne kid_menu_ler_i
              ora #TECLA_D
kid_menu_ler_i:
              ldb #$FD
              stb TECLADO_COLUNAS
              ldb TECLADO_LINHAS
              bitb #2
              bne kid_menu_ler_botao
              ora #TECLA_I
kid_menu_ler_botao:
              tsta
              beq kid_menu_sem_teclado
              ldb #1
              stb <kid_menu_teclado
kid_menu_sem_teclado:
              bsr kid_joystick_botao
              tstb
              beq kid_menu_eixos
              clr <kid_menu_teclado
              anda #$3F           ; os botões também baixam as linhas de D e I
kid_menu_eixos:
              bita #30
              bne kid_menu_restaurar_coluna
              tst <kid_menu_teclado
              bne kid_menu_restaurar_coluna
              pshs cc
              orcc #$50            ; só o ADC compartilha o DAC com a IRQ
              jsr KID_JOYSTICK_EIXOS
              puls cc
              tst <kid_menu_neutro
              bne kid_menu_restaurar_coluna
              bita #30
              beq kid_menu_joystick_neutro
              anda #$E1          ; aguarda eixos centrados antes de aceitar direções
              bra kid_menu_restaurar_coluna
kid_menu_joystick_neutro:
              inc <kid_menu_neutro
kid_menu_restaurar_coluna:
              ldb #$7F
              stb TECLADO_COLUNAS
              rts

kid_ler_enter:
              pshs cc
              orcc #$50
              ldb #$FE
              stb TECLADO_COLUNAS
              lda TECLADO_LINHAS
              ldb #$7F
              stb TECLADO_COLUNAS
              puls cc,pc
              endc


inicio:
              orcc #$50
              ifdef KID_AUDIO
              lds #$3E00           ; preserve a página preta acima da pilha
              clr kid_entrada_teste
              clr kid_enter_estado
              jsr $804E
              else
              lds #$4000
              ifdef TESTE_KID
              lda #3
              tfr a,dp
              endc
              endc
              clr estado_teclas
              ldd #1
              std sala
              clr pagina_visivel
              clr fase_sala
              clr fase_caveira
              clr fase_elevador
              jsr expandir_ondas
              ifdef TESTE_KID
              jsr kid_nova_partida
              clr kid_campos
              clr kid_mensagem
              endc
              ldd #quantidade_salas+1
              std limite_salas
              ldx #PAGINA_A
              ldu #FIM_A
              jsr limpar
              ifdef KID_AUDIO
              jsr KID_MENU
              tst <kid_peixe_liberto
              beq kid_menu_saiu
              lda muros_peixe_089
              anda #$FC
              sta muros_peixe_089
kid_menu_saiu:
              lds #$4000
              lda #TECLA_ESPACO
              sta estado_teclas
              else
              lda #$36
              sta PIA_CAMPO
              sta $FFC0
              sta $FFC3
              sta $FFC5
              sta $FFC6
              sta $FFC9
              sta $FFCA
              sta $FFCC
              sta $FFCE
              sta $FFD0
              sta $FFD2
              lda VDG_MODO
              anda #7
              sta VDG_MODO
              endc

atualizar:
              ldx #PAGINA_B
              ldu #FIM_B
              tst pagina_visivel
              beq preparar_pagina
              ldx #PAGINA_A
              ldu #FIM_A
preparar_pagina:
              ifdef TESTE_KID
              jsr kid_renderizar_quadro
              else
              pshs x
              jsr limpar
              ; Os 314 registros sao contiguos. U = base + 10 * sala.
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
              puls x
              jsr renderizar_sala
              jsr mostrar_numero
              jsr tesouro
              jsr elevador
              endc
              ifdef TESTE_KID
              jsr kid_sincronizar
              else
              bsr sincronizar
              endc
              tst pagina_visivel
              bne exibir_a
              sta $FFCF
              inc pagina_visivel
              bra aguardar_pagina
exibir_a:
              sta $FFCE
              clr pagina_visivel
aguardar_pagina:
              ifdef TESTE_KID
              ; O SAM so recarrega o endereco no proximo FS. A pagina
              ; anterior so fica livre para desenho depois dessa borda.
              ifdef KID_FPS
              else
              lda TECLADO_COLUNAS
              endc
              jsr esperar_campo
              clr kid_campos
              else
              bsr esperar_campo
              endc
entradas:
              ifdef TESTE_KID
              ifdef KID_AUDIO
              ifdef KID_FPS
              jsr KID_FPS_QUADRO
              endc
              ldd sala
              cmpd #313
              lbeq KID_FINAL
              jsr KID_CHEAT_SAIR
              lda <kid_demo_modo
              cmpa #1
              beq kid_demo_interrompivel
              cmpa #4
              bne kid_entrada_passo
kid_demo_interrompivel:
              jsr KID_MENU_EVENTO
              bita #TECLA_I
              lbne kid_demo_menu
              bita #TECLA_ESPACO
              lbne kid_demo_jogo_real
kid_entrada_passo:
              lda <kid_codigo
              cmpa #KID_TESTES
              bne kid_sem_enter
              tst kid_mensagem
              bne kid_sem_enter
              jsr kid_ler_enter
              anda #$40
              cmpa <kid_enter_estado
              beq kid_sem_enter
              sta <kid_enter_estado
              bne kid_sem_enter   ; linha alta: tecla solta
              jsr kid_pular_sala
              inc fase_sala
              bra atualizar
kid_sem_enter:
              lda kid_subquadro
              beq kid_passo_completo
              cmpa #2
              bne kid_terminar_meio_passo
              jsr kid_trocar_sala
              inc fase_sala
kid_terminar_meio_passo:
              clr kid_subquadro
              clr kid_meio
              jmp atualizar
kid_passo_completo:
              lda kid_mensagem
              cmpa #2
              beq kid_demo_menu
              tsta
              bne kid_demo_fim_visivel
              tst kid_morte
              beq kid_passo_vivo
              clra
              clrb
              jsr kid_atualizar
              tst kid_morte
              lbne atualizar
              tst kid_mensagem
              lbne atualizar
              inc fase_sala
              jmp atualizar
kid_passo_vivo:
              jsr kid_ler_movimento
              lda kid_demo_modo
              cmpa #3
              beq kid_demo_menu
              tst kid_morte
              bne kid_meio_passo_armar
              tst kid_mensagem
              lbne atualizar
              jsr KID_AVANCAR_CORDA
              jsr KID_INIMIGOS_AVANCAR
              bra kid_fim_passo_visual
kid_demo_fim_visivel:
              tst kid_demo_modo
              lbeq atualizar
              lda kid_mensagem_linhas
              cmpa #40
              beq kid_demo_menu
              jmp atualizar
kid_demo_menu:
              jmp inicio
              else
              tst kid_meio
              beq kid_fim_passo_visual
              clr kid_meio
              inc kid_subquadro
              bra atualizar
              endc
kid_fim_passo_visual:
              clr kid_subquadro
              jsr kid_avancar_piso
              ifdef KID_AUDIO
              tst kid_saida
              beq kid_trocar_sala_agora
              lda #2
              sta kid_subquadro
              inc fase_sala
              jmp atualizar
kid_trocar_sala_agora:
              endc
              jsr kid_trocar_sala
              inc fase_sala
              ifdef KID_AUDIO
kid_meio_passo_armar:
              ifdef KID_RITMO_ZX81
              ; Keep the original logical phase increment; only the
              ; interpolated SG24 presentation is omitted.
              clr kid_meio
              else
              inc kid_subquadro
              endc
              endc
              jmp atualizar
              ifdef KID_AUDIO
kid_demo_jogo_real:
              clr kid_demo_modo
              clr kid_mensagem
              lda #TECLA_ESPACO
              sta estado_teclas
              jsr KID_RELOGIO_INICIAR
              ldd #1
              std sala
              jsr kid_nova_partida
              clr fase_sala
              clr fase_caveira
              clr fase_elevador
              jmp atualizar
              endc
              else
              ldx #estado_teclas
              ldb #$7F
              jsr ler_controles
              bitb #TECLA_BAIXO
              bne primeira_sala
              bitb #TECLA_ESQUERDA
              bne anterior
              bitb #TECLA_DIREITA+TECLA_ESPACO
              beq proxima_leitura
              ldd sala
              addd #1
              cmpd limite_salas
              bcs mudar_sala
              ldd #0
              bra mudar_sala
primeira_sala:
              ldd #1
mudar_sala:
              std sala
              clr fase_sala
              clr fase_caveira
              clr fase_elevador
              jmp atualizar
anterior:
              ldd sala
              bne voltar_sala
              ldd limite_salas
voltar_sala:
              subd #1
              bra mudar_sala
proxima_leitura:
              inc fase_sala
              jmp atualizar
              endc

sincronizar:
              lda TECLADO_COLUNAS
              ifdef KID_FPS
esperar_campo equ KID_FPS_ESPERAR
              jmp KID_FPS_ESPERAR
              else
esperar_campo:
              tst PIA_CAMPO
              bpl esperar_campo
              lda TECLADO_COLUNAS
              ifdef KID_AUDIO
              jmp KID_EFEITOS_CAMPO
              else
              rts
              endc

              endc

limpar:
              ifdef TESTE_KID
              pshs x
              ldd #$8080
              tfr d,x
              tfr d,y
kid_limpar_bloco:
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              cmpu ,s
              bne kid_limpar_bloco
              leas 2,s
              rts
              else
              ldd #$8080
limpar_par:
              std ,x++
              pshs u
              cmpx ,s++
              bne limpar_par
              rts
              endc


; renderizar_sala_sg24.asm
; X = destino, A = cor SG24, B = largura em bytes, Y = altura em linhas.
retangulo:
              ifdef TESTE_KID
              cmpb #32
              bne retangulo_estreito
              jmp kid_retangulo_largo
retangulo_estreito:
              endc
              pshs x,b
retangulo_pixel:
              sta ,x+
              decb
              bne retangulo_pixel
              puls b,x
              leax 32,x
              leay -1,y
              bne retangulo
              rts

; X aponta para a página oculta limpa, U para o registro de dez bytes.
; As tabelas de arte contêm máscaras próprias, sem copiar glifos do ZX81.
renderizar_sala:
              stx pagina_oculta
              stu registro
              ifdef TESTE_KID
              jsr kid_preparar_cenario
              endc
              bsr ceu
renderizar_sala_elementos:
              bsr lago
              ifdef KID_AUDIO
              jsr kid_contar_campo   ; atende o audio antes dos demais objetos
              endc
              jsr piso
              jsr paredes
              jsr corda
              jsr obstaculos
              jsr abrir_vao_elevador
              ifdef TESTE_KID
              ifdef KID_AUDIO
              jsr jacares_do_lago
              else
              jsr kid_jacares_017
              endc
              jsr aranhas
              jmp caveira_grande
              else
              jsr jacares_do_lago
              jsr carapeba
              jsr aranhas
              jsr caveira_grande
              jmp marcadores
              endc

  ceu:
      ifdef KID_AUDIO
      clrb
      bra ceu_preparar
  ceu_atualizar:
      ldb #1
  ceu_preparar:
      endc
      ldu registro
      ldx pagina_oculta
      ldy #desenhar_topo_sg24
      ifdef KID_AUDIO
      jmp KID_CENARIO
      else
      lda 4,u
      bita #$C0
      beq ceu_sem_topo
      jmp desenhar_topo_sg24
  ceu_sem_topo:
      rts
      endc

lago:
              ldu registro
              lda 3,u
              bita #$80
              bne lago_presente
              rts
lago_presente:
              ldx pagina_oculta
              leax 3328,x          ; referencia superior: linha 104
              ldy #72
              bita #$20
              beq cor_lago
              leax 768,x           ; referencia inferior: linha 128
              ldy #48
cor_lago:
              ifdef TESTE_KID
              lda #104
              cmpy #72
              beq lago_guardar_superficie
              lda #128
lago_guardar_superficie:
              sta kid_agua_y
              lda 3,u
              tst kid_so_ondas
              beq altura_lago_pronta
              ldy #14              ; maior deslocamento (6) + altura da onda (8)
              ifdef KID_AUDIO
              bita #$20
              bne altura_lago_pronta
              ldb 7,u
              bitb #3
              beq altura_lago_pronta
              ldy #24              ; recompõe a água até a base dos jacarés
              endc
altura_lago_pronta:
              endc
              bita #$40
              beq cor_lago_ciana
              lda #$A0
              bra cor_lago_pronta
cor_lago_ciana:
              lda #$D0
cor_lago_pronta:
              sta cor_onda
              pshs y               ; altura ate a faixa do rodape
              lda fase_sala
              ifdef KID_AUDIO
              lsra                 ; muda a onda a cada dois passos logicos
              endc
              anda #15
              pshs a
              lsra
              ldu #oscilacao_onda
              lda a,u
              pshs a               ; deslocamento vertical
              ldb #32
              mul
              leax d,x
              ldb 1,s
              negb
              andb #15
              lsrb
              stb fase_onda
              ldu #onda_sg24_par
              bcc onda_lut_pronta
              ldu #onda_sg24_impar
onda_lut_pronta:
              ldy #8
onda_linha:
              ldb fase_onda
onda_coluna:
              lda b,u
              ora cor_onda
              sta ,x
              sta 8,x
              sta 16,x
              sta 24,x
              leax 1,x
              incb
              andb #7
              cmpb fase_onda
              bne onda_coluna
              leax 24,x
              leau 8,u
              leay -1,y
              bne onda_linha
              ldd 2,s
              subb ,s
              subb #8
              tfr d,y
              leas 4,s
              ifdef TESTE_KID
              leay ,y
              beq onda_fim
              endc
              lda cor_onda
              ora #$0F
              ldb #32
              jmp retangulo
              ifdef TESTE_KID
onda_fim:
              rts
              endc

; Uma senoide em meios caracteres, com duas tabelas de alinhamento.
; A fase desloca a onda 4 pixels e move o nivel de -2 a +2 linhas.
oscilacao_onda:
    fcb $04,$05,$06,$05,$04,$03,$02,$03
; Descompacta as duas LUTs uma vez, na area apos a segunda pagina SG24.
expandir_ondas:
              ldx #onda_sg24_par
              ldu #ondas_compactadas
expandir_onda_byte:
              lda ,u+
              ldb #4
              pshs b
expandir_onda_celula:
              clrb
              lsla
              bcc expandir_onda_direita
              orb #$0A
expandir_onda_direita:
              lsla
              bcc expandir_onda_gravar
              orb #$05
expandir_onda_gravar:
              stb ,x+
              dec ,s
              bne expandir_onda_celula
              leas 1,s
              cmpx #onda_sg24_impar+64
              bne expandir_onda_byte
              rts
ondas_compactadas:
    fcb $00,$1C,$00,$3E,$00,$7F,$00,$7F,$80,$FF,$80,$FF,$C1,$FF,$E3,$FF
    fcb $00,$38,$00,$7C,$00,$FE,$00,$FE,$01,$FF,$01,$FF,$83,$FF,$C7,$FF

; Os tres arranjos usam as ancoras da faixa aquatica.
jacares_do_lago:
              ldu registro
              ldb 7,u
              andb #3
              beq sem_jacares
              pshs b
              decb
              lslb
              ldy #jacares_ancoras
              ldy b,y
jacares_proximo:
              ldx pagina_oculta
              leax 3072,x          ; topo em y=96, base do quadro em y=128
              ldb ,y+
              abx
              pshs y
              ifdef KID_AUDIO
              jsr kid_fase_jacare
              else
              lda fase_sala
              endc
              bita #4
              beq jacare_fecha
              ldu #jacare_lago_aberto
              bra jacare_pose_pronta
jacare_fecha:
              ldu #jacare_lago_fechado
jacare_pose_pronta:
              ifdef KID_AUDIO
              jsr KID_ANIMAIS_DESENHAR
              jsr kid_contar_campo
              else
              ldb #5
              ldy #linhas_jacares_lago_sg24
              jsr compor_sprite_grupos
              endc
              puls y
              dec ,s
              bne jacares_proximo
              leas 1,s
sem_jacares:
              rts
jacares_ancoras:
              fdb jacares_um,jacares_dois,jacares_tres
jacares_um:
              fcb 14
jacares_dois:
              fcb 9,18
jacares_tres:
              fcb 6,14,22

piso:
              ldu registro
              lda #$8F             ; bit 7 limpo: piso cinza em verde
              ldb 6,u
              bpl guardar_cor
              lda #$DF             ; bit 7 ligado: piso solido em ciano
guardar_cor:
              sta cor_piso
              andb #$7F
              bne piso_mascara
              bra piso_buraco_movel
piso_mascara:
              clra
              lslb
              rola
              lslb
              rola
              ldx #mascaras_piso
              leax d,x
              cmpx #fim_mascaras_piso
              bcs mascara_valida
              ldx #mascaras_piso    ; padrao basico para indices sem arte
mascara_valida:
              ifdef KID_AUDIO
              lda fase_sala
              jsr KID_GIRAR_PISO
              endc
              ifdef TESTE_KID
              stx kid_mascara_piso
              endc
              tfr x,u
              ldx pagina_oculta
              leax 3328,x
              ldb #4
grupo_piso:
              lda ,u+
              pshs b
              ldb #8
celula_piso:
              lsla
              bcc espaco_piso
              ifdef KID_FPS
              pshs a
              lda cor_piso
              jsr KID_PISO_COLUNA
              puls a
              else
              pshs a,b,u,x
              lda cor_piso
              ldb #1
              ldy #ALTURA_PISO_SUPERIOR
              jsr retangulo
              puls x,u,b,a
              endc
espaco_piso:
              leax 1,x
              decb
              bne celula_piso
              puls b
              decb
              bne grupo_piso
              rts

; Indice zero: duas bordas que se afastam e voltam em torno do centro.
; As colunas abertas conservam o fundo ja desenhado.
piso_buraco_movel:
              ifdef TESTE_KID
              ldb kid_fase_piso
              ldx #kid_larguras_piso
              ldb b,x
              stb kid_metade_piso
              else
              ldb fase_sala
              andb #15
              cmpb #9
              bcs piso_fase_pronta
              negb
              addb #16
piso_fase_pronta:
              pshs b
              lda #16
              suba ,s+
              tfr a,b
              endc
              pshs b
              ldx pagina_oculta
              leax 3328,x
              lda cor_piso
              ldy #ALTURA_PISO_SUPERIOR
              jsr retangulo
              ldx pagina_oculta
              leax 3328,x
              ldb ,s
              negb
              addb #32
              abx
              puls b
              lda cor_piso
              ldy #ALTURA_PISO_SUPERIOR
              jmp retangulo

paredes:
              ldx #posicoes_paredes
              ldu registro
              ldb 5,u
              andb #$0F
              lslb
              lslb
              lslb
              lslb
              stb mascara_parede
proxima_parede:
              ldd ,x++
              pshs x
              ldx pagina_oculta
              leax d,x
              ldb mascara_parede
              lslb
              stb mascara_parede
              bcc pular_parede
              bsr desenhar_muro
pular_parede:
              puls x
              cmpx #fim_posicoes ; fixed nonempty table of four positions
              bne proxima_parede
fim_paredes:
              rts

; Cinco fiadas de oito linhas, com quatro linhas vazias entre elas.
; Oito segmentos de quatro pixels por linha; juntas desencontradas.
desenhar_muro:
              leax 128,x
              ldy #5
muro_fiada:
              tfr y,d
              andb #1
              lslb
              lslb
              lslb
              ldu #perfil_muro
              leau b,u
              pshs y
              ldy #4
muro_par:
              ldd ,u
              std ,x
              ldd 2,u
              std 2,x
              ldd 4,u
              std 32,x
              ldd 6,u
              std 34,x
              leax 64,x
              leay -1,y
              bne muro_par
              puls y
              leax 128,x
              leay -1,y
              bne muro_fiada
              rts
perfil_muro:
              fcb $FA,$FF,$FA,$FA,$BA,$BF,$BA,$BA
              fcb $FF,$FA,$FF,$FA,$BF,$BA,$BF,$BA

corda:
              ldu registro
              lda 7,u
              bita #4
              beq sem_corda
              lda fase_sala
              ifdef TESTE_KID
              ifdef KID_AUDIO
              clr corda_espelho
              jsr KID_FORMA_CORDA
              bra corda_preparar_desenho
              else
              tfr a,b
              andb #16
              stb corda_espelho
              anda #15
              lsla
              ldy #kid_corda_poses
              endc
              else
              lsra
              anda #15
              tfr a,b
              andb #8
              stb corda_espelho
              anda #7
              lsla
              ldy #poses_corda
              endc
              ldu a,y
corda_preparar_desenho:
              ldx pagina_oculta
              ldd #$F5FA
              ifdef TESTE_KID
              jsr kid_guardar_ancora_corda
              endc
              std 15,x             ; ponto fixo no centro exato
              leax 32,x
corda_segmento:
              ldb ,u+
              cmpb #$FF
              ifdef TESTE_KID
              bne corda_segmento_presente
              jmp kid_fim_corda
corda_segmento_presente:
              else
              beq sem_corda
              endc
              tst corda_espelho
              beq corda_coluna
              negb
              addb #63
corda_coluna:
              lsrb
              ifdef TESTE_KID
              stb kid_corda_x
              endc
              abx
              lda #$FA
              bcc corda_traco
              lda #$F5
corda_traco:
              pshs a
              clra
              ldb ,u+
              tfr d,y
              puls a
              ldb #1
              ifdef TESTE_KID
              jsr kid_pintar_segmento_corda
              else
              jsr retangulo
              endc
              tfr x,d
              andb #$E0           ; volta a coluna zero da proxima linha
              tfr d,x
              bra corda_segmento
sem_corda:
              rts

; Arcos originais amostrados em linhas SG24 de 4 x 1. Cada grupo
; guarda a meia coluna absoluta e a quantidade de linhas iguais.
              ifdef KID_AUDIO
              else
poses_corda:
    fdb corda_arco_0,corda_arco_8,corda_arco_15,corda_arco_19,corda_arco_21,corda_arco_19,corda_arco_15,corda_arco_8
corda_arco_0:
    fcb $20,$47,$FF
corda_arco_8:
    fcb $20,$11,$21,$0D,$22,$09,$23,$07,$24,$07,$25,$05,$26,$05,$27,$05
    fcb $28,$03,$FF
corda_arco_15:
    fcb $20,$0C,$21,$0A,$22,$06,$23,$06,$24,$04,$25,$04,$26,$04,$27,$04
    fcb $28,$03,$29,$03,$2A,$03,$2B,$03,$2C,$02,$2D,$03,$2E,$02,$2F,$02
    fcb $FF
corda_arco_19:
    fcb $20,$0B,$21,$08,$22,$06,$23,$05,$24,$04,$25,$04,$26,$03,$27,$03
    fcb $28,$03,$29,$03,$2A,$02,$2B,$03,$2C,$02,$2D,$02,$2E,$03,$2F,$02
    fcb $30,$02,$31,$02,$32,$02,$33,$01,$FF
corda_arco_21:
    fcb $20,$0A,$21,$08,$22,$06,$23,$04,$24,$04,$25,$04,$26,$03,$27,$03
    fcb $28,$03,$29,$02,$2A,$03,$2B,$02,$2C,$02,$2D,$02,$2E,$02,$2F,$02
    fcb $30,$02,$31,$02,$32,$02,$33,$02,$34,$02,$35,$01,$FF

              endc

; Abra a passagem apenas na altura do piso superior.
abrir_vao_elevador:
              ldu registro
              lda 5,u
              bita #$20
              beq sem_vao_elevador
              ldx pagina_oculta
              leax 3342,x          ; linha 104, coluna 14
              lda #$80
              ldb #3
              ldy #ALTURA_PISO_SUPERIOR
              jmp retangulo
sem_vao_elevador:
              rts

elevador:
              ldu registro
              lda 5,u
              bita #$20
              beq sem_elevador
              pshs a               ; bit 4 escolhe o extremo inicial
              lda fase_elevador
              ifdef TESTE_KID
              ifdef KID_AUDIO
              else
              tst kid_elevador_ativo
              beq elevador_sentido
              cmpa #18
              bcc elevador_sentido
              inc fase_elevador
              inca
              endc
              else
              tfr a,b
              incb
              cmpb #36
              bcs elevador_fase_pronta
              clrb
elevador_fase_pronta:
              stb fase_elevador    ; ciclo de 18 passos em cada sentido
              cmpa #19
              bcs elevador_sentido
              nega
              adda #36
              endc
elevador_sentido:
              puls b
              bitb #$10
              beq elevador_posicao
              nega
              adda #18
elevador_posicao:
              ifdef TESTE_KID
              tfr a,b
              lslb
              lslb
              addb #104
              stb kid_elevador_y
              endc
              ldy #8
              cmpa #18
              bne elevador_altura_pronta
              leay -4,y            ; no fundo, para antes do texto
elevador_altura_pronta:
              ldb #128             ; quatro linhas de 32 bytes por passo
              mul
              ldx pagina_oculta
              leax 3342,x          ; linha 104, coluna 14
              leax d,x
              lda #$9F
              ldb #3
              jsr retangulo
              leax 1,x             ; centro, logo abaixo da plataforma
              ldd pagina_oculta
              addd #5647           ; fim da haste: linha 176, coluna 15
              pshs a,b
elevador_haste:
              cmpx ,s
              bcc elevador_haste_pronta
              lda #$9F
              sta ,x
              lda #$FF
              sta 32,x
              leax 64,x
              bra elevador_haste
elevador_haste_pronta:
              leas 2,s
sem_elevador:
              rts

tesouro:
              ldu registro
              lda 3,u
              bita #$10
              bne sem_tesouro
              tfr a,b
              andb #7
              beq sem_tesouro
              ldx pagina_oculta
              bita #8
              bne tesouro_inferior
              leax 2202,x          ; linha 68, coluna 26
              bra selecionar_tesouro
tesouro_inferior:
              leax 4506,x          ; linha 140, coluna 26
selecionar_tesouro:
             ifdef KID_AUDIO
             cmpb #3
             bne kid_tesouro_alinhado
             leax 128,x           ; baú termina quatro linhas antes dos demais
kid_tesouro_alinhado:
             tfr b,a
kid_pintar_tesouro:
             deca
             lsla
             ldu #kid_tesouros_demo
             ldu a,u
             ldy #kid_tesouros_demo_linhas
kid_pintar_grupos_compilados:
             cmpy #KID_ANIMAIS_DESENHAR
             bne kid_pintar_tesouro_compilado
             jmp KID_ANIMAIS_DESENHAR
kid_pintar_tesouro_compilado:
             pshs y
kid_tesouro_demo_grupo:
             lda ,u+
             beq kid_pintar_grupos_fim
             pshs a
             clra
             ldb ,u+
             lslb
             rola
             ldy 1,s
             ldy d,y
kid_tesouro_demo_scan:
             jsr ,y
             leax 32,x
             dec ,s
             bne kid_tesouro_demo_scan
             leas 1,s
             bra kid_tesouro_demo_grupo
kid_pintar_grupos_fim:
             puls y,pc

             else
              decb
              lslb
              ldu #tesouros_sg24
              ldu b,u
              ldy #linhas_tesouros_sg24
              ldb #3
              bra compor_sprite_grupos
             endc
sem_tesouro:
              rts

; U = pares (repeticoes, indice), seguidos de 0.
; Y = dicionario de linhas SG24. B = largura. X = destino.
              ifdef KID_AUDIO
              else
compor_sprite_grupos:
              pshs b,y
sprite_grupo:
              lda ,u+
              beq sprite_grupos_fim
              pshs a
              lda ,u+
              ldb 1,s
              mul
              ldy 2,s
              leay d,y
sprite_grupo_linha:
              pshs x,y
              ldb 5,s
sprite_grupo_coluna:
              lda ,y+
              cmpa #$80
              beq sprite_grupo_transparente
              sta ,x
sprite_grupo_transparente:
              leax 1,x
              decb
              bne sprite_grupo_coluna
              puls x,y
              leax 32,x
              dec ,s
              bne sprite_grupo_linha
              leas 1,s
              bra sprite_grupo
sprite_grupos_fim:
              leas 3,s
              rts
              endc

obstaculos:
              ldu registro
              lda 7,u
              bita #$80
              beq obstaculo_painel
              ldx pagina_oculta
              leax 3333,x          ; linha 104, coluna 5
              ifdef TESTE_KID
              jsr kid_fase_piscante
              else
              lda fase_sala
              anda #7
              cmpa #6
              endc
              bcc buraco_piscante_aberto
              ldu #cores_piso_piscante
buraco_piscante_linha:
              lda ,u+
              ldb #22
              ldy #1
              jsr retangulo
              cmpu #cores_piso_piscante_fim
              bne buraco_piscante_linha
              bra obstaculo_painel
buraco_piscante_aberto:
              lda #$80
              ldb #22
              ldy #ALTURA_PISO_SUPERIOR
              jsr retangulo
obstaculo_painel:
              ldu registro
              lda 7,u
              bita #$40
              beq fim_obstaculos
              ldx pagina_oculta
              leax 1792+6,x        ; tres paredes: linha 56, coluna 6
              ldb #3
              bita #$10
              bne painel_altura
              leax 4,x             ; duas paredes comecam na coluna 10
              decb
painel_altura:
              bita #$20
              beq painel_fase
              leax 2304,x          ; faixa de baixo: linha 128
painel_fase:
              stb paineis_restantes
              ifdef KID_AUDIO
              ; Como no ZX81, a passagem so abre quando os paineis somem.
              lda <kid_fase_paineis
              cmpa #14
              bcc fim_obstaculos
              ; Each fixed 8x8 tile changes solid <-> hatched on the next
              ; presented page, including stationary/transition/death frames.
              ; Collision gates visibility; page selection controls this checkerboard.
              ; Primeira pagina apresentada ($2400): # # /  # / # #.
              ; Pagina seguinte ($0400):              # / # # /  #.
              lda pagina_oculta ; $0400 / $2400: page bit 5 becomes phase bit 2
              lsra
              lsra
              lsra
              anda #4
              else
              lda fase_sala
              lsra
              lsra
              lsra
              anda #3
              cmpa #2
              bcs fim_obstaculos
              lsla
              lsla
              endc
              sta fase_parede
proximo_painel:
              pshs x
              ldy #24
painel_par:
              tfr y,d
              decb
              eorb fase_parede
              bitb #4
              beq painel_alternado
              ldd #$EAEF
              std ,x
              lda #$EA
              sta 2,x
              ldd #$E5EF
              std 32,x
              lda #$E5
              bra painel_par_pronto
painel_alternado:
              ldd #$EFEA
              std ,x
              lda #$EF
              sta 2,x
              ldd #$EFE5
              std 32,x
              lda #$EF
painel_par_pronto:
              sta 34,x
              leax 64,x
              leay -1,y
              bne painel_par
              puls x
              leax 8,x
              dec paineis_restantes
              bne proximo_painel
fim_obstaculos:
              rts
cores_piso_piscante:
              fcb $8F,$DF,$9F,$BF  ; verde, ciano, amarelo, vermelho
cores_piso_piscante_fim:

              ifdef TESTE_KID
              else
carapeba:
              ldu registro
              lda 7,u
              bita #8
              beq sem_carapeba
              lda 3,u
              bita #$80
              beq sem_carapeba
              ldx pagina_oculta
              leax 4224,x          ; primeira linha visivel: 128 + 4
              bita #$20
              beq carapeba_fase
              leax 512,x           ; lago inferior: linha 144
carapeba_fase:
              lda fase_sala
              anda #31
              cmpa #16
              bcs carapeba_para_direita
              nega
              adda #31
              ldu #carapeba_esquerda
              bra carapeba_desenhar
carapeba_para_direita:
              ldu #carapeba_direita
carapeba_desenhar:
              tfr a,b
              addb #4
              abx
              bra carapeba_grupo
sem_carapeba:
              rts

; Cada grupo repete seus trechos por N linhas. O nibble alto e a
; coluna inicial. O baixo e o comprimento ou a meia celula do olho.
carapeba_grupo:
              lda ,u+
              beq sem_carapeba
              pshs a,u
carapeba_trecho:
              lda ,u+
              cmpa #$FF
              beq carapeba_avancar_linha
              tfr a,b
              lsrb
              lsrb
              lsrb
              lsrb
              leay b,x
              anda #15
              cmpa #6
              bcs carapeba_trecho_inteiro
              bne carapeba_olho_esquerdo
              ldb #$C5
              bra carapeba_meio_olho
carapeba_olho_esquerdo:
              ldb #$CA
carapeba_meio_olho:
              stb ,y
              bra carapeba_trecho
carapeba_trecho_inteiro:
              ldb #$CF
carapeba_celula:
              stb ,y+
              deca
              bne carapeba_celula
              bra carapeba_trecho
carapeba_avancar_linha:
              leax 32,x
              dec ,s
              beq carapeba_avancar_grupo
              ldu 1,s
              bra carapeba_trecho
carapeba_avancar_grupo:
              leas 3,s
              bra carapeba_grupo
              endc

aranhas:
              ldu registro
              lda 4,u
              bita #$C0
              bne sem_aranhas
              tfr a,b
              andb #$18
              beq sem_aranhas
              lsrb
              lsrb
              subb #2
              ldy #aranhas_ancoras
              ldy b,y
              anda #7
              lsla
              lsla
              lsla
              lsla
              lsla
              sta aranhas_alturas
              ldb ,y+
              stb paineis_restantes
              ifdef TESTE_KID
              stb kid_num_aranhas
              ldx #kid_aranha_posicoes
              stx kid_aranha_cursor
              endc
proxima_aranha:
              ldx pagina_oculta
              ldb ,y+
              abx
              pshs y
              ifdef KID_AUDIO
              tst kid_apagando_aranha
              bne kid_apagar_aranha
              ldb kid_subquadro
              tst kid_morte
              beq aranha_passo
              clrb
aranha_passo:
              jsr KID_ARANHA_PASSO
              else
              ifdef TESTE_KID
              jsr kid_fase_aranha
              else
              lda fase_sala
              endc
              anda #15
              ldu #curso_aranha
              lda a,u
              endc
              lsl aranhas_alturas
              bcc aranha_fio_pronto
              adda #72
aranha_fio_pronto:
              ifdef TESTE_KID
              jsr kid_registrar_aranha
              endc
              tfr a,b
              tstb
              beq aranha_corpo
              ifdef KID_AUDIO
              jsr KID_ARANHA_DESENHAR_FIO
              else
              clra
              tfr d,y
              lda #$C5
              ldb #1
              jsr retangulo
              endc
aranha_corpo:
              leax -3,x
              ifdef TESTE_KID
              jsr kid_fase_aranha
              else
              lda fase_sala
              endc
              ifdef KID_AUDIO
              bita #1
              else
              bita #4
              endc
              beq aranha_fecha
              ldu #aranha_pose_aberta
              bra aranha_pose_pronta
aranha_fecha:
              ldu #aranha_pose_fechada
aranha_pose_pronta:
              ifdef KID_AUDIO
              jsr KID_ANIMAIS_DESENHAR
              else
              ldb #7
              ldy #linhas_aranha
              jsr compor_sprite_grupos
              endc
aranha_proxima:
              puls y
              dec paineis_restantes
              bne proxima_aranha
sem_aranhas:
              rts
              ifdef KID_AUDIO
kid_apagar_aranha:
              leax -3,x
              ldy #104
              lsl aranhas_alturas
              bcc kid_apagar_aranha_corpo
              leay 72,y
kid_apagar_aranha_corpo:
              ldd #$8080
kid_apagar_aranha_linha:
              std ,x
              std 2,x
              std 4,x
              sta 6,x
              leax 32,x
              leay -1,y
              bne kid_apagar_aranha_linha
              bra aranha_proxima
kid_apagando_aranha:
              fcb 0
              endc
aranhas_ancoras:
              fdb aranhas_uma,aranhas_duas,aranhas_tres
aranhas_uma:
              fcb 1,15
aranhas_duas:
              fcb 2,9,22
aranhas_tres:
              fcb 3,6,16,26
              ifdef KID_AUDIO
              else
curso_aranha:
              fcb 0,2,7,14,24,34,41,46,48,46,41,34,24,14,7,2
              endc


; Desenha a caveira e o balao somente no modo de cena final.
caveira_grande:
              ldu registro
              lda 4,u
              anda #$DF
              cmpa #7
              beq caveira_presente
              rts
caveira_presente:
              ; O quadro seguinte comeca na proxima cor.
              ldb fase_caveira
              stb faixa_caveira
              jsr caveira_proxima_cor
              stb fase_caveira
              ldx pagina_oculta
              ldu #forma_caveira
              bsr caveira_desenhar_perfil
              ; A cor cobre parte do texto e da órbita. Reponha essas
              ; pequenas regiões antes de exibir a página.
              jsr caveira_desenhar_olho
              ldx pagina_oculta
              leax 402,x          ; texto da caveira: linha 12, coluna 18
              ldu #texto_caveira
              ldb #4
              ldy #3
              jsr cena_texto
              ldx pagina_oculta
              leax 385,x          ; texto do balao: linha 12, coluna 1
              ldu #texto_balao_final
              ldb #10
              ldy #4
              jmp cena_texto

caveira_desenhar_perfil:
              ldy #caveira_cobertura
              clr ,y
              clr 5,y
              clr 10,y
              clr 15,y
              clr 20,y
              clr 25,y
caveira_grupo:
              lda ,u+
              cmpa #$FF
              bne caveira_grupo_presente
              rts
caveira_grupo_presente:
              tfr a,b
              andb #3
              bne caveira_contagem_pronta
              ldb ,u+
caveira_contagem_pronta:
              pshs b             ; linhas a desenhar
              ldy #caveira_cobertura
              pshs x
              ldx #caveira_mascaras
              ldb #6
              pshs b
caveira_atualizar:
              lsla
              bcc caveira_mesmo_byte
              ldb ,u+
              stb ,y
              pshs a,b
              lsrb
              lsrb
              lsrb
              andb #30
              ldd b,x
              std 1,y
              ldb 1,s
              andb #15
              lslb
              ldd b,x
              std 3,y
              puls a,b
caveira_mesmo_byte:
              leay 5,y
              dec ,s
              bne caveira_atualizar
              leas 1,s
              puls x
caveira_linha:
              ldy #paleta_caveira
              ldb faixa_caveira
              ldb b,y
              pshs b
              ldy #caveira_cobertura
              ldb #6
              pshs b
caveira_byte:
              lda ,y+
              beq caveira_byte_vazio
              ldb ,s
              cmpb #4
              ldb 1,s
              bcs caveira_paleta_faixa
              ldb #$C0             ; borda bege do balao
caveira_paleta_faixa:
              cmpa #$FF
              bne caveira_byte_parcial
              orb #$0F              ; quatro celulas cheias em duas gravacoes
              tfr b,a
              std ,x++
              std ,x++
              bra caveira_pular_mascaras
caveira_byte_vazio:
              leax 4,x              ; preserva o fundo
caveira_pular_mascaras:
              leay 4,y
              bra caveira_proximo_byte
caveira_byte_parcial:
              pshs b
              ldd ,y++
              bsr caveira_pintar_par
              ldd ,y++
              bsr caveira_pintar_par
              leas 1,s
caveira_proximo_byte:
              dec ,s
              bne caveira_byte
              leas 2,s
              leax 8,x
              ldb faixa_caveira
              bsr caveira_proxima_cor ; avanca a cor a cada linha fisica
              stb faixa_caveira
              dec ,s
              bne caveira_linha
              leas 1,s
              jmp caveira_grupo

; D traz as duas máscaras expandidas. Zero preserva a célula de fundo.
caveira_pintar_par:
              tsta
              beq caveira_pintar_direita
              ora 2,s
              tstb
              beq caveira_pintar_esquerda
              orb 2,s
              std ,x++
              rts
caveira_pintar_esquerda:
              sta ,x
              leax 2,x
              rts
caveira_pintar_direita:
              tstb
              beq caveira_pular_par
              orb 2,s
              stb 1,x
caveira_pular_par:
              leax 2,x
              rts

caveira_mascaras:
              fdb $0000,$0005,$000A,$000F,$0500,$0505,$050A,$050F
              fdb $0A00,$0A05,$0A0A,$0A0F,$0F00,$0F05,$0F0A,$0F0F

; Duas celulas inteiramente vazias na orbita, da linha 32 a 43.
caveira_desenhar_olho:
              ldx pagina_oculta
              leax 1039,x           ; 32 * 32 + 15
              ldu #forma_olho
              ldy #12
caveira_linha_olho:
              ldd ,u++
              std ,x
              leax 32,x
              leay -1,y
              bne caveira_linha_olho
              rts

caveira_proxima_cor:
              incb
              cmpb #paleta_caveira_fim-paleta_caveira
              bcs caveira_cor_pronta
              clrb
caveira_cor_pronta:
              rts

paleta_caveira:
              fcb $80,$D0,$90,$F0,$B0  ; verde, ciano, amarelo, laranja, vermelho
paleta_caveira_fim:
forma_olho:
              fcb $C5,$80,$C5,$80          ; ponta superior da esclera
              fcb $CF,$CA,$CF,$CA,$CF,$CA
              fcb $CA,$CA,$CA,$CA          ; pupila preta de 4 x 2
              fcb $CF,$CA,$CF,$CA,$CF,$CA
              fcb $C5,$80,$C5,$80

; X = destino, U = texto, B = largura, Y = numero de linhas de texto.
cena_texto:
              pshs b,y
cena_texto_linha:
              ldy #12
cena_texto_repetir:
              pshs x,y,u
              ldb 6,s
              ifdef KID_FPS
              jsr KID_COPIAR_TEXTO
              else
cena_texto_byte:
              lda ,u+
              sta ,x+
              decb
              bne cena_texto_byte
              endc
              puls x,y,u
              leax 32,x
              leay -1,y
              bne cena_texto_repetir
              ldb ,s
              leau b,u
              dec 2,s
              bne cena_texto_linha
              leas 3,s
              rts
fase_caveira:
              fcb 0
fase_elevador:
              fcb 0
faixa_caveira:
              fcb 0
caveira_cobertura:
              ; Cada byte do perfil fica ao lado de suas quatro máscaras SG24.
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0


; O tipo no nibble baixo seleciona máscara e cor. O nibble alto
; indica a posição horizontal. Cada par tem sua própria faixa.
              ifdef TESTE_KID
              include "movimento_kid.inc"
              else
marcadores:
              ldu registro
              ldx pagina_oculta
              leax 2816,x          ; base superior: linha 104 menos 16
              lda ,u
              bsr marcador
              lda 1,u
              bsr marcador
              ldx pagina_oculta
              leax 5120,x          ; base inferior: linha 176 menos 16
              lda 8,u
              bsr marcador
              lda 9,u
              bra marcador
marcador:
              ; $00 e vazio. Tipo zero numa coluna nao nula seleciona o Kid.
              tsta
              beq sem_marcador
              tfr a,b
              anda #$0F
              pshs x,u
              lsrb
              lsrb
              lsrb
              lsrb
              lslb                 ; duas colunas por passo
              abx
              ldb #5
              mul
              ldu #ciclos_compilados
              leau d,u
              tst 2,u
              beq marcador_desenho_pronto
              ldd 3,u
              leax d,x
              lda fase_sala
ciclo_reduzir_fase:
              cmpa 2,u
              bcs ciclo_desenhar
              suba 2,u
              bra ciclo_reduzir_fase
ciclo_desenhar:
              ldu ,u
              tfr a,b
              clra
              ldb d,u
              lslb
              rola
              ldu #creature_pose_indices
              ldu d,u
              tfr x,d
              andb #31
              cmpb #30
              bne desenhar_criatura_direto
              bsr desenhar_criatura_na_borda
              bra marcador_desenho_pronto
desenhar_criatura_direto:
              jsr desenhar_pose_compilada
marcador_desenho_pronto:
              puls u,x
sem_marcador:
              rts

; Os tipos 00–15 cabem em quatro colunas e 32 linhas. Na coluna 30,
; alinhe as colunas 30,31,0,1 em uma area temporaria com passo de 32 bytes.
; A rotina compilada continua preservando o fundo nos bytes transparentes.
desenhar_criatura_na_borda:
              pshs x,u
              ldy #$1C00
              lda #32
              pshs a
sprite_borda_entrada:
              ldd ,x
              std ,y
              ldd -30,x
              std 2,y
              leax 32,x
              leay 32,y
              dec ,s
              bne sprite_borda_entrada
              leas 1,s
              ldx #$1C00
              jsr desenhar_pose_compilada
              puls x,u
              ldy #$1C00
              lda #32
              pshs a
sprite_borda_saida:
              ldd ,y
              std ,x
              ldd 2,y
              std -30,x
              leax 32,x
              leay 32,y
              dec ,s
              bne sprite_borda_saida
              leas 1,s
              rts

; O rodapé usa a fonte alfanumérica do VDG e mostra o numero da sala.
              endc
mostrar_numero:
              ldx pagina_oculta
              leax 5632,x          ; primeira linha da faixa inferior, y=176
              lda #$DF             ; faixa ciano do rodape SG24
              ldb #32
              ldy #4
              jsr retangulo
              ldd sala
              ldx #placar+20
              ldu #100
              bsr digito_decimal
              ldu #10
              bsr digito_decimal
              orb #$30
              stb ,x
              ldx pagina_oculta
              leax 5760,x
              ldu #placar
              ldb #32
              ldy #1
              ifdef KID_AUDIO
              lda <kid_codigo
              cmpa #KID_TESTES
              beq mostrar_infinitas
              endc
              jmp cena_texto

              ifdef KID_AUDIO
mostrar_infinitas:
              ldb #14
              jsr cena_texto
              leax -370,x          ; volte à primeira linha e avance 14 colunas
              ldu #placar+15
              ldb #8
              ldy #1
              jsr cena_texto
              leax -376,x          ; primeira linha, após o número da sala
              ldu #texto_infinitas
              ldb #10
              ldy #1
              jmp cena_texto
texto_infinitas:
              fcb $20,9,14,6,9,14,9,20,1,19
              endc

digito_decimal:
              pshs a
              lda #$30
              sta ,x
              puls a
              pshs u
subtrair_digito:
              cmpd ,s
              bcs fim_digito
              subd ,s
              inc ,x
              bra subtrair_digito
fim_digito:
              puls u
              leax 1,x
              rts

pagina_oculta:
              fdb 0
registro:
              fdb 0
corda_espelho:
              fcb 0
cor_onda:
              fcb 0
fase_onda:
              fcb 0
cor_piso:
              fcb 0
mascara_parede:
              fcb 0
fase_parede:
              fcb 0
aranhas_alturas:
              fcb 0
paineis_restantes:
              fcb 0
; PONTOS 000000  TELA 001  VIDAS 9
placar:
    fcb $10,$0F,$0E,$14,$0F,$13,$20,$30,$30,$30,$30,$30,$30,$20,$20,$14
    fcb $05,$0C,$01,$20,$30,$30,$31,$20,$20,$16,$09,$04,$01,$13,$20,$39



estado_teclas:
              fcb 0
sala:
              fdb 0
pagina_visivel:
              fcb 0
limite_salas:
              fdb 0
fase_sala:
              fcb 0


quantidade_salas equ 313
; O registro de previa 000 ocupa os dez bytes imediatamente antes de 001.
registro_previa_zero:
    fcb $00,$00,$00,$00,$40,$0A,$06,$00,$75,$00
registros:
    fcb $00,$00,$00,$00,$41,$00,$02,$00,$75,$00  
    fcb $00,$00,$00,$00,$42,$00,$03,$00,$75,$00  
    fcb $00,$00,$01,$00,$43,$00,$04,$00,$75,$00  
    fcb $D1,$00,$10,$00,$44,$00,$04,$00,$75,$00  
    fcb $00,$00,$01,$00,$45,$00,$05,$00,$71,$00  
    fcb $00,$00,$00,$01,$46,$00,$00,$00,$72,$00  
    fcb $00,$00,$01,$00,$00,$00,$06,$04,$72,$00  
    fcb $00,$00,$00,$A0,$00,$00,$06,$04,$00,$00  
    fcb $C2,$00,$10,$00,$47,$00,$07,$00,$71,$00  
    fcb $00,$00,$00,$A0,$48,$00,$88,$00,$00,$00  
    fcb $71,$00,$00,$02,$49,$00,$04,$00,$3D,$BD  
    fcb $00,$00,$00,$00,$4A,$26,$09,$00,$00,$00  
    fcb $3D,$BD,$01,$00,$4B,$00,$02,$00,$79,$00  
    fcb $72,$00,$01,$00,$4C,$00,$02,$00,$42,$C2  
    fcb $C4,$00,$00,$0B,$4D,$38,$09,$00,$00,$00  
    fcb $00,$00,$00,$00,$4E,$01,$8A,$00,$34,$94  
    fcb $00,$00,$00,$A0,$4F,$00,$0B,$02,$00,$00  
    fcb $35,$00,$10,$00,$70,$00,$0C,$00,$73,$00  
    fcb $00,$00,$00,$84,$00,$00,$86,$0C,$00,$00  
    fcb $D5,$00,$12,$00,$51,$00,$00,$00,$25,$05  
    fcb $00,$00,$00,$00,$08,$00,$02,$00,$44,$B4  
    fcb $82,$62,$21,$00,$72,$00,$07,$00,$62,$82  
    fcb $53,$D3,$11,$00,$53,$00,$8D,$00,$53,$D3  
    fcb $54,$D4,$10,$00,$54,$00,$08,$00,$7D,$00  
    fcb $72,$00,$30,$00,$55,$00,$04,$00,$B9,$D9  
    fcb $00,$00,$00,$E0,$76,$00,$0E,$00,$00,$00  
    fcb $3C,$8C,$03,$05,$57,$00,$02,$00,$5D,$AD  
    fcb $B2,$00,$AD,$00,$58,$00,$04,$00,$32,$00  
    fcb $4C,$AD,$00,$00,$59,$00,$00,$00,$4D,$AC  
    fcb $00,$00,$00,$00,$7A,$23,$09,$00,$00,$00  
    fcb $22,$72,$33,$00,$5B,$26,$09,$00,$93,$C3  
    fcb $0D,$ED,$07,$0E,$7C,$00,$0B,$00,$42,$00  
    fcb $6F,$8F,$00,$00,$5D,$00,$02,$00,$4F,$AF  
    fcb $00,$00,$00,$00,$16,$00,$01,$00,$00,$00  
    fcb $00,$00,$0D,$0F,$00,$00,$01,$00,$25,$00  
    fcb $43,$B3,$0D,$00,$5E,$00,$88,$00,$C2,$A1  
    fcb $39,$72,$00,$03,$65,$38,$09,$00,$AC,$D1  
    fcb $C5,$00,$A0,$00,$49,$31,$09,$00,$5D,$00  
    fcb $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$E0,$42,$00,$0F,$0B,$00,$00  
    fcb $00,$00,$00,$09,$00,$22,$90,$04,$B6,$00  
    fcb $00,$00,$00,$00,$00,$00,$82,$64,$00,$00  
    fcb $12,$32,$00,$00,$00,$30,$11,$04,$D4,$F4  
    fcb $00,$00,$00,$A0,$A4,$00,$0B,$80,$00,$00  
    fcb $00,$00,$01,$02,$48,$80,$92,$00,$6C,$8C  
    fcb $00,$00,$00,$00,$4B,$00,$13,$00,$77,$00  
    fcb $2C,$4C,$01,$04,$6D,$00,$14,$00,$77,$00  
    fcb $57,$D7,$AA,$00,$CE,$00,$02,$00,$87,$A7  
    fcb $52,$D2,$70,$C0,$80,$00,$15,$08,$00,$00  
    fcb $86,$B6,$00,$07,$00,$00,$16,$04,$1D,$3D  
    fcb $22,$89,$3D,$00,$6F,$20,$17,$00,$95,$00  
    fcb $04,$F4,$04,$00,$52,$00,$18,$00,$41,$C1  
    fcb $3B,$7B,$00,$00,$74,$3C,$19,$00,$AB,$DB  
    fcb $00,$00,$00,$00,$00,$31,$1A,$04,$1C,$5B  
    fcb $27,$D7,$30,$E0,$63,$00,$9B,$01,$00,$00  
    fcb $B2,$00,$FE,$00,$56,$00,$15,$00,$32,$00  
    fcb $98,$00,$A1,$05,$73,$00,$15,$00,$58,$88  
    fcb $00,$00,$00,$AB,$18,$00,$82,$00,$00,$00  
    fcb $5B,$9B,$00,$A0,$5A,$00,$80,$08,$00,$00  
    fcb $7A,$00,$10,$00,$55,$00,$0A,$00,$5A,$8A  
    fcb $00,$00,$00,$00,$19,$20,$1C,$00,$3A,$94  
    fcb $6E,$9E,$00,$00,$00,$00,$1D,$00,$6E,$9E  
    fcb $00,$00,$00,$0E,$05,$00,$01,$00,$00,$00  
    fcb $2E,$4E,$D9,$00,$77,$00,$1E,$00,$BA,$00  
    fcb $85,$65,$20,$00,$C6,$40,$1F,$70,$24,$DE  
    fcb $B2,$D2,$17,$00,$6C,$30,$01,$00,$B2,$D2  
    fcb $00,$00,$00,$00,$14,$31,$20,$00,$00,$00  
    fcb $7C,$00,$00,$A0,$DC,$40,$8F,$00,$76,$00  
    fcb $B4,$D4,$10,$00,$4A,$03,$09,$00,$63,$73  
    fcb $4D,$CD,$CE,$00,$79,$00,$02,$00,$2F,$4F  
    fcb $4B,$BF,$11,$00,$D8,$00,$A1,$00,$4E,$B1  
    fcb $00,$00,$00,$C0,$BD,$00,$21,$00,$00,$00  
    fcb $00,$00,$00,$03,$00,$00,$82,$00,$00,$00  
    fcb $55,$C5,$33,$00,$5E,$00,$22,$00,$1A,$8A  
    fcb $64,$E7,$1D,$00,$7B,$00,$05,$00,$0A,$38  
    fcb $00,$00,$00,$87,$00,$00,$23,$0C,$00,$00  
    fcb $D9,$00,$05,$00,$00,$00,$00,$04,$09,$29  
    fcb $32,$B2,$33,$00,$48,$40,$09,$00,$08,$E8  
    fcb $7B,$00,$06,$00,$89,$80,$04,$00,$1B,$0B  
    fcb $AE,$00,$00,$03,$50,$00,$A4,$00,$A1,$D1  
    fcb $27,$47,$54,$00,$71,$00,$25,$00,$23,$43  
    fcb $E4,$00,$00,$C0,$62,$00,$26,$08,$00,$00  
    fcb $A2,$00,$00,$01,$C1,$22,$89,$00,$32,$A7  
    fcb $00,$00,$00,$0A,$1C,$30,$01,$00,$9C,$AC  
    fcb $4A,$B8,$31,$00,$08,$00,$8B,$80,$62,$8C  
    fcb $00,$00,$0B,$00,$6E,$40,$27,$00,$E5,$C5  
    fcb $00,$00,$00,$00,$00,$30,$28,$04,$AD,$DD  
    fcb $6F,$9B,$00,$00,$56,$39,$29,$00,$4E,$84  
    fcb $00,$00,$0D,$00,$7E,$03,$19,$00,$3A,$00  
    fcb $B4,$D4,$90,$A9,$CC,$00,$8C,$00,$7F,$A1  
    fcb $00,$00,$00,$01,$00,$03,$21,$74,$5D,$9D  
    fcb $E5,$00,$33,$00,$85,$00,$95,$50,$E5,$00  
    fcb $00,$00,$03,$00,$4D,$00,$2A,$00,$78,$00  
    fcb $6E,$9E,$00,$00,$4F,$00,$00,$00,$6B,$96  
    fcb $22,$00,$EE,$00,$7D,$01,$00,$00,$0A,$3A  
    fcb $27,$00,$20,$A3,$44,$00,$02,$08,$00,$00  
    fcb $00,$00,$01,$00,$04,$26,$09,$00,$D3,$00  
    fcb $02,$00,$DF,$0E,$60,$00,$2B,$00,$93,$B2  
    fcb $34,$74,$00,$00,$41,$00,$AC,$70,$64,$A4  
    fcb $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  
    fcb $57,$A7,$00,$00,$1F,$00,$2D,$00,$00,$00  
    fcb $00,$00,$00,$04,$04,$38,$89,$00,$AC,$CD  
    fcb $9D,$BD,$00,$0C,$42,$04,$2E,$00,$1D,$4D  
    fcb $5C,$DC,$00,$00,$C5,$39,$09,$50,$2C,$4C  
    fcb $74,$AE,$00,$00,$00,$00,$AF,$04,$44,$54  
    fcb $53,$BF,$30,$00,$43,$22,$09,$00,$83,$93  
    fcb $00,$00,$00,$07,$67,$22,$09,$00,$DB,$00  
    fcb $32,$00,$A0,$00,$0C,$00,$12,$00,$B4,$E4  
    fcb $2D,$6D,$03,$0D,$44,$00,$B0,$00,$2D,$6D  
    fcb $05,$EC,$0D,$00,$10,$30,$31,$00,$38,$68  
    fcb $00,$00,$00,$A0,$00,$00,$32,$06,$61,$81  
    fcb $58,$00,$7A,$03,$46,$00,$0F,$03,$58,$88  
    fcb $00,$00,$00,$E0,$48,$00,$B3,$08,$00,$00  
    fcb $52,$32,$55,$00,$69,$00,$00,$00,$52,$32  
    fcb $3B,$00,$03,$02,$4A,$03,$8B,$80,$5A,$8A  
    fcb $A9,$C9,$E0,$80,$4B,$00,$B4,$08,$00,$00  
    fcb $1C,$E2,$00,$C0,$24,$00,$02,$00,$00,$00  
    fcb $BC,$EC,$00,$A0,$8C,$00,$B5,$50,$00,$00  
    fcb $C2,$E2,$00,$00,$00,$22,$36,$64,$83,$D3  
    fcb $6D,$8D,$00,$89,$54,$0C,$82,$00,$00,$00  
    fcb $02,$E2,$01,$00,$4F,$00,$02,$03,$BF,$00  
    fcb $59,$A9,$03,$00,$1B,$00,$37,$00,$32,$00  
    fcb $BC,$FC,$00,$0F,$00,$00,$38,$00,$BC,$F4  
    fcb $23,$D3,$00,$00,$00,$00,$01,$64,$23,$D3  
    fcb $02,$32,$FE,$00,$4E,$00,$39,$00,$92,$C2  
    fcb $00,$00,$03,$0F,$10,$38,$31,$00,$5B,$BB  
    fcb $2A,$8A,$30,$0F,$50,$00,$3A,$00,$00,$00  
    fcb $00,$00,$00,$0F,$00,$00,$BB,$04,$00,$00  
    fcb $26,$56,$00,$07,$F1,$41,$16,$00,$25,$45  
    fcb $87,$B7,$0C,$07,$92,$02,$00,$00,$87,$B7  
    fcb $21,$00,$C0,$A7,$73,$00,$02,$08,$00,$00  
    fcb $A8,$D8,$70,$80,$75,$00,$3C,$00,$02,$22  
    fcb $82,$62,$22,$00,$96,$00,$3D,$00,$82,$62  
    fcb $00,$00,$00,$00,$00,$03,$BE,$05,$68,$88  
    fcb $CC,$F4,$01,$A0,$00,$00,$BF,$04,$FE,$00  
    fcb $49,$B9,$00,$00,$46,$00,$02,$00,$49,$B9  
    fcb $3D,$AD,$00,$00,$44,$00,$02,$00,$3D,$AD  
    fcb $41,$B1,$00,$00,$46,$00,$02,$00,$41,$B1  
    fcb $46,$B6,$00,$00,$44,$00,$02,$00,$46,$B6  
    fcb $43,$B3,$00,$00,$46,$00,$02,$00,$43,$B3  
    fcb $4B,$BB,$00,$00,$44,$00,$02,$00,$4B,$BB  
    fcb $44,$B4,$00,$00,$46,$00,$02,$00,$44,$B4  
    fcb $47,$B7,$00,$00,$44,$00,$02,$00,$47,$B7  
    fcb $4E,$BE,$00,$00,$46,$00,$02,$00,$4E,$BE  
    fcb $4C,$BC,$00,$00,$44,$00,$02,$00,$4C,$BC  
    fcb $4F,$BF,$00,$00,$46,$00,$02,$00,$4F,$BF  
    fcb $72,$00,$11,$00,$84,$00,$02,$00,$72,$00  
    fcb $75,$00,$11,$00,$86,$00,$02,$00,$75,$00  
    fcb $78,$00,$11,$00,$84,$00,$02,$00,$78,$00  
    fcb $7A,$00,$11,$00,$86,$00,$02,$00,$7A,$00  
    fcb $00,$00,$00,$09,$4F,$20,$09,$00,$00,$00  
    fcb $00,$00,$00,$01,$6E,$00,$0C,$00,$00,$00  
    fcb $00,$00,$00,$02,$4E,$00,$40,$00,$00,$00  
    fcb $00,$00,$00,$03,$6E,$00,$41,$00,$00,$00  
    fcb $00,$00,$00,$04,$4E,$00,$42,$00,$00,$00  
    fcb $00,$00,$00,$05,$6E,$00,$43,$00,$00,$00  
    fcb $00,$00,$00,$06,$4E,$00,$44,$00,$00,$00  
    fcb $00,$00,$00,$07,$6E,$00,$45,$00,$00,$00  
    fcb $48,$A8,$03,$00,$4E,$04,$02,$61,$21,$C2  
    fcb $00,$00,$00,$00,$25,$0C,$02,$00,$D4,$00  
    fcb $02,$E2,$04,$00,$04,$00,$0F,$00,$B2,$D2  
    fcb $7D,$F5,$00,$00,$00,$30,$46,$04,$73,$AD  
    fcb $58,$98,$03,$00,$00,$00,$01,$03,$58,$98  
    fcb $81,$B1,$03,$01,$B7,$31,$20,$00,$21,$51  
    fcb $43,$D3,$00,$00,$00,$22,$47,$04,$9A,$BA  
    fcb $BF,$00,$30,$A0,$58,$00,$48,$00,$00,$00  
    fcb $6E,$D4,$00,$C0,$00,$00,$49,$0C,$00,$00  
    fcb $5C,$9C,$00,$00,$5C,$03,$8B,$80,$5C,$9C  
    fcb $00,$00,$00,$00,$7A,$23,$CA,$00,$4D,$AD  
    fcb $52,$D2,$11,$00,$59,$00,$00,$00,$52,$D2  
    fcb $4A,$AA,$30,$00,$7B,$00,$4B,$00,$72,$F5  
    fcb $BC,$00,$05,$03,$5D,$00,$4C,$00,$2C,$0C  
    fcb $F4,$00,$00,$04,$00,$20,$98,$04,$5E,$8E  
    fcb $00,$00,$00,$8B,$18,$00,$01,$00,$00,$00  
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  
    fcb $18,$48,$00,$00,$7E,$31,$4D,$00,$00,$00  
    fcb $4F,$AF,$00,$00,$5D,$00,$02,$00,$6F,$8F  
    fcb $42,$00,$70,$A6,$7C,$00,$00,$00,$00,$00  
    fcb $25,$00,$DD,$07,$41,$00,$15,$00,$25,$00  
    fcb $00,$00,$00,$A0,$10,$00,$CE,$08,$00,$00  
    fcb $00,$00,$00,$E0,$46,$00,$4F,$58,$00,$00  
    fcb $00,$00,$00,$81,$68,$80,$92,$08,$00,$00  
    fcb $00,$00,$00,$00,$00,$03,$18,$07,$6D,$8D  
    fcb $23,$53,$33,$00,$49,$26,$09,$00,$92,$D1  
    fcb $8D,$B3,$03,$03,$54,$39,$09,$00,$24,$54  
    fcb $2F,$5F,$00,$0D,$56,$26,$09,$00,$8B,$BB  
    fcb $C8,$00,$A0,$00,$4B,$39,$09,$00,$36,$64  
    fcb $22,$00,$DA,$00,$4D,$26,$09,$00,$C2,$00  
    fcb $84,$B4,$09,$00,$50,$39,$09,$00,$92,$B2  
    fcb $A6,$C6,$A3,$00,$51,$26,$09,$00,$36,$C6  
    fcb $9C,$BC,$03,$02,$52,$39,$09,$00,$29,$59  
    fcb $22,$00,$D0,$E0,$76,$00,$0E,$00,$00,$00  
    fcb $25,$00,$D0,$A0,$D9,$00,$80,$00,$00,$00  
    fcb $00,$00,$03,$03,$00,$00,$50,$00,$D7,$00  
    fcb $00,$00,$00,$0B,$00,$22,$D1,$04,$B5,$00  
    fcb $00,$00,$00,$C0,$04,$00,$52,$08,$00,$00  
    fcb $E9,$00,$00,$0D,$12,$22,$53,$00,$39,$59  
    fcb $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  
    fcb $77,$00,$00,$0F,$00,$00,$D4,$00,$77,$00  
    fcb $7C,$00,$00,$00,$00,$00,$01,$00,$00,$00  
    fcb $00,$00,$0C,$00,$00,$00,$01,$00,$42,$C2  
    fcb $00,$00,$0F,$00,$00,$00,$01,$00,$4A,$CA  
    fcb $00,$00,$04,$00,$00,$00,$01,$00,$48,$C8  
    fcb $00,$00,$09,$00,$00,$00,$01,$00,$45,$C5  
    fcb $00,$00,$0D,$00,$00,$00,$01,$00,$29,$A9  
    fcb $00,$00,$03,$00,$00,$00,$01,$00,$4D,$CD  
    fcb $00,$00,$01,$00,$00,$00,$01,$00,$53,$D3  
    fcb $00,$00,$00,$01,$00,$31,$55,$04,$00,$00  
    fcb $00,$00,$00,$E0,$00,$00,$02,$04,$00,$00  
    fcb $00,$00,$00,$A0,$08,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$E0,$10,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$A0,$18,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$E0,$00,$00,$1B,$01,$00,$00  
    fcb $00,$00,$00,$A0,$00,$00,$0B,$02,$00,$00  
    fcb $00,$00,$00,$E0,$00,$00,$18,$03,$00,$00  
    fcb $00,$00,$00,$A0,$00,$00,$02,$40,$00,$00  
    fcb $00,$00,$00,$E0,$00,$00,$02,$50,$00,$00  
    fcb $00,$00,$00,$A0,$00,$00,$0B,$80,$00,$00  
    fcb $00,$00,$00,$E0,$00,$00,$8B,$80,$00,$00  
    fcb $00,$00,$00,$A0,$00,$00,$00,$00,$00,$00  
    fcb $00,$00,$00,$E0,$00,$00,$80,$00,$00,$00  
    fcb $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$E0,$04,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$A0,$00,$00,$D6,$04,$00,$00  
    fcb $00,$00,$00,$E0,$00,$00,$56,$04,$00,$00  
    fcb $00,$00,$00,$80,$00,$00,$86,$0C,$00,$00  
    fcb $00,$00,$00,$C0,$00,$00,$06,$0C,$00,$00  
    fcb $00,$00,$00,$00,$00,$26,$09,$00,$00,$00  
    fcb $00,$00,$00,$00,$00,$39,$09,$00,$00,$00  
    fcb $00,$00,$00,$E0,$00,$80,$12,$00,$00,$00  
    fcb $00,$00,$00,$80,$00,$80,$EF,$08,$00,$00  
    fcb $00,$00,$0A,$00,$41,$00,$57,$00,$A6,$C6  
    fcb $76,$00,$13,$00,$E7,$00,$58,$00,$62,$82  
    fcb $3A,$00,$76,$00,$48,$00,$59,$40,$2A,$0A  
    fcb $21,$D1,$00,$00,$49,$00,$00,$00,$21,$D1  
    fcb $BC,$00,$AA,$E0,$8D,$00,$00,$00,$BC,$00  
    fcb $23,$53,$33,$01,$D6,$22,$5A,$00,$84,$93  
    fcb $00,$00,$0D,$00,$00,$00,$10,$00,$72,$A2  
    fcb $00,$00,$0F,$00,$74,$00,$01,$00,$82,$B2  
    fcb $07,$00,$00,$0F,$24,$34,$5B,$00,$84,$AC  
    fcb $79,$A9,$00,$0F,$57,$00,$01,$00,$79,$A9  
    fcb $6D,$9D,$00,$0F,$77,$00,$01,$00,$6D,$9D  
    fcb $71,$A1,$00,$0F,$57,$00,$01,$00,$71,$A1  
    fcb $76,$A6,$00,$0F,$77,$00,$01,$00,$76,$A6  
    fcb $73,$A3,$00,$0F,$57,$00,$01,$00,$73,$A3  
    fcb $7B,$AB,$00,$0F,$77,$00,$01,$00,$7B,$AB  
    fcb $74,$A4,$00,$0F,$57,$00,$01,$00,$74,$A4  
    fcb $77,$A7,$00,$0F,$77,$00,$01,$00,$77,$A7  
    fcb $7E,$AE,$00,$0F,$57,$00,$01,$00,$7E,$AE  
    fcb $7C,$AC,$00,$0F,$77,$00,$01,$00,$7C,$AC  
    fcb $7F,$AF,$00,$0F,$57,$00,$01,$00,$7F,$AF  
    fcb $22,$00,$DD,$0F,$7D,$00,$5C,$00,$22,$00  
    fcb $25,$00,$DD,$0F,$7D,$00,$5C,$00,$25,$00  
    fcb $28,$00,$DD,$0F,$7D,$00,$5C,$00,$28,$00  
    fcb $2A,$00,$DD,$0F,$7D,$00,$5C,$00,$2A,$00  
    fcb $00,$00,$00,$0F,$25,$00,$01,$00,$00,$00  
    fcb $00,$00,$03,$0F,$78,$0C,$5D,$50,$B2,$00  
    fcb $53,$8F,$00,$07,$00,$31,$5E,$04,$64,$8C  
    fcb $6C,$D4,$00,$00,$00,$00,$5F,$04,$4D,$FD  
    fcb $D6,$00,$00,$00,$00,$00,$60,$04,$04,$D6  
    fcb $51,$81,$0A,$00,$BA,$00,$8B,$80,$A4,$C5  
    fcb $24,$44,$DA,$00,$5B,$03,$00,$00,$B4,$00  
    fcb $9C,$00,$12,$00,$5C,$00,$61,$03,$7D,$00  
    fcb $5C,$9C,$00,$A0,$50,$00,$62,$0A,$00,$00  
    fcb $22,$82,$33,$01,$73,$00,$63,$00,$52,$B2  
    fcb $A4,$C4,$FE,$00,$CF,$00,$64,$00,$24,$44  
    fcb $74,$84,$1D,$ED,$4C,$80,$65,$00,$00,$00  
    fcb $23,$33,$33,$00,$08,$02,$66,$00,$A3,$B3  
    fcb $2A,$AA,$30,$00,$52,$00,$67,$00,$2A,$AA  
    fcb $28,$A8,$30,$00,$72,$00,$67,$00,$28,$A8  
    fcb $25,$A5,$30,$00,$52,$00,$67,$00,$25,$A5  
    fcb $22,$A2,$30,$00,$72,$00,$67,$00,$22,$A2  
    fcb $2F,$AF,$30,$01,$5A,$00,$67,$00,$2F,$AF  
    fcb $2C,$AC,$30,$00,$7A,$00,$67,$00,$2C,$AC  
    fcb $21,$A1,$33,$00,$5A,$00,$67,$00,$21,$A1  
    fcb $27,$A7,$03,$02,$7A,$00,$67,$00,$27,$A7  
    fcb $44,$94,$33,$00,$54,$00,$68,$00,$44,$94  
    fcb $2B,$8B,$30,$00,$74,$00,$69,$00,$2B,$8B  
    fcb $53,$83,$30,$00,$54,$00,$6A,$00,$53,$83  
    fcb $26,$86,$33,$00,$74,$00,$6B,$00,$26,$86  
    fcb $A1,$D1,$33,$00,$56,$00,$6C,$00,$A1,$D1  
    fcb $2D,$CD,$03,$00,$76,$00,$6D,$00,$2D,$CD  
    fcb $29,$59,$30,$03,$56,$00,$6E,$00,$29,$59  
    fcb $52,$D2,$12,$00,$A8,$00,$02,$00,$52,$D2  
    fcb $55,$D5,$12,$00,$88,$00,$02,$00,$55,$D5  
    fcb $58,$D8,$12,$00,$A9,$00,$02,$00,$58,$D8  
    fcb $5A,$DA,$12,$00,$89,$00,$02,$00,$5A,$DA  
    fcb $39,$69,$21,$00,$4B,$00,$02,$00,$39,$69  
    fcb $4D,$CD,$12,$00,$C2,$00,$02,$00,$5D,$DD  
    fcb $51,$D1,$12,$00,$82,$00,$02,$00,$51,$D1  
    fcb $56,$D6,$12,$00,$61,$00,$02,$00,$56,$D6  
    fcb $53,$D3,$12,$00,$41,$00,$02,$00,$53,$D3  
    fcb $5B,$DB,$12,$00,$D4,$00,$02,$00,$5B,$DB  
    fcb $54,$D4,$12,$00,$94,$00,$02,$00,$54,$D4  
    fcb $57,$D7,$12,$00,$FB,$00,$02,$00,$57,$D7  
    fcb $5C,$9C,$21,$00,$5B,$00,$02,$00,$5C,$9C  
    fcb $5F,$DF,$12,$00,$5A,$00,$02,$00,$5F,$DF  
    fcb $00,$00,$00,$C0,$7F,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$81,$5F,$00,$82,$00,$00,$00  
    fcb $00,$00,$00,$C2,$7F,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$83,$5F,$00,$82,$00,$00,$00  
    fcb $00,$00,$00,$C4,$7F,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$85,$5F,$00,$82,$00,$00,$00  
    fcb $00,$00,$00,$C6,$7F,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$87,$5F,$00,$82,$00,$00,$00  
    fcb $00,$00,$00,$C7,$BF,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$87,$DF,$00,$82,$00,$00,$00  
    fcb $D1,$00,$10,$C0,$7F,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$80,$5F,$00,$82,$08,$00,$00  
    fcb $71,$00,$00,$C7,$7F,$00,$02,$00,$00,$00  
    fcb $00,$00,$00,$A0,$07,$04,$12,$00,$00,$00  
fim_registros:
muros_peixe_089 equ registro_previa_zero+895 ; sala 89, byte 5 (bits 0 e 1)
peixe_rastejante_089 equ registro_previa_zero+898 ; sala 89, byte 8 (primeiro slot inferior)
mascaras_piso:
    fcb $FF,$FF,$FF,$FF  ; indice 0: piso solido
formas_chao:
     fcb $00,$00,$00,$00
    fcb $FF,$FF,$FF,$FF
    fcb $FF,$FC,$3F,$FF
    fcb $FC,$3F,$FC,$3F
    fcb $FC,$3C,$3C,$3F
    fcb $FE,$00,$00,$3F
    fcb $FF,$83,$C1,$FF
    fcb $F0,$E1,$C3,$87
    fcb $FF,$F8,$3F,$FF
    fcb $E0,$C1,$83,$07
    fcb $F8,$00,$00,$1F
    fcb $FF,$FE,$FF,$FF
    fcb $FB,$F7,$EF,$DF
    fcb $D5,$55,$55,$42
    fcb $F0,$00,$00,$0F
    fcb $E0,$00,$00,$00
    fcb $FF,$E0,$00,$3F
    fcb $FF,$F0,$0F,$FF
    fcb $F1,$1C,$47,$07
    fcb $C1,$06,$15,$43
    fcb $F8,$38,$38,$3F
    fcb $C0,$0F,$FF,$FF
    fcb $FF,$80,$00,$00
    fcb $C0,$00,$00,$03
    fcb $FB,$DD,$BB,$DF
    fcb $00,$00,$01,$83
    fcb $FF,$C0,$01,$FF
    fcb $FF,$FC,$00,$00
    fcb $00,$0E,$38,$00
    fcb $0F,$FF,$FF,$E0
    fcb $00,$0F,$F0,$00
    fcb $00,$00,$3F,$FF
    fcb $41,$04,$10,$42
    fcb $FE,$FF,$FB,$FF
    fcb $F8,$00,$0E,$0F
    fcb $F3,$39,$FF,$FF
    fcb $E0,$E0,$E0,$E2
    fcb $77,$3B,$9D,$CE
    fcb $AA,$AA,$AA,$AA
    fcb $FC,$00,$00,$0F
    fcb $FF,$FC,$7F,$FF
    fcb $5B,$BC,$3D,$DA
    fcb $FF,$FF,$F0,$00
    fcb $03,$83,$83,$80
    fcb $E0,$38,$0E,$03
    fcb $C0,$00,$3F,$FF
    fcb $48,$B9,$24,$C2
    fcb $02,$02,$00,$00
    fcb $FC,$00,$3F,$FF
    fcb $E0,$00,$00,$0F
    fcb $ED,$76,$BB,$57
    fcb $C1,$83,$FE,$0F
    fcb $E1,$0C,$10,$40
    fcb $FF,$00,$00,$7F
    fcb $00,$10,$04,$00
    fcb $00,$00,$01,$55
    fcb $FF,$C0,$FF,$FF
    fcb $7F,$83,$F8,$20
    fcb $60,$7F,$FE,$0F
    fcb $C1,$84,$18,$2F
    fcb $EA,$AA,$BA,$AA
    fcb $E0,$00,$00,$1F
    fcb $C0,$A8,$16,$0A
    fcb $FD,$FF,$EF,$FF
    fcb $FD,$FB,$F7,$FF
    fcb $FD,$EF,$7B,$FF
    fcb $FD,$DD,$DD,$FF
    fcb $F7,$77,$77,$7F
    fcb $FB,$6D,$B6,$FF
    fcb $C0,$03,$80,$03
    fcb $FF,$FC,$03,$FF
    fcb $C1,$84,$5F,$C0
    fcb $C2,$FF,$85,$FE
    fcb $EF,$F8,$3F,$F7
    fcb $FF,$FA,$BF,$AB
    fcb $C9,$A3,$07,$FF
    fcb $00,$00,$03,$FF
    fcb $CF,$FE,$7F,$E3
    fcb $EF,$8F,$8F,$93
    fcb $FF,$FF,$FF,$83
    fcb $C0,$80,$04,$3F
    fcb $FF,$FF,$FF,$C0
    fcb $FF,$FC,$00,$1F
    fcb $00,$01,$00,$00
    fcb $00,$00,$00,$3F
    fcb $FF,$C0,$03,$FF
    fcb $E3,$18,$C6,$33
    fcb $F1,$0D,$B0,$8F
    fcb $E0,$83,$82,$0F
    fcb $FF,$FC,$18,$3F
    fcb $40,$00,$FF,$FF
    fcb $0F,$FF,$FF,$00
    fcb $7B,$83,$83,$9E
    fcb $00,$38,$E8,$3E
    fcb $40,$C1,$03,$06
    fcb $C0,$08,$01,$FF
    fcb $C0,$10,$10,$13
    fcb $F0,$01,$01,$07
    fcb $FF,$83,$F8,$3E
    fcb $43,$18,$31,$86
    fcb $FF,$F3,$CF,$FF
    fcb $FF,$FF,$F0,$42
    fcb $FF,$F0,$FF,$FF
    fcb $FF,$F0,$FF,$DF
    fcb $FF,$83,$FB,$FE
    fcb $F4,$FF,$F9,$3E
    fcb $FF,$7F,$F7,$7E
    fcb $FF,$3F,$FF,$FF
    fcb $FF,$FD,$7F,$FF
    fcb $FF,$FF,$C7,$EF
    fcb $FF,$FF,$C0,$03
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00
    fcb $FF,$00,$FF,$00

fim_mascaras_piso:
posicoes_paredes:
    fdb 1409,1435,3713,3739  ; linhas 44/116, colunas 1/27
fim_posicoes:

    ifdef TESTE_KID
    include "kid_sg24.inc"
    endc
    ifdef KID_AUDIO
    else
    include "obstaculos_sg24.inc"
    include "jacares_lago_sg24.inc"
    endc
    include "caveira_sg24.inc"
    ifdef KID_AUDIO
    else
    include "tesouros_sg24.inc"
    endc
    ifdef TESTE_KID
    else
    include "ciclos_criaturas_sg24.inc"
    endc

    include "topos_sg24.inc"

              end
