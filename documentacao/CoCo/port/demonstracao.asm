; Reprodução da demo do ZX81 no CoCo 1/2 em SG24. CLOADM / EXEC.
VIDEO_A       equ $0400
VIDEO_B       equ $2400
VIDEO_SIZE    equ 32*192
LZ_RING       equ $1C00
PATCH         equ $3C00
VIDEO_CARGA   equ $3E00
LZ_INTRO      equ $2000
PIA_ROWS      equ $FF00
PIA_LINE      equ $FF01
PIA_FIELD     equ $FF03
PIA_COLUMNS   equ $FF02
VDG_MODE      equ $FF22
SAM_PAGE_A    equ $FFCE
SAM_PAGE_B    equ $FFCF
INTRO_FIELDS  equ 720
FIM_TEXTO     equ 48

; A pilha e a página direta ficam abaixo dos buffers de vídeo.
; O IRQ é usado pela música. RESET devolve o controle ao BASIC.
visivel       equ $0300
buffer        equ $0301
posicao       equ $0303
coluna        equ $0304
duracao       equ $0305
campos        equ $0306
fluxo         equ $0307
historia      equ $0309
referencia    equ $030B
restantes     equ $030D
controle      equ $030E
bits          equ $030F
fim_video     equ $0310
espaco        equ $0312
linhas_intro  equ $0313
mensagem_fim  equ $0314
som_presente  equ $0315
som_tocando   equ $0317
atalho_intro  equ $031B
retomar_musica equ $031C
musica_demo_ativa equ $031D
lz_inicio     equ $0368
lz_mascara    equ $036A
lz_paginas    equ $036B
fim_bloco_intro equ $036C
som_tamanho   equ $036E
som_origem    equ $0370

              ifdef MUSICA
              ifdef BACKBUFFER_DIRETO
SOM_INICIO    equ $8B00
              else
SOM_INICIO    equ $8000
              endc
SOM_CONTINUAR equ SOM_INICIO+3
SOM_PAUSAR    equ SOM_INICIO+6
SOM_CAMPO     equ SOM_INICIO+9
SOM_MEIO      equ SOM_INICIO+12
SOM_TECLADO   equ SOM_INICIO+15
EFEITOS_INICIO equ SOM_INICIO+18
EFEITOS_PARAR  equ SOM_INICIO+21
EFEITOS_EVENTO equ SOM_INICIO+24
EFEITOS_CAMPO  equ SOM_INICIO+27
SOM_IRQ       equ SOM_INICIO+30
teclas_som    equ $0316
som_ciclos    equ $0318
pagina_som    equ $0319
efeitos_ativos equ $031A
              endc

              org $4000
              setdp $03
              ; Entradas estáveis para o módulo de apresentação em $0400.
              jmp inicio
              jmp preparar_fluxo
              jmp ler_byte
              jmp esperar_campo
              jmp ler_tecla_d
              jmp campo_confirmado
              jmp sincronizar_troca
              jmp ajustar_base
inicio:
              orcc #$50
              lds #$0400
              lda #$03
              tfr a,dp
              clr <campos
              clr <espaco
              clr <coluna
              clr <som_presente
              clr <som_tocando
              clr <retomar_musica
              ifdef MUSICA_SEM_EFEITOS
              clr <musica_demo_ativa
              endc
              ifdef MUSICA
              clr <efeitos_ativos
              endc
              ldd #LZ_INTRO
              std <lz_inicio
              ldd #$0304
              std <lz_mascara

              ; PIA CB1 sinaliza o fim do campo, como na galeria compilada.
              lda PIA_FIELD
              anda #$3E
              ora #$06
              sta PIA_FIELD
              lda PIA_LINE
              anda #$3E
              ora #$06
              sta PIA_LINE
              lda #$7F          ; coluna da tecla ESPAÇO no teclado
              sta PIA_COLUMNS
              pshs x
              ldx #VIDEO_CARGA
              ldd #$8080
limpar_carga:
              std ,x++
              cmpx #$4000
              bne limpar_carga
              jsr sincronizar_troca
              lda #VIDEO_CARGA/$0200
              jsr ajustar_base
              jsr esperar_campo
              puls x

              ; A tela BASIC já está oculta. Relocalize a abertura e o som.
              ldd ,x++
              std <fim_bloco_intro
              ldd ,x++
              std <som_tamanho
              ldd ,x++
              std <som_origem
              ldu #VIDEO_A
