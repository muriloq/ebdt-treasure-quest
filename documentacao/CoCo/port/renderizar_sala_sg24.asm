; X = destino, A = cor SG24, B = largura em bytes, Y = altura em linhas.
retangulo:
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

; X = destino, U = máscara com um nibble por byte, B = largura em bytes,
; Y = altura em linhas, A = cor SG24 sem os bits do desenho.
; Uma máscara zero conserva o byte que já está na página.
compor_mascara_sg24:
              sta cor_sprite
linha_sprite:
              pshs x,b
pixel_sprite:
              lda ,u+
              beq pixel_transparente
              ora cor_sprite
              sta ,x
pixel_transparente:
              leax 1,x
              decb
              bne pixel_sprite
              puls b,x
              leax 32,x
              leay -1,y
              bne linha_sprite
              rts

; X aponta para a página oculta limpa, U para o registro de dez bytes.
; As tabelas de arte contêm máscaras próprias, sem copiar glifos do ZX81.
renderizar_sala:
              stx pagina_oculta
              stu registro
              jsr ceu
              jsr lago
              jsr piso
              jsr paredes
              jsr corda
              jsr elevador
              jsr tesouro
              jsr obstaculos
              jsr flora_aquatica
              jmp marcadores

ceu:
              ldu registro
              lda 4,u
              bita #$C0
              beq sem_ceu
              sta atributo_ceu
              ifdef SALAS_ALEATORIAS
              anda #$1F
              ifdef TOPOS_COMPILADOS
              lsla
              lsla
              tfr a,b
              lda atributo_ceu
              bita #$20
              beq selecionar_topo
              orb #2
selecionar_topo:
              clra
              ldu #topos_compilados
              leau d,u
              ldd ,u
              beq topo_sintetico
              ldx pagina_oculta
              leax 128,x
              tfr d,u
              jsr copiar_topo
              rts
topo_sintetico:
              lda atributo_ceu
              anda #$1F
              else
              ifdef ARTE_COMPILADA
              cmpa topo_compilado_id
              bne topo_sintetico
              ldx pagina_oculta
              jmp topo_compilado
topo_sintetico:
              endc
              endc
              ldb #16
              mul
              ldu #motivos_ceu
              leau d,u
              stu motivo_topo
              ldx pagina_oculta
              leax 128,x
              lda #16
              sta repeticoes_topo
repetir_topo:
              pshs x
              ldu motivo_topo
              else
              ; Em teste, o índice seleciona uma máscara e sua posição.
              anda #$1F
              lsra
              tfr a,b
              ldx pagina_oculta
              leax 130,x
              abx
              lda atributo_ceu
              anda #$03
              ldb #16
              mul
              ldu #motivos_ceu
              leau d,u
              endc
              lda atributo_ceu
              bita #$20
              beq ceu_claro
              lda #$A0
              bra compor_ceu
ceu_claro:
              lda #$D0
compor_ceu:
              ldb #2
              ldy #8
              ifdef SALAS_ALEATORIAS
              jsr compor_mascara_sg24
              puls x
              leax 2,x
              dec repeticoes_topo
              bne repetir_topo
              rts
              else
              jmp compor_mascara_sg24
              endc
sem_ceu:
              rts

; X = destino no topo da página, U = imagem SG24 de 32 × 40 bytes.
copiar_topo:
              ldy #1280
copiar_topo_loop:
              lda ,u+
              sta ,x+
              leay -1,y
              bne copiar_topo_loop
              rts

lago:
              ldu registro
              lda 3,u
              bita #$80
              beq sem_lago
              ldx pagina_oculta
              ldy #72
              leax 3840,x
              bita #$20
              beq cor_lago
              leax 512,x
              ldy #56
cor_lago:
              bita #$40
              beq lago_ciano
              lda #$AF
              bra preencher_lago
lago_ciano:
              lda #$DF
preencher_lago:
              ldb #32
              jmp retangulo
sem_lago:
              rts

piso:
              ldu registro
              lda #$8F
              ldb 6,u
              bpl guardar_cor
              lda #$DF
