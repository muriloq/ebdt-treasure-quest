; Síntese de três ondas quadradas e ruído pelo DAC do CoCo 1/2.
; O IRQ de HSYNC segue a técnica apresentada na série Asm Sound do Coco Town.
; Padrão de release: três triangulares e percussão PCM. Para comparar,
; defina KID_MUSICA_QUADRADA e/ou KID_MUSICA_RUIDO na linha de montagem.
               ifdef KID_MUSICA_QUADRADA
               else
               ifdef KID_MUSICA_TRIANGULAR
               else
KID_MUSICA_TRIANGULAR equ 1
               endc
               endc
               ifdef KID_MUSICA_RUIDO
               else
               ifdef KID_MUSICA_PCM
               else
KID_MUSICA_PCM equ 1
               endc
               endc
PIA_ROWS       equ $FF00
PIA_LINE       equ $FF01
PIA_COLUMNS    equ $FF02
PIA_FIELD      equ $FF03
DAC            equ $FF20
DAC_CONTROL    equ $FF21
SOUND_ENABLE   equ $FF23

; DP = $03, compartilhada com o programa principal.
               ifdef KID_AUDIO
MUSICA_ALTURAS_COMPACTAS equ 1
               else
               ifdef KID_MUSICA_DINAMICA
MUSICA_ALTURAS_COMPACTAS equ 1
               else
               ifdef KID_MUSICA_PCM
MUSICA_ALTURAS_COMPACTAS equ 1
               endc
               endc
               endc
teclas_som     equ $0316
som_tocando    equ $0317
som_ciclos     equ $0318
efeitos_ativos equ $031A
musica_demo_ativa equ $031D
fim_video      equ $0310
voz_a          equ $0320
fim_vozes      equ $033C
mistura        equ $033C
lfsr           equ $033D
dac_low        equ $033E
tempo_fracao   equ $033F
limite_tempo   equ $0340
som_amostras   equ $0341
inicio_campo   equ $0342
fase_percussao equ $0343
perc_mask      equ $0345
              ifdef KID_AUDIO
kid_joystick   equ $031F
              endc
              ifdef MISTURAR_EFEITOS
mix_restantes  equ $0372
mix_amostras   equ $0373
              endc

               org $8000
               jmp som_inicio
               jmp som_continuar
               jmp som_pausar
               jmp som_campo
               jmp som_meio
               jmp som_teclado
               ifdef MUSICA_SEM_EFEITOS
               jmp som_sem_efeitos
               jmp som_sem_efeitos
               jmp som_sem_efeitos
               jmp som_sem_efeitos
               else
               jmp efeitos_inicio
               jmp efeitos_parar
               jmp efeitos_evento
               jmp efeitos_campo
               endc
               ifdef KID_AUDIO
               jmp kid_menu
               jmp kid_disparar_efeito
               jmp kid_proximo_comando
               jmp kid_corda_zx_forma
               jmp kid_corda_zx_avancar
               jmp kid_jacare_zx_quadro
               jmp inimigos_invalidar
               jmp inimigos_preparar
               jmp inimigos_avancar
               jmp inimigos_desenhar
               jmp inimigos_restaurar
               jmp inimigos_colisao
               jmp kid_zx_relogio_iniciar
               jmp inimigos_aranha_passo
               jmp inimigos_carapeba
               jmp som_irq
               jmp kid_video_preto
               jmp kid_video_intro_preto
               jmp som_campo_em_loop
               jmp kid_joystick_eixos
               jmp kid_menu_evento
               jmp kid_desenhar_nado
               jmp kid_girar_piso
               jmp kid_proxima_fase_piscante
               jmp kid_pontos_demo
               jmp kid_final
               jmp cenario_desenhar
               jmp esmagadoras_colisao
               jmp cenario_lago_inteiro
               jmp kid_cheat_sair
               jmp kid_preparar_saida
               jmp kid_concluir_saida
               ifdef KID_FPS
               jmp kid_fps_quadro
               jmp kid_cadencia_zx81
               jmp kid_fps_esperar
               jmp kid_teclado_jogo
               jmp cenario_piso_coluna
               jmp cenario_copiar_texto
               endc
               jmp kid_animais_desenhar
               jmp kid_aranha_desenhar_fio
               endc

som_irq:
               ifdef KID_MUSICA_TRIANGULAR
som_onda_instr:
               ldx #som_onda_quadrada+128
               endc
               ; Uma amostra a cada três HSYNC. O reconhecimento ocorre após
               ; a segunda borda, antes de sair do IRQ e aceitar a terceira.
               ; Os operandos imediatos ficam na RAM e evitam seis leituras
               ; de operandos por amostra. A partitura escreve cada passo em 16 bits.