copiar_intro:
              lda ,x+
              sta ,u+
              cmpu <fim_bloco_intro
              bne copiar_intro
              ifdef MUSICA
              jsr instalar_som
              endc
              jsr VIDEO_A
              sta <atalho_intro
              ifdef MUSICA
              tst <som_tocando
              beq intro_sem_musica
              jsr SOM_PAUSAR
              inc <retomar_musica
intro_sem_musica:
              endc
              ldx #VIDEO_A
              jsr limpar_video
              ldd #LZ_RING
              std <lz_inicio
              ldd #$0708
              std <lz_mascara
              jsr sincronizar_troca
              lda #VIDEO_A/$0200
              jsr ajustar_base
              jsr esperar_campo
              sta $FFC0        ; SAM modo 6, 32 bytes por linha física
              sta $FFC3
              sta $FFC5
              ; Use a página baixa e o clock normal na demo SG24.
              sta $FFD0
              sta $FFD2
              lda VDG_MODE
              anda #$07
              sta VDG_MODE
              tst <atalho_intro
              bne demo_da_intro
              ldd #dados_instrucoes_1
              jsr carregar_instrucoes
              jsr selecionar_pagina_b
              jmp preparar_menu

demo_da_intro:
              ifdef MUSICA
              tst <som_presente
              beq demo_intro_sem_efeitos
              ifdef MUSICA_NA_DEMO
              tst <retomar_musica
              beq demo_da_intro_reiniciar
              tst <som_ciclos
              beq demo_da_intro_continuar
demo_da_intro_reiniciar:
              jsr SOM_INICIO
demo_da_intro_continuar:
              endc
              clr <retomar_musica
              ifdef MUSICA_SEM_EFEITOS
              inc <musica_demo_ativa
              else
              jsr EFEITOS_INICIO
              endc
              ifdef MUSICA_NA_DEMO
              jsr SOM_CONTINUAR
              endc
demo_intro_sem_efeitos:
              endc
              jmp iniciar_demo

voltar_primeira:
              ldx #dados_instrucoes_1
              jsr trocar_instrucoes
primeira_visivel:
              jsr esperar_instrucoes
              bcs iniciar_demo
              ldx #dados_instrucoes_2
              jsr trocar_instrucoes
              jsr esperar_instrucoes
              bcs iniciar_demo
              bne voltar_primeira

iniciar_demo:
              ; A página preta fica visível enquanto se monta a primeira tela.
              ifdef BACKBUFFER_DIRETO
              jsr selecionar_pagina_b
              ldx #VIDEO_A
              jsr limpar_video
              endc
              jsr selecionar_pagina_a
              ldx #VIDEO_B
              jsr limpar_video
              ldd #VIDEO_B
              std <buffer
              jsr reiniciar_fluxo
              jsr ler_quadro
              jsr pintar_quadro
              jsr selecionar_pagina_b
              lda #1
              sta <visivel
              ldd #VIDEO_A
              std <buffer
              ifdef BACKBUFFER_DIRETO
              ; Inicialize a outra página com o mesmo primeiro quadro. A
              ; partir daqui cada delta é aplicado uma vez ao backbuffer.
              jsr pintar_quadro
              endc

quadro_visivel:
              ifdef MUSICA
              tst <efeitos_ativos
              beq sem_disparos
              jsr EFEITOS_EVENTO
sem_disparos:
              endc
              lda <duracao
              sta <campos
              clr <mensagem_fim
              cmpa #FIM_TEXTO
              bne preparar_proximo
              inc <mensagem_fim
preparar_proximo:
              ifdef BACKBUFFER_DIRETO
              ; Prepare o próximo quadro uma única vez no backbuffer. O
              ; gerador calcula o delta a partir do conteúdo que essa página
              ; manteve desde sua última exibição.
              jsr ler_quadro
              beq fim_demo
              jsr pintar_quadro
              else
              ; Atualize a página anterior e prepare a próxima antes da troca.
              jsr pintar_quadro
              jsr ler_quadro
              beq fim_demo
              jsr pintar_quadro
              endc
              ; Se o trabalho atravessou o último campo, sincronize de novo
              ; antes de exibir a página pronta.
              lda PIA_COLUMNS
