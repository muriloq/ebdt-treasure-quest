; PCM Rajadas with up to two effects.
PARES_POR_EFEITO equ 7
efeito_a        equ $0348
efeito_b        equ $034C
efeito_eventos  equ $0350
efeito_letras   equ $0352
efeito_fracao   equ $0353
efeito_pares    equ $0354
efeito_idade_a  equ $0355
efeito_idade_b  equ $0356

efeitos_inicio:
               ldd #0
               std <efeito_a
               std <efeito_b
               std <efeito_letras
               ifdef MISTURAR_EFEITOS
               clr <mix_restantes
               endc
               ldd #efeitos_da_demo
               std <efeito_eventos
               inc <efeitos_ativos
               lda <dac_low
               sta DAC
               lda #$3C
               jmp som_habilitar

efeitos_parar:
               clr <efeitos_ativos
               lda #$34
               jmp som_habilitar

efeitos_evento:
               ldy <efeito_eventos
               ldd ,y++
               sty <efeito_eventos
               tsta
               bmi efeitos_texto
               beq efeito_evento_pronto
               pshs b
               bsr efeito_disparar
               puls a
               tsta
               bne efeito_disparar
efeito_evento_pronto:
               rts
efeitos_texto:
               stb <efeito_letras
               rts

efeito_disparar:
               deca
               lsla
               lsla
               ldx #tabela_efeitos
               leax a,x
               ldu #efeito_a
               tst <efeito_a
               beq efeito_escolher_a
               tst <efeito_b
               beq efeito_escolher_b
               lda <efeito_idade_a
               cmpa <efeito_idade_b
               bhi efeito_escolher_a
efeito_escolher_b:
               ldu #efeito_b
               clr <efeito_idade_b
               bra efeito_iniciar_canal
efeito_escolher_a:
               clr <efeito_idade_a
efeito_iniciar_canal:
               ldd ,x
               std ,u
               ldd 2,x
               std 2,u
               rts

efeitos_campo:
               pshs a,b,x,u
               ifdef KID_AUDIO
               jsr som_tecla_s
               endc
               ifdef MISTURAR_EFEITOS
               clr <mix_restantes
               endc
               tst <efeito_letras
               beq efeito_buscar_amostras
               dec <efeito_letras
               lda #8
               bsr efeito_disparar
efeito_buscar_amostras:
               ldx <efeito_a
               bne efeito_testar_b
               ldu <efeito_b
               beq efeito_campo_pronto
               ldx #efeito_silencio
               bra efeito_reproduzir
efeito_testar_b:
               ldu <efeito_b
               bne efeito_reproduzir
               ldu #efeito_silencio
efeito_reproduzir:
               ifdef KID_EFEITOS_IRQ
               tst kid_fps_ativo
               beq efeito_reproduzir_polling
               jsr efeito_preparar_irq
               lbra efeito_tempo_campo
efeito_reproduzir_polling:
               endc
               ifdef MISTURAR_EFEITOS
               ; Publish the blast only when the 14 samples are ready.
               pshs y
               ldy #mix_amostras+14
               lda #PARES_POR_EFEITO
               sta <efeito_pares
efeito_preparar_dupla:
               lda ,x+
               adda ,u+
               tfr a,b
               anda #$F0
               lsra
               lsra
               sta ,-y
               andb #$0F
               lslb
               lslb
               stb ,-y
               dec <efeito_pares
               bne efeito_preparar_dupla
               lda #14
               sta <mix_restantes
               puls y
               else
               lda #PARES_POR_EFEITO
               sta <efeito_pares
               tst PIA_ROWS
efeito_amostra_dupla:
               ifdef KID_AUDIO_4BIT
efeito_amostra_4bit:
               ; Add the nibbles separately: 15+15 does not contaminate the other.
               ; The work replaces part of the wait by the same two HSYNC.
               lda ,x+
               ldb ,u+
               pshs a,b
               anda #$F0
               andb #$F0
               lsra
               lsrb
               pshs b
               adda ,s+
               ora <dac_low
               bsr efeito_dois_hsync
               sta DAC
               puls a,b
               anda #15
               andb #15
               pshs b
               adda ,s+
               lsla
               lsla
               lsla
               ora <dac_low
               bsr efeito_dois_hsync
               sta DAC
               else
               ; Each nibble goes up to 7. The sum of the two channels stays
               ; in 0–14 and does not load between nibbles.
               lda ,x+
               adda ,u+
               tfr a,b
               anda #$F0
               ora <dac_low
               bsr efeito_dois_hsync
               sta DAC
               tfr b,a
               lsla
               lsla
               lsla
               lsla
               ora <dac_low
               bsr efeito_dois_hsync
               sta DAC
               endc
               dec <efeito_pares
               bne efeito_amostra_dupla
               lda <dac_low
               bsr efeito_dois_hsync
               sta DAC
               endc

               ; Advance the range at 50 Hz in PAL and NTSC.