fase_a_instr:
               ldd #0
passo_a_instr:
               addd #0
               std fase_a_instr+1
               ifdef KID_MUSICA_TRIANGULAR
               lda a,x
               else
               anda #$80
               ifdef KID_MUSICA_DINAMICA
               lsla
               sbca #0
som_volume_a_instr:
               anda #64
               else
               lsra
               endc
               endc
               sta <mistura

fase_b_instr:
               ldd #0
passo_b_instr:
               addd #0
               std fase_b_instr+1
               ifdef KID_MUSICA_TRIANGULAR
               lda a,x
               else
               anda #$80
               ifdef KID_MUSICA_DINAMICA
               lsla
               sbca #0
som_volume_b_instr:
               anda #64
               else
               lsra
               endc
               endc
               adda <mistura
               sta <mistura

fase_c_instr:
               ldd #0
passo_c_instr:
               addd #0
               std fase_c_instr+1
               ifdef KID_MUSICA_TRIANGULAR
               lda a,x
               else
               anda #$80
               ifdef KID_MUSICA_DINAMICA
               lsla
               sbca #0
som_volume_c_instr:
               anda #64
               else
               lsra
               endc
               endc
               adda <mistura

               ifdef KID_MUSICA_PCM
som_percussao_seletor:
               jmp som_ruido_original
som_pcm_saida:
               ; Some a amostra PCM diretamente ao acumulador das três vozes.
som_pcm_indice_instr:
               ldb #$80
               inc som_pcm_indice_instr+1
som_pcm_base_instr:
               ldx #som_pcm_silencio+128
               adda b,x
               ora <dac_low
               sta DAC
               ifdef KID_AUDIO
               inc <som_amostras
               endc
               lda PIA_ROWS
               rti
som_ruido_original:
               endc
               sta <mistura
               lda <lfsr
               lsla
               bcc som_ruido
               eora #$1D
som_ruido:
               sta <lfsr
               anda <perc_mask
               adda <mistura
               ifdef MISTURAR_EFEITOS
               tst <efeitos_ativos
               beq som_saida
               ; Atenue a trilha para somar os dois efeitos sem saturar o DAC.
               lsra
               anda #$FC
               ldb <mix_restantes
               beq som_saida
               decb
               stb <mix_restantes
               ldx #mix_amostras
               adda b,x
som_saida:
               endc
               ora <dac_low
               sta DAC
               lda PIA_ROWS
               ifdef KID_MUSICA_AVALIACAO
               else
               sta <teclas_som
               inc <som_amostras
               endc
               rti

som_inicio:
               ; CA2 e CB2 selecionam o DAC. Mantenha os IRQs do PIA 0 desativados.
               lda #$36
               sta PIA_LINE
               sta PIA_FIELD
               lda #$34
               jsr som_habilitar
               lda DAC_CONTROL
               anda #$3A
               sta DAC_CONTROL
               lda DAC
               ora #$FC
               sta DAC
               lda DAC_CONTROL
               ora #$04
               sta DAC_CONTROL
               lda DAC
               anda #3
               sta <dac_low
               lda #$A5
               sta <lfsr
               clr <tempo_fracao
               clr <som_amostras
               clr <som_ciclos

               ; Conte um campo para acompanhar os 50 Hz originais também em PAL.
               lda PIA_COLUMNS
som_primeiro_campo:
               tst PIA_FIELD
               bpl som_primeiro_campo
               lda PIA_COLUMNS
               lda PIA_ROWS
               ldy #0
som_medicao:
               tst PIA_FIELD
               bmi som_medido
               tst PIA_LINE
               bpl som_medicao
               lda PIA_ROWS
               leay 1,y
               bra som_medicao
som_medido:
               lda #6
               cmpy #285
               bcs som_taxa
               deca
som_taxa:
               sta <limite_tempo
               lda PIA_COLUMNS

som_reiniciar:
               pshs y
               ldx #voz_a
               ldy #tabela_vozes
som_primeira_nota:
               ldd ,y++
               std ,x
               ldd ,y++
               std 2,x
               ldd ,y++
               std 4,x
               pshs y
               ldy ,x
               ldd #0
               std ,y
               jsr som_nova_nota
               puls y
               leax 7,x
               cmpx #fim_vozes
               bne som_primeira_nota
               ifdef KID_MUSICA_DINAMICA
               jsr som_dinamica_iniciar
               endc
               ifdef KID_MUSICA_PCM
               jsr som_pcm_iniciar
               endc
               puls y
               rts