aguardar:
              lda <campos
              cmpa #1
              beq programar_troca
              jsr esperar_campo
              tst <mensagem_fim
              beq descontar_campo
              jsr ler_tecla_i
              beq abrir_menu
descontar_campo:
              dec <campos
              bra aguardar
programar_troca:
              ; F4 só passa à varredura quando o SAM recarrega o endereço.
              ; Programe a troca antes de FS e aguarde a recarga antes de
              ; reutilizar a página que ainda está em exibição.
              tst <visivel
              beq mostrar_b
              sta SAM_PAGE_A
              clr <visivel
              ldd #VIDEO_B
              bra guardar_buffer
mostrar_b:
              sta SAM_PAGE_B
              inc <visivel
              ldd #VIDEO_A
guardar_buffer:
              std <buffer
              lda PIA_COLUMNS
              jsr esperar_campo
              bra quadro_visivel

fim_demo:
              ldb <duracao
              clra
              tfr d,y
esperar_fim:
              jsr esperar_campo
              jsr ler_tecla_i
              beq abrir_menu
              leay -1,y
              bne esperar_fim
abrir_menu:
              ifdef MUSICA
              ifdef MUSICA_SEM_EFEITOS
              jsr SOM_PAUSAR
              clr <musica_demo_ativa
              else
              tst <efeitos_ativos
              beq abrir_sem_som
              ifdef MUSICA_NA_DEMO
              jsr SOM_PAUSAR
              endc
              jsr EFEITOS_PARAR
abrir_sem_som:
              endc
              endc
              lda #$7F
              sta PIA_COLUMNS
              clr <espaco
              clr <campos
              ; Se B ainda estiver visível, passe pela página preta.
              tst <visivel
              beq menu_oculto
              ldx #VIDEO_A
              jsr limpar_video
              jsr selecionar_pagina_a
menu_oculto:
              ldd #dados_instrucoes_1
              jsr carregar_instrucoes
              jsr selecionar_pagina_b
preparar_menu:
              ldx #VIDEO_A
              jsr limpar_video
              ifdef MUSICA
              tst <som_presente
              bne menu_musical
              endc
              jmp primeira_visivel

              ifdef MUSICA
menu_musical:
              ; Prepare as duas páginas antes de ligar o DAC.
              ldd #dados_instrucoes_2
              jsr preparar_fluxo
              ldy #VIDEO_A
              jsr instrucoes_no_buffer
              clr <pagina_som
              tst <retomar_musica
              beq iniciar_musica_menu
              clr <retomar_musica
              tst <som_ciclos
              beq continuar_musica_menu
iniciar_musica_menu:
              jsr SOM_INICIO
continuar_musica_menu:
              jsr SOM_CONTINUAR
menu_recontar:
              ldy #INTRO_FIELDS
menu_campo:
              jsr esperar_campo
              tst <som_ciclos
              bne menu_entrar_demo
              jsr ler_tecla_d
              beq menu_entrar_demo
              jsr SOM_TECLADO
              bita #$08
              bne menu_soltar_espaco
              tst <espaco
              bne menu_descontar
              inc <espaco
              bra menu_alternar
menu_soltar_espaco:
              clr <espaco
menu_descontar:
              leay -1,y
              bne menu_campo
menu_alternar:
              jsr SOM_MEIO
              com <pagina_som
              beq menu_pagina_um
              sta SAM_PAGE_A
              bra menu_recontar
menu_pagina_um:
              sta SAM_PAGE_B
              bra menu_recontar
menu_entrar_demo:
              jsr SOM_PAUSAR
              ; B pode mostrar a primeira página enquanto A vira o
              ; fundo preto usado para preparar o primeiro quadro.
              tst <pagina_som
              beq menu_apagar_a
              jsr selecionar_pagina_b
