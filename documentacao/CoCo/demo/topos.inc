; Os dados do céu são carregados no fim da fita. Copie-os sem compressão
; para o vão entre os dois buffers de vídeo.
SKY_RAM       equ $1C00
SKY_RAM_END   equ $2380       ; 1.280 bytes de máscaras, paletas e dígitos
SKY_SECOND    equ $7400       ; $6800 + 96 linhas de 32 bytes
sky_pattern   equ $3C53
sky_variant   equ $3C54
sky_bitmap    equ $3C55
sky_ink       equ $3C57
sky_clear     equ $3C59
sky_scan      equ $3C5A
sky_bytes     equ $3C5B
sky_bits      equ $3C5C
sky_count     equ $3C5D
sky_number    equ $3C5E

sky_install:
              ldu #sky_blob
              ldx #SKY_RAM
sky_copy:
              lda ,u+
              sta ,x+
              cmpx #SKY_RAM_END
              bne sky_copy
              rts

sky_primeira:
              ifdef SCROLL_DIRETO
              jsr limpar_buffer
              lda <pagina
              suba #2
              sta <sky_pattern
              ldx <buffer
              leax 1568,x
              jsr sky_card
              jsr apresentar
              jmp scroll_direto_mostra
              else
              ifdef SCROLL
              clr <scroll_fase
              jsr scroll_compor
              jsr limpar_buffer
              lda <pagina
              suba #2
              lsla
              sta <sky_pattern
              ldx #SCROLL_RAM
              jsr sky_card
              inc <sky_pattern
              ldx #SKY_SECOND
              jsr sky_card
              jmp scroll_mostra
              else
              ; Desenhe as duas variantes diretamente na página oculta.
              jsr limpar_buffer
              lda <pagina
              suba #2
              sta <sky_pattern
              ldx <buffer
              leax 1568,x           ; margem superior de 49 linhas
              jsr sky_card
              jsr apresentar
sky_espera_tecla:
              jsr campo
              ldx #estado_teclas
              ldb #$7F
              jsr ler_controles
              bitb #TECLA_DIREITA+TECLA_ESPACO
              bne sky_proximo
              bitb #TECLA_ESQUERDA
              bne sky_anterior
              bra sky_espera_tecla
sky_proximo:
              inc <pagina
              lda <pagina
              cmpa #34
              bne sky_mudar_pagina
              clr <pagina
              bra sky_mudar_pagina
sky_anterior:
              tst <pagina
              bne sky_anterior_decrementa
              lda #33
              sta <pagina
              bra sky_mudar_pagina
sky_anterior_decrementa:
              dec <pagina
sky_mudar_pagina:
              jmp nova_pagina
              endc
              endc

sky_card:
              jsr sky_caption
              clr <sky_variant
              jsr sky_draw
              leax 64,x
              inc <sky_variant
              jmp sky_draw

sky_caption:
              clra
              ldb <sky_pattern
              lslb
              ldy #sky_digits
              ldd d,y
              std <sky_number
              lda #12
              sta <sky_count
sky_caption_row:
              ldd #$140F       ; TO
              std ,x
              ldd #$100F       ; PO
              std 2,x
              ldd #$2020
              std 4,x
              ldd <sky_number
              std 6,x
              leax 32,x
              dec <sky_count
              bne sky_caption_row
              rts

sky_draw:
              lda #40
              ldb <sky_pattern
              mul
              ldy #sky_masks
              leay d,y
              sty <sky_bitmap
              lda #18
              ldb <sky_pattern
              mul
              ldy #sky_palettes
              leay d,y
              tst <sky_variant
              beq sky_palette_ok
              leay 9,y
sky_palette_ok:
              lda ,y+
              sta <sky_clear
              sty <sky_ink
              clr <sky_scan
sky_line:
              ldy <sky_bitmap
              ldb <sky_scan
              andb #$FC        ; quatro bytes de máscara por quatro linhas
              leau b,y
              ldy <sky_ink
              ldb <sky_scan
              andb #7
              ldb b,y
              lda #4
              sta <sky_bytes
sky_mask_byte:
              lda ,u+
              sta <sky_bits
              lda #8
              sta <sky_count
              lda <sky_clear
sky_pixel:
              lsl <sky_bits
              bcc sky_background
              stb ,x+
              bra sky_pixel_ok
sky_background:
              sta ,x+
sky_pixel_ok:
              dec <sky_count
              bne sky_pixel
              dec <sky_bytes
              bne sky_mask_byte
              inc <sky_scan
              lda <sky_scan
              cmpa #40
              bne sky_line
              rts