som_continuar:
               inc <som_tocando
               lda #$3C
               jsr som_habilitar
               lda PIA_ROWS
               sta <teclas_som
               lda #$37
               sta PIA_LINE
               andcc #$EF
               rts

som_pausar:
               orcc #$10
               clr <som_tocando
               lda #$36
               sta PIA_LINE
               lda PIA_ROWS
               lda #$34
               jmp som_habilitar

som_campo:
               pshs a,b,x,y,u
               ifdef KID_AUDIO
               jsr som_tecla_s
               endc
               lda <som_amostras
               sta <inicio_campo
               tst <som_ciclos
               bne som_campo_pronto
               jsr som_quadro
               bne som_campo_pronto
               ifdef MUSICA_NA_DEMO
               ifdef MUSICA_SEM_EFEITOS
               tst <musica_demo_ativa
               else
               tst <efeitos_ativos
               endc
               beq som_encerrar_partitura
               ; Reinicie as vozes sem alterar os PIAs ou a cadência da IRQ.
               orcc #$10
               jsr som_reiniciar
               andcc #$EF
               bra som_campo_pronto
som_encerrar_partitura:
               endc
               inc <som_ciclos
som_campo_pronto:
               ifdef MISTURAR_EFEITOS
               tst <efeitos_ativos
               beq som_campo_restaurar
               jsr efeitos_campo
som_campo_restaurar:
               endc
               puls a,b,x,y,u,pc

               ifdef KID_AUDIO
som_campo_em_loop:
               bsr som_campo
               tst <som_ciclos
               beq som_campo_em_loop_pronto
               pshs a,b,x,y,u
               orcc #$10
               clr <som_ciclos
               bsr som_reiniciar
               andcc #$EF
               puls a,b,x,y,u,pc
som_campo_em_loop_pronto:
               rts

; A = controles do teclado e do botão. Leia os eixos apenas no jogo,
; entre rajadas de efeitos, com a IRQ mascarada pelo leitor de controles.
kid_joystick_eixos:
               ldb DAC
               pshs b
               ldb SOUND_ENABLE
               andb #$3F
               pshs b
               ldb PIA_LINE
               andb #$3F
               pshs b
               ldb PIA_FIELD
               andb #$3F
               pshs b
               ldb #$34
               stb SOUND_ENABLE
               ldb <kid_joystick
               cmpb #2
               bne kid_joystick_horizontal
               ldb #$3E
               stb PIA_FIELD     ; porta esquerda
kid_joystick_horizontal:
               bita #6          ; setas têm prioridade no eixo horizontal
               bne kid_joystick_vertical
               ldb #$56         ; limiar inferior da zona morta, 21/63
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bmi kid_joystick_direita
               ora #2
               bra kid_joystick_vertical
kid_joystick_direita:
               ldb #$AA         ; limiar superior, 42/63
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bpl kid_joystick_vertical
               ora #4
kid_joystick_vertical:
               bita #24
               bne kid_joystick_restaurar
               ldb #$3E
               stb PIA_LINE      ; eixo vertical da mesma porta
               ldb #$56
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bmi kid_joystick_baixo
               ora #16
               bra kid_joystick_restaurar
kid_joystick_baixo:
               ldb #$AA
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bpl kid_joystick_restaurar
               ora #8
kid_joystick_restaurar:
               puls b
               stb PIA_FIELD
               puls b
               stb PIA_LINE
               ldb 1,s
               stb DAC
               puls b
               stb SOUND_ENABLE
               leas 1,s
               rts
               endc

som_meio:
               lda <som_amostras
               suba <inicio_campo
               cmpa #32
               bcs som_meio
               rts

som_teclado:
               lda <som_amostras
som_nova_amostra:
               cmpa <som_amostras
               beq som_nova_amostra
               ifdef KID_MUSICA_PCM
               lda PIA_ROWS
               sta <teclas_som
               else
               lda <teclas_som
               endc
               rts

; Keep the requested PIA control separate from the physical mute gate.
; Clocking and PCM advancement continue, and joystick reads cannot unmute us.
som_habilitar:
               pshs cc,a
               sta som_controle
               tst som_mudo
               beq som_habilitar_saida
               anda #$F7
som_habilitar_saida:
               sta SOUND_ENABLE
               puls cc,a,pc

               ifdef KID_AUDIO