menu_apagar_a:
              ldx #VIDEO_A
              jsr limpar_video
              ifdef MUSICA_SEM_EFEITOS
              inc <musica_demo_ativa
              else
              jsr EFEITOS_INICIO
              endc
              ifdef MUSICA_NA_DEMO
              tst <som_ciclos
              beq demo_do_menu_continuar
              jsr SOM_INICIO
demo_do_menu_continuar:
              jsr SOM_CONTINUAR
              endc
              jmp iniciar_demo
              endc

ler_tecla_i:
              lda #$FF
              sta PIA_COLUMNS
              lda PIA_ROWS     ; O botão do joystick também usa a linha 1.
              bita #$02
              beq joystick
              lda #$FD         ; I: coluna 1, linha 1, nível baixo.
              sta PIA_COLUMNS
              lda PIA_ROWS
              bita #$02
              rts
joystick:
              lda #1
              rts

              include "intro_teclado.inc"

trocar_instrucoes:
              ; Ambas as páginas de instruções usam B. A é preta enquanto
              ; se recompõem as 192 linhas da próxima página.
              pshs x
              jsr selecionar_pagina_a
              puls x
              tfr x,d
              jsr carregar_instrucoes
selecionar_pagina_b:
              jsr sincronizar_troca
              sta SAM_PAGE_B
              bra esperar_campo
selecionar_pagina_a:
              jsr sincronizar_troca
              sta SAM_PAGE_A
              bra esperar_campo
              include "intro_video.inc"

esperar_instrucoes:
              ldy #INTRO_FIELDS
esperar_tecla:
              jsr esperar_campo
              jsr ler_tecla_d
              beq sair_por_d
              lda PIA_ROWS
              bita #$08
              bne soltou_espaco
              tst <espaco
              bne contar_intro
              inc <espaco
              andcc #$FE
              rts
soltou_espaco:
              clr <espaco
contar_intro:
              leay -1,y
              bne esperar_tecla
              andcc #$FE
              rts
sair_por_d:
              orcc #1
              rts

contar_campo:
              ; A última espera acontece com o quadro pronto, junto à troca.
              lda <campos
              cmpa #2
              bcs sem_campo
              tst PIA_FIELD
              bpl sem_campo
              ifdef MUSICA
              jsr campo_confirmado
              else
              lda PIA_COLUMNS
              endc
              dec <campos
sem_campo:
              rts

limpar_video:
              leay VIDEO_SIZE,x
              sty <fim_video
              ldd #$8080
limpar_palavra:
              std ,x++
              cmpx <fim_video
              bne limpar_palavra
              rts

carregar_instrucoes:
              jsr preparar_fluxo
              ldy #VIDEO_B
              ifdef MUSICA
instrucoes_no_buffer:
              endc
              leax VIDEO_SIZE,y
              stx <fim_video
instrucoes_celula:
              tfr y,u
              jsr ler_byte
              beq instrucoes_grafico
              ldb #12
instrucoes_repetir:
              sta ,u
              leau 32,u
              decb
              bne instrucoes_repetir
              bra instrucoes_avancar
instrucoes_grafico:
              lda #12
              sta <linhas_intro
instrucoes_pixels:
              jsr ler_byte
              sta ,u
              leau 32,u
              dec <linhas_intro
              bne instrucoes_pixels
instrucoes_avancar:
              leay 1,y
              tfr y,d
              andb #$1F
              bne instrucoes_celula
              leay 352,y
              cmpy <fim_video
              bne instrucoes_celula
              rts

reiniciar_fluxo:
              ldd #dados_compactados
              include "intro_fluxo_1.inc"

ler_quadro:
              jsr ler_byte
              beq fim_delta
              sta <duracao
              ldu #PATCH
ler_delta:
              jsr contar_campo
              jsr ler_byte
              sta ,u+
              beq quadro_lido
              cmpa #$FF
              bne ler_mosaico
              jsr ler_byte
              sta ,u+
              jsr ler_byte
              sta ,u+
ler_mosaico:
              jsr ler_byte
              sta ,u+
              ifdef BACKBUFFER_DIRETO
              cmpa #$FF
              bne ler_delta
              jsr ler_byte
              sta ,u+
              endc
              bra ler_delta
quadro_lido:
              lda <duracao
fim_delta:
              rts

pintar_quadro:
              ldu #PATCH
              ldd #$FFFF
              std <posicao