guardar_cor:
              sta cor_piso
              andb #$7F
              cmpb #4
              bcs mascara_valida
              clrb
mascara_valida:
              lslb
              lslb
              ldx #mascaras_piso
              abx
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
              pshs a,b,u,x
              lda cor_piso
              ldb #1
              ldy #16
              jsr retangulo
              puls x,u,b,a
espaco_piso:
              leax 1,x
              decb
              bne celula_piso
              puls b
              decb
              bne grupo_piso
              rts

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
              cmpx #fim_posicoes
              beq fim_paredes
              ldd ,x++
              pshs x
              ldx pagina_oculta
              leax d,x
              ldb mascara_parede
              lslb
              stb mascara_parede
              bcc pular_parede
              lda #$FF
              ldb #2
              ldy #23
              jsr retangulo
pular_parede:
              puls x
              bra proxima_parede
fim_paredes:
              rts

corda:
              ldu registro
              lda 7,u
              bita #4
              beq sem_corda
              ldx pagina_oculta
              leax 784,x
              lda #$CA
              ldb #1
              ldy #75
              jmp retangulo
sem_corda:
              rts

elevador:
              ldu registro
              lda 5,u
              bita #$20
              beq sem_elevador
              ldx pagina_oculta
              leax 2836,x
              bita #$10
              beq plataforma
              leax 1280,x
plataforma:
              lda #$9F
              ldb #5
              ldy #5
              jmp retangulo
sem_elevador:
              rts

tesouro:
              ldu registro
              lda 3,u
              tfr a,b
              andb #7
              beq sem_tesouro
              ldx pagina_oculta
              ifdef ARTE_COMPILADA
              ; Os cifrões em modo texto precisam de alinhamento a 12 linhas.
              leax 1945,x
              bita #8
              beq chamar_tesouro
              leax 2304,x
chamar_tesouro:
              decb
              lslb
              ldu #tesouros_compilados
              leau b,u
              jmp [,u]
              else
              leax 2265,x
              bita #8
              beq compor_tesouro
              leax 2176,x
compor_tesouro:
              ldu #paleta_tipos
              lda b,u
              ldu #motivo_tesouro
              ifdef SALAS_ALEATORIAS
              sta cor_tipo
              tfr b,a
              deca
              ldb #16
              mul
              leau d,u
              lda cor_tipo
              endc
              ldb #2
              ldy #8
              jmp compor_mascara_sg24
              endc
sem_tesouro:
              rts

obstaculos:
              ldu registro
              lda 7,u
              bita #$80
              beq obstaculo_painel
              ldx pagina_oculta
              leax 3336,x
              lda #$EF
              ldb #16
              ldy #2
              jsr retangulo
obstaculo_painel:
              ldu registro
              lda 7,u
              bita #$40
              beq fim_obstaculos
              ldx pagina_oculta
              leax 1828,x
              bita #$20
              beq altura_paineis
              leax 2432,x
altura_paineis:
              ldb #2
              bita #$10
              beq contar_paineis
              incb
contar_paineis:
              stb paineis_restantes
proximo_painel:
              pshs x
              lda #$EF
              ldb #1
              ldy #14
              jsr retangulo
              puls x
              leax 8,x
              dec paineis_restantes
              bne proximo_painel
fim_obstaculos:
              rts

; Descritores aquáticos usam seus próprios motivos geométricos.
flora_aquatica:
              ldu registro
              lda 7,u
              bita #$08
              beq preparar_balsas
              ldx pagina_oculta
              leax 5079,x
              lda #$C0
              ldu #motivos_entidades+32
              ldb #2
              ldy #8
              jsr compor_mascara_sg24
preparar_balsas:
              ldu registro
              lda 7,u
              anda #3
              beq fim_aquatico
              sta paineis_restantes
              ldx pagina_oculta
              leax 4647,x
proxima_balsa:
              pshs x
              lda #$80
              ldu #motivos_entidades+16
              ldb #2
              ldy #8
              jsr compor_mascara_sg24
              puls x
              leax 6,x
              dec paineis_restantes
              bne proxima_balsa