efeito_tempo_campo:
               lda <efeito_fracao
               adda #5
               cmpa <limite_tempo
               bcc efeito_avancar
               sta <efeito_fracao
efeito_campo_pronto:
               puls a,b,x,u,pc
efeito_avancar:
               suba <limite_tempo
               sta <efeito_fracao
               ldd <efeito_a
               beq efeito_avancar_b
               inc <efeito_idade_a
               addd #PARES_POR_EFEITO
               cmpd <efeito_a+2
               bcs efeito_salvar_a
               ldd #0
efeito_salvar_a:
               std <efeito_a
efeito_avancar_b:
               ldd <efeito_b
               beq efeito_campo_pronto
               inc <efeito_idade_b
               addd #PARES_POR_EFEITO
               cmpd <efeito_b+2
               bcs efeito_salvar_b
               ldd #0
efeito_salvar_b:
               std <efeito_b
               bra efeito_campo_pronto

               ifdef MISTURAR_EFEITOS
               else
efeito_dois_hsync:
efeito_hsync:
               tst PIA_LINE
               bpl efeito_hsync
               tst PIA_ROWS
efeito_hsync_seguinte:
               tst PIA_LINE
               bpl efeito_hsync_seguinte
               tst PIA_ROWS
               rts
               endc

efeito_silencio:
               fcb 0,0,0,0,0,0,0

               ifdef KID_EFEITOS_IRQ
; Prepare outside the IRQ. One voice can use almost the entire DAC; with two
; voices divide the gain by two before recording the buffer.
efeito_preparar_irq:
               tst efeito_irq_restantes
               bne efeito_irq_em_uso
               pshs y
               ldy #efeito_irq_buffer+14
               lda #PARES_POR_EFEITO
               sta <efeito_pares
               cmpu #efeito_silencio
               beq efeito_irq_uma_voz
               cmpx #efeito_silencio
               bne efeito_irq_par
               tfr u,x
efeito_irq_uma_voz:
               ; Without another voice, the nibbles already have the final gain of the DAC.
               lda ,x+
               tfr a,b
               anda #$F0
               lslb
               lslb
               lslb
               lslb
               sta ,-y
               stb ,-y
               dec <efeito_pares
               bne efeito_irq_uma_voz
               bra efeito_irq_publicar
efeito_irq_par:
               lda ,x+
               ldb ,u+
               pshs a,b
               anda #$F0
               andb #$F0
               pshs b
               adda ,s+
               rora
               anda #$F8
               sta ,-y
               puls a,b
               anda #15
               andb #15
               pshs b
               adda ,s+
               lsla
               lsla
               lsla
               sta ,-y
               dec <efeito_pares
               bne efeito_irq_par
efeito_irq_publicar:
               pshs cc
               orcc #$10
               lda #15
               sta efeito_irq_restantes
               tst PIA_ROWS
               lda #$37
               sta PIA_LINE
               puls cc,y
efeito_irq_em_uso:
               rts

efeito_irq_linha:
               tst PIA_LINE
               bpl efeito_irq_retorno
               ldb efeito_irq_restantes
               beq efeito_irq_retorno
               decb
               stb efeito_irq_restantes
               beq efeito_irq_encerrar
               ldx #efeito_irq_buffer-1
               lda b,x
               ora <dac_low
               sta DAC
               ; Recognize the HSYNC after writing.
               ; arrives during the service and is recognized next to the first.
               tst PIA_ROWS
efeito_irq_retorno:
               rti
efeito_irq_encerrar:
               lda #$36
               sta PIA_LINE
               lda <dac_low
               sta DAC
               tst PIA_ROWS
               rti
efeito_irq_restantes:
               fcb 0
efeito_irq_buffer:
               fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
               endc