pintar_mosaico:
              jsr contar_campo
              ldb ,u+
              beq fim_delta
              cmpb #$FF
              beq salto_longo
              clra
              bra somar_posicao
salto_longo:
              ldd ,u++
somar_posicao:
              addd <posicao
              std <posicao
              ; Cada linha de texto do ZX81 corresponde a oito linhas SG24.
              lslb
              rola
              lslb
              rola
              lslb
              rola
              ldb <coluna
              andb #$1F
              addd <buffer
              tfr d,x
              clra
              ldb ,u+
              ifdef BACKBUFFER_DIRETO
              cmpb #$FF
              bne indexar_mosaico
              ldb ,u+
              addd #255
indexar_mosaico:
              endc
              lslb
              rola
              ldy #vetores_mosaicos
              ldy d,y
              cmpy #dados_mosaicos
              bcs usar_compilado
              cmpy #dados_mosaicos_pares
              bcs usar_solido
              cmpy #dados_mosaicos_linhas
              bcs usar_pares
              jsr copiar_mosaico
              bra pintar_mosaico
usar_solido:
              jsr copiar_solido
              bra pintar_mosaico
usar_pares:
              jsr copiar_pares
              bra pintar_mosaico
usar_compilado:
              jsr ,y
              bra pintar_mosaico

; Mosaicos menos frequentes chegam aqui com Y apontando para oito bytes.
; Os mais frequentes usam as rotinas geradas com as cores imediatas.
copiar_mosaico:
              ldd ,y++
              sta ,x
              stb 32,x
              ldd ,y++
              sta 64,x
              stb 96,x
              ldd ,y++
              sta 128,x
              stb 160,x
              ldd ,y
              sta 192,x
              stb 224,x
              rts

; Muitos glifos repetem cada linha física duas vezes.
copiar_pares:
              ldd ,y++
              sta ,x
              sta 32,x
              stb 64,x
              stb 96,x
              ldd ,y
              sta 128,x
              sta 160,x
              stb 192,x
              stb 224,x
              rts

copiar_solido:
              lda ,y
              sta ,x
              sta 32,x
              sta 64,x
              sta 96,x
              sta 128,x
              sta 160,x
              sta 192,x
              sta 224,x
              rts

; LZSS. O bit menos significativo do controle decide entre literal e
; referência. A referência carrega cinco bits de comprimento e onze de
; deslocamento negativo. X aponta sempre para a entrada ou para o histórico.
              include "intro_fluxo_2.inc"

              ifdef MUSICA
instalar_som:
              ; O CAS carrega o som compactado antes do programa. Mova-o
              ; para a RAM alta antes de reutilizar a memória de vídeo.
              sta $FFDF
              ifdef BACKBUFFER_DIRETO
              ; Esta fita exige 64 KiB; não precisa testar nem gravar RAM alta.
              bra memoria_alta_detectada
              else
              lda $0200
              pshs a
              ; $8200 pertence aos dados da demo. Teste RAM alta em $FEF0,
              ; depois do módulo de som, e restaure o byte.
              lda $FEF0
              pshs a
              lda #$55
              sta $0200
              lda #$A5
              sta $FEF0
              cmpa $FEF0
              bne sem_ram_alta
              lda #$5A
              sta $FEF0
              cmpa $FEF0
              bne sem_ram_alta
              lda $0200
              cmpa #$55
              bne sem_ram_alta
              puls a
              sta $FEF0
              puls a
              sta $0200
              bra memoria_alta_detectada
sem_ram_alta:
              puls a
              sta $FEF0
              puls a
              sta $0200
              sta $FFDE
              rts
              endc
memoria_alta_detectada:
              ldd <som_origem
              jsr preparar_fluxo
              ldy <som_tamanho
              ldu #SOM_INICIO
carregar_som:
              jsr ler_byte
              sta ,u+
              leay -1,y
              bne carregar_som
              ; O vetor IRQ do BASIC aponta para $FEF7 no CoCo 1/2.
              lda #$7E
              sta $FEF7
              sta $010C
              ldd #SOM_IRQ
              std $FEF8
              std $010D
              inc <som_presente
              rts
              endc

              include "port_dados.inc"
              end inicio