fim_aquatico:
              rts

; O tipo no nibble baixo seleciona máscara e cor. O nibble alto
; indica a posição horizontal. Cada par tem sua própria faixa.
marcadores:
              ldu registro
              ldx pagina_oculta
              leax 2820,x
              lda ,u
              jsr marcador
              lda 1,u
              jsr marcador
              ldx pagina_oculta
              leax 4356,x
              lda 8,u
              jsr marcador
              lda 9,u
              jmp marcador
marcador:
              ifdef SALAS_ALEATORIAS
              ; $00 é vazio. Tipo zero com coluna não nula é a criatura 16.
              tsta
              beq sem_marcador
              endc
              tfr a,b
              anda #$0F
              ifdef SALAS_ALEATORIAS
              else
              beq sem_marcador
              endc
              pshs x,u
              sta tipo_marcador
              lsrb
              lsrb
              lsrb
              lsrb
              abx
              ifdef CRIATURAS_ANIMADAS
              ldb #4
              mul
              ldu #ciclos_compilados
              leau d,u
              tst 3,u
              beq marcador_desenho_pronto
              lda fase_sala
ciclo_reduzir_fase:
              cmpa 3,u
              bcs ciclo_desenhar
              suba 3,u
              bra ciclo_reduzir_fase
ciclo_desenhar:
              ldu ,u
              ldb #4
              mul
              leau d,u
              ldd 2,u
              leax d,x
              jsr [,u]
              else
              ifdef CRIATURAS_COMPILADAS
              ldb #4
              mul
              ldu #criaturas_compiladas
              leau d,u
              ldd ,u
              beq marcador_generico
              ldd 2,u
              leax d,x
              jsr [,u]
              bra marcador_desenho_pronto
marcador_generico:
              lda tipo_marcador
              ldu #paleta_tipos
              ldb a,u
              stb cor_tipo
              ldb #16
              mul
              ldu #motivos_entidades
              leau d,u
              lda cor_tipo
              ldb #2
              ldy #8
              jsr compor_mascara_sg24
              bra marcador_desenho_pronto
              else
              ifdef ARTE_COMPILADA
              ldb #4
              mul
              ldu #criaturas_compiladas
              leau d,u
              ldd 2,u
              leax d,x
              jsr [,u]
              bra marcador_desenho_pronto
              else
              ldu #paleta_tipos
              ldb a,u
              stb cor_tipo
              ifdef SALAS_ALEATORIAS
              else
              anda #3
              endc
              ldb #16
              mul
              ldu #motivos_entidades
              ifdef SALAS_ANIMADAS
              pshs a
              lda fase_sala
              bita #1
              beq pose_marcador
              ldu #motivos_entidades_alternativos
pose_marcador:
              puls a
              endc
              leau d,u
              lda cor_tipo
              ldb #2
              ldy #8
              jsr compor_mascara_sg24
              endc
              endc
              endc
marcador_desenho_pronto:
              puls u,x
sem_marcador:
              rts

              ifdef SALAS_ALEATORIAS
; O rodapé usa a fonte alfanumérica do VDG. Numere a partir de 001.
mostrar_numero:
              ldd sala
              addd #1
              ldx #digitos
              ldu #100
              jsr digito_decimal
              ldu #10
              jsr digito_decimal
              orb #$30
              stb ,x
              ldx pagina_oculta
              leax 5762,x
              ldy #12
rodape_linha:
              ldd digitos
              std ,x
              lda digitos+2
              sta 2,x
              leax 32,x
              leay -1,y
              bne rodape_linha
              rts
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
              endc

pagina_oculta:
              fdb 0
registro:
              fdb 0
cor_piso:
              fcb 0
mascara_parede:
              fcb 0
cor_sprite:
              fcb 0
atributo_ceu:
              fcb 0
cor_tipo:
              fcb 0
tipo_marcador:
              fcb 0
paineis_restantes:
              fcb 0
              ifdef SALAS_ALEATORIAS
motivo_topo:
              fdb 0
repeticoes_topo:
              fcb 0
digitos:
              fcb 0,0,0
              endc