som_tecla_s:
               pshs cc,a,b
               orcc #$50
               ldb PIA_COLUMNS
               pshs b
               lda #$F7         ; S: keyboard column 3, row 2
               sta PIA_COLUMNS
               lda PIA_ROWS
               bita #4
               bne som_s_solto
               tst som_s_mantido
               bne som_s_pronto
               inc som_s_mantido
               com som_mudo
               lda som_controle
               bsr som_habilitar
               bra som_s_pronto
som_s_solto:
               clr som_s_mantido
som_s_pronto:
               puls b
               stb PIA_COLUMNS
               puls cc,a,b,pc
               endc

; Loaded once with the sound module; menu/game initialization preserves mute.
som_controle:
               fcb $34
som_mudo:
               fcb 0
som_s_mantido:
               fcb 0

som_quadro:
               ; Z sinaliza o fim da partitura.
               lda <tempo_fracao
               adda #5
               cmpa <limite_tempo
               bcc som_avancar
               sta <tempo_fracao
               bra som_em_execucao
som_avancar:
               suba <limite_tempo
               sta <tempo_fracao
               ifdef KID_MUSICA_DINAMICA
               jsr som_dinamica_quadro
               endc
               ldx #voz_a
som_voz:
               dec 6,x
               bne som_proxima_voz
               bsr som_nova_nota
               beq som_fim_partitura
som_proxima_voz:
               leax 7,x
               cmpx #fim_vozes
               bne som_voz
som_em_execucao:
               lda #1
               rts
som_fim_partitura:
               clra
               rts

som_nova_nota:
               ldu 4,x
               lda ,u+
               beq som_fim_trilha
               ifdef KID_MUSICA_COMANDOS
som_nota_compacta:
               bita #1
               bne som_nota_literal
               ldy #tabela_comandos_musicais+128
               ldd a,y
               bra som_nota_par_pronto
som_nota_literal:
               ldd ,u++
som_nota_par_pronto:
               stu 4,x
               sta 6,x
               clra
               lslb
               rola
               ldy #tabela_alturas
               ldd d,y
               else
               sta 6,x
               ifdef MUSICA_ALTURAS_COMPACTAS
               lda ,u+
               stu 4,x
               ldb #2
               mul
               ldy #tabela_alturas
               ldd d,y
               else
               ldd ,u++
               stu 4,x
               endc
               endc
               ldy 2,x
               std ,y
               ifdef KID_MUSICA_PCM
               cmpx #voz_a+21
               bne som_pcm_nao_e_bateria
               bsr som_pcm_nota
som_pcm_nao_e_bateria:
               endc
               cmpd #0
               bne som_nota_pronta
               ldy ,x
               std ,y
som_nota_pronta:
               lda #1
som_fim_trilha:
               rts

               ifdef KID_MUSICA_PCM
               include "musica_pcm.inc"
               endc

               ifdef KID_MUSICA_DINAMICA
               include "musica_dinamica.inc"
               endc

               ifdef MUSICA_SEM_EFEITOS
som_sem_efeitos:
               rts
               else
               include "efeitos.asm"
               endc
               ifdef KID_AUDIO
               include "kid_menu.asm"
               ifdef KID_FPS
               include "kid_fps.asm"
               endc
               include "kid_corda_zx.asm"
               include "kid_inimigos.asm"
               include "kid_animais_desenho.asm"
               include "kid_cenario.asm"
               include "kid_ppm.asm"
               include "kid_nado.asm"
; A fase visual avança um caractere do ZX81 por passo lógico.
; A = fase, U = registro, X = máscara de origem. Retorna a máscara em X.
; A área da abertura fica livre durante o jogo. O desenho e a colisão
; usam o mesmo endereço, atualizado antes de desenhar cada página.
piso_girado    equ $0358
kid_girar_piso:
               ldb 5,u
               bmi kid_girar_esquerda
               bitb #$40
               beq kid_girar_fim
               nega
kid_girar_esquerda:
               anda #31
               beq kid_girar_fim
               pshs a
               ldd ,x
               std <piso_girado
               ldd 2,x
               std <piso_girado+2
               ldx #piso_girado
               ldb ,s+
kid_girar_coluna:
               lda ,x
               lsla
               rol 3,x
               rol 2,x
               rol 1,x
               rol ,x
               decb
               bne kid_girar_coluna
kid_girar_fim:
               rts
; A = fase exibida, B = deslocamento vertical (zero ao iniciar salto).
; C indica apoio atual para saltar ou após atualizar o piso para a gravidade.
kid_proxima_fase_piscante:
               tstb
               beq kid_piso_piscante_comparar
               inca
               cmpa #9
               bcs kid_piso_piscante_comparar
               clra
kid_piso_piscante_comparar:
               cmpa #6
               rts
               endc
               include "port_dados.inc"
               end
