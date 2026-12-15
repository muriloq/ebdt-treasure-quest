; Em Busca dos Tesouros para Tandy Color Computer 1/2 com 64 KiB
; Edição portuguesa com capa Wobblemode e áudio triangular/PCM
; SPDX-FileCopyrightText: Murilo Saraiva de Queiroz
; SPDX-License-Identifier: GPL-3.0-only
; Jogo original de Tadeu Curinga da Silva. Porte CoCo de Murilo Saraiva de Queiroz.
; Música de Pedro Pimenta. Arte de Bitnamic. Wobblemode de Simon Jonassen e John Christopher.
; Código do jogo e do porte sob a GNU General Public License, versão 3.
; Consulte LICENCA.md para os créditos e os termos da música, da arte e das demais contribuições.
;
; MAPA DO FONTE
;   Carga     MODULO_CARGA_SOM, MODULO_CARGA_JOGO, MODULO_CARGA_DISCO
;   Capa      MODULO_CAPA, MODULO_BITMAP
;   Abertura  MODULO_INTRO, MODULO_ABERTURA, MODULO_FAIXAS
;   Partida   MODULO_JOGO
;   Serviços  MODULO_AUDIO (som, menus, replay, cena e inimigos)
;
; ÍNDICE GRÁFICO
;   Kid e tesouros   kid_poses, kid_poses_meio, kid_poses_morte, kid_tesouros_demo
;   Criaturas        inimigos_quadros → inimigo_pose_N → inimigos_linhas
;   Animais do lago  jacare_lago_fechado, jacare_lago_aberto, aranha_pose_fechada,
;                    aranha_pose_aberta, animais_linhas_compiladas
;   Carapeba e nado  inimigo_carapeba_cinza, kid_nado_cabecas, kid_nado_corpos
;   Abertura         intro_compilar_sprite gera rotinas no cache em RAM
;
; ÍNDICE DE ÁUDIO
;   Música           musica_irq.inc, musica_player.inc, musica_pcm.inc
;   Partitura        tabela_vozes, voz_dados_0 a voz_dados_3
;   Efeitos          efeitos.asm, tabela_efeitos, efeito_irq_linha
;   Código gravável  procure AUTOMODIFICAÇÃO nos operandos e no IRQ do jogo
;
; CICLO DE EXECUÇÃO
;   A fita expande áudio e capa no primeiro EXEC e prepara o jogo no segundo.
;   O disco repõe os mesmos módulos a partir dos blocos DECB.
;   O controlador em $7C00 exibe a capa musical, pausa o som na abertura
;   animada e passa ao jogo. O menu de instruções reinicia a partitura.
;
; INTERFACES E MEMÓRIA
;   $2200–$2206  Vetores da capa. $2206 recebe o bitmap já em VRAM pelo disco.
;   $4000–$4012  Vetores do jogo. $4000 é a entrada das instruções.
;   $7C00–$7C2A  Vetores da abertura após a carga. O carregador DECB usa a
;                mesma área antes da abertura, com entradas em $7C00/$7C02.
;   $8000–$8093  Vetores de áudio e serviços em RAM alta.
;   $0300–$03FF  Página direta compartilhada. A fase ativa determina a
;                interpretação dos bytes reutilizados pelo menu e pela abertura.
;   SG24         Páginas A/B em $0400/$2400, 32 bytes por linha e 192 linhas.
;                Cada byte controla duas metades de 4 × 1 pixels com a mesma cor.
;
; As entradas fixas acima são JMPs de três bytes, exceto os dois BRA
; do carregador DECB. Preserve a posição e a ordem desses vetores.
; Veja os contratos junto às rotinas para registradores, flags e estado.
; O código que altera seus operandos imediatos e gera rotinas em execução
; pressupõe RAM gravável. As rotinas de áudio e vídeo têm timing próprio.
;
; MONTAGEM
;   Selecione um MODULO_* por chamada ao montador. As origens se sobrepõem
;   porque os módulos entram em RAM em fases distintas.
;   Da raiz, com Ghidra 12.2 e JDK 25:
;   GHIDRA_HOME=/caminho/ghidra_12.2_PUBLIC python3 -m CoCo.port.montar_fonte_unico --output /tmp/ebdt-coco-completo
;   Os dados da edição estão em FCB/FDB. Python compacta os módulos e
;   empacota CAS/DSK. Consulte LICENCA.md e LICENSES/GPL-3.0-only.txt.
;
; ARQUIVO GERADO. Edite os módulos em CoCo/port e regenere com:
;   python3 -m CoCo.port.gerar_fonte_unico
;   Use --check para comparar o resultado com este arquivo.

; ========================================================================
; MODULO_CARGA_SOM
; Expande áudio e capa no primeiro EXEC da fita.
    ifdef MODULO_CARGA_SOM
; Primeiro EXEC: áudio/capa DEFLATE. Segundo EXEC: jogo LZSS.

; --- Entrada da fita e reconstrução da capa ---
; Salva o contexto BASIC, mapeia a RAM alta e expande os fluxos DEFLATE.
; A faixa final da capa passa por $2000 para preservar o BASIC em $1E01.
               org $2D00          ; a área temporária da capa termina em $2CFF
KID_CARGA_DESTINO equ $8000
               pshs cc,a,b,x,y,u
               orcc #$50
               sta $FFDF
               ldx #kid_audio_compactado
               ldu #KID_CARGA_DESTINO
               ldd ,x++
               addd #KID_CARGA_DESTINO
               tfr d,y
               bsr kid_inflate
               ; Preserve também o lançador BASIC quando começa em $1E01.
               ; As tabelas DEFLATE terminam em $2A80; a cópia fica depois.
               pshs x
               ldx #$1E00
               ldu #$2B00
               bsr kid_copiar_512
               puls x
               leax 2,x          ; salte o tamanho compactado da capa
               ldu #$0800
               ldy #$2000
               bsr kid_inflate
               pshs x
               ldx #$1E00
               ldu #$2000
               bsr kid_copiar_512 ; guarde a última faixa sem ocupar o BASIC
               ldx #$2B00
               ldu #$1E00
               bsr kid_copiar_512
               puls x
               ldu #$2200
               bsr kid_copiar_capa
               sta $FFDE
               puls cc,a,b,x,y,u,pc


; --- Cópias da carga ---
; X = origem, U = destino. O bloco fixo copia 256 palavras.
; Na cópia da capa, Y recebe o comprimento em bytes do cabeçalho em X.
kid_copiar_512:
               ldy #256
kid_copiar_512_word:
               ldd ,x++
               std ,u++
               leay -1,y
               bne kid_copiar_512_word
               rts

kid_copiar_capa:
               ldy ,x++
kid_copiar_capa_byte:
               lda ,x+
               sta ,u+
               leay -1,y
               bne kid_copiar_capa_byte
               rts

; --- kid_inflate.inc ---
; DEFLATE bruto, RFC 1951: blocos stored, fixed e dynamic.
; X = origem, U = destino, Y = fim exclusivo do destino.
; Retorna X após o último byte do fluxo e U no fim do destino.
; Executado apenas durante a primeira carga, com IRQ/FIRQ mascarados.
; Histórico no próprio destino; tabelas temporárias $2400-$2A7F.
; Não modifica o módulo musical depois de expandido em $8000.
inf_src       equ $2400
inf_start     equ $2402
inf_end       equ $2404
inf_buf       equ $2406
inf_bits      equ $2407
inf_final     equ $2408
inf_n         equ $2409
inf_val       equ $240A
inf_code      equ $240C
inf_first     equ $240E
inf_index     equ $2410
inf_loop      equ $2412
inf_lengths   equ $2413
inf_counts    equ $2415
inf_symbols   equ $2417
inf_total     equ $2419
inf_i         equ $241B
inf_lit       equ $241D
inf_dist      equ $241F
inf_clen      equ $2421
inf_write     equ $2423
inf_lens_end  equ $2425
inf_previous  equ $2427
inf_repeat    equ $2428
inf_length    equ $242A
inf_extra     equ $242C
inf_lcount    equ $2480
inf_dcount    equ $24A0
inf_offsets   equ $24C0
inf_lens      equ $2500
inf_lsymbol   equ $2800
inf_dsymbol   equ $2A40

kid_inflate:
              stx inf_src
              stu inf_start
              sty inf_end
              clr inf_bits
inf_block:
              ldb #1
              jsr inf_getbits
              stb inf_final
              ldb #2
              jsr inf_getbits
              tstb
              beq inf_stored
              cmpb #1
              beq inf_fixed
              cmpb #2
              bne inf_bad
              jsr inf_dynamic
              jmp inf_codes
inf_bad:
              ; Bloco inválido: não prossiga com áudio/código corrompido.
              bra inf_bad
inf_stored:
              clr inf_bits
              ldx inf_src
              ldb ,x+
              lda ,x+
              tfr d,y
              coma
              comb
              cmpb ,x+
              bne inf_bad
              cmpa ,x+
              bne inf_bad
              cmpy #0
              beq inf_stored_done
inf_stored_byte:
              cmpu inf_end
              bcc inf_bad
              lda ,x+
              sta ,u+
              leay -1,y
              bne inf_stored_byte
inf_stored_done:
              stx inf_src
              jmp inf_block_done
inf_fixed:
              ldx #inf_lens
              ldy #144
              ldb #8
              bsr inf_fill
              ldy #112
              ldb #9
              bsr inf_fill
              ldy #24
              ldb #7
              bsr inf_fill
              ldy #8
              ldb #8
              bsr inf_fill
              ldd #288
              std inf_lit
              ldy #32
              ldb #5
              bsr inf_fill
              ldd #32
              std inf_dist
              jsr inf_build_trees
              jmp inf_codes
inf_fill:
              stb ,x+
              leay -1,y
              bne inf_fill
              rts

; Lê um bit em C, preservando os registradores.
inf_bit:
              pshs a,x
              tst inf_bits
              bne inf_bit_ready
              ldx inf_src
              lda ,x+
              stx inf_src
              sta inf_buf
              lda #8
              sta inf_bits
inf_bit_ready:
              lsr inf_buf
              dec inf_bits
              puls a,x,pc

; B bits (0..13), retorna D; preserva X/Y/U.
inf_getbits:
              pshs x
              stb inf_n
              clr inf_val
              clr inf_val+1
              ldx #1
              tstb
              beq inf_bits_done
inf_bits_loop:
              bsr inf_bit
              bcc inf_bits_zero
              tfr x,d
              ora inf_val
              orb inf_val+1
              std inf_val
inf_bits_zero:
              tfr x,d
              lslb
              rola
              tfr d,x
              dec inf_n
              bne inf_bits_loop
inf_bits_done:
              ldd inf_val
              puls x,pc

; Huffman canônico: X = contagens por comprimento, Y = símbolos.
; Retorna D = símbolo, preserva X/Y/U.
inf_decode:
              pshs x,y
              clr inf_code
              clr inf_code+1
              clr inf_first
              clr inf_first+1
              clr inf_index
              clr inf_index+1
              lda #15
              sta inf_loop
              leax 2,x
inf_decode_bit:
              bsr inf_bit
              rol inf_code+1
              rol inf_code
              ldd inf_code
              subd inf_first
              cmpd ,x
              bcs inf_decode_found
              ldd inf_index
              addd ,x
              std inf_index
              ldd inf_first
              addd ,x++
              lslb
              rola
              std inf_first
              dec inf_loop
              bne inf_decode_bit
              jmp inf_bad
inf_decode_found:
              addd inf_index
              lslb
              rola
              ldd d,y
              puls x,y,pc

; Monta contagens e símbolos ordenados a partir dos comprimentos.
; X = comprimentos, Y = contagens, inf_symbols / inf_total definidos.
inf_construct:
              stx inf_lengths
              sty inf_counts
              pshs x
              tfr y,x
              ldy #16
              clra
              clrb
inf_clear_count:
              std ,x++
              leay -1,y
              bne inf_clear_count
              puls x
              ldy inf_total
inf_count_length:
              clra
              ldb ,x+
              cmpb #15
              bls inf_length_valid
              jmp inf_bad
inf_length_valid:
              lslb
              rola
              pshs x,y
              ldx inf_counts
              leax d,x
              ldd ,x
              addd #1
              std ,x
              puls x,y
              leay -1,y
              bne inf_count_length
              ldx inf_counts
              leax 2,x
              ldy #inf_offsets+2
              lda #15
              sta inf_loop
              clra
              clrb
inf_make_offsets:
              std ,y++
              addd ,x++
              dec inf_loop
              bne inf_make_offsets
              clr inf_i
              clr inf_i+1
              ldx inf_lengths
inf_sort:
              clra
              ldb ,x+
              beq inf_sort_next
              lslb
              rola
              ldy #inf_offsets
              leay d,y
              pshs y
              ldd ,y
              lslb
              rola
              ldy inf_symbols
              leay d,y
              ldd inf_i
              std ,y
              puls y
              ldd ,y
              addd #1
              std ,y
inf_sort_next:
              ldd inf_i
              addd #1
              std inf_i
              cmpd inf_total
              bne inf_sort
              rts

inf_dynamic:
              ldb #5
              jsr inf_getbits
              addd #257
              std inf_lit
              ldb #5
              jsr inf_getbits
              addd #1
              std inf_dist
              ldb #4
              jsr inf_getbits
              addd #4
              std inf_clen
              ldx #inf_lens
              ldy #19
              clrb
              jsr inf_fill
              ldx #inf_order
inf_read_clen:
              clra
              ldb ,x+
              ldy #inf_lens
              leay d,y
              ldb #3
              jsr inf_getbits
              stb ,y
              ldd inf_clen
              subd #1
              std inf_clen
              bne inf_read_clen
              ldd #19
              std inf_total
              ldd #inf_lsymbol
              std inf_symbols
              ldx #inf_lens
              ldy #inf_lcount
              jsr inf_construct
              ldd inf_lit
              addd inf_dist
              addd #inf_lens
              std inf_lens_end
              ldx #inf_lens
              stx inf_write
              clr inf_previous
inf_read_lengths:
              ldx #inf_lcount
              ldy #inf_lsymbol
              jsr inf_decode
              cmpd #16
              bcc inf_repeat_length
              stb inf_previous
              ldy #1
              bra inf_write_lengths
inf_repeat_length:
              cmpb #16
              bne inf_repeat_zero
              ldx inf_write
              cmpx #inf_lens
              bne inf_repeat_previous
              jmp inf_bad
inf_repeat_previous:
              ldb #2
              jsr inf_getbits
              addd #3
              tfr d,y
              bra inf_write_lengths
inf_repeat_zero:
              cmpb #17
              bne inf_repeat_long
              ldb #3
              jsr inf_getbits
              addd #3
              bra inf_zero_count
inf_repeat_long:
              ldb #7
              jsr inf_getbits
              addd #11
inf_zero_count:
              tfr d,y
              clr inf_previous
inf_write_lengths:
              ldx inf_write
              ldb inf_previous
inf_write_length:
              cmpx inf_lens_end
              bcs inf_write_valid
              jmp inf_bad
inf_write_valid:
              stb ,x+
              leay -1,y
              bne inf_write_length
              stx inf_write
              cmpx inf_lens_end
              bcc inf_build_trees
              bra inf_read_lengths
inf_build_trees:
              ldd inf_lit
              std inf_total
              ldd #inf_lsymbol
              std inf_symbols
              ldx #inf_lens
              ldy #inf_lcount
              jsr inf_construct
              ldd inf_dist
              std inf_total
              ldd #inf_dsymbol
              std inf_symbols
              ldx #inf_lens
              ldd inf_lit
              leax d,x
              ldy #inf_dcount
              jmp inf_construct

inf_codes:
              ldx #inf_lcount
              ldy #inf_lsymbol
              jsr inf_decode
              cmpd #256
              beq inf_block_done
              bhi inf_match
              cmpu inf_end
              bcs inf_put_literal
              jmp inf_bad
inf_put_literal:
              stb ,u+
              bra inf_codes
inf_block_done:
              tst inf_final
              bne inf_done
              jmp inf_block
inf_done:
              cmpu inf_end
              beq inf_size_ok
              jmp inf_bad
inf_size_ok:
              ldx inf_src
              rts
inf_match:
              subd #257
              cmpd #28
              bls inf_match_valid
              jmp inf_bad
inf_match_valid:
              std inf_repeat
              ldx #inf_length_extra
              ldb d,x
              stb inf_extra
              ldd inf_repeat
              lslb
              rola
              ldx #inf_length_base
              ldd d,x
              std inf_length
              ldb inf_extra
              jsr inf_getbits
              addd inf_length
              std inf_length
              ldx #inf_dcount
              ldy #inf_dsymbol
              jsr inf_decode
              cmpd #29
              bls inf_distance_valid
              jmp inf_bad
inf_distance_valid:
              std inf_repeat
              ldx #inf_distance_extra
              ldb d,x
              stb inf_extra
              ldd inf_repeat
              lslb
              rola
              ldx #inf_distance_base
              ldd d,x
              std inf_repeat
              ldb inf_extra
              jsr inf_getbits
              addd inf_repeat
              std inf_repeat
              tfr u,d
              subd inf_repeat
              cmpd inf_start
              bcc inf_distance_ok
              jmp inf_bad
inf_distance_ok:
              tfr d,x
              ldy inf_length
inf_copy_match:
              cmpu inf_end
              bcs inf_copy_valid
              jmp inf_bad
inf_copy_valid:
              lda ,x+
              sta ,u+
              leay -1,y
              bne inf_copy_match
              jmp inf_codes

inf_order:
              fcb 16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15
inf_length_base:
              fdb 3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31
              fdb 35,43,51,59,67,83,99,115,131,163,195,227,258
inf_length_extra:
              fcb 0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2
              fcb 3,3,3,3,4,4,4,4,5,5,5,5,0
inf_distance_base:
              fdb 1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193
              fdb 257,385,513,769,1025,1537,2049,3073,4097,6145
              fdb 8193,12289,16385,24577
inf_distance_extra:
              fcb 0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6
              fcb 7,7,8,8,9,9,10,10,11,11,12,12,13,13
kid_audio_compactado:
    endc

; ========================================================================
; MODULO_CARGA_JOGO
; Expande o motor do jogo em $4000.
    ifdef MODULO_CARGA_JOGO
; Primeiro EXEC: áudio/capa DEFLATE. Segundo EXEC: jogo LZSS.
               org $0400
KID_CARGA_DESTINO equ $4000
               lds #$0400
               orcc #$50
               sta $FFDF
               ldx #kid_audio_compactado
               ldu #KID_CARGA_DESTINO
               ldd ,x++
               addd #KID_CARGA_DESTINO
               tfr d,y
               bsr kid_descompactar
               jmp KID_CARGA_DESTINO

; --- kid_descompactar.inc ---
; X = fluxo, U = destino, Y = fim exclusivo. Retorna X após o fluxo.
kid_descompactar:
               sty kid_lz_fim
kid_lz_grupo:
               lda ,x+
               sta kid_lz_controle
               lda #8
               sta kid_lz_bits
kid_lz_token:
               lsr kid_lz_controle
               bcs kid_lz_referencia
               lda ,x+
               sta ,u+
               bra kid_lz_avancar
kid_lz_referencia:
               ldd ,x++
               pshs a
               lsra
               lsra
               lsra
               adda #3
               sta kid_lz_repeticoes
               puls a
               ora #$F8
               leay d,u
kid_lz_copiar:
               lda ,y+
               sta ,u+
               dec kid_lz_repeticoes
               bne kid_lz_copiar
kid_lz_avancar:
               cmpu kid_lz_fim
               beq kid_lz_pronto
               dec kid_lz_bits
               bne kid_lz_token
               bra kid_lz_grupo
kid_lz_pronto:
               rts

kid_lz_fim:
               fdb 0
kid_lz_controle:
               fcb 0
kid_lz_bits:
               fcb 0
kid_lz_repeticoes:
               fcb 0
kid_audio_compactado:
    endc

; ========================================================================
; MODULO_CARGA_DISCO
; Instala os blocos carregados pelo Disk BASIC.
    ifdef MODULO_CARGA_DISCO
; Pontos de entrada dos arquivos DECB. Carregados pelo Disk BASIC em $7C00.
               org $7c00
               bra copiar_audio
               bra iniciar_jogo
RAM_TESTE      equ $2FFF
CAPA_ENTRADA_DISCO equ $2206


; --- Primeira fase DECB ---
; Os blocos MOTOR e DADOS chegam por $3000. O teste em RAM
; grava em $2FFF se existe RAM alta e restaura os bytes sondados.
copiar_audio:
               pshs cc,a,b,x,y,u
               orcc #$50
               sta $ffdf
               ; Teste a RAM alta sem deixar alterações, inclusive se ela
               ; espelhar $0000 numa máquina com menos de 64 KiB.
               clr RAM_TESTE
               lda $8000
               ldb $0000
               pshs a,b
               com $8000
               cmpa $8000
               beq sem_ram_alta
               cmpb $0000
               bne sem_ram_alta
               inc RAM_TESTE
sem_ram_alta:
               puls a,b
               sta $8000
               stb $0000
               tst RAM_TESTE
               beq voltar_basico
               ldx #$3000
               ldu ,x++
               ldy ,x++
               bsr copiar
voltar_basico:
               sta $ffde
               puls cc,a,b,x,y,u,pc


; --- Segunda fase DECB ---
; Desliga o motor, instala capa e introdução e salta para o bootstrap.
iniciar_jogo:
               orcc #$50
               clr $ff40         ; Pare o motor do RS-DOS antes de deixar o BASIC.
               lds #$0400
               sta $ffdf
               ; PCLEAR 4 permite carregar a capa em $0E00-$25FF. Uma vez
               ; fora do BASIC, a cópia descendente pode ir direto à VRAM.
               ldx #$0e00
               ldu #$05e0
               ldy #$1800
               bsr copiar
               ldx $27f8         ; Auxiliares da capa, guardados após o áudio.
               ldy $27fa
               ldu #$2200
               bsr copiar
               ldd #CAPA_ENTRADA_DISCO ; Entrada da capa que já está na VRAM.
               std $2201
               ldu $27fc
               pshs u
               ldy $27fe
               ldx #$2800
               bsr copiar        ; Para baixo, preservando a origem sobreposta.
               puls x
               jmp ,x


; --- Cópia linear DECB ---
; X = origem, U = destino, Y = quantidade de bytes, maior que zero.
; Retorna X e U após o bloco e Y zerado. A cópia avança dos endereços baixos.
copiar:
               lda ,x+
               sta ,u+
               leay -1,y
               bne copiar
               rts
    endc

; ========================================================================
; MODULO_CAPA
; Exibe a capa Wobblemode e toca a trilha.
    ifdef MODULO_CAPA

; --- Dependências do áudio, RESET e buffer ---
; Módulo transitório, copiado pelo primeiro carregador da fita.
SOM_INICIO    equ $8000
SOM_CONTINUAR equ $8003
SOM_TECLADO   equ $800F
SOM_CAMPO_CAPA equ $8009         ; avance sem reiniciar a partitura
INTRO_BOTAO   equ $7C2A
RST_FLAG      equ $0071
RST_BASICO    equ $0072
RST_RAM       equ $FFFE
som_tocando   equ $0317
som_ciclos    equ $0318
som_hs_capa   equ $0340          ; 6 em NTSC, 5 em PAL
som_amostras  equ $0341
CAPA_PIXELS   equ $05E0


; --- Vetores da capa ---
; $2200 copia o bitmap da fita. $2206 recebe o bitmap já copiado pelo disco.
; $2203 apaga a exibição. O código salva e restaura os vetores de RESET.
              org $2200
              setdp $03
              jmp kid_capa
              jmp kid_capa_preto
              jmp kid_capa_configurar  ; $2206: o disco já pôs a imagem na VRAM
kid_capa:
              ; A primeira carga já expandiu a capa sem tocar no áudio.
              ; A faixa final ficou em $2000 para preservar BASIC em $1E01.
              ldx #$0800
              ldu #CAPA_PIXELS
kid_capa_copiar:
              ldd ,x++
              std ,u++
              cmpx #$1E00
              bne kid_capa_copiar
              ldx #$2000
kid_capa_copiar_fim:
              ldd ,x++
              std ,u++
              cmpx #$2200
              bne kid_capa_copiar_fim
kid_capa_configurar:
              ldx #CAPA_PIXELS+$1800
              ldd #$8080             ; linha de guarda mostrada no campo deslocado
kid_capa_guarda:
              std ,x++
              cmpx #CAPA_PIXELS+$1820
              bne kid_capa_guarda
              sts capa_pilha
              lda RST_FLAG
              sta capa_flag_anterior
              ldd RST_BASICO
              std capa_basico_anterior
              ldd RST_RAM
              std capa_ram_anterior
              ldd #kid_capa_reset
              std RST_BASICO
              std RST_RAM
              lda #$55
              sta RST_FLAG

; --- Entrada visual e trilha da capa ---
kid_capa_exibir:
              jsr kid_capa_campo
              jsr mostra_base
              jsr kid_capa_campo
              jsr mostra_modo
              jsr SOM_INICIO
              lda #$7F
              sta $FF02
              jsr SOM_CONTINUAR
              ; SOM_INICIO retorna após a borda de subida de FS.
              ; Chegue à borda de descida com a IRQ normal ligada.
              clr capa_fase
              ldb #$34
              stb $FF03
              lda $FF02
              lda #64
              ldb <som_hs_capa
              cmpb #6
              beq capa_inicio_ntsc
              adda #8
capa_inicio_ntsc:
              jsr capa_marcar_amostra
kid_capa_esperar:
              bsr kid_capa_teclado
              bne kid_capa_esperar
kid_capa_soltar:
              tst <som_ciclos
              bne kid_capa_sair
              bsr kid_capa_teclado
              beq kid_capa_soltar
kid_capa_sair:
              lda capa_flag_anterior
              sta RST_FLAG
              ldd capa_basico_anterior
              std RST_BASICO
              ldd capa_ram_anterior
              std RST_RAM
              bra kid_capa_preto

kid_capa_teclado:
              jsr capa_wobble_campo
              jsr SOM_CAMPO_CAPA
              tst <som_ciclos
              bne kid_capa_botao
              jsr INTRO_BOTAO
              bne kid_capa_botao
              jsr SOM_TECLADO
              bita #8
              rts
kid_capa_botao:
              clra
              rts

; A página de texto 2000 fica entre a abertura e o programa de capa.
kid_capa_preto:
              ldx #$2000
              ldd #$8080
kid_capa_limpar:
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              cmpx #$2200
              bne kid_capa_limpar
              lda #$36
              sta $FF03
              lda $FF02
              bsr kid_capa_campo
              sta $FFC6
              sta $FFC8
              sta $FFCA
              sta $FFCC
              sta $FFCF
              sta $FFD0
              sta $FFD2
              bsr kid_capa_campo
              sta $FFC0
              sta $FFC2
              sta $FFC4
              lda $FF22
              anda #7
              sta $FF22
              rts

kid_capa_campo:
              tst $FF03
              bpl kid_capa_campo
              lda $FF02
              rts


; --- RESET durante a capa ---
; O warm start do BASIC exige NOP na entrada apontada por $0072.
; A entrada também serve ao vetor da CPU se o SAM mantiver a RAM mapeada.
kid_capa_reset:
              nop
              orcc #$50
              lds capa_pilha
              lda #3
              tfr a,dp
              sta $FFDA           ; SAM: 64 KiB, banco inferior em zero
              sta $FFDD
              sta $FFD4
              sta $FFDF           ; habilite a RAM alta que contém a trilha
              clr <som_tocando
              ; Restabeleça os registradores de direção dos dois PIAs.
              clr $FF01
              clr $FF03
              clr $FF21
              clr $FF23
              clr $FF00
              ldd #$FFFE
              sta $FF02
              stb $FF20
              lda #$F8
              sta $FF22
              lda #$36
              sta $FF01
              lda #$34
              sta $FF21
              sta $FF23           ; silencie o DAC enquanto o vídeo é refeito
              jsr kid_capa_preto

              jmp kid_capa_exibir


; --- Alternância de campos e temporização do SAM ---
; Sincronização do SAM baseada no kernel de Simon Jonassen.
; A IRQ sintetiza amostras a cada três HS. Conte as últimas bordas
; com a IRQ mascarada para escrever V2 nas linhas 70/71 (120/121 em PAL).
capa_wobble_campo:
              clrb
              lda <som_hs_capa
              cmpa #6
              beq capa_linhas_ntsc
              ldb #2
capa_linhas_ntsc:
              com capa_fase
              bne capa_alvo
              incb
capa_alvo:
              lda capa_proxima
capa_esperar_amostra:
              cmpa <som_amostras
              bne capa_esperar_amostra
              orcc #$10
              lda $FF02             ; espere uma nova borda de FS
              jsr kid_capa_campo
              sta $FFC4             ; V2=0, SAM modo 2
              lda <som_amostras
              adda #23
              bitb #2
              beq capa_amostras_ntsc
              adda #16
capa_amostras_ntsc:
              tst $FF00             ; descarte o HS de FS e mantenha a fase do DAC
              andcc #$EF
capa_amostras_vblank:
              cmpa <som_amostras
              bne capa_amostras_vblank
              orcc #$10
              tstb
              beq capa_hs_final
capa_esperar_hs:
              tst $FF01
              bpl capa_esperar_hs
              lda $FF00
              decb
              bne capa_esperar_hs
capa_hs_final:
              tst $FF01
              bpl capa_hs_final
capa_sam_ativo:
              sta $FFC5             ; V2=1, SAM modo 6
              lda #62               ; deixe a IRQ tocar até perto do próximo FS
              bsr capa_marcar_amostra
              andcc #$EF
              rts

capa_marcar_amostra:
              adda <som_amostras
              sta capa_proxima
              rts
capa_proxima:
              fcb 0


; --- Estado temporário e vetores preservados ---
capa_fase:
              fcb 0
capa_flag_anterior:
              fcb 0
capa_basico_anterior:
              fdb 0
capa_ram_anterior:
              fdb 0
capa_pilha:
              fdb 0

; --- ../../mostra.asm ---

; F0–F6 selecionam a base em unidades de 512 bytes.
mostra_base:
        sta     $FFC7           ; $0600, base acima da pilha
        sta     $FFC9           ; $0400, página A
        sta     $FFD0
        sta     $FFCA
        sta     $FFCC
        sta     $FFCE
        sta     $FFD2
        rts

mostra_modo:
        sta     $FFC0           ; SAM 6, 32 bytes por linha
        sta     $FFC3
        sta     $FFC5
        lda     $FF22
        anda    #$07
        ora     #$08            ; VDG em alfanumérico/SG4, conjunto laranja
        sta     $FF22
        rts

              end
    endc

; ========================================================================
; MODULO_BITMAP
; Buffer Wobblemode de 6.144 bytes.
    ifdef MODULO_BITMAP
    org $0000
bitmap_wobblemode:
; Linhas de vídeo 000 a 015.
    fcb $80,$80,$80,$D1,$80,$D1,$B3,$F3,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$D1,$80,$D1,$B3,$F3,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$D1,$80,$D1,$B3,$F3,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$F8,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$D1,$80,$D1,$B3,$F3,$80,$80,$80,$80,$D4,$80,$BC,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$0A,$F8,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$D1,$80,$D1,$B3,$F3,$80,$BC,$F4,$F8,$F4,$F8,$DC,$B4
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$98,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$D1,$80,$D1,$B3,$F3,$35,$DC,$F4,$F8,$60,$5A,$60,$F4
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$95,$4A,$80,$80,$80,$80,$80
    fcb $80,$F7,$FA,$D1,$80,$D1,$B3,$F3,$9B,$60,$95,$9A,$2A,$4A,$60,$60
    fcb $FA,$80,$80,$80,$80,$80,$80,$80,$80,$95,$9A,$80,$80,$80,$80,$80
    fcb $80,$91,$60,$F1,$80,$60,$D3,$D3,$60,$93,$4C,$F2,$2A,$2A,$7B,$60
    fcb $FA,$80,$80,$80,$80,$80,$80,$80,$80,$60,$5D,$80,$80,$80,$80,$80
    fcb $80,$60,$93,$91,$F2,$93,$60,$60,$93,$60,$4C,$92,$23,$60,$7A,$5D
    fcb $92,$80,$80,$F3,$80,$80,$F1,$80,$80,$93,$93,$80,$80,$80,$80,$80
    fcb $80,$91,$60,$46,$42,$60,$60,$93,$60,$49,$60,$F2,$00,$93,$6E,$F3
    fcb $F2,$80,$F1,$60,$F2,$80,$91,$F2,$80,$60,$60,$80,$80,$80,$80,$80
    fcb $80,$5F,$60,$91,$F2,$93,$93,$5F,$93,$70,$5C,$92,$02,$5F,$6E,$F3
    fcb $F2,$80,$91,$60,$F2,$80,$5F,$92,$F5,$93,$93,$80,$80,$80,$80,$80
    fcb $80,$F3,$91,$40,$F3,$40,$40,$93,$40,$FA,$D3,$F2,$40,$5F,$91,$F3
    fcb $A1,$80,$60,$60,$92,$80,$93,$40,$F5,$40,$40,$80,$80,$80,$80,$80
    fcb $80,$9A,$40,$9D,$D7,$9F,$9A,$40,$97,$FA,$40,$9A,$DF,$FF,$40,$40
    fcb $FA,$80,$60,$60,$FA,$D4,$40,$9F,$F5,$9F,$9F,$BA,$80,$80,$80,$80
    fcb $80,$40,$9C,$40,$FC,$40,$40,$9C,$40,$FA,$40,$F8,$40,$F8,$FC,$FC
    fcb $FA,$80,$60,$60,$98,$F4,$9C,$40,$60,$40,$40,$80,$80,$80,$80,$80
    fcb $80,$98,$40,$9C,$D4,$9C,$98,$47,$94,$D4,$40,$F8,$FC,$AC,$F8,$F4
    fcb $A8,$B4,$60,$60,$40,$F4,$40,$9C,$60,$9C,$98,$80,$80,$80,$80,$80
    fcb $80,$5F,$9C,$5F,$F4,$5F,$74,$47,$66,$4C,$98,$F8,$F4,$80,$A4,$A8
    fcb $80,$B4,$60,$60,$98,$94,$9C,$5F,$60,$5F,$4A,$80,$80,$80,$80,$80
; Linhas de vídeo 016 a 031.
    fcb $80,$9C,$60,$9C,$0A,$9C,$74,$42,$9C,$FC,$F8,$F8,$80,$AC,$A8,$A4
    fcb $A8,$D4,$60,$9C,$4A,$4C,$60,$9C,$60,$9C,$F8,$80,$80,$80,$80,$80
    fcb $B4,$60,$9C,$60,$F4,$60,$60,$F8,$60,$4A,$F8,$A4,$A4,$80,$A4,$80
    fcb $80,$F4,$9C,$60,$9C,$94,$9C,$60,$9C,$60,$4A,$80,$80,$80,$80,$80
    fcb $F1,$9E,$60,$9F,$95,$43,$49,$60,$5A,$9A,$AC,$AB,$A1,$A8,$80,$80
    fcb $A8,$95,$60,$60,$60,$60,$60,$9F,$60,$9F,$9B,$80,$80,$80,$80,$80
    fcb $D1,$7D,$93,$60,$F1,$60,$7A,$43,$F2,$F2,$A3,$80,$80,$A8,$80,$80
    fcb $A8,$F1,$93,$7A,$93,$91,$93,$60,$93,$60,$60,$B2,$80,$80,$80,$80
    fcb $F1,$F2,$60,$5D,$91,$F3,$60,$F1,$F2,$A1,$80,$80,$80,$A8,$80,$80
    fcb $A8,$91,$60,$F3,$60,$60,$60,$60,$60,$93,$93,$F2,$80,$80,$80,$80
    fcb $1C,$57,$68,$24,$F1,$5C,$60,$A3,$A1,$A2,$A2,$80,$80,$A8,$80,$80
    fcb $A8,$F1,$60,$6E,$93,$60,$93,$F3,$93,$60,$60,$92,$80,$80,$80,$80
    fcb $F1,$54,$7B,$5C,$91,$92,$05,$80,$A2,$A1,$80,$80,$80,$A8,$80,$80
    fcb $A8,$91,$60,$91,$5F,$46,$5F,$F1,$5F,$93,$93,$5C,$80,$80,$80,$80
    fcb $D1,$54,$FB,$92,$F1,$F2,$05,$A3,$80,$B1,$80,$80,$B1,$A8,$80,$80
    fcb $A8,$40,$60,$40,$93,$91,$5F,$F1,$93,$40,$40,$93,$80,$80,$80,$80
    fcb $F5,$54,$FB,$FB,$F1,$F2,$A3,$A8,$A2,$F5,$80,$80,$9C,$D8,$80,$80
    fcb $D4,$9F,$9F,$9F,$40,$40,$9F,$BF,$40,$40,$9F,$60,$BA,$80,$80,$80
    fcb $80,$F8,$FB,$B8,$80,$AC,$AC,$B2,$A2,$F5,$80,$F4,$40,$F8,$F4,$B8
    fcb $F4,$40,$40,$40,$9C,$94,$40,$BF,$9C,$40,$5F,$60,$F8,$80,$80,$80
    fcb $80,$AC,$AC,$A4,$80,$80,$80,$B2,$A2,$94,$B8,$94,$9C,$98,$94,$F8
    fcb $94,$9C,$9C,$9C,$40,$40,$9C,$BF,$40,$40,$5F,$60,$F8,$80,$80,$80
    fcb $80,$80,$80,$A8,$80,$AC,$80,$B2,$B4,$60,$B8,$94,$5F,$98,$4C,$F8
    fcb $5F,$5F,$5F,$5F,$9C,$94,$5F,$BF,$9C,$FC,$5F,$60,$F8,$80,$80,$80
    fcb $80,$AC,$AC,$A4,$80,$80,$80,$B2,$80,$60,$FA,$60,$9C,$4A,$94,$F8
    fcb $94,$9C,$9C,$9C,$60,$60,$9C,$FC,$60,$5D,$FC,$60,$4A,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$A4,$80,$B2,$F4,$60,$FA,$9C,$60,$9C,$60,$D8
    fcb $60,$60,$60,$60,$9C,$94,$60,$7B,$60,$F8,$FC,$60,$FC,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$F5,$F7,$B2,$95,$60,$FA,$60,$9F,$60,$97,$6A
    fcb $95,$9F,$9F,$9F,$60,$FF,$9F,$60,$60,$FE,$F5,$60,$60,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$F5,$60,$F2,$60,$93,$6A,$93,$60,$93,$60,$F2
    fcb $60,$60,$60,$60,$93,$7B,$60,$60,$60,$7E,$B3,$60,$60,$80,$80,$80
; Linhas de vídeo 032 a 047.
    fcb $80,$80,$80,$80,$80,$F5,$93,$92,$93,$60,$6A,$60,$93,$60,$93,$D2
    fcb $91,$93,$93,$93,$60,$74,$60,$60,$60,$F2,$F1,$60,$60,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$91,$60,$5C,$60,$60,$64,$93,$60,$93,$60,$F2
    fcb $46,$60,$60,$60,$93,$5C,$60,$60,$60,$5D,$F3,$60,$60,$80,$80,$80
    fcb $80,$80,$80,$45,$F2,$5F,$93,$60,$93,$60,$40,$5F,$F3,$5F,$93,$D2
    fcb $91,$93,$93,$93,$60,$5F,$60,$60,$60,$F3,$5F,$60,$60,$80,$80,$80
    fcb $80,$80,$40,$93,$F2,$93,$40,$60,$40,$F2,$40,$5F,$F3,$93,$40,$F2
    fcb $91,$40,$40,$74,$60,$5F,$60,$60,$60,$40,$5F,$60,$60,$80,$80,$80
    fcb $80,$F5,$9F,$40,$60,$40,$9F,$60,$40,$FB,$95,$5F,$BD,$40,$9F,$DA
    fcb $40,$9F,$9F,$74,$60,$5F,$60,$60,$60,$FF,$5F,$60,$60,$BA,$80,$80
    fcb $80,$94,$40,$9C,$60,$9C,$40,$60,$40,$FC,$40,$98,$F4,$9C,$40,$F8
    fcb $94,$4A,$7A,$74,$60,$5F,$FC,$60,$60,$FF,$5F,$60,$60,$BA,$80,$80
    fcb $80,$40,$40,$40,$60,$60,$40,$60,$9C,$40,$94,$60,$FC,$40,$9C,$98
    fcb $40,$4A,$7A,$74,$60,$5F,$FC,$60,$60,$F8,$5F,$60,$60,$BA,$80,$80
    fcb $80,$94,$9C,$9C,$60,$60,$FC,$60,$5F,$9C,$60,$60,$94,$9C,$5F,$5F
    fcb $9C,$4A,$7A,$74,$60,$5F,$F4,$60,$60,$BC,$FC,$60,$60,$BA,$80,$80
    fcb $80,$60,$60,$60,$60,$60,$FC,$60,$9C,$60,$60,$60,$60,$60,$9C,$9C
    fcb $6C,$60,$7A,$69,$60,$FC,$BF,$60,$60,$BC,$60,$60,$60,$80,$80,$80
    fcb $80,$9C,$9C,$60,$60,$9C,$F8,$9C,$60,$9C,$9C,$60,$60,$9C,$60,$60
    fcb $6C,$4A,$45,$F8,$FD,$4A,$BF,$60,$FA,$B5,$F4,$60,$60,$80,$80,$80
    fcb $80,$60,$60,$FF,$60,$60,$60,$60,$9F,$60,$60,$9F,$60,$60,$9E,$9C
    fcb $6C,$FE,$F5,$FE,$FD,$FA,$BF,$FF,$FA,$B5,$FF,$60,$FA,$80,$80,$80
    fcb $80,$F3,$93,$B3,$60,$93,$F3,$91,$60,$93,$93,$60,$93,$93,$B3,$B1
    fcb $2D,$B3,$43,$5D,$FD,$FA,$BF,$F1,$B2,$B5,$F1,$60,$FA,$80,$80,$80
    fcb $80,$F3,$60,$F2,$93,$60,$60,$F1,$93,$60,$60,$93,$60,$60,$D1,$7D
    fcb $D3,$24,$F1,$F2,$B3,$FA,$B1,$B2,$80,$B5,$F3,$60,$80,$80,$80,$80
    fcb $80,$F1,$93,$FF,$60,$93,$FF,$B1,$60,$93,$93,$60,$93,$92,$F3,$D3
    fcb $60,$D2,$60,$F2,$B3,$B2,$80,$B3,$80,$20,$F1,$F3,$80,$80,$80,$80
    fcb $80,$F1,$60,$FF,$93,$5F,$FF,$80,$60,$5F,$5F,$93,$5C,$F3,$D2,$B3
    fcb $A3,$B2,$FF,$F2,$1F,$80,$80,$80,$80,$B1,$BB,$F2,$80,$80,$80,$80
    fcb $80,$D1,$60,$FF,$40,$93,$FF,$80,$60,$93,$5F,$40,$92,$F2,$BB,$80
    fcb $00,$B4,$FF,$80,$B1,$80,$80,$80,$80,$80,$BB,$80,$80,$80,$80,$80
; Linhas de vídeo 048 a 063.
    fcb $80,$F5,$60,$FF,$9F,$40,$FF,$80,$9D,$40,$5F,$40,$FA,$FF,$BB,$BF
    fcb $00,$B4,$FF,$80,$80,$80,$80,$80,$80,$80,$BB,$80,$80,$FC,$F8,$80
    fcb $80,$94,$60,$FF,$40,$40,$60,$F4,$40,$9C,$FC,$40,$FA,$B8,$BC,$80
    fcb $00,$D4,$F8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$EC,$A8,$80
    fcb $80,$F4,$60,$FF,$9C,$40,$60,$40,$9C,$60,$F8,$40,$FA,$BC,$00,$BC
    fcb $FC,$FC,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$40,$F8,$80
    fcb $80,$94,$60,$FF,$5F,$9C,$60,$9C,$60,$60,$F8,$FC,$FA,$B4,$BC,$20
    fcb $D4,$DC,$E2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B4,$EC,$E8,$80
    fcb $80,$94,$60,$FA,$9C,$60,$60,$60,$60,$60,$F8,$F4,$FA,$20,$20,$20
    fcb $BC,$FC,$E2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$4C,$FC,$80
    fcb $80,$C4,$60,$FA,$60,$9C,$60,$60,$60,$60,$BA,$B4,$BC,$B4,$B8,$20
    fcb $D2,$D4,$E2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$E4,$EC,$EC,$80
    fcb $80,$95,$60,$FA,$9F,$60,$60,$60,$60,$FF,$BA,$80,$F1,$13,$B2,$C1
    fcb $D2,$F5,$E2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$04,$73,$67,$80
    fcb $80,$95,$60,$FA,$60,$93,$60,$60,$60,$F2,$80,$80,$1D,$BF,$20,$B7
    fcb $C2,$B3,$92,$80,$80,$80,$80,$80,$80,$80,$80,$80,$E1,$7E,$E2,$80
    fcb $80,$45,$F3,$FA,$91,$60,$60,$60,$60,$B3,$80,$80,$B1,$BF,$B3,$B7
    fcb $C1,$B1,$C2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$49,$E2,$1D,$80
    fcb $80,$F1,$F3,$FA,$F1,$60,$60,$F3,$F3,$B2,$80,$80,$B1,$BF,$B3,$B7
    fcb $C1,$D2,$C1,$80,$80,$80,$80,$80,$80,$80,$80,$80,$01,$F3,$F2,$80
    fcb $80,$07,$B3,$80,$1C,$60,$60,$F3,$F2,$80,$80,$80,$B3,$BF,$B3,$B7
    fcb $B7,$C2,$F3,$45,$80,$80,$80,$80,$80,$80,$80,$80,$F3,$F1,$F3,$80
    fcb $80,$B1,$B2,$80,$80,$F1,$F3,$B2,$00,$80,$80,$80,$00,$BF,$00,$B7
    fcb $B7,$F3,$B1,$D3,$80,$80,$80,$80,$80,$80,$80,$80,$E1,$FB,$F3,$80
    fcb $80,$80,$80,$80,$80,$F1,$B7,$80,$80,$80,$80,$80,$B5,$BF,$00,$B7
    fcb $B7,$C1,$BF,$BB,$80,$80,$80,$80,$80,$80,$80,$80,$FF,$FB,$B7,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B5,$B4,$B8,$B7
    fcb $BC,$BC,$BF,$BC,$80,$80,$80,$80,$80,$80,$80,$80,$B8,$FB,$BC,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$00,$B4,$BC,$00
    fcb $B4,$BC,$BF,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$BC,$FB,$FC,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$BC,$BC,$BC,$F8
    fcb $B8,$BC,$BF,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$1B,$F8,$80
; Linhas de vídeo 064 a 079.
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B4,$BC,$BC,$F8
    fcb $B8,$BC,$BF,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$FC,$D8,$B8,$80
    fcb $3D,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$BC,$BC,$F4,$4A
    fcb $20,$B4,$BF,$80,$80,$80,$80,$80,$80,$80,$80,$80,$03,$BC,$B8,$80
    fcb $CB,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B6,$B8,$33,$FD
    fcb $20,$80,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$FA,$80,$B5,$B8,$80
    fcb $2A,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$20,$B1,$3A,$39
    fcb $B1,$20,$B8,$20,$80,$80,$80,$80,$80,$80,$B1,$B2,$B1,$1D,$B2,$80
    fcb $C3,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B3,$20,$2E,$F1
    fcb $B3,$20,$B1,$D2,$80,$80,$80,$80,$80,$80,$1D,$09,$1D,$F1,$03,$80
    fcb $17,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B1,$B3,$B2,$2E,$B3
    fcb $F2,$B1,$B3,$F3,$80,$80,$80,$80,$80,$80,$B1,$B3,$F1,$B3,$60,$A2
    fcb $42,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D1,$B1,$1F,$F3,$B2
    fcb $F2,$B2,$B2,$80,$80,$80,$80,$80,$80,$80,$B1,$3B,$F1,$F2,$F1,$FA
    fcb $93,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B1,$B3,$B3,$40,$C8
    fcb $F2,$00,$B2,$00,$80,$80,$80,$80,$80,$80,$F1,$B3,$B1,$F3,$B1,$FA
    fcb $EF,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D5,$00,$BE,$FA,$C8
    fcb $FF,$BA,$00,$00,$80,$80,$80,$80,$80,$80,$B4,$F2,$F1,$BF,$BA,$FA
    fcb $9C,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B4,$00,$00,$40,$C8
    fcb $FF,$B4,$00,$80,$80,$80,$80,$80,$80,$80,$80,$FC,$FC,$F4,$80,$FA
    fcb $EC,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D4,$00,$F8,$C8
    fcb $4A,$B4,$00,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$F8,$BC,$80,$B8
    fcb $98,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$C4,$BC,$41,$C8
    fcb $4A,$80,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$F8,$80,$80,$D8
    fcb $25,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$07,$4F,$CC,$65
    fcb $F8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$F8,$80,$80,$FA
    fcb $02,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$3B,$D8,$67,$4E
    fcb $5A,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$A1,$80,$0A,$FA
    fcb $E2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$04,$6A,$CF,$DA
    fcb $4A,$DA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$A1,$DF,$FA,$FA
    fcb $D2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$2A,$03,$7B,$6A
    fcb $F2,$6A,$B2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$F1,$B2,$80,$B3
; Linhas de vídeo 080 a 095.
    fcb $B3,$80,$80,$A1,$80,$80,$80,$80,$80,$80,$80,$80,$3A,$6A,$C3,$D2
    fcb $74,$D2,$B2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$29,$80,$24,$80
    fcb $80,$80,$80,$D1,$80,$80,$80,$80,$80,$80,$80,$80,$09,$2E,$60,$64
    fcb $F2,$F2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D1,$C3,$A2
    fcb $B3,$80,$80,$D1,$80,$80,$80,$80,$80,$80,$80,$80,$F5,$74,$60,$D3
    fcb $92,$D2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$45,$42,$C3,$92
    fcb $D3,$80,$80,$D3,$D2,$80,$80,$80,$80,$80,$80,$80,$F5,$74,$60,$40
    fcb $FA,$F2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$C3,$E2
    fcb $CA,$80,$80,$AF,$EA,$80,$80,$80,$80,$F4,$80,$80,$F5,$74,$60,$40
    fcb $FA,$DA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$CE,$DE
    fcb $DC,$80,$80,$DC,$88,$80,$80,$80,$80,$DC,$98,$80,$F5,$74,$60,$F4
    fcb $40,$BA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$C8,$FC
    fcb $E4,$B8,$D4,$AC,$E8,$80,$80,$80,$80,$40,$CC,$D8,$80,$FC,$F8,$40
    fcb $DC,$BA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$CC,$DC
    fcb $9C,$D8,$A4,$D4,$8C,$80,$80,$80,$B4,$DC,$45,$1D,$80,$F4,$4A,$DC
    fcb $60,$BA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$C8,$FC
    fcb $CC,$E8,$D4,$D4,$EC,$80,$80,$80,$D4,$67,$DC,$DC,$A8,$F4,$F8,$5D
    fcb $60,$BA,$80,$D4,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$C8,$CC,$DC
    fcb $25,$88,$AC,$AC,$8C,$80,$80,$80,$0A,$84,$67,$69,$75,$F4,$4A,$C4
    fcb $F4,$BA,$80,$E4,$A8,$80,$80,$80,$80,$80,$80,$80,$CF,$CC,$C8,$FC
    fcb $33,$EA,$DA,$D5,$EF,$B2,$80,$80,$0A,$E5,$95,$9B,$B7,$01,$FA,$C4
    fcb $66,$BA,$80,$03,$B8,$80,$80,$80,$80,$80,$80,$80,$CF,$CB,$CE,$DF
    fcb $D3,$82,$DA,$A3,$83,$D2,$80,$80,$D1,$81,$7B,$60,$D2,$B3,$5D,$B1
    fcb $6C,$BA,$80,$F2,$B8,$80,$80,$80,$80,$80,$80,$80,$CF,$CB,$C3,$F3
    fcb $3A,$3A,$A3,$80,$E3,$E2,$80,$80,$30,$E1,$D3,$93,$B3,$B3,$5D,$F2
    fcb $F1,$BA,$80,$3A,$2E,$80,$80,$80,$80,$80,$80,$80,$CF,$CB,$42,$D3
    fcb $2C,$D3,$80,$A3,$83,$82,$80,$80,$D3,$25,$B3,$60,$D2,$28,$60,$F2
    fcb $46,$BA,$80,$3A,$A2,$80,$80,$80,$80,$80,$80,$80,$CF,$C2,$D3,$F3
    fcb $CA,$E3,$A3,$80,$E3,$E2,$80,$80,$51,$91,$D3,$1B,$B3,$B3,$F3,$F3
    fcb $F1,$80,$F5,$2E,$D4,$80,$80,$80,$80,$80,$80,$80,$6E,$D3,$B3,$D3
    fcb $CA,$D3,$80,$A3,$83,$DA,$80,$B1,$C2,$E3,$F3,$B3,$D2,$B3,$40,$B3
    fcb $40,$80,$F5,$B3,$D4,$80,$80,$80,$80,$80,$80,$80,$D3,$B3,$D3,$B3
; Linhas de vídeo 096 a 111.
    fcb $CA,$C5,$80,$D5,$E7,$DA,$80,$DD,$FA,$DB,$CA,$DF,$BF,$F5,$F5,$FB
    fcb $FF,$80,$F5,$FF,$D4,$80,$80,$80,$80,$80,$80,$80,$D5,$CC,$CE,$D7
    fcb $DC,$DC,$80,$A4,$DC,$AC,$80,$EC,$FA,$B8,$CC,$BC,$D8,$F5,$F5,$FC
    fcb $40,$80,$F5,$FF,$EC,$80,$80,$80,$80,$80,$80,$80,$D5,$9C,$C8,$BC
    fcb $BC,$C4,$80,$D4,$AC,$DC,$80,$DC,$FA,$D8,$C4,$DC,$BC,$BC,$BC,$4C
    fcb $F8,$80,$F5,$F8,$D8,$80,$80,$80,$80,$80,$80,$80,$DC,$8C,$9C,$D8
    fcb $D4,$8C,$AC,$D4,$DC,$AC,$80,$42,$FA,$BC,$C4,$FC,$A8,$BC,$B8,$4C
    fcb $F8,$80,$80,$F5,$D1,$80,$80,$80,$80,$80,$80,$80,$DC,$DC,$DC,$FC
    fcb $DA,$EC,$D8,$D4,$AC,$D4,$80,$DC,$4A,$DC,$B1,$C8,$B5,$0A,$F8,$14
    fcb $80,$80,$80,$F5,$D1,$80,$80,$80,$80,$80,$80,$80,$D8,$DC,$20,$DC
    fcb $DA,$8C,$E8,$D4,$DC,$AC,$D4,$75,$FC,$BC,$B1,$DC,$B5,$BC,$27,$B2
    fcb $80,$80,$A4,$F5,$D1,$80,$80,$80,$80,$80,$80,$B4,$3E,$D4,$DB,$20
    fcb $DA,$EF,$8A,$AF,$EB,$D4,$C1,$B5,$4A,$80,$B1,$3D,$B5,$F5,$FD,$B2
    fcb $80,$80,$80,$F5,$D1,$80,$80,$80,$80,$80,$80,$D5,$DF,$D4,$DB,$20
    fcb $80,$83,$E2,$D1,$83,$D4,$D3,$A2,$F2,$80,$20,$80,$B5,$B3,$F3,$F3
    fcb $80,$80,$A1,$33,$1D,$80,$80,$80,$80,$80,$80,$3E,$E1,$F2,$DB,$D3
    fcb $80,$E3,$82,$A3,$E3,$D4,$E2,$80,$F2,$B1,$B1,$80,$B3,$B1,$B3,$F3
    fcb $2E,$80,$80,$F1,$1D,$80,$80,$80,$80,$D1,$D2,$D1,$D2,$D2,$D1,$D2
    fcb $80,$83,$E2,$D1,$83,$D4,$D2,$A6,$80,$1C,$B2,$B1,$B1,$34,$F2,$B3
    fcb $1B,$80,$80,$B1,$A1,$80,$80,$80,$B1,$C1,$C2,$D1,$A2,$A3,$80,$D1
    fcb $80,$E3,$82,$A3,$E3,$A3,$80,$A6,$80,$1C,$B3,$D1,$B3,$B1,$F3,$00
    fcb $D3,$80,$80,$80,$34,$80,$80,$80,$D3,$D3,$14,$D1,$D2,$45,$B3,$A1
    fcb $80,$83,$A3,$D1,$83,$D2,$80,$A6,$80,$F1,$B2,$B3,$BD,$F1,$F3,$FE
    fcb $C1,$80,$A1,$80,$A1,$80,$80,$D1,$F2,$B3,$F2,$A3,$A3,$CF,$D3,$D1
    fcb $80,$EF,$DB,$A3,$EF,$EA,$80,$A6,$AA,$B5,$BB,$DF,$BD,$B5,$F5,$FE
    fcb $DF,$C8,$D5,$80,$80,$80,$80,$E5,$80,$DF,$DA,$DF,$D8,$CF,$EF,$AF
    fcb $80,$8C,$DC,$AC,$8C,$88,$80,$A6,$AA,$B5,$BC,$BC,$DC,$B5,$FC,$F8
    fcb $BC,$C8,$BC,$80,$80,$80,$80,$D4,$A8,$BC,$F8,$AC,$AC,$CF,$8C,$DC
    fcb $A8,$EC,$C8,$80,$EC,$E8,$80,$80,$80,$80,$20,$DC,$FC,$BC,$BC,$F8
    fcb $D8,$DC,$D8,$80,$80,$80,$80,$B4,$BC,$DC,$DC,$D8,$DA,$CF,$EC,$B8
    fcb $B8,$DC,$8C,$A4,$8C,$DC,$80,$80,$80,$F4,$20,$BC,$DC,$D8,$F8,$80
    fcb $BC,$EC,$1E,$80,$80,$80,$80,$D1,$DC,$65,$BC,$D8,$DA,$CF,$DC,$D8
; Linhas de vídeo 112 a 127.
    fcb $D8,$DC,$EC,$80,$EC,$21,$80,$80,$80,$27,$20,$D8,$FC,$21,$F8,$80
    fcb $D4,$DC,$1E,$A8,$80,$80,$80,$D1,$25,$C8,$DC,$A8,$DA,$CD,$BC,$B8
    fcb $B8,$C4,$8C,$80,$8C,$AC,$80,$0A,$80,$22,$BC,$BC,$0A,$A4,$FC,$B4
    fcb $F4,$BC,$34,$80,$80,$80,$80,$D1,$C8,$4D,$FC,$D8,$DA,$CD,$DC,$DC
    fcb $80,$DF,$ED,$80,$ED,$D8,$80,$A5,$80,$BF,$B3,$DF,$16,$D2,$3D,$3B
    fcb $D5,$DD,$43,$80,$80,$80,$80,$D1,$CC,$AC,$DF,$AF,$DA,$CD,$79,$D3
    fcb $D2,$C1,$D3,$A3,$D3,$A3,$80,$B1,$80,$2C,$A1,$6A,$20,$09,$24,$20
    fcb $B3,$F1,$2A,$80,$80,$80,$80,$B1,$B3,$AC,$A3,$D3,$A3,$CD,$C2,$20
    fcb $D2,$81,$D3,$D2,$34,$D1,$80,$A1,$80,$B3,$B3,$A2,$3E,$D3,$80,$20
    fcb $D3,$D1,$60,$F2,$80,$80,$80,$80,$D1,$7D,$2E,$E1,$D2,$5C,$C2,$D3
    fcb $D2,$E1,$D3,$E2,$D3,$A3,$80,$1C,$A3,$B1,$D1,$20,$F2,$E2,$20,$B2
    fcb $B3,$B1,$91,$B1,$80,$80,$80,$80,$C3,$C2,$D3,$81,$A2,$CF,$C2,$20
    fcb $80,$81,$D3,$82,$A3,$D1,$80,$1C,$D3,$B1,$B3,$B1,$2E,$82,$A3,$1F
    fcb $D2,$D1,$5F,$F2,$80,$80,$80,$80,$05,$45,$B2,$E1,$B1,$CF,$C2,$D3
    fcb $80,$A3,$E2,$E2,$D1,$A3,$80,$80,$D3,$A2,$80,$BB,$A8,$E2,$B3,$1F
    fcb $B3,$B1,$F1,$A2,$80,$80,$80,$80,$C1,$D3,$D3,$81,$D3,$CF,$D2,$80
    fcb $DA,$D5,$D7,$8A,$A5,$D5,$80,$80,$D5,$DA,$B6,$BB,$A8,$82,$D5,$F8
    fcb $D2,$A5,$FF,$FA,$80,$80,$80,$80,$CB,$C2,$F2,$E5,$E5,$CF,$CA,$80
    fcb $DA,$80,$B4,$AC,$80,$A4,$80,$80,$AC,$80,$B6,$BB,$BC,$B4,$BC,$80
    fcb $80,$20,$D4,$00,$80,$80,$80,$80,$00,$B4,$AC,$DC,$DC,$CF,$CA,$B8
    fcb $E8,$80,$D4,$DC,$80,$80,$D8,$80,$80,$80,$B6,$80,$A4,$AC,$D4,$80
    fcb $80,$20,$BC,$B8,$80,$80,$80,$80,$D4,$CF,$F8,$AC,$E4,$CF,$CA,$D8
    fcb $D8,$80,$BC,$08,$80,$80,$AC,$80,$AC,$C8,$BC,$B4,$1B,$BC,$BC,$80
    fcb $80,$20,$A8,$80,$80,$80,$80,$80,$C5,$CF,$D8,$DC,$DC,$CF,$DC,$B8
    fcb $80,$80,$DC,$DC,$80,$80,$DC,$A4,$F4,$C8,$B3,$D4,$DC,$D4,$A8,$80
    fcb $80,$20,$20,$28,$80,$80,$80,$80,$C5,$CF,$0C,$0C,$C4,$CF,$FC,$D8
    fcb $B8,$B4,$BC,$BC,$80,$80,$D4,$A8,$C4,$60,$B3,$BC,$EC,$BC,$BC,$80
    fcb $80,$80,$20,$A8,$80,$80,$80,$80,$C5,$CF,$D8,$DC,$DC,$CF,$D8,$B8
    fcb $DA,$D7,$DF,$DC,$DA,$80,$DD,$A4,$95,$DF,$B3,$DC,$DD,$DF,$DA,$80
    fcb $80,$80,$20,$BA,$80,$80,$80,$80,$C5,$CF,$03,$DA,$C5,$CF,$CA,$D8
    fcb $F2,$B1,$B3,$D3,$A3,$80,$D3,$A3,$02,$60,$D2,$DC,$B1,$B3,$B2,$80
    fcb $80,$80,$20,$80,$80,$80,$80,$80,$C5,$CF,$D2,$D3,$3B,$C1,$6A,$20
; Linhas de vídeo 128 a 143.
    fcb $D2,$D3,$D3,$B3,$D2,$80,$D1,$D2,$3D,$F3,$F2,$20,$80,$A3,$80,$80
    fcb $A1,$B3,$80,$80,$80,$80,$80,$80,$C5,$CF,$D1,$A3,$D3,$C1,$C2,$20
    fcb $B2,$20,$B3,$D3,$D2,$80,$D3,$A2,$F1,$F3,$B1,$B3,$B3,$B1,$80,$80
    fcb $3B,$D3,$80,$80,$80,$80,$80,$80,$C5,$C2,$D3,$D3,$E3,$C1,$C2,$A3
    fcb $D3,$D3,$D3,$B3,$D2,$80,$A3,$D2,$00,$F3,$B1,$B3,$F1,$A1,$80,$80
    fcb $D3,$B3,$B2,$80,$80,$80,$80,$80,$C5,$C2,$A1,$A3,$83,$C3,$C2,$B2
    fcb $DA,$00,$B3,$D3,$D2,$80,$D3,$A2,$F3,$FE,$BB,$00,$B2,$B3,$80,$80
    fcb $F3,$D2,$D2,$80,$80,$80,$80,$80,$C5,$D3,$D3,$D1,$E3,$C2,$C2,$A3
    fcb $DA,$DF,$DF,$BF,$DF,$80,$AF,$D5,$F8,$FE,$BB,$00,$B1,$A1,$80,$80
    fcb $CA,$FA,$BA,$80,$80,$80,$80,$80,$C5,$DC,$DD,$A7,$8F,$CF,$DF,$BA
    fcb $DA,$80,$B4,$DC,$AC,$80,$D4,$F4,$B4,$F8,$00,$00,$D8,$A1,$80,$80
    fcb $DC,$DC,$A8,$80,$80,$80,$80,$80,$D4,$DC,$DD,$D4,$EC,$CF,$E8,$AC
    fcb $CA,$80,$DC,$BC,$DC,$80,$AC,$D4,$F8,$F4,$00,$AC,$CC,$C8,$80,$80
    fcb $E8,$C8,$B8,$80,$80,$80,$80,$80,$D4,$DC,$DD,$AC,$8C,$CF,$DC,$B8
    fcb $CA,$02,$1F,$D8,$BC,$80,$D4,$F4,$D8,$80,$A4,$5B,$94,$C8,$98,$80
    fcb $98,$CC,$80,$80,$80,$80,$80,$0A,$D4,$8C,$B8,$A1,$EC,$CF,$C8,$AC
    fcb $CA,$9C,$D4,$20,$DC,$80,$A4,$D4,$BC,$BC,$B4,$C4,$E4,$54,$CC,$80
    fcb $E8,$C4,$80,$80,$80,$80,$80,$D4,$DD,$9C,$DC,$A1,$8C,$CF,$C8,$BC
    fcb $CA,$CF,$B8,$80,$BC,$80,$B8,$F4,$BC,$80,$D4,$DC,$D4,$C5,$CC,$D8
    fcb $D8,$D4,$B8,$80,$80,$80,$80,$1A,$DD,$CF,$B8,$A1,$EC,$CF,$4D,$AC
    fcb $CA,$CF,$DA,$80,$DB,$D3,$DA,$AA,$32,$BE,$BF,$2A,$BF,$C5,$C4,$CA
    fcb $2C,$F6,$80,$80,$80,$80,$80,$D5,$DD,$CF,$DA,$A1,$DE,$C5,$DB,$BF
    fcb $CA,$7B,$6A,$80,$B3,$B3,$DA,$B1,$D3,$B1,$D3,$2C,$D3,$3B,$D3,$CA
    fcb $0B,$D3,$80,$80,$80,$80,$80,$09,$D3,$2D,$F2,$D1,$6A,$D2,$B3,$D3
    fcb $7A,$C2,$C3,$E2,$D3,$D1,$B3,$A2,$F3,$B2,$B3,$82,$B3,$D3,$B3,$3A
    fcb $2E,$01,$80,$80,$80,$80,$80,$D1,$25,$7D,$D2,$A1,$C1,$C2,$A1,$B3
    fcb $C3,$D2,$C3,$92,$B3,$34,$D3,$80,$D2,$B1,$D2,$E2,$D3,$2E,$D1,$C1
    fcb $23,$D3,$80,$80,$80,$80,$80,$3B,$C5,$CF,$B2,$D1,$1C,$CF,$D2,$A1
    fcb $CA,$F2,$C3,$E2,$D3,$D3,$B3,$80,$B3,$B2,$B3,$92,$B3,$82,$B1,$E3
    fcb $D1,$00,$80,$80,$80,$80,$80,$D2,$C5,$CF,$D2,$A1,$C1,$CF,$C2,$B1
    fcb $CA,$D2,$C5,$D3,$B1,$B3,$D3,$80,$80,$00,$D3,$A2,$B8,$E2,$D3,$83
    fcb $E1,$E2,$80,$80,$80,$80,$80,$E2,$C5,$CF,$F2,$D1,$D1,$CF,$C2,$D1
; Linhas de vídeo 144 a 159.
    fcb $CA,$80,$C5,$BA,$DF,$DF,$BF,$80,$B1,$BA,$BF,$DC,$B8,$C4,$CA,$EF
    fcb $DF,$8A,$80,$80,$80,$80,$80,$8A,$C5,$CF,$AA,$A5,$C5,$CF,$CF,$BF
    fcb $CA,$80,$DC,$DC,$00,$BC,$DC,$B8,$B4,$BA,$DC,$BC,$D8,$C4,$DC,$DC
    fcb $BC,$E8,$80,$80,$80,$80,$80,$E8,$C5,$CF,$D8,$80,$94,$CF,$C8,$DC
    fcb $FC,$B8,$E8,$B8,$DC,$DC,$BC,$D8,$80,$80,$BC,$DC,$BC,$C4,$FC,$FC
    fcb $DC,$88,$80,$80,$80,$80,$80,$88,$C5,$CF,$F8,$80,$C4,$CF,$CC,$00
    fcb $D8,$D8,$D8,$0C,$1F,$BC,$DC,$B8,$80,$80,$D4,$FC,$C4,$CC,$DC,$DC
    fcb $FC,$E8,$80,$80,$80,$80,$80,$E8,$C5,$CF,$D8,$80,$94,$CF,$C8,$D4
    fcb $36,$F8,$34,$0C,$DC,$DC,$BC,$D8,$80,$80,$B4,$DC,$C4,$C8,$BC,$BC
    fcb $DC,$88,$80,$80,$80,$80,$A4,$D8,$C5,$CF,$E8,$80,$C5,$CF,$CC,$80
    fcb $DC,$CA,$C4,$A8,$20,$20,$DC,$BC,$80,$A4,$B2,$BC,$94,$D4,$DC,$DC
    fcb $BC,$CA,$80,$80,$80,$80,$D5,$AC,$C5,$C8,$88,$AC,$C5,$CF,$CA,$D8
    fcb $6A,$CA,$2A,$BB,$DF,$D8,$BD,$DF,$80,$33,$B2,$80,$E5,$BF,$FF,$6A
    fcb $DF,$CA,$80,$80,$80,$80,$D5,$D8,$C5,$CF,$EA,$A1,$C5,$CF,$CA,$D4
    fcb $D3,$C3,$C3,$D3,$80,$D2,$D1,$B3,$80,$D1,$D2,$80,$91,$D1,$D3,$1D
    fcb $B3,$CA,$80,$80,$80,$80,$D5,$A3,$C5,$CF,$D2,$80,$C5,$CF,$D3,$D2
    fcb $09,$C1,$C3,$6C,$80,$80,$B1,$D3,$20,$1A,$B3,$D1,$E3,$B3,$B3,$C1
    fcb $D3,$CA,$80,$80,$80,$80,$D5,$80,$C5,$CF,$B2,$80,$C5,$CF,$D3,$1A
    fcb $09,$D1,$C3,$CF,$09,$80,$D1,$B3,$D2,$D3,$D3,$E1,$81,$D3,$D3,$39
    fcb $B3,$C3,$A2,$80,$80,$80,$D5,$A1,$17,$D2,$B1,$D2,$C5,$CF,$D2,$D2
    fcb $D3,$3B,$C1,$CF,$C3,$80,$1F,$D3,$D1,$E3,$B3,$D1,$E1,$B3,$B3,$D3
    fcb $D3,$C2,$D2,$80,$80,$80,$D3,$80,$D1,$45,$D1,$51,$C5,$CF,$D3,$F2
    fcb $C2,$D3,$C1,$CF,$C3,$C2,$80,$B3,$E1,$D3,$D2,$E2,$81,$D2,$D2,$E2
    fcb $E3,$C3,$A2,$80,$80,$80,$A3,$A1,$C5,$C3,$40,$51,$81,$CA,$D2,$D2
    fcb $CF,$B3,$DF,$CF,$DF,$FA,$80,$DB,$95,$BF,$A6,$DA,$ED,$BF,$B6,$92
    fcb $85,$CA,$8E,$80,$80,$80,$DF,$A4,$C5,$9F,$CA,$FF,$E5,$CA,$DF,$FA
    fcb $C8,$B3,$F4,$CF,$40,$D8,$80,$80,$EC,$D8,$D4,$A8,$98,$DC,$A4,$B8
    fcb $E4,$CA,$EC,$80,$80,$80,$D8,$B1,$C5,$EC,$40,$FF,$D4,$DF,$C4,$D8
    fcb $CF,$B3,$D4,$C4,$DC,$B8,$80,$A4,$8C,$B8,$E4,$D4,$E8,$BC,$80,$D1
    fcb $DC,$CA,$8C,$80,$80,$80,$D8,$B1,$C5,$8C,$FC,$FF,$BC,$DF,$DC,$F8
    fcb $CF,$B8,$B4,$40,$67,$D8,$80,$94,$EC,$D4,$DC,$C4,$80,$DC,$80,$D1
    fcb $84,$CA,$E4,$A8,$80,$A4,$AC,$B1,$C5,$5D,$FC,$F4,$C4,$DF,$CF,$D8
; Linhas de vídeo 160 a 175.
    fcb $CF,$D8,$80,$DC,$CC,$C8,$3A,$C4,$DC,$E4,$E8,$07,$80,$BC,$80,$D1
    fcb $DF,$98,$D4,$DA,$80,$D4,$D8,$B1,$C5,$CC,$FC,$80,$67,$DF,$CF,$F8
    fcb $CF,$C8,$80,$29,$CC,$C8,$EC,$67,$BC,$DC,$D8,$C8,$80,$DC,$80,$D1
    fcb $DF,$DC,$A4,$DA,$80,$A4,$AC,$B1,$1A,$C8,$FA,$B5,$67,$DF,$CF,$D8
    fcb $CF,$DB,$80,$C5,$3D,$98,$9C,$DD,$DE,$EA,$AB,$9A,$80,$BC,$A5,$D1
    fcb $DF,$DB,$80,$DA,$80,$D5,$DA,$B1,$DC,$CF,$FA,$B5,$5E,$DF,$CF,$FA
    fcb $CF,$4A,$80,$3E,$2C,$B2,$B2,$B1,$B3,$82,$52,$A2,$80,$80,$80,$A2
    fcb $DF,$D2,$A2,$A3,$80,$A1,$A2,$D1,$B1,$C2,$B2,$A2,$81,$C1,$CF,$D2
    fcb $CF,$C1,$80,$80,$D3,$D2,$80,$D1,$D2,$E2,$C1,$80,$80,$80,$80,$D1
    fcb $81,$D3,$D2,$D3,$80,$80,$D2,$B3,$A1,$C3,$09,$A1,$34,$C1,$CF,$F2
    fcb $CF,$C1,$2E,$80,$06,$B3,$80,$B1,$B2,$D2,$24,$80,$A2,$80,$A2,$80
    fcb $D3,$82,$A3,$A3,$80,$80,$A2,$D2,$20,$C2,$A3,$F1,$49,$C1,$CF,$D2
    fcb $CF,$D1,$92,$80,$B1,$E4,$80,$D1,$A2,$A2,$24,$80,$80,$80,$80,$80
    fcb $D1,$82,$D2,$D1,$80,$80,$D1,$B2,$80,$CF,$30,$D1,$F2,$C1,$CF,$F2
    fcb $CF,$B1,$C2,$80,$D8,$E4,$80,$B1,$B2,$80,$80,$A1,$80,$80,$80,$D5
    fcb $DF,$D3,$A1,$A1,$80,$80,$B1,$D2,$B3,$CF,$B3,$B1,$F2,$D3,$CF,$D2
    fcb $CA,$D8,$9E,$80,$D8,$E4,$80,$D5,$AB,$80,$80,$80,$80,$80,$80,$D5
    fcb $DF,$DE,$A4,$D1,$AA,$80,$D5,$DC,$DF,$CF,$DF,$C4,$B1,$CF,$CE,$FA
    fcb $C4,$F8,$EC,$B8,$00,$84,$80,$B4,$BC,$80,$80,$80,$80,$80,$80,$D5
    fcb $DF,$DE,$80,$AC,$80,$80,$B4,$BC,$F4,$C4,$F8,$C4,$BC,$CF,$C8,$D8
    fcb $C4,$DC,$94,$D8,$DC,$E4,$80,$A4,$A8,$80,$80,$A8,$80,$80,$D8,$D5
    fcb $DF,$DE,$D8,$00,$AC,$A8,$D4,$DC,$D4,$CC,$D8,$FC,$B8,$CF,$C8,$F8
    fcb $CC,$5B,$C4,$27,$1F,$D4,$80,$80,$80,$80,$80,$80,$80,$80,$80,$20
    fcb $DF,$DE,$1F,$DC,$DC,$D8,$20,$B8,$A4,$C4,$1F,$C8,$65,$CF,$CC,$D8
    fcb $CC,$DC,$94,$C8,$DC,$1B,$80,$80,$80,$80,$80,$80,$80,$80,$80,$20
    fcb $D4,$DE,$DC,$DC,$D8,$D8,$20,$D8,$34,$C8,$24,$4A,$B8,$CF,$65,$F8
    fcb $CC,$63,$AC,$98,$20,$E8,$80,$A8,$80,$80,$D8,$80,$80,$80,$80,$20
    fcb $DC,$DE,$20,$D8,$A8,$A8,$80,$BC,$60,$F8,$C4,$2A,$64,$D4,$DC,$AC
    fcb $C7,$DB,$FA,$A8,$DA,$8A,$80,$80,$80,$80,$CA,$80,$80,$80,$80,$A4
    fcb $05,$DF,$DA,$AF,$A3,$A2,$80,$B6,$FF,$DD,$64,$43,$C5,$C2,$E4,$33
    fcb $C7,$6C,$D2,$A8,$80,$E2,$A1,$80,$D2,$80,$B2,$80,$80,$80,$80,$A4
    fcb $C3,$DF,$20,$D3,$D3,$D2,$80,$D2,$FF,$C1,$5C,$F3,$C5,$C3,$C3,$D3
; Linhas de vídeo 176 a 191.
    fcb $C7,$D3,$B3,$A8,$D2,$D2,$80,$D1,$80,$80,$80,$D1,$80,$80,$80,$A4
    fcb $C1,$DF,$D2,$E3,$A3,$A2,$80,$20,$F1,$C1,$5C,$6C,$3D,$3D,$C3,$B3
    fcb $C7,$51,$D1,$C2,$B1,$B2,$A2,$20,$D2,$80,$80,$80,$D2,$80,$80,$A4
    fcb $C1,$40,$D2,$83,$20,$D2,$80,$20,$B1,$49,$5C,$F2,$05,$C2,$80,$D3
    fcb $C7,$CA,$41,$41,$D3,$80,$80,$D3,$80,$A2,$80,$D1,$1F,$80,$80,$D1
    fcb $C1,$C2,$D2,$E3,$D3,$A3,$80,$D1,$80,$F2,$F3,$F2,$CF,$C3,$45,$B3
    fcb $C7,$CA,$C3,$D3,$B1,$80,$80,$00,$D2,$80,$80,$80,$D3,$80,$80,$F2
    fcb $C1,$92,$B2,$83,$D3,$D3,$A2,$80,$B1,$FF,$F2,$B2,$CF,$D1,$C3,$D3
    fcb $CB,$CA,$9A,$FF,$DA,$80,$D1,$DF,$D8,$AA,$80,$D5,$D4,$DA,$80,$D2
    fcb $B2,$EA,$DA,$E3,$DD,$ED,$DA,$80,$F5,$FF,$B8,$F5,$CF,$CE,$D8,$FD
    fcb $CC,$CA,$A8,$DC,$00,$80,$D1,$00,$80,$80,$80,$00,$D8,$80,$80,$B4
    fcb $B2,$D8,$1F,$A4,$DD,$8C,$A8,$B8,$FC,$F4,$F4,$A8,$40,$CE,$CC,$DC
    fcb $CC,$CA,$E4,$E8,$D8,$80,$A8,$D4,$D8,$A8,$80,$D4,$D4,$D8,$B4,$C4
    fcb $BC,$B8,$1F,$1F,$DD,$EC,$D8,$DC,$C8,$F4,$C4,$FA,$DC,$CE,$CC,$FC
    fcb $CC,$CA,$84,$88,$80,$80,$80,$80,$80,$80,$0A,$1F,$80,$1F,$B4,$F4
    fcb $DC,$D8,$1F,$1F,$AC,$DC,$AC,$C4,$4A,$80,$FC,$FA,$BC,$C4,$CC,$DC
    fcb $CC,$CA,$E4,$1B,$D8,$80,$80,$D4,$D8,$80,$80,$D4,$80,$DC,$80,$D4
    fcb $60,$B8,$B3,$D4,$DC,$AC,$DC,$F4,$F8,$0D,$05,$FA,$80,$C4,$CC,$FC
    fcb $CC,$CA,$1A,$1B,$80,$A7,$80,$80,$20,$80,$80,$80,$80,$20,$80,$1F
    fcb $DC,$80,$B3,$F4,$FC,$DC,$AC,$20,$F8,$23,$F8,$FA,$D8,$C4,$CB,$DC
    fcb $CB,$CA,$D4,$80,$D8,$A7,$80,$80,$DF,$80,$80,$80,$80,$DC,$D8,$0B
    fcb $3D,$27,$B3,$D7,$DF,$AD,$DF,$AA,$80,$03,$D8,$FA,$B8,$D1,$CB,$BF
    fcb $CB,$CA,$D4,$80,$D2,$A2,$80,$80,$80,$80,$80,$80,$80,$D3,$D8,$6A
    fcb $41,$3B,$D3,$F3,$E3,$D3,$D2,$80,$80,$B2,$B1,$FA,$20,$F1,$C2,$D3
    fcb $CB,$74,$D4,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D8,$A3
    fcb $A3,$D1,$B3,$D3,$83,$F3,$A3,$A3,$80,$B2,$B1,$FA,$20,$D1,$C2,$B3
    fcb $CB,$C2,$B2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D2,$20
    fcb $09,$3C,$A2,$24,$E3,$D3,$D3,$D2,$D2,$B2,$F1,$D1,$20,$B1,$D3,$D3
    fcb $CB,$C2,$D2,$80,$80,$80,$D1,$80,$80,$80,$80,$80,$80,$80,$80,$F1
    fcb $F3,$D1,$D3,$D3,$D3,$B3,$D3,$A2,$D2,$80,$B1,$80,$20,$80,$F3,$F2
    fcb $CB,$D3,$F2,$80,$80,$A3,$D3,$D2,$80,$80,$80,$80,$80,$80,$D2,$F3
    fcb $40,$B3,$F3,$40,$F3,$D3,$D3,$80,$80,$80,$80,$80,$20,$B1,$D3,$D3
    end
    endc

; ========================================================================
; MODULO_INTRO
; Encadeia capa, abertura animada e jogo.
    ifdef MODULO_INTRO
; Executa em RAM alta enquanto a abertura usa $0400-$3FFF.
MUSICA         equ 1
PIA_ROWS       equ $FF00
PIA_LINE       equ $FF01
PIA_COLUMNS    equ $FF02
PIA_FIELD      equ $FF03
VIDEO_B        equ $2400
CAPA_ENTRADA   equ $2200
VIDEO_INTRO_PRETO equ $8051
SOM_IRQ_ENTRADA equ $804B
SOM_PAUSAR     equ $8006
SOM_CAMPO      equ $8054
SOM_MEIO       equ $800C
SOM_TECLADO    equ $800F
EFEITOS_CAMPO  equ $801B


; --- Página direta da abertura e áreas de trabalho ---
fluxo         equ $0307
historia      equ $0309
restantes     equ $030D
controle      equ $030E
bits          equ $030F
espaco        equ $0312
som_presente  equ $0315
teclas_som    equ $0316
som_tocando   equ $0317
kid_joystick  equ $031F
efeitos_ativos equ $031A
atalho_intro  equ $0364
intro_celula  equ $0358
intro_fundo   equ $035E
intro_modo    equ $0361
intro_tecla   equ $0360
intro_destino equ $0365
intro_ao_vsync equ $0367
intro_repetidos equ $0369
intro_atlas_baixo equ $036A
intro_atlas_alto equ $036B
intro_atlas_extra equ $036C
intro_fixos    equ $036D
intro_plano    equ $0363
intro_leitura equ $030B
GLIFOS_BAIXOS equ $3000
GLIFOS_ALTOS  equ $0140
JANELA_INTRO  equ $2000
SPRITES_INTRO equ $7400


; --- Vetores consumidos pelo palco ---
; Os JMPs correspondem a INTRO_* em MODULO_ABERTURA.
; A entrada inicial configura DP, instala a IRQ e encadeia capa, palco e jogo.
              org $7C00
              setdp $03
              jmp kid_intro_inicio
              jmp preparar_fluxo
              jmp ler_byte
              jmp esperar_campo
              jmp ler_tecla_d
              jmp campo_confirmado
              jmp sincronizar_troca
              jmp ajustar_base
              jmp intro_pintar_mosaico
              jmp intro_posicionar
              jmp intro_preparar_quadro
              jmp intro_salvar_quadro
              jmp intro_expandir_atlas
              jmp intro_fixar_cortinas
              jmp intro_ler_botao
kid_intro_inicio:
              lds #$0400
              lda #3
              tfr a,dp
              lda #$36
              sta PIA_FIELD
              sta PIA_LINE
              lda #$7F
              sta PIA_COLUMNS
              clr <espaco
              clr <efeitos_ativos
              clr <som_tocando
              clr <kid_joystick
              lda #1
              sta <som_presente
              ; Instalação do IRQ musical. Grave os opcodes JMP em
              ; $010C/$FEF7, seus operandos em $010D/$FEF8 e o vetor
              ; IRQ da CPU em $FFF8. O tratador está na tabela de áudio.
              lda #$7E
              sta $010C
              sta $FEF7
              ldd #SOM_IRQ_ENTRADA
              std $010D
              std $FEF8
              std $FFF8
              jsr CAPA_ENTRADA    ; capa com música até Espaço, botão ou fim da trilha
              clr $0071           ; Após a capa, RESET inicia o BASIC a frio.
              jsr SOM_PAUSAR      ; a abertura animada só usa a sincronização do vídeo
              ldx #$2400
              ldy $23FE
              ldu #$0400
              bsr kid_intro_copiar
              ldx #SPRITES_INTRO+31
              lda #$FF
intro_limpar_cache:
              sta ,x
              leax 32,x
              cmpx #$7C1F
              bne intro_limpar_cache
              jsr $0400
              sta <atalho_intro

              jsr VIDEO_INTRO_PRETO           ; retire a abertura antes de preparar $3E00

              ldx #$4000
              ldy ,x++
              ldu #$0400
              bsr kid_intro_copiar
              jmp $0400

; O empacotador arredonda os dois módulos a múltiplos de oito bytes.
kid_intro_copiar:
              leay ,y
              beq kid_intro_copiar_fim
              tfr y,d
              bitb #7
              bne kid_intro_copiar_fim
kid_intro_copiar_bloco:
              ldd ,x++
              std ,u++
              ldd ,x++
              std ,u++
              ldd ,x++
              std ,u++
              ldd ,x++
              std ,u++
              leay -8,y
              bne kid_intro_copiar_bloco
kid_intro_copiar_fim:
              rts

; --- intro_teclado.inc ---
ler_tecla_d:
              ; A linha de D também atende ao botão do joystick. Verifique
              ; que ela está alta antes de selecionar a coluna de D.
              tst <som_tocando
              beq ler_d_linha_direta
              lda <teclas_som
              bra testar_linha_d
ler_d_linha_direta:
              lda PIA_ROWS
testar_linha_d:
              ora #$FE
              cmpa #$FF
              beq selecionar_d
              tsta
              rts
selecionar_d:
              lda #$EF         ; D: coluna 4, linha 0, nível baixo.
              sta PIA_COLUMNS
              tst <som_tocando
              beq ler_d_direto
              jsr SOM_TECLADO
              bra testar_d
ler_d_direto:
              lda PIA_ROWS
testar_d:
              ldb #$7F
              stb PIA_COLUMNS  ; Restaure a coluna do Espaço.
              bita #1
              rts

; --- intro_video.inc ---
ajustar_base:
              ; A contém a base de vídeo em unidades de 512 bytes.
              ldx #$FFC6
              ldb #7
ajustar_bit_base:
              lsra
              bcc limpar_bit_base
              sta 1,x
              bra avancar_bit_base
limpar_bit_base:
              sta ,x
avancar_bit_base:
              leax 2,x
              decb
              bne ajustar_bit_base
              rts
sincronizar_troca:
              lda PIA_COLUMNS
              bsr esperar_campo
              tst <som_tocando
              bne meio_com_som
              bra esperar_meio_campo
meio_com_som:
              jmp SOM_MEIO

esperar_campo:
              tst PIA_FIELD
              bpl esperar_campo
campo_confirmado:
              lda PIA_COLUMNS
              tst <som_tocando
              bne campo_com_som
              tst <efeitos_ativos
              bne campo_com_efeitos
              rts
campo_com_som:
              jmp SOM_CAMPO

campo_com_efeitos:
              jmp EFEITOS_CAMPO

esperar_meio_campo:
              lda PIA_ROWS
              ldb #96
esperar_linha:
              tst PIA_LINE
              bpl esperar_linha
              lda PIA_ROWS
              decb
              bne esperar_linha
              rts


intro_ler_botao:
              ; Com todas as colunas altas, as linhas 0 e 1 são dos botões.
              ldb #$FF
              stb PIA_COLUMNS
              tst <som_tocando
              beq intro_botao_direto
              jsr SOM_TECLADO
              bra intro_botao_colunas
intro_botao_direto:
              lda PIA_ROWS
intro_botao_colunas:
              ldb #$7F
              stb PIA_COLUMNS
              coma
              anda #3
              beq intro_sem_botao
              sta <kid_joystick
intro_sem_botao:
              rts


; --- Descompressão incremental dos deltas ---
; Decodifica uma referência inteira na janela. O leitor percorre os
; bytes prontos, e o laço comum copia com dois ponteiros em registradores.
preparar_fluxo:
              std <fluxo
              ldd #JANELA_INTRO
              std <historia
              std <intro_leitura
              clr <bits
              rts

ler_byte:
              ldx <intro_leitura
              cmpx <historia
              bne intro_ler_pronto
              bsr intro_token
              ldx <intro_leitura
intro_ler_pronto:
              lda ,x+
              cmpx #VIDEO_B
              bne intro_byte_pronto
              ldx #JANELA_INTRO
intro_byte_pronto:
              stx <intro_leitura
              tsta
              rts

intro_token:
              ldx <fluxo
              tst <bits
              bne intro_bits_prontos
              lda ,x+
              sta <controle
              lda #8
              sta <bits
intro_bits_prontos:
              dec <bits
              lsr <controle
              bcs intro_referencia
              lda ,x+
              stx <fluxo
              ldx <historia
              sta ,x+
              cmpx #VIDEO_B
              bne intro_literal_pronto
              ldx #JANELA_INTRO
intro_literal_pronto:
              stx <historia
              rts

intro_referencia:
              ldd ,x++
              stx <fluxo
              pshs y,a
              lsra
              lsra
              lsra
              adda #3
              sta <restantes
              puls a
              anda #3
              addd <historia
              cmpa #$24
              bcs intro_origem_pronta
              suba #4
intro_origem_pronta:
              tfr d,y
              ldx <historia
              ldb <restantes
              cmpx #VIDEO_B-34
              bcc intro_copiar_com_volta
              cmpy #VIDEO_B-34
              bcc intro_copiar_com_volta
intro_copiar_direto:
              lda ,y+
              sta ,x+
              decb
              bne intro_copiar_direto
              bra intro_referencia_pronta
intro_copiar_com_volta:
              lda ,y+
              cmpy #VIDEO_B
              bne intro_gravar_referencia
              ldy #JANELA_INTRO
intro_gravar_referencia:
              sta ,x+
              cmpx #VIDEO_B
              bne intro_contar_referencia
              ldx #JANELA_INTRO
intro_contar_referencia:
              decb
              bne intro_copiar_com_volta
intro_referencia_pronta:
              stx <historia
              puls y,pc

; O gerador alinha os deltas para que nenhum cruze o fim da janela.
; Produza até haver um quadro inteiro disponível para o leitor em U.
intro_preparar_quadro:
              ldd <historia
              subd <intro_leitura
              bita #3
              bne intro_quadro_pronto
              jsr intro_token
              tst PIA_FIELD
              bpl intro_preparar_quadro
              jsr [intro_ao_vsync]
              bra intro_preparar_quadro
intro_quadro_pronto:
              ldu <intro_leitura
              lda ,u+
              cmpa #$FF
              bne intro_duracao_pronta
              ldd #JANELA_INTRO
              std <intro_leitura
              bra intro_preparar_quadro
intro_duracao_pronta:
              tsta
              rts

intro_salvar_quadro:
              cmpu #VIDEO_B
              bne intro_gravar_cursor
              ldu #JANELA_INTRO
intro_gravar_cursor:
              stu <intro_leitura
              rts


; --- Atlas de mosaicos em RAM ---
intro_expandir_atlas:
              tfr d,x
              lda ,x+
              sta <intro_repetidos
              ldd ,x++
              std <intro_atlas_baixo
              ldd ,x++
              std <intro_atlas_extra
              tfr x,d
              jsr preparar_fluxo
              clr <intro_plano
intro_expandir_plano:
              clra
              ldb <intro_atlas_baixo
              tfr d,y
              ldu #GLIFOS_BAIXOS
              bsr intro_expandir_banco
              tst <intro_tecla
              bne intro_atlas_pronto
              clra
              ldb <intro_atlas_alto
              beq intro_expandir_extra
              tfr d,y
              ldu #GLIFOS_ALTOS
              bsr intro_expandir_banco
              tst <intro_tecla
              bne intro_atlas_pronto
intro_expandir_extra:
              clra
              ldb <intro_atlas_extra
              beq intro_proximo_plano
              tfr d,y
              ldu #$0000
              bsr intro_expandir_banco
              tst <intro_tecla
              bne intro_atlas_pronto
intro_proximo_plano:
              inc <intro_plano
              lda <intro_plano
              cmpa #8
              bne intro_expandir_plano
intro_atlas_pronto:
              rts
intro_expandir_banco:
              lda <intro_plano
              leau a,u
intro_expandir_glifos:
              jsr ler_byte
              sta ,u
              leau 8,u
              tst PIA_FIELD
              bpl intro_proximo_glifo
              jsr [intro_ao_vsync]
              tst <intro_tecla
              bne intro_glifos_prontos
intro_proximo_glifo:
              leay -1,y
              bne intro_expandir_glifos
intro_glifos_prontos:
              rts

; Recalcula o endereço só após um salto. Mosaicos consecutivos
; avançam pelo endereço já guardado, com ajuste na borda da linha.
intro_posicionar:
              pshs b
              andb #$F0
              lslb
              rola
              lslb
              rola
              lslb
              rola
              adda <intro_fundo
              tfr d,x
              puls b
              andb #$0F
              tst <intro_modo
              bne intro_posicionar_x
              lslb
intro_posicionar_x:
              abx
              stx <intro_destino
              rts

; A = índice no atlas, Y = endereço do mosaico.
intro_atlas_mosaico:
              ldb #8
              mul
              ldy #GLIFOS_BAIXOS
              cmpa #4
              bcs intro_mosaico_endereco
              cmpd #184*8
              bcc intro_mosaico_extra
              suba #4
              ldy #GLIFOS_ALTOS
intro_mosaico_endereco:
              leay d,y
              rts
intro_mosaico_extra:
              subd #184*8
              tfr d,y
              rts


; --- Desenho no backbuffer e rotinas geradas ---
intro_pintar_mosaico:
              tst <intro_modo
              beq intro_mosaico_compilado
              cmpa <intro_repetidos
              bcs intro_repetido_mono
              bsr intro_atlas_mosaico
              ldx <intro_destino
              ldd ,y++
              sta ,x
              stb 16,x
              ldd ,y++
              sta 32,x
              stb 48,x
              ldd ,y++
              sta 64,x
              stb 80,x
              ldd ,y
              sta 96,x
              stb 112,x
              bra intro_mosaico_avancar_mono
intro_repetido_mono:
              bsr intro_atlas_mosaico
              ldd ,y
              ldx <intro_destino
              sta ,x
              stb 16,x
              sta 32,x
              stb 48,x
              sta 64,x
              stb 80,x
              sta 96,x
              stb 112,x
intro_mosaico_avancar_mono:
              leax 1,x
              ldb #112
              bra intro_mosaico_avancar

; Entradas fixas para a cortina, seguidas pelo cache dos demais mosaicos.
intro_fixar_cortinas:
              tst <intro_tecla
              bne intro_cortinas_prontas
              clra
intro_fixar_sprite:
              pshs a
              bsr intro_endereco_fixo
              lda ,s
              bsr intro_compilar_sprite
              puls a
              inca
              cmpa <intro_fixos
              bcs intro_fixar_sprite
intro_cortinas_prontas:
              rts

intro_mosaico_compilado:
              cmpa <intro_fixos
              bcc intro_mosaico_cache
              bsr intro_endereco_fixo
              bra intro_executar_sprite

intro_endereco_fixo:
              ldb #32
              mul
              addd #SPRITES_INTRO
              tfr d,y
              rts

intro_mosaico_cache:
              pshs a
              ldb #32
              mul
              tst <intro_fixos
              beq intro_cache_livre
              anda #1
              adda #6
              bra intro_endereco_pronto
intro_cache_livre:
              anda #7
intro_endereco_pronto:
              addd #SPRITES_INTRO
              tfr d,y
              puls a
              cmpa 31,y
              beq intro_executar_sprite
              bsr intro_compilar_sprite
              bra intro_executar_sprite

; --- Compilação em RAM dos mosaicos da abertura ---
; A = índice no atlas. Y = slot de 32 bytes do cache. Copia o modelo de
; 24 bytes e preenche seus quatro operandos com a imagem do mosaico.
intro_compilar_sprite:
              sta 31,y
              pshs a,y,u
              tfr y,u
              ldx #intro_modelo_sprite
              ldy #24
              jsr kid_intro_copiar
              puls a,y
              tfr y,x
              jsr intro_atlas_mosaico
              ldd ,y++
              std 1,x
              ldd ,y++
              std 6,x
              ldd ,y++
              std 12,x
              ldd ,y
              std 18,x
              tfr x,y
              puls u
              rts
intro_executar_sprite:
              ldx <intro_destino
              jsr ,y
              leax 2,x
              ldb #96

intro_mosaico_avancar:
              inc <intro_celula+1
              bne intro_mosaico_coluna
              inc <intro_celula
intro_mosaico_coluna:
              lda <intro_celula+1
              bita #$0F
              bne intro_mosaico_pronto
              abx
intro_mosaico_pronto:
              stx <intro_destino
              tst PIA_FIELD
              bmi intro_mosaico_vsync
              rts
intro_mosaico_vsync:
              jmp [intro_ao_vsync]

; --- Modelo de instruções para o cache de sprites ---
; Modelo copiado para a RAM de sprites. Os quatro operandos imediatos
; são preenchidos com os bytes da arte antes da primeira execução.
intro_modelo_sprite:
              ldd #$8080
              std ,x
              ldd #$8080
              std 32,x
              ldd #$8080
              std 64,x
              ldd #$8080
              std 96,x
              rts
              end
    endc

; ========================================================================
; MODULO_ABERTURA
; Palco SG12, créditos e deltas da animação.
    ifdef MODULO_ABERTURA
; O módulo ocupa a futura página A da demo. As duas páginas de 3 KiB
; servem ao palco em SG12 e aos créditos monocromáticos.
PIA_ROWS      equ $FF00
PIA_FIELD     equ $FF03
VDG_MODE      equ $FF22
VIDEO_INTRO_A equ $2400
VIDEO_INTRO_B equ $3400
VIDEO_TAMANHO equ 16*192
GLIFOS_BAIXOS equ $3000          ; 128 mosaicos de oito bytes
GLIFOS_ALTOS  equ $0140          ; 56 mosaicos abaixo da página direta
SAM_INTRO_A   equ $FFCC
SAM_INTRO_B   equ $FFCD


; --- Interface com MODULO_INTRO e MODULO_FAIXAS ---
INTRO_FLUXO   equ $7C03
INTRO_BYTE    equ $7C06
INTRO_CAMPO   equ $7C09
INTRO_TECLA_D equ $7C0C
INTRO_ACK     equ $7C0F
INTRO_SINC    equ $7C12
INTRO_BASE    equ $7C15
INTRO_PINTAR  equ $7C18
INTRO_POSICAO equ $7C1B
INTRO_LER_QUADRO equ $7C1E
INTRO_SALVAR  equ $7C21
intro_expandir_atlas equ $7C24
INTRO_CORTINAS equ $7C27
INTRO_BOTAO   equ $7C2A
INTRO_FAIXAS  equ $7300
SOM_INICIO    equ $8000
SOM_CONTINUAR equ SOM_INICIO+3
SOM_TECLADO   equ SOM_INICIO+15

som_presente  equ $0315
som_tocando   equ $0317
espaco        equ $0312
intro_celula  equ $0358
intro_tempo   equ $035A
intro_conta   equ $035B
intro_glifo   equ $035C
intro_fundo   equ $035E
intro_proximo equ $035F
intro_tecla   equ $0360
intro_modo    equ $0361           ; 0 para SG12, 1 para monocromático
intro_limpezas equ $0362
intro_plano   equ $0363
intro_destino equ $0365
intro_ao_vsync equ $0367
intro_repetidos equ $0369
intro_atlas_baixo equ $036A
intro_atlas_alto equ $036B
intro_atlas_extra equ $036C


; --- Entrada SG12 e preparação das duas páginas ---
              org $0400
              setdp $03
apresentacao:
              ldd #intro_campo_durante_desenho
              std <intro_ao_vsync
              clr <intro_tecla
              clr <intro_modo
              clr <intro_limpezas
              lda #1
              sta <intro_tempo
              ldd #VIDEO_INTRO_A
              jsr intro_limpar_pagina
              jsr INTRO_SINC
              lda #VIDEO_INTRO_A/$0200
              jsr INTRO_BASE
              jsr INTRO_CAMPO
              sta $FFC0        ; SAM modo 4, SG12
              sta $FFC2
              sta $FFC5
              lda VDG_MODE
              anda #7
              sta VDG_MODE
              ldd #VIDEO_INTRO_B
              jsr intro_limpar_pagina
              lda #$34
              sta <intro_fundo
              ldd #glifos_cor
              jsr intro_expandir_atlas
              jsr INTRO_CORTINAS

              ; A trilha da capa já foi pausada pelo carregador.
              ldd #dados_cor
              jsr INTRO_FLUXO


; --- Decodificação dos quadros e troca de modo ---
; O fluxo fornece deltas para a página oculta. A troca de página
; e a passagem de SG12 para monocromático são sincronizadas por campo.
intro_quadro:
              jsr INTRO_LER_QUADRO
              sta <intro_proximo
              bne intro_novo_delta
              tst <intro_modo
              lbne intro_esperar
              ; Troque o atlas enquanto o palco ainda está visível.
              inc <intro_modo
              lda #2
              sta <intro_limpezas
              ldd #glifos_mono
              jsr intro_expandir_atlas
              ldd #dados_mono
              jsr INTRO_FLUXO
              bra intro_quadro

intro_novo_delta:
              tst <intro_tecla
              bne intro_esperar
              tst <intro_limpezas
              beq intro_zerar_delta
              ; Antes dos primeiros deltas mono, limpe cada página oculta.
              lda <intro_fundo
              clrb
              pshs u
              jsr intro_limpar_pagina
              puls u
              dec <intro_limpezas
              tst <intro_tecla
              bne intro_esperar
intro_zerar_delta:
              clr <intro_celula
              clr <intro_celula+1
              lda <intro_fundo
              clrb
              std <intro_destino
              ; O delta já parte da imagem que está na página oculta.
              ; $00–$BF desenham um mosaico e $C0–$FC saltam de 1 a 61.
              ; $FD salta, $FE repete e $FF encerra o quadro.
intro_pacote:
              lda ,u+
              cmpa #$C0
              bcs intro_literal
              cmpa #$FA
              bcs intro_classificar_salto
              cmpa #$FC
              beq intro_literal_estendido
              bcc intro_classificar_salto
              jsr INTRO_FAIXAS
              tst <intro_tecla
              bne intro_esperar
              bra intro_pacote
intro_classificar_salto:
              cmpa #$FD
              bcs intro_salto_curto
              beq intro_salto_longo
              cmpa #$FE
              beq intro_repetir
              jsr INTRO_SALVAR
              bra intro_esperar

intro_salto_curto:
              suba #$BF
              bra intro_saltar
intro_salto_longo:
              lda ,u+
intro_saltar:
              tfr a,b
              clra
              addd <intro_celula
              std <intro_celula
              jsr INTRO_POSICAO
              bra intro_pacote

intro_literal_estendido:
              lda ,u+
intro_literal:
              jsr intro_pintar
              tst <intro_tecla
              bne intro_esperar
              bra intro_pacote

intro_repetir:
              ldd ,u++
              std <intro_conta     ; contador e índice do mosaico
intro_repetir_celula:
              lda <intro_glifo
              jsr intro_pintar
              tst <intro_tecla
              bne intro_esperar
              dec <intro_conta
              bne intro_repetir_celula
              bra intro_pacote

intro_esperar:
              tst <intro_tecla
              bne intro_sair

intro_trocar:
              ; Confirme campos pendentes antes e depois de programar F3.
              ; A página que saiu só pode ser escrita após a recarga do SAM.
              tst PIA_FIELD
              bpl intro_programar
              jsr INTRO_ACK
intro_programar:
              lda <intro_proximo
              beq intro_final
              lda <intro_limpezas
              cmpa #1
              bne intro_escolher_pagina
              ; Para trocar também o modo, programe F3 com antecedência.
              jsr INTRO_SINC
intro_escolher_pagina:
              lda <intro_fundo
              cmpa #$34
              beq intro_mostrar_b
              sta SAM_INTRO_A
              bra intro_programado
intro_mostrar_b:
              sta SAM_INTRO_B
intro_programado:
              lda <intro_limpezas
              cmpa #1
              beq intro_aguardar_modo
              tst PIA_FIELD
              bpl intro_aguardar_recarga
              jsr INTRO_ACK
intro_aguardar_recarga:
              jsr INTRO_CAMPO
              bra intro_verificar_teclas
intro_aguardar_modo:
              tst PIA_FIELD
              bpl intro_aguardar_modo
              ; Atualize SAM e VDG antes do processamento de áudio do campo.
              sta $FFC1        ; SAM modo 5, 16 bytes por linha
              lda VDG_MODE
              anda #7
              ora #$D8         ; 128 × 192 monocromático
              sta VDG_MODE
              jsr INTRO_ACK

; --- Controles do palco e retorno ao carregador ---
intro_verificar_teclas:
              bsr intro_ler_teclas
              tst <intro_tecla
              bne intro_sair
              lda <intro_fundo
              eora #$10
              sta <intro_fundo
              lda <intro_proximo
              sta <intro_tempo
              jmp intro_quadro

intro_final:
              jsr INTRO_CAMPO
              bsr intro_ler_teclas
intro_sair:
              lda <intro_tecla
              cmpa #2
              bne intro_retorno
              inc <espaco
              clra
intro_retorno:
              rts

intro_ler_teclas:
              jsr INTRO_BOTAO
              bne intro_avancar
              jsr INTRO_TECLA_D
              beq intro_pular_demo
              lda PIA_ROWS
intro_testar_espaco:
              bita #8
              bne intro_retorno
intro_avancar:
              lda #2
              sta <intro_tecla
              rts
intro_pular_demo:
              ; D divide a linha com o botão da porta direita.
              jsr INTRO_BOTAO
              beq intro_so_d
              bra intro_avancar
intro_so_d:
              lda #1
              sta <intro_tecla
              rts



; --- Limpeza e sincronização da VRAM ---
intro_limpar_pagina:
              std <intro_celula
              adda #VIDEO_TAMANHO/$0100
              tfr d,u
              ldd #$8080       ; preto em SG12
              tst <intro_modo
              beq intro_precarga
              ldd #$FFFF
intro_precarga:
              tfr d,x
              tfr d,y
intro_limpar:
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              tst PIA_FIELD
              bpl intro_comparar_limite
              pshs a,b
              bsr intro_campo_durante_desenho
              puls a,b
              tst <intro_modo
              beq intro_comparar_limite
              tst <intro_tecla
              bne intro_pagina_pronta
intro_comparar_limite:
              cmpu <intro_celula
              bne intro_limpar
intro_pagina_pronta:
              rts

intro_pintar equ INTRO_PINTAR
intro_campo_durante_desenho:
              jsr INTRO_ACK
              bra intro_ler_teclas

; --- port_dados.inc ---
glifos_cor:
    fcb $01,$80,$38,$1D,$2C
    fcb $0A,$80,$67,$FF,$95,$07,$FF,$9A,$9A,$9A,$9F,$54,$9F,$B5,$1F,$FF
    fcb $BA,$27,$FF,$BF,$07,$FF,$0D,$00,$09,$14,$80,$80,$12,$09,$20,$09
    fcb $00,$0D,$12,$13,$14,$9F,$9A,$9F,$95,$40,$9A,$9F,$80,$95,$9A,$BF
    fcb $37,$C4,$09,$89,$17,$E7,$20,$80,$7F,$FF,$85,$8A,$8A,$0F,$A7,$2B
    fcb $1F,$A4,$17,$FF,$9F,$27,$FF,$B5,$17,$A6,$C5,$CA,$80,$FA,$FF,$95
    fcb $9F,$CA,$80,$C5,$57,$7B,$BF,$1F,$DB,$17,$F1,$37,$CF,$2F,$E0,$17
    fcb $E1,$0F,$F4,$8A,$07,$BF,$05,$17,$9D,$B5,$17,$E5,$9A,$F5,$80,$9A
    fcb $FF,$17,$27,$DB,$0F,$DD,$0F,$3D,$BF,$0F,$F4,$80,$9A,$9A,$B8,$80
    fcb $95,$80,$0F,$30,$17,$D0,$17,$F7,$80,$07,$FB,$00,$01,$03,$05,$05
    fcb $0D,$0F,$13,$13,$07,$2F,$86,$1F,$89,$27,$2B,$05,$80,$80,$03,$13
    fcb $80,$01,$0F,$80,$05,$13,$05,$0D,$56,$DA,$38,$9A,$9F,$BF,$1F,$54
    fcb $17,$65,$17,$F7,$9F,$9F,$47,$07,$EE,$1F,$57,$0F,$F0,$BF,$BF,$CA
    fcb $1F,$D4,$C5,$CE,$CA,$1F,$DA,$0F,$DE,$0F,$DF,$95,$95,$0F,$DE,$07
    fcb $70,$7E,$9F,$0F,$C7,$17,$91,$17,$C0,$07,$E5,$0F,$E1,$07,$36,$85
    fcb $60,$BA,$80,$BF,$B5,$BF,$0F,$26,$0E,$C6,$B5,$80,$BA,$F5,$F5,$FF
    fcb $FF,$FF,$FA,$B6,$56,$FC,$BA,$BA,$07,$1C,$16,$55,$16,$4E,$FE,$56
    fcb $FE,$56,$4E,$54,$69,$6E,$56,$CA,$CF,$7E,$56,$95,$FE,$56,$7E,$56
    fcb $C5,$C8,$80,$9A,$CF,$56,$56,$BA,$B5,$46,$56,$0F,$33,$E9,$17,$D0
    fcb $BA,$B5,$0E,$56,$B5,$FE,$56,$FE,$56,$FE,$56,$2F,$17,$2F,$26,$56
    fcb $07,$FF,$F6,$56,$B5,$5E,$56,$C5,$C5,$B8,$CF,$CF,$CF,$07,$BA,$0F
    fcb $D6,$07,$D4,$9F,$2F,$55,$AB,$07,$BA,$06,$7B,$9F,$07,$30,$B5,$0F
    fcb $35,$80,$F4,$AC,$D9,$1F,$E9,$20,$09,$3E,$5D,$17,$DF,$80,$06,$63
    fcb $06,$77,$F7,$17,$EF,$0D,$28,$07,$D4,$80,$0F,$A4,$0F,$96,$0F,$6C
    fcb $0F,$FD,$82,$9A,$17,$99,$80,$BA,$8F,$80,$CA,$07,$19,$FC,$8F,$85
    fcb $17,$06,$07,$2D,$16,$F4,$07,$DA,$0F,$DE,$0E,$4E,$B7,$07,$CE,$07
    fcb $FB,$05,$70,$9A,$0F,$E7,$16,$37,$9F,$17,$17,$1F,$0E,$8F,$0F,$9D
    fcb $0F,$24,$07,$FB,$0E,$56,$9A,$9A,$CA,$BF,$0F,$C6,$05,$44,$0F,$C4
    fcb $07,$3B,$24,$AC,$17,$BD,$BF,$2C,$AC,$B6,$BF,$07,$27,$04,$AC,$80
    fcb $AE,$56,$2F,$E9,$13,$65,$37,$C7,$85,$79,$BF,$E9,$0E,$8A,$8A,$8F
    fcb $8F,$1D,$87,$2D,$57,$5F,$45,$51,$2F,$FF,$2D,$49,$1D,$44,$1C,$DE
    fcb $B5,$3E,$88,$C5,$BE,$C5,$05,$36,$F6,$56,$06,$B9,$EC,$AC,$B6,$56
    fcb $80,$86,$56,$7F,$05,$A4,$F6,$56,$0F,$DE,$17,$A4,$FE,$56,$15,$B7
    fcb $E6,$56,$B5,$FF,$4E,$56,$2C,$AC,$07,$D1,$0C,$AC,$FE,$56,$AE,$7C
    fcb $FF,$FF,$56,$56,$0B,$67,$FF,$DE,$56,$B5,$8E,$56
dados_cor:
    fcb $00,$01,$FF,$01,$FD,$B7,$0E,$20,$CD,$00,$0E,$20,$FF,$01,$FB,$05
    fcb $8F,$02,$00,$08,$BF,$FD,$A7,$24,$24,$CD,$27,$12,$29,$0F,$FD,$24
    fcb $24,$0F,$EB,$0E,$04,$10,$00,$BF,$FD,$96,$0E,$24,$24,$20,$CB,$1C
    fcb $0E,$C1,$67,$FC,$07,$EB,$07,$DD,$04,$0C,$08,$00,$01,$BA,$FB,$04
    fcb $2C,$08,$01,$B5,$28,$FB,$04,$4C,$17,$F4,$6C,$17,$F4,$8D,$06,$40
    fcb $08,$BF,$FB,$05,$8D,$02,$0F,$FA,$91,$25,$0F,$FA,$06,$17,$EE,$07
    fcb $8C,$0F,$DC,$07,$AC,$29,$0F,$DC,$07,$CC,$17,$F4,$EC,$07,$F4,$FD
    fcb $96,$30,$27,$C1,$29,$CB,$87,$FC,$07,$9D,$03,$8B,$22,$0A,$07,$D9
    fcb $03,$AB,$0A,$07,$CD,$03,$CB,$1D,$17,$F4,$EB,$0F,$F4,$07,$85,$0F
    fcb $A3,$0C,$02,$10,$95,$07,$FA,$12,$0F,$FA,$07,$17,$EE,$08,$0B,$0F
    fcb $DC,$A4,$08,$2B,$0F,$DC,$08,$4B,$17,$F4,$6B,$07,$F4,$C0,$FD,$85
    fcb $0E,$C3,$20,$C9,$C7,$FC,$0F,$95,$A4,$0A,$0C,$0F,$A1,$2A,$0C,$0F
    fcb $95,$4A,$17,$F4,$12,$6A,$17,$F4,$8B,$0A,$07,$A7,$04,$8B,$02,$2A
    fcb $18,$07,$FA,$93,$0F,$FA,$07,$17,$EE,$08,$8A,$49,$0F,$DC,$08,$AA
    fcb $0F,$DC,$08,$CA,$17,$F4,$EA,$81,$07,$F4,$FD,$75,$27,$C3,$29,$C9
    fcb $FF,$FC,$11,$0F,$22,$02,$89,$0E,$07,$C9,$02,$A9,$0E,$E9,$07,$BD
    fcb $02,$C9,$17,$F4,$E9,$0F,$F4,$07,$75,$0F,$8D,$A8,$0A,$02,$20,$07
    fcb $FA,$14,$0F,$FA,$08,$17,$EE,$24,$09,$09,$0F,$DC,$09,$29,$0F,$DC
    fcb $09,$49,$05,$17,$F4,$69,$07,$F4,$FD,$64,$0E,$C5,$20,$4E,$C7,$FF
    fcb $FC,$37,$FC,$0F,$85,$08,$10,$0F,$91,$28,$2A,$10,$0F,$85,$48,$17
    fcb $F4,$68,$17,$F4,$89,$0E,$A1,$07,$97,$03,$89,$02,$28,$07,$FA,$95
    fcb $0F,$FA,$92,$08,$17,$EE,$09,$88,$0F,$DC,$09,$A8,$0F,$DC,$14,$09
    fcb $C8,$17,$F4,$E8,$07,$F4,$FD,$54,$27,$38,$C5,$29,$C7,$FF,$FC,$77
    fcb $FC,$07,$7D,$01,$87,$22,$12,$07,$B9,$01,$A7,$12,$07,$AD,$01,$C7
    fcb $1D,$17,$F4,$E7,$0F,$F4,$07,$65,$0F,$7D,$08,$02,$30,$95,$07,$FA
    fcb $16,$0F,$FA,$09,$17,$EE,$0A,$07,$0F,$DC,$A4,$0A,$27,$0F,$DC,$0A
    fcb $47,$17,$F4,$67,$07,$F4,$C0,$FD,$43,$0E,$C7,$20,$C5,$FF,$FC,$B7
    fcb $FC,$49,$0F,$75,$06,$14,$0F,$81,$26,$14,$0F,$75,$46,$25,$17,$F4
    fcb $66,$17,$F4,$87,$12,$07,$87,$02,$87,$54,$02,$38,$07,$FA,$97,$0F
    fcb $FA,$09,$17,$EE,$0A,$92,$86,$0F,$DC,$0A,$A6,$0F,$DC,$0A,$C6,$17
    fcb $F4,$82,$E6,$07,$F4,$F2,$27,$C7,$29,$C5,$FF,$FC,$71,$F7,$FC,$FF
    fcb $FF,$00,$FF,$FF,$FF,$FF,$C7,$FF,$01,$10,$FB,$00,$85,$16,$07,$49
    fcb $00,$A5,$16,$E9,$07,$3D,$00,$C5,$17,$F4,$E5,$0F,$F4,$06,$F5,$0F
    fcb $0D,$A8,$06,$02,$40,$07,$FA,$18,$0F,$FA,$0A,$17,$EE,$24,$0B,$05
    fcb $0F,$DC,$0B,$25,$0F,$DC,$0B,$45,$05,$17,$F4,$65,$07,$F4,$E1,$0E
    fcb $C9,$20,$C3,$8F,$FF,$FC,$FF,$FC,$27,$FC,$06,$73,$00,$04,$18,$0F
    fcb $72,$D4,$24,$18,$0F,$66,$44,$17,$F4,$64,$0F,$F4,$07,$4E,$A1,$07
    fcb $78,$01,$85,$02,$48,$07,$FA,$99,$0F,$FA,$92,$0A,$17,$EE,$0B,$84
    fcb $0F,$DC,$0B,$A4,$0F,$DC,$14,$0B,$C4,$17,$F4,$E4,$07,$F4,$D1,$27
    fcb $C9,$3C,$29,$C3,$FF,$FC,$FF,$FC,$67,$FC,$0F,$5E,$03,$1A,$A9,$0F
    fcb $6A,$23,$1A,$0F,$6A,$43,$17,$F4,$63,$17,$F4,$88,$84,$18,$04,$07
    fcb $64,$04,$02,$50,$07,$FA,$92,$1A,$0F,$FA,$0B,$04,$0F,$EE,$0B,$83
    fcb $0F,$DC,$A4,$0B,$A3,$0F,$DC,$0B,$C3,$17,$F4,$E3,$07,$F4,$E0,$D0
    fcb $0E,$CB,$20,$C1,$FF,$FC,$FF,$FC,$67,$FC,$01,$0F,$5E,$83,$02,$58
    fcb $BF,$FB,$00,$9B,$01,$07,$FA,$C0,$24,$CB,$24,$C1,$27,$CB,$BE,$29
    fcb $FF,$FC,$FF,$FC,$77,$FC,$07,$A4,$0F,$92,$82,$17,$92,$8A,$9C,$07
    fcb $FA,$0E,$07,$EE,$20,$0E,$CD,$FF,$FD,$57,$E7,$FD,$0F,$B9,$0F,$A6
    fcb $81,$17,$A6,$9D,$07,$FA,$24,$E0,$CD,$24,$27,$CD,$29,$FF,$FD,$D7
    fcb $FD,$07,$BB,$04,$FF,$01,$0F,$B6,$C5,$28,$0F,$C5,$29,$49,$5F,$FA
    fcb $22,$0C,$3F,$FA,$21,$0B,$0F,$FA,$00,$02,$00,$07,$FA,$C4,$2B,$00
    fcb $00,$1F,$C4,$21,$07,$F8,$28,$00,$00,$0F,$0F,$F8,$21,$00,$24,$00
    fcb $0B,$07,$F8,$C3,$2A,$0C,$B7,$1E,$C3,$A8,$29,$23,$1A,$07,$FF,$19
    fcb $0F,$F3,$0D,$0F,$F6,$98,$1D,$27,$C3,$07,$D6,$07,$D4,$C3,$29,$9F
    fcb $F6,$7A,$22,$0F,$F6,$0C,$FF,$F6,$1C,$56,$9F,$F6,$0F,$38,$FF,$43
    fcb $FC,$19,$BC,$00,$D6,$00,$00,$CD,$17,$FD,$CC,$4D,$0F,$21,$CB,$17
    fcb $FB,$07,$2F,$1E,$CB,$0F,$1A,$CB,$A9,$07,$7B,$0C,$CB,$0F,$D8,$CA
    fcb $1F,$1B,$C9,$07,$0C,$AF,$0F,$0A,$17,$15,$1F,$BE,$17,$15,$C4,$1F
    fcb $F4,$C9,$57,$F9,$E4,$C8,$2B,$1F,$F8,$1F,$C7,$C7,$F7,$16,$F1,$07
    fcb $95,$F1,$7F,$F7,$FF,$01,$D5,$17,$7C,$3F,$FB,$17,$72,$17,$FB,$81
    fcb $0E,$85,$CB,$00,$C1,$00,$CA,$2B,$07,$FB,$28,$1F,$C9,$28,$07,$FA
    fcb $0F,$07,$64,$C1,$00,$00,$0B,$C8,$2A,$00,$C3,$00,$1E,$C7,$6A,$19
    fcb $07,$FA,$0D,$07,$B5,$C3,$17,$AF,$3F,$FA,$22,$C5,$07,$FA,$0C,$87
    fcb $FA,$00,$C5,$00,$2F,$FC,$07,$88,$AF,$07,$B7,$0F,$A2,$47,$9E,$1F
    fcb $FA,$2A,$07,$FA,$1E,$27,$92,$B2,$22,$07,$FA,$0C,$C9,$07,$C3,$27
    fcb $8E,$21,$07,$FA,$26,$0B,$4F,$B8,$0F,$FC,$C6,$2B,$07,$FB,$1F,$C5
    fcb $B5,$7F,$FA,$28,$07,$FA,$0F,$47,$FA,$07,$12,$D4,$1F,$A8,$5F,$4F
    fcb $FA,$1F,$9C,$1F,$FA,$17,$22,$17,$90,$2B,$07,$FB,$1F,$13,$27,$30
    fcb $17,$8A,$C6,$2A,$07,$BE,$1E,$C5,$19,$A5,$07,$FA,$0D,$7F,$A6,$C5
    fcb $22,$07,$FA,$0C,$87,$FA,$FF,$47,$56,$07,$82,$07,$B7,$0F,$A2,$47
    fcb $9E,$1F,$FA,$1F,$22,$4E,$C2,$EB,$0F,$28,$1F,$8E,$21,$07,$FA,$0B
    fcb $57,$0E,$07,$FC,$04,$D8,$50,$C7,$00,$1F,$C3,$7F,$FA,$28,$07,$FA
    fcb $0F,$DB,$47,$FA,$07,$0C,$D3,$DE,$5E,$36,$AC,$C6,$4E,$CA,$17,$8A
    fcb $44,$C4,$2A,$07,$BE,$1E,$C3,$19,$07,$FA,$0D,$FB,$7F,$A6,$04,$C2
    fcb $C7,$04,$C3,$7F,$FA,$2F,$1C,$07,$FC,$07,$82,$5F,$AE,$56,$1F,$22
    fcb $4E,$C2,$0F,$28,$1F,$8E,$21,$07,$FA,$0B,$93,$4F,$B8,$0F,$FC,$C2
    fcb $2B,$07,$FB,$1F,$C1,$7F,$FA,$1A,$28,$07,$FA,$0F,$4F,$FA,$2F,$8A
    fcb $C0,$8F,$C3,$D5,$B7,$88,$C7,$07,$8A,$C7,$57,$8C,$C9,$FF,$8E,$37
    fcb $8E,$0C,$CB,$0F,$27,$FC,$07,$94,$E5,$8F,$E1,$05,$80,$FF,$01,$FD
    fcb $49,$05,$FD,$3B,$0F,$F8,$10,$85,$05,$F3,$69,$07,$F9,$BA,$69,$CB
    fcb $08,$02,$FF,$FF,$1C,$00,$FD,$89,$B0,$FD,$84,$3D,$02,$07,$EB,$67
    fcb $8F,$E0,$B0,$07,$F9,$00,$45,$05,$E0,$8F,$FF,$01,$E7,$8F,$44,$DB
    fcb $05,$0F,$FA,$FD,$3B,$0A,$07,$EC,$64,$08,$0A,$E2,$10,$07,$F9,$88
    fcb $10,$EB,$63,$21,$07,$F9,$B5,$63,$E2,$62,$07,$F9,$A8,$05,$42,$EF
    fcb $0F,$F9,$6B,$02,$FD,$3C,$0F,$A5,$47,$28,$05,$E2,$02,$17,$F9,$DD
    fcb $07,$C1,$FD,$66,$04,$8F,$C1,$0F,$B3,$69,$B0,$FD,$3B,$14,$91,$07
    fcb $F8,$A5,$14,$ED,$0F,$C6,$A7,$5E,$17,$BF,$10,$8B,$14,$DA,$5E,$07
    fcb $F9,$86,$05,$C3,$11,$0F,$E4,$65,$8F,$DF,$07,$C0,$E9,$5D,$F9,$8A
    fcb $8F,$0F,$FA,$DC,$07,$F4,$D7,$5D,$EE,$17,$FA,$12,$CB,$07,$8B,$E4
    fcb $10,$0F,$E2,$FD,$46,$05,$84,$E0,$5D,$07,$F9,$68,$5D,$DF,$B8,$07
    fcb $F9,$10,$89,$B8,$FD,$3C,$0F,$C5,$C6,$14,$CF,$11,$0F,$B0,$D7,$63
    fcb $C1,$0F,$F9,$B9,$10,$DF,$89,$1F,$F9,$DD,$61,$07,$F9,$B8,$10,$DE
    fcb $0F,$F9,$08,$84,$08,$F2,$0F,$45,$69,$B2,$D9,$08,$01,$0F,$69,$90
    fcb $C1,$B2,$FF,$01,$E8,$8F,$00,$FD,$3C,$90,$FF,$01,$E6,$8F,$C0,$29
    fcb $07,$8D,$E5,$17,$17,$FB,$D0,$07,$DA,$F7,$10,$12,$F0,$0F,$3D,$6A
    fcb $02,$0F,$04,$FD,$87,$05,$44,$FD,$3D,$0F,$9B,$B7,$B0,$CC,$1F,$F9
    fcb $DF,$22,$6B,$07,$F9,$D6,$72,$C0,$0F,$F9,$CA,$10,$24,$CA,$72,$0F
    fcb $94,$11,$CF,$16,$E7,$6C,$EF,$02,$11,$07,$F9,$76,$10,$D0,$6C,$FF
    fcb $01,$10,$F9,$10,$FD,$3B,$07,$EB,$F6,$6A,$C1,$01,$17,$FA,$C0,$6A
    fcb $FF,$01,$F8,$6A,$EF,$12,$B2,$0F,$A7,$B2,$DE,$0F,$B6,$8A,$14,$EE
    fcb $12,$97,$0E,$7B,$97,$CD,$0F,$C4,$C9,$10,$CA,$89,$0F,$4A,$B4,$0A
    fcb $17,$43,$7A,$B0,$F8,$0E,$8F,$44,$79,$14,$0E,$C2,$49,$06,$EE,$07
    fcb $D0,$F5,$48,$8F,$D1,$06,$0F,$FA,$D0,$12,$07,$ED,$48,$28,$12,$DD
    fcb $03,$0E,$54,$03,$17,$88,$78,$10,$22,$CB,$0F,$EB,$85,$12,$F1,$0F
    fcb $81,$B8,$11,$24,$E0,$6F,$0E,$F2,$7D,$C1,$0F,$F9,$D5,$75,$44,$C0
    fcb $7D,$0E,$8D,$B3,$EC,$75,$07,$F9,$7B,$88,$14,$EA,$B3,$07,$F9,$4A
    fcb $6A,$EF,$07,$AE,$50,$F4,$05,$D3,$6A,$0F,$FA,$C0,$07,$C3,$F6,$88
    fcb $12,$EC,$17,$0E,$7B,$17,$D2,$BB,$0F,$88,$90,$BB,$FD,$3B,$76,$0E
    fcb $1D,$76,$D1,$0E,$FD,$08,$B7,$B9,$CF,$0F,$F9,$86,$12,$EF,$B9,$91
    fcb $07,$F9,$77,$05,$CD,$0F,$92,$47,$12,$0E,$62,$90,$E4,$98,$E0,$12
    fcb $0F,$FA,$C1,$95,$05,$D9,$44,$95,$CF,$07,$F4,$E8,$03,$CE,$07,$FA
    fcb $E6,$28,$03,$C0,$03,$0F,$FA,$CF,$07,$6E,$F7,$11,$11,$1D,$E5,$75
    fcb $05,$C3,$0E,$4A,$76,$11,$C2,$21,$0F,$F9,$74,$07,$C0,$11,$17,$F9
    fcb $C2,$B7,$09,$0F,$3D,$B7,$D0,$0F,$87,$8A,$BB,$F9,$A8,$09,$07,$F9
    fcb $C4,$07,$0F,$FA,$B6,$14,$CC,$07,$09,$17,$F9,$CF,$92,$07,$F9,$C7
    fcb $92,$C1,$98,$51,$07,$F9,$C8,$11,$C0,$1F,$F9,$B6,$0E,$CB,$B6,$10
    fcb $EC,$2F,$CE,$53,$07,$F7,$F7,$2F,$CB,$20,$47,$C1,$53,$CB,$30,$07
    fcb $F5,$FF,$C4,$20,$47,$55,$CD,$30,$34,$0F,$F6,$C5,$44,$84,$CE,$2D
    fcb $1F,$F8,$57,$CD,$2D,$36,$0F,$F6,$10,$C6,$48,$CE,$31,$1F,$F8,$49
    fcb $CD,$31,$82,$33,$0F,$F6,$C7,$49,$55,$CD,$33,$17,$D2,$10,$C8,$4A
    fcb $CE,$32,$1F,$F8,$59,$CD,$32,$42,$38,$0F,$F6,$C9,$45,$CE,$2E,$1F
    fcb $F8,$56,$08,$CD,$2E,$35,$0F,$F6,$CA,$43,$CE,$2C,$21,$1F,$F8,$58
    fcb $CD,$2C,$37,$0F,$F6,$CB,$58,$00,$CE,$37,$DA,$0A,$02,$CD,$08,$14
    fcb $04,$CD,$07,$0E,$2A,$FF,$F7,$A0,$01,$CD,$20,$BA,$A5,$CD,$3A,$A7
    fcb $0F,$F3,$F6,$0A,$00,$17,$C0,$02,$CB,$08,$12,$18,$14,$10,$CB,$07
    fcb $11,$15,$17,$E0,$F6,$A0,$B1,$00,$A2,$01,$CB,$BA,$B6,$41,$A5,$CB
    fcb $08,$3A,$10,$3D,$17,$DA,$F5,$0A,$17,$03,$00,$04,$C0,$02,$C9,$08
    fcb $12,$C0,$09,$80,$18,$14,$C9,$07,$11,$05,$16,$1F,$D4,$00,$F5,$A0
    fcb $B1,$C0,$B2,$A2,$01,$C9,$00,$BA,$B6,$10,$B0,$41,$A5,$C9,$3A,$A8
    fcb $10,$C0,$08,$1F,$CE,$F4,$07,$CE,$C1,$07,$CD,$52,$C7,$07,$CD,$05
    fcb $10,$07,$CB,$C7,$07,$CB,$C0,$42,$10,$27,$C9,$F4,$A0,$B1,$C2,$07
    fcb $C9,$C7,$29,$07,$C9,$B6,$3A,$07,$C7,$C7,$07,$C7,$B5,$3A,$2F,$0F
    fcb $C5,$1C,$13,$87,$FF,$07,$CA,$F3,$0F,$AC,$01,$C0,$A5,$07,$AA,$C5
    fcb $0F,$AA,$12,$16,$0F,$A8,$C5,$0F,$A8,$54,$03,$13,$2F,$A6,$F3,$07
    fcb $A6,$5D,$0F,$6D,$C5,$29,$0F,$A4,$B5,$B7,$0F,$A2,$C5,$0F,$A2,$B4
    fcb $6C,$4A,$3A,$27,$65,$F2,$07,$B9,$C2,$03,$17,$B8,$C3,$95,$17,$B8
    fcb $06,$1F,$B6,$C3,$17,$B6,$12,$06,$27,$B4,$20,$D2,$28,$C7,$0F,$C5
    fcb $2F,$FC,$22,$C7,$02,$0C,$17,$FC,$21,$C7,$0B,$C5,$00,$C7,$08,$00
    fcb $C4,$2B,$07,$FB,$1F,$C3,$28,$C9,$00,$0F,$C3,$21,$C9,$0B,$C2,$2A
    fcb $00,$00,$C9,$00,$1E,$C1,$19,$CB,$0D,$C1,$88,$28,$CB,$0F,$37,$FC
    fcb $22,$CB,$0C,$3F,$FC,$03,$07,$8C,$0F,$FF,$01,$04,$04,$02,$02,$0C
    fcb $20,$C1,$00,$08,$12,$12,$37,$88,$00,$C1,$9A,$00,$07,$86,$05,$2F
    fcb $86,$07,$F1,$CB,$00,$07,$81,$2F,$07,$9E,$0F,$95,$47,$91,$1F,$FA
    fcb $2A,$07,$FA,$1E,$C3,$22,$28,$07,$FA,$0F,$C3,$22,$07,$FA,$0C,$C3
    fcb $6B,$07,$82,$27,$7D,$21,$07,$FA,$0B,$0F,$C0,$4F,$FC,$C0,$AA,$26
    fcb $07,$FB,$1C,$67,$FB,$20,$07,$FB,$0E,$3F,$FB,$78,$FF,$01,$D1,$1F
    fcb $AE,$4F,$FA,$1F,$A2,$1F,$FA,$21,$15,$07,$FA,$0B,$17,$96,$2B,$07
    fcb $FB,$1F,$C1,$28,$A5,$07,$FA,$0F,$1F,$90,$C0,$25,$07,$BE,$1B,$67
    fcb $AF,$FD,$BF,$FB,$CD,$27,$FD,$07,$8D,$07,$C2,$0F,$AD,$47,$A9,$1F
    fcb $FA,$6B,$1F,$33,$1F,$9D,$22,$07,$FA,$0C,$17,$39,$47,$99,$CD,$FB
    fcb $97,$FD,$07,$AD,$D0,$1F,$CB,$4F,$FA,$1F,$BF,$1F,$FA,$36,$E0,$BE
    fcb $C0,$6E,$FB,$17,$C3,$9E,$CB,$6F,$21,$27,$95,$CF,$FF,$18,$01,$0F
    fcb $D9,$FA,$14,$1A,$42,$CF,$20,$C3,$00,$96,$6B,$9E,$9E,$9E,$10,$C3
    fcb $0E,$80,$20,$C3,$05,$05,$9E,$11,$9D,$17,$F6,$40,$61,$61,$7A,$7A
    fcb $7A,$78,$07,$F6,$C2,$04,$B0,$5E,$15,$1C,$C3,$0E,$FD,$FF,$C2,$04
    fcb $FE,$0C,$06,$02,$FA,$04,$10,$4C,$FD,$E8,$FF,$FD,$43,$07,$F3,$C3
    fcb $6F,$EF,$1F,$F3,$F7,$FA,$00,$06,$12,$4A,$D3,$47,$44,$48,$4B,$18
    fcb $4A,$45,$43,$1F,$F2,$6F,$DA,$1C,$40,$FF,$10,$01,$FC,$C0,$D0,$37
    fcb $9D,$5A,$FE,$0F,$30,$9C,$70,$CD,$93,$FF,$FD,$D7,$FD,$FE,$10,$80
    fcb $9C,$FF,$01,$00,$94,$FE,$0E,$FF,$B4,$23,$FF,$B4,$17,$B4,$5A,$FF
    fcb $FF,$0C,$00,$C0,$00,$84,$94,$FF,$07,$FB,$5A,$FF,$01,$C1,$0F,$F6
    fcb $AA,$C1,$0F,$F6,$C2,$0F,$F6,$C2,$0F,$F6,$C3,$0F,$F6,$AA,$C3,$0F
    fcb $F6,$C4,$0F,$F6,$C4,$0F,$F6,$C5,$0F,$F6,$AA,$C5,$0F,$F6,$C6,$0F
    fcb $F6,$C6,$0F,$F6,$C7,$0F,$F6,$AA,$C7,$0F,$F6,$C8,$0F,$F6,$C8,$0F
    fcb $F6,$C9,$0F,$F6,$AA,$C9,$0F,$F6,$CA,$0F,$F6,$CA,$0F,$F6,$CB,$0F
    fcb $F6,$AA,$CB,$0F,$F6,$CC,$0F,$F6,$CC,$0F,$F6,$CD,$0F,$F6,$62,$CD
    fcb $0F,$F6,$CE,$00,$CE,$1F,$FA,$17,$F8,$DE,$A5,$27,$F8,$EE,$27,$F8
    fcb $FD,$3F,$2F,$F7,$4F,$2F,$F7,$AA,$5F,$2F,$F7,$6F,$2F,$F7,$7F,$2F
    fcb $F7,$8F,$2F,$F7,$AA,$9F,$2F,$F7,$AF,$2F,$F7,$BF,$2F,$F7,$CF,$2F
    fcb $F7,$6A,$DF,$2F,$F7,$EF,$2F,$F7,$FF,$37,$F7,$37,$DB,$FF,$A5,$37
    fcb $DA,$FF,$3F,$D9,$FD,$40,$3F,$F5,$50,$3F,$F5,$0A,$60,$0F,$F5,$71
    fcb $17,$F5,$70,$00,$CE,$5C,$51,$17,$F7,$7F,$71,$00,$1F,$F8,$5C,$1F
    fcb $F8,$7E,$55,$27,$F0,$7E,$27,$F0,$7D,$27,$F0,$7D,$27,$F0,$7C,$55
    fcb $27,$F0,$7C,$27,$F0,$7B,$27,$F0,$7B,$27,$F0,$7A,$55,$27,$F0,$7A
    fcb $27,$F0,$79,$27,$F0,$79,$27,$F0,$78,$55,$27,$F0,$78,$27,$F0,$77
    fcb $27,$F0,$77,$27,$F0,$76,$55,$27,$F0,$76,$27,$F0,$75,$27,$F0,$75
    fcb $27,$F0,$74,$55,$27,$F0,$74,$27,$F0,$73,$27,$F0,$73,$27,$F0,$72
    fcb $55,$27,$F0,$72,$27,$F0,$71,$27,$F0,$71,$27,$F0,$61,$B4,$5C,$CE
    fcb $1F,$F7,$51,$07,$F7,$27,$F5,$41,$37,$F5,$AA,$F0,$37,$F6,$E0,$37
    fcb $F6,$D0,$37,$F6,$C0,$2F,$F6,$AF,$37,$D9,$37,$DA,$37,$DB,$37,$DC
    fcb $B0,$2F,$F7,$A0,$2F,$F7,$AA,$90,$2F,$F7,$80,$2F,$F7,$70,$2F,$F7
    fcb $60,$2F,$F7,$AA,$50,$2F,$F7,$40,$27,$F7,$EF,$27,$F8,$DF,$27,$F8
    fcb $56,$CF,$2F,$F8,$2F,$FA,$05,$17,$FE,$61,$07,$DE,$05,$04,$39,$CD
    fcb $1F,$FD,$61,$78,$FF,$01,$E0,$80,$7F,$CE,$BC,$CE,$39,$CE,$7D,$0F
    fcb $F6,$00,$14,$CD,$BC,$CF,$02,$CD,$7D,$72,$10,$FF,$01,$E1,$3A,$07
    fcb $D4,$92,$CE,$74,$43,$0F,$F6,$17,$D5,$92,$39,$CD,$74,$07,$D2,$E2
    fcb $18,$AA,$CE,$A1,$07,$D2,$17,$F6,$6A,$CD,$A1,$00,$79,$CE,$10,$CE
    fcb $69,$FF,$01,$E3,$00,$6A,$05,$CD,$79,$05,$CD,$10,$05,$14,$CD,$69
    fcb $07,$A0,$E4,$57,$A0,$E5,$A1,$CE,$18,$18,$CE,$3B,$07,$A0,$07,$F6
    fcb $02,$CD,$18,$20,$72,$CD,$3B,$14,$CD,$07,$F3,$E6,$92,$50,$CE,$9B
    fcb $CE,$3A,$0F,$71,$E6,$07,$A5,$9B,$C8,$39,$CD,$3A,$1F,$D1,$E7,$39
    fcb $07,$A1,$17,$71,$98,$E8,$14,$CE,$07,$FE,$17,$72,$E8,$3A,$07,$D5
    fcb $1E,$99,$07,$72,$07,$F6,$17,$D6,$07,$F4,$78,$FF,$FF,$55,$04,$00
    fcb $E9,$0F,$42,$3F,$0F,$D1,$E9,$0F,$42,$02,$A4,$CD,$3F,$1F,$CE,$EA
    fcb $3A,$07,$42,$3A,$07,$CE,$CB,$07,$F6,$17,$43,$3A,$1F,$40,$EB,$7F
    fcb $27,$A1,$07,$F6,$54,$14,$DE,$1F,$14,$EC,$37,$14,$EC,$57,$14,$ED
    fcb $DF,$1E,$E6,$17,$F6,$07,$A4,$0F,$71,$07,$D2,$EE,$0F,$69,$07,$F6
    fcb $0C,$E4,$10,$07,$04,$17,$02,$FD,$85,$40,$CE,$05,$0F,$FE,$6F,$17
    fcb $F5,$73,$CD,$40,$10,$CD,$10,$40,$6A,$CD,$6F,$07,$D4,$FD,$86,$73
    fcb $10,$CE,$3C,$CE,$6E,$0F,$C9,$FD,$87,$10,$A0,$CD,$3C,$10,$CD,$6E
    fcb $1F,$CE,$87,$37,$CE,$19,$07,$F5,$78,$CD,$17,$F4,$07,$98,$FD,$88
    fcb $AB,$14,$CE,$07,$07,$FE,$7B,$17,$F5,$10,$CD,$07,$51,$07,$FD,$5D
    fcb $CD,$7B,$0F,$CE,$89,$0F,$DC,$5D,$85,$17,$CE,$89,$0F,$CE,$5E,$CE
    fcb $39,$CD,$17,$CD,$C0,$8A,$AB,$CE,$04,$CE,$3E,$17,$CD,$2F,$F5,$20
    fcb $FD,$85,$FE,$40,$9C,$07,$F0,$ED,$05,$00,$AE,$14,$CD,$3C,$CE,$3C
    fcb $FC,$D4,$80,$CD,$8A,$86,$CE,$66,$CE,$80,$27,$E9,$00,$98,$AD,$CD
    fcb $05,$14,$CD,$05,$FC,$00,$D3,$88,$CC,$61,$8D,$87,$CD,$FC,$40,$CB
    fcb $60,$CD,$FC,$C7,$83,$07,$E6,$EC,$41,$07,$CF,$00,$CC,$3C,$00,$CD
    fcb $07,$CD,$00,$00,$CC,$8A,$86,$00,$CC,$FC,$C5,$66,$20,$00,$CC,$64
    fcb $FC,$C4,$0D,$96,$EC,$98,$30,$AD,$00,$CC,$05,$07,$DF,$0F,$C6,$00
    fcb $CB,$21,$07,$C5,$00,$CC,$BE,$00,$07,$DC,$CD,$00,$05,$0F,$E1,$EB
    fcb $6F,$C3,$CD,$FC,$C9,$00,$CC,$18,$BD,$FC,$C2,$17,$E3,$87,$C4,$BF
    fcb $00,$CD,$0A,$84,$0F,$8A,$EA,$77,$C7,$66,$00,$CD,$80,$5D,$0F,$CA
    fcb $EA,$87,$CA,$27,$52,$0F,$E1,$E9,$D7,$51,$E9,$55,$DF,$51,$E8,$CF
    fcb $51,$E8,$C7,$51,$E7,$B7,$51,$E7,$55,$DF,$51,$E6,$D7,$51,$E6,$DF
    fcb $51,$E5,$CF,$51,$E5,$55,$C7,$51,$E4,$B7,$51,$E4,$DF,$51,$E3,$D7
    fcb $51,$E3,$D5,$DF,$51,$E2,$CF,$51,$E2,$C7,$51,$E1,$A7,$51,$04,$13
    fcb $D7,$87,$FF,$07,$D0,$DF,$3B,$E0,$D7,$3B,$E0,$DF,$3B,$27,$E1,$01
    fcb $04,$D6,$D0,$89,$CC,$61,$77,$8C,$CD,$80,$BD,$68,$CD,$FC,$C8,$FC
    fcb $CA,$07,$E5,$00,$FF,$C1,$14,$FC,$D1,$CD,$72,$8E,$00,$5B,$CC,$00
    fcb $FC,$C6,$5F,$CC,$00,$04,$85,$82,$27,$EB,$CF,$89,$CC,$72,$65,$A0
    fcb $8C,$CC,$00,$00,$67,$07,$FC,$81,$0F,$EB,$14,$C2,$00,$07,$D6,$00
    fcb $17,$D6,$CC,$CD,$00,$18,$FC,$C3,$60,$27,$EB,$07,$D6,$00,$65,$8C
    fcb $55,$07,$EE,$C1,$07,$AB,$84,$0F,$EB,$C3,$3F,$D6,$C6,$7D,$07,$E8
    fcb $CE,$27,$EC,$1F,$D7,$07,$83,$07,$E8,$27,$82,$C4,$5B,$47,$D6,$37
    fcb $82,$C4,$2F,$D5,$4F,$82,$C5,$8F,$82,$C5,$55,$8F,$82,$C6,$87,$82
    fcb $C6,$97,$82,$C7,$8F,$82,$C7,$55,$8F,$82,$C8,$8F,$82,$C8,$8F,$82
    fcb $C9,$87,$82,$C9,$55,$97,$82,$CA,$8F,$82,$CA,$8F,$82,$CB,$8F,$82
    fcb $CB,$55,$8F,$82,$CC,$87,$82,$CC,$97,$82,$CD,$8F,$82,$CD,$C1,$8F
    fcb $82,$CE,$00,$CE,$00,$00,$05,$B7,$1D,$B4,$00,$ED,$40,$AB,$CD,$40
    fcb $5E,$CD,$40,$00,$01,$FC,$D4,$CC,$6F,$8B,$86,$CE,$08,$66,$CE,$80
    fcb $07,$EA,$EC,$05,$7F,$14,$00,$CC,$05,$BC,$CD,$05,$39,$FC,$D2,$80
    fcb $88,$CB,$61,$7D,$8D,$87,$CD,$25,$43,$81,$0F,$E3,$40,$AB,$00,$CC
    fcb $40,$5E,$07,$FC,$59,$07,$CB,$00,$CB,$07,$CA,$5D,$42,$EB,$07,$C3
    fcb $00,$98,$CB,$05,$BC,$05,$5C,$0F,$C1,$00,$CA,$0F,$C0,$6D,$55,$3F
    fcb $EB,$7F,$BE,$4C,$78,$EA,$9F,$BF,$2C,$75,$EA,$B7,$87,$C2,$14,$73
    fcb $07,$E4,$E9,$9F,$C5,$44,$86,$E9,$E7,$42,$AA,$E8,$F7,$42,$E8,$CF
    fcb $42,$FF,$24,$00,$E7,$DF,$3C,$AA,$E7,$C7,$3C,$E6,$F7,$3C,$E6,$E7
    fcb $3C,$E5,$F7,$3C,$AA,$E5,$DE,$7E,$E4,$DF,$42,$E4,$C7,$42,$E3,$F7
    fcb $42,$6A,$E3,$E7,$42,$E2,$F7,$42,$E2,$DF,$42,$27,$E1,$CD,$13,$4F
    fcb $62,$15,$29,$FF,$C4,$04,$DB,$7B,$8E,$5B,$AA,$CD,$44,$88,$C4,$0C
    fcb $DD,$7B,$5C,$89,$C4,$84,$89,$AA,$C4,$94,$89,$C5,$8C,$89,$C5,$8C
    fcb $89,$C6,$8C,$0B,$AA,$C6,$8C,$0B,$C7,$87,$82,$C7,$97,$82,$C8,$8F
    fcb $82,$AA,$C8,$8F,$82,$C9,$8F,$82,$C9,$8F,$82,$CA,$87,$82,$AA,$CA
    fcb $97,$82,$CB,$8F,$82,$CB,$8F,$82,$CC,$8F,$82,$2A,$CC,$8F,$82,$CD
    fcb $87,$82,$CD,$97,$82,$CE,$00,$30,$CE,$00,$00,$CD,$07,$FB,$07,$F3
    fcb $ED,$40,$00,$AB,$CD,$40,$04,$CD,$5D,$3E,$FC,$04,$D4,$CC,$06,$11
    fcb $CD,$00,$66,$CD,$00,$05,$0E,$10,$EC,$05,$B6,$CC,$05,$BC,$02,$CC
    fcb $40,$8F,$3F,$FC,$D3,$88,$CB,$0D,$B8,$CD,$C7,$25,$77,$0F,$E2,$15
    fcb $D9,$04,$00,$CC,$0F,$C8,$85,$78,$E2,$EB,$25,$78,$02,$00,$CB,$17
    fcb $C0,$75,$77,$1C,$14,$6F,$8F,$FF,$07,$C3,$7F,$A3,$4D,$5D,$EA,$A7
    fcb $A4,$2C,$9E,$EA,$5B,$87,$C1,$2C,$9E,$E9,$A7,$C4,$44,$9D,$E9,$E7
    fcb $25,$E8,$57,$EF,$25,$07,$DD,$DF,$3F,$E7,$E7,$3F,$E7,$C7,$3F,$E6
    fcb $55,$FF,$3F,$E6,$E7,$3F,$E5,$FF,$3F,$E5,$DF,$3F,$E4,$2D,$E7,$3F
    fcb $E4,$C7,$3F,$4F,$E4,$D1,$07,$E4,$7B,$8E,$60,$5B,$CD,$FC,$CC,$CE
    fcb $2C,$2B,$0D,$51,$7B,$55,$5D,$28,$C6,$85,$28,$C6,$95,$28,$C7,$8C
    fcb $AA,$C7,$55,$8C,$AA,$C8,$8C,$AA,$C8,$8C,$AA,$C9,$87,$82,$C9,$55
    fcb $97,$82,$CA,$8F,$82,$CA,$8F,$82,$CB,$8F,$82,$CB,$55,$8F,$82,$CC
    fcb $87,$82,$CC,$97,$82,$CD,$8F,$82,$CD,$6F,$8F,$82,$24,$02,$0F,$FD
    fcb $2C,$00,$07,$07,$FD,$1C,$00,$CE,$B4,$66,$CE,$3C,$02,$39,$0F,$FC
    fcb $B4,$02,$07,$0F,$FC,$FD,$CC,$02,$39,$17,$FB,$FC,$02,$9C,$00,$57
    fcb $A1,$84,$00,$77,$A2,$BF,$5C,$00,$5F,$C1,$64,$00,$77,$C4,$74,$00
    fcb $BF,$23,$E8,$EF,$23,$AB,$2C,$00,$B7,$3F,$E7,$E7,$3F,$E7,$C7,$3F
    fcb $E6,$FF,$3F,$BA,$E6,$E7,$3F,$E6,$BF,$A1,$04,$FC,$05,$BA,$7B,$6C
    fcb $E8,$55,$84,$6B,$C8,$85,$67,$C8,$95,$67,$C9,$8D,$67,$C9,$55,$8D
    fcb $67,$CA,$8C,$E9,$CA,$8C,$E9,$CB,$87,$82,$CB,$55,$97,$82,$CC,$8F
    fcb $82,$CC,$8F,$82,$CD,$8F,$82,$CD,$2B,$8F,$82,$24,$BF,$CE,$24,$C0
    fcb $07,$5C,$C0,$CD,$00,$55,$1C,$BF,$39,$D4,$BF,$07,$E4,$BF,$39,$ED
    fcb $9C,$EB,$AB,$7F,$BD,$5C,$DB,$39,$E4,$DB,$07,$C4,$DB,$39,$FC,$DB
    fcb $D5,$DF,$3F,$E8,$EF,$3F,$FF,$C4,$00,$E8,$DF,$25,$8F,$E1,$D8,$66
    fcb $CE,$80,$15,$D3,$1D,$42,$CD,$4D,$C0,$85,$43,$AA,$CA,$85,$C1,$CA
    fcb $95,$C1,$CB,$8D,$C1,$CB,$8D,$C1,$AA,$CC,$8D,$C1,$CC,$8D,$C1,$CD
    fcb $87,$82,$CD,$97,$82,$03,$35,$97,$15,$98,$A9,$CD,$40,$6E,$CD,$40
    fcb $42,$3C,$0D,$98,$8A,$86,$CD,$00,$35,$97,$A1,$00,$02,$CC,$05,$18
    fcb $72,$CC,$05,$3B,$55,$15,$97,$7A,$65,$97,$A9,$06,$D8,$6E,$07,$FC
    fcb $3C,$9D,$16,$D4,$8A,$6D,$97,$07,$C2,$06,$5D,$18,$72,$07,$FB,$FA
    fcb $3B,$1E,$58,$7A,$75,$97,$77,$BD,$5D,$97,$9F,$BE,$3D,$97,$57,$7F
    fcb $C1,$2D,$97,$4F,$E4,$D1,$07,$E4,$6D,$16,$45,$CE,$AB,$2E,$C3,$0E
    fcb $ED,$6D,$5E,$C4,$CC,$86,$C4,$CC,$96,$C4,$7A,$CD,$8E,$46,$CD,$8E
    fcb $46,$26,$9A,$0F,$FD,$16,$98,$AB,$D5,$5C,$30,$CE,$1E,$9A,$7F,$D4
    fcb $31,$AB,$D4,$F2,$87,$E0,$EF,$2E,$FC,$07,$81,$1D,$4C,$55,$C8,$CE
    fcb $85,$4B,$35,$F3,$0F,$CA,$02,$EE,$0F,$5A,$04,$CD,$5D,$3E,$CD,$6F
    fcb $0C,$7B,$CE,$27,$46,$4F,$EC,$DF,$FE,$40,$00,$FF,$BC,$9D,$FF,$FF
    fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$C7,$FF
glifos_mono:
    fcb $0E,$80,$0E,$00,$01
    fcb $00,$FF,$00,$03,$0C,$0F,$30,$3C,$3F,$80,$C0,$C3,$CF,$F0,$F3,$FC
    fcb $00,$1F,$FF,$12,$03,$0F,$FF,$0C,$0F,$0F,$FF,$30,$30,$3C,$55,$07
    fcb $FF,$3F,$0F,$FF,$C0,$0F,$FF,$C3,$07,$FF,$CF,$A4,$CF,$F0,$0F,$FF
    fcb $F3,$FC,$0F,$FF,$FF,$1F,$FF,$77,$07,$D6,$07,$EA,$17,$F5,$00,$3F
    fcb $FF,$07,$BC,$07,$D8,$FF,$7F,$57,$FF,$37,$E3,$5F,$EE,$27,$F5,$FF
    fcb $72,$F7,$72,$07,$FF,$7F,$00,$9F,$3F,$C0,$F7,$F9,$0F,$6F,$6F,$00
    fcb $7F,$9F,$06,$0E,$0E,$60,$79,$89,$00,$89,$E6,$F0,$F6,$F6,$6C,$6F
    fcb $FF,$00,$F6,$FE,$93,$09,$09,$0F,$19,$1F,$00,$1F,$1F,$76,$76,$86
    fcb $9F,$F1,$F1,$00,$F9,$66,$96,$96,$9E,$E6,$EE,$F9,$00,$F9,$FF,$00
    fcb $06,$06,$11,$19,$61,$00,$69,$69,$99,$66,$67,$6E,$6E,$F6,$E0,$09
    fcb $91,$91,$98,$99,$FF,$72,$FF,$72,$0F,$FF,$00,$2F,$9F,$34,$CB,$F2
    fcb $F9,$BF,$0F,$00,$6F,$7F,$6F,$09,$09,$0A,$90,$2D,$00,$89,$8F,$A9
    fcb $80,$49,$49,$9C,$9F,$00,$8F,$F9,$FA,$63,$B6,$B6,$7F,$56,$00,$5F
    fcb $6F,$6F,$70,$76,$D2,$6F,$F5,$00,$F6,$F6,$99,$99,$F9,$99,$99,$99
    fcb $00,$89,$8D,$48,$B7,$72,$76,$66,$66,$00,$66,$06,$66,$66,$99,$82
    fcb $99,$9A,$C0,$88,$77,$65,$66,$7D,$66,$FF,$72,$FF,$72,$81,$4F,$72
    fcb $0F,$7F,$6F,$08,$09,$09,$0F,$72,$44,$99,$E0,$0F,$72,$EF,$F9,$F9
    fcb $07,$72,$1F,$04,$66,$6F,$1F,$72,$F6,$F6,$F7,$98,$F9,$81,$0F,$72
    fcb $E9,$ED,$4E,$B1,$12,$16,$0F,$72,$00,$06,$67,$89,$62,$99,$99,$E6
    fcb $19,$30,$66,$66,$9D,$76,$5F,$72,$07,$F5,$3F,$F0,$40,$FC,$FF,$00
    fcb $33,$C3,$F3,$06,$32,$03,$40,$C3,$CF,$FF,$00,$F0,$00,$0F,$EF,$0F
    fcb $80,$33,$3C,$FF,$00,$C3,$CC,$F0,$07,$D1,$80,$0F,$FF,$0F,$FF,$00
    fcb $30,$3C,$07,$79,$D0,$00,$0C,$3C,$CC,$0F,$EF,$C0,$07,$C5,$27,$72
    fcb $01,$06,$56,$6F,$08,$0E,$09,$F0,$2B,$89,$00,$89,$99,$80,$49,$4F
    fcb $FC,$FF,$8F,$00,$FF,$F9,$03,$B0,$B6,$7F,$66,$6F,$01,$0E,$56,$D4
    fcb $0F,$F6,$F1,$F7,$9B,$9F,$00,$9F,$9E,$EF,$EE,$89,$8B,$48,$B7,$00
    fcb $74,$76,$11,$10,$61,$60,$60,$64,$00,$BF,$12,$9E,$F9,$81,$7E,$06
    fcb $61,$5C,$ED,$40,$FF,$72,$FF,$72,$37,$72,$F6,$17,$72,$09,$40,$08
    fcb $0A,$90,$2B,$86,$89,$66,$56,$5F,$80,$7F,$76,$79,$D4,$6F,$F5,$F7
    fcb $06,$56,$10,$99,$9A,$A9,$8A,$1F,$72,$75,$56,$65,$01,$06,$E1,$99
    fcb $92,$9A,$9A,$89,$76,$65,$1C,$65,$6D,$66,$56,$FF,$72,$AF,$72,$7F
    fcb $6F,$34,$04,$CB,$F7,$0F,$72,$0F,$9F,$06,$08,$0E,$80,$90,$79,$F6
    fcb $F9,$E6,$F0,$46,$07,$72,$40,$FF,$F9,$FE,$63,$B6,$B9,$05,$3A,$6F
    fcb $00,$7F,$06,$09,$86,$6F,$F1,$F7,$F9,$00,$66,$99,$99,$69,$99,$89
    fcb $F6,$F9,$80,$4F,$B0,$06,$09,$76,$66,$96,$07,$73,$00,$69,$67,$69
    fcb $9E,$F6,$09,$61,$96,$FC,$98,$96,$FF,$72,$FF,$72,$0F,$72,$FC,$1E
    fcb $F4,$1E,$07,$FF
dados_mono:
    fcb $00,$01,$DF,$0D,$0F,$06,$1C,$34,$0D,$20,$0E,$3E,$04,$06,$0F,$0F
    fcb $FE,$07,$0D,$00,$1B,$0D,$0E,$1E,$0D,$1A,$24,$04,$00,$06,$1B,$3E
    fcb $04,$0D,$1B,$07,$0D,$00,$04,$3E,$04,$0A,$0D,$03,$06,$04,$08,$29
    fcb $0B,$06,$07,$F5,$07,$40,$14,$25,$30,$1F,$35,$40,$14,$07,$F9,$0F
    fcb $FE,$1F,$2A,$00,$E4,$08,$27,$08,$18,$08,$18,$C9,$00,$08,$09,$08
    fcb $0C,$08,$42,$C9,$08,$00,$32,$08,$0C,$45,$02,$C9,$2F,$2A,$80,$2F
    fcb $19,$2F,$19,$E4,$2D,$16,$0F,$E4,$11,$07,$FE,$0C,$08,$1D,$0F,$F8
    fcb $0D,$07,$08,$28,$43,$08,$42,$07,$F2,$0C,$0F,$D8,$08,$42,$51,$07
    fcb $F0,$47,$45,$02,$17,$F0,$09,$0F,$C8,$40,$8B,$17,$C9,$17,$FE,$33
    fcb $0F,$FA,$D2,$4E,$FF,$FF,$5E,$0F,$FF,$5E,$FF,$5E,$FF,$5E,$AF,$5E
    fcb $65,$FF,$01,$FD,$90,$FF,$F3,$65,$4E,$0F,$F9,$F4,$64,$1F,$FA,$52
    fcb $51,$0F,$F9,$F5,$6B,$1F,$FA,$66,$0F,$F9,$F6,$A6,$7C,$1F,$FA,$17
    fcb $D9,$F7,$7B,$1F,$FA,$6F,$0F,$F9,$64,$F8,$6F,$17,$DF,$F9,$89,$1F
    fcb $FA,$17,$F3,$FD,$94,$3B,$7C,$27,$F9,$50,$17,$F8,$3C,$82,$27,$F9
    fcb $52,$68,$17,$F8,$3D,$67,$27,$F9,$C6,$1F,$D2,$45,$A4,$66,$6A,$17
    fcb $F8,$46,$7E,$27,$F9,$52,$17,$F8,$94,$47,$83,$27,$F9,$69,$17,$F8
    fcb $48,$7F,$27,$F9,$32,$4F,$17,$F8,$49,$81,$27,$F9,$1F,$AC,$4A,$67
    fcb $25,$27,$F9,$70,$17,$F8,$4B,$70,$1F,$BC,$4C,$8B,$11,$27,$F9,$C5
    fcb $11,$14,$37,$FF,$13,$C3,$07,$A0,$C9,$0D,$C3,$26,$41,$37,$FF,$3C
    fcb $17,$DB,$22,$53,$57,$DD,$4A,$C9,$5E,$7F,$DD,$63,$4A,$10,$5F,$C7
    fcb $4D,$5E,$17,$F5,$64,$87,$C7,$22,$58,$27,$F7,$60,$C5,$4C,$1F,$F5
    fcb $65,$78,$44,$C5,$85,$27,$F7,$04,$C3,$0B,$1F,$F5,$66,$88,$53,$C3
    fcb $56,$27,$F7,$49,$C1,$62,$1F,$F5,$90,$67,$75,$C1,$55,$27,$F7,$48
    fcb $61,$1F,$F6,$80,$68,$57,$84,$FF,$01,$FE,$10,$0F,$F5,$82,$58,$17
    fcb $F5,$20,$01,$FF,$01,$CF,$07,$EF,$00,$02,$46,$09,$39,$21,$02,$47
    fcb $17,$68,$0B,$09,$46,$0F,$FE,$08,$05,$AF,$6F,$ED,$02,$00,$3A,$02
    fcb $47,$37,$02,$3B,$31,$0B,$40,$09,$3A,$17,$0B,$02,$3A,$07,$DD,$EF
    fcb $01,$6F,$ED,$02,$0B,$17,$0B,$05,$02,$0C,$60,$09,$0B,$2C,$04,$09
    fcb $07,$F5,$07,$DD,$FD,$02,$40,$6F,$EC,$15,$41,$30,$36,$20,$15,$A6
    fcb $41,$07,$F9,$0F,$FE,$36,$2B,$07,$DC,$50,$6F,$EC,$0B,$07,$6F,$07
    fcb $E9,$60,$17,$62,$FD,$70,$FE,$15,$00,$01,$07,$2E,$07,$3D,$07,$3D
    fcb $01,$3B,$0F,$FF,$07,$EE,$80,$17,$F7,$47,$EC,$1F,$F0,$06,$07,$68
    fcb $03,$07,$13,$2F,$DC,$90,$6F,$EC,$1F,$F0,$23,$D0,$07,$03,$10,$0D
    fcb $2F,$DC,$A0,$6F,$EC,$17,$FF,$40,$26,$2B,$26,$3C,$26,$3C,$1F,$DC
    fcb $FF,$E2,$00,$17,$FF,$01,$FD,$B0,$47,$E5,$07,$70,$07,$C3,$CA,$C0
    fcb $1F,$62,$D0,$07,$54,$28,$3F,$07,$76,$07,$FE,$2D,$07,$94,$38,$0F
    fcb $F8,$07,$E9,$E0,$6F,$EC,$02,$08,$D0,$07,$12,$07,$13,$07,$F2,$03
    fcb $07,$90,$07,$6C,$8D,$07,$DC,$F0,$6F,$EC,$07,$F0,$0E,$10,$0D,$17
    fcb $F0,$D6,$06,$0F,$6C,$0E,$4D,$C0,$6F,$EB,$15,$17,$7C,$17,$FE,$36
    fcb $22,$0F,$FA,$0F,$DB,$D0,$6F,$EB,$1E,$BF,$FF,$E0,$00,$FE,$13,$01
    fcb $5C,$5D,$59,$79,$7A,$20,$55,$88,$79,$73,$5A,$1F,$0B,$FF,$F0,$07
    fcb $07,$F8,$57,$EB,$0F,$FF,$5B,$77,$72,$76,$74,$D8,$5A,$54,$86,$1E
    fcb $E6,$05,$E1,$41,$67,$EA,$07,$FF,$6A,$44,$3D,$58,$42,$27,$DA,$51
    fcb $67,$EA,$07,$FF,$4B,$00,$8A,$7D,$71,$80,$6D,$8D,$6F,$6E,$68,$8C
    fcb $6C,$63,$27,$DA,$61,$67,$EA,$07,$FF,$2F,$6D,$3C,$FB,$19,$07,$DA
    fcb $05,$6C,$00,$1F,$D7,$77,$E7,$20,$02,$00,$15,$5E,$00,$0D,$0F,$06
    fcb $1C,$34,$40,$0D,$0E,$3E,$04,$06,$0F,$0F,$FE,$07,$03,$05,$5E,$6F
    fcb $ED,$0D,$1B,$0D,$0E,$1E,$0D,$00,$1A,$24,$04,$06,$1B,$3E,$04,$0D
    fcb $0A,$1B,$07,$DD,$EF,$6F,$ED,$0D,$04,$3E,$04,$00,$0A,$0D,$03,$06
    fcb $04,$29,$0B,$06,$0D,$07,$F5,$07,$0D,$5E,$6F,$EC,$40,$14,$25,$1F
    fcb $98,$35,$40,$14,$07,$F9,$0F,$FE,$1F,$2A,$0D,$5E,$17,$6F,$EC,$07
    fcb $6F,$1D,$5E,$00,$1D,$5E,$00,$08,$27,$F0,$08,$18,$08,$18,$15,$D2
    fcb $0D,$5E,$17,$F7,$47,$EC,$41,$1F,$F0,$09,$08,$0C,$08,$42,$2F,$DC
    fcb $90,$83,$6F,$EC,$1F,$F0,$32,$08,$0C,$45,$02,$2F,$DC,$06,$A0,$6F
    fcb $EC,$17,$FF,$2F,$2A,$2F,$19,$2F,$BA,$19,$2F,$DC,$B0,$47,$EC,$07
    fcb $77,$1D,$65,$00,$1D,$65,$B8,$00,$2D,$16,$07,$7D,$07,$FE,$07,$9B
    fcb $1D,$0F,$F8,$03,$0D,$65,$6F,$EC,$0D,$07,$08,$43,$08,$42,$7D,$07
    fcb $F2,$0C,$07,$97,$07,$73,$0D,$65,$6F,$EC,$07,$F0,$47,$74,$45,$02
    fcb $17,$F0,$09,$0F,$73,$15,$65,$6F,$EB,$40,$FB,$17,$7C,$17,$FE,$33
    fcb $0F,$FA,$15,$65,$6F,$EB,$1E,$C6,$0D,$65,$00,$00,$65,$64,$6B,$7C
    fcb $7B,$6F,$89,$F8,$7C,$82,$67,$17,$36,$05,$65,$07,$F8,$57,$EB,$0F
    fcb $FF,$00,$66,$7E,$83,$7F,$81,$67,$70,$8B,$AF,$27,$11,$05,$65,$67
    fcb $EA,$07,$FF,$11,$3D,$CA,$13,$27,$DA,$06,$51,$67,$EA,$07,$FF,$4A
    fcb $87,$78,$53,$75,$80,$57,$84,$55,$56,$85,$58,$5E,$27,$DA,$56,$61
    fcb $67,$EA,$07,$FF,$26,$3D,$2F,$3C,$07,$DA,$00,$FF,$FF,$FF,$FF,$FF
    fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$77,$FF
              end
    endc

; ========================================================================
; MODULO_FAIXAS
; Operações de desenho das cortinas e letreiros.
    ifdef MODULO_FAIXAS
; Operações SG12 na página oculta. U percorre o delta da abertura.
PIA_FIELD      equ $FF03
intro_fundo    equ $035E
intro_ao_vsync equ $0367
intro_fixos    equ $036D
faixa_altura   equ $036F
faixa_escrita  equ $0370

              org $7300
              setdp $03
intro_faixas:
              cmpa #$FA
              beq intro_copiar_faixa

; $FB, deslocamento em dois bytes, largura, altura, valor.
intro_preencher:
              ldd ,u++
              adda <intro_fundo
              tfr d,x
              ldd ,u++
              stb <faixa_altura
              cmpa #2
              beq intro_preencher_coluna
              ; Cada STD ,Y+ tem dois bytes. Entre no fim da sequência
              ; na posição que corresponde à largura da linha.
              nega
              ldy #intro_fim_escrita
              leay a,y
              sty <faixa_escrita
              lda ,u+
              tfr a,b
intro_preencher_linha:
              tfr x,y
              jsr [faixa_escrita]
              leax 32,x
              jsr intro_faixa_campo
              dec <faixa_altura
              bne intro_preencher_linha
              rts

intro_preencher_coluna:
              lsrb
              lsrb
              stb <faixa_altura
              lda ,u+
              tfr a,b
intro_preencher_quatro:
              std ,x
              std 32,x
              std 64,x
              std 96,x
              leax 128,x
              jsr intro_faixa_campo
              dec <faixa_altura
              bne intro_preencher_quatro
              rts

              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
              std ,y++
intro_fim_escrita:
              rts

; $FA, linha de destino, linha de origem, altura. Copie para cima
; deixando intactas as colunas 0 e 31 da moldura.
intro_copiar_faixa:
              clr <intro_fixos      ; o scroll sucede à última cena de cortinas
              lda ,u+
              ldb #32
              mul
              adda <intro_fundo
              tfr d,x
              leax 1,x
              lda ,u+
              ldb #32
              mul
              adda <intro_fundo
              tfr d,y
              leay 1,y
              lda ,u+
              sta <faixa_altura
intro_copiar_linha:
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              ldd ,y++
              std ,x++
              leax 2,x
              leay 2,y
              bsr intro_faixa_campo
              dec <faixa_altura
              bne intro_copiar_linha
              rts
intro_faixa_campo:
              tst PIA_FIELD
              bmi intro_faixa_vsync
              rts
intro_faixa_vsync:
              pshs a,b,x,y,u
              jsr [intro_ao_vsync]
              puls a,b,x,y,u,pc
              end
    endc

; ========================================================================
; MODULO_JOGO
; Motor SG24 e registros das 314 salas.
    ifdef MODULO_JOGO
; SPDX-FileCopyrightText: Murilo Saraiva de Queiroz
; SPDX-License-Identifier: GPL-3.0-only
; Jogo original de Tadeu Curinga da Silva. Créditos e escopo em LICENCA.md.
; Visualizador SG24 com os registros de tabela_salas.asm.
; Topos fixos e quadros de criaturas compilados. Entrada em $4000.
; Monte com lwasm --6809 --format=raw --output=visualizador.bin visualizador_salas_custom_animadas.asm


; --- VRAM SG24, barramento de vídeo e formato da sala ---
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

; --- Importações por vetor de RAM alta ---
; Os endereços abaixo correspondem aos JMPs exportados por MODULO_AUDIO.
KID_VIDEO_PRETO equ $804E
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
KID_ANIMAIS_DESENHAR equ $8090
KID_ARANHA_DESENHAR_FIO equ $8093
; Identifica a aranha para os visualizadores que chamam o pintor genérico.
linhas_aranha equ KID_ANIMAIS_DESENHAR
linhas_jacares_lago_sg24 equ KID_ANIMAIS_DESENHAR

; --- Estado compartilhado em página direta ---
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


; --- Vetores públicos do motor ---
; As rotinas de RAM alta usam estes JMPs para entrar no jogo, ler teclado
; e joystick e reutilizar o desenho de tesouros e a restauração de fundo.
              org $4000
              jmp inicio
              ; O menu na RAM alta usa o mesmo desenhista de tesouros.
              jmp kid_pintar_tesouro
              jmp kid_joystick_botao
              jmp ler_teclado
              jmp kid_teclado_menu
              jmp kid_teclado_menu_musica ; $400F: instruções, com IRQ de áudio
              jmp kid_restaurar_4x32 ; $4012: restauração compartilhada com os inimigos

; teclado.asm
; Entrada de jogo para o teclado do CoCo 1/2.
; Chame uma vez por quadro com X apontando para um byte de estado
; (zerado no início) e B com a coluna a restaurar, normalmente $7F.
; Retorna A = teclas mantidas, B = teclas recém pressionadas.
; Usa a PIA do teclado inicializada pelo Color BASIC.


; --- Entrada de teclado e joystick ---
; ler_controles recebe X = byte anterior e B = seleção a restaurar na PIA.
; Retorna A = comandos mantidos e B = bordas de pressão. Restaura CC.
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
              jsr KID_TECLADO_JOGO
              bita #TECLA_SHIFT
              beq controles_sem_shift
              eora #TECLA_SHIFT+TECLA_ESPACO
              ora #TECLA_ESPACO
controles_sem_shift:
              jsr kid_joystick_botao
              tst <kid_joystick
              beq guardar_controles
              jsr KID_JOYSTICK_EIXOS
guardar_controles:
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



; --- Inicialização da partida e entrada nas instruções ---
inicio:
              orcc #$50
              lds #$3E00           ; preserve a página preta acima da pilha
              clr kid_entrada_teste
              clr kid_enter_estado
              jsr KID_VIDEO_PRETO
              clr estado_teclas
              ldd #1
              std sala
              clr pagina_visivel
              clr fase_sala
              clr fase_caveira
              clr fase_elevador
              jsr expandir_ondas
              jsr kid_nova_partida
              clr kid_campos
              clr kid_mensagem
              ldd #quantidade_salas+1
              std limite_salas
              ldx #PAGINA_A
              ldu #FIM_A
              jsr limpar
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


; --- Laço de quadro ---
; Pinta a página oculta, sincroniza e troca a base do SAM. Depois de FS,
; a página que saiu de exibição pode ser usada no próximo quadro.
; A entrada e a simulação avançam separadamente da troca de página.
atualizar:
              ldx #PAGINA_B
              ldu #FIM_B
              tst pagina_visivel
              beq preparar_pagina
              ldx #PAGINA_A
              ldu #FIM_A
preparar_pagina:
              jsr kid_renderizar_quadro
              jsr kid_sincronizar
              tst pagina_visivel
              bne exibir_a
              sta $FFCF
              inc pagina_visivel
              bra aguardar_pagina
exibir_a:
              sta $FFCE
              clr pagina_visivel
aguardar_pagina:
              ; O SAM so recarrega o endereco no proximo FS. A pagina
              ; anterior so fica livre para desenho depois dessa borda.
              jsr esperar_campo
              clr kid_campos
entradas:
              jsr KID_FPS_QUADRO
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
kid_fim_passo_visual:
              clr kid_subquadro
              jsr kid_avancar_piso
              tst kid_saida
              beq kid_trocar_sala_agora
              lda #2
              sta kid_subquadro
              inc fase_sala
              jmp atualizar
kid_trocar_sala_agora:
              jsr kid_trocar_sala
              inc fase_sala
kid_meio_passo_armar:
              ; Keep the original logical phase increment; only the
              ; interpolated SG24 presentation is omitted.
              clr kid_meio
              jmp atualizar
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


; --- Primitivas de limpeza, desenho de sala e vídeo ---
sincronizar:
              lda TECLADO_COLUNAS
esperar_campo equ KID_FPS_ESPERAR
              jmp KID_FPS_ESPERAR

limpar:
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


; renderizar_sala_sg24.asm
; X = destino, A = cor SG24, B = largura em bytes, Y = altura em linhas.
retangulo:
              cmpb #32
              bne retangulo_estreito
              jmp kid_retangulo_largo
retangulo_estreito:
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
              jsr kid_preparar_cenario
              bsr ceu
renderizar_sala_elementos:
              bsr lago
              jsr kid_contar_campo   ; atende o audio antes dos demais objetos
              jsr piso
              jsr paredes
              jsr corda
              jsr obstaculos
              jsr abrir_vao_elevador
              jsr jacares_do_lago
              jsr aranhas
              jmp caveira_grande

  ceu:
      clrb
      bra ceu_preparar
  ceu_atualizar:
      ldb #1
  ceu_preparar:
      ldu registro
      ldx pagina_oculta
      ldy #desenhar_topo_sg24
      jmp KID_CENARIO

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
              bita #$20
              bne altura_lago_pronta
              ldb 7,u
              bitb #3
              beq altura_lago_pronta
              ldy #24              ; recompõe a água até a base dos jacarés
altura_lago_pronta:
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
              lsra                 ; muda a onda a cada dois passos logicos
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
              leay ,y
              beq onda_fim
              lda cor_onda
              ora #$0F
              ldb #32
              jmp retangulo
onda_fim:
              rts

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
              jsr kid_fase_jacare
              bita #4
              beq jacare_fecha
              ldu #jacare_lago_aberto
              bra jacare_pose_pronta
jacare_fecha:
              ldu #jacare_lago_fechado
jacare_pose_pronta:
              jsr KID_ANIMAIS_DESENHAR
              jsr kid_contar_campo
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
              lda fase_sala
              jsr KID_GIRAR_PISO
              stx kid_mascara_piso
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
              pshs a
              lda cor_piso
              jsr KID_PISO_COLUNA
              puls a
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
              ldb kid_fase_piso
              ldx #kid_larguras_piso
              ldb b,x
              stb kid_metade_piso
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
              clr corda_espelho
              jsr KID_FORMA_CORDA
              bra corda_preparar_desenho
              ldu a,y
corda_preparar_desenho:
              ldx pagina_oculta
              ldd #$F5FA
              jsr kid_guardar_ancora_corda
              std 15,x             ; ponto fixo no centro exato
              leax 32,x
corda_segmento:
              ldb ,u+
              cmpb #$FF
              bne corda_segmento_presente
              jmp kid_fim_corda
corda_segmento_presente:
              tst corda_espelho
              beq corda_coluna
              negb
              addb #63
corda_coluna:
              lsrb
              stb kid_corda_x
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
              jsr kid_pintar_segmento_corda
              tfr x,d
              andb #$E0           ; volta a coluna zero da proxima linha
              tfr d,x
              bra corda_segmento
sem_corda:
              rts

; Arcos originais amostrados em linhas SG24 de 4 x 1. Cada grupo
; guarda a meia coluna absoluta e a quantidade de linhas iguais.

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
elevador_sentido:
              puls b
              bitb #$10
              beq elevador_posicao
              nega
              adda #18
elevador_posicao:
              tfr a,b
              lslb
              lslb
              addb #104
              stb kid_elevador_y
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

sem_tesouro:
              rts

; U = pares (repeticoes, indice), seguidos de 0.
; Y = dicionario de linhas SG24. B = largura. X = destino.

obstaculos:
              ldu registro
              lda 7,u
              bita #$80
              beq obstaculo_painel
              ldx pagina_oculta
              leax 3333,x          ; linha 104, coluna 5
              jsr kid_fase_piscante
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
              stb kid_num_aranhas
              ldx #kid_aranha_posicoes
              stx kid_aranha_cursor
proxima_aranha:
              ldx pagina_oculta
              ldb ,y+
              abx
              pshs y
              tst kid_apagando_aranha
              bne kid_apagar_aranha
              ldb kid_subquadro
              tst kid_morte
              beq aranha_passo
              clrb
aranha_passo:
              jsr KID_ARANHA_PASSO
              lsl aranhas_alturas
              bcc aranha_fio_pronto
              adda #72
aranha_fio_pronto:
              jsr kid_registrar_aranha
              tfr a,b
              tstb
              beq aranha_corpo
              jsr KID_ARANHA_DESENHAR_FIO
aranha_corpo:
              leax -3,x
              jsr kid_fase_aranha
              bita #1
              beq aranha_fecha
              ldu #aranha_pose_aberta
              bra aranha_pose_pronta
aranha_fecha:
              ldu #aranha_pose_fechada
aranha_pose_pronta:
              jsr KID_ANIMAIS_DESENHAR
aranha_proxima:
              puls y
              dec paineis_restantes
              bne proxima_aranha
sem_aranhas:
              rts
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
aranhas_ancoras:
              fdb aranhas_uma,aranhas_duas,aranhas_tres
aranhas_uma:
              fcb 1,15
aranhas_duas:
              fcb 2,9,22
aranhas_tres:
              fcb 3,6,16,26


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
              jsr KID_COPIAR_TEXTO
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
; --- movimento_kid.inc ---
; Posição em sala SG24. kid_x é a coluna central em bytes (1–30), com
; oito pixels por byte. kid_y é a primeira linha de vídeo sob os pés.
; As colisões por glifo convertem para células de oito linhas do ZX81.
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
kid_bloqueio_pulo equ $031E
kid_fase_buraco equ $035C


; --- Posição inicial e reinicialização de uma sala ---
kid_inicio:
              clr kid_fase_piso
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
              clr <kid_bloqueio_pulo
              clr <kid_pose
              ldd #0
              std <kid_pulo
              rts

kid_reiniciar_estado:
              jsr KID_INIMIGOS_INVALIDAR
              clr <kid_fase_buraco
              ; O original desenha os paineis duas vezes antes da primeira
              ; tecla: na montagem e na atualizacao da tela normal.
              lda #2
              sta <kid_fase_paineis
              clr <kid_grudado
              clr <kid_trava_corda
              clr <kid_saida
              clr kid_meio
              clr kid_subquadro
              clr kid_morte
              clr kid_elevador_ativo
              clr kid_fase_queda
              clr kid_origem_queda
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


; --- Seleção de comandos e passo de simulação ---
; kid_atualizar consome comandos mantidos em A e novas pressões em B.
; Resolve movimento, corda, elevador, perigos e coleta na ordem do jogo.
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
              tst <kid_demo_modo
              bne kid_testar_objetos_zx
              ldx #estado_teclas
              ldb #$7F
              jsr ler_controles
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
              bsr kid_atualizar
              lda kid_origem+1
              ldx #kid_x
              jmp KID_PREPARAR_SAIDA
              ; A interpolacao usa somente dois pontos ja resolvidos pela fisica.
kid_movimento_lido:
              rts

; A = controles mantidos, B = controles que foram pressionados neste quadro.
kid_atualizar:
              sta <kid_teclas
              tst kid_morte
              beq kid_vivo
              dec kid_morte
              bne kid_atualizar_fim
              bra kid_fim_morte
kid_vivo:
              ; TWO=3 no ZX81: conclui a descida antes de aceitar outra tecla.
              lsr kid_trava_corda
              bcs kid_descer_corda_zx
              tst <kid_grudado
              beq kid_andar_ou_pular
              lda <kid_teclas
              bita #TECLA_BAIXO
              bne kid_soltar_corda
              jsr kid_seguir_corda
              bra kid_checar_perigos
kid_soltar_corda:
              inc <kid_trava_corda
              lda #3
              jsr KID_EFEITO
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
kid_andar_ou_pular:
              jsr kid_movimento
              tst kid_morte
              bne kid_atualizar_fim
kid_checar_perigos:
              ; O ZX81 le a tecla, move o Kid e so entao move o elevador.
              ; Inclui o primeiro transporte no proprio passo de embarque.
              jsr kid_seguir_elevador
kid_perigos_apos_elevador:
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


; --- Morte, reaparecimento e apoio no piso ---
kid_morrer:
              lda #7
              jsr KID_EFEITO
              lda #KID_TEMPO_MORTE
              sta kid_morte
              clr <kid_saida
              clr <kid_grudado
              rts

kid_fim_morte:
              lda <kid_codigo
              cmpa #KID_TESTES
              beq kid_reaparecer
              lda placar+31
              cmpa #$30
              beq kid_abrir_mensagem
              dec placar+31
              tst kid_demo_modo
              bne kid_abrir_mensagem
              lda placar+31
              cmpa #$30
              bne kid_reaparecer
kid_abrir_mensagem:
              lda #1
              sta kid_mensagem
              clr kid_mensagem_linhas
              clr kid_mensagem_tecla
              rts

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
              ldu registro
              bra kid_piso_montar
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

; Uma entrada de tela exige apoio na própria borda.
kid_procurar_borda:
              ldy #1
              bra kid_procurar_pisos_y

; O ciclo original avanca no passo do jogo, nunca no quadro intermediario.
kid_avancar_piso:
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


; --- Máscaras e estados de piso ---
; O ZX81 desenha uma vez na página de montagem e uma vez na página ativa
; antes de ler o teclado. O relógio continua de onde o último buraco parou.
kid_piso_montar:
              lda 6,u
              anda #$7F
              bne kid_som_piso_fim
              bsr kid_piso_avancar_fase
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

; Passo do Kid em terra, no ar ou na água. A trajetória de salto ativa
; tem prioridade sobre nova leitura de pulo. Na água, o estado de nado
; usa a mesma direção em X e mantém Y no piso inferior.
kid_movimento:
              jsr kid_checar_agua
              bcs kid_direcao_movimento
              ldd <kid_pulo
              lbne kid_executar_pulo
kid_direcao_movimento:
              ldd #0
              std <kid_dx          ; dy=0: apoio do quadro atual ao iniciar o salto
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
              ; BANDEIRA_PULO só é liberada por uma leitura sem pulo
              ; fora da trajetória anterior, mesmo se Espaço já foi solto no ar.
              lda <kid_teclas
              bita #TECLA_ESPACO
              beq kid_liberar_pulo
              tst <kid_bloqueio_pulo
              bne kid_caminhar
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
              inc <kid_bloqueio_pulo
              lda #4
              jsr KID_EFEITO
              clr <kid_trava_corda
              clr kid_fase_queda
              clr kid_origem_queda
              stu <kid_pulo
              bra kid_executar_pulo
kid_liberar_pulo:
              clr <kid_bloqueio_pulo
kid_caminhar:
              tst <kid_dx
              beq kid_parado
              jsr kid_deslocar_x
              bcc kid_parado
              lda <kid_y
              ldb <kid_x
              jsr kid_apoio
              bcc kid_passo_sem_som
              lda #1
              jsr KID_EFEITO
kid_passo_sem_som:
              inc <kid_pose
              lda <kid_pose
              cmpa #3
              bcs kid_gravidade
kid_parado:
              clr <kid_pose

; --- Trajetórias de salto, queda e movimento ---
kid_gravidade:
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

; O ponteiro kid_pulo percorre a tabela de deltas verticais em linhas.
; A movimentação horizontal usa kid_dx em colunas SG24.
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

; Recebe a posição corrente em kid_x e o delta assinado em kid_dx.
; C indica que o passo foi aceito ou sinalizou saída lateral.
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
              lda <kid_y
              cmpa kid_origem_queda
              bne kid_queda_sem_som
              ldd <kid_pulo
              bne kid_queda_sem_som
              lda #6
              jsr KID_EFEITO
kid_queda_sem_som:
              inc <kid_y
              jsr kid_checar_agua
              lbcs kid_morrer     ; cruzar a superfície em queda é fatal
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
              cmpa #$FF
              beq kid_elevador_fim
              tst kid_elevador_ativo
              beq kid_embarcar
              bra kid_elevador_zx_passo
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
              lda <kid_y
              bra kid_elevador_zx_passo
kid_elevador_fim:
              andcc #$FE
              rts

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

kid_ativar_elevador:
              tst kid_elevador_ativo
              bne kid_elevador_ja_ativo
              lda #9
              jsr KID_EFEITO
kid_elevador_ja_ativo:
              lda #1
              sta kid_elevador_ativo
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
              pshs a
              bsr kid_faixa_jacare
              puls a,pc

; As tres primeiras colunas do quadro aberto sao a boca. O olho
; (ultima coluna) e a parte logo atras da boca servem de apoio.
kid_boca_jacare:
              bsr kid_fase_jacare
              bita #4
              beq kid_sem_plataforma
              lda <kid_y
              cmpa #KID_PISO
              bne kid_sem_plataforma
              ldb <kid_x
              bsr kid_faixa_jacare
              bcc kid_sem_plataforma
              cmpa #3
              rts

; --- Elevador e regras de apoio ---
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
              ; O original redesenha o piso antes de resolver esta gravidade.
              lda <kid_fase_buraco
              ldb <kid_dy          ; dy>0: gravidade usa o piso redesenhado
              jsr KID_PISO_PISCANTE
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
              jsr KID_ESMAGADORAS_COLISAO
              bcs kid_solido
              tst 5,u
              beq kid_testar_painel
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
              lda <kid_fase_paineis
              cmpa #14
              bcc kid_sem_painel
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
              lda <kid_fase_buraco
              cmpa #6
              rts

; C = pés abaixo da superfície média. A ondulação só afeta o desenho.
kid_checar_agua:
              lda kid_agua_y
              cmpa <kid_y
              rts

; Testa as maos contra a linha correspondente a corda desenhada. A
; altura da pega permanece a mesma enquanto a corda balanca.
kid_tentar_corda:
              rts
kid_seguir_corda:
              bra kid_demo_seguir_corda
kid_corda_fim:
              rts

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

; --- Passagem entre salas e preparação da entrada ---
; Troca pela borda depois de exibir o quadro da sala atual.
kid_trocar_sala:
              tst kid_mensagem
              bne kid_sala_fim
              lda <kid_saida
              beq kid_sala_fim
              ldx #kid_x
              jsr KID_CONCLUIR_SAIDA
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
              ; Montar a outra página também avança a corda no ZX81.
              jsr KID_AVANCAR_CORDA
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


; --- Desenho do Kid, nado e animação de morte ---
kid_desenhar:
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
              jmp kid_pintar_grupos_compilados

kid_desenhar_piscada:
              pshs x
              jsr kid_pintar_grupos_compilados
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
              jmp kid_pintar_grupos_compilados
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
              jmp kid_pintar_grupos_compilados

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

; --- kid_backbuffer.inc ---
; Cada pagina guarda o fundo do ultimo retangulo de 4 x 32 bytes do Kid.
KID_FUNDO_A    equ FIM_A
KID_FUNDO_B    equ FIM_A+128
KID_CORDA_A    equ FIM_A+256
KID_CORDA_B    equ KID_CORDA_A+240

; Descritor kid_cache_a/b. A primeira palavra identifica a sala na página.
KID_CACHE_RECT_ENDERECO equ 2
KID_CACHE_RECT_FUNDO    equ 4
KID_CACHE_CORDA_FUNDO   equ 6
KID_CACHE_TESOURO_ENDERECO equ 8
KID_CACHE_TESOURO_FUNDO    equ 10

kid_invalidar_cache:
              ldd #$FFFF
              std kid_cache_a
              std kid_cache_b
              rts

; X = base da página oculta, U = fim exclusivo da página.
; Atualiza somente a página oculta. O chamador programa a troca no VSYNC.
; Em uma sala nova, monta o fundo e invalida a corda anterior. Em uma página
; reutilizada, apaga os objetos antigos antes de atualizar o cenário.
kid_renderizar_quadro:
              stx pagina_oculta
              lda kid_mensagem
              cmpa #2
              bne kid_renderizar_jogo
              jmp kid_desenhar_ajuda
; Prepare o registro atual, as máscaras de piso e os slots de inimigos.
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
              cmpu registro
              beq kid_cenario_mesma_sala
              jsr kid_piso_montar
kid_cenario_mesma_sala:
              stu registro
              ldd sala
              jsr KID_INIMIGOS_PREPARAR

              ldx #kid_cache_a
              tst pagina_visivel
              bne kid_cache_selecionado
              ldx #kid_cache_b
kid_cache_selecionado:
              stx kid_cache_atual
              ldd KID_CACHE_CORDA_FUNDO,x
              std kid_corda_salva
              tst kid_mensagem
              beq kid_buscar_cache
              ldd sala
              ora #$80
              cmpd ,x
              bne kid_buscar_cache
              puls u
              jmp kid_mensagem_no_cenario

; A chave do cache é por página. Um acerto restaura os fundos salvos.
kid_buscar_cache:
              ldd sala
              cmpd ,x
              beq kid_restaurar_fundo
              std ,x
              puls u
              jsr kid_zerar_corda_salva
              jsr kid_desenhar_cenario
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
              bra kid_salvar_fundo


; --- Restauração do fundo em página reutilizada ---
; O cache identifica a sala e conserva os fundos dos objetos móveis.
; O percurso restaura os danos antes de desenhar o próximo estado.
kid_restaurar_fundo:
              inc kid_pagina_reutilizada
              ldu KID_CACHE_RECT_FUNDO,x
              ldx KID_CACHE_RECT_ENDERECO,x
              jsr kid_restaurar_4x32
; Restaure tesouro, inimigos e corda antes de atualizar as faixas do cenário.
; U volta da pilha com o fim da página antes do delta do cenário.
kid_restaurar_objetos:
              jsr kid_restaurar_tesouro
              ldx pagina_oculta
              ldy #kid_contar_campo
              jsr KID_INIMIGOS_RESTAURAR
              jsr kid_restaurar_corda
              puls u
              jsr kid_atualizar_cenario
; Componha os objetos da fase atual. O lago cobre a imagem anterior do
; carapeba. Os inimigos salvam o fundo por slot para reaproveitar a página.
kid_salvar_fundo:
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
kid_salvar_objetos:
              jsr kid_desenhar_tesouro
              jsr kid_desenhar_pontos
              tst kid_mensagem
              beq kid_salvar_sprite
              ldx kid_cache_atual
              lda ,x
              ora #$80
              sta ,x
              jmp kid_mensagem_no_cenario
kid_salvar_sprite:
              jsr kid_retangulo_sprite
              ldu kid_cache_atual
              stx KID_CACHE_RECT_ENDERECO,u
              ldu KID_CACHE_RECT_FUNDO,u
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
              jmp kid_desenhar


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
              inc kid_apagando_aranha
              jsr aranhas
              clr kid_apagando_aranha
              jsr ceu_atualizar
              ldy registro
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
              lda 7,y
              bita #$40
              beq kid_usar_faixas
              jsr kid_apagar_paineis
              ldy registro
kid_usar_faixas:
              bra kid_atualizar_faixas
kid_desenhar_rodape:
              jsr mostrar_numero
              jmp elevador

; Em salas leves, apenas a faixa da onda, o piso movel e a corda mudam.
kid_atualizar_faixas:
              lda 7,y
              bita #3
              beq kid_atualizar_faixa_piso
              ldx pagina_oculta
              leax 3072,x          ; faixa de 32 linhas das bocas
              lda #$80
              ldy #32
              jsr kid_retangulo_largo
              ldy registro
kid_atualizar_faixa_piso:
              lda 5,y
              bita #$C0
              bne kid_apagar_piso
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
              jsr KID_LAGO_INTEIRO ; aranhas e peixes recompõem a água até o rodapé
              beq kid_fazer_ondas
              clr kid_so_ondas
kid_fazer_ondas:
              jsr lago
              clr kid_so_ondas
kid_atualizar_piso:
              ldu registro
              lda 7,u
              bita #$83
              bne kid_refazer_piso
              jsr KID_LAGO_INTEIRO
              bne kid_refazer_piso
              lda 3,u
              anda #$A0
              cmpa #$80
              beq kid_refazer_piso
              lda 6,u
              anda #$7F
              beq kid_refazer_piso
              lda 5,u
              bita #$C0
              beq kid_muros_afetados
kid_refazer_piso:
              jsr piso
kid_muros_afetados:
              ldu registro
              lda 7,u
              bita #3
              bne kid_refazer_muros
              jsr KID_LAGO_INTEIRO
              bne kid_refazer_muros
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
              jsr obstaculos
              jsr abrir_vao_elevador
              jsr jacares_do_lago
              jsr aranhas
              jsr caveira_grande
              jmp elevador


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

; Caminho para lago e rodapé. X = destino, A = cor, Y = altura.
kid_retangulo_largo:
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
              tst <kid_fps_pendente
              beq kid_contou_campo
              clr <kid_fps_pendente
              inc kid_campos
              jmp KID_EFEITOS_CAMPO
kid_contou_campo:
              rts

; --- Cadência da simulação e contagem de campos ---
kid_sincronizar:
              bsr kid_contar_campo
              lda #3
              tst kid_subquadro
              bne kid_cadencia_pronta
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
              tst kid_mensagem
              bne kid_cadencia_pronta
              jsr KID_CADENCIA_ZX81
kid_cadencia_pronta:
              suba <kid_fps_decorridos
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
; --- kid_mensagem.inc ---
; As linhas de FIM DE JOGO sao SG24 sobre o cenario ainda animado.
kid_mensagem_no_cenario:
              ldb kid_mensagem_linhas
              cmpb #16
              bcc kid_mensagem_terceira
              inc kid_mensagem_linhas
              cmpb #8
              bcs kid_mensagem_primeira
              ldb #2
              bra kid_exibir_fim
kid_mensagem_primeira:
              ldb #1
              bra kid_exibir_fim
kid_mensagem_terceira:
              tst kid_demo_modo
              beq kid_mensagem_terceira_pronta
              inc kid_mensagem_linhas
kid_mensagem_terceira_pronta:
              ldb #3
kid_exibir_fim:
              cmpb kid_mensagem_etapa
              beq kid_fim_sem_som
              lda #8
              jsr KID_EFEITO
kid_fim_sem_som:
              stb kid_mensagem_etapa
              ldu #kid_fim_faixas
kid_proxima_faixa:
              lda ,u+
              beq kid_ler_mensagem
              cmpa kid_mensagem_etapa
              bhi kid_ler_mensagem
              ldb ,u+
              pshs b
              ldd ,u++
              addd pagina_oculta
              tfr d,x
              ldy ,u++
              pshs u
              tfr y,u
              ldb 2,s
              ldy #5
              bsr kid_faixa_sg24
              puls u
              leas 1,s
              bra kid_proxima_faixa

kid_faixa_sg24:
              pshs x,b
kid_faixa_pixel:
              lda ,u+
              sta ,x
              sta 32,x
              leax 1,x
              decb
              bne kid_faixa_pixel
              puls b,x
              leax 64,x
              leay -1,y
              bne kid_faixa_sg24
              rts

kid_desenhar_ajuda:
              jsr limpar
              lda #4
              sta kid_mensagem_etapa
              ldx pagina_oculta
              leax 1924,x
              ldu #kid_texto_ajuda
              ldb #24
              ldy #4
              jsr cena_texto
kid_ler_mensagem:
              pshs cc
              orcc #$50
              lda kid_mensagem_etapa
              cmpa #3
              bcs kid_mensagem_fim
              clra
              sta TECLADO_COLUNAS
              lda TECLADO_LINHAS
              anda #$7F
              cmpa #$7F
              bne kid_mensagem_pressionou
              lda #1
              sta kid_mensagem_tecla
              bra kid_restaurar_teclado
kid_mensagem_pressionou:
              tst kid_mensagem_tecla
              beq kid_restaurar_teclado
              clr kid_mensagem_tecla
              lda #$FD
              sta TECLADO_COLUNAS
              lda TECLADO_LINHAS
              bita #2
              bne kid_mensagem_recomecar
              lda #2
              sta kid_mensagem
              bra kid_restaurar_teclado
kid_mensagem_recomecar:
              clr kid_demo_modo
              jsr KID_RELOGIO_INICIAR
              clr kid_mensagem
              ldd #1
              std sala
              bsr kid_nova_partida
              clr fase_caveira
              clr fase_elevador
              lda #$FF
              sta fase_sala
kid_restaurar_teclado:
              lda #$7F
              sta TECLADO_COLUNAS
kid_mensagem_fim:
              puls cc,pc

kid_mensagem:
              fcb 0
kid_mensagem_linhas:
              fcb 0
kid_mensagem_etapa:
              fcb 0
kid_mensagem_tecla:
              fcb 0
; --- kid_tesouros.inc ---
; Uma marca por sala em RAM, separada dos registros originais.
KID_TESOUROS       equ KID_CORDA_B+240
KID_TESOURO_A     equ KID_TESOUROS+40
KID_TESOURO_B     equ KID_TESOURO_A+120

kid_nova_partida:
              ldx #KID_TESOUROS
kid_limpar_tesouros:
              clr ,x+
              cmpx #KID_TESOUROS+40
              bne kid_limpar_tesouros
              ldd #$3030
              std placar+7
              std placar+9
              std placar+11
              lda #$39
              sta placar+31
              jmp kid_inicio

; X = byte da sala, A = mascara para marcar ou consultar.
kid_bit_tesouro:
              ldd sala
              andb #7
              ldx #kid_bits
              lda b,x
              pshs a
              ldd sala
              ; Indice sala/8 para 000..313. Mantem o calculo sem ROR,
              ; cujo deslocamento com sinal no Sleigh 6809 do Ghidra
              ; invalida a verificacao dos tesouros nas salas 128..255.
              lsrb
              lsrb
              lsrb
              tsta
              beq kid_indice_tesouro
              orb #32
kid_indice_tesouro:
              ldx #KID_TESOUROS
              leax b,x
              puls a,pc

; C indica tesouro disponivel. A = atributo, B = tipo.
kid_tesouro_disponivel:
              ldu registro
              lda 3,u
              bita #$10
              bne kid_tesouro_ausente
              tfr a,b
              andb #7
              beq kid_tesouro_ausente
              pshs a,b
              bsr kid_bit_tesouro
              bita ,x
              puls a,b
              bne kid_tesouro_ausente
              orcc #1
              rts
kid_tesouro_ausente:
              andcc #$FE
              rts


; --- Detecção de coleta por máscara e atualização de pontos ---
kid_coletar_tesouro:
              lda <kid_x
              cmpa #25
              bcs kid_fora_tesouro
              cmpa #30
              bcs kid_testar_tesouro
kid_fora_tesouro:
              rts
kid_testar_tesouro:
              bsr kid_tesouro_disponivel
              bcc kid_fora_tesouro
              stb kid_tipo_tesouro
              ldx #kid_tesouro_mascaras
              decb
              lslb
              ldu b,x
              ldb ,u+
              stb kid_linhas_tesouro
              bita #8
              bne kid_coleta_inferior
              lda #68
              bra kid_coleta_altura
kid_coleta_inferior:
              lda #140
kid_coleta_altura:
              sta kid_topo_tesouro
              ldb <kid_pose
              tst <kid_grudado
              beq kid_coleta_direcao
              ldb #3
kid_coleta_direcao:
              tst <kid_direcao
              beq kid_coleta_pose
              addb #4
kid_coleta_pose:
              lda #32
              mul
              ldx #kid_mascaras_colisao
              leax d,x
              ldb #32
              lda <kid_y
              suba #KID_ALTURA
              suba kid_topo_tesouro
              bcc kid_coleta_abaixo
              nega
              cmpa #32
              bcc kid_sem_coleta
              leax a,x
              ldb #32
              pshs a
              subb ,s+
              bra kid_coleta_intersecao
kid_coleta_abaixo:
              cmpa kid_linhas_tesouro
              bcc kid_sem_coleta
              leau a,u
              nega
              adda kid_linhas_tesouro
              sta kid_linhas_tesouro
kid_coleta_intersecao:
              cmpb kid_linhas_tesouro
              bcs kid_coleta_contagem
              ldb kid_linhas_tesouro
kid_coleta_contagem:
              stb kid_linhas_tesouro
kid_coleta_linha:
              lda ,x+
              ldb <kid_x
              subb #27
              beq kid_coleta_testar
              bmi kid_coleta_esquerda
kid_coleta_direita:
              lsra
              lsra
              decb
              bne kid_coleta_direita
              bra kid_coleta_testar
kid_coleta_esquerda:
              lsla
              lsla
              incb
              bne kid_coleta_esquerda
kid_coleta_testar:
              bita ,u+
              bne kid_marcar_tesouro
              dec kid_linhas_tesouro
              bne kid_coleta_linha
kid_sem_coleta:
              rts

; O tipo 1 vale 1.000, o 2 vale 2.000, ate o 7, como no ZX81.
kid_marcar_tesouro:
              jsr kid_bit_tesouro
              ora ,x
              sta ,x
              tst <kid_entrada_teste
              bne kid_pontos_fim   ; descarte por sobreposição no salto com Enter
              lda #5
              jsr KID_EFEITO
              ldx #placar+9
              lda ,x
              adda kid_tipo_tesouro
kid_somar_digito:
              cmpa #$3A
              bcs kid_gravar_pontos
              suba #10
              sta ,x
              cmpx #placar+7
              beq kid_pontos_fim
              lda ,-x
              inca
              bra kid_somar_digito
kid_gravar_pontos:
              sta ,x
kid_pontos_fim:
              rts

kid_desenhar_pontos:
              ldx pagina_oculta
              leax 5767,x
              ldu #placar+7
              ldb #6
              jsr KID_PONTOS_DEMO
              ldy #1
              jsr cena_texto
              lda <kid_codigo
              cmpa #KID_TESTES
              beq kid_pontos_fim
              ldx pagina_oculta
              leax 5791,x
              ldu #placar+31
              ldb #1
              ldy #1
              jmp cena_texto

; O fundo sob o tesouro e conservado para tirar o grafico no mesmo passo.
kid_desenhar_tesouro:
              ldu kid_cache_atual
              ldd #0
              std KID_CACHE_TESOURO_ENDERECO,u
              jsr kid_tesouro_disponivel
              bcc kid_sem_tesouro_visivel
              ldx pagina_oculta
              bita #8
              bne kid_salvar_tesouro_inferior
              leax 2202,x
              bra kid_salvar_tesouro
kid_salvar_tesouro_inferior:
              leax 4506,x
kid_salvar_tesouro:
              ldu kid_cache_atual
              stx KID_CACHE_TESOURO_ENDERECO,u
              ldu KID_CACHE_TESOURO_FUNDO,u
              ldy #40
kid_salvar_linha_tesouro:
              ldd ,x
              std ,u++
              lda 2,x
              sta ,u+
              leax 32,x
              leay -1,y
              bne kid_salvar_linha_tesouro
              jmp tesouro
kid_sem_tesouro_visivel:
              rts

kid_restaurar_tesouro:
              ldu kid_cache_atual
              ldx KID_CACHE_TESOURO_ENDERECO,u
              beq kid_restaurou_tesouro
              ldu KID_CACHE_TESOURO_FUNDO,u
              ldy #40
kid_restaurar_linha_tesouro:
              ldd ,u++
              std ,x
              lda ,u+
              sta 2,x
              leax 32,x
              leay -1,y
              bne kid_restaurar_linha_tesouro
kid_restaurou_tesouro:
              rts

kid_tipo_tesouro:
              fcb 0
kid_linhas_tesouro:
              fcb 0
kid_topo_tesouro:
              fcb 0
; --- kid_aranhas.inc ---
; Em cada quadro a rotina de desenho registra coluna central e altura do
; fio. A mascara verde do corpo exclui o fio bege da colisao.
kid_fase_aranha:
              lda fase_sala
              rts

kid_registrar_aranha:
              pshs a,x
              tfr x,d
              andb #31
              ldx kid_aranha_cursor
              stb ,x+
              lda ,s
              sta ,x+
              stx kid_aranha_cursor
              puls a,x,pc

kid_colisao_aranhas:
              ldb kid_num_aranhas
              beq kid_sem_colisao_aranha
              pshs b
              ldy #kid_aranha_posicoes
kid_testar_aranha:
              lda <kid_x
              suba ,y
              adda #3
              cmpa #7
              bcc kid_proxima_colisao_aranha
              ldx #kid_bits
              lda a,x
              sta kid_aranha_bit
              ldu #kid_aranha_mascara_fechada
              bsr kid_fase_aranha
              bita #1
              beq kid_altura_aranha
              ldu #kid_aranha_mascara_aberta
kid_altura_aranha:
              lda <kid_y
              suba #KID_ALTURA
              suba 1,y
              bcc kid_sobrepor_aranha
              lda <kid_y
              suba 1,y
              bcs kid_proxima_colisao_aranha
              beq kid_proxima_colisao_aranha
              bra kid_aranha_contagem
kid_sobrepor_aranha:
              cmpa #kid_aranha_mascara_fechada_fim-kid_aranha_mascara_fechada
              bcc kid_proxima_colisao_aranha
              leau a,u
              nega
              adda #kid_aranha_mascara_fechada_fim-kid_aranha_mascara_fechada
              cmpa #KID_ALTURA
              bcs kid_aranha_contagem
              lda #KID_ALTURA
kid_aranha_contagem:
              tfr a,b
              lda kid_aranha_bit
kid_aranha_linha:
              bita ,u+
              bne kid_tocou_aranha
              decb
              bne kid_aranha_linha
kid_proxima_colisao_aranha:
              leay 2,y
              dec ,s
              bne kid_testar_aranha
              leas 1,s
kid_sem_colisao_aranha:
              andcc #$FE
              rts
kid_tocou_aranha:
              leas 1,s
              orcc #1
              rts

kid_num_aranhas:
              fcb 0
kid_aranha_posicoes:
              fcb 0,0,0,0,0,0
kid_aranha_cursor:
              fdb 0
kid_aranha_bit:
              fcb 0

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

; --- Placar e estado residente do motor ---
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
              lda <kid_codigo
              cmpa #KID_TESTES
              beq mostrar_infinitas
              jmp cena_texto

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



; --- Registros de sala de dez bytes ---
; registro_previa_zero começa na sala 000 e serve como base de indexação.
; U = registro_previa_zero + 10 × sala. Os registros 001–313 seguem
; em ordem. O encerramento da sala 313 tem tratamento próprio.
quantidade_salas equ 313
; O registro de previa 000 ocupa os dez bytes imediatamente antes de 001.
; Layout compartilhado com o ZX81, índices a partir de zero.
;   0, 1  Criaturas superiores. Nibble alto = coluna de 16 px, baixo = tipo.
;   2     Índices de movimento. Nibble alto = faixa de cima, baixo = de baixo.
;   3     Lago nos bits 7–5. Tesouro nos bits 4–0. O bit 4 marca coleta em RAM.
;   4     Topo. Bits 7–6 selecionam nuvens. Sem nuvens, codifica aranhas,
;         paredes esmagadoras ou a caveira conforme o valor.
;   5     Piso giratório (7–6), elevador (5–4), muros comuns (3–0).
;   6     Cor do piso (7) e índice da máscara (6–0). Índice zero abre/fecha.
;   7     Buraco piscante (7), paredes piscantes (6–4), carapeba (3),
;         corda (2), quantidade de jacarés (1–0).
;   8, 9  Criaturas inferiores, no mesmo formato dos bytes 0 e 1.
; Sala 000. O montador do fonte único numera as demais linhas do registro.
registro_previa_zero:
    fcb $00,$00,$00,$00,$40,$0A,$06,$00,$75,$00
registros:
    fcb $00,$00,$00,$00,$41,$00,$02,$00,$75,$00  ; registro 001
    fcb $00,$00,$00,$00,$42,$00,$03,$00,$75,$00  ; registro 002
    fcb $00,$00,$01,$00,$43,$00,$04,$00,$75,$00  ; registro 003
    fcb $D1,$00,$10,$00,$44,$00,$04,$00,$75,$00  ; registro 004
    fcb $00,$00,$01,$00,$45,$00,$05,$00,$71,$00  ; registro 005
    fcb $00,$00,$00,$01,$46,$00,$00,$00,$72,$00  ; registro 006
    fcb $00,$00,$01,$00,$00,$00,$06,$04,$72,$00  ; registro 007
    fcb $00,$00,$00,$A0,$00,$00,$06,$04,$00,$00  ; registro 008
    fcb $C2,$00,$10,$00,$47,$00,$07,$00,$71,$00  ; registro 009
    fcb $00,$00,$00,$A0,$48,$00,$88,$00,$00,$00  ; registro 010
    fcb $71,$00,$00,$02,$49,$00,$04,$00,$3D,$BD  ; registro 011
    fcb $00,$00,$00,$00,$4A,$26,$09,$00,$00,$00  ; registro 012
    fcb $3D,$BD,$01,$00,$4B,$00,$02,$00,$79,$00  ; registro 013
    fcb $72,$00,$01,$00,$4C,$00,$02,$00,$42,$C2  ; registro 014
    fcb $C4,$00,$00,$0B,$4D,$38,$09,$00,$00,$00  ; registro 015
    fcb $00,$00,$00,$00,$4E,$01,$8A,$00,$34,$94  ; registro 016
    fcb $00,$00,$00,$A0,$4F,$00,$0B,$02,$00,$00  ; registro 017
    fcb $35,$00,$10,$00,$70,$00,$0C,$00,$73,$00  ; registro 018
    fcb $00,$00,$00,$84,$00,$00,$86,$0C,$00,$00  ; registro 019
    fcb $D5,$00,$12,$00,$51,$00,$00,$00,$25,$05  ; registro 020
    fcb $00,$00,$00,$00,$08,$00,$02,$00,$44,$B4  ; registro 021
    fcb $82,$62,$21,$00,$72,$00,$07,$00,$62,$82  ; registro 022
    fcb $53,$D3,$11,$00,$53,$00,$8D,$00,$53,$D3  ; registro 023
    fcb $54,$D4,$10,$00,$54,$00,$08,$00,$7D,$00  ; registro 024
    fcb $72,$00,$30,$00,$55,$00,$04,$00,$B9,$D9  ; registro 025
    fcb $00,$00,$00,$E0,$76,$00,$0E,$00,$00,$00  ; registro 026
    fcb $3C,$8C,$03,$05,$57,$00,$02,$00,$5D,$AD  ; registro 027
    fcb $B2,$00,$AD,$00,$58,$00,$04,$00,$32,$00  ; registro 028
    fcb $4C,$AD,$00,$00,$59,$00,$00,$00,$4D,$AC  ; registro 029
    fcb $00,$00,$00,$00,$7A,$23,$09,$00,$00,$00  ; registro 030
    fcb $22,$72,$33,$00,$5B,$26,$09,$00,$93,$C3  ; registro 031
    fcb $0D,$ED,$07,$0E,$7C,$00,$0B,$00,$42,$00  ; registro 032
    fcb $6F,$8F,$00,$00,$5D,$00,$02,$00,$4F,$AF  ; registro 033
    fcb $00,$00,$00,$00,$16,$00,$01,$00,$00,$00  ; registro 034
    fcb $00,$00,$0D,$0F,$00,$00,$01,$00,$25,$00  ; registro 035
    fcb $43,$B3,$0D,$00,$5E,$00,$88,$00,$C2,$A1  ; registro 036
    fcb $39,$72,$00,$03,$65,$38,$09,$00,$AC,$D1  ; registro 037
    fcb $C5,$00,$A0,$00,$49,$31,$09,$00,$5D,$00  ; registro 038
    fcb $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; registro 039
    fcb $00,$00,$00,$E0,$42,$00,$0F,$0B,$00,$00  ; registro 040
    fcb $00,$00,$00,$09,$00,$22,$90,$04,$B6,$00  ; registro 041
    fcb $00,$00,$00,$00,$00,$00,$82,$64,$00,$00  ; registro 042
    fcb $12,$32,$00,$00,$00,$30,$11,$04,$D4,$F4  ; registro 043
    fcb $00,$00,$00,$A0,$A4,$00,$0B,$80,$00,$00  ; registro 044
    fcb $00,$00,$01,$02,$48,$80,$92,$00,$6C,$8C  ; registro 045
    fcb $00,$00,$00,$00,$4B,$00,$13,$00,$77,$00  ; registro 046
    fcb $2C,$4C,$01,$04,$6D,$00,$14,$00,$77,$00  ; registro 047
    fcb $57,$D7,$AA,$00,$CE,$00,$02,$00,$87,$A7  ; registro 048
    fcb $52,$D2,$70,$C0,$80,$00,$15,$08,$00,$00  ; registro 049
    fcb $86,$B6,$00,$07,$00,$00,$16,$04,$1D,$3D  ; registro 050
    fcb $22,$89,$3D,$00,$6F,$20,$17,$00,$95,$00  ; registro 051
    fcb $04,$F4,$04,$00,$52,$00,$18,$00,$41,$C1  ; registro 052
    fcb $3B,$7B,$00,$00,$74,$3C,$19,$00,$AB,$DB  ; registro 053
    fcb $00,$00,$00,$00,$00,$31,$1A,$04,$1C,$5B  ; registro 054
    fcb $27,$D7,$30,$E0,$63,$00,$9B,$01,$00,$00  ; registro 055
    fcb $B2,$00,$FE,$00,$56,$00,$15,$00,$32,$00  ; registro 056
    fcb $98,$00,$A1,$05,$73,$00,$15,$00,$58,$88  ; registro 057
    fcb $00,$00,$00,$AB,$18,$00,$82,$00,$00,$00  ; registro 058
    fcb $5B,$9B,$00,$A0,$5A,$00,$80,$08,$00,$00  ; registro 059
    fcb $7A,$00,$10,$00,$55,$00,$0A,$00,$5A,$8A  ; registro 060
    fcb $00,$00,$00,$00,$19,$20,$1C,$00,$3A,$94  ; registro 061
    fcb $6E,$9E,$00,$00,$00,$00,$1D,$00,$6E,$9E  ; registro 062
    fcb $00,$00,$00,$0E,$05,$00,$01,$00,$00,$00  ; registro 063
    fcb $2E,$4E,$D9,$00,$77,$00,$1E,$00,$BA,$00  ; registro 064
    fcb $85,$65,$20,$00,$C6,$40,$1F,$70,$24,$DE  ; registro 065
    fcb $B2,$D2,$17,$00,$6C,$30,$01,$00,$B2,$D2  ; registro 066
    fcb $00,$00,$00,$00,$14,$31,$20,$00,$00,$00  ; registro 067
    fcb $7C,$00,$00,$A0,$DC,$40,$8F,$00,$76,$00  ; registro 068
    fcb $B4,$D4,$10,$00,$4A,$03,$09,$00,$63,$73  ; registro 069
    fcb $4D,$CD,$CE,$00,$79,$00,$02,$00,$2F,$4F  ; registro 070
    fcb $4B,$BF,$11,$00,$D8,$00,$A1,$00,$4E,$B1  ; registro 071
    fcb $00,$00,$00,$C0,$BD,$00,$21,$00,$00,$00  ; registro 072
    fcb $00,$00,$00,$03,$00,$00,$82,$00,$00,$00  ; registro 073
    fcb $55,$C5,$33,$00,$5E,$00,$22,$00,$1A,$8A  ; registro 074
    fcb $64,$E7,$1D,$00,$7B,$00,$05,$00,$0A,$38  ; registro 075
    fcb $00,$00,$00,$87,$00,$00,$23,$0C,$00,$00  ; registro 076
    fcb $D9,$00,$05,$00,$00,$00,$00,$04,$09,$29  ; registro 077
    fcb $32,$B2,$33,$00,$48,$40,$09,$00,$08,$E8  ; registro 078
    fcb $7B,$00,$06,$00,$89,$80,$04,$00,$1B,$0B  ; registro 079
    fcb $AE,$00,$00,$03,$50,$00,$A4,$00,$A1,$D1  ; registro 080
    fcb $27,$47,$54,$00,$71,$00,$25,$00,$23,$43  ; registro 081
    fcb $E4,$00,$00,$C0,$62,$00,$26,$08,$00,$00  ; registro 082
    fcb $A2,$00,$00,$01,$C1,$22,$89,$00,$32,$A7  ; registro 083
    fcb $00,$00,$00,$0A,$1C,$30,$01,$00,$9C,$AC  ; registro 084
    fcb $4A,$B8,$31,$00,$08,$00,$8B,$80,$62,$8C  ; registro 085
    fcb $00,$00,$0B,$00,$6E,$40,$27,$00,$E5,$C5  ; registro 086
    fcb $00,$00,$00,$00,$00,$30,$28,$04,$AD,$DD  ; registro 087
    fcb $6F,$9B,$00,$00,$56,$39,$29,$00,$4E,$84  ; registro 088
    fcb $00,$00,$0D,$00,$7E,$03,$19,$00,$3A,$00  ; registro 089
    fcb $B4,$D4,$90,$A9,$CC,$00,$8C,$00,$7F,$A1  ; registro 090
    fcb $00,$00,$00,$01,$00,$03,$21,$74,$5D,$9D  ; registro 091
    fcb $E5,$00,$33,$00,$85,$00,$95,$50,$E5,$00  ; registro 092
    fcb $00,$00,$03,$00,$4D,$00,$2A,$00,$78,$00  ; registro 093
    fcb $6E,$9E,$00,$00,$4F,$00,$00,$00,$6B,$96  ; registro 094
    fcb $22,$00,$EE,$00,$7D,$01,$00,$00,$0A,$3A  ; registro 095
    fcb $27,$00,$20,$A3,$44,$00,$02,$08,$00,$00  ; registro 096
    fcb $00,$00,$01,$00,$04,$26,$09,$00,$D3,$00  ; registro 097
    fcb $02,$00,$DF,$0E,$60,$00,$2B,$00,$93,$B2  ; registro 098
    fcb $34,$74,$00,$00,$41,$00,$AC,$70,$64,$A4  ; registro 099
    fcb $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; registro 100
    fcb $57,$A7,$00,$00,$1F,$00,$2D,$00,$00,$00  ; registro 101
    fcb $00,$00,$00,$04,$04,$38,$89,$00,$AC,$CD  ; registro 102
    fcb $9D,$BD,$00,$0C,$42,$04,$2E,$00,$1D,$4D  ; registro 103
    fcb $5C,$DC,$00,$00,$C5,$39,$09,$50,$2C,$4C  ; registro 104
    fcb $74,$AE,$00,$00,$00,$00,$AF,$04,$44,$54  ; registro 105
    fcb $53,$BF,$30,$00,$43,$22,$09,$00,$83,$93  ; registro 106
    fcb $00,$00,$00,$07,$67,$22,$09,$00,$DB,$00  ; registro 107
    fcb $32,$00,$A0,$00,$0C,$00,$12,$00,$B4,$E4  ; registro 108
    fcb $2D,$6D,$03,$0D,$44,$00,$B0,$00,$2D,$6D  ; registro 109
    fcb $05,$EC,$0D,$00,$10,$30,$31,$00,$38,$68  ; registro 110
    fcb $00,$00,$00,$A0,$00,$00,$32,$06,$61,$81  ; registro 111
    fcb $58,$00,$7A,$03,$46,$00,$0F,$03,$58,$88  ; registro 112
    fcb $00,$00,$00,$E0,$48,$00,$B3,$08,$00,$00  ; registro 113
    fcb $52,$32,$55,$00,$69,$00,$00,$00,$52,$32  ; registro 114
    fcb $3B,$00,$03,$02,$4A,$03,$8B,$80,$5A,$8A  ; registro 115
    fcb $A9,$C9,$E0,$80,$4B,$00,$B4,$08,$00,$00  ; registro 116
    fcb $1C,$E2,$00,$C0,$24,$00,$02,$00,$00,$00  ; registro 117
    fcb $BC,$EC,$00,$A0,$8C,$00,$B5,$50,$00,$00  ; registro 118
    fcb $C2,$E2,$00,$00,$00,$22,$36,$64,$83,$D3  ; registro 119
    fcb $6D,$8D,$00,$89,$54,$0C,$82,$00,$00,$00  ; registro 120
    fcb $02,$E2,$01,$00,$4F,$00,$02,$03,$BF,$00  ; registro 121
    fcb $59,$A9,$03,$00,$1B,$00,$37,$00,$32,$00  ; registro 122
    fcb $BC,$FC,$00,$0F,$00,$00,$38,$00,$BC,$F4  ; registro 123
    fcb $23,$D3,$00,$00,$00,$00,$01,$64,$23,$D3  ; registro 124
    fcb $02,$32,$FE,$00,$4E,$00,$39,$00,$92,$C2  ; registro 125
    fcb $00,$00,$03,$0F,$10,$38,$31,$00,$5B,$BB  ; registro 126
    fcb $2A,$8A,$30,$0F,$50,$00,$3A,$00,$00,$00  ; registro 127
    fcb $00,$00,$00,$0F,$00,$00,$BB,$04,$00,$00  ; registro 128
    fcb $26,$56,$00,$07,$F1,$41,$16,$00,$25,$45  ; registro 129
    fcb $87,$B7,$0C,$07,$92,$02,$00,$00,$87,$B7  ; registro 130
    fcb $21,$00,$C0,$A7,$73,$00,$02,$08,$00,$00  ; registro 131
    fcb $A8,$D8,$70,$80,$75,$00,$3C,$00,$02,$22  ; registro 132
    fcb $82,$62,$22,$00,$96,$00,$3D,$00,$82,$62  ; registro 133
    fcb $00,$00,$00,$00,$00,$03,$BE,$05,$68,$88  ; registro 134
    fcb $CC,$F4,$01,$A0,$00,$00,$BF,$04,$FE,$00  ; registro 135
    fcb $49,$B9,$00,$00,$46,$00,$02,$00,$49,$B9  ; registro 136
    fcb $3D,$AD,$00,$00,$44,$00,$02,$00,$3D,$AD  ; registro 137
    fcb $41,$B1,$00,$00,$46,$00,$02,$00,$41,$B1  ; registro 138
    fcb $46,$B6,$00,$00,$44,$00,$02,$00,$46,$B6  ; registro 139
    fcb $43,$B3,$00,$00,$46,$00,$02,$00,$43,$B3  ; registro 140
    fcb $4B,$BB,$00,$00,$44,$00,$02,$00,$4B,$BB  ; registro 141
    fcb $44,$B4,$00,$00,$46,$00,$02,$00,$44,$B4  ; registro 142
    fcb $47,$B7,$00,$00,$44,$00,$02,$00,$47,$B7  ; registro 143
    fcb $4E,$BE,$00,$00,$46,$00,$02,$00,$4E,$BE  ; registro 144
    fcb $4C,$BC,$00,$00,$44,$00,$02,$00,$4C,$BC  ; registro 145
    fcb $4F,$BF,$00,$00,$46,$00,$02,$00,$4F,$BF  ; registro 146
    fcb $72,$00,$11,$00,$84,$00,$02,$00,$72,$00  ; registro 147
    fcb $75,$00,$11,$00,$86,$00,$02,$00,$75,$00  ; registro 148
    fcb $78,$00,$11,$00,$84,$00,$02,$00,$78,$00  ; registro 149
    fcb $7A,$00,$11,$00,$86,$00,$02,$00,$7A,$00  ; registro 150
    fcb $00,$00,$00,$09,$4F,$20,$09,$00,$00,$00  ; registro 151
    fcb $00,$00,$00,$01,$6E,$00,$0C,$00,$00,$00  ; registro 152
    fcb $00,$00,$00,$02,$4E,$00,$40,$00,$00,$00  ; registro 153
    fcb $00,$00,$00,$03,$6E,$00,$41,$00,$00,$00  ; registro 154
    fcb $00,$00,$00,$04,$4E,$00,$42,$00,$00,$00  ; registro 155
    fcb $00,$00,$00,$05,$6E,$00,$43,$00,$00,$00  ; registro 156
    fcb $00,$00,$00,$06,$4E,$00,$44,$00,$00,$00  ; registro 157
    fcb $00,$00,$00,$07,$6E,$00,$45,$00,$00,$00  ; registro 158
    fcb $48,$A8,$03,$00,$4E,$04,$02,$61,$21,$C2  ; registro 159
    fcb $00,$00,$00,$00,$25,$0C,$02,$00,$D4,$00  ; registro 160
    fcb $02,$E2,$04,$00,$04,$00,$0F,$00,$B2,$D2  ; registro 161
    fcb $7D,$F5,$00,$00,$00,$30,$46,$04,$73,$AD  ; registro 162
    fcb $58,$98,$03,$00,$00,$00,$01,$03,$58,$98  ; registro 163
    fcb $81,$B1,$03,$01,$B7,$31,$20,$00,$21,$51  ; registro 164
    fcb $43,$D3,$00,$00,$00,$22,$47,$04,$9A,$BA  ; registro 165
    fcb $BF,$00,$30,$A0,$58,$00,$48,$00,$00,$00  ; registro 166
    fcb $6E,$D4,$00,$C0,$00,$00,$49,$0C,$00,$00  ; registro 167
    fcb $5C,$9C,$00,$00,$5C,$03,$8B,$80,$5C,$9C  ; registro 168
    fcb $00,$00,$00,$00,$7A,$23,$CA,$00,$4D,$AD  ; registro 169
    fcb $52,$D2,$11,$00,$59,$00,$00,$00,$52,$D2  ; registro 170
    fcb $4A,$AA,$30,$00,$7B,$00,$4B,$00,$72,$F5  ; registro 171
    fcb $BC,$00,$05,$03,$5D,$00,$4C,$00,$2C,$0C  ; registro 172
    fcb $F4,$00,$00,$04,$00,$20,$98,$04,$5E,$8E  ; registro 173
    fcb $00,$00,$00,$8B,$18,$00,$01,$00,$00,$00  ; registro 174
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; registro 175
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; registro 176
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; registro 177
    fcb $18,$48,$00,$00,$7E,$31,$4D,$00,$00,$00  ; registro 178
    fcb $4F,$AF,$00,$00,$5D,$00,$02,$00,$6F,$8F  ; registro 179
    fcb $42,$00,$70,$A6,$7C,$00,$00,$00,$00,$00  ; registro 180
    fcb $25,$00,$DD,$07,$41,$00,$15,$00,$25,$00  ; registro 181
    fcb $00,$00,$00,$A0,$10,$00,$CE,$08,$00,$00  ; registro 182
    fcb $00,$00,$00,$E0,$46,$00,$4F,$58,$00,$00  ; registro 183
    fcb $00,$00,$00,$81,$68,$80,$92,$08,$00,$00  ; registro 184
    fcb $00,$00,$00,$00,$00,$03,$18,$07,$6D,$8D  ; registro 185
    fcb $23,$53,$33,$00,$49,$26,$09,$00,$92,$D1  ; registro 186
    fcb $8D,$B3,$03,$03,$54,$39,$09,$00,$24,$54  ; registro 187
    fcb $2F,$5F,$00,$0D,$56,$26,$09,$00,$8B,$BB  ; registro 188
    fcb $C8,$00,$A0,$00,$4B,$39,$09,$00,$36,$64  ; registro 189
    fcb $22,$00,$DA,$00,$4D,$26,$09,$00,$C2,$00  ; registro 190
    fcb $84,$B4,$09,$00,$50,$39,$09,$00,$92,$B2  ; registro 191
    fcb $A6,$C6,$A3,$00,$51,$26,$09,$00,$36,$C6  ; registro 192
    fcb $9C,$BC,$03,$02,$52,$39,$09,$00,$29,$59  ; registro 193
    fcb $22,$00,$D0,$E0,$76,$00,$0E,$00,$00,$00  ; registro 194
    fcb $25,$00,$D0,$A0,$D9,$00,$80,$00,$00,$00  ; registro 195
    fcb $00,$00,$03,$03,$00,$00,$50,$00,$D7,$00  ; registro 196
    fcb $00,$00,$00,$0B,$00,$22,$D1,$04,$B5,$00  ; registro 197
    fcb $00,$00,$00,$C0,$04,$00,$52,$08,$00,$00  ; registro 198
    fcb $E9,$00,$00,$0D,$12,$22,$53,$00,$39,$59  ; registro 199
    fcb $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; registro 200
    fcb $77,$00,$00,$0F,$00,$00,$D4,$00,$77,$00  ; registro 201
    fcb $7C,$00,$00,$00,$00,$00,$01,$00,$00,$00  ; registro 202
    fcb $00,$00,$0C,$00,$00,$00,$01,$00,$42,$C2  ; registro 203
    fcb $00,$00,$0F,$00,$00,$00,$01,$00,$4A,$CA  ; registro 204
    fcb $00,$00,$04,$00,$00,$00,$01,$00,$48,$C8  ; registro 205
    fcb $00,$00,$09,$00,$00,$00,$01,$00,$45,$C5  ; registro 206
    fcb $00,$00,$0D,$00,$00,$00,$01,$00,$29,$A9  ; registro 207
    fcb $00,$00,$03,$00,$00,$00,$01,$00,$4D,$CD  ; registro 208
    fcb $00,$00,$01,$00,$00,$00,$01,$00,$53,$D3  ; registro 209
    fcb $00,$00,$00,$01,$00,$31,$55,$04,$00,$00  ; registro 210
    fcb $00,$00,$00,$E0,$00,$00,$02,$04,$00,$00  ; registro 211
    fcb $00,$00,$00,$A0,$08,$00,$02,$00,$00,$00  ; registro 212
    fcb $00,$00,$00,$E0,$10,$00,$02,$00,$00,$00  ; registro 213
    fcb $00,$00,$00,$A0,$18,$00,$02,$00,$00,$00  ; registro 214
    fcb $00,$00,$00,$E0,$00,$00,$1B,$01,$00,$00  ; registro 215
    fcb $00,$00,$00,$A0,$00,$00,$0B,$02,$00,$00  ; registro 216
    fcb $00,$00,$00,$E0,$00,$00,$18,$03,$00,$00  ; registro 217
    fcb $00,$00,$00,$A0,$00,$00,$02,$40,$00,$00  ; registro 218
    fcb $00,$00,$00,$E0,$00,$00,$02,$50,$00,$00  ; registro 219
    fcb $00,$00,$00,$A0,$00,$00,$0B,$80,$00,$00  ; registro 220
    fcb $00,$00,$00,$E0,$00,$00,$8B,$80,$00,$00  ; registro 221
    fcb $00,$00,$00,$A0,$00,$00,$00,$00,$00,$00  ; registro 222
    fcb $00,$00,$00,$E0,$00,$00,$80,$00,$00,$00  ; registro 223
    fcb $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; registro 224
    fcb $00,$00,$00,$E0,$04,$00,$02,$00,$00,$00  ; registro 225
    fcb $00,$00,$00,$A0,$00,$00,$D6,$04,$00,$00  ; registro 226
    fcb $00,$00,$00,$E0,$00,$00,$56,$04,$00,$00  ; registro 227
    fcb $00,$00,$00,$80,$00,$00,$86,$0C,$00,$00  ; registro 228
    fcb $00,$00,$00,$C0,$00,$00,$06,$0C,$00,$00  ; registro 229
    fcb $00,$00,$00,$00,$00,$26,$09,$00,$00,$00  ; registro 230
    fcb $00,$00,$00,$00,$00,$39,$09,$00,$00,$00  ; registro 231
    fcb $00,$00,$00,$E0,$00,$80,$12,$00,$00,$00  ; registro 232
    fcb $00,$00,$00,$80,$00,$80,$EF,$08,$00,$00  ; registro 233
    fcb $00,$00,$0A,$00,$41,$00,$57,$00,$A6,$C6  ; registro 234
    fcb $76,$00,$13,$00,$E7,$00,$58,$00,$62,$82  ; registro 235
    fcb $3A,$00,$76,$00,$48,$00,$59,$40,$2A,$0A  ; registro 236
    fcb $21,$D1,$00,$00,$49,$00,$00,$00,$21,$D1  ; registro 237
    fcb $BC,$00,$AA,$E0,$8D,$00,$00,$00,$BC,$00  ; registro 238
    fcb $23,$53,$33,$01,$D6,$22,$5A,$00,$84,$93  ; registro 239
    fcb $00,$00,$0D,$00,$00,$00,$10,$00,$72,$A2  ; registro 240
    fcb $00,$00,$0F,$00,$74,$00,$01,$00,$82,$B2  ; registro 241
    fcb $07,$00,$00,$0F,$24,$34,$5B,$00,$84,$AC  ; registro 242
    fcb $79,$A9,$00,$0F,$57,$00,$01,$00,$79,$A9  ; registro 243
    fcb $6D,$9D,$00,$0F,$77,$00,$01,$00,$6D,$9D  ; registro 244
    fcb $71,$A1,$00,$0F,$57,$00,$01,$00,$71,$A1  ; registro 245
    fcb $76,$A6,$00,$0F,$77,$00,$01,$00,$76,$A6  ; registro 246
    fcb $73,$A3,$00,$0F,$57,$00,$01,$00,$73,$A3  ; registro 247
    fcb $7B,$AB,$00,$0F,$77,$00,$01,$00,$7B,$AB  ; registro 248
    fcb $74,$A4,$00,$0F,$57,$00,$01,$00,$74,$A4  ; registro 249
    fcb $77,$A7,$00,$0F,$77,$00,$01,$00,$77,$A7  ; registro 250
    fcb $7E,$AE,$00,$0F,$57,$00,$01,$00,$7E,$AE  ; registro 251
    fcb $7C,$AC,$00,$0F,$77,$00,$01,$00,$7C,$AC  ; registro 252
    fcb $7F,$AF,$00,$0F,$57,$00,$01,$00,$7F,$AF  ; registro 253
    fcb $22,$00,$DD,$0F,$7D,$00,$5C,$00,$22,$00  ; registro 254
    fcb $25,$00,$DD,$0F,$7D,$00,$5C,$00,$25,$00  ; registro 255
    fcb $28,$00,$DD,$0F,$7D,$00,$5C,$00,$28,$00  ; registro 256
    fcb $2A,$00,$DD,$0F,$7D,$00,$5C,$00,$2A,$00  ; registro 257
    fcb $00,$00,$00,$0F,$25,$00,$01,$00,$00,$00  ; registro 258
    fcb $00,$00,$03,$0F,$78,$0C,$5D,$50,$B2,$00  ; registro 259
    fcb $53,$8F,$00,$07,$00,$31,$5E,$04,$64,$8C  ; registro 260
    fcb $6C,$D4,$00,$00,$00,$00,$5F,$04,$4D,$FD  ; registro 261
    fcb $D6,$00,$00,$00,$00,$00,$60,$04,$04,$D6  ; registro 262
    fcb $51,$81,$0A,$00,$BA,$00,$8B,$80,$A4,$C5  ; registro 263
    fcb $24,$44,$DA,$00,$5B,$03,$00,$00,$B4,$00  ; registro 264
    fcb $9C,$00,$12,$00,$5C,$00,$61,$03,$7D,$00  ; registro 265
    fcb $5C,$9C,$00,$A0,$50,$00,$62,$0A,$00,$00  ; registro 266
    fcb $22,$82,$33,$01,$73,$00,$63,$00,$52,$B2  ; registro 267
    fcb $A4,$C4,$FE,$00,$CF,$00,$64,$00,$24,$44  ; registro 268
    fcb $74,$84,$1D,$ED,$4C,$80,$65,$00,$00,$00  ; registro 269
    fcb $23,$33,$33,$00,$08,$02,$66,$00,$A3,$B3  ; registro 270
    fcb $2A,$AA,$30,$00,$52,$00,$67,$00,$2A,$AA  ; registro 271
    fcb $28,$A8,$30,$00,$72,$00,$67,$00,$28,$A8  ; registro 272
    fcb $25,$A5,$30,$00,$52,$00,$67,$00,$25,$A5  ; registro 273
    fcb $22,$A2,$30,$00,$72,$00,$67,$00,$22,$A2  ; registro 274
    fcb $2F,$AF,$30,$01,$5A,$00,$67,$00,$2F,$AF  ; registro 275
    fcb $2C,$AC,$30,$00,$7A,$00,$67,$00,$2C,$AC  ; registro 276
    fcb $21,$A1,$33,$00,$5A,$00,$67,$00,$21,$A1  ; registro 277
    fcb $27,$A7,$03,$02,$7A,$00,$67,$00,$27,$A7  ; registro 278
    fcb $44,$94,$33,$00,$54,$00,$68,$00,$44,$94  ; registro 279
    fcb $2B,$8B,$30,$00,$74,$00,$69,$00,$2B,$8B  ; registro 280
    fcb $53,$83,$30,$00,$54,$00,$6A,$00,$53,$83  ; registro 281
    fcb $26,$86,$33,$00,$74,$00,$6B,$00,$26,$86  ; registro 282
    fcb $A1,$D1,$33,$00,$56,$00,$6C,$00,$A1,$D1  ; registro 283
    fcb $2D,$CD,$03,$00,$76,$00,$6D,$00,$2D,$CD  ; registro 284
    fcb $29,$59,$30,$03,$56,$00,$6E,$00,$29,$59  ; registro 285
    fcb $52,$D2,$12,$00,$A8,$00,$02,$00,$52,$D2  ; registro 286
    fcb $55,$D5,$12,$00,$88,$00,$02,$00,$55,$D5  ; registro 287
    fcb $58,$D8,$12,$00,$A9,$00,$02,$00,$58,$D8  ; registro 288
    fcb $5A,$DA,$12,$00,$89,$00,$02,$00,$5A,$DA  ; registro 289
    fcb $39,$69,$21,$00,$4B,$00,$02,$00,$39,$69  ; registro 290
    fcb $4D,$CD,$12,$00,$C2,$00,$02,$00,$5D,$DD  ; registro 291
    fcb $51,$D1,$12,$00,$82,$00,$02,$00,$51,$D1  ; registro 292
    fcb $56,$D6,$12,$00,$61,$00,$02,$00,$56,$D6  ; registro 293
    fcb $53,$D3,$12,$00,$41,$00,$02,$00,$53,$D3  ; registro 294
    fcb $5B,$DB,$12,$00,$D4,$00,$02,$00,$5B,$DB  ; registro 295
    fcb $54,$D4,$12,$00,$94,$00,$02,$00,$54,$D4  ; registro 296
    fcb $57,$D7,$12,$00,$FB,$00,$02,$00,$57,$D7  ; registro 297
    fcb $5C,$9C,$21,$00,$5B,$00,$02,$00,$5C,$9C  ; registro 298
    fcb $5F,$DF,$12,$00,$5A,$00,$02,$00,$5F,$DF  ; registro 299
    fcb $00,$00,$00,$C0,$7F,$00,$02,$00,$00,$00  ; registro 300
    fcb $00,$00,$00,$81,$5F,$00,$82,$00,$00,$00  ; registro 301
    fcb $00,$00,$00,$C2,$7F,$00,$02,$00,$00,$00  ; registro 302
    fcb $00,$00,$00,$83,$5F,$00,$82,$00,$00,$00  ; registro 303
    fcb $00,$00,$00,$C4,$7F,$00,$02,$00,$00,$00  ; registro 304
    fcb $00,$00,$00,$85,$5F,$00,$82,$00,$00,$00  ; registro 305
    fcb $00,$00,$00,$C6,$7F,$00,$02,$00,$00,$00  ; registro 306
    fcb $00,$00,$00,$87,$5F,$00,$82,$00,$00,$00  ; registro 307
    fcb $00,$00,$00,$C7,$BF,$00,$02,$00,$00,$00  ; registro 308
    fcb $00,$00,$00,$87,$DF,$00,$82,$00,$00,$00  ; registro 309
    fcb $D1,$00,$10,$C0,$7F,$00,$02,$00,$00,$00  ; registro 310
    fcb $00,$00,$00,$80,$5F,$00,$82,$08,$00,$00  ; registro 311
    fcb $71,$00,$00,$C7,$7F,$00,$02,$00,$00,$00  ; registro 312
    fcb $00,$00,$00,$A0,$07,$04,$12,$00,$00,$00  ; registro 313
fim_registros:
muros_peixe_089 equ registro_previa_zero+895 ; sala 89, byte 5 (bits 0 e 1)
peixe_rastejante_089 equ registro_previa_zero+898 ; sala 89, byte 8 (primeiro slot inferior)

; --- Perfis e máscaras de cenário ---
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

; --- kid_sg24.inc ---
; Gerado por python3 -m CoCo.port.gerar_kid_sg24.
; --- Índice do Kid K. Sador em terra e na corda ---
; Quadros 0–2 de caminhada e quadro 3 da corda, por direção.
; Cada pose enumera pares (repetições, índice) em kid_linhas.
kid_poses:
    fdb kid_direita_0
    fdb kid_direita_1
    fdb kid_direita_2
    fdb kid_direita_3
    fdb kid_esquerda_0
    fdb kid_esquerda_1
    fdb kid_esquerda_2
    fdb kid_esquerda_3
kid_direita_0:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$03,$04,$04,$04,$05,$08,$06
    fcb $04,$07,$00
kid_direita_1:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$03,$04,$04,$04,$05,$04,$08
    fcb $04,$09,$04,$0A,$00
kid_direita_2:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$03,$04,$04,$04,$05,$04,$0B
    fcb $04,$0C,$04,$0D,$00
kid_direita_3:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$0E,$04,$0F,$04,$05,$04,$10
    fcb $04,$11,$04,$12,$00
kid_esquerda_0:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$16,$04,$17,$04,$18,$08,$19
    fcb $04,$07,$00
kid_esquerda_1:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$16,$04,$17,$04,$18,$04,$10
    fcb $04,$1A,$04,$1B,$00
kid_esquerda_2:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$16,$04,$17,$04,$18,$04,$1C
    fcb $04,$0C,$04,$1D,$00
kid_esquerda_3:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$1E,$04,$1F,$04,$18,$04,$08
    fcb $04,$20,$04,$21,$00
; --- Linhas compiladas do Kid em terra e na corda ---
; FDB indexado pela pose. Cada rotina desenha uma linha SG24 em X.
; A rotina pode alterar A/B e flags. X permanece na mesma linha.
; Os rótulos repetidos apontam para código compartilhado.
kid_linhas:
    fdb kid_linhas_0,kid_linhas_1,kid_linhas_2,kid_linhas_3,kid_linhas_4,kid_linhas_5,kid_linhas_6,kid_linhas_7,kid_linhas_8,kid_linhas_9,kid_linhas_10,kid_linhas_11,kid_linhas_12,kid_linhas_13,kid_linhas_14,kid_linhas_15,kid_linhas_16,kid_linhas_17,kid_linhas_18,kid_linhas_19,kid_linhas_20,kid_linhas_21,kid_linhas_22,kid_linhas_23,kid_linhas_24,kid_linhas_25,kid_linhas_26,kid_linhas_27,kid_linhas_28,kid_linhas_29,kid_linhas_30,kid_linhas_31,kid_linhas_32,kid_linhas_33
; @sprites-compilados inicio kid_linhas
kid_linhas_0:
    ldd #$F5FF
    std ,x
    rts
kid_linhas_1:
    ldd #$C5CF
    std ,x
    rts
kid_linhas_2:
    ldd #$C5C5
    std ,x
    rts
kid_linhas_3:
    ldd #$C5CA
    std ,x
    rts
kid_linhas_4:
    ldd #$8F8A
    std 1,x
    rts
kid_linhas_5:
    lda #$8A
    sta 1,x
    rts
kid_linhas_6:
    lda #$BA
    sta 1,x
    rts
kid_linhas_7:
    lda #$BF
    sta 1,x
    rts
kid_linhas_8:
    ldd #$B5BF
    std ,x
    rts
kid_linhas_9:
    ldd #$BFB5
    std ,x
    rts
kid_linhas_10:
    ldd #$BAB5
    std ,x
    sta 2,x
    rts
kid_linhas_11:
    ldd #$BAB5
    std 1,x
    rts
kid_linhas_12:
    ldd #$BFBF
    std ,x
    sta 2,x
    rts
kid_linhas_13:
    lda #$BA
    sta ,x
    rts
kid_linhas_14:
    ldd #$C5CA
    std ,x
    lda #$85
    sta 2,x
    rts
kid_linhas_15:
    ldd #$8F8F
    std 1,x
    rts
kid_linhas_16:
    ldd #$BFBA
    std 1,x
    rts
kid_linhas_17:
    lda #$BA
    sta 2,x
    rts
kid_linhas_18:
    lda #$BF
    sta 2,x
    rts
kid_linhas_19:
    ldd #$FFFA
    std 1,x
    rts
kid_linhas_20:
    ldd #$CFCA
    std 1,x
    rts
kid_linhas_21:
    ldd #$CACA
    std 1,x
    rts
kid_linhas_22:
    ldd #$C5CA
    std 1,x
    rts
kid_linhas_23:
    ldd #$858F
    std ,x
    rts
kid_linhas_24:
    lda #$85
    sta 1,x
    rts
kid_linhas_25:
    lda #$B5
    sta 1,x
    rts
kid_linhas_26:
    ldd #$BABF
    std 1,x
    rts
kid_linhas_27:
    ldd #$B5BA
    std ,x
    sta 2,x
    rts
kid_linhas_28:
    ldd #$BAB5
    std ,x
    rts
kid_linhas_29:
    lda #$B5
    sta 2,x
    rts
kid_linhas_30:
    ldd #$8AC5
    std ,x
    lda #$CA
    sta 2,x
    rts
kid_linhas_31:
    ldd #$8F8F
    std ,x
    rts
kid_linhas_32:
    lda #$B5
    sta ,x
    rts
kid_linhas_33:
    lda #$BF
    sta ,x
    rts
; @sprites-compilados fim kid_linhas
; --- Índice do Kid com deslocamento de quatro pixels ---
; A pose usa kid_linhas_meio, inclusive quando reaproveita outro descritor.
kid_poses_meio:
    fdb kid_direita_0
    fdb kid_direita_1
    fdb kid_direita_2
    fdb kid_meio_esquerda_0
    fdb kid_meio_esquerda_1
    fdb kid_meio_esquerda_2
kid_meio_esquerda_0:
    fcb $02,$0E,$02,$0F,$03,$10,$01,$0F,$04,$11,$04,$12,$04,$13,$08,$14
    fcb $04,$07,$00
kid_meio_esquerda_1:
    fcb $02,$0E,$02,$0F,$03,$10,$01,$0F,$04,$11,$04,$12,$04,$13,$04,$15
    fcb $04,$16,$04,$17,$00
kid_meio_esquerda_2:
    fcb $02,$0E,$02,$0F,$03,$10,$01,$0F,$04,$11,$04,$12,$04,$13,$04,$18
    fcb $04,$0C,$04,$19,$00
; --- Linhas compiladas do Kid deslocado em quatro pixels ---
; FDB indexado pela pose. Cada rotina desenha uma linha SG24 em X.
; A rotina pode alterar A/B e flags. X permanece na mesma linha.
; Os rótulos repetidos apontam para código compartilhado.
kid_linhas_meio:
    fdb kid_linhas_19,kid_linhas_20,kid_linhas_21,kid_linhas_meio_3,kid_linhas_meio_4,kid_linhas_24,kid_linhas_25,kid_linhas_meio_7,kid_linhas_16,kid_linhas_meio_9,kid_linhas_meio_10,kid_linhas_meio_11,kid_linhas_meio_12,kid_linhas_32,kid_linhas_meio_14,kid_linhas_meio_15,kid_linhas_meio_16,kid_linhas_meio_17,kid_linhas_4,kid_linhas_meio_19,kid_linhas_17,kid_linhas_meio_21,kid_linhas_meio_22,kid_linhas_meio_23,kid_linhas_meio_24,kid_linhas_meio_25
; @sprites-compilados inicio kid_linhas_meio
kid_linhas_meio_3:
    lda #$CF
    sta 1,x
    rts
kid_linhas_meio_4:
    ldd #$858F
    std 1,x
    rts
kid_linhas_meio_7:
    ldd #$B5BA
    std 1,x
    rts
kid_linhas_meio_9:
    ldd #$B5BA
    std ,x
    lda #$BA
    sta 2,x
    rts
kid_linhas_meio_10:
    lda #$B5
    sta ,x
    lda #$BF
    sta 2,x
    rts
kid_linhas_meio_11:
    lda #$B5
    sta 1,x
    lda #$BA
    sta 3,x
    rts
kid_linhas_meio_12:
    ldd #$B5BF
    std ,x
    ldd #$BFBA
    std 2,x
    rts
kid_linhas_meio_14:
    ldd #$F5FF
    std 1,x
    rts
kid_linhas_meio_15:
    ldd #$C5CF
    std 1,x
    rts
kid_linhas_meio_16:
    ldd #$C5C5
    std 1,x
    rts
kid_linhas_meio_17:
    lda #$CF
    sta 2,x
    rts
kid_linhas_meio_19:
    lda #$8A
    sta 2,x
    rts
kid_linhas_meio_21:
    ldd #$B5BF
    std 1,x
    rts
kid_linhas_meio_22:
    ldd #$B5B5
    std 1,x
    lda #$BA
    sta 3,x
    rts
kid_linhas_meio_23:
    lda #$BF
    sta 1,x
    lda #$BA
    sta 3,x
    rts
kid_linhas_meio_24:
    lda #$B5
    sta ,x
    lda #$BA
    sta 2,x
    rts
kid_linhas_meio_25:
    lda #$BA
    sta 3,x
    rts
; @sprites-compilados fim kid_linhas_meio
kid_mascaras_colisao:
    fcb $1C,$1C,$1C,$1C,$14,$14,$14,$1C,$18,$18,$18,$18,$0E,$0E,$0E,$0E
    fcb $08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$0C,$0C,$0C,$0C
    fcb $1C,$1C,$1C,$1C,$14,$14,$14,$1C,$18,$18,$18,$18,$0E,$0E,$0E,$0E
    fcb $08,$08,$08,$08,$1C,$1C,$1C,$1C,$34,$34,$34,$34,$26,$26,$26,$26
    fcb $1C,$1C,$1C,$1C,$14,$14,$14,$1C,$18,$18,$18,$18,$0E,$0E,$0E,$0E
    fcb $08,$08,$08,$08,$09,$09,$09,$09,$3F,$3F,$3F,$3F,$20,$20,$20,$20
    fcb $1C,$1C,$1C,$1C,$14,$14,$14,$1C,$19,$19,$19,$19,$0F,$0F,$0F,$0F
    fcb $08,$08,$08,$08,$0E,$0E,$0E,$0E,$02,$02,$02,$02,$03,$03,$03,$03
    fcb $0E,$0E,$0E,$0E,$0A,$0A,$0A,$0E,$06,$06,$06,$06,$1C,$1C,$1C,$1C
    fcb $04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$0C,$0C,$0C,$0C
    fcb $0E,$0E,$0E,$0E,$0A,$0A,$0A,$0E,$06,$06,$06,$06,$1C,$1C,$1C,$1C
    fcb $04,$04,$04,$04,$0E,$0E,$0E,$0E,$0B,$0B,$0B,$0B,$19,$19,$19,$19
    fcb $0E,$0E,$0E,$0E,$0A,$0A,$0A,$0E,$06,$06,$06,$06,$1C,$1C,$1C,$1C
    fcb $04,$04,$04,$04,$24,$24,$24,$24,$3F,$3F,$3F,$3F,$01,$01,$01,$01
    fcb $0E,$0E,$0E,$0E,$0A,$0A,$0A,$0E,$26,$26,$26,$26,$3C,$3C,$3C,$3C
    fcb $04,$04,$04,$04,$1C,$1C,$1C,$1C,$10,$10,$10,$10,$30,$30,$30,$30
; --- Índice das poses dos tesouros ---
kid_tesouros_demo:
    fdb kid_tesouro_demo_1,kid_tesouro_demo_2,kid_tesouro_demo_3,kid_tesouro_demo_4,kid_tesouro_demo_5,kid_tesouro_demo_6,kid_tesouro_demo_7
; 01 · Moeda de prata · banco kid_tesouros_demo_linhas
kid_tesouro_demo_1:
    fcb $0C,$00,$02,$01,$02,$02,$02,$03,$02,$04,$01,$05,$01,$06,$02,$07
    fcb $01,$06,$01,$08,$01,$06,$01,$05,$02,$04,$02,$03,$02,$02,$02,$01
    fcb $00
; 02 · Saco de dinheiro · banco kid_tesouros_demo_linhas
kid_tesouro_demo_2:
    fcb $0B,$00,$01,$09,$01,$02,$01,$01,$03,$02,$04,$09,$02,$0A,$02,$0B
    fcb $02,$0A,$02,$0C,$02,$0A,$02,$09,$02,$02,$01,$01,$00
; 03 · Baú de joias · banco kid_tesouros_demo_linhas
kid_tesouro_demo_3:
    fcb $01,$0D,$03,$0E,$08,$0F,$0C,$10,$08,$0F,$04,$00,$00
; 04 · Moeda de ouro · banco kid_tesouros_demo_linhas
kid_tesouro_demo_4:
    fcb $0C,$00,$02,$11,$02,$12,$02,$13,$02,$14,$01,$15,$01,$16,$02,$17
    fcb $01,$16,$01,$18,$01,$16,$01,$15,$02,$14,$02,$13,$02,$12,$02,$11
    fcb $00
; 05 · Medalhão de brilhantes · banco kid_tesouros_demo_linhas
kid_tesouro_demo_5:
    fcb $0A,$00,$01,$05,$01,$14,$01,$02,$01,$12,$01,$02,$01,$19,$01,$09
    fcb $01,$19,$01,$04,$01,$14,$01,$0B,$01,$1A,$01,$04,$01,$14,$01,$0C
    fcb $01,$1B,$01,$04,$01,$14,$01,$09,$01,$19,$01,$09,$01,$12,$01,$02
    fcb $01,$12,$01,$04,$01,$15,$00
; 06 · Cédula valiosa · banco kid_tesouros_demo_linhas
kid_tesouro_demo_6:
    fcb $01,$1C,$01,$1D,$06,$1E,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$01,$1C
    fcb $01,$1D,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$06,$1E
    fcb $01,$1C,$01,$1D,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$03,$1E,$01,$1C
    fcb $00
; 07 · Arca preciosa · banco kid_tesouros_demo_linhas
kid_tesouro_demo_7:
    fcb $08,$00,$01,$11,$03,$12,$01,$14,$02,$1A,$01,$14,$02,$1B,$01,$14
    fcb $01,$19,$01,$14,$02,$1A,$01,$14,$02,$1B,$01,$14,$01,$19,$01,$14
    fcb $02,$1A,$01,$14,$02,$1B,$01,$14,$01,$19,$00
; --- Linhas compiladas dos tesouros ---
; FDB indexado pela pose. Cada rotina desenha uma linha SG24 em X.
; A rotina pode alterar A/B e flags. X permanece na mesma linha.
; Os rótulos repetidos apontam para código compartilhado.
kid_tesouros_demo_linhas:
    fdb kid_tesouros_demo_linhas_0,kid_linhas_meio_3,kid_tesouros_demo_linhas_2,kid_tesouros_demo_linhas_3,kid_tesouros_demo_linhas_4,kid_tesouros_demo_linhas_5,kid_tesouros_demo_linhas_6,kid_tesouros_demo_linhas_7,kid_tesouros_demo_linhas_8,kid_tesouros_demo_linhas_9,kid_tesouros_demo_linhas_10,kid_tesouros_demo_linhas_11,kid_tesouros_demo_linhas_12,kid_tesouros_demo_linhas_13,kid_tesouros_demo_linhas_14,kid_tesouros_demo_linhas_15,kid_tesouros_demo_linhas_16,kid_tesouros_demo_linhas_17,kid_tesouros_demo_linhas_18,kid_tesouros_demo_linhas_19,kid_tesouros_demo_linhas_20,kid_tesouros_demo_linhas_21,kid_tesouros_demo_linhas_22,kid_tesouros_demo_linhas_23,kid_tesouros_demo_linhas_24,kid_tesouros_demo_linhas_25,kid_tesouros_demo_linhas_26,kid_tesouros_demo_linhas_27,kid_tesouros_demo_linhas_28,kid_tesouros_demo_linhas_29,kid_tesouros_demo_linhas_30
; @sprites-compilados inicio kid_tesouros_demo_linhas
kid_tesouros_demo_linhas_0:
    rts
kid_tesouros_demo_linhas_2:
    ldd #$C5CF
    std ,x
    lda #$CA
    sta 2,x
    rts
kid_tesouros_demo_linhas_3:
    lda #$C5
    sta ,x
    lda #$CA
    sta 2,x
    rts
kid_tesouros_demo_linhas_4:
    lda #$CF
    sta ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_5:
    lda #$CA
    sta ,x
    lda #$C5
    sta 2,x
    rts
kid_tesouros_demo_linhas_6:
    ldd #$CACF
    std ,x
    lda #$C5
    sta 2,x
    rts
kid_tesouros_demo_linhas_7:
    ldd #$CACA
    std ,x
    lda #$C5
    sta 2,x
    rts
kid_tesouros_demo_linhas_8:
    ldd #$CAC5
    std ,x
    lda #$C5
    sta 2,x
    rts
kid_tesouros_demo_linhas_9:
    ldd #$CFCF
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_10:
    ldd #$CFC0
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_11:
    ldd #$CFC5
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_12:
    ldd #$CFCA
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_13:
    lda #$FF
    sta 1,x
    rts
kid_tesouros_demo_linhas_14:
    ldd #$F5FF
    std ,x
    lda #$FA
    sta 2,x
    rts
kid_tesouros_demo_linhas_15:
    ldd #$FFFF
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_16:
    ldd #$6464
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_17:
    lda #$9F
    sta 1,x
    rts
kid_tesouros_demo_linhas_18:
    ldd #$959F
    std ,x
    lda #$9A
    sta 2,x
    rts
kid_tesouros_demo_linhas_19:
    lda #$95
    sta ,x
    lda #$9A
    sta 2,x
    rts
kid_tesouros_demo_linhas_20:
    lda #$9F
    sta ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_21:
    lda #$9A
    sta ,x
    lda #$95
    sta 2,x
    rts
kid_tesouros_demo_linhas_22:
    ldd #$9A9F
    std ,x
    lda #$95
    sta 2,x
    rts
kid_tesouros_demo_linhas_23:
    ldd #$9A9A
    std ,x
    lda #$95
    sta 2,x
    rts
kid_tesouros_demo_linhas_24:
    ldd #$9A95
    std ,x
    lda #$95
    sta 2,x
    rts
kid_tesouros_demo_linhas_25:
    ldd #$9F9F
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_26:
    ldd #$9F95
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_27:
    ldd #$9F9A
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_28:
    ldd #$648F
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_29:
    ldd #$64DF
    std ,x
    sta 2,x
    rts
kid_tesouros_demo_linhas_30:
    lda #$64
    sta ,x
    sta 2,x
    rts
; @sprites-compilados fim kid_tesouros_demo_linhas
kid_tesouro_mascaras:
    fdb kid_tesouro_demo_1_mascara,kid_tesouro_demo_2_mascara,kid_tesouro_demo_3_mascara,kid_tesouro_demo_4_mascara,kid_tesouro_demo_5_mascara,kid_tesouro_demo_6_mascara,kid_tesouro_demo_7_mascara
kid_tesouro_demo_1_mascara:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$0C,$1E
    fcb $1E,$12,$12,$33,$33,$21,$2D,$29,$29,$2D,$25,$2D,$21,$33,$33,$12
    fcb $12,$1E,$1E,$0C,$0C
kid_tesouro_demo_2_mascara:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$3F,$1E,$0C,$1E
    fcb $1E,$1E,$3F,$3F,$3F,$3F,$33,$33,$37,$37,$33,$33,$3B,$3B,$33,$33
    fcb $3F,$3F,$1E,$1E,$0C
kid_tesouro_demo_3_mascara:
    fcb $28,$00,$00,$00,$00,$0C,$1E,$1E,$1E,$3F,$3F,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$3F,$3F,$3F,$3F,$00,$00,$00,$00
kid_tesouro_demo_4_mascara:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$0C,$1E
    fcb $1E,$12,$12,$33,$33,$21,$2D,$29,$29,$2D,$25,$2D,$21,$33,$33,$12
    fcb $12,$1E,$1E,$0C,$0C
kid_tesouro_demo_5_mascara:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$21,$33,$1E,$1E,$1E
    fcb $3F,$3F,$3F,$33,$33,$37,$37,$33,$33,$3B,$3B,$33,$33,$3F,$3F,$3F
    fcb $1E,$1E,$1E,$33,$21
kid_tesouro_demo_6_mascara:
    fcb $24,$3F,$3F,$33,$33,$33,$33,$33,$33,$3F,$3F,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$3F,$3F,$3F,$3F,$33,$33,$33,$33,$33,$33,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$33,$33,$33,$3F
kid_tesouro_demo_7_mascara:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$1E,$1E,$1E,$33,$37,$37
    fcb $33,$3B,$3B,$33,$3F,$33,$37,$37,$33,$3B,$3B,$33,$3F,$33,$37,$37
    fcb $33,$3B,$3B,$33,$3F
; --- Índice do jacaré do lago e da aranha gigante ---
; Cada entrada guarda pares (repetições, índice) em animais_linhas_compiladas.
; A tabela tem dois ponteiros por índice, para linhas de vídeo pares e ímpares.
jacare_lago_fechado:
    fcb $08,$00,$01,$01,$03,$02,$01,$03,$02,$04,$01,$05,$04,$06,$03,$07
    fcb $01,$08,$01,$09,$02,$0A,$01,$0B,$04,$00,$00
jacare_lago_aberto:
    fcb $04,$00,$01,$0C,$03,$0D,$01,$0E,$02,$0F,$01,$10,$03,$11,$01,$12
    fcb $04,$13,$01,$14,$02,$15,$01,$16,$03,$17,$01,$18,$04,$00,$00
aranha_pose_fechada:
    fcb $08,$19,$08,$1A,$01,$1B,$02,$1C,$02,$1D,$02,$1E,$01,$1F,$01,$20
    fcb $02,$21,$01,$22,$03,$23,$01,$24,$04,$25,$01,$26,$03,$27,$01,$22
    fcb $02,$21,$01,$20,$01,$28,$02,$29,$05,$2A,$01,$2B,$03,$2C,$00
aranha_pose_aberta:
    fcb $08,$19,$08,$1A,$01,$1B,$02,$1C,$02,$1D,$02,$1E,$01,$1F,$01,$20
    fcb $02,$21,$01,$22,$03,$23,$01,$24,$04,$25,$01,$26,$03,$27,$01,$22
    fcb $02,$21,$01,$20,$01,$28,$02,$29,$02,$2A,$02,$2D,$01,$2E,$04,$2F
    fcb $00
kid_aranha_mascara_fechada:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$44,$44,$44,$44,$44,$44,$44,$44
    fcb $C6,$E6,$E6,$A6,$A6,$AE,$AE,$AA,$BA,$FA,$FA,$7A,$7E,$7E,$7E,$7C
    fcb $38,$38,$38,$38,$7C,$7E,$7E,$7E,$7A,$FA,$FA,$BA,$AA,$AE,$AE,$A6
    fcb $A6,$A6,$A6,$A6,$24,$2C,$2C,$2C
kid_aranha_mascara_fechada_fim:
kid_aranha_mascara_aberta:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$44,$44,$44,$44,$44,$44,$44,$44
    fcb $C6,$E6,$E6,$A6,$A6,$AE,$AE,$AA,$BA,$FA,$FA,$7A,$7E,$7E,$7E,$7C
    fcb $38,$38,$38,$38,$7C,$7E,$7E,$7E,$7A,$FA,$FA,$BA,$AA,$AE,$AE,$A6
    fcb $A6,$E6,$E6,$C6,$44,$44,$44,$44
kid_aranha_mascara_aberta_fim:
; --- Índice dos quadros do giro de morte do Kid ---
; A pose usa kid_linhas_morte. Os quatro quadros seguem por direção.
kid_poses_morte:
    fdb kid_morte_direita_0
    fdb kid_morte_direita_1
    fdb kid_morte_direita_2
    fdb kid_morte_direita_3
    fdb kid_morte_esquerda_0
    fdb kid_morte_esquerda_1
    fdb kid_morte_esquerda_2
    fdb kid_morte_esquerda_3
kid_morte_direita_0:
    fcb $02,$00,$02,$01,$01,$02,$03,$01,$04,$03,$04,$04,$04,$05,$04,$06
    fcb $04,$07,$04,$08,$00
kid_morte_direita_1:
    fcb $04,$09,$04,$0A,$03,$0B,$01,$0C,$04,$0D,$04,$0E,$04,$0F,$08,$10
    fcb $00
kid_morte_direita_2:
    fcb $04,$11,$04,$07,$04,$12,$04,$13,$04,$14,$04,$15,$03,$16,$01,$17
    fcb $02,$16,$02,$18,$00
kid_morte_direita_3:
    fcb $04,$19,$04,$1A,$04,$1B,$01,$1C,$03,$1D,$04,$1E,$04,$1F,$08,$10
    fcb $00
kid_morte_esquerda_0:
    fcb $02,$20,$02,$21,$01,$22,$03,$21,$04,$23,$04,$24,$04,$25,$04,$06
    fcb $04,$26,$04,$27,$00
kid_morte_esquerda_1:
    fcb $04,$1F,$04,$1E,$03,$1D,$01,$1C,$04,$1B,$04,$1A,$04,$19,$08,$10
    fcb $00
kid_morte_esquerda_2:
    fcb $04,$28,$04,$26,$04,$29,$04,$2A,$04,$2B,$04,$15,$03,$2C,$01,$2D
    fcb $02,$2C,$02,$2E,$00
kid_morte_esquerda_3:
    fcb $04,$0F,$04,$0E,$04,$0D,$01,$0C,$03,$0B,$04,$0A,$04,$09,$08,$10
    fcb $00
; --- Linhas compiladas do giro de morte ---
; FDB indexado pela pose. Cada rotina desenha uma linha SG24 em X.
; A rotina pode alterar A/B e flags. X permanece na mesma linha.
; Os rótulos repetidos apontam para código compartilhado.
kid_linhas_morte:
    fdb kid_linhas_0,kid_linhas_1,kid_linhas_2,kid_linhas_3,kid_linhas_4,kid_linhas_5,kid_linhas_11,kid_linhas_12,kid_linhas_13,kid_linhas_33,kid_linhas_morte_10,kid_linhas_morte_11,kid_linhas_morte_12,kid_linhas_morte_13,kid_linhas_morte_14,kid_linhas_morte_15,kid_tesouros_demo_linhas_0,kid_linhas_29,kid_linhas_28,kid_linhas_24,kid_linhas_23,kid_linhas_22,kid_linhas_20,kid_linhas_21,kid_linhas_19,kid_linhas_morte_25,kid_linhas_morte_26,kid_linhas_morte_27,kid_linhas_morte_28,kid_linhas_morte_29,kid_linhas_morte_30,kid_linhas_morte_31,kid_linhas_morte_32,kid_linhas_morte_33,kid_linhas_morte_34,kid_linhas_morte_35,kid_linhas_meio_4,kid_linhas_morte_37,kid_linhas_morte_38,kid_linhas_morte_39,kid_linhas_6,kid_linhas_morte_41,kid_linhas_meio_19,kid_linhas_morte_43,kid_linhas_meio_15,kid_linhas_meio_16,kid_linhas_meio_14
; @sprites-compilados inicio kid_linhas_morte
kid_linhas_morte_10:
    lda #$B5
    sta ,x
    ldd #$85CF
    std 2,x
    rts
kid_linhas_morte_11:
    ldd #$B5BF
    std ,x
    ldd #$8FCF
    std 2,x
    rts
kid_linhas_morte_12:
    ldd #$B5BF
    std ,x
    ldd #$8FC5
    std 2,x
    rts
kid_linhas_morte_13:
    lda #$B5
    sta ,x
    ldd #$8ACF
    std 2,x
    rts
kid_linhas_morte_14:
    lda #$B5
    sta ,x
    lda #$8A
    sta 2,x
    rts
kid_linhas_morte_15:
    ldd #$B5BA
    std ,x
    rts
kid_linhas_morte_25:
    ldd #$B5BA
    std 2,x
    rts
kid_linhas_morte_26:
    lda #$85
    sta 1,x
    lda #$BA
    sta 3,x
    rts
kid_linhas_morte_27:
    ldd #$CF85
    std ,x
    lda #$BA
    sta 3,x
    rts
kid_linhas_morte_28:
    ldd #$CA8F
    std ,x
    ldd #$BFBA
    std 2,x
    rts
kid_linhas_morte_29:
    ldd #$CF8F
    std ,x
    ldd #$BFBA
    std 2,x
    rts
kid_linhas_morte_30:
    ldd #$CF8A
    std ,x
    lda #$BA
    sta 3,x
    rts
kid_linhas_morte_31:
    lda #$BF
    sta 3,x
    rts
kid_linhas_morte_32:
    ldd #$FFFA
    std 2,x
    rts
kid_linhas_morte_33:
    ldd #$CFCA
    std 2,x
    rts
kid_linhas_morte_34:
    ldd #$CACA
    std 2,x
    rts
kid_linhas_morte_35:
    ldd #$C5CA
    std 2,x
    rts
kid_linhas_morte_37:
    lda #$85
    sta 2,x
    rts
kid_linhas_morte_38:
    ldd #$BFBF
    std 1,x
    sta 3,x
    rts
kid_linhas_morte_39:
    lda #$B5
    sta 3,x
    rts
kid_linhas_morte_41:
    ldd #$BAB5
    std 2,x
    rts
kid_linhas_morte_43:
    ldd #$8F8A
    std 2,x
    rts
; @sprites-compilados fim kid_linhas_morte
kid_glifo_morte:
    fcb $CF,$CF,$CF,$CF,$CA,$CF,$CF,$CF
kid_fim_faixas:
    fcb 1,22
    fdb 3589,kid_fim_pixels_1
    fcb 2,26
    fdb 3971,kid_fim_pixels_2
    fcb 2,28
    fdb 4354,kid_fim_pixels_3
    fcb 3,22
    fdb 4741,kid_fim_pixels_4
    fcb 3,20
    fdb 5126,kid_fim_pixels_5
    fcb 0
kid_fim_pixels_1:
    fcb $9F,$9A,$9F,$9A,$9A,$9A,$90,$90,$9F,$90,$9F,$9A,$90,$90,$9F,$9A
    fcb $9F,$9A,$9F,$9A,$9F,$9A,$9A,$90,$95,$90,$9F,$9A,$90,$90,$9A,$9A
    fcb $9A,$90,$90,$90,$90,$9A,$9A,$9A,$9A,$90,$9A,$9A,$9F,$90,$95,$90
    fcb $9F,$9A,$90,$90,$9A,$9A,$9F,$90,$90,$90,$90,$9A,$9A,$9A,$9A,$9A
    fcb $9A,$9A,$9A,$90,$95,$90,$9A,$9A,$90,$90,$9A,$9A,$9A,$90,$90,$90
    fcb $9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$90,$9F,$9A,$9A,$9A,$90,$90
    fcb $9F,$90,$9F,$9A,$90,$90,$9F,$9A,$9F,$9A,$9F,$9A,$9F,$9A
kid_fim_pixels_2:
    fcb $9F,$90,$9F,$90,$9F,$9A,$9F,$9A,$9F,$9A,$9F,$9A,$9F,$9A,$9F,$90
    fcb $9F,$9A,$90,$90,$9A,$9A,$9A,$9A,$95,$90,$9A,$9A,$9A,$9A,$9A,$90
    fcb $9A,$90,$9A,$90,$95,$90,$9A,$9A,$9A,$9A,$9A,$90,$90,$90,$9A,$9A
    fcb $9F,$9A,$9A,$9A,$9F,$90,$9F,$90,$9F,$90,$9F,$9A,$9F,$9A,$95,$90
    fcb $9A,$9A,$9A,$9A,$9F,$90,$90,$90,$9A,$9A,$9F,$9A,$9F,$9A,$9A,$90
    fcb $9A,$9A,$9A,$90,$90,$9A,$90,$9A,$95,$90,$9A,$9A,$9A,$9A,$9A,$90
    fcb $90,$90,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$90,$9A,$9A,$9F,$9A,$9F,$9A
    fcb $9F,$9A,$9F,$9A,$9F,$9A,$9A,$9A,$9F,$9A,$90,$90,$9F,$9A,$9A,$9A
    fcb $9A,$9A
kid_fim_pixels_3:
    fcb $9F,$9A,$9F,$9A,$9F,$9A,$9A,$90,$95,$90,$90,$90,$9F,$90,$90,$9A
    fcb $90,$90,$9F,$9A,$9F,$9A,$9F,$9A,$95,$90,$9F,$90,$95,$90,$9A,$90
    fcb $9A,$90,$9A,$90,$9A,$9A,$90,$90,$9A,$9A,$90,$9A,$90,$90,$90,$9A
    fcb $9A,$9A,$9A,$90,$9A,$9A,$9A,$9A,$95,$90,$9F,$90,$9A,$90,$9A,$90
    fcb $9F,$9A,$90,$90,$9F,$90,$95,$90,$90,$90,$90,$9A,$9A,$9A,$9A,$9A
    fcb $9F,$9A,$9F,$90,$95,$90,$9A,$90,$9A,$90,$9A,$90,$9A,$9A,$90,$90
    fcb $9A,$90,$9A,$90,$90,$90,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A
    fcb $95,$90,$9F,$9A,$9F,$9A,$9F,$9A,$9A,$9A,$90,$90,$9A,$90,$9A,$90
    fcb $90,$90,$9F,$9A,$9F,$9A,$9F,$9A,$9A,$9A,$9A,$9A
kid_fim_pixels_4:
    fcb $9F,$9A,$9A,$9A,$90,$90,$9A,$9A,$9F,$9A,$9A,$9A,$90,$90,$9F,$90
    fcb $95,$90,$9F,$90,$95,$90,$9A,$9A,$9A,$9A,$90,$90,$9A,$9A,$95,$90
    fcb $9A,$9A,$90,$90,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A
    fcb $90,$90,$90,$90,$95,$90,$90,$90,$90,$90,$9F,$90,$9F,$9A,$9F,$90
    fcb $9F,$9A,$9A,$9A,$9A,$9A,$90,$90,$90,$90,$95,$90,$90,$90,$90,$90
    fcb $9A,$90,$9A,$9A,$9A,$9A,$9A,$9A,$9F,$9A,$9F,$9A,$90,$90,$90,$90
    fcb $9F,$9A,$90,$90,$90,$90,$9A,$90,$9A,$9A,$9A,$9A,$9A,$9A
kid_fim_pixels_5:
    fcb $9F,$9A,$9F,$90,$9F,$9A,$9F,$9A,$9F,$90,$9A,$9A,$9F,$9A,$9F,$9A
    fcb $9F,$9A,$9F,$9A,$95,$90,$9A,$9A,$9A,$90,$95,$90,$9A,$9A,$9A,$9A
    fcb $9A,$90,$9A,$9A,$9A,$90,$9A,$90,$95,$90,$9A,$9A,$9F,$9A,$95,$90
    fcb $9F,$90,$9A,$9A,$9A,$90,$9A,$9A,$9F,$90,$9F,$9A,$95,$90,$9A,$9A
    fcb $90,$9A,$95,$90,$9A,$9A,$9A,$9A,$9A,$90,$9A,$9A,$9A,$90,$90,$9A
    fcb $9F,$9A,$9A,$9A,$9F,$9A,$95,$90,$9A,$9A,$9F,$9A,$9F,$9A,$9F,$9A
    fcb $9F,$9A,$9F,$9A
kid_texto_ajuda:
    fcb $13,$05,$14,$01,$13,$20,$05,$13,$11,$2F,$04,$09,$12,$20,$20,$01
    fcb $0E,$04,$01,$12,$20,$20,$20,$20,$05,$13,$10,$01,$03,$0F,$20,$20
    fcb $10,$15,$0C,$01,$12,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $13,$05,$14,$01,$20,$02,$01,$09,$18,$0F,$20,$20,$13,$0F,$0C,$14
    fcb $01,$12,$20,$03,$0F,$12,$04,$01,$10,$12,$05,$13,$13,$09,$0F,$0E
    fcb $05,$20,$15,$0D,$01,$20,$14,$05,$03,$0C,$01,$20,$20,$20,$20,$20
; --- caveira_sg24.inc ---
; Perfil SG24. Os seis bits altos indicam os bytes que mudam.
; Os dois bits baixos guardam a altura do grupo. Se zero, leia a altura
; no byte seguinte. Cada bit do perfil cobre um traco de 4 x 1.
forma_caveira:
    fcb $0F,$7F,$C0,$05,$E0,$E9,$0F,$FF,$F0,$FF,$A5,$1F,$F8,$F0,$F1,$30
    fcb $00,$0C,$01,$A1,$20,$04,$B5,$60,$06,$03,$F8,$A1,$40,$02,$12,$07
    fcb $05,$FC,$B1,$C0,$03,$0F,$A3,$80,$01,$13,$1F,$14,$04,$19,$FE,$10
    fcb $04,$18,$0D,$7F,$FF,$13,$38,$08,$04,$3F,$11,$3C,$10,$06,$7C,$11
    fcb $3C,$11,$3E,$1B,$1E,$7F,$18,$05,$0F,$FF,$04,$04,$FE,$11,$1F,$A1
    fcb $C0,$03,$A2,$40,$02,$12,$3F,$A1,$60,$06,$BD,$20,$04,$2A,$BF,$FC
    fcb $A1,$30,$0C,$E1,$1F,$FF,$F8,$A1,$0F,$F0,$ED,$00,$00,$60,$AF,$F8
    fcb $22,$30,$21,$18,$1E,$00,$0F,$E0,$21,$0C,$05,$C0,$21,$06,$05,$80
    fcb $05,$00,$22,$03,$21,$01,$20,$0B,$00,$08,$08,$0E,$0B,$1E,$18,$04
    fcb $2A,$BC,$08,$04,$FC,$1B,$7F,$F0,$0A,$E0,$09,$C0,$0A,$80,$FF
texto_caveira:
    fcb $46,$49,$4D,$60,$60,$44,$4F,$60,$4A,$4F,$47,$4F
texto_balao_final:
    fcb $20,$10,$01,$12,$01,$02,$05,$0E,$13,$2C  ;  PARABENS,
    fcb $20,$03,$08,$05,$07,$01,$13,$14,$05,$13  ; CHEGASTES
    fcb $01,$0F,$20,$06,$09,$0D,$20,$04,$0F,$20  ; AO FIM DO
    fcb $20,$20,$0A,$0F,$07,$0F,$21,$20,$20,$20  ; JOGO!

; --- topos_sg24.inc ---
; Banco SG24 gerado dos PNGs de CoCo/sg24/criaturas/ceu.
; Rotina sky_draw de CoCo/demo/topos.inc, com variaveis na area do programa.
; A = atributo (bits 4-0: padrao, bit 5: variante). X = destino.
; Escreve 40 linhas de 32 bytes. Avanca X. Altera A, B, Y, U e CC.
desenhar_topo_sg24:
              tfr a,b
              anda #$1F
              sta topo_sg24_pattern
              andb #$20
              stb topo_sg24_variant
              lda #40
              ldb topo_sg24_pattern
              mul
              ldy #topo_sg24_masks
              leay d,y
              sty topo_sg24_bitmap
              lda #18
              ldb topo_sg24_pattern
              mul
              ldy #topo_sg24_palettes
              leay d,y
              tst topo_sg24_variant
              beq topo_sg24_palette_ok
              leay 9,y
topo_sg24_palette_ok:
              lda ,y+
              sta topo_sg24_clear
              sty topo_sg24_ink
              clr topo_sg24_scan
topo_sg24_line:
              ldy topo_sg24_bitmap
              ldb topo_sg24_scan
              andb #$FC        ; quatro bytes de mascara por quatro linhas
              leau b,y
              ldy topo_sg24_ink
              ldb topo_sg24_scan
              andb #7
              ldb b,y
              lda topo_sg24_clear
              pshs a,b
              lda #4
              sta topo_sg24_bytes
topo_sg24_mask_byte:
              lda ,u+
              orcc #1           ; sentinela: encerra após os oito bits da máscara
              rola
topo_sg24_pixel:
              bcc topo_sg24_background
              ldb 1,s
              bra topo_sg24_pixel_ok
topo_sg24_background:
              ldb ,s
topo_sg24_pixel_ok:
              stb ,x+
              lsla
              bne topo_sg24_pixel
              dec topo_sg24_bytes
              bne topo_sg24_mask_byte
              leas 2,s
              inc topo_sg24_scan
              lda topo_sg24_scan
              cmpa #40
              bne topo_sg24_line
              rts

topo_sg24_pattern:
    fcb 0
topo_sg24_variant:
    fcb 0
topo_sg24_bitmap:
    fdb 0
topo_sg24_ink:
    fdb 0
topo_sg24_clear:
    fcb 0
topo_sg24_scan:
    fcb 0
topo_sg24_bytes:
    fcb 0

topo_sg24_masks:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$88,$21,$10
    fcb $08,$88,$21,$B0,$18,$DC,$31,$F8,$19,$DC,$79,$F8,$1D,$FC,$79,$F8
    fcb $3F,$FE,$7B,$FE,$3F,$FE,$FF,$FE,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$80,$84,$00,$81,$80,$86,$00,$81,$81,$C7,$01
    fcb $83,$83,$C7,$83,$C7,$C3,$E7,$C7,$CF,$E3,$E7,$CF,$EF,$F3,$F7,$DF
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$80,$01,$00
    fcb $01,$80,$01,$80,$03,$E0,$07,$C0,$07,$E0,$07,$E0,$0F,$F8,$1F,$F0
    fcb $1F,$F8,$1F,$F8,$3F,$FE,$7F,$FC,$FF,$FF,$FF,$FF,$FF,$FC,$FF,$FF
    fcb $CF,$FC,$FF,$F3,$CF,$FC,$3F,$F3,$CC,$F0,$33,$F0,$CC,$F0,$33,$F0
    fcb $C0,$F0,$03,$30,$C0,$C0,$03,$30,$C0,$C0,$03,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$0C,$01,$80,$00,$1E,$07,$C0,$10,$3F,$0F,$E0,$3C
    fcb $7E,$1F,$F0,$7E,$1C,$7F,$FC,$FF,$00,$3F,$FC,$7E,$00,$0F,$C0,$1C
    fcb $00,$03,$00,$08,$00,$00,$00,$00,$FF,$FF,$FF,$FF,$E1,$87,$E1,$87
    fcb $40,$02,$40,$02,$4C,$32,$4C,$32,$66,$66,$66,$66,$22,$44,$22,$44
    fcb $22,$44,$22,$44,$36,$6C,$36,$6C,$1C,$38,$1C,$38,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$01,$80,$00,$30,$03,$E0,$C0,$78,$07,$F1,$E1,$FC
    fcb $01,$E1,$F8,$F0,$10,$83,$FC,$60,$3C,$0F,$F8,$00,$78,$07,$E0,$00
    fcb $10,$01,$80,$00,$00,$00,$00,$00,$FF,$FF,$FF,$FF,$8E,$31,$C6,$38
    fcb $04,$00,$80,$10,$15,$02,$A0,$54,$75,$CE,$B9,$D7,$44,$48,$89,$11
    fcb $64,$CC,$99,$93,$35,$86,$B0,$D6,$1F,$03,$E0,$7C,$00,$00,$00,$00
    fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$BF,$77,$DD,$D7,$96,$23,$88,$82
    fcb $92,$01,$08,$82,$92,$01,$08,$82,$82,$01,$00,$80,$82,$01,$00,$80
    fcb $02,$01,$00,$80,$00,$00,$00,$00,$FF,$FF,$FF,$FF,$AE,$BF,$5D,$55
    fcb $FB,$E9,$F7,$FF,$6A,$B9,$55,$52,$3B,$E9,$F7,$F3,$2A,$B9,$D5,$43
    fcb $3B,$E0,$77,$C0,$32,$A0,$75,$40,$03,$E0,$07,$C0,$00,$00,$00,$00
    fcb $FF,$FF,$FF,$FF,$7D,$57,$D5,$7C,$55,$F5,$5F,$54,$7D,$F7,$DF,$7C
    fcb $38,$A3,$8A,$38,$28,$E2,$8E,$28,$38,$E3,$8E,$38,$10,$41,$04,$10
    fcb $10,$41,$04,$10,$10,$41,$04,$10,$FF,$FF,$FF,$FF,$38,$43,$84,$38
    fcb $10,$E1,$0E,$10,$11,$F1,$1F,$10,$39,$53,$95,$38,$7D,$17,$D1,$7C
    fcb $54,$05,$40,$54,$54,$05,$40,$54,$44,$04,$40,$44,$00,$00,$00,$00
    fcb $FF,$FF,$FF,$FF,$FC,$5C,$ED,$FF,$EC,$0C,$C5,$11,$C6,$06,$41,$19
    fcb $87,$02,$71,$3D,$85,$A0,$63,$09,$B4,$F0,$E7,$83,$E0,$C0,$CD,$C0
    fcb $C0,$81,$89,$F0,$00,$00,$00,$00,$FF,$FF,$FF,$FF,$03,$C0,$03,$C0
    fcb $01,$80,$01,$80,$45,$A2,$45,$A2,$55,$AA,$55,$AA,$7D,$BE,$7D,$BE
    fcb $11,$88,$11,$88,$19,$98,$19,$98,$0F,$F0,$0F,$F0,$00,$00,$00,$00
    fcb $00,$03,$C0,$00,$00,$3F,$FC,$00,$03,$FF,$FF,$C0,$1F,$F9,$FF,$F8
    fcb $7F,$E7,$FF,$FE,$1F,$FF,$FF,$F8,$03,$FF,$FF,$C0,$00,$3F,$FC,$00
    fcb $00,$03,$C0,$00,$00,$00,$00,$00,$03,$0C,$00,$80,$07,$9E,$11,$C6
    fcb $21,$3F,$38,$8F,$70,$0C,$7C,$06,$20,$C0,$38,$20,$01,$E1,$10,$F0
    fcb $C7,$F7,$81,$F9,$F3,$E3,$C8,$F3,$E1,$81,$9C,$60,$00,$00,$08,$00
    fcb $FF,$FF,$FF,$FF,$84,$21,$08,$43,$1F,$07,$C1,$F0,$35,$8D,$63,$58
    fcb $64,$D9,$36,$4C,$4E,$53,$94,$E4,$64,$D9,$36,$4C,$20,$88,$22,$08
    fcb $31,$8C,$63,$18,$1B,$06,$C1,$B0,$29,$4A,$52,$95,$FF,$FF,$FF,$FF
    fcb $D6,$B5,$AD,$6A,$D6,$B5,$AD,$6A,$D6,$B5,$AD,$6A,$D6,$B5,$AD,$6A
    fcb $D6,$B5,$AD,$6A,$D6,$B5,$AD,$6A,$D6,$B5,$AD,$6A,$00,$00,$00,$00
    fcb $FF,$FF,$FF,$FF,$40,$28,$05,$00,$5F,$AB,$F5,$7E,$50,$AA,$15,$42
    fcb $56,$AA,$D5,$5A,$52,$AA,$55,$4A,$5E,$AB,$D5,$7A,$40,$A8,$15,$02
    fcb $7F,$AF,$F5,$FE,$00,$00,$00,$00,$FF,$FF,$FF,$FF,$0E,$03,$80,$E0
    fcb $1B,$06,$C1,$B0,$31,$8C,$63,$18,$60,$D8,$36,$0C,$31,$8C,$63,$18
    fcb $1B,$06,$C1,$B0,$0E,$03,$80,$E0,$04,$01,$00,$40,$00,$00,$00,$00
    fcb $FF,$FF,$FF,$FF,$49,$24,$92,$49,$49,$24,$92,$49,$FF,$FF,$FF,$FF
    fcb $92,$49,$24,$92,$92,$49,$24,$92,$FF,$FF,$FF,$FF,$24,$92,$49,$24
    fcb $24,$92,$49,$24,$FF,$FF,$FF,$FF,$88,$22,$88,$22,$88,$22,$88,$22
    fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$88,$22,$88,$22,$88,$22,$88,$22
    fcb $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$EE,$EE,$EE,$EE,$00,$00,$00,$00
    fcb $07,$83,$C1,$E0,$0C,$C6,$63,$30,$98,$6C,$36,$19,$D8,$6C,$36,$1B
    fcb $F3,$39,$9C,$CF,$F3,$39,$9C,$CF,$D8,$6C,$36,$1B,$98,$6C,$36,$19
    fcb $0C,$C6,$63,$30,$07,$83,$C1,$E0,$00,$01,$0C,$0C,$13,$54,$21,$61
    fcb $40,$08,$82,$10,$8C,$41,$08,$85,$20,$90,$30,$20,$91,$04,$82,$92
    fcb $04,$62,$18,$04,$40,$08,$40,$40,$36,$90,$05,$9A,$80,$43,$28,$00
    fcb $FF,$FF,$FF,$FF,$D0,$90,$B0,$90,$F0,$F0,$F0,$F0,$B0,$90,$D0,$90
    fcb $F0,$F0,$F0,$F0,$D0,$90,$B0,$90,$F0,$F0,$F0,$F0,$B0,$90,$D0,$90
    fcb $F0,$F0,$F0,$F0,$00,$00,$00,$00,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC
    fcb $33,$33,$33,$33,$33,$33,$33,$33,$33,$33,$33,$33,$33,$33,$33,$33
    fcb $CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$CC
    fcb $7B,$DF,$FB,$DE,$42,$10,$08,$42,$DE,$F7,$EF,$7B,$10,$84,$21,$08
    fcb $F7,$BD,$BD,$EF,$84,$21,$84,$21,$BD,$EF,$F7,$BD,$21,$08,$10,$84
    fcb $EF,$7B,$DE,$F7,$00,$00,$00,$00,$FF,$F8,$FF,$FF,$FF,$8A,$8F,$FF
    fcb $F8,$AA,$A8,$FF,$8A,$AA,$AA,$8F,$2A,$AA,$AA,$A8,$E2,$AA,$AA,$A3
    fcb $FE,$2A,$AA,$3F,$FF,$E2,$A3,$FF,$FF,$FE,$3F,$FF,$FF,$FF,$FF,$FF
    fcb $00,$00,$00,$00,$FE,$FE,$FE,$FE,$82,$82,$82,$82,$82,$82,$82,$82
    fcb $EE,$EE,$EE,$EE,$EE,$EE,$EE,$EE,$28,$28,$28,$28,$28,$28,$28,$28
    fcb $EF,$EF,$EF,$EF,$00,$00,$00,$00,$C0,$00,$01,$80,$C0,$0C,$01,$80
    fcb $C1,$8C,$61,$88,$C1,$8C,$65,$88,$D9,$8E,$65,$CC,$D9,$8E,$65,$CC
    fcb $FB,$BE,$ED,$DF,$FB,$BE,$FD,$DF,$FF,$FF,$FF,$FF,$00,$00,$00,$00
    fcb $28,$02,$80,$28,$6C,$06,$C0,$6C,$C6,$4C,$64,$C6,$82,$E8,$2E,$82
    fcb $FF,$FF,$FF,$FF,$BA,$0B,$A0,$BA,$93,$19,$31,$93,$01,$B0,$1B,$01
    fcb $00,$A0,$0A,$00,$00,$00,$00,$00,$00,$00,$00,$00,$F8,$00,$00,$3F
    fcb $03,$BB,$3A,$80,$F9,$2B,$A2,$BF,$01,$2A,$A2,$80,$F9,$3A,$B2,$BF
    fcb $01,$2A,$B2,$80,$F9,$2A,$A2,$BF,$01,$2B,$A2,$80,$F9,$2B,$3B,$BF

topo_sg24_palettes:
    fcb $AF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$DF,$FF,$BF,$FF,$BF,$FF,$BF
    fcb $FF,$BF,$DF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$AF,$FF,$BF,$FF,$BF
    fcb $FF,$BF,$FF,$BF,$AF,$FF,$BF,$FF,$BF,$FF,$BF,$FF,$BF,$DF,$FF,$FF
    fcb $FF,$FF,$FF,$FF,$FF,$FF,$80,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$80
    fcb $CF,$BF,$CF,$BF,$CF,$BF,$CF,$BF,$80,$AF,$AF,$AF,$AF,$AF,$AF,$AF
    fcb $AF,$80,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$80,$8F,$8F,$8F,$8F,$8F
    fcb $8F,$8F,$8F,$80,$8F,$8F,$8F,$8F,$DF,$DF,$DF,$DF,$80,$AF,$AF,$AF
    fcb $AF,$AF,$AF,$AF,$AF,$80,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$80,$8F
    fcb $8F,$8F,$8F,$DF,$DF,$DF,$DF,$80,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$DF
    fcb $80,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$80,$CF,$FF,$CF,$FF,$CF,$FF
    fcb $CF,$FF,$80,$CF,$FF,$CF,$FF,$CF,$FF,$CF,$FF,$80,$BF,$BF,$BF,$BF
    fcb $BF,$BF,$BF,$BF,$80,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$80,$FF,$BF
    fcb $FF,$BF,$FF,$BF,$FF,$BF,$80,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$80
    fcb $8F,$8F,$8F,$8F,$DF,$DF,$DF,$DF,$80,$8F,$8F,$8F,$8F,$DF,$DF,$DF
    fcb $DF,$80,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$80,$DF,$DF,$DF,$DF,$DF
    fcb $DF,$DF,$DF,$80,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$80,$AF,$AF,$AF
    fcb $AF,$AF,$AF,$AF,$AF,$80,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$80,$AF
    fcb $AF,$AF,$AF,$AF,$AF,$AF,$AF,$80,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$DF
    fcb $80,$8F,$8F,$8F,$8F,$DF,$DF,$DF,$DF,$80,$DF,$DF,$DF,$DF,$DF,$DF
    fcb $DF,$DF,$80,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$80,$FF,$BF,$FF,$BF
    fcb $FF,$BF,$FF,$BF,$80,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$80,$CF,$BF
    fcb $CF,$BF,$CF,$BF,$CF,$BF,$80,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$80
    fcb $DF,$DF,$DF,$DF,$DF,$DF,$DF,$DF,$80,$BF,$BF,$BF,$BF,$BF,$BF,$BF
    fcb $BF,$80,$BF,$FF,$BF,$FF,$BF,$FF,$BF,$FF,$80,$8F,$8F,$8F,$8F,$8F
    fcb $8F,$8F,$8F,$80,$8F,$8F,$8F,$8F,$DF,$DF,$DF,$DF,$80,$8F,$8F,$8F
    fcb $8F,$8F,$8F,$8F,$8F,$80,$8F,$8F,$8F,$8F,$DF,$DF,$DF,$DF,$80,$DF
    fcb $DF,$DF,$DF,$DF,$DF,$DF,$DF,$80,$AF,$AF,$AF,$AF,$DF,$DF,$DF,$DF
    fcb $80,$CF,$FF,$CF,$FF,$CF,$FF,$CF,$FF,$80,$BF,$BF,$BF,$BF,$BF,$BF
    fcb $BF,$BF,$80,$CF,$BF,$CF,$BF,$CF,$BF,$CF,$BF,$80,$CF,$FF,$CF,$FF
    fcb $CF,$FF,$CF,$FF,$80,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$80,$FF,$CF
    fcb $FF,$CF,$FF,$CF,$FF,$CF,$80,$BF,$BF,$BF,$BF,$BF,$BF,$BF,$BF,$80
    fcb $BF,$CF,$BF,$CF,$BF,$CF,$BF,$CF,$80,$CF,$CF,$CF,$CF,$CF,$CF,$CF
    fcb $CF,$80,$FF,$BF,$FF,$BF,$FF,$BF,$FF,$BF,$80,$FF,$BF,$FF,$BF,$FF
    fcb $BF,$FF,$BF,$80,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$CF,$80,$DF,$DF,$DF
    fcb $DF,$DF,$DF,$DF,$DF,$80,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$8F,$80,$CF
    fcb $CF,$CF,$CF,$CF,$CF,$CF,$CF,$80,$CF,$FF,$CF,$FF,$CF,$FF,$CF,$FF

              end
    endc

; ========================================================================
; MODULO_AUDIO
; Áudio, instruções, cenário, inimigos e replay em RAM alta.
    ifdef MODULO_AUDIO
; Módulo residente de áudio e serviços do jogo, carregado em RAM alta.
; O player da edição publicada usa três ondas triangulares e percussão PCM.
; As opções de montagem permitem ondas quadradas e percussão por ruído.
; A amostragem em HSYNC segue a série Asm Sound, do CoCo Town.

; --- PIA, DAC e estado compartilhado ---
PIA_ROWS       equ $FF00
PIA_LINE       equ $FF01
PIA_COLUMNS    equ $FF02
PIA_FIELD      equ $FF03
DAC            equ $FF20
DAC_CONTROL    equ $FF21
SOUND_ENABLE   equ $FF23

; Vetores de MODULO_JOGO usados pelo menu, pelo relógio e pela pausa final.
JOGO_ENTRADA            equ $4000
JOGO_PINTAR_TESOURO     equ $4003
JOGO_BOTAO              equ $4006
JOGO_TECLADO            equ $4009
JOGO_CONTROLES_MENU     equ $400C
JOGO_CONTROLES_COM_SOM  equ $400F

; DP = $03, compartilhada com o programa principal.
MUSICA_ALTURAS_COMPACTAS equ 1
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
kid_joystick   equ $031F


; --- Vetores públicos da RAM alta ---
; A tabela atende áudio, instruções, replay, inimigos, colisão e renderização.
; O jogo em $4000, a capa e a abertura chamam estes endereços fixos.
               org $8000
               jmp som_inicio
               jmp som_continuar
               jmp som_pausar
               jmp som_campo
               jmp som_meio
               jmp som_teclado
               jmp efeitos_inicio
               jmp efeitos_parar
               jmp efeitos_evento
               jmp efeitos_campo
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
               jmp kid_fps_quadro
               jmp kid_cadencia_zx81
               jmp kid_fps_esperar
               jmp kid_teclado_jogo
               jmp cenario_piso_coluna
               jmp cenario_copiar_texto
               jmp kid_animais_desenhar
               jmp kid_aranha_desenhar_fio


; --- Música: IRQ, partitura, controles e timbres ---
; --- musica_irq.inc ---
; --- Mixer DAC em IRQ de linha ---
; As três vozes somam amostras de tabela. A percussão PCM entra no acumulador.
; Entrada pela IRQ. DP = $03. Reconhece HSYNC lendo PIA_ROWS e sai por RTI.
; Cada etiqueta marcada AUTOMODIFICAÇÃO aponta para o opcode. O +1 indica
; o primeiro byte do operando. Preserve a largura do imediato e da instrução.
; As escritas de 16 bits em operandos usam STD ou STX. Um IRQ só entra
; entre instruções e, portanto, não observa metade de um desses operandos.
som_irq:
; AUTOMODIFICAÇÃO em som_onda_instr+1. LDX imediato, 16 bits. som_pcm_iniciar instala a tabela de onda.
som_onda_instr:
               ldx #som_onda_quadrada+128
               ; Uma amostra a cada três HSYNC. O reconhecimento ocorre após
               ; a segunda borda, antes de sair do IRQ e aceitar a terceira.
               ; Os operandos imediatos ficam na RAM e evitam seis leituras
               ; de operandos por amostra. A partitura escreve cada passo em 16 bits.
; AUTOMODIFICAÇÃO em fase_a_instr+1. LDD imediato, 16 bits. A IRQ grava a fase da voz A a cada amostra.
fase_a_instr:
               ldd #0
; AUTOMODIFICAÇÃO em passo_a_instr+1. ADDD imediato, 16 bits. som_nova_nota atualiza o passo da voz A.
passo_a_instr:
               addd #0
               std fase_a_instr+1
               lda a,x
               sta <mistura

; AUTOMODIFICAÇÃO em fase_b_instr+1. LDD imediato, 16 bits. A IRQ grava a fase da voz B a cada amostra.
fase_b_instr:
               ldd #0
; AUTOMODIFICAÇÃO em passo_b_instr+1. ADDD imediato, 16 bits. som_nova_nota atualiza o passo da voz B.
passo_b_instr:
               addd #0
               std fase_b_instr+1
               lda a,x
               adda <mistura
               sta <mistura

; AUTOMODIFICAÇÃO em fase_c_instr+1. LDD imediato, 16 bits. A IRQ grava a fase da voz C a cada amostra.
fase_c_instr:
               ldd #0
; AUTOMODIFICAÇÃO em passo_c_instr+1. ADDD imediato, 16 bits. som_nova_nota atualiza o passo da voz C.
passo_c_instr:
               addd #0
               std fase_c_instr+1
               lda a,x
               adda <mistura

; AUTOMODIFICAÇÃO em som_percussao_seletor+1. JMP estendido, 16 bits. A inicialização seleciona ruído ou PCM.
som_percussao_seletor:
               jmp som_ruido_original
som_pcm_saida:
               ; Some a amostra PCM diretamente ao acumulador das três vozes.
; AUTOMODIFICAÇÃO em som_pcm_indice_instr+1. LDB imediato, 8 bits. A nota reinicia o índice e a IRQ o incrementa.
som_pcm_indice_instr:
               ldb #$80
               inc som_pcm_indice_instr+1
; AUTOMODIFICAÇÃO em som_pcm_base_instr+1. LDX imediato, 16 bits. A nota seleciona a amostra ou o silêncio.
som_pcm_base_instr:
               ldx #som_pcm_silencio+128
               adda b,x
               ora <dac_low
               sta DAC
               inc <som_amostras
               lda PIA_ROWS
               rti
som_ruido_original:
               sta <mistura
               lda <lfsr
               lsla
               bcc som_ruido
               eora #$1D
som_ruido:
               sta <lfsr
               anda <perc_mask
               adda <mistura
; Na edição de mistura, consuma uma entrada do buffer publicado pelos efeitos.
               ora <dac_low
               sta DAC
               lda PIA_ROWS
               sta <teclas_som
               inc <som_amostras
               rti
; --- musica_player.inc ---
; --- Instalação, calibração NTSC/PAL e transporte da partitura ---
; Configura a PIA/DAC e mede um campo. Cai em som_reiniciar com o relógio calibrado.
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

; Repõe os quatro descritores da partitura. Cada registro de sete bytes
; guarda o ponteiro da fase, o ponteiro do passo, o cursor e a duração.
; Nas vozes melódicas, os dois primeiros ponteiros vêm de tabela_vozes e
; levam diretamente aos operandos LDD/ADDD da IRQ, em RAM gravável.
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
               jsr som_pcm_iniciar
               puls y
               rts

; Abre o DAC e libera IRQ de linha após reconhecer um HSYNC pendente.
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

; Mascara IRQ, desliga a fonte no PIA e fecha o DAC. Conserva os cursores.
som_pausar:
               orcc #$10
               clr <som_tocando
               lda #$36
               sta PIA_LINE
               lda PIA_ROWS
               lda #$34
               jmp som_habilitar

; Chamado uma vez por campo de vídeo. Preserva A, B, X, Y e U.
som_campo:
               pshs a,b,x,y,u
               jsr som_tecla_s
               lda <som_amostras
               sta <inicio_campo
               tst <som_ciclos
               bne som_campo_pronto
               jsr som_quadro
               bne som_campo_pronto
               inc <som_ciclos
som_campo_pronto:
               puls a,b,x,y,u,pc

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


; --- Eixos do joystick com o DAC compartilhado ---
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
               lda PIA_ROWS
               sta <teclas_som
               rts


; --- Controle de mudo e tecla S ---
; Separa o controle desejado da PIA da saída física. O mudo conserva
; a cadência da partitura e continua valendo durante a leitura do joystick.
som_habilitar:
               pshs cc,a
               sta som_controle
               tst som_mudo
               beq som_habilitar_saida
               anda #$F7
som_habilitar_saida:
               sta SOUND_ENABLE
               puls cc,a,pc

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

; Inicializados na carga do módulo. A troca entre menu e jogo preserva o mudo.
som_controle:
               fcb $34
som_mudo:
               fcb 0
som_s_mantido:
               fcb 0


; --- Cadência da partitura e decodificação de notas ---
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

; X = registro da voz. Lê duração e altura e avança o cursor.
; Retorna Z=1 no terminador ou Z=0 após instalar a nota. Altera D, Y e U.
som_nova_nota:
               ldu 4,x
               lda ,u+
               beq som_fim_trilha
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
               ; AUTOMODIFICAÇÃO nas três vozes melódicas. O destino é
               ; passo_*_instr+1. A quarta voz grava perc_mask na página direta.
               ldy 2,x
               std ,y
               cmpx #voz_a+21
               bne som_pcm_nao_e_bateria
               bsr som_pcm_nota
som_pcm_nao_e_bateria:
               cmpd #0
               bne som_nota_pronta
               ; Passo zero também zera a fase. Nas vozes melódicas
               ; AUTOMODIFICAÇÃO em fase_*_instr+1. Na quarta voz, fase_percussao.
               ldy ,x
               std ,y
som_nota_pronta:
               lda #1
som_fim_trilha:
               rts

; --- musica_pcm.inc ---
; --- Percussão PCM da partitura ---
; Os ataques de chimbal têm 256 amostras. A duração de dois quadros a
; 50 Hz encerra a nota antes de o índice de oito bits voltar ao início.
som_pcm_iniciar:
               ldx #som_ruido_original
               tst som_dinamica_modo
               beq som_pcm_iniciar_pronto
               ldx #som_pcm_saida
som_pcm_iniciar_pronto:
               ; AUTOMODIFICAÇÃO do destino do JMP da percussão.
               stx som_percussao_seletor+1
               ldx #som_onda_quadrada+128
               tst som_dinamica_modo
               beq som_pcm_onda_pronta
               ldx #som_onda_triangular+128
som_pcm_onda_pronta:
               ; AUTOMODIFICAÇÃO do LDX que aponta para a tabela das três vozes.
               stx som_onda_instr+1
               rts
; A:B contém o valor da nota. A=0 permite usar B como seleção PCM.
; B=0 seleciona silêncio. Preserva A, B e X.
som_pcm_nota:
               pshs a,b,x
               stb som_pcm_id
               tsta
               bne som_pcm_nota_pronta
               tstb
               beq som_pcm_desligar
               lslb
               ldx #som_pcm_tabelas
               ldx b,x
               ; AUTOMODIFICAÇÃO da base da amostra e do índice inicial.
               stx som_pcm_base_instr+1
               lda #$80
               sta som_pcm_indice_instr+1
               ldd #$2000
               std <perc_mask
               bra som_pcm_nota_pronta
som_pcm_desligar:
               ldx #som_pcm_silencio+128
               ; AUTOMODIFICAÇÃO do mesmo operando LDX, agora apontando para silêncio.
               stx som_pcm_base_instr+1
               ldd #0
               std <perc_mask
som_pcm_nota_pronta:
               puls a,b,x,pc
som_pcm_id:
               fcb 0
som_dinamica_modo:
               fcb 1


; --- Efeitos: seleção de canais e rajadas para o DAC ---
; --- efeitos.asm ---
; --- Efeitos PCM, independentes da partitura ---
; DP = $03. Cada canal guarda dois ponteiros de 16 bits, para a posição
; corrente e o fim exclusivo da amostra. Posição zero fica ociosa.
; O campo consome sete bytes por canal, com duas amostras por byte.
; O contador de idade permite substituir o efeito mais antigo.
PARES_POR_EFEITO equ 7
efeito_a        equ $0348
efeito_b        equ $034C
efeito_eventos  equ $0350
efeito_letras   equ $0352
efeito_fracao   equ $0353
efeito_pares    equ $0354
efeito_idade_a  equ $0355
efeito_idade_b  equ $0356

; Limpa os dois canais e prepara o cursor de eventos da demo.
; O módulo da música fornece o controle compartilhado do DAC.
efeitos_inicio:
               ldd #0
               std <efeito_a
               std <efeito_b
               std <efeito_letras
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

; Lê um par de eventos. A e B contêm IDs de efeitos (zero = sem evento).
; Bit alto em A muda a interpretação de B para a duração dos cliques de texto.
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

; A = ID do efeito, a partir de 1. Inicializa um canal disponível.
; Se ambos estão ocupados, substitui o mais antigo. Altera D, X e U.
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

; --- Serviço por campo e reprodução ---
; Preserva A, B, X e U. Seleciona a rajada IRQ quando o relógio do jogo
; está ativo. Os demais modos reproduzem por espera de HSYNC ou entregam
; um buffer de amostras ao mixer musical, conforme a variante montada.
efeitos_campo:
               pshs a,b,x,u
               jsr som_tecla_s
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
               tst kid_fps_ativo
               beq efeito_reproduzir_polling
               jsr efeito_preparar_irq
               lbra efeito_tempo_campo
efeito_reproduzir_polling:
               lda #PARES_POR_EFEITO
               sta <efeito_pares
               tst PIA_ROWS
efeito_amostra_dupla:
efeito_amostra_4bit:
               ; Some os nibbles separadamente: 15+15 não contamina o outro.
               ; O trabalho substitui parte da espera pelos mesmos dois HSYNC.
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
               dec <efeito_pares
               bne efeito_amostra_dupla
               lda <dac_low
               bsr efeito_dois_hsync
               sta DAC

               ; Avance pela faixa a 50 Hz em PAL e NTSC.
; Os ponteiros avançam a 50 Hz. Em NTSC, a fração repete um campo
; periodicamente, enquanto PAL avança a cada campo.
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

efeito_silencio:
               fcb 0,0,0,0,0,0,0

; --- Rajadas assíncronas durante a partida ---
; X e U apontam para os dois canais ou para efeito_silencio.
; A preparação escreve o buffer em ordem inversa. Com dois canais,
; atenua a soma antes de publicar as 14 amostras para a IRQ.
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
               ; Sem outra voz, os nibbles já têm o ganho final do DAC.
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
; Publica o contador e habilita HSYNC depois de preencher o buffer.
; A IRQ fica mascarada durante a publicação para evitar leitura parcial.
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

; Chamado pelo tratador kid_fps_irq. Reconhece HSYNC e emite uma amostra.
; O contador e o buffer são dados. O destino da IRQ é instalado por
; kid_fps_inicio / kid_fps_parar, fora deste módulo.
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
               ; Reconheça o HSYNC depois da escrita. A segunda borda
               ; chega durante o serviço e é reconhecida junto da primeira.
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
; --- Demais serviços residentes em RAM alta ---
; --- kid_menu.asm ---
; Duas páginas SG24 (tesouros) e uma página de texto (créditos).
; O SAM recarrega a selecao da pagina na proxima borda de VSYNC.
MENU_CREDITOS  equ $2000          ; reutiliza o buffer LZ após preparar as duas telas
menu_tecla     equ $0374
menu_pagina    equ $0375
menu_espera    equ $0376
kid_codigo     equ $0370
kid_demo_modo  equ $0378
kid_demo_cursor equ $0379
kid_demo_restam equ $037B
kid_demo_teclas equ $037C
kid_corda_zx_fase equ $037D
kid_jacare_zx_fase equ $03C0
kid_intro_atalho equ $0364
kid_codigo_replay equ $0371
kid_replay_tecla equ $0372
kid_menu_teclado equ $0373
kid_menu_neutro equ $03C6
kid_demo_fim   equ $03C1
kid_peixe_liberto equ $03C5

; Leia I sem passar pelo reconhecedor de codigos: as outras teclas nao
; podem desfazer vidas infinitas nem iniciar uma nova partida com Espaco.
kid_cheat_sair:
               lda <kid_codigo
               cmpa #9
               bne kid_cheat_sair_fim
               jsr JOGO_CONTROLES_MENU
               bita #$80
               beq kid_cheat_sair_fim
               jmp JOGO_ENTRADA
kid_cheat_sair_fim:
               rts

; The ZX81 border handler draws CARA at its previous height, then applies
; the jump's next height to the destination room. Keep those two positions
; separate during CoCo's extra presentation field. X = Kid, A = old feet Y.
kid_preparar_saida:
               tst 11,x           ; kid_saida
               beq kid_preparar_saida_fim
               ldb 1,x
               stb kid_saida_destino_y
               sta 1,x
kid_preparar_saida_fim:
               rts

; A is the exit side; restore N for the caller's left/right branch.
kid_concluir_saida:
               ldb kid_saida_destino_y
               stb 1,x
               tsta
               rts
kid_saida_destino_y:
               fcb 0

; The final frame is already visible. Read raw controls here so neither
; cheat matcher nor replay, physics or drawing advances while paused.
kid_final:
               jsr kid_fps_parar
               jsr efeitos_parar
               jsr som_inicio
               jsr som_continuar
kid_final_soltar:
               bsr kid_final_campo
               bsr kid_final_botao
               bcs kid_final_soltar
kid_final_aguardar:
               bsr kid_final_campo
               bsr kid_final_botao
               bcc kid_final_aguardar
               clr <kid_codigo
               clr <kid_codigo_replay
               clr <kid_replay_tecla
               clr <kid_demo_modo
               clr <kid_intro_atalho
               jmp JOGO_ENTRADA       ; fresh instructions; menu clears all code state

kid_final_botao:
               ; Na pausa só Espaço e o botão interessam. O DAC fica com a música.
               jsr JOGO_TECLADO
               jsr JOGO_BOTAO
               ldb #$7F
               stb PIA_COLUMNS
               lsra
               rts

kid_final_campo:
               jsr kid_menu_campo
               jsr kid_fps_pausado
               jmp som_campo_em_loop


; --- Instruções e transição para jogo, demonstração ou replay ---
kid_menu:
               jsr kid_fps_parar
               lda #3
               tfr a,dp
               clr <som_tocando
               clr <efeitos_ativos
               clr <menu_pagina
               clr <kid_demo_modo
               clr <kid_codigo
               clr <kid_codigo_replay
               clr <kid_replay_tecla
               clr <kid_menu_teclado
               clr <kid_menu_neutro
               clr <kid_peixe_liberto
               clr kid_hadouken_passo
               jsr efeitos_parar
               ; Repõe os dois trampolins JMP e o vetor IRQ da CPU
               ; para que o HSYNC volte ao sintetizador nas instruções.
               lda #$7E
               sta $FEF7
               sta $010C
               ldd #som_irq
               std $FEF8
               std $010D
               std $FFF8
               tst <kid_intro_atalho
               beq kid_menu_paginas
               clr <kid_intro_atalho
               jsr kid_menu_replay
               clra
               jsr kid_menu_exibir
               jmp kid_menu_efeitos
kid_menu_paginas:
               ldy #$2400
               ldx #kid_menu_dados_1
               jsr kid_menu_pintar
               ldx #$2400
               ldu #kid_menu_tesouros_1
               jsr kid_menu_pintar_tesouros
               lda #1
               jsr kid_menu_exibir
               ldy #$0400
               ldx #kid_menu_dados_2
               jsr kid_menu_pintar
               ldx #$0400
               ldu #kid_menu_tesouros_2
               jsr kid_menu_pintar_tesouros
               ldx #kid_menu_dados_creditos
               ldu #MENU_CREDITOS
kid_menu_copiar_creditos:
               ldd ,x++
               std ,u++
               cmpu #MENU_CREDITOS+512
               bne kid_menu_copiar_creditos
               jsr som_inicio
               lda som_mudo
               coma
               sta kid_menu_som_exibido
               jsr kid_menu_status_som
               jsr som_continuar
               lda #$FF
               sta <menu_tecla
kid_menu_recontar:
               ldd #720
               std <menu_espera
kid_menu_aguardar:
               jsr kid_menu_campo
               tst <som_tocando
               beq kid_menu_entrada
               jsr som_campo
               jsr kid_menu_status_som
               tst <som_ciclos
               bne kid_menu_demo
kid_menu_entrada:
               jsr JOGO_CONTROLES_COM_SOM         ; matriz com áudio ativo, ADC com IRQ mascarada
               tsta
               bne kid_menu_tecla_ativa
               ; Soltar as teclas rearma os atalhos sem percorrer os reconhecedores.
               ldb kid_hadouken_passo
               cmpb #4
               bne kid_menu_tecla_soltar
               clr kid_hadouken_passo
kid_menu_tecla_soltar:
               clr <kid_replay_tecla
               clr <menu_tecla
               bra kid_menu_decrementar
kid_menu_tecla_ativa:
               jsr kid_hadouken
               jsr kid_menu_processar
               bita #1
               bne kid_menu_jogar
               bita #$40
               bne kid_menu_demo
kid_menu_decrementar:
               ldd <menu_espera
               subd #1
               std <menu_espera
               bne kid_menu_aguardar
kid_menu_alternar:
               inc <menu_pagina
               lda <menu_pagina
               cmpa #1
               beq kid_menu_pagina_dois
               cmpa #2
               beq kid_menu_pagina_creditos
               clr <menu_pagina
               sta $FFC9          ; B em $2400
               sta $FFCF
               bra kid_menu_modo_sg24
kid_menu_pagina_dois:
               sta $FFC9          ; A em $0400
               sta $FFCE
kid_menu_modo_sg24:
               jsr kid_menu_campo
               sta $FFC3
               sta $FFC5
               bra kid_menu_pagina_exibida
kid_menu_pagina_creditos:
               sta $FFC8          ; Texto em $2000
               sta $FFCF
               jsr kid_menu_campo
               sta $FFC2
               sta $FFC4
kid_menu_pagina_exibida:
               jmp kid_menu_recontar

kid_menu_demo:
               bsr kid_menu_replay
               bra kid_menu_jogar
kid_menu_replay:
               inc <kid_demo_modo
               clr <kid_codigo
               lda #$FF
               sta <menu_tecla
               ldx #kid_demo_dados
               ldd #kid_demo_dados_fim
kid_demo_iniciar:
               std kid_demo_fim
               jsr ppm_iniciar
               clr <kid_demo_restam
               clr <kid_demo_teclas
               rts
kid_menu_jogar:
               jsr som_pausar
               ; Mostre B durante a limpeza da pagina A.
               sta $FFC9
               sta $FFCF
               bsr kid_menu_campo
               sta $FFC3
               sta $FFC5
               ldx #$0400
               ldd #$8080
kid_menu_limpar:
               std ,x++
               cmpx #$1C00
               bne kid_menu_limpar
               sta $FFCE
               bsr kid_menu_campo
kid_menu_efeitos:
               clr <efeito_fracao
               jsr kid_zx_relogio_iniciar
               jsr kid_fps_inicio
               jmp efeitos_inicio

kid_menu_campo:
               tst PIA_FIELD
               bpl kid_menu_campo
               tst PIA_COLUMNS
               rts

; A troca de base é preparada no campo anterior ao da mudança de modo.
; A = 0 para a página A preta, 1 para as instruções prontas em B.
kid_menu_exibir:
               bsr kid_menu_campo
               sta $FFC6
               sta $FFC9
               sta $FFCA
               sta $FFCC
               sta $FFD0
               sta $FFD2
               tsta
               beq kid_menu_exibir_a
               sta $FFCF
               bra kid_menu_sg24
kid_menu_exibir_a:
               sta $FFCE
kid_menu_sg24:
               bsr kid_menu_campo
               sta $FFC0
               sta $FFC3
               sta $FFC5
               lda $FF22
               anda #7
               sta $FF22
               rts

; Primeiro retire a abertura da tela: sua página B chega até $3FFF.
kid_video_intro_preto:
               ldx #$2000
               clra
               bsr kid_video_trocar_preto

; Esta página fica fora do destino e da área de preparação do jogo.
kid_video_preto:
               ldx #$3E00
               lda #1
kid_video_trocar_preto:
               leay 512,x
               pshs a,y
               ldd #$8080
kid_video_limpar:
               std ,x++
               std ,x++
               std ,x++
               std ,x++
               cmpx 1,s
               bne kid_video_limpar
               lda #$36
               sta PIA_FIELD
               tst PIA_COLUMNS
               bsr kid_menu_campo
               puls a,y
               ldx #$FFC6
               tsta
               beq kid_video_bits_prontos
               leax 1,x
kid_video_bits_prontos:
               ldb #4
kid_video_bit:
               sta ,x
               leax 2,x
               decb
               bne kid_video_bit
               sta $FFCF
               sta $FFD0
               sta $FFD2
               jsr kid_menu_campo
               sta $FFC0
               sta $FFC2
               sta $FFC4
               lda $FF22
               anda #7
               sta $FF22
               rts

kid_menu_evento:
               jsr JOGO_CONTROLES_MENU         ; teclado e eixos do joystick, com IRQ mascarada na leitura
kid_menu_processar:
               pshs a
               jsr kid_codigo_completo
               puls a
               tfr a,b
               eora <menu_tecla
               stb <menu_tecla
               pshs b
               anda ,s+

; Conte apenas teclas novas. Espaço precisa ser o nono evento.
kid_menu_codigo:
               tsta
               beq kid_codigo_pronto
               ldb <kid_codigo
               cmpb #8
               bne kid_codigo_comparar
               bita #1
               beq kid_codigo_comparar
               lda #$21          ; botão e Espaço encerram o código antigo
kid_codigo_comparar:
               ldx #kid_sequencia
               cmpa b,x
               bne kid_codigo_errado
               inc <kid_codigo
               ldb <kid_codigo
               cmpb #9
               bne kid_codigo_pronto
               pshs a
               lda #5
               jsr kid_confirmar_codigo
               puls a
kid_codigo_pronto:
               rts
kid_codigo_errado:
               clr <kid_codigo
               rts
kid_sequencia:
               fcb 16,16,8,8,2,4,2,4,$21

; Baixo, baixo+direita, direita, botão. O passo 4 consome todo o
; pressionamento final para que ele não seja interpretado como "jogar".
kid_hadouken:
               pshs a
               ldb kid_hadouken_passo
               cmpb #4
               bne kid_hadouken_entrada
               bita #1
               bne kid_hadouken_consumir
               clr kid_hadouken_passo
               clrb
kid_hadouken_entrada:
               bita #1
               bne kid_hadouken_botao
               anda #30
               beq kid_hadouken_fim
               ldx #kid_hadouken_direcoes
               cmpa b,x
               beq kid_hadouken_avancar
               tstb
               beq kid_hadouken_reiniciar
               decb
               cmpa b,x
               beq kid_hadouken_fim
kid_hadouken_reiniciar:
               clrb
               cmpa ,x
               bne kid_hadouken_gravar
kid_hadouken_avancar:
               incb
kid_hadouken_gravar:
               stb kid_hadouken_passo
kid_hadouken_fim:
               puls a,pc
kid_hadouken_botao:
               cmpb #3
               bne kid_hadouken_fim
               inc kid_hadouken_passo
               lda #1
               sta <kid_peixe_liberto
               lda #4
               jsr kid_confirmar_codigo
kid_hadouken_consumir:
               leas 1,s
               clra
               rts
kid_hadouken_direcoes:
               fcb 8,12,4,0
kid_hadouken_passo:
               fcb 0

; Rodapé em texto VDG. Repita a linha de caracteres nas 12 scanlines.
kid_menu_status_som:
               lda som_mudo
               cmpa kid_menu_som_exibido
               beq kid_menu_som_pronto
               sta kid_menu_som_exibido
               ldx #kid_menu_som_ligado
               tsta
               beq kid_menu_som_desenhar
               ldx #kid_menu_som_mudo
kid_menu_som_desenhar:
               ldu #$1A91
               ldy #12
kid_menu_som_linha:
               ldb #13
               pshs x,u
kid_menu_som_letra:
               lda ,x+
               sta ,u
               sta $2000,u
               leau 1,u
               decb
               bne kid_menu_som_letra
               puls x,u
               leau 32,u
               leay -1,y
               bne kid_menu_som_linha
               ldu #MENU_CREDITOS+15*32+17
               ldb #13
kid_menu_som_creditos:
               lda ,x+
               sta ,u+
               decb
               bne kid_menu_som_creditos
kid_menu_som_pronto:
               rts
kid_menu_som_exibido:
               fcb 0
kid_menu_som_ligado:
               fcb $53,$7A,$60,$53,$4F,$4D,$60,$4C,$49,$47,$41,$44,$4F
kid_menu_som_mudo:
               fcb $53,$7A,$60,$53,$4F,$4D,$60,$4D,$55,$44,$4F,$60,$60

kid_menu_pintar:
               stx menu_lz_origem
               ldd #$2000
               std menu_lz_escrita
               std menu_lz_leitura
               clr menu_lz_bits
               leau 6144,y
               stu <fim_video
kid_menu_bloco:
               tfr y,u
               jsr kid_menu_byte
               beq kid_menu_grafico
               ldb #12
kid_menu_repetir:
               sta ,u
               leau 32,u
               decb
               bne kid_menu_repetir
               bra kid_menu_avancar
kid_menu_grafico:
               ldb #12
kid_menu_pixels:
               jsr kid_menu_byte
               sta ,u
               leau 32,u
               decb
               bne kid_menu_pixels
kid_menu_avancar:
               leay 1,y
               tfr y,d
               andb #31
               bne kid_menu_bloco
               leay 352,y
               cmpy <fim_video
               bne kid_menu_bloco
               rts

kid_disparar_efeito:
               pshs cc,a,b,x,u
               jsr efeito_disparar
               puls cc,a,b,x,u,pc

kid_menu_pintar_tesouros:
               ldd ,u++
kid_menu_tesouro:
               pshs x,a,b
               ldd ,u++
               leax d,x
               pshs u
               lda 2,s
               jsr JOGO_PINTAR_TESOURO             ; pintor compilado compartilhado com o jogo
               puls u
               puls a,b,x
               inca
               decb
               bne kid_menu_tesouro
               rts

; Entrega um passo de teclado ao mesmo caminho usado pela entrada real.
; C indica fim da tabela. A = mantidas, B = recém pressionadas.
kid_proximo_comando:
               lda <kid_demo_modo
               cmpa #2
               beq kid_demo_externo
               ldd ppm_restam
               beq kid_demo_esgotada
               subd #1
               std ppm_restam
               jsr ppm_proximo
               bra kid_demo_botoes
kid_demo_externo:
               ldx <kid_demo_cursor
               lda ,x
kid_demo_botoes:
               tfr a,b
               eorb <kid_demo_teclas
               sta <kid_demo_teclas
               andb <kid_demo_teclas
               andcc #$FE
               rts
kid_demo_esgotada:
               orcc #1
               rts

kid_controles_replay:
               fcb 0,1,2,3,4,5,8

; Direções cardinais novas; diagonais são ignoradas sem perder o prefixo.
kid_codigo_completo:
               tst <kid_demo_modo
               bne kid_replay_ignorar
               bita #1
               beq kid_replay_direcao
               lda #1             ; aceite Espaço/botão, mesmo com direção mantida
               bra kid_replay_cardinal
kid_replay_direcao:
               anda #31
               beq kid_replay_neutro
               tfr a,b
               decb
               pshs a
               andb ,s+
               bne kid_replay_ignorar
kid_replay_cardinal:
               cmpa <kid_replay_tecla
               beq kid_replay_ignorar
               sta <kid_replay_tecla
               ldb <kid_codigo_replay
               ldx #kid_sequencia_replay
               cmpa b,x
               bne kid_replay_errado
               inc <kid_codigo_replay
               ldb <kid_codigo_replay
               cmpb #9
               bne kid_replay_ignorar
               lda #4
               sta <kid_demo_modo
               ldx #kid_replay_dados
               ldd #kid_replay_dados_fim
               jsr kid_demo_iniciar
               lda #2             ; agarrar o cipó
               bra kid_confirmar_codigo
kid_replay_neutro:
               clr <kid_replay_tecla
kid_replay_ignorar:
               rts
kid_replay_errado:
               clr <kid_codigo_replay
               cmpa #16
               bne kid_replay_ignorar
               inc <kid_codigo_replay
               rts
kid_sequencia_replay:
               fcb 16,4,8,2,16,4,8,2,1

; Toque o efeito inteiro antes de retomar a música ou começar a demo.
kid_confirmar_codigo:
               pshs a,b,x,y,u
               jsr som_pausar
               jsr efeitos_inicio
               lda ,s
               jsr efeito_disparar
kid_confirmar_campo:
               jsr kid_menu_campo
               jsr efeitos_campo
               ldd <efeito_a
               bne kid_confirmar_campo
               jsr efeitos_parar
               jsr som_continuar
               puls a,b,x,y,u,pc

kid_pontos_demo:
               lda <kid_demo_modo
               cmpa #4
               bne kid_pontos_demo_pronto
               ldu #kid_nome_replay
               ldb #7
kid_pontos_demo_pronto:
               rts
kid_nome_replay:
               fcb 13,21,18,9,12,15,17

; --- kid_menu_lz.inc ---
; Janela LZSS de 1 KiB, usada só nas instruções. Durante o jogo,
; $2000-$23FF volta a guardar o fundo das criaturas da página A.
menu_lz_origem equ $0307
menu_lz_escrita equ $0309
menu_lz_leitura equ $030B
menu_lz_restam equ $030D
menu_lz_controle equ $030E
menu_lz_bits equ $030F

; Retorna A e Z como LDA ,X+, preservando B/Y/U.
kid_menu_byte:
               pshs b,y
               ldx menu_lz_leitura
               cmpx menu_lz_escrita
               bne kid_menu_byte_pronto
               bsr kid_menu_token
               ldx menu_lz_leitura
kid_menu_byte_pronto:
               lda ,x+
               cmpx #$2400
               bne kid_menu_byte_salvar
               ldx #$2000
kid_menu_byte_salvar:
               stx menu_lz_leitura
               tsta
               puls b,y,pc

kid_menu_token:
               ldx menu_lz_origem
               tst menu_lz_bits
               bne kid_menu_token_pronto
               lda ,x+
               sta menu_lz_controle
               lda #8
               sta menu_lz_bits
kid_menu_token_pronto:
               dec menu_lz_bits
               lsr menu_lz_controle
               bcs kid_menu_referencia
               lda ,x+
               stx menu_lz_origem
               ldx menu_lz_escrita
               sta ,x+
               cmpx #$2400
               bne kid_menu_token_salvar
               ldx #$2000
kid_menu_token_salvar:
               stx menu_lz_escrita
               rts
kid_menu_referencia:
               ldd ,x++
               stx menu_lz_origem
               pshs a
               lsra
               lsra
               lsra
               adda #3
               sta menu_lz_restam
               puls a
               anda #3
               addd menu_lz_escrita
               cmpa #$24
               bcs kid_menu_ref_pronta
               suba #4
kid_menu_ref_pronta:
               tfr d,y
               ldx menu_lz_escrita
kid_menu_copiar_ref:
               lda ,y+
               cmpy #$2400
               bne kid_menu_ref_gravar
               ldy #$2000
kid_menu_ref_gravar:
               sta ,x+
               cmpx #$2400
               bne kid_menu_ref_contar
               ldx #$2000
kid_menu_ref_contar:
               dec menu_lz_restam
               bne kid_menu_copiar_ref
               bra kid_menu_token_salvar
; --- kid_fps.asm ---
; VSYNC conta todos os campos, inclusive durante o desenho, e captura
; toques curtos. No build assíncrono, HSYNC só dispara durante a rajada PCM.
kid_fps_decorridos equ $03C3
kid_fps_pendente equ $03C4
kid_fps_inicio:
               clr kid_fps_campos
               clr kid_fps_quadros
               clr kid_fps_valor
               lda <limite_tempo  ; 6 NTSC, 5 PAL, set by som_inicio
               ldb #10
               mul
               stb kid_fps_hz
               inc kid_fps_ativo
               clr <kid_fps_decorridos
               clr <kid_fps_pendente
               clr kid_teclado_anterior
               clr kid_teclado_pendente
               clr kid_ritmo_comecou
               ldd #0
               std kid_ritmo_fracao
               std kid_ritmo_saldo
               lda <limite_tempo
               cmpa #6
               beq kid_ritmo_frac_ntsc
               ldd #54110        ; PAL: cerca de 5,826 campos por página
               bra kid_ritmo_frac_pronta
kid_ritmo_frac_ntsc:
               ldd #61434        ; NTSC: cerca de 6,937 campos por página
kid_ritmo_frac_pronta:
               std kid_ritmo_incremento
               ; AUTOMODIFICAÇÃO: redireciona os dois JMPs do IRQ e o
               ; vetor da CPU para o tratador de vídeo e efeitos do jogo.
               ldd #kid_fps_irq
               std $FEF8
               std $010D
               std $FFF8
               lda PIA_COLUMNS
               lda #$37
               sta PIA_FIELD
               andcc #$EF
               rts

kid_fps_irq:
               tst PIA_FIELD
               bmi kid_fps_irq_campo
               jmp efeito_irq_linha
kid_fps_irq_campo:
               inc <kid_fps_decorridos
               inc kid_fps_campos
               lda #1
               sta <kid_fps_pendente
               lda PIA_COLUMNS    ; acknowledge FS independently of rendering
               tst kid_ritmo_comecou
               beq kid_ritmo_contou
               ldd kid_ritmo_saldo
               subd #1
               std kid_ritmo_saldo
kid_ritmo_contou:
               tst kid_demo_modo  ; independent of the embedded replay's inputs
               bne kid_fps_irq_contar
               jsr JOGO_TECLADO          ; scan the keyboard, without touching the DAC
               tfr a,b
               eora kid_teclado_anterior
               stb kid_teclado_anterior
               anda kid_teclado_anterior
               ora kid_teclado_pendente
               sta kid_teclado_pendente
kid_fps_irq_contar:
               lda kid_fps_campos
               cmpa kid_fps_hz
               bcs kid_fps_irq_fim
               clr kid_fps_campos
               lda kid_fps_quadros
               sta kid_fps_valor
               clr kid_fps_quadros
kid_fps_irq_fim:
               rti

; Called with interrupts masked. A held direction takes priority over a
; latched direction if the player changed sides within the logic step.
kid_teclado_jogo:
               jsr JOGO_TECLADO
               ldb kid_teclado_pendente
               clr kid_teclado_pendente
               bita #6
               beq kid_teclado_juntar
               andb #$F9
kid_teclado_juntar:
               pshs b
               ora ,s+
               rts
kid_teclado_anterior:
               fcb 0
kid_teclado_pendente:
               fcb 0

kid_fps_esperar:
               tst kid_fps_ativo
               beq kid_fps_esperar_hardware
kid_fps_esperar_irq:
               tst <kid_fps_pendente
               beq kid_fps_esperar_irq
               clr <kid_fps_pendente
               jmp efeitos_campo
kid_fps_esperar_hardware:
               tst PIA_FIELD
               bpl kid_fps_esperar_hardware
               lda PIA_COLUMNS
               jmp efeitos_campo

kid_fps_parar:
               orcc #$10
               clr kid_fps_ativo
               lda #$36
               clr efeito_irq_restantes
               sta PIA_LINE
               sta PIA_FIELD
               ; IRQ mascarada. Restaura os destinos para a música do menu.
               ldd #som_irq
               std $FEF8
               std $010D
               std $FFF8
               rts

kid_fps_quadro:
               pshs cc,a,b,x,u
               lda kid_demo_modo
               cmpa #4
               bne kid_ritmo_quadro_pronto
               orcc #$10
               sta kid_ritmo_comecou
               ldd kid_ritmo_fracao
               addd kid_ritmo_incremento
               std kid_ritmo_fracao
               ldd kid_ritmo_saldo
               adcb <limite_tempo
               adca #0
               std kid_ritmo_saldo
kid_ritmo_quadro_pronto:
               inc kid_fps_quadros
               clr <kid_fps_decorridos
               puls cc,a,b,x,u,pc
kid_fps_ativo:
               fcb 0
kid_fps_campos:
               fcb 0
kid_fps_quadros:
               fcb 0
kid_fps_valor:
               fcb 0
kid_fps_hz:
               fcb 60
kid_fps_pausado:
               rts

; A demo longa usa um prazo acumulado desde a primeira página exibida.
; O relógio VSync absorve o custo das transições e das salas pesadas em
; passos posteriores. A cadência do jogo manual permanece em 100 ms.
kid_cadencia_zx81:
               lda kid_demo_modo
               cmpa #4
               bne kid_ritmo_minimo
               pshs cc,b
               orcc #$10
               ldd kid_ritmo_saldo
               addb <kid_fps_decorridos
               adca #0
               bmi kid_ritmo_saldo_negativo
               bne kid_ritmo_teto
               cmpb <limite_tempo
               bcs kid_ritmo_saldo_negativo
               cmpb #9
               bcc kid_ritmo_teto
               tfr b,a
               puls cc,b,pc
kid_ritmo_teto:
               lda #9
               puls cc,b,pc
kid_ritmo_saldo_negativo:
               puls cc,b
kid_ritmo_minimo:
               lda <limite_tempo
               rts
kid_ritmo_comecou:
               fcb 0
kid_ritmo_saldo:
               fdb 0
kid_ritmo_fracao:
               fdb 0
kid_ritmo_incremento:
               fdb 0
; --- kid_corda_zx.asm ---
; Conserva a ponta original em cada passo. O desenho SG24 interpola
; a curva até essa ponta a partir da âncora fixa no centro da tela.
kid_corda_zx_delta equ $037E
kid_corda_zx_sinal equ $037F
kid_corda_zx_buffer equ $0380

kid_zx_relogio_iniciar:
               ; Estado depois de montar a sala 001 e preparar o primeiro passo.
               lda #2
               sta <kid_corda_zx_fase
               deca
               sta <kid_jacare_zx_fase
               bra inimigos_invalidar

kid_corda_zx_avancar:
               inc <kid_corda_zx_fase
               lda <kid_corda_zx_fase
               cmpa #44
               bcs kid_corda_zx_fase_pronta
               clr <kid_corda_zx_fase
kid_corda_zx_fase_pronta:
               inc <kid_jacare_zx_fase
               lda <kid_jacare_zx_fase
               cmpa #34
               bcs kid_jacare_zx_fase_pronta
               clr <kid_jacare_zx_fase
kid_jacare_zx_fase_pronta:
               rts

kid_jacare_zx_quadro:
               lda <kid_jacare_zx_fase
               cmpa #17
               bcs kid_jacare_zx_fechado
               lda #4
               rts
kid_jacare_zx_fechado:
               clra
               rts

kid_corda_zx_forma:
               ldx #kid_corda_zx_pontas
               lda <kid_corda_zx_fase
               lda a,x
               lsla
               suba #31
               sta <kid_corda_zx_sinal
               bpl kid_corda_zx_amplitude
               nega
kid_corda_zx_amplitude:
               sta <kid_corda_zx_delta
               ldy #kid_corda_zx_curva
               ldx #64
               ldu #kid_corda_zx_buffer
               ldd #$1F00
               std ,u++
kid_corda_zx_linha:
               lda ,y+
               ldb <kid_corda_zx_delta
               mul
               addd #128
               tst <kid_corda_zx_sinal
               bpl kid_corda_zx_mesclar
               nega
kid_corda_zx_mesclar:
               adda #31
               cmpa -2,u
               beq kid_corda_zx_alongar
               sta ,u+
               clr ,u+
kid_corda_zx_alongar:
               inc -1,u
               leax -1,x
               bne kid_corda_zx_linha
               lda #$FF
               sta ,u
               ldu #kid_corda_zx_buffer
               rts
; --- kid_inimigos.asm ---
; Quatro slots de criaturas. Cada slot guarda quadro, coluna, linha da base.
; As duas faixas compartilham seus ponteiros de movimento, como no ZX81.
; A página A reutiliza a janela da abertura depois que o jogo é carregado.
; Cada desenhista inicializa os marcadores antes da primeira restauração.
inimigos_fundo_a equ $2000

; DP = $03. Estado transitório do desenho e paletas par/ímpar.
; O restaurador carrega a posição X/Y como uma palavra.
inimigos_cor              equ $03D3
inimigos_x                equ $03D4
inimigos_y                equ $03D5
inimigos_y_metade         equ $03D6
inimigos_pixels           equ $03D7
inimigos_repeticoes       equ $03D8
inimigos_cor_acima        equ $03D9
inimigos_cor_abaixo       equ $03DB
inimigos_paleta           equ $03DD
inimigos_faixa_segunda    equ $03DE
inimigos_faixa_primeira   equ $03DF
KID_RESTAURAR_4X32_JOGO    equ $4012

inimigos_invalidar:
              clr cenario_fase
              clr esmagadoras_fase
              clr inimigos_prontos
              clr inimigos_aranha_fase
              rts


; --- Decodificação e inicialização dos slots por sala ---
; D = sala. U aponta para o registro da sala e é preservado.
inimigos_preparar:
              tst inimigos_prontos
              bne inimigos_preparados
              pshs a,b,u
              lda 2,u
              lsra
              lsra
              lsra
              anda #30
              ldx #inimigos_movimentos
              ldy a,x
              sty inimigos_mov_superior
              puls a,b
              cmpd #89
              bne inimigos_mov_inferior_original
              lda 5,u
              bita #3
              bne inimigos_mov_inferior_original
              ldy #inimigo_mov_peixe_liberto
              bra inimigos_mov_inferior_pronto
inimigos_mov_inferior_original:
              lda 2,u
              anda #15
              lsla
              ldy a,x
inimigos_mov_inferior_pronto:
              sty inimigos_mov_inferior
              ldx #inimigos_slots
              ldy #inimigos_indices
inimigos_criar_slot:
              ldb ,y+
              lda b,u
              tfr a,b
              andb #15
              beq inimigos_slot_vazio
              lsra
              lsra
              lsra
              anda #30
              sta 1,x
              lda ,y+
              sta 2,x
              pshs y
              ldy #inimigos_primeiros
              decb
              lda b,y
              puls y
              bra inimigos_gravar_slot
inimigos_slot_vazio:
              leay 1,y
              lda #$FF
inimigos_gravar_slot:
              sta ,x
              leax 3,x
              cmpx #inimigos_slots_fim
              bne inimigos_criar_slot
              inc inimigos_prontos
              bsr inimigos_avancar
              ldx #inimigos_deltas
inimigos_zerar_deltas:
              clr ,x+
              cmpx #inimigos_deltas_fim
              bne inimigos_zerar_deltas
              puls u
inimigos_preparados:
              rts


; --- Movimento dos inimigos por passo lógico ---
inimigos_avancar:
              tst inimigos_prontos
              beq inimigos_preparados
              inc cenario_fase
              inc esmagadoras_fase
              lda esmagadoras_fase
              cmpa #22
              bcs esmagadoras_avanco_pronto
              clr esmagadoras_fase
esmagadoras_avanco_pronto:
              inc inimigos_aranha_fase
              lda inimigos_aranha_fase
              cmpa #inimigos_aranha_curso_fim-inimigos_aranha_curso
              bcs inimigos_aranha_fase_pronta
              clr inimigos_aranha_fase
inimigos_aranha_fase_pronta:
              ldx #inimigos_slots
              ldu #inimigos_mov_superior
inimigos_faixa:
              ldy ,u
              ldb ,y+
              tst ,y
              bpl inimigos_guardar_mov
              ldy 1,y
inimigos_guardar_mov:
              sty ,u++
              ldy #inimigos_passos
              leay b,y
              bsr inimigos_mover_slot
              bsr inimigos_mover_slot
              cmpx #inimigos_slots_fim
              bne inimigos_faixa
              rts

inimigos_mover_slot:
              tst ,x
              bmi inimigos_proximo_slot
              lda ,y
              sta 12,x
              adda 1,x
              anda #31
              sta 1,x
              lda 1,y
              sta 13,x
              adda 2,x
              sta 2,x
              pshs u
              lda ,x
              bsr inimigos_descritor
              ldb 2,y
              lda b,u
              sta ,x
              puls u
inimigos_proximo_slot:
              leax 3,x
              rts

; A = índice do quadro. U = descritor, D é destruído.
inimigos_descritor_tamanho equ 8
inimigos_descritor:
              ldb #inimigos_descritor_tamanho
              mul
              ldu #inimigos_quadros
              leau d,u
              rts

; X = base da página. Y = rotina do jogo que conta um VSYNC pendente.
; O fundo é guardado na ordem de desenho e recuperado na ordem inversa.
inimigos_pagina:
              stx inimigos_base
              sty inimigos_contar_campo
              ldu #inimigos_fundo_a
              cmpx #$0400
              beq inimigos_pagina_pronta
              ldu #inimigos_fundo_b
inimigos_pagina_pronta:
              rts


; --- Composição dos inimigos e conservação do fundo ---
; X = base SG24, Y = serviço de sincronização por campo, A = subquadro.
; Cada slot ativo salva o fundo da página antes de compor seu sprite.
inimigos_desenhar:
              sta inimigos_meio
              bsr inimigos_pagina
              ldx #inimigos_slots
inimigos_desenhar_slot:
              pshs x,u
              lda ,x
              bpl inimigos_desenhar_ativo
              jmp inimigos_desenhar_vazio
inimigos_desenhar_ativo:
              ldd 1,x
              sta <inimigos_x
              subb #3
              lslb
              lslb
              lslb
              jsr inimigos_posicao_visual
              stb <inimigos_y
              addb #16
              stb <inimigos_y_metade
              subb #16
              std ,u++
              stu inimigos_fundo_cursor
              lda ,x
              bsr inimigos_descritor
              lda 7,u
              anda #$7F
inimigos_paleta_pronta:
              sta <inimigos_paleta
              cmpa #4
              bne inimigos_faixa_pronta
              dec <inimigos_y_metade ; olho y=12..14 em ambas as poses; faixa desde y=15
inimigos_faixa_pronta:
              jsr inimigos_preparar_cor
              jsr inimigos_preparar_borda
              ldu ,u
              lda <inimigos_y
              jsr inimigos_endereco_linha
; Decodifique uma sequência de linhas iguais e selecione o caminho.
; Uma linha compilada exige alinhamento de byte. As variantes de cor
; dependem do descritor e da posição. Nos demais casos, use os dados SG24.
inimigos_grupo:
              lda ,u+
              lbeq inimigos_desenhar_proximo
              sta <inimigos_repeticoes
              clra
              ldb ,u+
              std inimigos_indice_linha
              clr inimigos_linha_rapida
              clr inimigos_linha_rapida+1
              lda <inimigos_paleta
              bne inimigos_grupo_jacare
              cmpb #(inimigos_linhas_compiladas_cor-inimigos_linhas_compiladas)/2
              bcc inimigos_grupo_dados
inimigos_grupo_compilado:
              tst inimigos_meia_coluna
              bne inimigos_grupo_dados
              lslb
              ldy #inimigos_linhas_compiladas
              ldy b,y
              sty inimigos_linha_rapida
              bra inimigos_grupo_dados
inimigos_grupo_jacare:
              cmpa #4
              bne inimigos_grupo_cor
              tst inimigos_meia_coluna
              bne inimigos_grupo_dados
              lda <inimigos_x
              cmpa #28
              bcc inimigos_grupo_dados
              ; O banco colorido cobre as linhas contíguas sem deslocamento.
              ldd inimigos_indice_linha
              lslb
              rola
              ldy #inimigos_jacares_coloridos
              ldy d,y
              sty inimigos_linha_rapida
              bra inimigos_grupo_pronto
inimigos_grupo_cor:
              tstb
              beq inimigos_grupo_compilado ; a linha vazia serve para qualquer paleta
              cmpb #(inimigos_linhas_compiladas_cor-inimigos_linhas_compiladas)/2
              bcs inimigos_grupo_dados
              cmpb #(inimigos_linhas_compiladas_fim-inimigos_linhas_compiladas)/2
              bcs inimigos_grupo_compilado
inimigos_grupo_dados:
              ldd inimigos_indice_linha
              lslb
              rola
              lslb
              rola
              ldy #inimigos_linhas
              leay d,y
              tst inimigos_meia_coluna
              beq inimigos_grupo_pronto
              ldb #4
              jsr inimigos_deslocar_linha
inimigos_grupo_pronto:
              pshs u
              ldu inimigos_fundo_cursor
inimigos_desenhar_linha:
              lda <inimigos_paleta
              beq inimigos_desenhar_sem_paleta
              cmpa #4
              bne inimigos_recolorir_linha
              ldd inimigos_linha_rapida
              bne inimigos_desenhar_sem_paleta
inimigos_recolorir_linha:
              jsr inimigos_cor_linha
inimigos_desenhar_sem_paleta:
              lda <inimigos_y
              cmpa #176
              bcs inimigos_desenhar_visivel
              jmp inimigos_desenhar_recorte
inimigos_desenhar_visivel:
              pshs x,y
              ldb <inimigos_faixa_primeira
              beq inimigos_desenhar_contiguo
              lda <inimigos_faixa_segunda
              pshs a
; Na borda, recorte a faixa antes de escrever para manter o passo de
; 32 bytes por linha e evitar que a escrita transborde para a linha vizinha.
inimigos_desenhar_borda_faixa:
              tst <inimigos_paleta
              beq inimigos_desenhar_borda_original
inimigos_desenhar_borda_cor:
              lda ,x
              sta ,u+
              lda ,y+
              beq inimigos_desenhar_borda_sem_cor
              bita #15
              beq inimigos_desenhar_borda_gravar_cor
              anda #15
              ora <inimigos_cor
inimigos_desenhar_borda_gravar_cor:
              sta ,x
inimigos_desenhar_borda_sem_cor:
              leax 1,x
              decb
              bne inimigos_desenhar_borda_cor
              bra inimigos_desenhar_borda_fim_faixa
inimigos_desenhar_borda_original:
              lda ,x
              sta ,u+
              lda ,y+
              beq inimigos_desenhar_borda_original_proximo
              sta ,x
inimigos_desenhar_borda_original_proximo:
              leax 1,x
              decb
              bne inimigos_desenhar_borda_original
inimigos_desenhar_borda_fim_faixa:
              ldb ,s
              beq inimigos_desenhar_borda_pronto
              clr ,s
              leax -32,x
              bra inimigos_desenhar_borda_faixa
inimigos_desenhar_borda_pronto:
              leas 1,s
              bra inimigos_desenhar_pixels_prontos
inimigos_desenhar_contiguo:
              ldd ,x
              std ,u++
              ldd 2,x
              std ,u++
              ldd inimigos_linha_rapida
              beq inimigos_desenhar_largura
              tfr d,y
              lda <inimigos_paleta
              cmpa #4
              beq inimigos_desenhar_jacare
              jsr ,y
              bra inimigos_desenhar_pixels_prontos
inimigos_desenhar_jacare:
              lda <inimigos_y
              bita #1
              beq inimigos_jacare_gravar
              cmpa <inimigos_y_metade
              bcc inimigos_jacare_amarelo
              leay 4,y
              bra inimigos_jacare_gravar
inimigos_jacare_amarelo:
              leay 8,y
inimigos_jacare_gravar:
              lda ,y
              beq inimigos_jacare_celula1
              sta ,x
inimigos_jacare_celula1:
              lda 1,y
              beq inimigos_jacare_celula2
              sta 1,x
inimigos_jacare_celula2:
              lda 2,y
              beq inimigos_jacare_celula3
              sta 2,x
inimigos_jacare_celula3:
              lda 3,y
              beq inimigos_desenhar_pixels_prontos
              sta 3,x
              bra inimigos_desenhar_pixels_prontos
inimigos_desenhar_largura:
              ldb inimigos_largura
              cmpb #5
              bne inimigos_desenhar_escolher_laco
              lda 4,x
              sta ,u+
inimigos_desenhar_escolher_laco:
              tst <inimigos_paleta
              beq inimigos_desenhar_original
inimigos_desenhar_cor:
              lda ,y+
              beq inimigos_desenhar_sem_cor
              bita #15
              beq inimigos_desenhar_gravar_cor
              anda #15
              ora <inimigos_cor
inimigos_desenhar_gravar_cor:
              sta ,x
inimigos_desenhar_sem_cor:
              leax 1,x
              decb
              bne inimigos_desenhar_cor
              bra inimigos_desenhar_pixels_prontos
inimigos_desenhar_original:
              lda ,y+
              beq inimigos_desenhar_original_proximo
              sta ,x
inimigos_desenhar_original_proximo:
              leax 1,x
              decb
              bne inimigos_desenhar_original
inimigos_desenhar_pixels_prontos:
              puls x,y
              bra inimigos_desenhar_linha_pronta
inimigos_desenhar_recorte:
              ldb inimigos_largura
              leau b,u
inimigos_desenhar_linha_pronta:
              leax 32,x
              inc <inimigos_y
              bne inimigos_desenhar_sem_wrap_y
              ldx inimigos_base
              ldb <inimigos_x
              abx
inimigos_desenhar_sem_wrap_y:
              dec <inimigos_repeticoes
              lbne inimigos_desenhar_linha
              stu inimigos_fundo_cursor
              puls u
              lbra inimigos_grupo
inimigos_desenhar_vazio:
              sta ,u
inimigos_desenhar_proximo:
              puls x,u
              jsr inimigos_servir_campo
              leau 162,u
              leax 3,x
              cmpx #inimigos_slots_fim
              lbne inimigos_desenhar_slot
              rts

; Os caminhos contíguos usam zero como marcador da primeira faixa.
inimigos_preparar_borda:
              ldb <inimigos_x
              cmpb #28
              bcc inimigos_preparar_borda_largura
              clr <inimigos_faixa_primeira
              rts
inimigos_preparar_borda_largura:
              lda inimigos_largura
; A = largura, B = coluna inicial. Guarde as duas contagens para o sprite inteiro.
inimigos_dividir_faixa:
              negb
              addb #32
              stb <inimigos_faixa_primeira
              suba <inimigos_faixa_primeira
              bcc inimigos_dividir_faixa_fim
              adda <inimigos_faixa_primeira
              sta <inimigos_faixa_primeira
              clra
inimigos_dividir_faixa_fim:
              sta <inimigos_faixa_segunda
              rts

inimigos_restaurar:
              jsr inimigos_pagina
              leau 486,u
              ldy #4
inimigos_restaurar_slot:
              pshs y,u            ; Y vira dado da linha; contador salvo por slot
              ldd ,u++
              bmi inimigos_restaurar_proximo
              ; O bit 5 indica largura de cinco bytes. A partir de y=145
              ; alguma linha do sprite fica fora da faixa de jogo.
              cmpa #28
              bhi inimigos_restaurar_recortado
              cmpb #144
              bhi inimigos_restaurar_recortado
              sta <inimigos_x
              tfr b,a
              jsr inimigos_endereco_linha
              jsr KID_RESTAURAR_4X32_JOGO
              bra inimigos_restaurar_proximo
inimigos_restaurar_recortado:
              pshs b
              ldb #4
              bita #32
              beq inimigos_restaurar_largura
              incb
inimigos_restaurar_largura:
              stb inimigos_largura
              anda #31
              puls b
              std <inimigos_x
              bsr inimigos_preparar_borda
              lda #32
              sta <inimigos_repeticoes
              lda <inimigos_y
              bsr inimigos_endereco_linha
inimigos_restaurar_linha:
              lda <inimigos_y
              cmpa #176
              bcc inimigos_restaurar_recorte
              ldb <inimigos_faixa_primeira
              bne inimigos_restaurar_borda
              pulu d,y            ; S continua disponível para IRQs de áudio
              std ,x
              sty 2,x
              lda inimigos_largura
              cmpa #5
              bne inimigos_restaurar_linha_pronta
              lda ,u+
              sta 4,x
              bra inimigos_restaurar_linha_pronta
inimigos_restaurar_recorte:
              ldb inimigos_largura
              leau b,u
inimigos_restaurar_linha_pronta:
              leax 32,x
              inc <inimigos_y
              bne inimigos_restaurar_sem_wrap_y
              ldx inimigos_base
              ldb <inimigos_x
              abx
inimigos_restaurar_sem_wrap_y:
              dec <inimigos_repeticoes
              bne inimigos_restaurar_linha
inimigos_restaurar_proximo:
              puls y,u
              bsr inimigos_servir_campo
              leau -162,u
              leay -1,y
              bne inimigos_restaurar_slot
              rts

inimigos_restaurar_borda:
              lda <inimigos_faixa_segunda
              pshs a,x
inimigos_restaurar_borda_faixa:
              lda ,u+
              sta ,x+
              decb
              bne inimigos_restaurar_borda_faixa
              ldb ,s
              beq inimigos_restaurar_borda_pronto
              clr ,s
              leax -32,x
              bra inimigos_restaurar_borda_faixa
inimigos_restaurar_borda_pronto:
              puls a,x
              bra inimigos_restaurar_linha_pronta

inimigos_servir_campo:
              pshs a,b,x,y,u
              ldx inimigos_contar_campo
              jsr ,x
              puls a,b,x,y,u,pc

inimigos_endereco_linha:
              ldb #32
              mul
              ldx inimigos_base
              leax d,x
              ldb <inimigos_x
              abx
              rts

; A = coluna final, B = linha final. Os deltas lógicos seguem intactos.
inimigos_posicao_visual:
              clr inimigos_meia_coluna
              pshs a
              lda #4
              sta inimigos_largura
              tst inimigos_meio
              beq inimigos_posicao_normal
              ; A linha usa o delta de quatro pixels, inclusive nas diagonais.
              lda 13,x
              lsla
              lsla
              nega
              pshs a
              addb ,s+
              tst 12,x
              beq inimigos_posicao_normal
              inc inimigos_meia_coluna
              inc inimigos_largura
              puls a
              tst 12,x
              bmi inimigos_posicao_esquerda
              deca
inimigos_posicao_esquerda:
              anda #31
              sta <inimigos_x
              ora #32
              rts
inimigos_posicao_normal:
              puls a,pc

; Transforma a linha SG24 da pose compilada em cinco células. Quando
; duas cores encontram a mesma célula, prevalece a metade direita.
inimigos_deslocar_linha:
              pshs u
              ldu #inimigos_linha_meio
              stb inimigos_deslocar_restam
              clr inimigos_metade_anterior
inimigos_deslocar_celula:
              ldb ,y+
              lda inimigos_metade_anterior
              bitb #$0A
              beq inimigos_deslocar_guardar
              anda #$0A
              pshs a
              tfr b,a
              anda #$F0
              ora ,s+
              ora #$05
inimigos_deslocar_guardar:
              sta ,u+
              clr inimigos_metade_anterior
              bitb #5
              beq inimigos_deslocar_proxima
              andb #$F0
              orb #$0A
              stb inimigos_metade_anterior
inimigos_deslocar_proxima:
              dec inimigos_deslocar_restam
              bne inimigos_deslocar_celula
              lda inimigos_metade_anterior
              sta ,u
              ldy #inimigos_linha_meio
              puls u,pc

; X aponta para x, y, direção e pose do Kid. A indica se está na corda.
; Compara as células ZX81, como $4FA2–$4FA8. C = colisão.
; Em caso de colisão, X aponta para o slot encontrado.
inimigos_chegada_teste equ $036E    ; kid_entrada_teste no módulo do jogo

; --- Colisão por células do ZX81 ---
; X aponta para a estrutura do Kid e A indica se está na corda.
; Com C=1, X retorna o slot atingido. Com C=0, nenhuma colisão foi detectada.
inimigos_colisao:
              stx esmagadoras_kid
              tsta
              bne inimigos_colisao_corda
              lda 3,x
              bra inimigos_colisao_direcao
inimigos_colisao_corda:
              lda #3
inimigos_colisao_direcao:
              tst 2,x
              beq inimigos_colisao_pose
              adda #4
inimigos_colisao_pose:
              ldb #12
              mul
              ldy #inimigos_kid_glifos
              leay d,y
              sty inimigos_kid_pose
              ldd ,x
              deca
              decb
              lsrb
              lsrb
              lsrb
              std inimigos_kid_x
              ldx #inimigos_slots
inimigos_colisao_slot:
              lda ,x
              bmi inimigos_colisao_proximo
              lda inimigos_kid_y
              suba 2,x
              adda #3
              cmpa #7
              bcc inimigos_colisao_proximo
              suba #3
              sta inimigos_linha_relativa
              lda inimigos_kid_x
              suba 1,x
              adda #2
              anda #31
              cmpa #6
              bcc inimigos_colisao_proximo
              suba #2
              sta inimigos_coluna_relativa
              lda ,x
              jsr inimigos_descritor
              ldu 2,u
              ldy inimigos_kid_pose
              lda #4
              sta <inimigos_repeticoes
inimigos_colisao_linha:
              lda inimigos_linha_relativa
              cmpa #4
              bcc inimigos_colisao_pular_linha
              lsla
              lsla
              sta inimigos_indice
              lda inimigos_coluna_relativa
              sta inimigos_coluna
              ldb #3
              stb <inimigos_pixels
inimigos_colisao_pixel:
              ldb ,y+
              beq inimigos_colisao_pixel_pronto
              lda inimigos_coluna
              cmpa #4
              bcc inimigos_colisao_pixel_pronto
              adda inimigos_indice
              lda a,u
              beq inimigos_colisao_pixel_pronto
              tst inimigos_chegada_teste
              bne inimigos_tocou
              pshs b
              cmpa ,s+
              bne inimigos_tocou
inimigos_colisao_pixel_pronto:
              inc inimigos_coluna
              dec <inimigos_pixels
              bne inimigos_colisao_pixel
              bra inimigos_colisao_linha_pronta
inimigos_colisao_pular_linha:
              leay 3,y
inimigos_colisao_linha_pronta:
              inc inimigos_linha_relativa
              dec <inimigos_repeticoes
              bne inimigos_colisao_linha
inimigos_colisao_proximo:
              leax 3,x
              cmpx #inimigos_slots_fim
              lbne inimigos_colisao_slot
              andcc #$FE
              rts
inimigos_tocou:
              orcc #1
              rts

inimigos_aranha_passo:
              pshs b,u
              lda inimigos_aranha_fase
              ldu #inimigos_aranha_curso
              tstb
              beq inimigos_aranha_integral
              tfr a,b
              tsta
              beq inimigos_aranha_volta
              decb
              bra inimigos_aranha_metade
inimigos_aranha_volta:
              ldb #inimigos_aranha_curso_fim-inimigos_aranha_curso
              decb
inimigos_aranha_metade:
              lda a,u
              adda b,u
              lsra
              puls b,u,pc
inimigos_aranha_integral:
              lda a,u
              puls b,u,pc

; Calcule os pares par/ímpar e a faixa uma vez por criatura.
; A linha quente só consulta altura e paridade.
inimigos_preparar_cor:
              pshs y
              ldb <inimigos_paleta
              lslb
              ldy #inimigos_cores
              ldd b,y
              std <inimigos_cor_acima
              std <inimigos_cor_abaixo
              ldb <inimigos_paleta
              cmpb #3
              bne inimigos_preparar_invasor
              ldd #$B0B0
              std <inimigos_cor_abaixo
inimigos_preparar_invasor:
              cmpb #5
              bne inimigos_preparar_jacare
              ldd #$E0E0
              std <inimigos_cor_acima
inimigos_preparar_jacare:
              cmpb #4
              bne inimigos_preparar_cor_fim
              lda #$90
              sta <inimigos_cor_abaixo+1
inimigos_preparar_cor_fim:
              puls y,pc
inimigos_cor_linha:
              ldb <inimigos_y
              cmpb <inimigos_y_metade
              bcc inimigos_cor_linha_abaixo
              lsrb
              bcs inimigos_cor_linha_impar
              lda <inimigos_cor_acima
              bra inimigos_cor_pronta
inimigos_cor_linha_impar:
              lda <inimigos_cor_acima+1
              bra inimigos_cor_pronta
inimigos_cor_linha_abaixo:
              lsrb
              bcs inimigos_cor_linha_abaixo_impar
              lda <inimigos_cor_abaixo
              bra inimigos_cor_pronta
inimigos_cor_linha_abaixo_impar:
              lda <inimigos_cor_abaixo+1
inimigos_cor_pronta:
              sta <inimigos_cor
              rts
; X = página, U = registro, A = fase da sala, B = meio passo.
inimigos_carapeba:
              stb inimigos_meio
              stx inimigos_base
              ldb 7,u
              bitb #8
              lbeq inimigos_carapeba_fim
              ldb 3,u
              lbpl inimigos_carapeba_fim
              stx inimigos_base
              nega
              adda #22
              anda #31
              sta <inimigos_x
              lda #128
              bitb #$20
              beq inimigos_carapeba_y
              lda #144
inimigos_carapeba_y:
              sta <inimigos_y
              lda #8
              sta <inimigos_paleta
              ldu #inimigo_carapeba_cinza
              bitb #$40
              bne inimigos_carapeba_azul
              tst inimigos_meio
              beq inimigos_carapeba_cor
              inc inimigos_meio     ; 2: meio passo com contorno ciano
              ldu #inimigo_carapeba_ciano_meio
              bra inimigos_carapeba_cor
inimigos_carapeba_azul:
              dec <inimigos_paleta
              ldu #inimigo_carapeba_preto
inimigos_carapeba_cor:
              jsr inimigos_preparar_cor
              lda #9
              tst inimigos_meio
              beq inimigos_carapeba_largura
              inca                  ; o deslocamento de meia célula exige um décimo byte
inimigos_carapeba_largura:
              ldb <inimigos_x
              jsr inimigos_dividir_faixa
              ldy #32
inimigos_carapeba_linha:
              bsr inimigos_cor_linha
              lda <inimigos_y
              jsr inimigos_endereco_linha
              lda inimigos_meio
              beq inimigos_carapeba_colunas
              pshs u,y
              deca
              bne inimigos_carapeba_linha_ciana
              tfr u,y
              ldb #9
              jsr inimigos_deslocar_linha
              tfr y,u
              bra inimigos_carapeba_colunas
inimigos_carapeba_linha_ciana:
              ldu ,u
inimigos_carapeba_colunas:
              ldd <inimigos_faixa_segunda
              pshs a
inimigos_carapeba_pixel:
              lda ,u+
              anda #$0F            ; $80 na pose, $00 após deslocar meia célula
              beq inimigos_carapeba_transparente
              ora <inimigos_cor
              sta ,x
inimigos_carapeba_transparente:
              leax 1,x
              decb
              bne inimigos_carapeba_pixel
              ldb ,s
              beq inimigos_carapeba_fim_faixa
              clr ,s
              leax -32,x
              bra inimigos_carapeba_pixel
inimigos_carapeba_fim_faixa:
              leas 1,s
              lda inimigos_meio
              beq inimigos_carapeba_proxima
              puls u,y
              deca
              bne inimigos_carapeba_tabela
              leau 9,u
              bra inimigos_carapeba_proxima
inimigos_carapeba_tabela:
              leau 2,u
inimigos_carapeba_proxima:
              inc <inimigos_y
              leay -1,y
              bne inimigos_carapeba_linha
inimigos_carapeba_fim:
              rts

inimigos_cores:
              fcb 0,0,$80,$D0,$F0,$90,$F0,$B0,$80,$D0
              fcb $E0,$80,$C0,$C0,$F0,$B0,$A0,$E0

; The complete water band is repainted before this sprite on each page.
; No previous fish pixels or cached fish background survive the next frame.

inimigos_indices:
              fcb 0,12,1,12,8,21,9,21
inimigos_prontos:
              fcb 0
inimigos_slots:
              fcb $FF,0,0,$FF,0,0,$FF,0,0,$FF,0,0
inimigos_slots_fim:
inimigos_deltas:
              fcb 0,0,0,0,0,0,0,0,0,0,0,0
inimigos_deltas_fim:
inimigos_mov_superior:
              fdb 0
inimigos_mov_inferior:
              fdb 0
inimigos_aranha_fase:
              fcb 0
inimigos_base:
              fdb 0
inimigos_contar_campo:
              fdb 0
inimigos_fundo_cursor:
              fdb 0
inimigos_kid_pose:
              fdb 0
inimigos_kid_x:
              fcb 0
inimigos_kid_y:
              fcb 0
inimigos_linha_relativa:
              fcb 0
inimigos_coluna_relativa:
              fcb 0
inimigos_coluna:
              fcb 0
inimigos_indice:
              fcb 0
inimigos_meio:
              fcb 0
inimigos_meia_coluna:
              fcb 0
inimigos_largura:
              fcb 4
inimigos_metade_anterior:
              fcb 0
inimigos_linha_meio:
              fcb 0,0,0,0,0,0,0,0,0,0
inimigos_deslocar_restam:
              fcb 0
inimigos_indice_linha:
              fdb 0
inimigos_linha_rapida:
              fdb 0
; --- kid_animais_desenho.asm ---
; X = endereço de vídeo, U = pose. Selecione a paridade no início
; de cada grupo, depois alterne entre as linhas já coloridas.
kid_animais_desenhar:
              pshs y
kid_animais_grupo:
              lda ,u+
              beq kid_animais_desenho_fim
              pshs a
              clra
              ldb ,u+
              lslb
              rola
              lslb
              rola
              ldy #animais_linhas_compiladas
              leay d,y
              tfr x,d
              bitb #32
              bne kid_animais_linha_impar
kid_animais_linha_par:
              jsr [,y]
              leax 32,x
              dec ,s
              beq kid_animais_grupo_fim
kid_animais_linha_impar:
              jsr [2,y]
              leax 32,x
              dec ,s
              bne kid_animais_linha_par
kid_animais_grupo_fim:
              leas 1,s
              bra kid_animais_grupo
kid_animais_desenho_fim:
              puls y,pc

; B = altura do fio, maior que zero. X retorna na linha do corpo.
kid_aranha_desenhar_fio:
              lda #$C5
kid_aranha_fio_linha:
              sta ,x
              leax 32,x
              decb
              bne kid_aranha_fio_linha
              rts

; --- animais_linhas_compiladas.inc ---
; --- Linhas compiladas do jacaré do lago e da aranha gigante ---
; FDB indexado pela pose. Cada rotina desenha uma linha SG24 em X.
; A rotina pode alterar A/B e flags. X permanece na mesma linha.
; Os rótulos repetidos apontam para código compartilhado.
animais_linhas_compiladas:
    fdb animais_linhas_compiladas_0,animais_linhas_compiladas_0,animais_linhas_compiladas_2,animais_linhas_compiladas_3,animais_linhas_compiladas_4,animais_linhas_compiladas_5,animais_linhas_compiladas_6,animais_linhas_compiladas_7,animais_linhas_compiladas_8,animais_linhas_compiladas_9,animais_linhas_compiladas_10,animais_linhas_compiladas_11,animais_linhas_compiladas_12,animais_linhas_compiladas_13,animais_linhas_compiladas_14,animais_linhas_compiladas_15,animais_linhas_compiladas_16,animais_linhas_compiladas_17,animais_linhas_compiladas_18,animais_linhas_compiladas_19,animais_linhas_compiladas_20,animais_linhas_compiladas_21,animais_linhas_compiladas_22,animais_linhas_compiladas_23,animais_linhas_compiladas_24,animais_linhas_compiladas_25,animais_linhas_compiladas_26,animais_linhas_compiladas_27,animais_linhas_compiladas_28,animais_linhas_compiladas_29,animais_linhas_compiladas_30,animais_linhas_compiladas_31,animais_linhas_compiladas_32,animais_linhas_compiladas_33,animais_linhas_compiladas_34,animais_linhas_compiladas_35,animais_linhas_compiladas_4,animais_linhas_compiladas_37,animais_linhas_compiladas_38,animais_linhas_compiladas_39,animais_linhas_compiladas_32,animais_linhas_compiladas_41,animais_linhas_compiladas_30,animais_linhas_compiladas_43,animais_linhas_compiladas_28,animais_linhas_compiladas_45,animais_linhas_compiladas_26,animais_linhas_compiladas_47,animais_linhas_compiladas_24,animais_linhas_compiladas_49,animais_linhas_compiladas_50,animais_linhas_compiladas_50,animais_linhas_compiladas_52,animais_linhas_compiladas_53,animais_linhas_compiladas_54,animais_linhas_compiladas_55,animais_linhas_compiladas_56,animais_linhas_compiladas_57,animais_linhas_compiladas_58,animais_linhas_compiladas_59,animais_linhas_compiladas_60,animais_linhas_compiladas_61,animais_linhas_compiladas_62,animais_linhas_compiladas_63,animais_linhas_compiladas_64,animais_linhas_compiladas_65,animais_linhas_compiladas_66,animais_linhas_compiladas_67,animais_linhas_compiladas_68,animais_linhas_compiladas_69,animais_linhas_compiladas_70,animais_linhas_compiladas_71,animais_linhas_compiladas_72,animais_linhas_compiladas_73,animais_linhas_compiladas_74,animais_linhas_compiladas_75,animais_linhas_compiladas_76,animais_linhas_compiladas_77,animais_linhas_compiladas_78,animais_linhas_compiladas_79,animais_linhas_compiladas_80,animais_linhas_compiladas_81,animais_linhas_compiladas_82,animais_linhas_compiladas_83,animais_linhas_compiladas_84,animais_linhas_compiladas_85,animais_linhas_compiladas_86,animais_linhas_compiladas_87,animais_linhas_compiladas_88,animais_linhas_compiladas_89,animais_linhas_compiladas_90,animais_linhas_compiladas_91,animais_linhas_compiladas_92,animais_linhas_compiladas_93,animais_linhas_compiladas_94,animais_linhas_compiladas_95
; @sprites-compilados inicio animais_linhas_compiladas
animais_linhas_compiladas_0:
    rts
animais_linhas_compiladas_2:
    lda #$8A
    sta 4,x
    rts
animais_linhas_compiladas_3:
    lda #$DA
    sta 4,x
    rts
animais_linhas_compiladas_4:
    ldd #$858F
    std 3,x
    rts
animais_linhas_compiladas_5:
    ldd #$D5DF
    std 3,x
    rts
animais_linhas_compiladas_6:
    ldd #$858F
    std ,x
    ldd #$8F8F
    std 2,x
    lda #$85
    sta 4,x
    rts
animais_linhas_compiladas_7:
    ldd #$D5DF
    std ,x
    ldd #$DFDF
    std 2,x
    lda #$D5
    sta 4,x
    rts
animais_linhas_compiladas_8:
    ldd #$8F8F
    std ,x
    std 2,x
    lda #$85
    sta 4,x
    rts
animais_linhas_compiladas_9:
    ldd #$DFDF
    std ,x
    std 2,x
    lda #$D5
    sta 4,x
    rts
animais_linhas_compiladas_10:
    ldd #$8F8F
    std ,x
    std 2,x
    sta 4,x
    rts
animais_linhas_compiladas_11:
    ldd #$9F9F
    std ,x
    std 2,x
    sta 4,x
    rts
animais_linhas_compiladas_12:
    ldd #$8A8A
    std ,x
    std 2,x
    lda #$8F
    sta 4,x
    rts
animais_linhas_compiladas_13:
    ldd #$9A9A
    std ,x
    std 2,x
    lda #$9F
    sta 4,x
    rts
animais_linhas_compiladas_14:
    ldd #$8585
    std ,x
    std 2,x
    lda #$8F
    sta 4,x
    rts
animais_linhas_compiladas_15:
    ldd #$9595
    std ,x
    std 2,x
    lda #$9F
    sta 4,x
    rts
animais_linhas_compiladas_16:
    ldd #$8585
    std ,x
    std 2,x
    lda #$8A
    sta 4,x
    rts
animais_linhas_compiladas_17:
    ldd #$9595
    std ,x
    std 2,x
    lda #$9A
    sta 4,x
    rts
animais_linhas_compiladas_18:
    ldd #$858F
    std ,x
    ldd #$8F8F
    std 2,x
    rts
animais_linhas_compiladas_19:
    ldd #$959F
    std ,x
    ldd #$9F9F
    std 2,x
    rts
animais_linhas_compiladas_20:
    ldd #$8F8F
    std ,x
    std 2,x
    rts
animais_linhas_compiladas_21:
    ldd #$9F9F
    std ,x
    std 2,x
    rts
animais_linhas_compiladas_22:
    ldd #$858F
    std ,x
    ldd #$8F8A
    std 2,x
    rts
animais_linhas_compiladas_23:
    ldd #$959F
    std ,x
    ldd #$9F9A
    std 2,x
    rts
animais_linhas_compiladas_24:
    ldd #$858F
    std ,x
    lda #$8F
    sta 2,x
    rts
animais_linhas_compiladas_25:
    ldd #$D5DF
    std ,x
    lda #$DF
    sta 2,x
    rts
animais_linhas_compiladas_26:
    ldd #$8F8F
    std ,x
    ldd #$8F8A
    std 2,x
    rts
animais_linhas_compiladas_27:
    ldd #$DFDF
    std ,x
    ldd #$DFDA
    std 2,x
    rts
animais_linhas_compiladas_28:
    ldd #$8A8A
    std ,x
    ldd #$8A8F
    std 2,x
    sta 4,x
    rts
animais_linhas_compiladas_29:
    ldd #$DADA
    std ,x
    ldd #$DADF
    std 2,x
    sta 4,x
    rts
animais_linhas_compiladas_30:
    ldd #$8A8A
    std ,x
    ldd #$8A8F
    std 2,x
    lda #$8F
    sta 4,x
    rts
animais_linhas_compiladas_31:
    ldd #$DADA
    std ,x
    ldd #$DADF
    std 2,x
    lda #$DF
    sta 4,x
    rts
animais_linhas_compiladas_32:
    ldd #$8A8A
    std ,x
    ldd #$8A85
    std 2,x
    lda #$8F
    sta 4,x
    rts
animais_linhas_compiladas_33:
    ldd #$DADA
    std ,x
    ldd #$DAD5
    std 2,x
    lda #$DF
    sta 4,x
    rts
animais_linhas_compiladas_34:
    ldd #$8585
    std 3,x
    rts
animais_linhas_compiladas_35:
    ldd #$D5D5
    std 3,x
    rts
animais_linhas_compiladas_37:
    ldd #$959F
    std 3,x
    rts
animais_linhas_compiladas_38:
    lda #$8F
    sta 4,x
    rts
animais_linhas_compiladas_39:
    lda #$9F
    sta 4,x
    rts
animais_linhas_compiladas_41:
    ldd #$9A9A
    std ,x
    ldd #$9A95
    std 2,x
    lda #$9F
    sta 4,x
    rts
animais_linhas_compiladas_43:
    ldd #$9A9A
    std ,x
    ldd #$9A9F
    std 2,x
    lda #$9F
    sta 4,x
    rts
animais_linhas_compiladas_45:
    ldd #$9A9A
    std ,x
    ldd #$9A9F
    std 2,x
    sta 4,x
    rts
animais_linhas_compiladas_47:
    ldd #$9F9F
    std ,x
    ldd #$9F9A
    std 2,x
    rts
animais_linhas_compiladas_49:
    ldd #$959F
    std ,x
    lda #$9F
    sta 2,x
    rts
animais_linhas_compiladas_50:
    lda #$C5
    sta 3,x
    rts
animais_linhas_compiladas_52:
    lda #$85
    sta 1,x
    lda #$C5
    sta 3,x
    lda #$85
    sta 5,x
    rts
animais_linhas_compiladas_53:
    lda #$95
    sta 1,x
    lda #$C5
    sta 3,x
    lda #$95
    sta 5,x
    rts
animais_linhas_compiladas_54:
    ldd #$8585
    std ,x
    lda #$C5
    sta 3,x
    ldd #$8585
    std 5,x
    rts
animais_linhas_compiladas_55:
    ldd #$9595
    std ,x
    lda #$C5
    sta 3,x
    ldd #$9595
    std 5,x
    rts
animais_linhas_compiladas_56:
    ldd #$8585
    std ,x
    ldd #$8AC5
    std 2,x
    ldd #$8F85
    std 5,x
    rts
animais_linhas_compiladas_57:
    ldd #$9595
    std ,x
    ldd #$9AC5
    std 2,x
    ldd #$9F95
    std 5,x
    rts
animais_linhas_compiladas_58:
    lda #$85
    sta ,x
    ldd #$8AC5
    std 2,x
    ldd #$8A85
    std 5,x
    rts
animais_linhas_compiladas_59:
    lda #$95
    sta ,x
    ldd #$9AC5
    std 2,x
    ldd #$9A95
    std 5,x
    rts
animais_linhas_compiladas_60:
    lda #$85
    sta ,x
    ldd #$8FC5
    std 2,x
    ldd #$858A
    std 4,x
    sta 6,x
    rts
animais_linhas_compiladas_61:
    lda #$95
    sta ,x
    ldd #$9FC5
    std 2,x
    ldd #$959A
    std 4,x
    sta 6,x
    rts
animais_linhas_compiladas_62:
    lda #$85
    sta ,x
    ldd #$85C5
    std 2,x
    sta 4,x
    sta 6,x
    rts
animais_linhas_compiladas_63:
    lda #$95
    sta ,x
    ldd #$95C5
    std 2,x
    sta 4,x
    sta 6,x
    rts
animais_linhas_compiladas_64:
    lda #$85
    sta ,x
    ldd #$858F
    std 2,x
    lda #$8F
    sta 4,x
    lda #$85
    sta 6,x
    rts
animais_linhas_compiladas_65:
    lda #$95
    sta ,x
    ldd #$959F
    std 2,x
    lda #$9F
    sta 4,x
    lda #$95
    sta 6,x
    rts
animais_linhas_compiladas_66:
    ldd #$858A
    std ,x
    ldd #$858F
    std 2,x
    lda #$8F
    sta 4,x
    sta 6,x
    rts
animais_linhas_compiladas_67:
    ldd #$959A
    std ,x
    ldd #$959F
    std 2,x
    lda #$9F
    sta 4,x
    sta 6,x
    rts
animais_linhas_compiladas_68:
    ldd #$8A85
    std 1,x
    ldd #$8F8F
    std 3,x
    lda #$8A
    sta 6,x
    rts
animais_linhas_compiladas_69:
    ldd #$9A95
    std 1,x
    ldd #$9F9F
    std 3,x
    lda #$9A
    sta 6,x
    rts
animais_linhas_compiladas_70:
    ldd #$8F8F
    std 1,x
    std 3,x
    ldd #$8F8A
    std 5,x
    rts
animais_linhas_compiladas_71:
    ldd #$9F9F
    std 1,x
    std 3,x
    ldd #$9F9A
    std 5,x
    rts
animais_linhas_compiladas_72:
    ldd #$858F
    std 1,x
    ldd #$8F8F
    std 3,x
    sta 5,x
    rts
animais_linhas_compiladas_73:
    ldd #$959F
    std 1,x
    ldd #$9F9F
    std 3,x
    sta 5,x
    rts
animais_linhas_compiladas_74:
    ldd #$858F
    std 2,x
    lda #$8F
    sta 4,x
    rts
animais_linhas_compiladas_75:
    ldd #$959F
    std 2,x
    lda #$9F
    sta 4,x
    rts
animais_linhas_compiladas_76:
    ldd #$858F
    std 1,x
    ldd #$8585
    std 3,x
    lda #$8F
    sta 5,x
    rts
animais_linhas_compiladas_77:
    ldd #$959F
    std 1,x
    ldd #$9595
    std 3,x
    lda #$9F
    sta 5,x
    rts
animais_linhas_compiladas_78:
    ldd #$8F8F
    std 1,x
    ldd #$8585
    std 3,x
    ldd #$8F8A
    std 5,x
    rts
animais_linhas_compiladas_79:
    ldd #$9F9F
    std 1,x
    ldd #$9595
    std 3,x
    ldd #$9F9A
    std 5,x
    rts
animais_linhas_compiladas_80:
    lda #$85
    sta ,x
    sta 2,x
    sta 4,x
    sta 6,x
    rts
animais_linhas_compiladas_81:
    lda #$95
    sta ,x
    sta 2,x
    sta 4,x
    sta 6,x
    rts
animais_linhas_compiladas_82:
    lda #$85
    sta ,x
    lda #$8F
    sta 2,x
    ldd #$858A
    std 4,x
    sta 6,x
    rts
animais_linhas_compiladas_83:
    lda #$95
    sta ,x
    lda #$9F
    sta 2,x
    ldd #$959A
    std 4,x
    sta 6,x
    rts
animais_linhas_compiladas_84:
    lda #$85
    sta ,x
    lda #$8A
    sta 2,x
    ldd #$8A85
    std 5,x
    rts
animais_linhas_compiladas_85:
    lda #$95
    sta ,x
    lda #$9A
    sta 2,x
    ldd #$9A95
    std 5,x
    rts
animais_linhas_compiladas_86:
    lda #$8A
    sta 2,x
    sta 5,x
    rts
animais_linhas_compiladas_87:
    lda #$9A
    sta 2,x
    sta 5,x
    rts
animais_linhas_compiladas_88:
    lda #$8F
    sta 2,x
    ldd #$858A
    std 4,x
    rts
animais_linhas_compiladas_89:
    lda #$9F
    sta 2,x
    ldd #$959A
    std 4,x
    rts
animais_linhas_compiladas_90:
    ldd #$8585
    std ,x
    lda #$8A
    sta 2,x
    ldd #$8F85
    std 5,x
    rts
animais_linhas_compiladas_91:
    ldd #$9595
    std ,x
    lda #$9A
    sta 2,x
    ldd #$9F95
    std 5,x
    rts
animais_linhas_compiladas_92:
    ldd #$8585
    std ,x
    std 5,x
    rts
animais_linhas_compiladas_93:
    ldd #$9595
    std ,x
    std 5,x
    rts
animais_linhas_compiladas_94:
    lda #$85
    sta 1,x
    sta 5,x
    rts
animais_linhas_compiladas_95:
    lda #$95
    sta 1,x
    sta 5,x
    rts
; @sprites-compilados fim animais_linhas_compiladas
; --- kid_cenario.asm ---
; Scenery shares the creature clock: one step per original ZX81 command.
cenario_piso_coluna:
              sta ,x
              sta 32,x
              sta 64,x
              sta 96,x
              rts

; B = largura em bytes. Y é temporário e o chamador restaura X, Y e U.
cenario_copiar_texto:
              clra
              lsrb
              tfr d,y
              bcc cenario_texto_pares
              lda ,u+
              sta ,x+
cenario_texto_pares:
              leay ,y
              beq cenario_texto_fim
cenario_texto_palavra:
              ldd ,u++
              std ,x++
              leay -1,y
              bne cenario_texto_palavra
cenario_texto_fim:
              rts

; X = page, U = room, Y = existing SG24 sky renderer.
cenario_desenhar:
              pshs b,x,y,u
              lda 4,u
              bita #$C0
              lbeq cenario_sem_nuvens
              anda #$C0
              cmpa #$40
              bne cenario_movel
              tst ,s
              bne cenario_retornar
              lda 4,u
              jsr ,y
              bra cenario_retornar
cenario_movel:
              ldb cenario_fase
              andb #31
              cmpa #$80
              beq cenario_sentido
              negb
              andb #31
cenario_sentido:
              ldu #cenario_fase_a
              cmpx #$0400
              beq cenario_pagina
              leau 1,u
cenario_pagina:
              tfr b,a
              suba ,u
              stb ,u
              tst ,s
              bne cenario_delta
              pshs b
              ldu 6,s
              lda 4,u
              jsr ,y
              puls a
              ldx 1,s
cenario_delta:
              anda #31
              beq cenario_retornar
              cmpa #1
              beq cenario_esquerda
              cmpa #31
              beq cenario_direita
              cmpa #2
              lbeq cenario_esquerda_dupla
              cmpa #30
              lbeq cenario_direita_dupla
              tfr a,b
              bsr cenario_scroll
cenario_retornar:
              puls b,x,y,u,pc
cenario_esquerda:
              ldu #40
cenario_esquerda_linha:
              lda ,x
              pshs a
              ldb #15
              stb cenario_repeticoes
cenario_esquerda_par:
              ldd 1,x
              std ,x++
              dec cenario_repeticoes
              bne cenario_esquerda_par
              ldb 1,x
              stb ,x+
              puls a
              sta ,x+
              leau -1,u
              cmpu #0
              bne cenario_esquerda_linha
              bra cenario_retornar
cenario_direita:
              ldu #40
cenario_direita_linha:
              lda 31,x
              pshs a
              leax 32,x
              ldb #15
              stb cenario_repeticoes
cenario_direita_par:
              ldd -3,x
              std ,--x
              dec cenario_repeticoes
              bne cenario_direita_par
              lda -2,x
              sta ,-x
              puls a
              sta ,-x
              leax 32,x
              leau -1,u
              cmpu #0
              bne cenario_direita_linha
              bra cenario_retornar
cenario_scroll:
              stb cenario_deslocamento
              ldu #40
cenario_scroll_linha:
              pshs x
              ldy #cenario_linha
              ldb cenario_deslocamento
cenario_scroll_copiar:
              lda ,x+
              sta ,y+
              decb
              bne cenario_scroll_copiar
              puls y
              ldb #32
              subb cenario_deslocamento
cenario_scroll_mover:
              lda ,x+
              sta ,y+
              decb
              bne cenario_scroll_mover
              pshs x
              ldx #cenario_linha
              ldb cenario_deslocamento
cenario_scroll_pixel:
              lda ,x+
              sta ,y+
              decb
              bne cenario_scroll_pixel
              puls x
              leau -1,u
              cmpu #0
              bne cenario_scroll_linha
cenario_fim:
              rts
; A página alternada ficou dois passos sem atualização. Rode a linha inteira
; com palavras, sem buffer nem laços por byte. S permanece a pilha de IRQ.
cenario_esquerda_dupla:
              ldy #40
cenario_esquerda_dupla_linha:
              ldd ,x
              pshs a,b
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              ldd 2,x
              std ,x++
              puls a,b
              std ,x++
              leay -1,y
              bne cenario_esquerda_dupla_linha
              jmp cenario_retornar
cenario_direita_dupla:
              ldy #40
cenario_direita_dupla_linha:
              ldd 30,x
              pshs a,b
              leax 32,x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              ldd -4,x
              std ,--x
              puls a,b
              std ,--x
              leax 32,x
              leay -1,y
              bne cenario_direita_dupla_linha
              jmp cenario_retornar
cenario_sem_nuvens:
              puls b,x,y,u
              jsr esmagadoras_tipo
              lbne cenario_fim
              stx inimigos_base
              lda #16
              bitb #1
              beq esmagadoras_base
              lda #88
esmagadoras_base:
              sta esmagadoras_teto
              sta esmagadoras_linhas
              lda #$BF
esmagadoras_ceu:
              ldb #32
esmagadoras_ceu_linha:
              sta ,x+
              decb
              bne esmagadoras_ceu_linha
              dec esmagadoras_linhas
              bne esmagadoras_ceu
              clr esmagadoras_coluna
              lda esmagadoras_fase
esmagadoras_modulo:
              cmpa #22
              bcs esmagadoras_fase_pronta
              suba #22
              bra esmagadoras_modulo
esmagadoras_fase_pronta:
              cmpa #12
              bcs esmagadoras_altura_pronta
              nega
              adda #22
esmagadoras_altura_pronta:
              sta esmagadoras_altura
esmagadoras_faixa:
              ldb esmagadoras_coluna
              lsrb
              bcs esmagadoras_primeiro
              lda #11
              suba esmagadoras_altura
              bra esmagadoras_extrusao
esmagadoras_primeiro:
              lda esmagadoras_altura
esmagadoras_extrusao:
              lsla
              lsla
              lsla
              sta esmagadoras_linhas
              lda esmagadoras_teto
              ldb #32
              mul
              ldx inimigos_base
              leax d,x
              ldb esmagadoras_coluna
              lslb
              lslb
              addb #6
              abx
              ldy #88
esmagadoras_faixa_linha:
              lda #$80
              tst esmagadoras_linhas
              beq esmagadoras_pintar
              dec esmagadoras_linhas
              lda #$BF
esmagadoras_pintar:
              sta ,x
              sta 1,x
              sta 2,x
              sta 3,x
              leax 32,x
              leay -1,y
              bne esmagadoras_faixa_linha
              inc esmagadoras_coluna
              lda esmagadoras_coluna
              cmpa #5
              bne esmagadoras_faixa
              rts

; Preserve the terrain caller's coordinates and registers; return C=solid.
esmagadoras_colisao:
              pshs a,b,x,y,u
              ldx esmagadoras_kid
              lbeq esmagadoras_livre
              cmpb ,x               ; prospective edge checks precede the move
              lbne esmagadoras_livre
              jsr esmagadoras_tipo
              lbne esmagadoras_livre
              lda #2
              bitb #1
              beq esmagadoras_col_base
              lda #11
esmagadoras_col_base:
              sta esmagadoras_teto
              lda 4,u
              anda #32
              beq esmagadoras_col_cinza
              lda #$80
              bra esmagadoras_col_cor
esmagadoras_col_cinza:
              lda #8
esmagadoras_col_cor:
              sta esmagadoras_codigo
              lda esmagadoras_fase
              cmpa #12
              bcs esmagadoras_col_fase
              nega
              adda #22
esmagadoras_col_fase:
              sta esmagadoras_altura
              ldd ,x
              deca
              sta esmagadoras_x
              decb
              lsrb
              lsrb
              lsrb
              subb #3
              stb esmagadoras_y
              lda 3,x
              tst 9,x
              beq esmagadoras_col_direcao
              lda #3
esmagadoras_col_direcao:
              tst 2,x
              beq esmagadoras_col_pose
              adda #4
esmagadoras_col_pose:
              ldb #12
              mul
              ldy #inimigos_kid_glifos
              leay d,y
              lda #4
              sta esmagadoras_linhas
esmagadoras_col_linha:
              clr esmagadoras_coluna
esmagadoras_col_celula:
              lda ,y+
              beq esmagadoras_col_proxima
              cmpa esmagadoras_codigo
              beq esmagadoras_col_proxima ; original same-glyph collision rule
              ldb esmagadoras_x
              addb esmagadoras_coluna
              andb #31
              lda esmagadoras_teto
              subb #6
              cmpb #20
              bcc esmagadoras_col_testar
              lsrb
              lsrb
              bitb #1
              bne esmagadoras_col_impar
              adda #11
              suba esmagadoras_altura
              bra esmagadoras_col_testar
esmagadoras_col_impar:
              adda esmagadoras_altura
esmagadoras_col_testar:
              cmpa esmagadoras_y
              bhi esmagadoras_atingiu
esmagadoras_col_proxima:
              inc esmagadoras_coluna
              lda esmagadoras_coluna
              cmpa #3
              bne esmagadoras_col_celula
              inc esmagadoras_y
              dec esmagadoras_linhas
              bne esmagadoras_col_linha
esmagadoras_livre:
              puls a,b,x,y,u
              andcc #$FE
              rts
esmagadoras_atingiu:
              puls a,b,x,y,u
              orcc #1
              rts
esmagadoras_tipo:
              ldb 4,u
              andb #$DF
              cmpb #4
              beq esmagadoras_tipo_fim
              cmpb #5
esmagadoras_tipo_fim:
              rts
cenario_fase:
              fcb 0
esmagadoras_fase:
              fcb 0
cenario_fase_a:
              fcb 0,0
cenario_repeticoes:
              fcb 0
cenario_deslocamento:
              fcb 0
esmagadoras_teto:
              fcb 0
esmagadoras_linhas:
              fcb 0
esmagadoras_coluna:
              fcb 0
esmagadoras_altura:
              fcb 0
cenario_linha:
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

esmagadoras_kid:
              fdb 0
esmagadoras_x:
              fcb 0
esmagadoras_y:
              fcb 0
esmagadoras_codigo:
              fcb 0

; Recompose all water below fish/spiders, then repaint floor and walls.
; U is the room record. A/Z reports whether a complete repaint is needed.
cenario_lago_inteiro:
              lda 7,u
              anda #8
              bne cenario_lago_fim
              lda 4,u
              bita #$C0
              beq cenario_lago_aranhas
              clra
              rts
cenario_lago_aranhas:
              anda #$18
cenario_lago_fim:
              rts
; --- kid_ppm.asm ---
; Adaptive order-1 PPM, escape to uniform order -1, rANS state >= 256.
; Counts rescale at 128. The byte stream is never expanded into RAM.
ppm_iniciar:
              ldd ,x++
              std ppm_restam
              ldd ,x++
              std ppm_estado
              stx <kid_demo_cursor
              lda #7
              sta ppm_contexto
              ldx #ppm_contagens
              ldb #56
ppm_zerar:
              clr ,x+
              decb
              bne ppm_zerar
              rts

ppm_proximo:
              lda ppm_contexto
              ldb #7
              mul
              ldx #ppm_contagens
              leax d,x
              stx ppm_linha
              ldb #7
              clra
ppm_total:
              adda ,x+
              decb
              bne ppm_total
              inca
              sta ppm_divisor+1
              ldx ppm_linha
              ldy #ppm_limites
              clr ppm_soma
              ldb #7
              pshs b
ppm_modelo:
              lda ,x+
              adda ppm_soma
              sta ppm_soma
              ldb #255
              mul
              ; cumulative < divisor <= 128, hence A < divisor and the
              ; quotient fits in B. Eight restoring steps replace up to
              ; 254 repeated subtractions, with exactly the same CDF.
              pshs x
              ldx #8
ppm_dividir:
              lslb
              rola
              cmpa ppm_divisor+1
              bcs ppm_dividir_bit_pronto
              suba ppm_divisor+1
              incb
ppm_dividir_bit_pronto:
              leax -1,x
              bne ppm_dividir
              tfr b,a
              puls x
              sta ,y+
              dec ,s
              bne ppm_modelo
              leas 1,s
              ldx #ppm_limites
              clr ppm_inferior
              clrb
              lda ppm_estado+1
ppm_escolher:
              cmpa ,x
              bcs ppm_encontrado
              pshs a
              lda ,x+
              sta ppm_inferior
              puls a
              incb
              cmpb #7
              bne ppm_escolher
              clra                  ; escape upper bound = 256
              bra ppm_frequencia
ppm_encontrado:
              lda ,x
ppm_frequencia:
              suba ppm_inferior
              stb ppm_simbolo
              sta ppm_frequencia_valor
              beq ppm_evento_pronto  ; initial escape has frequency 256
              lda ppm_estado+1
              suba ppm_inferior
              sta ppm_resto
              bsr ppm_evento
ppm_evento_pronto:
              lda ppm_simbolo
              cmpa #7
              bne ppm_atualizar
              lda ppm_estado+1
              tfr a,b
              andb #31
              stb ppm_resto
              lsra
              lsra
              lsra
              lsra
              lsra
              sta ppm_simbolo
              lda #32
              sta ppm_frequencia_valor
              bsr ppm_evento
ppm_atualizar:
              ldx ppm_linha
              ldb ppm_simbolo
              inc b,x
              stb ppm_contexto
              lda ppm_divisor+1
              cmpa #128
              bcs ppm_controle
              ldb #7
ppm_reduzir:
              lda ,x
              inca
              lsra
              sta ,x+
              decb
              bne ppm_reduzir
ppm_controle:
              ldb ppm_simbolo
              ldx #kid_controles_replay
              lda b,x
              rts

ppm_evento:
              lda ppm_estado
              ldb ppm_frequencia_valor
              mul
              addb ppm_resto
              adca #0
              tsta
              bne ppm_normalizado
              tfr b,a
              ldx <kid_demo_cursor
              ldb ,x+
              stx <kid_demo_cursor
ppm_normalizado:
              std ppm_estado
              rts
ppm_estado:
              fdb 256
ppm_restam:
              fdb 0
ppm_divisor:
              fdb 1
ppm_linha:
              fdb 0
ppm_contexto:
              fcb 7
ppm_soma:
              fcb 0
ppm_quociente:
              fcb 0
ppm_inferior:
              fcb 0
ppm_simbolo:
              fcb 0
ppm_frequencia_valor:
              fcb 0
ppm_resto:
              fcb 0
ppm_limites:
              fcb 0,0,0,0,0,0,0
ppm_contagens:
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
; --- kid_nado.asm ---
kid_nado_cabeca_bytes equ 10*4
kid_nado_corpo_bytes equ 11*4
kid_nado_eixo_bytes equ 44*3

; X = retângulo do Kid, A = fase, B = direção * 2 + meia coluna.
; Cabeça compartilhada entre as três poses, com duas linhas de cabelo.
kid_desenhar_nado:
              pshs b
              lsra
              anda #3
              cmpa #3
              bne kid_nado_quadro
              lda #1
kid_nado_quadro:
              ldb #kid_nado_corpo_bytes
              mul
              ldu #kid_nado_corpos
              leau d,u
              puls a
              pshs a
              ldb #kid_nado_eixo_bytes
              mul
              leau d,u
              pshs u
              lda 2,s
              ldb #kid_nado_cabeca_bytes
              mul
              ldu #kid_nado_cabecas
              leau d,u
              leax 192,x
              ldy #10
              bsr kid_nado_linhas
              puls u
              leas 1,s
              ldy #11
              bsr kid_nado_linhas
              leau -4,u
              ldy #3
kid_nado_bota:
              bsr kid_nado_linha
              leau -4,u
              leay -1,y
              bne kid_nado_bota
              rts
kid_nado_linhas:
              bsr kid_nado_linha
              leay -1,y
              bne kid_nado_linhas
              rts
kid_nado_linha:
              ldb #4
kid_nado_celula:
              lda ,u+
              beq kid_nado_transparente
              sta ,x
kid_nado_transparente:
              leax 1,x
              decb
              bne kid_nado_celula
              leax 28,x
              rts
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
; --- Partitura, amostras, dados do jogo e áreas de trabalho geradas ---
; --- port_dados.inc ---
; --- Partitura de quatro vozes ---
; Origem: MIDI convertido por midi_sg24.py.
; Os dois primeiros FDB de cada voz melódica apontam para operandos
; modificáveis da IRQ (fase e passo). O terceiro aponta para a faixa.
tabela_vozes:
    fdb fase_a_instr+1,passo_a_instr+1,voz_dados_0
    fdb fase_b_instr+1,passo_b_instr+1,voz_dados_1
    fdb fase_c_instr+1,passo_c_instr+1,voz_dados_2
    fdb fase_percussao,perc_mask,voz_dados_3
tabela_alturas:
    fcb $00,$00,$03,$55,$02,$F8,$04,$FE,$05,$49,$04,$72,$03,$F6,$03,$BD
    fcb $02,$A5,$02,$7F,$01,$FB,$01,$AA,$03,$56,$03,$53,$03,$F7,$03,$F4
    fcb $03,$F8,$03,$F3,$05,$00,$04,$FB,$05,$02,$04,$FA,$04,$74,$04,$70
    fcb $04,$75,$04,$6F,$05,$4C,$05,$46,$05,$4D,$05,$44,$05,$EF,$05,$F3
    fcb $05,$EC,$05,$F5,$05,$EA,$0E,$B9,$0A,$AC,$08,$5E,$08,$26,$04,$1B
    fcb $02,$E7,$01,$D5,$01,$A0,$01,$7C,$01,$4F,$01,$4B,$17,$BE,$0B,$E6
    fcb $13,$ED,$14,$17,$13,$C5,$14,$2C,$13,$B1,$0B,$DF,$0B,$ED,$0B,$D0
    fcb $0B,$F5,$0B,$C9,$0D,$57,$0D,$69,$0D,$44,$0D,$72,$0D,$3B,$0F,$DA
    fcb $0F,$F4,$0F,$C0,$10,$02,$0F,$B4,$0E,$F2,$0F,$09,$0E,$DB,$0F,$15
    fcb $0E,$D0,$01,$3A,$10,$45,$28,$04,$14,$41,$13,$9D,$1A,$AD,$1F,$9B
    fcb $35,$5A,$1A,$F7,$1B,$43,$1A,$65,$1A,$1D,$2F,$41,$17,$F8,$18,$34
    fcb $17,$84,$17,$4C,$11,$C9,$23,$71,$11,$EA,$12,$0B,$11,$A8,$11,$88
    fcb $0D,$7C,$0D,$32,$1D,$E4,$0B,$FC,$0B,$C2,$08,$E4,$09,$FC,$0A,$06
    fcb $3B,$C8,$3F,$9D,$20,$03,$20,$6E,$1F,$35,$1E,$D2,$50,$07,$28,$AC
    fcb $29,$59,$27,$61,$26,$C4,$1E,$41,$1E,$A1,$1D,$89,$1D,$30,$5F,$6B
    fcb $30,$2C,$79,$05,$3D,$42,$7F,$3A,$41,$4A,$69,$92,$36,$87,$46,$E2
    fcb $23,$F5,$15,$1D,$2A,$69,$31,$21,$2E,$5F,$2D,$85,$3E,$CF,$3A,$60
    fcb $39,$08,$7F,$FF,$52,$B3,$55,$8D,$4D,$87,$4B,$2E,$24,$7C,$22,$F1
    fcb $22,$75,$1B,$1D,$1A,$41,$29,$02,$27,$12,$20,$38,$1F,$03,$34,$3B
    fcb $37,$22,$33,$B0,$3E,$06,$00,$01,$00,$02
tabela_comandos_musicais:
    fcb $02,$9B,$01,$4E,$06,$00,$01,$2D,$05,$00,$01,$5B,$01,$5A,$01,$30
    fcb $01,$81,$01,$24,$01,$23,$01,$3A,$01,$2E,$01,$35,$0C,$00,$01,$25
    fcb $01,$3F,$01,$44,$01,$82,$07,$00,$01,$26,$01,$27,$01,$28,$01,$29
    fcb $01,$2A,$01,$2B,$01,$2C,$01,$2F,$01,$4B,$01,$01,$01,$05,$01,$4F
    fcb $01,$51,$01,$50,$01,$06,$01,$53,$0B,$00,$01,$31,$01,$32,$01,$00
    fcb $02,$33,$02,$34,$01,$3B,$01,$3C,$01,$6F,$02,$0D,$04,$00,$02,$0C
    fcb $02,$18,$02,$19,$02,$38,$02,$39,$02,$3D,$02,$3E,$01,$71,$01,$62
    fcb $15,$01,$01,$04,$01,$1E,$01,$68,$01,$6A,$01,$6C,$19,$00,$01,$55
    fcb $00,$00,$02,$00,$1A,$00,$01,$56,$02,$10,$02,$11,$01,$4C,$01,$4D
    fcb $0A,$00,$01,$52,$01,$54,$01,$69,$01,$58,$01,$6E,$01,$73,$0B,$4E
    fcb $01,$60,$01,$61,$01,$80,$02,$91,$02,$92,$01,$5C,$01,$5E,$01,$70
    fcb $01,$72,$01,$78,$01,$7E,$02,$9C,$15,$04,$15,$08,$02,$30,$01,$36
    fcb $01,$37,$02,$4E,$01,$8F,$1C,$01,$02,$1C,$02,$21,$02,$42,$02,$47
    fcb $0B,$30,$0B,$3A,$0B,$4B,$01,$75,$0B,$2E,$09,$00,$15,$05,$0E,$09
    fcb $02,$01,$02,$06,$01,$03,$02,$05,$02,$04,$02,$1D,$02,$1E,$02,$22
    fcb $02,$35,$02,$3A,$01,$40,$02,$3F,$02,$43,$02,$44,$02,$48,$0D,$00
voz_dados_0:
    fcb $01,$FF,$00,$01,$C1,$00,$01,$12,$01,$10,$01,$12,$01,$10,$01,$12
    fcb $01,$10,$46,$01,$3C,$02,$01,$18,$00,$01,$12,$03,$10,$01,$12,$04
    fcb $10,$01,$12,$04,$10,$01,$12,$04,$10,$01,$2A,$04,$01,$0E,$05,$01
    fcb $0E,$04,$01,$12,$05,$10,$01,$0E,$01,$01,$0E,$06,$01,$0E,$02,$01
    fcb $12,$01,$10,$01,$12,$01,$10,$01,$12,$01,$10,$46,$01,$3C,$02,$01
    fcb $18,$00,$01,$12,$03,$10,$01,$12,$04,$10,$01,$12,$04,$10,$01,$12
    fcb $04,$10,$01,$2A,$04,$01,$0E,$05,$01,$0E,$04,$01,$12,$05,$10,$01
    fcb $0E,$01,$01,$0E,$06,$01,$0E,$02,$F0,$A6,$F0,$A6,$F0,$A6,$46,$01
    fcb $4D,$02,$A6,$01,$15,$03,$A6,$38,$A6,$38,$A6,$38,$A6,$01,$2A,$04
    fcb $01,$0E,$05,$01,$0E,$04,$5C,$A6,$01,$0E,$01,$01,$0E,$06,$01,$0E
    fcb $02,$F0,$A6,$F0,$A6,$F0,$A6,$46,$01,$4D,$07,$A6,$5C,$A6,$3A,$A6
    fcb $3A,$A6,$3A,$A6,$01,$2A,$08,$5E,$01,$0E,$08,$01,$15,$09,$A6,$01
    fcb $0E,$0A,$5E,$01,$0E,$0B,$F0,$A6,$F0,$A6,$F0,$A6,$46,$01,$4D,$02
    fcb $A6,$01,$15,$03,$A6,$38,$A6,$38,$A6,$38,$A6,$01,$2A,$04,$01,$0E
    fcb $05,$01,$0E,$04,$5C,$A6,$01,$0E,$01,$01,$0E,$06,$01,$0E,$02,$F0
    fcb $A6,$F0,$A6,$F0,$A6,$46,$01,$4D,$07,$A6,$5C,$A6,$3A,$A6,$3A,$A6
    fcb $3A,$A6,$01,$2A,$08,$5E,$01,$0E,$08,$01,$15,$09,$A6,$01,$0E,$0A
    fcb $5E,$01,$0E,$0B,$F0,$A6,$F0,$A6,$F0,$A6,$46,$01,$4D,$02,$A6,$01
    fcb $15,$03,$A6,$38,$A6,$38,$A6,$38,$A6,$01,$2A,$04,$01,$0E,$05,$01
    fcb $0E,$04,$5C,$A6,$01,$0E,$01,$01,$0E,$06,$01,$0E,$02,$F0,$A6,$F0
    fcb $A6,$F0,$A6,$46,$01,$4D,$07,$A6,$5C,$A6,$3A,$A6,$3A,$A6,$3A,$A6
    fcb $01,$2A,$08,$5E,$01,$0E,$08,$01,$15,$09,$A6,$01,$0E,$0A,$5E,$01
    fcb $0E,$0B,$F0,$A6,$F0,$A6,$F0,$A6,$46,$01,$4D,$02,$A6,$01,$15,$03
    fcb $A6,$38,$A6,$38,$A6,$38,$A6,$01,$2A,$04,$01,$0E,$05,$01,$0E,$04
    fcb $5C,$A6,$01,$0E,$01,$01,$0E,$06,$01,$0E,$02,$F0,$A6,$F0,$A6,$F0
    fcb $A6,$46,$01,$4D,$07,$A6,$5C,$A6,$3A,$A6,$3A,$A6,$3A,$A6,$01,$2A
    fcb $08,$5E,$01,$0E,$08,$01,$15,$09,$A6,$01,$0E,$0A,$5E,$01,$0E,$0B
    fcb $01,$0A,$01,$01,$01,$0C,$60,$01,$01,$0D,$60,$01,$01,$0C,$BA,$01
    fcb $01,$0D,$BA,$01,$01,$0C,$BA,$01,$01,$0D,$BA,$DE,$60,$DA,$60,$DA
    fcb $BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA
    fcb $BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA
    fcb $BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA
    fcb $BA,$DE,$BA,$DA,$01,$0A,$06,$01,$01,$0E,$62,$01,$01,$0F,$62,$01
    fcb $01,$0E,$C4,$01,$01,$0F,$C4,$01,$01,$10,$C4,$01,$01,$11,$C4,$08
    fcb $62,$0A,$62,$01,$02,$0F,$C4,$08,$C4,$0A,$C4,$08,$C4,$0A,$C4,$08
    fcb $C4,$0A,$C4,$08,$C4,$0A,$C4,$08,$C4,$0A,$C4,$08,$C4,$0A,$C4,$08
    fcb $C4,$0A,$C4,$08,$C4,$0A,$C4,$01,$01,$10,$01,$0A,$03,$01,$01,$12
    fcb $01,$02,$03,$01,$01,$13,$01,$02,$03,$01,$01,$12,$64,$01,$01,$13
    fcb $64,$01,$01,$14,$64,$01,$01,$15,$64,$01,$02,$14,$01,$02,$03,$01
    fcb $0A,$05,$01,$01,$16,$66,$01,$01,$17,$66,$01,$01,$16,$BC,$01,$01
    fcb $17,$BC,$01,$01,$18,$BC,$01,$01,$19,$BC,$E0,$66,$E2,$66,$01,$02
    fcb $17,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC
    fcb $E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC
    fcb $E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC
    fcb $E2,$BC,$E0,$BC,$E2,$01,$0A,$04,$01,$01,$1A,$68,$01,$01,$1B,$68
    fcb $01,$01,$1A,$F2,$01,$01,$1B,$F2,$01,$01,$1C,$F2,$01,$01,$1D,$F2
    fcb $48,$68,$6A,$68,$01,$02,$1B,$F2,$48,$F2,$6A,$F2,$48,$F2,$6A,$F2
    fcb $48,$F2,$6A,$F2,$48,$F2,$01,$0A,$1E,$01,$01,$1F,$6C,$01,$01,$20
    fcb $6C,$01,$01,$1F,$F4,$01,$01,$20,$F4,$01,$01,$21,$F4,$01,$01,$22
    fcb $F4,$4A,$6C,$6E,$6C,$01,$02,$20,$F4,$4A,$F4,$6E,$F4,$4A,$F4,$6E
    fcb $F4,$4A,$F4,$6E,$F4,$4A,$F4,$01,$0A,$01,$01,$01,$0C,$60,$01,$01
    fcb $0D,$60,$01,$01,$0C,$BA,$01,$01,$0D,$BA,$01,$01,$0C,$BA,$01,$01
    fcb $0D,$BA,$DE,$60,$DA,$60,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA
    fcb $DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA
    fcb $DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA
    fcb $DE,$BA,$DA,$BA,$DE,$BA,$DA,$BA,$DE,$BA,$DA,$01,$0A,$06,$01,$01
    fcb $0E,$62,$01,$01,$0F,$62,$01,$01,$0E,$C4,$01,$01,$0F,$C4,$01,$01
    fcb $10,$C4,$01,$01,$11,$C4,$08,$62,$0A,$62,$01,$02,$0F,$C4,$08,$C4
    fcb $0A,$C4,$08,$C4,$0A,$C4,$08,$C4,$0A,$C4,$08,$C4,$0A,$C4,$08,$C4
    fcb $0A,$C4,$08,$C4,$0A,$C4,$08,$C4,$0A,$C4,$08,$C4,$0A,$C4,$01,$01
    fcb $10,$01,$0A,$03,$01,$01,$12,$01,$02,$03,$01,$01,$13,$01,$02,$03
    fcb $01,$01,$12,$64,$01,$01,$13,$64,$01,$01,$14,$64,$01,$01,$15,$64
    fcb $01,$02,$14,$01,$02,$03,$01,$0A,$05,$01,$01,$16,$66,$01,$01,$17
    fcb $66,$01,$01,$16,$BC,$01,$01,$17,$BC,$01,$01,$18,$BC,$01,$01,$19
    fcb $BC,$E0,$66,$E2,$66,$01,$02,$17,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2
    fcb $BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2
    fcb $BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2
    fcb $BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$BC,$E0,$BC,$E2,$01,$0A,$04,$01
    fcb $01,$1A,$68,$01,$01,$1B,$68,$01,$01,$1A,$F2,$01,$01,$1B,$F2,$01
    fcb $01,$1C,$F2,$01,$01,$1D,$F2,$48,$68,$6A,$68,$01,$02,$1B,$F2,$48
    fcb $F2,$6A,$F2,$48,$F2,$6A,$F2,$48,$F2,$6A,$F2,$48,$F2,$01,$0A,$1E
    fcb $01,$01,$1F,$6C,$01,$01,$20,$6C,$01,$01,$1F,$F4,$01,$01,$20,$F4
    fcb $01,$01,$21,$F4,$01,$01,$22,$F4,$4A,$6C,$6E,$6C,$01,$02,$20,$F4
    fcb $4A,$F4,$6E,$F4,$4A,$F4,$6E,$F4,$4A,$F4,$6E,$F4,$4A,$F4,$01,$70
    fcb $01,$01,$70,$00,$00
voz_dados_1:
    fcb $94,$92,$9E,$01,$12,$00,$94,$92,$9E,$DC,$94,$92,$9E,$FC,$94,$92
    fcb $9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$DC,$94,$92
    fcb $9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92
    fcb $9E,$DC,$94,$92,$9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92
    fcb $9E,$DC,$94,$92,$9E,$DC,$94,$92,$9E,$DC,$94,$92,$9E,$DC,$94,$92
    fcb $9E,$01,$12,$00,$94,$92,$9E,$DC,$94,$92,$9E,$FC,$94,$92,$9E,$C8
    fcb $94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$DC,$94,$92,$9E,$DC
    fcb $94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$DC
    fcb $94,$92,$9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$DC
    fcb $94,$92,$9E,$DC,$94,$92,$9E,$DC,$94,$92,$9E,$DC,$94,$92,$9E,$FC
    fcb $94,$92,$9E,$FC,$94,$92,$9E,$FC,$94,$92,$9E,$C8,$94,$92,$9E,$C8
    fcb $94,$92,$9E,$FC,$94,$92,$9E,$FC,$94,$92,$9E,$C8,$94,$92,$9E,$DC
    fcb $94,$92,$9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$FC
    fcb $94,$92,$9E,$FC,$94,$92,$9E,$FC,$94,$92,$9E,$C8,$94,$92,$9E,$C8
    fcb $94,$92,$9E,$FC,$94,$92,$9E,$FC,$94,$92,$9E,$C8,$94,$92,$9E,$DC
    fcb $94,$92,$9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$FC
    fcb $94,$92,$9E,$FC,$94,$92,$9E,$FC,$94,$92,$9E,$C8,$94,$92,$9E,$C8
    fcb $94,$92,$9E,$C8,$94,$92,$9E,$DC,$94,$92,$9E,$DC,$94,$92,$9E,$C8
    fcb $94,$92,$9E,$DC,$94,$92,$9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$DC
    fcb $94,$92,$9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$94,$92,$9E,$FC
    fcb $94,$92,$9E,$FC,$94,$92,$9E,$FC,$94,$92,$9E,$C8,$94,$92,$9E,$C8
    fcb $94,$92,$9E,$FC,$94,$92,$9E,$FC,$94,$92,$9E,$C8,$94,$92,$9E,$DC
    fcb $94,$92,$9E,$DC,$94,$92,$9E,$C8,$94,$92,$9E,$C8,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92
    fcb $86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86
    fcb $84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84
    fcb $A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94
    fcb $92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2
    fcb $B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84
    fcb $86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86
    fcb $84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA
    fcb $AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98,$B6,$94,$92,$94
    fcb $9E,$92,$86,$84,$86,$84,$86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86
    fcb $84,$86,$84,$86,$84,$98,$B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84
    fcb $86,$84,$A8,$AA,$AC,$AE,$B0,$B2,$B4,$86,$84,$86,$84,$86,$84,$98
    fcb $B6,$94,$92,$94,$9E,$92,$86,$84,$86,$84,$86,$84,$01,$0A,$30,$CA
    fcb $3C,$CC,$3C,$CA,$8E,$CC,$8E,$01,$01,$33,$8E,$01,$01,$34,$8E,$D0
    fcb $3C,$D2,$3C,$01,$02,$32,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0
    fcb $8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0
    fcb $8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0
    fcb $8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$01,$0A,$35,$3E,$70,$40
    fcb $70,$3E,$9A,$40,$9A,$01,$01,$38,$9A,$01,$01,$39,$9A,$E4,$70,$E6
    fcb $70,$01,$02,$37,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6
    fcb $9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6
    fcb $9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6
    fcb $9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$01,$0A,$3A,$D4,$72,$D6,$72,$D4
    fcb $96,$D6,$96,$01,$01,$3D,$96,$01,$01,$3E,$96,$E8,$72,$EA,$72,$01
    fcb $02,$3C,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8
    fcb $96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8
    fcb $96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8
    fcb $96,$EA,$96,$E8,$96,$EA,$01,$0A,$3F,$74,$76,$01,$01,$41,$76,$74
    fcb $A0,$01,$01,$41,$A0,$01,$01,$42,$A0,$01,$01,$43,$A0,$4C,$76,$78
    fcb $76,$01,$02,$41,$A0,$4C,$A0,$78,$A0,$4C,$A0,$78,$A0,$4C,$A0,$78
    fcb $A0,$4C,$A0,$01,$0A,$44,$01,$01,$45,$7A,$01,$01,$46,$7A,$01,$01
    fcb $45,$A2,$01,$01,$46,$A2,$01,$01,$47,$A2,$01,$01,$48,$A2,$4E,$7A
    fcb $7C,$7A,$01,$02,$46,$A2,$4E,$A2,$7C,$A2,$4E,$A2,$7C,$A2,$4E,$A2
    fcb $7C,$A2,$4E,$A2,$01,$0A,$30,$CA,$3C,$CC,$3C,$CA,$8E,$CC,$8E,$01
    fcb $01,$33,$8E,$01,$01,$34,$8E,$D0,$3C,$D2,$3C,$01,$02,$32,$8E,$D0
    fcb $8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0
    fcb $8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0
    fcb $8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0
    fcb $8E,$D2,$01,$0A,$35,$3E,$70,$40,$70,$3E,$9A,$40,$9A,$01,$01,$38
    fcb $9A,$01,$01,$39,$9A,$E4,$70,$E6,$70,$01,$02,$37,$9A,$E4,$9A,$E6
    fcb $9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6
    fcb $9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6
    fcb $9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6,$9A,$E4,$9A,$E6
    fcb $01,$0A,$3A,$D4,$72,$D6,$72,$D4,$96,$D6,$96,$01,$01,$3D,$96,$01
    fcb $01,$3E,$96,$E8,$72,$EA,$72,$01,$02,$3C,$96,$E8,$96,$EA,$96,$E8
    fcb $96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8
    fcb $96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8
    fcb $96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$96,$E8,$96,$EA,$01,$0A
    fcb $3F,$74,$76,$01,$01,$41,$76,$74,$A0,$01,$01,$41,$A0,$01,$01,$42
    fcb $A0,$01,$01,$43,$A0,$4C,$76,$78,$76,$01,$02,$41,$A0,$4C,$A0,$78
    fcb $A0,$4C,$A0,$78,$A0,$4C,$A0,$78,$A0,$4C,$A0,$01,$0A,$44,$01,$01
    fcb $45,$7A,$01,$01,$46,$7A,$01,$01,$45,$A2,$01,$01,$46,$A2,$01,$01
    fcb $47,$A2,$01,$01,$48,$A2,$4E,$7A,$7C,$7A,$01,$02,$46,$A2,$4E,$A2
    fcb $7C,$A2,$4E,$A2,$7C,$A2,$4E,$A2,$7C,$A2,$4E,$A2,$A8,$AA,$AC,$AE
    fcb $B0,$B2,$B4,$01,$01,$49,$01,$68,$00,$01,$01,$4A,$92,$CE,$98,$CE
    fcb $98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE
    fcb $98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE,$98,$CE
    fcb $98,$CE,$98,$01,$48,$00,$00
voz_dados_2:
    fcb $01,$FF,$00,$01,$C1,$00,$8E,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC
    fcb $8E,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$7E,$96,$82,$01,$05,$3A,$A0
    fcb $BE,$01,$05,$3F,$8E,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$CA
    fcb $0C,$CA,$8E,$CC,$0E,$CC,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14,$C6
    fcb $82,$C0,$12,$C0,$82,$C6,$14,$C6,$98,$FE,$58,$06,$01,$01,$57,$06
    fcb $98,$18,$01,$01,$59,$18,$98,$8C,$8A,$01,$06,$5A,$8A,$01,$0B,$5A
    fcb $2A,$01,$01,$5D,$2A,$8C,$2C,$01,$01,$5F,$2C,$8C,$2A,$01,$01,$5D
    fcb $2A,$8C,$2C,$01,$01,$5F,$2C,$8C,$01,$37,$00,$96,$82,$52,$D4,$20
    fcb $D4,$96,$D6,$22,$D6,$96,$D4,$20,$D4,$96,$D6,$22,$D6,$96,$7E,$A0
    fcb $BE,$01,$05,$3F,$A2,$EE,$01,$05,$44,$96,$82,$52,$D4,$20,$D4,$96
    fcb $D6,$22,$D6,$96,$D4,$20,$D4,$96,$D6,$22,$D6,$9A,$98,$01,$0B,$35
    fcb $3E,$01,$01,$63,$3E,$9A,$40,$01,$01,$64,$40,$9A,$3E,$01,$01,$63
    fcb $3E,$9A,$40,$01,$01,$64,$40,$96,$82,$52,$D4,$20,$D4,$96,$D6,$22
    fcb $D6,$96,$01,$01,$65,$8C,$01,$05,$65,$96,$82,$52,$D4,$20,$D4,$96
    fcb $D6,$22,$D6,$96,$D4,$20,$D4,$96,$D6,$22,$D6,$A2,$EE,$01,$0B,$44
    fcb $01,$01,$45,$A0,$BE,$01,$0B,$3F,$74,$01,$01,$66,$8E,$01,$0B,$66
    fcb $01,$01,$67,$96,$82,$52,$D4,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14
    fcb $C6,$82,$C0,$12,$C0,$82,$C6,$14,$C6,$82,$7E,$8E,$B8,$01,$05,$30
    fcb $EE,$F6,$01,$05,$62,$BE,$16,$01,$0B,$4F,$F8,$01,$01,$6B,$F8,$BE
    fcb $FA,$01,$01,$6D,$FA,$BE,$F8,$01,$01,$6B,$F8,$BE,$FA,$01,$01,$6D
    fcb $FA,$B8,$1A,$54,$D8,$2E,$D8,$B8,$EC,$30,$EC,$B8,$D8,$2E,$D8,$B8
    fcb $EC,$30,$EC,$EE,$F6,$01,$0B,$62,$1C,$01,$01,$74,$1C,$EE,$56,$01
    fcb $01,$76,$56,$EE,$BE,$16,$01,$05,$4F,$EE,$F6,$01,$0B,$62,$1C,$98
    fcb $FE,$58,$06,$8E,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$CA,$0C
    fcb $CA,$8E,$CC,$0E,$CC,$B8,$1A,$54,$D8,$2E,$D8,$B8,$EC,$30,$EC,$B8
    fcb $D8,$2E,$D8,$B8,$EC,$30,$EC,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14
    fcb $C6,$82,$C0,$12,$C0,$82,$C6,$14,$C6,$82,$7E,$BE,$16,$01,$05,$4F
    fcb $EE,$F6,$01,$05,$62,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14,$C6,$82
    fcb $C0,$12,$C0,$82,$C6,$14,$C6,$FE,$01,$01,$77,$01,$0B,$55,$32,$F6
    fcb $01,$01,$79,$01,$0B,$68,$01,$01,$7A,$16,$01,$01,$7B,$01,$0B,$69
    fcb $01,$01,$7C,$C2,$01,$01,$7D,$01,$0B,$50,$34,$F6,$01,$01,$79,$01
    fcb $0B,$68,$01,$01,$7A,$FE,$01,$01,$77,$01,$0B,$55,$32,$C2,$01,$01
    fcb $7D,$01,$0B,$50,$34,$8A,$01,$01,$7F,$01,$0B,$5B,$24,$B8,$1A,$54
    fcb $D8,$82,$C2,$1E,$C0,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E
    fcb $82,$96,$A0,$8E,$82,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C
    fcb $98,$9A,$A2,$8C,$98,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A
    fcb $A4,$90,$82,$8A,$A4,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82
    fcb $8A,$8C,$90,$82,$8A,$8E,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E
    fcb $CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$7E,$96,$82,$01,$05,$3A,$A0,$BE
    fcb $01,$05,$3F,$8E,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$CA,$0C
    fcb $CA,$8E,$CC,$0E,$CC,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14,$C6,$82
    fcb $C0,$12,$C0,$82,$C6,$14,$C6,$98,$FE,$58,$06,$01,$01,$57,$06,$98
    fcb $18,$01,$01,$59,$18,$98,$8C,$8A,$01,$06,$5A,$8A,$01,$0B,$5A,$2A
    fcb $01,$01,$5D,$2A,$8C,$2C,$01,$01,$5F,$2C,$8C,$2A,$01,$01,$5D,$2A
    fcb $8C,$2C,$01,$01,$5F,$2C,$8C,$01,$37,$00,$96,$82,$52,$D4,$20,$D4
    fcb $96,$D6,$22,$D6,$96,$D4,$20,$D4,$96,$D6,$22,$D6,$96,$7E,$A0,$BE
    fcb $01,$05,$3F,$A2,$EE,$01,$05,$44,$96,$82,$52,$D4,$20,$D4,$96,$D6
    fcb $22,$D6,$96,$D4,$20,$D4,$96,$D6,$22,$D6,$9A,$98,$01,$0B,$35,$3E
    fcb $01,$01,$63,$3E,$9A,$40,$01,$01,$64,$40,$9A,$3E,$01,$01,$63,$3E
    fcb $9A,$40,$01,$01,$64,$40,$96,$82,$52,$D4,$20,$D4,$96,$D6,$22,$D6
    fcb $96,$01,$01,$65,$8C,$01,$05,$65,$96,$82,$52,$D4,$20,$D4,$96,$D6
    fcb $22,$D6,$96,$D4,$20,$D4,$96,$D6,$22,$D6,$A2,$EE,$01,$0B,$44,$01
    fcb $01,$45,$A0,$BE,$01,$0B,$3F,$74,$01,$01,$66,$8E,$01,$0B,$66,$01
    fcb $01,$67,$96,$82,$52,$D4,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14,$C6
    fcb $82,$C0,$12,$C0,$82,$C6,$14,$C6,$82,$7E,$8E,$B8,$01,$05,$30,$EE
    fcb $F6,$01,$05,$62,$BE,$16,$01,$0B,$4F,$F8,$01,$01,$6B,$F8,$BE,$FA
    fcb $01,$01,$6D,$FA,$BE,$F8,$01,$01,$6B,$F8,$BE,$FA,$01,$01,$6D,$FA
    fcb $B8,$1A,$54,$D8,$2E,$D8,$B8,$EC,$30,$EC,$B8,$D8,$2E,$D8,$B8,$EC
    fcb $30,$EC,$EE,$F6,$01,$0B,$62,$1C,$01,$01,$74,$1C,$EE,$56,$01,$01
    fcb $76,$56,$EE,$BE,$16,$01,$05,$4F,$EE,$F6,$01,$0B,$62,$1C,$98,$FE
    fcb $58,$06,$8E,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$CA,$0C,$CA
    fcb $8E,$CC,$0E,$CC,$B8,$1A,$54,$D8,$2E,$D8,$B8,$EC,$30,$EC,$B8,$D8
    fcb $2E,$D8,$B8,$EC,$30,$EC,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14,$C6
    fcb $82,$C0,$12,$C0,$82,$C6,$14,$C6,$82,$7E,$BE,$16,$01,$05,$4F,$EE
    fcb $F6,$01,$05,$62,$82,$C2,$1E,$C0,$12,$C0,$82,$C6,$14,$C6,$82,$C0
    fcb $12,$C0,$82,$C6,$14,$C6,$FE,$01,$01,$77,$01,$0B,$55,$32,$F6,$01
    fcb $01,$79,$01,$0B,$68,$01,$01,$7A,$16,$01,$01,$7B,$01,$0B,$69,$01
    fcb $01,$7C,$C2,$01,$01,$7D,$01,$0B,$50,$34,$F6,$01,$01,$79,$01,$0B
    fcb $68,$01,$01,$7A,$FE,$01,$01,$77,$01,$0B,$55,$32,$C2,$01,$01,$7D
    fcb $01,$0B,$50,$34,$8A,$01,$01,$7F,$01,$0B,$5B,$24,$B8,$1A,$54,$D8
    fcb $82,$C2,$1E,$C0,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82
    fcb $96,$A0,$8E,$82,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98,$9A,$A2,$8C,$98
    fcb $9A,$A2,$8C,$98,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4,$90,$82,$8A,$A4
    fcb $90,$82,$8A,$A4,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A,$8C,$90,$82,$8A
    fcb $8C,$90,$82,$8A,$8E,$B8,$01,$05,$30,$82,$C2,$01,$05,$4E,$EE,$F6
    fcb $01,$05,$62,$BE,$16,$01,$0B,$4F,$F8,$01,$01,$6B,$F8,$BE,$FA,$01
    fcb $01,$6D,$FA,$BE,$96,$82,$01,$05,$3A,$A0,$BE,$01,$05,$3F,$8E,$B8
    fcb $01,$05,$30,$EE,$F6,$01,$0B,$62,$1C,$01,$01,$74,$1C,$EE,$56,$01
    fcb $01,$76,$56,$EE,$82,$C2,$01,$05,$4E,$98,$FE,$58,$06,$01,$01,$57
    fcb $06,$98,$18,$01,$01,$59,$18,$01,$02,$2E,$FE,$58,$06,$01,$01,$57
    fcb $06,$98,$18,$01,$01,$59,$18,$98,$8C,$8A,$01,$06,$5A,$8A,$01,$0B
    fcb $5A,$2A,$01,$01,$5D,$2A,$8C,$2C,$01,$01,$5F,$2C,$8C,$2A,$01,$01
    fcb $5D,$2A,$8C,$2C,$01,$01,$5F,$2C,$8A,$01,$01,$7F,$01,$05,$5B,$EE
    fcb $F6,$01,$05,$62,$BE,$16,$01,$05,$4F,$82,$C2,$01,$05,$4E,$EE,$F6
    fcb $01,$05,$62,$98,$FE,$01,$05,$2E,$82,$C2,$01,$05,$4E,$8E,$B8,$01
    fcb $06,$30,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$8C,$8A,$01,$05
    fcb $5A,$8E,$B8,$50,$CA,$0C,$CA,$8E,$CC,$0E,$CC,$8E,$CA,$0C,$CA,$8E
    fcb $CC,$0E,$CC,$8E,$01,$1B,$00,$8E,$B8,$50,$CA,$82,$C2,$1E,$C0,$98
    fcb $FE,$58,$06,$01,$01,$57,$06,$98,$18,$01,$01,$59,$18,$98,$06,$01
    fcb $01,$57,$06,$98,$18,$01,$01,$59,$18,$EE,$F6,$01,$05,$62,$82,$C2
    fcb $1E,$C0,$BE,$16,$01,$0B,$4F,$F8,$EE,$F6,$01,$0B,$62,$1C,$98,$FE
    fcb $58,$06,$82,$C2,$01,$05,$4E,$8E,$B8,$50,$CA,$82,$C2,$1E,$C0,$EE
    fcb $F6,$01,$0B,$62,$1C,$BE,$16,$01,$0B,$4F,$F8,$8A,$01,$01,$7F,$01
    fcb $05,$5B,$B8,$1A,$54,$D8,$FE,$01,$01,$77,$01,$0B,$55,$32,$B8,$1A
    fcb $54,$D8,$2E,$D8,$B8,$EC,$30,$EC,$B8,$C2,$01,$01,$7D,$01,$0B,$50
    fcb $34,$FE,$01,$01,$77,$01,$0B,$55,$32,$01,$01,$83,$32,$FE,$01,$01
    fcb $84,$01,$01,$85,$01,$01,$84,$FE,$32,$01,$01,$83,$32,$FE,$01,$01
    fcb $84,$01,$01,$85,$01,$01,$84,$F6,$01,$01,$79,$01,$05,$68,$16,$01
    fcb $01,$7B,$01,$0B,$69,$01,$01,$7C,$F6,$01,$01,$79,$01,$0B,$68,$01
    fcb $01,$7A,$01,$01,$86,$01,$01,$7A,$F6,$01,$01,$87,$01,$01,$88,$01
    fcb $01,$87,$F6,$FE,$01,$01,$77,$01,$0B,$55,$32,$C2,$01,$01,$7D,$01
    fcb $0B,$50,$34,$B8,$1A,$54,$D8,$1A,$01,$01,$89,$01,$0B,$6E,$01,$01
    fcb $8A,$01,$01,$8B,$01,$01,$8A,$1A,$01,$01,$8C,$01,$01,$8D,$01,$01
    fcb $8C,$1A,$01,$01,$8A,$01,$01,$8B,$01,$01,$8A,$1A,$01,$01,$8C,$01
    fcb $01,$8D,$01,$01,$8C,$B8,$1A,$01,$05,$4B,$8A,$01,$01,$7F,$01,$0B
    fcb $5B,$24,$B8,$1A,$54,$D8,$2E,$D8,$B8,$EC,$30,$EC,$B8,$D8,$2E,$D8
    fcb $B8,$EC,$30,$EC,$B8,$84,$8A,$01,$01,$7F,$01,$05,$5B,$BE,$16,$01
    fcb $0B,$4F,$F8,$8A,$01,$01,$7F,$01,$0B,$5B,$24,$01,$01,$8E,$24,$8A
    fcb $44,$01,$01,$90,$44,$8A,$24,$01,$01,$8E,$24,$8A,$44,$01,$01,$90
    fcb $44,$8A,$84,$BE,$16,$01,$05,$4F,$EE,$F6,$01,$0B,$62,$1C,$BE,$16
    fcb $01,$0B,$4F,$F8,$01,$01,$6B,$F8,$BE,$FA,$01,$01,$6D,$FA,$BE,$F8
    fcb $01,$01,$6B,$F8,$BE,$FA,$01,$01,$6D,$FA,$82,$C2,$01,$05,$4E,$98
    fcb $FE,$58,$06,$82,$C2,$1E,$C0,$01,$0A,$4E,$C0,$42,$C6,$01,$0A,$2E
    fcb $06,$01,$02,$2E,$18,$01,$0A,$62,$1C,$01,$02,$62,$56,$01,$0A,$4E
    fcb $C0,$42,$C6,$42,$C0,$82,$C6,$82,$01,$01,$91,$82,$01,$01,$92,$82
    fcb $26,$42,$28,$42,$01,$02,$53,$82,$26,$82,$28,$82,$26,$82,$28,$82
    fcb $26,$82,$28,$82,$26,$82,$28,$82,$26,$82,$28,$82,$26,$82,$28,$01
    fcb $0A,$5B,$24,$01,$02,$5B,$44,$01,$0A,$4E,$C0,$42,$C6,$01,$0A,$5B
    fcb $24,$01,$02,$5B,$44,$01,$0A,$4B,$D8,$01,$02,$4B,$EC,$01,$02,$4B
    fcb $D8,$B8,$EC,$B8,$01,$01,$93,$B8,$01,$01,$94,$B8,$01,$02,$93,$01
    fcb $02,$4B,$01,$02,$94,$01,$02,$4B,$01,$02,$71,$B8,$01,$02,$93,$B8
    fcb $01,$02,$94,$B8,$01,$02,$93,$B8,$01,$02,$94,$B8,$01,$02,$93,$B8
    fcb $01,$02,$94,$B8,$01,$02,$93,$B8,$01,$02,$94,$B8,$01,$02,$93,$B8
    fcb $01,$02,$94,$B8,$01,$02,$93,$B8,$01,$02,$94,$01,$0A,$4B,$D8,$01
    fcb $02,$4B,$EC,$01,$0A,$4F,$F8,$01,$02,$4F,$FA,$01,$0A,$5B,$24,$01
    fcb $02,$5B,$44,$01,$0A,$4E,$C0,$42,$C6,$42,$C0,$82,$C6,$82,$01,$01
    fcb $91,$82,$01,$01,$92,$82,$26,$42,$28,$42,$01,$02,$53,$82,$26,$82
    fcb $28,$82,$26,$82,$28,$82,$26,$82,$28,$82,$26,$82,$28,$82,$26,$82
    fcb $28,$82,$26,$82,$28,$01,$0A,$5B,$24,$01,$02,$5B,$44,$01,$0A,$4F
    fcb $F8,$01,$02,$4F,$FA,$01,$0A,$5B,$24,$01,$02,$5B,$44,$01,$0A,$4F
    fcb $F8,$01,$02,$4F,$FA,$01,$0A,$62,$1C,$01,$02,$62,$56,$01,$0A,$4E
    fcb $C0,$42,$C6,$01,$0A,$62,$1C,$01,$02,$62,$56,$01,$0A,$2E,$06,$01
    fcb $02,$2E,$18,$01,$0A,$4E,$C0,$42,$C6,$01,$0A,$2E,$06,$01,$02,$2E
    fcb $18,$01,$0A,$5A,$2A,$01,$02,$5A,$2C,$01,$0A,$30,$CA,$3C,$CC,$3C
    fcb $CA,$8E,$CC,$8E,$01,$01,$33,$8E,$01,$01,$34,$8E,$D0,$3C,$D2,$3C
    fcb $01,$02,$32,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E
    fcb $D0,$8E,$D2,$8E,$D0,$8E,$D2,$8E,$D0,$8E,$D2,$01,$0A,$5B,$24,$01
    fcb $02,$5B,$44,$01,$0A,$4B,$D8,$01,$02,$4B,$EC,$01,$0A,$62,$1C,$01
    fcb $02,$62,$56,$01,$0A,$4F,$F8,$01,$02,$4F,$FA,$01,$02,$4F,$F8,$BE
    fcb $FA,$BE,$01,$01,$95,$BE,$01,$01,$96,$BE,$01,$02,$95,$01,$02,$4F
    fcb $01,$02,$96,$01,$02,$4F,$01,$02,$6C,$BE,$01,$02,$95,$BE,$01,$02
    fcb $96,$BE,$01,$02,$95,$BE,$01,$02,$96,$BE,$01,$02,$95,$BE,$01,$02
    fcb $96,$BE,$01,$02,$95,$BE,$01,$02,$96,$BE,$01,$02,$95,$BE,$01,$02
    fcb $96,$BE,$01,$02,$95,$BE,$01,$02,$96,$01,$0A,$4B,$D8,$01,$02,$4B
    fcb $EC,$01,$0A,$55,$32,$01,$02,$55,$01,$01,$84,$01,$0A,$5B,$24,$01
    fcb $02,$5B,$44,$01,$0A,$50,$34,$01,$02,$50,$01,$01,$97,$01,$02,$50
    fcb $34,$C2,$01,$01,$97,$C2,$01,$01,$98,$C2,$01,$01,$99,$C2,$01,$02
    fcb $98,$01,$02,$50,$01,$02,$99,$01,$02,$50,$01,$02,$97,$C2,$01,$02
    fcb $98,$C2,$01,$02,$99,$C2,$01,$02,$98,$C2,$01,$02,$99,$C2,$01,$02
    fcb $98,$C2,$01,$02,$99,$C2,$01,$02,$98,$C2,$01,$02,$99,$C2,$01,$02
    fcb $98,$C2,$01,$02,$99,$C2,$01,$02,$98,$C2,$01,$02,$99,$01,$0A,$50
    fcb $34,$01,$02,$50,$01,$01,$97,$01,$0A,$55,$32,$01,$02,$55,$01,$01
    fcb $84,$01,$0A,$50,$34,$01,$02,$50,$01,$01,$97,$01,$0A,$68,$01,$01
    fcb $7A,$01,$02,$68,$01,$01,$87,$01,$0A,$69,$01,$01,$7C,$01,$02,$69
    fcb $01,$01,$9A,$01,$0A,$55,$32,$01,$02,$55,$01,$01,$84,$01,$0A,$50
    fcb $34,$01,$02,$50,$01,$01,$97,$01,$0A,$4B,$D8,$01,$02,$4B,$EC,$82
    fcb $BE,$B8,$C2,$82,$BE,$B8,$C2,$82,$BE,$B8,$C2,$82,$F8,$2E,$34,$82
    fcb $FA,$30,$01,$01,$97,$82,$F8,$2E,$34,$82,$FA,$30,$01,$01,$97,$82
    fcb $01,$53,$00,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96,$A0,$8E,$82,$96
    fcb $74,$0C,$C0,$96,$01,$01,$41,$0E,$C6,$96,$74,$0C,$C0,$96,$01,$01
    fcb $41,$0E,$C6,$96,$01,$53,$00,$00
voz_dados_3:
    fcb $01,$03,$00,$80,$01,$13,$00,$80,$02,$80,$CE,$80,$04,$80,$5A,$80
    fcb $CE,$80,$5A,$80,$CE,$80,$9C,$80,$88,$80,$02,$80,$CE,$80,$9C,$80
    fcb $5A,$80,$CE,$80,$9C,$80,$88,$80,$02,$80,$CE,$80,$5A,$80,$CE,$80
    fcb $5A,$80,$CE,$80,$88,$80,$02,$80,$CE,$80,$88,$80,$88,$80,$01,$13
    fcb $00,$80,$02,$80,$CE,$80,$04,$80,$5A,$80,$CE,$80,$5A,$80,$CE,$80
    fcb $9C,$80,$88,$80,$02,$80,$CE,$80,$9C,$80,$5A,$80,$CE,$80,$9C,$80
    fcb $88,$80,$02,$80,$CE,$80,$9C,$80,$5A,$80,$CE,$80,$88,$80,$02,$80
    fcb $CE,$80,$88,$80,$88,$80,$04,$80,$04,$80,$04,$80,$9C,$80,$9C,$80
    fcb $04,$80,$04,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$9C,$80,$04,$80
    fcb $04,$80,$04,$80,$9C,$80,$9C,$80,$04,$80,$04,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$9C,$80,$04,$80,$04,$80,$04,$80,$9C,$80,$9C,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$9C,$80,$04,$80,$04,$80,$04,$80,$9C,$80,$9C,$80
    fcb $04,$80,$04,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$01,$11,$00,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80
    fcb $88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80
    fcb $9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80
    fcb $88,$80,$9C,$80,$88,$80,$88,$80,$9C,$80,$88,$80,$88,$80,$01,$FF
    fcb $00,$01,$FF,$00,$01,$FF,$00,$01,$F9,$00,$36,$02,$36,$02,$36,$02
    fcb $36,$02,$36,$02,$36,$02,$36,$02,$36,$02,$36,$02,$36,$02,$36,$02
    fcb $36,$02,$36,$01,$3C,$00,$00
; Banco de amostras da percussão PCM, gerado por musica_avaliacao.py.
som_pcm_tabelas:
 fdb som_pcm_silencio+128,som_pcm_fechado+128,som_pcm_aberto+128
som_pcm_silencio:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
som_pcm_fechado:
    fcb $08,$0C,$0C,$0C,$1C,$10,$10,$00,$0C,$18,$10,$00,$18,$00,$14,$0C
    fcb $0C,$00,$14,$0C,$0C,$0C,$0C,$00,$10,$00,$08,$10,$08,$00,$10,$08
    fcb $00,$04,$0C,$00,$04,$0C,$00,$0C,$00,$04,$0C,$00,$04,$04,$04,$08
    fcb $00,$04,$04,$04,$04,$08,$04,$00,$04,$04,$04,$08,$00,$08,$00,$04
    fcb $04,$00,$04,$04,$04,$00,$04,$04,$00,$04,$00,$04,$04,$00,$00,$00
    fcb $00,$00,$04,$00,$00,$00,$00,$00,$04,$00,$00,$00,$04,$00,$00,$00
    fcb $04,$00,$00,$04,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
som_pcm_aberto:
    fcb $08,$0C,$0C,$0C,$20,$14,$10,$00,$0C,$1C,$10,$00,$1C,$00,$1C,$10
    fcb $10,$00,$1C,$10,$10,$10,$10,$00,$18,$00,$0C,$18,$10,$00,$18,$10
    fcb $00,$08,$18,$00,$08,$18,$00,$18,$00,$08,$18,$00,$08,$08,$08,$14
    fcb $00,$08,$08,$08,$08,$14,$0C,$00,$08,$08,$08,$14,$00,$14,$00,$08
    fcb $14,$00,$08,$10,$0C,$00,$10,$0C,$00,$10,$00,$10,$08,$00,$08,$08
    fcb $08,$08,$10,$00,$08,$08,$08,$08,$10,$08,$00,$04,$10,$08,$00,$04
    fcb $0C,$00,$04,$0C,$00,$04,$0C,$08,$00,$0C,$00,$0C,$00,$0C,$00,$04
    fcb $04,$04,$04,$04,$04,$0C,$00,$04,$0C,$08,$08,$08,$08,$00,$0C,$00
    fcb $04,$04,$04,$0C,$00,$04,$04,$08,$04,$00,$04,$08,$00,$08,$00,$08
    fcb $00,$08,$00,$04,$08,$04,$04,$00,$08,$00,$04,$08,$04,$04,$04,$04
    fcb $04,$00,$04,$08,$04,$04,$00,$08,$00,$04,$08,$04,$00,$04,$04,$08
    fcb $04,$00,$08,$04,$04,$00,$08,$00,$04,$08,$00,$08,$04,$04,$04,$00
    fcb $04,$04,$04,$04,$00,$04,$00,$04,$04,$04,$00,$04,$00,$04,$04,$04
    fcb $04,$04,$00,$04,$04,$00,$04,$04,$00,$04,$04,$04,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
som_onda_quadrada:
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40,$40
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
som_onda_triangular:
    fcb $40,$40,$40,$40,$3C,$3C,$3C,$3C,$3C,$3C,$3C,$3C,$38,$38,$38,$38
    fcb $38,$38,$38,$38,$34,$34,$34,$34,$34,$34,$34,$34,$30,$30,$30,$30
    fcb $30,$30,$30,$30,$2C,$2C,$2C,$2C,$2C,$2C,$2C,$2C,$28,$28,$28,$28
    fcb $28,$28,$28,$28,$24,$24,$24,$24,$24,$24,$24,$24,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$1C,$1C,$1C,$1C,$1C,$1C,$1C,$1C,$18,$18,$18,$18
    fcb $18,$18,$18,$18,$14,$14,$14,$14,$14,$14,$14,$14,$10,$10,$10,$10
    fcb $10,$10,$10,$10,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$08,$08,$08,$08
    fcb $08,$08,$08,$08,$04,$04,$04,$04,$04,$04,$04,$04,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$04,$04,$04,$04,$04,$04,$04,$04,$08,$08,$08,$08
    fcb $08,$08,$08,$08,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$10,$10,$10,$10
    fcb $10,$10,$10,$10,$14,$14,$14,$14,$14,$14,$14,$14,$18,$18,$18,$18
    fcb $18,$18,$18,$18,$1C,$1C,$1C,$1C,$1C,$1C,$1C,$1C,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$24,$24,$24,$24,$24,$24,$24,$24,$28,$28,$28,$28
    fcb $28,$28,$28,$28,$2C,$2C,$2C,$2C,$2C,$2C,$2C,$2C,$30,$30,$30,$30
    fcb $30,$30,$30,$30,$34,$34,$34,$34,$34,$34,$34,$34,$38,$38,$38,$38
    fcb $38,$38,$38,$38,$3C,$3C,$3C,$3C,$3C,$3C,$3C,$3C,$40,$40,$40,$40
; --- Banco PCM de efeitos ---
; Rajadas AYFX convertidas para PCM por efeitos_sg24.py.
; Pares de ponteiros: início e fim exclusivo de cada efeito.
tabela_efeitos:
    fdb efeito_1,efeito_1_fim
    fdb efeito_2,efeito_2_fim
    fdb efeito_3,efeito_3_fim
    fdb efeito_4,efeito_4_fim
    fdb efeito_5,efeito_5_fim
    fdb efeito_6,efeito_6_fim
    fdb efeito_7,efeito_7_fim
    fdb efeito_8,efeito_8_fim
    fdb efeito_9,efeito_9_fim
    fdb efeito_10,efeito_10_fim
    fdb efeito_11,efeito_11_fim
    fdb efeito_12,efeito_12_fim
efeito_1:
    fcb $54,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$10,$01,$00,$00,$00
efeito_1_fim:
efeito_2:
    fcb $84,$06,$60,$48,$02,$82,$08,$40,$66,$04,$80,$28,$20,$84,$05,$50
    fcb $47,$02,$72,$07,$40,$55,$04,$70,$27,$20,$74,$05,$80,$06,$82,$06
    fcb $82,$06,$84,$00,$88,$00,$88,$20,$68,$20,$27,$70,$07,$70,$07,$70
    fcb $05,$75,$02,$77,$00,$77,$00,$77,$40,$86,$06,$80,$48,$22,$84,$06
    fcb $60,$48,$02,$82,$08,$40,$55,$04,$70,$27,$20,$74,$05,$50,$47,$02
    fcb $72,$07,$40,$55,$02,$88,$00,$88,$00,$88,$00,$28,$60,$28,$60,$08
    fcb $80,$08,$75,$02,$75,$02,$75,$00,$77,$40,$47,$40,$27,$50,$27,$50
    fcb $05,$40,$45,$02,$51,$15,$20,$54,$04,$50,$25,$11,$52,$05,$40,$82
    fcb $28,$04,$60,$84,$28,$60,$84,$28,$24,$60,$64,$08,$60,$64,$08,$24
    fcb $80,$66,$08,$80,$66,$08,$22,$80,$46,$08,$80,$46,$08,$42,$82,$46
    fcb $06,$72,$47,$05,$50,$54,$07,$22,$24,$70,$55,$05,$40,$72,$27,$47
    fcb $04,$50,$54,$07,$22,$72,$70,$45,$05,$40,$72,$27,$24,$04,$50,$54
    fcb $07,$42,$72,$47,$45,$05,$42,$72,$47,$05,$40,$47,$05,$40,$72,$27
    fcb $05,$50,$27,$05,$50,$74,$27,$04,$50,$27,$04,$50,$54,$27,$24,$70
    fcb $27,$24,$70,$54,$07,$22,$70,$05,$11,$51,$25,$04,$40,$52,$52,$15
    fcb $12,$50,$44,$04,$20,$21,$51,$25,$04,$40,$42,$05,$15,$12,$50,$24
    fcb $04,$20,$51,$51,$25,$02,$40,$42,$05,$11,$12,$40,$33,$04,$11,$40
    fcb $23,$11,$40,$23,$04,$21,$41,$24,$21,$41,$23,$03,$20,$41,$14,$20
    fcb $41,$24,$03,$30,$42,$14,$30,$41,$14,$02,$30,$32,$14,$20,$22,$03
    fcb $11,$31,$23,$02,$02,$20,$31,$13,$12,$30,$22,$22,$03,$21,$31,$23
    fcb $02,$20,$20,$32,$13,$12,$30,$22,$02,$03,$21,$31,$23,$02,$20,$22
    fcb $32,$13,$11,$30,$22,$02,$20,$21,$31,$22,$02,$20,$31,$13,$20,$31
    fcb $23,$02,$20,$32,$13,$20,$31,$13,$02,$20,$22,$13,$20,$32,$13,$12
    fcb $30,$22,$03,$20,$22,$03,$11,$30,$22,$03,$30,$22,$03,$21,$30,$22
    fcb $02,$20,$12,$02,$20,$21,$02,$00,$01,$20,$22,$02,$10,$20,$02,$12
    fcb $02,$20,$21,$02,$00,$20,$20,$22,$02,$10,$20,$02,$01,$02,$20,$21
    fcb $02,$00,$20,$12,$12,$02,$10,$20,$02,$01,$20,$20,$21,$02,$00,$20
    fcb $12,$02,$01,$00,$10,$01,$01,$10,$10,$01,$10,$10,$01,$00,$10,$10
    fcb $00,$10,$10,$01,$00,$10,$10,$00,$10,$10,$01,$00,$10,$11,$00,$10
    fcb $11,$01,$00,$10,$01,$00,$10,$01,$01,$00,$10,$01,$00,$10,$01,$01
    fcb $00,$10,$01,$22,$22,$22,$42,$24,$22,$22
efeito_2_fim:
efeito_3:
    fcb $84,$06,$60,$48,$02,$82,$08,$40,$66,$04,$80,$28,$20,$84,$04,$40
    fcb $25,$01,$51,$05,$20,$44,$02,$50,$15,$10,$52,$04,$80,$06,$82,$06
    fcb $82,$06,$84,$00,$88,$00,$88,$20,$68,$20,$15,$50,$05,$50,$05,$50
    fcb $04,$54,$01,$55,$00,$55,$00,$55,$42,$80,$46,$06,$42,$82,$48,$42
    fcb $82,$48,$06,$40,$82,$28,$40,$82,$28,$06,$60,$84,$28,$60,$84,$28
    fcb $04,$60,$64,$08,$60,$64,$28,$24,$80,$66,$08,$50,$44,$05,$20,$51
    fcb $15,$02,$04,$40,$42,$05,$11,$50,$25,$44,$04,$20,$51,$15,$02,$50
    fcb $40,$42,$05,$11,$51,$25,$04,$04,$20,$51,$15,$12,$50,$44,$32,$04
    fcb $12,$40,$33,$04,$21,$33,$04,$11,$40,$23,$03,$21,$23,$04,$21,$41
    fcb $24,$03,$20,$23,$03,$20,$41,$14,$03,$30,$24,$03,$30,$42,$14,$02
    fcb $30,$13,$12,$30,$22,$03,$20,$31,$31,$23,$02,$20,$32,$03,$11,$12
    fcb $30,$22,$02,$20,$31,$13,$23,$02,$20,$22,$03,$11,$30,$30,$22,$02
    fcb $20,$31,$13,$12,$02,$20,$32,$13,$12,$20,$22,$02,$20,$22,$03,$12
    fcb $30,$22,$12,$30,$22,$03,$11,$30,$22,$11,$30,$22,$03,$21,$31,$22
    fcb $21,$31,$22,$02,$20,$31,$23,$10,$20,$02,$01,$20,$22,$02,$02,$00
    fcb $20,$12,$02,$20,$21,$20,$02,$01,$20,$22,$02,$10,$10,$20,$12,$02
    fcb $20,$21,$02,$02,$01,$20,$12,$02,$10,$20,$10,$01,$01,$00,$10,$01
    fcb $01,$10,$01,$01,$10,$10,$01,$00,$10,$01,$00,$10,$10,$01,$00,$10
    fcb $01,$00,$10,$10,$01,$00,$10,$01,$00,$10,$11,$01,$00,$22,$22,$22
    fcb $21,$22,$12,$24
efeito_3_fim:
efeito_4:
    fcb $AA,$AA,$AA,$AA,$AA,$AA,$AA,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$99,$99,$99,$99,$20,$00,$00,$99,$99,$99,$99
    fcb $99,$20,$00,$94,$00,$00,$00,$00,$00,$00,$00,$00,$29,$99,$99,$99
    fcb $99,$94,$00,$00,$00,$00,$00,$00,$99,$99,$99,$99,$99,$99,$20,$99
    fcb $99,$99,$99,$99,$99,$99,$88,$88,$88,$88,$88,$84,$00,$40,$00,$00
    fcb $00,$00,$00,$00,$88,$88,$88,$88,$88,$88,$88,$00,$00,$00,$00,$00
    fcb $48,$88,$00,$00,$00,$00,$00,$00,$02,$00,$00,$00,$00,$02,$77,$77
    fcb $55,$55,$55,$55,$55,$55,$55,$00,$00,$00,$00,$00,$00,$00,$44,$44
    fcb $30,$00,$00,$00,$00,$44,$41,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$13,$33,$33,$33,$22,$22,$21,$00,$00,$00
    fcb $00,$22,$22,$22,$22,$22,$22,$00,$00,$00,$01,$00,$10,$00,$00
efeito_4_fim:
efeito_5:
    fcb $FF,$FF,$FF,$F8,$00,$00,$00,$80,$00,$00,$00,$FF,$FF,$FF,$8F,$FF
    fcb $40,$00,$FF,$FB,$00,$0B,$FF,$F0,$00,$4F,$FF,$80,$00,$00,$03,$DD
    fcb $DD,$DD,$DD,$00,$00,$00,$AD,$DD,$DD,$DD,$00,$00,$6D,$DD,$DD,$DD
    fcb $00,$DD,$DD,$D3,$00,$00,$00,$3D,$00,$0C,$CC,$90,$00,$6C,$CC,$00
    fcb $06,$CC,$C3,$00,$0C,$CC,$C6,$00,$00,$00,$00,$00,$3C,$CC,$30,$00
    fcb $00,$00,$00,$06,$A8,$00,$00,$00,$08,$AA,$AA,$00,$5A,$AA,$AA,$AA
    fcb $00,$00,$A5,$00,$08,$AA,$A0,$00,$2A,$AA,$20,$00,$AA,$A8,$00,$05
    fcb $99,$99,$99,$99,$40,$00,$00,$99,$99,$99,$99,$92,$00,$00,$99,$99
    fcb $99,$40,$00,$00,$00,$00,$00,$00,$07,$99,$99,$99,$88,$86,$00,$04
    fcb $88,$82,$00,$28,$88,$40,$00,$68,$88,$00,$00,$00,$48,$88,$88,$88
    fcb $88,$00,$00,$08,$88,$88,$88,$88,$00,$02,$77,$77,$77,$72,$00,$77
    fcb $77,$40,$00,$00,$00,$77,$00,$47,$77,$20,$00,$77,$75,$00,$07,$77
    fcb $50,$00,$47,$77,$10,$00,$00,$00,$00,$02,$55,$50,$00,$00,$00,$00
    fcb $00,$45,$50,$00,$00,$00,$25,$55,$55,$01,$55,$55,$55,$51,$00,$00
    fcb $40,$00,$14,$44,$20,$00,$34,$43,$00,$02,$44,$41,$00,$04,$44,$44
    fcb $44,$41,$00,$00,$00,$44,$44,$44,$44,$00,$00,$00,$33,$33,$32,$00
    fcb $00,$00,$02,$00,$00,$00,$23,$33,$33,$33,$33,$32,$00,$02,$33,$30
    fcb $00,$23,$33,$00,$01,$33,$32,$00,$00,$02,$33,$33,$33,$33,$33,$00
    fcb $01,$33,$33,$33,$33,$33,$00,$03,$33,$33,$33,$20,$00,$33,$32,$00
    fcb $00,$00,$03,$33,$00,$22,$22,$00,$01,$22,$20,$00,$02,$22,$10,$00
    fcb $22,$22,$00,$00,$00,$00,$00,$22,$22,$00,$00,$00,$00,$00,$02,$22
    fcb $00,$00,$00,$00,$11,$11,$11,$01,$11,$11,$11,$00,$00,$00,$10,$00
    fcb $01,$11,$00,$00,$11,$10,$00,$01,$11,$10,$00,$01,$11,$11,$11,$00
    fcb $00,$00,$00,$11,$11,$11,$10,$00,$00,$00,$11,$11,$10,$00,$00,$00
    fcb $01,$00,$00,$00,$11,$11,$11,$10,$11,$11,$11,$00,$00,$00,$00,$00
    fcb $00,$00,$01,$11,$11,$11,$11,$11,$11,$10,$00,$00,$00,$10,$00,$00
    fcb $00,$11,$11,$11,$01,$11,$11,$11,$10,$00,$00
efeito_5_fim:
efeito_6:
    fcb $55,$55,$20,$00,$04,$55,$54,$27,$77,$74,$00,$00,$57,$77,$00,$00
    fcb $57,$77,$72,$00,$00,$07,$77,$75,$00,$00,$27,$77,$77,$77,$70,$00
    fcb $02,$77,$77,$04,$77,$77,$40,$00,$04,$77,$40,$00,$04,$77,$77,$40
    fcb $00,$02,$77,$77,$70,$00,$00,$57,$57,$77,$74,$00,$00,$27,$77,$05
    fcb $77,$77,$40,$00,$00,$77,$00,$00,$47,$77,$77,$00,$00,$77,$77,$50
    fcb $00,$00,$57,$77,$74,$00,$00,$07,$77,$77,$50,$40,$00,$00,$57,$77
    fcb $75,$00,$75,$00,$00,$04,$77,$77,$72,$77,$77,$72,$00,$00,$07,$77
    fcb $00,$00,$07,$77,$77,$50,$00,$07,$77,$77,$70,$00,$00,$27,$77,$77
    fcb $70,$00,$00,$07,$77,$77,$77,$70,$00,$00,$07,$77,$27,$77,$77,$70
    fcb $00,$00,$05,$00,$00,$27,$77,$77,$70,$00,$77,$77,$40,$00,$00,$07
    fcb $77,$00,$00,$00,$57,$77,$77,$50,$00,$04,$77,$77,$77,$00,$00,$00
    fcb $47,$77,$77,$72,$00,$00,$00,$04,$77,$77,$77,$00,$00,$00,$00,$00
    fcb $57,$77,$77,$70,$77,$77,$20,$00,$00,$07,$77,$00,$07,$77,$77,$75
    fcb $00,$00,$55,$20,$00,$00,$02,$55,$55,$00,$00,$44,$44,$44,$40,$00
    fcb $23,$33,$33,$31,$00,$00,$00,$33,$33,$31,$00,$00,$00,$23,$33,$33
    fcb $30,$00,$00,$00,$23,$22,$22,$22,$10,$00,$00,$00,$00,$22,$22,$22
    fcb $21,$00,$00,$00,$00,$00,$01,$11,$11,$11,$11,$11,$11,$00,$00,$00
    fcb $00,$00,$00,$00,$01,$11,$11,$11,$00,$11,$11,$11,$10,$00,$00,$11
    fcb $11,$10,$00,$00,$00,$01,$11,$10,$00,$00,$00,$01,$11,$11,$10,$00
    fcb $00,$00,$01,$11,$11,$11,$00,$00,$00,$00,$01
efeito_6_fim:
efeito_7:
    fcb $F0,$00,$00,$00,$00,$00,$00,$0F,$00,$00,$00,$00,$00,$0F,$00,$B4
    fcb $00,$04,$B0,$00,$00,$00,$00,$88,$04,$00,$04,$FF,$00,$00,$8B,$00
    fcb $00,$00,$B4,$B0,$00,$4B,$00,$00,$00,$00,$00,$00,$40,$0F,$80,$00
    fcb $00,$04,$80,$00,$00,$B4,$00,$00,$B4,$B0,$00,$00,$0B,$80,$00,$FB
    fcb $00,$00,$00,$08,$80,$00,$00,$30,$00,$60,$00,$30,$3D,$0D,$D3,$AA
    fcb $00,$00,$03,$D0,$00,$0A,$30,$00,$03,$A0,$00,$A0,$00,$00,$3A,$00
    fcb $00,$00,$93,$00,$03,$90,$00,$3C,$39,$00,$00,$30,$00,$0C,$00,$00
    fcb $60,$00,$00,$6C,$00,$09,$00,$00,$03,$CC,$C0,$00,$00,$0C,$C9,$00
    fcb $00,$09,$39,$C6,$00,$00,$00,$00,$33,$06,$CC,$90,$00,$C0,$30,$00
    fcb $06,$63,$C9,$00,$00,$00,$05,$AA,$A8,$0A,$08,$00,$00,$05,$A8,$00
    fcb $00,$AA,$A2,$00,$00,$00,$00,$2A,$08,$20,$00,$00,$00,$A0,$00,$2A
    fcb $A5,$58,$2A,$00,$00,$00,$05,$00,$00,$00,$00,$00,$00,$5A,$A8,$00
    fcb $08,$00,$00,$00,$92,$00,$00,$04,$20,$04,$40,$99,$70,$00,$00,$00
    fcb $00,$47,$70,$90,$20,$00,$00,$47,$27,$00,$29,$27,$99,$44,$70,$00
    fcb $00,$92,$00,$00,$00,$02,$90,$09,$20,$79,$40,$00,$00,$00,$72,$00
    fcb $00,$00,$00,$00,$92,$79,$40,$00,$00,$00,$00,$00,$24,$99,$40,$00
    fcb $00,$00,$27,$00,$00,$00,$00,$90,$07,$22,$47,$00,$00,$00,$00,$24
    fcb $44,$00,$00,$00,$00,$00,$00,$49,$00,$00,$00,$00,$24,$04,$62,$00
    fcb $08,$82,$00,$04,$82,$00,$06,$06,$26,$40,$46,$00,$00,$00,$00,$00
    fcb $00,$04,$60,$80,$06,$88,$40,$00,$00,$00,$00,$20,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$02,$60,$80,$00,$68,$48,$40,$02,$88,$00,$00,$00
    fcb $44,$88,$60,$00,$00,$00,$00,$00,$00,$00,$00,$00,$64,$04,$00,$00
    fcb $00,$00,$68,$40,$02,$00,$88,$82,$06,$00,$00,$00,$47,$70,$00,$00
    fcb $44,$00,$00,$00,$00,$05,$74,$45,$00,$07,$07,$20,$00,$00,$00,$02
    fcb $07,$00,$00,$00,$00,$00,$00,$05,$00,$20,$45,$25,$00,$77,$25,$00
    fcb $00,$00,$00,$00,$00,$02,$00,$00,$00,$07,$07,$25,$77,$44,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$02,$74,$47,$50,$00,$00,$00,$00
    fcb $00,$00,$50,$00,$00,$00,$00,$00,$25,$00,$00,$00,$00,$00,$00,$77
    fcb $05,$14,$10,$00,$00,$00,$00,$55,$51,$25,$20,$00,$00,$00,$04,$52
    fcb $00,$01,$55,$05,$51,$04,$52,$01,$55,$05,$04,$51,$00,$00,$00,$00
    fcb $00,$00,$22,$00,$00,$00,$00,$00,$41,$00,$25,$54,$00,$00,$41,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$04,$52,$24,$14,$00
    fcb $55,$55,$55,$55,$40,$00,$55,$55,$40,$00,$00,$00,$00,$00,$00,$00
    fcb $02,$40,$15,$55,$00,$00,$00,$13,$14,$04,$41,$10,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$44,$44,$43,$00,$40,$00,$00
    fcb $00,$00,$00,$00,$34,$10,$00,$00,$14,$44,$03,$10,$24,$21,$00,$00
    fcb $00,$02,$42,$02,$30,$00,$00,$00,$00,$42,$24,$31,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$03,$44,$20,$23,$13,$00
    fcb $00,$03,$42,$00,$00,$00,$00,$00,$00,$00,$33,$14,$04,$41,$31,$24
    fcb $20,$00,$00,$00,$00,$00,$00,$00,$10,$00,$41,$00,$24,$20,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$03,$12,$44,$43,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$01,$44,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$01,$43,$00,$00,$03,$42,$00,$13,$00,$40,$41,$23,$22
    fcb $21,$20,$03,$03,$10
efeito_7_fim:
efeito_8:
    fcb $FB,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$F4,$00,$00,$0B,$80,$0F,$40,$00,$00,$00,$00
    fcb $00,$00,$00
efeito_8_fim:
efeito_9:
    fcb $88,$88,$88,$88,$88,$88,$88,$00,$00,$00,$00,$00,$00,$00,$AA,$AA
    fcb $AA,$AA,$AA,$AA,$AA,$88,$88,$88,$88,$88,$88,$88,$00,$00,$00,$00
    fcb $00,$00,$00,$99,$99,$94,$00,$00,$00,$00,$CC,$CC,$CC,$CC,$CC,$CC
    fcb $CC,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$77
    fcb $77,$77,$77,$77,$77,$77,$00,$00,$00,$00,$00,$88,$88,$00,$00,$00
    fcb $00,$00,$00,$00,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$99,$99,$99,$99,$99
    fcb $99,$99,$00,$00,$00,$00,$00,$00,$00,$88,$88,$88,$88,$88,$88,$88
    fcb $AA,$AA,$AA,$AA,$AA,$AA,$AA,$00,$00,$00,$00,$00,$00,$00,$CC,$CC
    fcb $00,$00,$00,$00,$00,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$99,$99,$99,$99,$99,$99
    fcb $99,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$CC
    fcb $CC,$CC,$CC,$CC,$CC,$CC,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$77,$77,$77,$77,$77,$77,$77,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$CC,$CC,$CC,$CC,$CC,$CC,$CC
    fcb $00,$08,$AA,$AA,$AA,$AA,$AA,$00,$00,$00,$00,$00,$00,$00,$77,$77
    fcb $77,$77,$77,$77,$77,$88,$88,$88,$88,$88,$88,$88,$00,$00,$00,$00
    fcb $00,$00,$00,$DD,$DD,$DD,$DD,$DD,$DD,$DD,$DD,$DD,$DD,$DD,$DD,$DD
    fcb $DD,$00,$00,$00,$00,$00,$00,$00,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$88
    fcb $88,$88,$88,$88,$88,$88,$00,$00,$00,$00,$00,$00,$00,$99,$40,$00
    fcb $00,$00,$00,$00,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$99,$99,$99,$99,$99,$99,$99
    fcb $00,$00,$00,$00,$00,$68,$88,$00,$00,$00,$00,$00,$00,$00,$99,$99
    fcb $99,$99,$99,$99,$99,$CC,$CC,$CC,$CC,$CC,$CC,$CC,$00,$00,$00,$00
    fcb $00,$00,$00,$DD,$DD,$DD,$DD,$DD,$DD,$DD,$CC,$CC,$CC,$CC,$CC,$CC
    fcb $CC,$00,$00,$00,$00,$00,$00,$00,$99,$99,$99,$99,$99,$99,$99,$88
    fcb $88,$88,$88,$88,$88,$88,$00,$00,$00,$00,$00,$00,$00,$CC,$CC,$CC
    fcb $CC,$90,$00,$00,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$33,$33,$33,$33,$33,$33,$33
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
efeito_9_fim:
efeito_10:
    fcb $11,$00,$00,$00,$00,$00,$00,$10,$00,$00,$11,$00,$00,$00,$00,$00
    fcb $01,$10,$00,$00,$11,$00,$11,$11,$11,$10,$01,$11,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$22,$22
    fcb $10,$20,$13,$20,$00,$00,$13,$33,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$45,$00,$00,$55,$01,$55,$00,$00,$00
    fcb $00,$00,$00,$00,$55,$55,$40,$00,$00,$00,$00,$47,$20,$02,$75,$04
    fcb $77,$77,$00,$00,$00,$00,$00,$02,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$28,$60,$82,$28,$40,$84,$08,$40,$86,$88,$88
    fcb $82,$28,$88,$88,$20,$00,$00,$00,$00,$00,$00,$68,$99,$20,$00,$00
    fcb $00,$00,$00,$00,$00,$49,$00,$00,$49,$07,$5A,$A2,$5A,$00,$2A,$AA
    fcb $AA,$CC,$CC,$C0,$69,$09,$CC,$00,$00,$00,$00,$00,$00,$00,$0C,$90
    fcb $00,$6C,$C0,$C3,$00,$00,$00,$00,$00,$02,$00,$00,$00,$00,$00,$00
    fcb $00,$07,$99,$99,$49,$44,$99,$97,$00,$02,$72,$00,$00,$00,$00,$00
    fcb $47,$44,$00,$41,$45,$52,$00,$00,$00,$20,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$13,$12,$22,$21,$10,$00,$00,$00,$00,$02,$00,$00
    fcb $00,$00,$01,$22,$20,$10,$00,$00,$00,$21,$21,$22,$00,$00,$00,$20
    fcb $11,$10,$00,$01,$01,$10,$00,$00,$00,$00
efeito_10_fim:
efeito_11:
    fcb $00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00,$01,$00,$00,$01
    fcb $01,$11,$00,$00,$00,$00,$01,$01,$01,$00,$00,$00,$02,$22,$11,$22
    fcb $00,$00,$00,$00,$11,$12,$00,$01,$00,$00,$00,$00,$02,$00,$22,$20
    fcb $10,$21,$30,$32,$00,$00,$00,$00,$44,$00,$14,$42,$00,$00,$00,$00
    fcb $00,$00,$00,$31,$31,$31,$55,$10,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$15,$00,$00,$00,$00,$00,$00,$00,$54,$00,$00,$27,$24
    fcb $77,$00,$00,$00,$00,$00,$00,$00,$02,$02,$80,$00,$00,$48,$84,$00
    fcb $28,$86,$00,$00,$00,$00,$00,$00,$28,$86,$06,$60,$00,$00,$28,$00
    fcb $00,$00,$68,$88,$88,$00,$00,$00,$00,$00,$00,$00,$99,$97,$07,$70
    fcb $00,$94,$00,$99,$90,$49,$92,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$CC
    fcb $90,$00,$00,$00,$00,$9C,$00,$00,$02,$AA,$A8,$02,$AA,$00,$00,$00
    fcb $00,$00,$00,$00,$99,$99,$99,$99,$92,$00,$09,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$04,$51,$04,$51,$04,$00,$02,$32,$01,$33,$33,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$33
    fcb $33,$20,$00,$00,$02,$23,$33,$31,$01,$33,$33,$33,$22,$22,$22,$22
    fcb $22,$21,$00,$00,$00,$00,$00,$00,$00,$00
efeito_11_fim:
efeito_12:
    fcb $77,$77,$77,$77,$77,$77,$77,$54,$74,$52,$55,$24,$72,$72,$00,$00
    fcb $00,$00,$00,$00,$00,$24,$52,$42,$42,$44,$44,$55
efeito_12_fim:
efeitos_da_demo:
    fcb $00,$00
; Página 1 do menu, compactada em LZSS.
kid_menu_dados_1:
    fcb $02,$60,$0F,$FF,$45,$4D,$60,$42,$55,$53,$00,$43,$41,$60,$44,$4F
    fcb $53,$60,$54,$60,$45,$53,$4F,$55,$52,$07,$F7,$17,$FF,$20,$01,$2F
    fcb $FF,$05,$13,$11,$2F,$04,$09,$12,$00,$3A,$20,$01,$0E,$04,$01,$12
    fcb $20,$01,$5F,$FF,$02,$01,$09,$18,$0F,$3A,$20,$10,$13,$0F,$0C,$14
    fcb $07,$E4,$03,$0F,$12,$34,$04,$01,$27,$E6,$80,$FF,$FF,$07,$FF,$0D
    fcb $0F,$02,$05,$07,$CE,$04,$05,$20,$10,$12,$01,$06,$14,$2F,$C5,$47
    fcb $C0,$31,$30,$30,$30,$20,$50,$10,$14,$13,$20,$77,$FF,$00,$1F,$DF
    fcb $CF,$FF,$17,$FA,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3
    fcb $FF,$F3,$7F,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$D7,$F3,$FF,$FF,$0F
    fcb $FF,$13,$08,$01,$03,$0F,$0E,$01,$04,$09,$0E,$08,$D0,$05,$09,$12
    fcb $0F,$6E,$00,$32,$FE,$00,$FF,$6C,$FF,$FF,$F3,$FF,$F3,$FF,$F3,$FF
    fcb $F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$1F,$FF,$F3,$FF,$F3,$FE,$00
    fcb $FF,$FF,$07,$FF,$02,$01,$15,$61,$0E,$01,$0A,$0F,$09,$01,$66,$1C
    fcb $1F,$E0,$33,$23,$B6,$00,$07,$FF,$05,$13,$10,$05,$C1,$2F,$02,$00
    fcb $0F,$14,$01,$0F,$2F,$13,$08,$09,$00,$06,$14,$3A,$20,$10,$15,$0C
    fcb $01,$02,$12,$0F,$E3,$60,$60,$44,$7A,$60,$44,$10,$45,$4D,$4F,$60
    fcb $9F,$FF
; Página 2 do menu, compactada em LZSS.
kid_menu_dados_2:
    fcb $06,$80,$FF,$FF,$07,$FF,$0D,$0F,$05,$04,$01,$00,$20,$04,$05,$20
    fcb $0F,$15,$12,$0F,$06,$20,$4F,$FF,$1F,$E0,$34,$30,$30,$30,$20,$50
    fcb $10,$14,$13,$20,$77,$FF,$00,$1F,$DF,$CF,$FF,$17,$FA,$FF,$F3,$FF
    fcb $F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$FF,$F3,$FF,$F3
    fcb $FF,$F3,$FF,$F3,$D7,$F3,$FF,$FF,$16,$00,$06,$01,$10,$0C,$08,$01
    fcb $0F,$0D,$FD,$02,$12,$09,$A1,$07,$F5,$0E,$14,$05,$13,$3E,$00,$35
    fcb $FE,$00,$FF,$FF,$6C,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF
    fcb $F3,$FF,$F3,$3F,$FF,$F3,$FF,$F3,$FF,$F3,$FE,$00,$FF,$FF,$07,$FF
    fcb $03,$05,$00,$04,$15,$0C,$01,$20,$16,$01,$0C,$D0,$09,$0F,$13,$01
    fcb $7C,$00,$36,$FE,$00,$FF,$6C,$FF,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3
    fcb $FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$0F,$FF,$F3,$FF,$F3,$FE,$00,$17
    fcb $FF,$01,$12,$03,$01,$60,$20,$10,$12,$05,$03,$6E,$21,$26,$20,$37
    fcb $03,$B6,$20,$1F,$E0,$09,$20,$0E,$0F,$20,$06,$00,$09,$0D,$3A,$20
    fcb $09,$0E,$13,$14,$60,$12,$15,$03,$0F,$05,$27,$D4,$ED,$A6
kid_menu_dados_creditos:
    fcb $60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$43,$52,$45,$44
    fcb $49,$54,$4F,$53,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$01,$15,$14,$0F,$12,$20,$05,$20,$04,$05,$13,$09
    fcb $07,$0E,$20,$0F,$12,$09,$07,$09,$0E,$01,$0C,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$14,$01,$04,$05,$15,$20,$03,$15,$12,$09,$0E
    fcb $07,$01,$20,$04,$01,$20,$13,$09,$0C,$16,$01,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$16,$05,$12,$13,$01,$0F,$20,$14,$01,$0E,$04,$19,$20,$03
    fcb $0F,$0C,$0F,$12,$20,$03,$0F,$0D,$10,$15,$14,$05,$12,$20,$20,$20
    fcb $20,$20,$20,$0D,$15,$12,$09,$0C,$0F,$20,$13,$01,$12,$01,$09,$16
    fcb $01,$20,$04,$05,$20,$11,$15,$05,$09,$12,$0F,$1A,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$0D,$15,$13
    fcb $09,$03,$01,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$10,$05,$04,$12,$0F,$20,$10
    fcb $09,$0D,$05,$0E,$14,$01,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$01,$12,$14,$05,$20,$04,$05,$20
    fcb $01,$02,$05,$12,$14,$15,$12,$01,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$02,$09,$14,$0E
    fcb $01,$0D,$09,$03,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$17,$0F,$02,$02,$0C,$05,$0D,$0F,$04,$05,$20
    fcb $04,$01,$20,$01,$02,$05,$12,$14,$15,$12,$01,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$13,$09,$0D,$0F,$0E,$20,$0A
    fcb $0F,$0E,$01,$13,$13,$05,$0E,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$26,$20,$0A,$0F,$08,$0E,$20,$03,$08
    fcb $12,$09,$13,$14,$0F,$10,$08,$05,$12,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$04,$3A,$20,$04,$05,$0D,$0F,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
kid_menu_tesouros_1:
    fcb 1,3
    fdb 1153,2689,4225
kid_menu_tesouros_2:
    fcb 4,4
    fdb 1,1537,3073,4609
; Comandos da demo original em PPM/rANS.
kid_demo_dados:
    fcb $02,$B9,$2C,$92,$54,$A6,$1F,$07,$78,$0D,$2D,$4E,$7A,$83,$77,$1D
    fcb $A7,$08,$48,$AC,$0E,$C7,$02,$12,$97,$65,$44,$07,$47,$D9,$3B,$B2
    fcb $AB,$3C,$AF,$D3,$44,$CE,$E5,$3C,$C2,$A8,$46,$76,$8A,$51,$CB,$EC
    fcb $D6,$D7,$79,$9C,$60
kid_demo_dados_fim:
; Comandos do percurso até a sala 313, de replay_313.json.
kid_replay_dados:
    fcb $32,$A3,$04,$91,$92,$8E,$9D,$4E,$90,$DC,$2B,$89,$65,$2F,$A6,$05
    fcb $6C,$97,$2D,$A6,$02,$D4,$0A,$F7,$D1,$2F,$56,$98,$04,$41,$6E,$67
    fcb $66,$48,$9A,$68,$B2,$A4,$C9,$71,$62,$F5,$45,$19,$04,$5B,$AC,$DB
    fcb $DF,$DF,$5A,$25,$69,$A8,$07,$D3,$EC,$85,$26,$85,$19,$20,$F4,$35
    fcb $6C,$4F,$CA,$3C,$5C,$EC,$65,$E2,$88,$6F,$46,$11,$70,$59,$72,$F5
    fcb $2C,$E5,$F1,$F4,$E3,$D4,$26,$91,$57,$FC,$67,$A8,$F1,$43,$1E,$59
    fcb $E3,$E9,$29,$BF,$A6,$47,$D5,$15,$D1,$36,$D1,$54,$D7,$66,$03,$A6
    fcb $89,$24,$97,$5C,$71,$93,$E5,$31,$AD,$84,$DB,$18,$A4,$CE,$08,$D2
    fcb $80,$02,$84,$36,$D0,$F4,$65,$17,$1A,$01,$21,$0F,$5C,$45,$75,$7F
    fcb $12,$D0,$7C,$C9,$36,$F5,$8A,$50,$F2,$28,$92,$2E,$59,$F2,$9A,$DC
    fcb $F4,$77,$C0,$E9,$AF,$DB,$C4,$1E,$ED,$3A,$39,$7C,$37,$7B,$88,$CE
    fcb $E5,$FB,$DF,$AB,$02,$24,$E5,$7B,$20,$3B,$7E,$E3,$E9,$11,$0D,$4F
    fcb $92,$0B,$A0,$65,$26,$76,$5A,$62,$86,$60,$EC,$D8,$61,$2D,$51,$4F
    fcb $86,$89,$25,$B3,$39,$38,$59,$E5,$23,$2D,$29,$49,$A6,$F2,$2D,$B6
    fcb $34,$8C,$05,$E3,$B8,$31,$2D,$D9,$F0,$29,$07,$DB,$9A,$C0,$77,$3F
    fcb $1D,$5A,$7C,$69,$81,$DA,$64,$23,$27,$23,$BA,$C4,$7E,$4E,$B2,$0B
    fcb $3D,$DE,$7F,$1A,$80,$E8,$F1,$BC,$EE,$DB,$E9,$E5,$E4,$F3,$E5,$DF
    fcb $44,$D9,$9C,$1C,$DF,$60,$0F,$4A,$02,$7D,$43,$95,$E4,$A6,$73,$D3
    fcb $DC,$F9,$D3,$CB,$3F,$2E,$71,$CD,$AE,$D2,$9D,$3E,$62,$C8,$64,$73
    fcb $6B,$6A,$F4,$E4,$9F,$8D,$66,$96,$B7,$58,$FD,$BC,$62,$AE,$30,$F9
    fcb $83,$E2,$46,$15,$33,$94,$09,$AD,$DE,$48,$10,$AD,$A9,$E6,$F2,$DA
    fcb $DA,$C2,$B8,$CF,$57,$80,$1E,$1E,$B7,$A9,$0E,$53,$48,$1E,$AF,$5C
    fcb $04,$45,$09,$10,$08,$F6,$1A,$39,$D7,$91,$5E,$25,$38,$F2,$55,$CA
    fcb $AC,$99,$F3,$E3,$CE,$B1,$2F,$E2,$18,$B2,$3D,$15,$7A,$9E,$B9,$15
    fcb $6F,$D4,$A1,$0F,$3A,$8C,$7E,$C9,$D8,$57,$BB,$27,$9E,$19,$B1,$9F
    fcb $A7,$DB,$06,$B5,$EC,$F2,$CD,$64,$27,$62,$1C,$07,$A9,$BE,$93,$03
    fcb $EA,$37,$DA,$84,$DD,$68,$B0,$9F,$BA,$74,$BB,$0A,$1D,$1E,$F0,$BA
    fcb $AB,$8B,$68,$7B,$8A,$4C,$89,$72,$45,$C6,$26,$BD,$28,$C4,$51,$EA
    fcb $82,$7A,$0E,$97,$42,$A2,$28,$E8,$F8,$D5,$A0,$91,$4A,$A7,$62,$6A
    fcb $32,$AA,$3F,$53,$90,$73,$55,$68,$C7,$8D,$BD,$5B,$23,$A9,$6F,$1A
    fcb $4A,$B9,$7A,$55,$EF,$37,$C7,$E6,$0E,$72,$44,$A7,$F5,$3E,$24,$5E
    fcb $0B,$09,$F3,$BD,$81,$78,$77,$8B,$D1,$10,$A3,$2F,$0D,$62,$3A,$09
    fcb $94,$EB,$25,$0B,$08,$95,$25,$AA,$F4,$62,$F4,$3C,$D7,$D0,$23,$5E
    fcb $CD,$53,$6A,$6F,$CE,$00,$64,$F5,$6D,$98,$0E,$33,$17,$01,$23,$F3
    fcb $A7,$7E,$3B,$22,$EB,$EB,$E4,$51,$51,$F5,$08,$DD,$B6,$63,$41,$6C
    fcb $F5,$F7,$F6,$E9,$EE,$0E,$96,$74,$81,$5A,$A2,$5B,$AE,$72,$6E,$E9
    fcb $DE,$7D,$83,$43,$8D,$B8,$22,$CC,$0D,$32,$46,$73,$7C,$B9,$4D,$A9
    fcb $F1,$66,$A3,$3F,$E6,$77,$C5,$14,$20,$70,$B0,$91,$15,$D6,$C1,$3F
    fcb $27,$87,$15,$DD,$7C,$D3,$B4,$36,$4B,$39,$60,$60,$71,$85,$15,$DD
    fcb $34,$C7,$5E,$D2,$31,$78,$F5,$88,$A9,$E7,$24,$7C,$47,$74,$2E,$04
    fcb $D8,$E1,$B8,$F6,$9C,$DE,$3C,$83,$37,$C0,$C2,$CB,$49,$B2,$03,$48
    fcb $5B,$B1,$04,$67,$88,$DE,$9C,$E3,$81,$0B,$F2,$EE,$5C,$71,$C2,$76
    fcb $48,$9A,$5D,$7C,$2E,$89,$06,$DE,$11,$23,$63,$7D,$3E,$2D,$17,$9C
    fcb $55,$EC,$7B,$90,$33,$57,$CA,$47,$B7,$07,$30,$7C,$03,$62,$3C,$47
    fcb $31,$51,$34,$78,$8B,$A5,$0F,$AE,$65,$5F,$20,$2F,$26,$95,$A1,$D9
    fcb $2F,$90,$86,$DA,$83,$A5,$0E,$77,$DA,$88,$13,$63,$B6,$F3,$56,$ED
    fcb $CE,$E2,$27,$79,$7C,$D2,$01,$39,$60,$42,$DB,$04,$01,$0E,$CB,$1A
    fcb $68,$B3,$26,$48,$17,$29,$12,$06,$11,$EA,$A1,$F5,$08,$25,$1B,$0C
    fcb $80,$86,$6E,$47,$C3,$E7,$81,$31,$A2,$91,$08,$1A,$F4,$B0,$36,$E1
    fcb $D4,$39,$75,$CE,$EC,$F7,$61,$9E,$70,$42,$83,$F9,$F1,$68,$ED,$2C
    fcb $E1,$E8,$4A,$BB,$AF,$B7,$49,$84,$9B,$C6,$08,$47,$BB,$22,$24,$6A
    fcb $62,$59,$D7,$2E,$73,$B7,$8C,$63,$1D,$50,$3E,$85,$16,$58,$13,$AA
    fcb $70,$D3,$96,$10,$08,$B9,$A2,$68,$3A,$EB,$25,$4F,$68,$61,$39,$35
    fcb $B7,$A9,$88,$AF,$C7,$80,$06,$54,$BF,$48,$50,$E6,$B7,$EA,$72,$16
    fcb $70,$EE,$C2,$B6,$4B,$5C,$90,$53,$BB,$C7,$6F,$3B,$73,$E3,$94,$2F
    fcb $22,$F0,$6F,$21,$46,$B2,$37,$99,$0E,$E7,$92,$73,$93,$23,$47,$97
    fcb $36,$97,$6E,$0B,$91,$E8,$DE,$CE,$44,$05,$CC,$00,$75,$BD,$DA,$F5
    fcb $0B,$90,$07,$75,$89,$A1,$7C,$ED,$7F,$E4,$F8,$A3,$34,$54,$3A,$AC
    fcb $9A,$20,$BC,$5F,$2B,$EC,$EA,$A6,$25,$D7,$25,$C9,$F8,$EA,$64,$C6
    fcb $DE,$D7,$13,$F6,$5E,$21,$88,$83,$15,$2D,$31,$56,$E5,$66,$85,$9C
    fcb $37,$D5,$57,$13,$E4,$39,$B1,$11,$CA,$43,$44,$C2,$F0,$F2,$EA,$AE
    fcb $83,$94,$26,$C0,$F4,$44,$42,$41,$72,$45,$C0,$E3,$49,$11,$F2,$81
    fcb $2A,$F2,$CE,$F7,$AD,$E9,$F2,$DF,$CB,$F5,$EA,$A7,$6E,$EC,$EB,$2B
    fcb $20,$01,$78,$30,$B6,$6E,$1C,$4C,$50,$55,$D2,$D3,$7A,$D5,$2D,$63
    fcb $7F,$E6,$0B,$53,$B7,$8D,$ED,$2C,$D4,$79,$9F,$88,$AB,$EE,$77,$3D
    fcb $CB,$8C,$81,$8E,$CB,$0B,$4D,$BA,$00,$27,$63,$21,$F1,$74,$5E,$A2
    fcb $F4,$C7,$3F,$C9,$F4,$EA,$9C,$A4,$B4,$D3,$73,$8B,$4A,$0F,$81,$AE
    fcb $D3,$0E,$A2,$CD,$5E,$92,$C3,$B7,$A7,$4A,$45,$E9,$20,$6A,$4C,$17
    fcb $A0,$6C,$6C,$B7,$CC,$8A,$B0,$3F,$47,$19,$D3,$C2,$45,$77,$1D,$74
    fcb $F1,$47,$26,$4C,$36,$78,$A5,$4E,$71,$2F,$DF,$8C,$8C,$91,$97,$0C
    fcb $15,$D1,$4D,$71,$2E,$67,$E8,$15,$B8,$D1,$DB,$5A,$28,$ED,$84,$F0
    fcb $15,$7C,$AD,$00,$A3,$B7,$9B,$DC,$2B,$BD,$DA,$F3,$F8,$F3,$B6,$49
    fcb $E6,$87,$4C,$F2,$F8,$15,$3A,$C4,$75,$C1,$CC,$2D,$93,$C3,$DC,$23
    fcb $95,$D6
kid_replay_dados_fim:
kid_corda_zx_pontas:
    fcb $05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F,$10,$11,$12,$13,$14
    fcb $15,$16,$17,$18,$19,$1A,$1B,$1A,$19,$18,$17,$16,$15,$14,$13,$12
    fcb $11,$10,$0F,$0E,$0D,$0C,$0B,$0A,$09,$08,$07,$06
kid_corda_zx_curva:
    fcb $00,$00,$01,$01,$02,$02,$03,$04,$05,$06,$08,$09,$0B,$0C,$0E,$10
    fcb $12,$14,$16,$19,$1B,$1E,$21,$24,$27,$2A,$2D,$31,$34,$38,$3C,$40
    fcb $44,$48,$4C,$51,$55,$5A,$5F,$64,$69,$6E,$73,$79,$7E,$84,$8A,$8F
    fcb $95,$9C,$A2,$A8,$AF,$B6,$BC,$C3,$CA,$D1,$D9,$E0,$E8,$EF,$F7,$FF
; Descritores, sprites e máscaras gerados por gerar_inimigos.py e gerar_nado.py.
; --- Índice das criaturas e dos quadros ---
; inimigos_primeiros liga o número da criatura ao primeiro descritor.
inimigos_primeiros:
    fcb $00,$04,$08,$0C,$10,$14,$18,$1E,$22,$24,$28,$2A,$2E,$2F,$33
; Cada descritor de oito bytes tem ponteiros para pose SG24 e glifos de colisão.
; Seguem três índices de transição (−1, 0, +1) e o byte da paleta.
inimigos_quadros:
; Criatura 01 · Pedra Rolante
; Quadro 01 · descritor 00 · ZX81 0x5FFF
    fdb inimigo_pose_0,inimigo_glifos_0
    fcb $01,$01,$01,$00
; Quadro 02 · descritor 01 · ZX81 0x600B
    fdb inimigo_pose_1,inimigo_glifos_1
    fcb $02,$02,$02,$00
; Quadro 03 · descritor 02 · ZX81 0x6017
    fdb inimigo_pose_2,inimigo_glifos_2
    fcb $03,$03,$03,$00
; Quadro 04 · descritor 03 · ZX81 0x6023
    fdb inimigo_pose_3,inimigo_glifos_3
    fcb $00,$00,$00,$00
; Criatura 02 · Pedra Rolante Gigante
; Quadro 01 · descritor 04 · ZX81 0x6032
    fdb inimigo_pose_4,inimigo_glifos_4
    fcb $05,$05,$05,$00
; Quadro 02 · descritor 05 · ZX81 0x6045
    fdb inimigo_pose_5,inimigo_glifos_5
    fcb $06,$06,$06,$00
; Quadro 03 · descritor 06 · ZX81 0x6058
    fdb inimigo_pose_6,inimigo_glifos_6
    fcb $07,$07,$07,$00
; Quadro 04 · descritor 07 · ZX81 0x606B
    fdb inimigo_pose_7,inimigo_glifos_7
    fcb $04,$04,$04,$00
; Criatura 03 · Fogueira
; Quadro 01 · descritor 08 · ZX81 0x6081
    fdb inimigo_pose_8,inimigo_glifos_8
    fcb $09,$09,$09,$00
; Quadro 02 · descritor 09 · ZX81 0x6090
    fdb inimigo_pose_9,inimigo_glifos_9
    fcb $0A,$0A,$0A,$00
; Quadro 03 · descritor 10 · ZX81 0x609F
    fdb inimigo_pose_10,inimigo_glifos_10
    fcb $0B,$0B,$0B,$00
; Quadro 04 · descritor 11 · ZX81 0x60AE
    fdb inimigo_pose_11,inimigo_glifos_11
    fcb $08,$08,$08,$00
; Criatura 04 · Cobra Pula-Pula
; Quadro 01 · descritor 12 · ZX81 0x60C0
    fdb inimigo_pose_12,inimigo_glifos_12
    fcb $0D,$0D,$0F,$01
; Quadro 02 · descritor 13 · ZX81 0x60CB
    fdb inimigo_pose_13,inimigo_glifos_13
    fcb $0C,$0C,$0E,$01
; Quadro 03 · descritor 14 · ZX81 0x60D8
    fdb inimigo_pose_14,inimigo_glifos_14
    fcb $0D,$0F,$0F,$01
; Quadro 04 · descritor 15 · ZX81 0x60E3
    fdb inimigo_pose_15,inimigo_glifos_15
    fcb $0C,$0E,$0E,$01
; Criatura 05 · Escorpião Pinel
; Quadro 01 · descritor 16 · ZX81 0x60F1
    fdb inimigo_pose_16,inimigo_glifos_16
    fcb $11,$11,$13,$02
; Quadro 02 · descritor 17 · ZX81 0x6104
    fdb inimigo_pose_17,inimigo_glifos_17
    fcb $10,$10,$12,$02
; Quadro 03 · descritor 18 · ZX81 0x6119
    fdb inimigo_pose_18,inimigo_glifos_18
    fcb $11,$13,$13,$02
; Quadro 04 · descritor 19 · ZX81 0x612C
    fdb inimigo_pose_19,inimigo_glifos_19
    fcb $10,$12,$12,$02
; Criatura 06 · Fóssil de Crânio de Jacaré
; Quadro 01 · descritor 20 · ZX81 0x6142
    fdb inimigo_pose_20,inimigo_glifos_20
    fcb $15,$15,$15,$00
; Quadro 02 · descritor 21 · ZX81 0x614E
    fdb inimigo_pose_21,inimigo_glifos_21
    fcb $16,$16,$16,$00
; Quadro 03 · descritor 22 · ZX81 0x615A
    fdb inimigo_pose_22,inimigo_glifos_22
    fcb $17,$17,$17,$00
; Quadro 04 · descritor 23 · ZX81 0x6166
    fdb inimigo_pose_23,inimigo_glifos_23
    fcb $14,$14,$14,$00
; Criatura 07 · Kanibal K. Beção
; Quadro 01 · descritor 24 · ZX81 0x6175
    fdb inimigo_pose_24,inimigo_glifos_24
    fcb $19,$19,$1C,$03
; Quadro 02 · descritor 25 · ZX81 0x6184
    fdb inimigo_pose_25,inimigo_glifos_25
    fcb $1A,$1A,$1D,$03
; Quadro 03 · descritor 26 · ZX81 0x6193
    fdb inimigo_pose_26,inimigo_glifos_26
    fcb $18,$18,$1B,$03
; Quadro 04 · descritor 27 · ZX81 0x61A4
    fdb inimigo_pose_27,inimigo_glifos_27
    fcb $19,$1C,$1C,$03
; Quadro 05 · descritor 28 · ZX81 0x61B3
    fdb inimigo_pose_28,inimigo_glifos_28
    fcb $1A,$1D,$1D,$03
; Quadro 06 · descritor 29 · ZX81 0x61C2
    fdb inimigo_pose_29,inimigo_glifos_29
    fcb $18,$1B,$1B,$03
; Criatura 08 · Jacaré
; Quadro 01 · descritor 30 · ZX81 0x61D4
    fdb inimigo_pose_30,inimigo_glifos_30
    fcb $1F,$1F,$21,$04
; Quadro 02 · descritor 31 · ZX81 0x61E7
    fdb inimigo_pose_31,inimigo_glifos_31
    fcb $1E,$1E,$20,$84
; Quadro 03 · descritor 32 · ZX81 0x61FC
    fdb inimigo_pose_32,inimigo_glifos_32
    fcb $1F,$21,$21,$04
; Quadro 04 · descritor 33 · ZX81 0x620F
    fdb inimigo_pose_33,inimigo_glifos_33
    fcb $1E,$20,$20,$84
; Criatura 09 · Invasor Cachaceiro do Espaço
; Quadro 01 · descritor 34 · ZX81 0x6225
    fdb inimigo_pose_34,inimigo_glifos_34
    fcb $23,$23,$23,$05
; Quadro 02 · descritor 35 · ZX81 0x6234
    fdb inimigo_pose_35,inimigo_glifos_35
    fcb $22,$22,$22,$05
; Criatura 10 · Peixe Rastejante
; Quadro 01 · descritor 36 · ZX81 0x6246
    fdb inimigo_pose_36,inimigo_glifos_36
    fcb $25,$25,$27,$06
; Quadro 02 · descritor 37 · ZX81 0x6259
    fdb inimigo_pose_37,inimigo_glifos_37
    fcb $24,$24,$26,$06
; Quadro 03 · descritor 38 · ZX81 0x626E
    fdb inimigo_pose_38,inimigo_glifos_38
    fcb $25,$27,$27,$06
; Quadro 04 · descritor 39 · ZX81 0x6281
    fdb inimigo_pose_39,inimigo_glifos_39
    fcb $24,$26,$26,$06
; Criatura 11 · Alien Misterioso
; Quadro 01 · descritor 40 · ZX81 0x6297
    fdb inimigo_pose_40,inimigo_glifos_40
    fcb $29,$29,$29,$00
; Quadro 02 · descritor 41 · ZX81 0x62A3
    fdb inimigo_pose_41,inimigo_glifos_41
    fcb $28,$28,$28,$00
; Criatura 12 · Celulóide
; Quadro 01 · descritor 42 · ZX81 0x62B2
    fdb inimigo_pose_42,inimigo_glifos_42
    fcb $2B,$2B,$2B,$00
; Quadro 02 · descritor 43 · ZX81 0x62BE
    fdb inimigo_pose_43,inimigo_glifos_43
    fcb $2C,$2C,$2C,$00
; Quadro 03 · descritor 44 · ZX81 0x62CA
    fdb inimigo_pose_44,inimigo_glifos_44
    fcb $2D,$2D,$2D,$00
; Quadro 04 · descritor 45 · ZX81 0x62D6
    fdb inimigo_pose_45,inimigo_glifos_45
    fcb $2A,$2A,$2A,$00
; Criatura 13 · Pinheiro Voador
; Quadro 01 · descritor 46 · ZX81 0x62E5
    fdb inimigo_pose_46,inimigo_glifos_46
    fcb $2E,$2E,$2E,$00
; Criatura 14 · Máscara Giratória Mística
; Quadro 01 · descritor 47 · ZX81 0x62FB
    fdb inimigo_pose_47,inimigo_glifos_47
    fcb $30,$30,$30,$00
; Quadro 02 · descritor 48 · ZX81 0x6307
    fdb inimigo_pose_48,inimigo_glifos_48
    fcb $31,$31,$31,$00
; Quadro 03 · descritor 49 · ZX81 0x6313
    fdb inimigo_pose_49,inimigo_glifos_49
    fcb $32,$32,$32,$00
; Quadro 04 · descritor 50 · ZX81 0x631F
    fdb inimigo_pose_50,inimigo_glifos_50
    fcb $2F,$2F,$2F,$00
; Criatura 15 · Carrapicho Venenoso
; Quadro 01 · descritor 51 · ZX81 0x632E
    fdb inimigo_pose_51,inimigo_glifos_51
    fcb $34,$34,$34,$00
; Quadro 02 · descritor 52 · ZX81 0x633A
    fdb inimigo_pose_52,inimigo_glifos_52
    fcb $33,$33,$33,$00
; --- Poses SG24 e máscaras de colisão dos descritores ---
; A pose lista pares (repetições, índice de linha) e termina em zero.
; Os índices baixos têm uma rotina compilada quando o alinhamento e a paleta permitem.
; Cada máscara de colisão ocupa quatro por quatro glifos ZX81.
; Descritor 00 · índices em inimigos_linhas: 0x00, 0x11, 0x07, 0x12, 0x13, 0x14, 0x15, 0x16
inimigo_pose_0:
    fcb $08,$00,$01,$11,$03,$07,$01,$12,$03,$13,$04,$14,$04,$15,$03,$16
    fcb $04,$07,$01,$11,$00
inimigo_glifos_0:
    fcb $00,$00,$00,$00,$81,$07,$82,$00,$07,$81,$80,$00,$84,$80,$07,$00
; Descritor 01 · índices em inimigos_linhas: 0x00, 0x11, 0x07, 0x16, 0x15, 0x14, 0x13, 0x12
inimigo_pose_1:
    fcb $08,$00,$01,$11,$04,$07,$03,$16,$04,$15,$04,$14,$03,$13,$01,$12
    fcb $03,$07,$01,$11,$00
inimigo_glifos_1:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$82,$84,$80,$00,$84,$82,$07,$00
; Descritor 02 · índices em inimigos_linhas: 0x00, 0x11, 0x07, 0x16, 0x17, 0x13, 0x14, 0x18
inimigo_pose_2:
    fcb $08,$00,$01,$11,$04,$07,$03,$16,$04,$17,$04,$13,$03,$14,$01,$18
    fcb $03,$07,$01,$11,$00
inimigo_glifos_2:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$80,$07,$81,$00,$84,$81,$07,$00
; Descritor 03 · índices em inimigos_linhas: 0x00, 0x11, 0x07, 0x18, 0x14, 0x13, 0x17, 0x16
inimigo_pose_3:
    fcb $08,$00,$01,$11,$03,$07,$01,$18,$03,$14,$04,$13,$04,$17,$03,$16
    fcb $04,$07,$01,$11,$00
inimigo_glifos_3:
    fcb $00,$00,$00,$00,$81,$84,$82,$00,$80,$82,$84,$00,$84,$80,$07,$00
; Descritor 04 · índices em inimigos_linhas: 0x19, 0x01, 0x02, 0x1A, 0x06, 0x05, 0x1B, 0x09
inimigo_pose_4:
    fcb $01,$19,$04,$01,$03,$02,$01,$1A,$03,$06,$04,$05,$04,$1B,$03,$09
    fcb $04,$02,$04,$01,$01,$19,$00
inimigo_glifos_4:
    fcb $87,$80,$80,$04,$80,$07,$81,$80,$80,$81,$80,$80,$02,$80,$80,$01
; Descritor 05 · índices em inimigos_linhas: 0x19, 0x01, 0x02, 0x09, 0x1B, 0x05, 0x06, 0x1A
inimigo_pose_5:
    fcb $01,$19,$04,$01,$04,$02,$03,$09,$04,$1B,$04,$05,$03,$06,$01,$1A
    fcb $03,$02,$04,$01,$01,$19,$00
inimigo_glifos_5:
    fcb $87,$80,$80,$04,$80,$84,$80,$80,$80,$82,$84,$80,$02,$80,$80,$01
; Descritor 06 · índices em inimigos_linhas: 0x19, 0x01, 0x02, 0x09, 0x1C, 0x06, 0x05, 0x1D
inimigo_pose_6:
    fcb $01,$19,$04,$01,$04,$02,$03,$09,$04,$1C,$04,$06,$03,$05,$01,$1D
    fcb $03,$02,$04,$01,$01,$19,$00
inimigo_glifos_6:
    fcb $87,$80,$80,$04,$80,$80,$07,$80,$80,$07,$81,$80,$02,$80,$80,$01
; Descritor 07 · índices em inimigos_linhas: 0x19, 0x01, 0x02, 0x1D, 0x05, 0x06, 0x1C, 0x09
inimigo_pose_7:
    fcb $01,$19,$04,$01,$03,$02,$01,$1D,$03,$05,$04,$06,$04,$1C,$03,$09
    fcb $04,$02,$04,$01,$01,$19,$00
inimigo_glifos_7:
    fcb $87,$80,$80,$04,$80,$82,$84,$80,$80,$80,$82,$80,$02,$80,$80,$01
; Descritor 08 · índices em inimigos_linhas: 0x1E, 0x1F, 0x20, 0x00, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x29, 0x03, 0x2A, 0x2B
inimigo_pose_8:
    fcb $01,$1E,$01,$1F,$01,$20,$01,$1E,$04,$00,$01,$21,$01,$22,$01,$23
    fcb $01,$21,$01,$1E,$01,$1F,$01,$20,$01,$1E,$01,$24,$01,$25,$01,$26
    fcb $01,$24,$01,$27,$01,$28,$01,$29,$01,$27,$04,$03,$01,$2A,$02,$2B
    fcb $01,$2A,$00
inimigo_glifos_8:
    fcb $00,$01,$00,$00,$01,$06,$02,$00,$86,$00,$06,$00,$09,$08,$09,$00
; Descritor 09 · índices em inimigos_linhas: 0x2C, 0x2D, 0x2E, 0x1F, 0x20, 0x1E, 0x2F, 0x30, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38
; Descritor 09 · índices em inimigos_linhas: 0x39, 0x3A, 0x03, 0x2A, 0x2B
inimigo_pose_9:
    fcb $01,$2C,$01,$2D,$01,$2E,$01,$2C,$01,$1F,$01,$20,$01,$1E,$01,$1F
    fcb $01,$2F,$01,$30,$01,$31,$01,$2F,$01,$32,$01,$33,$01,$34,$01,$32
    fcb $01,$35,$01,$36,$01,$37,$01,$35,$01,$38,$01,$39,$01,$3A,$01,$38
    fcb $01,$2E,$03,$03,$01,$2A,$02,$2B,$01,$2A,$00
inimigo_glifos_9:
    fcb $00,$06,$00,$00,$87,$00,$01,$00,$04,$01,$06,$00,$09,$08,$09,$00
; Descritor 10 · índices em inimigos_linhas: 0x2C, 0x2D, 0x2E, 0x00, 0x20, 0x1E, 0x1F, 0x22, 0x23, 0x21, 0x27, 0x28, 0x29, 0x03, 0x2A, 0x2B
inimigo_pose_10:
    fcb $01,$2C,$01,$2D,$01,$2E,$01,$2C,$04,$00,$01,$20,$01,$1E,$01,$1F
    fcb $01,$20,$01,$22,$01,$23,$01,$21,$01,$22,$04,$00,$01,$27,$01,$28
    fcb $01,$29,$01,$27,$04,$03,$01,$2A,$02,$2B,$01,$2A,$00
inimigo_glifos_10:
    fcb $00,$02,$00,$00,$04,$86,$87,$00,$87,$00,$04,$00,$09,$08,$09,$00
; Descritor 11 · índices em inimigos_linhas: 0x1E, 0x1F, 0x20, 0x2D, 0x2E, 0x2C, 0x3B, 0x3C, 0x3D, 0x39, 0x3A, 0x38, 0x27, 0x28, 0x29, 0x03
; Descritor 11 · índices em inimigos_linhas: 0x2A, 0x2B
inimigo_pose_11:
    fcb $01,$1E,$01,$1F,$01,$20,$01,$1E,$01,$2D,$01,$2E,$01,$2C,$01,$2D
    fcb $01,$3B,$01,$3C,$01,$3D,$01,$3B,$01,$39,$01,$3A,$01,$38,$01,$39
    fcb $01,$1F,$01,$20,$01,$1E,$01,$1F,$01,$27,$01,$28,$01,$29,$01,$27
    fcb $04,$03,$01,$2A,$02,$2B,$01,$2A,$00
inimigo_glifos_11:
    fcb $00,$86,$00,$00,$06,$00,$06,$00,$87,$01,$04,$00,$09,$08,$09,$00
; Descritor 12 · índices em inimigos_linhas: 0x3E, 0x3F, 0x40, 0x41, 0x42, 0x43, 0x0C, 0x0F, 0x10, 0x44, 0x00
inimigo_pose_12:
    fcb $01,$3E,$02,$3F,$02,$3E,$02,$40,$01,$41,$01,$42,$02,$43,$05,$0C
    fcb $01,$0F,$02,$10,$01,$40,$04,$44,$01,$40,$02,$10,$01,$41,$04,$00
    fcb $00
inimigo_glifos_12:
    fcb $8B,$04,$00,$00,$00,$84,$00,$00,$07,$03,$00,$00,$03,$03,$00,$00
; Descritor 13 · índices em inimigos_linhas: 0x00, 0x3E, 0x3F, 0x40, 0x10, 0x0F, 0x0C, 0x44, 0x41
inimigo_pose_13:
    fcb $08,$00,$01,$3E,$02,$3F,$01,$3E,$01,$40,$02,$10,$01,$0F,$04,$0C
    fcb $01,$0F,$02,$10,$01,$40,$04,$44,$01,$40,$02,$10,$01,$41,$00
inimigo_glifos_13:
    fcb $00,$00,$00,$00,$8B,$83,$00,$00,$83,$81,$00,$00,$82,$83,$00,$00
; Descritor 14 · índices em inimigos_linhas: 0x43, 0x42, 0x0F, 0x41, 0x3F, 0x3E, 0x44, 0x40, 0x10, 0x0C, 0x00
inimigo_pose_14:
    fcb $01,$43,$02,$42,$02,$43,$02,$0F,$01,$41,$01,$3F,$02,$3E,$05,$44
    fcb $01,$40,$02,$10,$01,$0F,$04,$0C,$01,$0F,$02,$10,$01,$41,$04,$00
    fcb $00
inimigo_glifos_14:
    fcb $87,$8B,$00,$00,$07,$00,$00,$00,$03,$84,$00,$00,$03,$03,$00,$00
; Descritor 15 · índices em inimigos_linhas: 0x00, 0x43, 0x42, 0x0F, 0x10, 0x40, 0x44, 0x0C, 0x41
inimigo_pose_15:
    fcb $08,$00,$01,$43,$02,$42,$01,$43,$01,$0F,$02,$10,$01,$40,$04,$44
    fcb $01,$40,$02,$10,$01,$0F,$04,$0C,$01,$0F,$02,$10,$01,$41,$00
inimigo_glifos_15:
    fcb $00,$00,$00,$00,$83,$8B,$00,$00,$82,$83,$00,$00,$83,$81,$00,$00
; Descritor 16 · índices em inimigos_linhas: 0x00, 0x45, 0x46, 0x47, 0x48, 0x49, 0x4A, 0x4B, 0x4C, 0x4D, 0x4E, 0x4F, 0x50
inimigo_pose_16:
    fcb $04,$00,$01,$45,$03,$46,$04,$47,$01,$48,$02,$49,$01,$4A,$03,$4B
    fcb $01,$4C,$01,$4D,$01,$4C,$02,$4D,$01,$4E,$02,$4F,$05,$50,$00
inimigo_glifos_16:
    fcb $00,$00,$83,$04,$83,$00,$01,$05,$85,$94,$80,$01,$03,$85,$85,$00
; Descritor 17 · índices em inimigos_linhas: 0x45, 0x46, 0x51, 0x48, 0x49, 0x4A, 0x4B, 0x4C, 0x4D, 0x4E, 0x4F, 0x50, 0x00
inimigo_pose_17:
    fcb $01,$45,$02,$46,$01,$51,$01,$48,$02,$49,$01,$4A,$03,$4B,$01,$4C
    fcb $01,$4D,$01,$4C,$02,$4D,$01,$4E,$02,$4F,$05,$50,$08,$00,$00
inimigo_glifos_17:
    fcb $83,$00,$03,$05,$85,$94,$80,$01,$03,$85,$85,$00,$00,$00,$00,$00
; Descritor 18 · índices em inimigos_linhas: 0x00, 0x42, 0x0F, 0x0D, 0x3F, 0x52, 0x4A, 0x4B, 0x53, 0x54, 0x55, 0x56, 0x57
inimigo_pose_18:
    fcb $04,$00,$01,$42,$03,$0F,$04,$0D,$01,$3F,$02,$52,$01,$4A,$03,$4B
    fcb $01,$53,$01,$54,$01,$53,$02,$54,$01,$55,$02,$56,$05,$57,$00
inimigo_glifos_18:
    fcb $87,$83,$00,$00,$85,$02,$00,$83,$02,$80,$94,$05,$00,$05,$05,$03
; Descritor 19 · índices em inimigos_linhas: 0x42, 0x0F, 0x41, 0x3F, 0x52, 0x4A, 0x4B, 0x53, 0x54, 0x55, 0x56, 0x57, 0x00
inimigo_pose_19:
    fcb $01,$42,$02,$0F,$01,$41,$01,$3F,$02,$52,$01,$4A,$03,$4B,$01,$53
    fcb $01,$54,$01,$53,$02,$54,$01,$55,$02,$56,$05,$57,$08,$00,$00
inimigo_glifos_19:
    fcb $85,$03,$00,$83,$02,$80,$94,$05,$00,$05,$05,$03,$00,$00,$00,$00
; Descritor 20 · índices em inimigos_linhas: 0x00, 0x58, 0x59, 0x5A, 0x5B, 0x5C, 0x5D
inimigo_pose_20:
    fcb $08,$00,$01,$58,$03,$59,$01,$5A,$03,$5B,$03,$5C,$03,$5D,$02,$5C
    fcb $03,$5B,$01,$5A,$03,$59,$01,$58,$00
inimigo_glifos_20:
    fcb $00,$00,$00,$00,$07,$07,$82,$00,$00,$00,$95,$00,$82,$82,$07,$00
; Descritor 21 · índices em inimigos_linhas: 0x00, 0x5E, 0x5F, 0x60, 0x61, 0x62, 0x63, 0x64
inimigo_pose_21:
    fcb $08,$00,$01,$5E,$02,$5F,$02,$60,$01,$61,$02,$62,$05,$63,$02,$64
    fcb $06,$63,$02,$64,$01,$00,$00
inimigo_glifos_21:
    fcb $00,$00,$00,$00,$81,$95,$82,$00,$82,$00,$81,$00,$82,$00,$81,$00
; Descritor 22 · índices em inimigos_linhas: 0x00, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6A
inimigo_pose_22:
    fcb $08,$00,$01,$65,$03,$66,$01,$67,$03,$68,$03,$69,$03,$6A,$02,$69
    fcb $03,$68,$01,$67,$03,$66,$01,$65,$00
inimigo_glifos_22:
    fcb $00,$00,$00,$00,$81,$84,$84,$00,$95,$00,$00,$00,$84,$81,$81,$00
; Descritor 23 · índices em inimigos_linhas: 0x00, 0x64, 0x63, 0x62, 0x6B, 0x5F, 0x5E
inimigo_pose_23:
    fcb $09,$00,$02,$64,$06,$63,$02,$64,$05,$63,$03,$62,$03,$6B,$01,$5F
    fcb $01,$5E,$00
inimigo_glifos_23:
    fcb $00,$00,$00,$00,$07,$00,$84,$00,$07,$00,$84,$00,$84,$95,$07,$00
; Descritor 24 · índices em inimigos_linhas: 0x6C, 0x6D, 0x6E, 0x6F, 0x0A, 0x70, 0x71, 0x43, 0x0C, 0x00
inimigo_pose_24:
    fcb $01,$6C,$01,$6D,$02,$6E,$03,$6F,$04,$0A,$01,$70,$01,$6C,$02,$71
    fcb $01,$43,$0D,$0C,$02,$43,$01,$00,$00
inimigo_glifos_24:
    fcb $00,$8B,$80,$00,$87,$81,$07,$00,$00,$85,$00,$00,$00,$81,$00,$00
; Descritor 25 · índices em inimigos_linhas: 0x6C, 0x6D, 0x6E, 0x6F, 0x0A, 0x70, 0x71, 0x43, 0x0C, 0x57, 0x72, 0x73, 0x45
inimigo_pose_25:
    fcb $01,$6C,$01,$6D,$02,$6E,$03,$6F,$04,$0A,$01,$70,$01,$6C,$02,$71
    fcb $01,$43,$05,$0C,$03,$6C,$01,$57,$02,$6E,$02,$72,$02,$73,$01,$45
    fcb $00
inimigo_glifos_25:
    fcb $00,$8B,$80,$00,$87,$81,$07,$00,$00,$81,$04,$00,$87,$05,$84,$00
; Descritor 26 · índices em inimigos_linhas: 0x6C, 0x6D, 0x6E, 0x6F, 0x0A, 0x70, 0x71, 0x43, 0x0C, 0x74, 0x0E, 0x75, 0x4D, 0x45
inimigo_pose_26:
    fcb $01,$6C,$01,$6D,$02,$6E,$03,$6F,$04,$0A,$01,$70,$01,$6C,$02,$71
    fcb $01,$43,$04,$0C,$04,$74,$01,$0E,$02,$75,$01,$4D,$04,$45,$00
inimigo_glifos_26:
    fcb $00,$8B,$80,$00,$87,$81,$07,$00,$04,$85,$00,$00,$03,$03,$84,$00
; Descritor 27 · índices em inimigos_linhas: 0x0F, 0x76, 0x77, 0x10, 0x40, 0x41, 0x71, 0x43, 0x42, 0x00
inimigo_pose_27:
    fcb $01,$0F,$01,$76,$02,$77,$03,$10,$04,$40,$01,$41,$01,$0F,$02,$71
    fcb $01,$43,$0D,$42,$02,$43,$01,$00,$00
inimigo_glifos_27:
    fcb $80,$8B,$00,$00,$84,$82,$04,$00,$00,$05,$00,$00,$00,$82,$00,$00
; Descritor 28 · índices em inimigos_linhas: 0x0F, 0x76, 0x77, 0x10, 0x40, 0x41, 0x71, 0x43, 0x42, 0x0D, 0x74, 0x78, 0x44
inimigo_pose_28:
    fcb $01,$0F,$01,$76,$02,$77,$03,$10,$04,$40,$01,$41,$01,$0F,$02,$71
    fcb $01,$43,$05,$42,$03,$0F,$01,$0D,$02,$77,$02,$74,$02,$78,$01,$44
    fcb $00
inimigo_glifos_28:
    fcb $80,$8B,$00,$00,$84,$82,$04,$00,$87,$82,$00,$00,$07,$85,$04,$00
; Descritor 29 · índices em inimigos_linhas: 0x0F, 0x76, 0x77, 0x10, 0x40, 0x41, 0x71, 0x43, 0x42, 0x72, 0x4D, 0x75, 0x0E, 0x44
inimigo_pose_29:
    fcb $01,$0F,$01,$76,$02,$77,$03,$10,$04,$40,$01,$41,$01,$0F,$02,$71
    fcb $01,$43,$04,$42,$04,$72,$01,$4D,$02,$75,$01,$0E,$04,$44,$00
inimigo_glifos_29:
    fcb $80,$8B,$00,$00,$84,$82,$04,$00,$00,$05,$87,$00,$07,$03,$03,$00
; Descritor 30 · índices em inimigos_linhas: 0x00, 0x0F, 0x0E, 0x79, 0x7A, 0x7B, 0x7C, 0x7D, 0x7E
inimigo_pose_30:
    fcb $04,$00,$01,$0F,$03,$0E,$01,$79,$02,$7A,$01,$7B,$03,$7C,$01,$7D
    fcb $04,$7E,$01,$7B,$02,$7A,$01,$79,$03,$0E,$01,$0F,$04,$00,$00
inimigo_glifos_30:
    fcb $83,$83,$04,$00,$01,$01,$84,$9B,$04,$04,$83,$80,$03,$03,$01,$00
; Descritor 31 · índices em inimigos_linhas: 0x00, 0x48, 0x7D, 0x7F, 0x80, 0x81, 0x82, 0x83, 0x84, 0x4D, 0x75, 0x71
inimigo_pose_31:
    fcb $08,$00,$01,$48,$03,$7D,$01,$7F,$02,$80,$01,$81,$04,$82,$03,$83
    fcb $01,$84,$01,$4D,$02,$75,$01,$71,$04,$00,$00
inimigo_glifos_31:
    fcb $00,$00,$00,$00,$83,$83,$81,$9B,$86,$86,$86,$80,$03,$03,$03,$00
; Descritor 32 · índices em inimigos_linhas: 0x00, 0x46, 0x85, 0x86, 0x87, 0x88, 0x89, 0x40, 0x3E
inimigo_pose_32:
    fcb $04,$00,$01,$46,$03,$85,$01,$86,$02,$87,$01,$88,$03,$89,$01,$40
    fcb $04,$3E,$01,$88,$02,$87,$01,$86,$03,$85,$01,$46,$04,$00,$00
inimigo_glifos_32:
    fcb $00,$87,$83,$83,$9B,$07,$02,$02,$80,$83,$87,$87,$00,$02,$03,$03
; Descritor 33 · índices em inimigos_linhas: 0x00, 0x3F, 0x40, 0x8A, 0x8B, 0x81, 0x8C, 0x8D, 0x8E, 0x54, 0x8F, 0x90
inimigo_pose_33:
    fcb $08,$00,$01,$3F,$03,$40,$01,$8A,$02,$8B,$01,$81,$04,$8C,$03,$8D
    fcb $01,$8E,$01,$54,$02,$8F,$01,$90,$04,$00,$00
inimigo_glifos_33:
    fcb $00,$00,$00,$00,$9B,$82,$83,$83,$80,$06,$06,$06,$00,$03,$03,$03
; Descritor 34 · índices em inimigos_linhas: 0x42, 0x0F, 0x0E, 0x91, 0x92, 0x0D, 0x93, 0x3F, 0x3E, 0x00
inimigo_pose_34:
    fcb $01,$42,$04,$0F,$03,$0E,$01,$91,$03,$92,$03,$0E,$01,$0F,$09,$0D
    fcb $02,$93,$02,$3F,$02,$3E,$01,$00,$00
inimigo_glifos_34:
    fcb $81,$80,$04,$00,$82,$82,$05,$00,$85,$85,$00,$00,$81,$02,$01,$00
; Descritor 35 · índices em inimigos_linhas: 0x42, 0x0F, 0x0E, 0x91, 0x92, 0x0D, 0x77, 0x0C, 0x70, 0x00
inimigo_pose_35:
    fcb $01,$42,$04,$0F,$03,$0E,$01,$91,$03,$92,$03,$0E,$01,$0F,$09,$0D
    fcb $02,$77,$02,$0C,$02,$70,$01,$00,$00
inimigo_glifos_35:
    fcb $81,$80,$04,$00,$82,$82,$05,$00,$85,$85,$00,$00,$03,$85,$04,$00
; Descritor 36 · índices em inimigos_linhas: 0x00, 0x94, 0x95, 0x96, 0x97, 0x46, 0x98, 0x99
inimigo_pose_36:
    fcb $04,$00,$04,$94,$01,$95,$03,$96,$04,$97,$04,$46,$04,$98,$04,$97
    fcb $04,$99,$00
inimigo_glifos_36:
    fcb $00,$83,$00,$83,$81,$8B,$04,$05,$04,$04,$07,$05,$84,$80,$01,$82
; Descritor 37 · índices em inimigos_linhas: 0x00, 0x43, 0x99, 0x9A, 0x97, 0x79, 0x47, 0x9B, 0x0F
inimigo_pose_37:
    fcb $04,$00,$04,$43,$01,$99,$03,$9A,$04,$97,$04,$79,$04,$47,$04,$9B
    fcb $04,$0F,$00
inimigo_glifos_37:
    fcb $00,$83,$00,$00,$81,$8B,$04,$07,$01,$01,$07,$05,$84,$80,$01,$03
; Descritor 38 · índices em inimigos_linhas: 0x00, 0x9C, 0x9D, 0x9E, 0x9F, 0x0F, 0xA0, 0xA1
inimigo_pose_38:
    fcb $04,$00,$04,$9C,$01,$9D,$03,$9E,$04,$9F,$04,$0F,$04,$A0,$04,$9F
    fcb $04,$A1,$00
inimigo_glifos_38:
    fcb $83,$00,$83,$00,$85,$87,$8B,$82,$85,$84,$87,$87,$81,$02,$80,$07
; Descritor 39 · índices em inimigos_linhas: 0x00, 0xA2, 0xA1, 0xA3, 0x9F, 0x86, 0x0D, 0xA4, 0x46
inimigo_pose_39:
    fcb $04,$00,$04,$A2,$01,$A1,$03,$A3,$04,$9F,$04,$86,$04,$0D,$04,$A4
    fcb $04,$46,$00
inimigo_glifos_39:
    fcb $00,$00,$83,$00,$84,$87,$8B,$82,$85,$84,$02,$02,$03,$02,$80,$07
; Descritor 40 · índices em inimigos_linhas: 0x00, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xAB, 0xAC, 0xAD, 0xAE, 0xAF, 0xB0
inimigo_pose_40:
    fcb $08,$00,$01,$A5,$02,$A6,$01,$A7,$01,$A8,$03,$A9,$04,$AA,$04,$AB
    fcb $03,$AC,$01,$AD,$01,$AE,$02,$AF,$01,$B0,$00
inimigo_glifos_40:
    fcb $00,$00,$00,$00,$00,$03,$82,$00,$05,$06,$85,$00,$84,$83,$00,$00
; Descritor 41 · índices em inimigos_linhas: 0x00, 0xB0, 0xAF, 0xAE, 0xAD, 0xAC, 0xAB, 0xAA, 0xA9, 0xA8, 0xA7, 0xA6, 0xA5
inimigo_pose_41:
    fcb $08,$00,$01,$B0,$02,$AF,$01,$AE,$01,$AD,$03,$AC,$04,$AB,$04,$AA
    fcb $03,$A9,$01,$A8,$01,$A7,$02,$A6,$01,$A5,$00
inimigo_glifos_41:
    fcb $00,$00,$00,$00,$81,$03,$00,$00,$05,$86,$85,$00,$00,$83,$07,$00
; Descritor 42 · índices em inimigos_linhas: 0x00, 0x03, 0xB1, 0x25
inimigo_pose_42:
    fcb $0D,$00,$03,$03,$07,$B1,$01,$25,$05,$00,$02,$03,$01,$00,$00
inimigo_glifos_42:
    fcb $00,$00,$00,$00,$00,$83,$00,$00,$05,$08,$85,$00,$00,$83,$00,$00
; Descritor 43 · índices em inimigos_linhas: 0x00, 0x03, 0xB2, 0xB3
inimigo_pose_43:
    fcb $09,$00,$02,$03,$05,$00,$01,$B2,$06,$B3,$01,$B2,$05,$00,$02,$03
    fcb $01,$00,$00
inimigo_glifos_43:
    fcb $00,$00,$00,$00,$00,$03,$00,$00,$85,$08,$85,$00,$00,$83,$00,$00
; Descritor 44 · índices em inimigos_linhas: 0x00, 0x03, 0x25, 0xB1
inimigo_pose_44:
    fcb $09,$00,$02,$03,$05,$00,$01,$25,$07,$B1,$03,$03,$05,$00,$00
inimigo_glifos_44:
    fcb $00,$00,$00,$00,$00,$03,$00,$00,$05,$08,$85,$00,$00,$03,$00,$00
; Descritor 45 · índices em inimigos_linhas: 0x00, 0x03, 0xB4, 0xB5
inimigo_pose_45:
    fcb $09,$00,$02,$03,$05,$00,$01,$B4,$06,$B5,$01,$B4,$05,$00,$02,$03
    fcb $01,$00,$00
inimigo_glifos_45:
    fcb $00,$00,$00,$00,$00,$03,$00,$00,$05,$08,$05,$00,$00,$83,$00,$00
; Descritor 46 · índices em inimigos_linhas: 0x08, 0x04, 0x0A, 0x0B, 0x54, 0xB6, 0xB7, 0xB8, 0x31, 0x30
inimigo_pose_46:
    fcb $01,$08,$01,$04,$01,$08,$01,$04,$01,$08,$01,$04,$01,$08,$01,$04
    fcb $01,$08,$01,$04,$01,$0A,$01,$0B,$01,$0A,$01,$0B,$01,$0A,$01,$04
    fcb $01,$0A,$01,$0B,$01,$54,$01,$B6,$01,$54,$01,$B6,$01,$54,$01,$0B
    fcb $01,$54,$01,$B7,$01,$B8,$01,$B6,$01,$31,$01,$30,$01,$31,$01,$30
    fcb $00
inimigo_glifos_46:
    fcb $00,$00,$05,$00,$00,$85,$80,$00,$00,$80,$80,$05,$02,$03,$07,$03
; Descritor 47 · índices em inimigos_linhas: 0x00, 0xB9, 0xBA, 0xBB, 0xBC, 0xBD, 0xBE
inimigo_pose_47:
    fcb $08,$00,$01,$B9,$04,$BA,$03,$BB,$04,$BC,$04,$BB,$03,$BD,$01,$BE
    fcb $03,$BA,$01,$B9,$00
inimigo_glifos_47:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$82,$82,$80,$00,$84,$83,$07,$00
; Descritor 48 · índices em inimigos_linhas: 0x00, 0xB9, 0xBA, 0xBB, 0xBF, 0xC0, 0xC1, 0xC2
inimigo_pose_48:
    fcb $08,$00,$01,$B9,$04,$BA,$03,$BB,$04,$BF,$04,$C0,$03,$C1,$01,$C2
    fcb $03,$BA,$01,$B9,$00
inimigo_glifos_48:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$80,$81,$85,$00,$84,$81,$07,$00
; Descritor 49 · índices em inimigos_linhas: 0x00, 0xB9, 0xBA, 0xBE, 0xBD, 0xBB, 0xBF
inimigo_pose_49:
    fcb $08,$00,$01,$B9,$03,$BA,$01,$BE,$03,$BD,$04,$BB,$04,$BF,$03,$BB
    fcb $04,$BA,$01,$B9,$00
inimigo_glifos_49:
    fcb $00,$00,$00,$00,$81,$03,$82,$00,$80,$84,$84,$00,$84,$80,$07,$00
; Descritor 50 · índices em inimigos_linhas: 0x00, 0xB9, 0xBA, 0xC3, 0xC4, 0xC5, 0xBC, 0xBB
inimigo_pose_50:
    fcb $08,$00,$01,$B9,$03,$BA,$01,$C3,$03,$C4,$04,$C5,$04,$BC,$03,$BB
    fcb $04,$BA,$01,$B9,$00
inimigo_glifos_50:
    fcb $00,$00,$00,$00,$81,$07,$82,$00,$05,$07,$80,$00,$84,$80,$07,$00
; Descritor 51 · índices em inimigos_linhas: 0x00, 0x45, 0xC6, 0x6C, 0x71, 0xC7, 0xC8, 0xC9, 0xCA, 0x0F, 0xCB, 0x44
inimigo_pose_51:
    fcb $08,$00,$01,$45,$03,$C6,$01,$6C,$03,$71,$01,$C7,$03,$C8,$03,$C9
    fcb $01,$CA,$03,$71,$01,$0F,$03,$CB,$01,$44,$00
inimigo_glifos_51:
    fcb $00,$00,$00,$00,$87,$80,$06,$00,$80,$06,$80,$00,$06,$80,$01,$00
; Descritor 52 · índices em inimigos_linhas: 0x00, 0x44, 0xCB, 0x0F, 0x71, 0xCA, 0xC9, 0xC8, 0xC7, 0x6C, 0xC6, 0x45
inimigo_pose_52:
    fcb $08,$00,$01,$44,$03,$CB,$01,$0F,$03,$71,$01,$CA,$03,$C9,$03,$C8
    fcb $01,$C7,$03,$71,$01,$6C,$03,$C6,$01,$45,$00
inimigo_glifos_52:
    fcb $00,$00,$00,$00,$86,$80,$04,$00,$80,$86,$80,$00,$02,$80,$86,$00
; --- Dicionário de linhas SG24 das criaturas ---
; Quatro bytes por índice. O pintor também usa estes dados para recortar e alinhar.
inimigos_linhas:
    fcb $00,$00,$00,$00,$00,$BF,$BF,$00,$B5,$BF,$BF,$BA,$00,$9F,$00,$00
    fcb $00,$00,$DA,$00,$BF,$BA,$BF,$BF,$BF,$BF,$B5,$BF,$F5,$FF,$FA,$00
    fcb $00,$00,$8A,$00,$BF,$BF,$BF,$BF,$00,$85,$8F,$00,$00,$D5,$DF,$00
    fcb $00,$85,$00,$00,$85,$85,$00,$00,$8F,$8F,$8A,$00,$85,$8F,$00,$00
    fcb $8F,$8F,$00,$00,$00,$FF,$00,$00,$F5,$FA,$FA,$00,$FF,$FA,$FF,$00
    fcb $FF,$F5,$FF,$00,$FA,$FF,$FF,$00,$FF,$FF,$FF,$00,$FF,$FF,$F5,$00
    fcb $F5,$F5,$FA,$00,$00,$B5,$BA,$00,$B5,$BF,$B5,$BA,$BF,$B5,$BF,$BF
    fcb $BF,$BF,$BA,$BF,$B5,$BA,$BF,$BA,$00,$BA,$00,$00,$00,$FA,$00,$00
    fcb $00,$9A,$00,$00,$9A,$95,$95,$00,$BA,$B5,$B5,$00,$FA,$F5,$F5,$00
    fcb $FA,$00,$F5,$00,$9A,$00,$95,$00,$BA,$00,$B5,$00,$95,$00,$9A,$00
    fcb $B5,$00,$BA,$00,$F5,$00,$FA,$00,$B5,$BF,$BA,$00,$BF,$BF,$BF,$00
    fcb $00,$B5,$00,$00,$00,$F5,$00,$00,$00,$95,$00,$00,$00,$00,$9A,$00
    fcb $00,$00,$BA,$00,$00,$00,$FA,$00,$B5,$00,$00,$00,$F5,$00,$00,$00
    fcb $95,$00,$00,$00,$00,$FA,$F5,$00,$00,$9A,$95,$00,$00,$BA,$B5,$00
    fcb $9A,$00,$9A,$00,$BA,$00,$BA,$00,$FA,$00,$FA,$00,$95,$00,$95,$00
    fcb $B5,$00,$B5,$00,$F5,$00,$F5,$00,$8F,$00,$00,$00,$85,$00,$00,$00
    fcb $8F,$8A,$00,$00,$85,$8A,$00,$00,$00,$8A,$00,$00,$00,$8F,$00,$00
    fcb $8A,$00,$00,$00,$00,$00,$85,$00,$00,$00,$8F,$8A,$00,$00,$8A,$8A
    fcb $00,$00,$00,$8A,$8F,$00,$00,$8A,$85,$00,$00,$8A,$85,$8F,$8F,$8A
    fcb $85,$8A,$8F,$00,$85,$8F,$8F,$00,$85,$85,$85,$00,$8F,$85,$85,$00
    fcb $00,$85,$85,$00,$00,$00,$85,$8A,$85,$00,$00,$8F,$00,$8F,$8A,$8A
    fcb $00,$8F,$8F,$8A,$00,$8A,$8A,$8A,$00,$8A,$8A,$8F,$00,$8A,$8A,$00
    fcb $C5,$CF,$00,$00,$CF,$CF,$CA,$00,$CA,$CA,$CA,$00,$CA,$CA,$CF,$00
    fcb $00,$00,$CF,$00,$00,$00,$CA,$00,$00,$CF,$00,$00,$C5,$CF,$CA,$00
    fcb $C5,$CA,$CA,$00,$CF,$CA,$CF,$00,$CF,$CF,$CF,$00,$CA,$00,$C5,$00
    fcb $CF,$00,$CF,$00,$00,$CF,$CA,$00,$C5,$CF,$CF,$00,$C5,$C5,$C5,$00
    fcb $CF,$C5,$C5,$00,$CF,$00,$00,$00,$C5,$00,$00,$00,$C5,$C5,$CA,$00
    fcb $00,$8F,$8A,$00,$00,$F0,$8F,$00,$00,$8A,$8F,$00,$00,$8F,$8F,$00
    fcb $00,$85,$8A,$00,$85,$8F,$8A,$00,$00,$8A,$85,$00,$85,$8A,$85,$00
    fcb $8A,$85,$00,$00,$8F,$8F,$8F,$00,$8F,$F0,$00,$00,$8F,$85,$00,$00
    fcb $8A,$85,$8A,$00,$8A,$8A,$8F,$8A,$8A,$8A,$8F,$8F,$8A,$8A,$85,$8F
    fcb $00,$00,$85,$85,$00,$00,$85,$8F,$00,$00,$00,$8F,$85,$8F,$8F,$85
    fcb $8F,$8F,$8F,$85,$8F,$8F,$8F,$8F,$8A,$8A,$8A,$8F,$85,$85,$85,$8F
    fcb $85,$85,$85,$8A,$00,$85,$8F,$8F,$85,$8F,$85,$85,$8F,$8F,$85,$85
    fcb $8F,$8A,$85,$85,$8A,$8A,$00,$00,$8A,$8F,$8F,$8A,$8A,$8F,$8F,$8F
    fcb $8F,$85,$85,$85,$8F,$8A,$8A,$8A,$85,$8A,$8A,$8A,$00,$8F,$8F,$8F
    fcb $00,$85,$8F,$8A,$80,$8A,$80,$00,$8A,$8A,$8A,$00,$85,$85,$8A,$00
    fcb $00,$8F,$00,$8F,$85,$8F,$00,$8A,$85,$85,$00,$8A,$8F,$8F,$8A,$8A
    fcb $8A,$8A,$8A,$8A,$85,$8F,$00,$8F,$85,$85,$00,$8F,$8F,$8F,$8A,$8F
    fcb $8F,$00,$8F,$00,$85,$00,$8F,$8A,$85,$00,$8A,$8A,$85,$85,$8F,$8F
    fcb $85,$85,$85,$85,$8F,$00,$8F,$8A,$00,$00,$8F,$00,$8F,$00,$8A,$8A
    fcb $8F,$85,$8F,$8F,$00,$A5,$00,$00,$00,$AF,$AA,$00,$00,$A5,$AA,$00
    fcb $00,$00,$AA,$00,$00,$00,$AF,$00,$AA,$A5,$A5,$00,$AA,$AA,$A5,$00
    fcb $AF,$00,$00,$00,$A5,$00,$00,$00,$A5,$AA,$00,$00,$A5,$AF,$00,$00
    fcb $00,$AA,$00,$00,$9A,$FF,$95,$00,$00,$FA,$95,$00,$95,$FF,$95,$00
    fcb $9A,$F5,$00,$00,$9A,$FF,$9A,$00,$00,$DF,$DF,$DA,$D5,$DF,$DF,$DF
    fcb $85,$8F,$8F,$8F,$00,$EF,$00,$00,$E5,$EF,$EA,$00,$EF,$EF,$EF,$00
    fcb $EA,$EA,$EF,$00,$EF,$00,$EF,$00,$E5,$00,$EA,$00,$EF,$E5,$E5,$00
    fcb $EF,$EF,$E5,$00,$EF,$E5,$EF,$00,$E5,$E5,$EA,$00,$E5,$EA,$EA,$00
    fcb $EF,$EA,$EF,$00,$EA,$EF,$EF,$00,$00,$8F,$85,$00,$85,$D5,$8A,$00
    fcb $8F,$D5,$8F,$00,$8F,$DA,$8F,$00,$85,$DA,$8A,$00,$8A,$8F,$00,$00
; --- Vetores das linhas compiladas das criaturas ---
; O primeiro banco usa cores fixas. O segundo lê a cor em <inimigos_cor.
; X aponta para a linha de destino. As rotinas preservam X.
inimigos_linhas_compiladas:
    fdb inimigo_linha_compilada_0,inimigo_linha_compilada_1,inimigo_linha_compilada_2,inimigo_linha_compilada_3,inimigo_linha_compilada_4,inimigo_linha_compilada_5,inimigo_linha_compilada_6,inimigo_linha_compilada_7,inimigo_linha_compilada_8,inimigo_linha_compilada_9,inimigo_linha_compilada_10,inimigo_linha_compilada_11
inimigos_linhas_compiladas_cor:
    fdb inimigo_linha_compilada_cor_0,inimigo_linha_compilada_cor_1,inimigo_linha_compilada_cor_2,inimigo_linha_compilada_cor_3,inimigo_linha_compilada_cor_4
inimigos_linhas_compiladas_fim:
; --- Rotinas de uma linha com cor fixa ---
; @sprites-compilados inicio inimigos_linhas_compiladas
inimigo_linha_compilada_0:
    rts
inimigo_linha_compilada_1:
    ldd #$BFBF
    std 1,x
    rts
inimigo_linha_compilada_2:
    ldd #$B5BF
    std ,x
    ldd #$BFBA
    std 2,x
    rts
inimigo_linha_compilada_3:
    lda #$9F
    sta 1,x
    rts
inimigo_linha_compilada_4:
    lda #$DA
    sta 2,x
    rts
inimigo_linha_compilada_5:
    ldd #$BFBA
    std ,x
    ldd #$BFBF
    std 2,x
    rts
inimigo_linha_compilada_6:
    ldd #$BFBF
    std ,x
    ldd #$B5BF
    std 2,x
    rts
inimigo_linha_compilada_7:
    ldd #$F5FF
    std ,x
    lda #$FA
    sta 2,x
    rts
inimigo_linha_compilada_8:
    lda #$8A
    sta 2,x
    rts
inimigo_linha_compilada_9:
    ldd #$BFBF
    std ,x
    std 2,x
    rts
inimigo_linha_compilada_10:
    ldd #$858F
    std 1,x
    rts
inimigo_linha_compilada_11:
    ldd #$D5DF
    std 1,x
    rts
; @sprites-compilados fim inimigos_linhas_compiladas
; --- Rotinas de uma linha com cor escolhida pelo pintor ---
; @sprites-compilados inicio inimigos_linhas_compiladas_cor
inimigo_linha_compilada_cor_0:
    lda <inimigos_cor
    ora #$05
    sta 1,x
    rts
inimigo_linha_compilada_cor_1:
    lda <inimigos_cor
    ora #$05
    sta ,x
    sta 1,x
    rts
inimigo_linha_compilada_cor_2:
    lda <inimigos_cor
    ora #$0F
    sta ,x
    sta 1,x
    lda <inimigos_cor
    ora #$0A
    sta 2,x
    rts
inimigo_linha_compilada_cor_3:
    lda <inimigos_cor
    ora #$05
    sta ,x
    lda <inimigos_cor
    ora #$0F
    sta 1,x
    rts
inimigo_linha_compilada_cor_4:
    lda <inimigos_cor
    ora #$0F
    sta ,x
    sta 1,x
    rts
; @sprites-compilados fim inimigos_linhas_compiladas_cor
; --- Jacaré: dados de linhas com cores pré-calculadas ---
; FDB indexado pela mesma linha de inimigos_linhas. Zero indica ausência.
; Cada entrada presente contém três versões da linha: verde, ciano e amarela.
inimigos_jacares_coloridos:
    fdb inimigo_jacare_linha_0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,inimigo_jacare_linha_14,inimigo_jacare_linha_15
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,inimigo_jacare_linha_62,inimigo_jacare_linha_63
    fdb inimigo_jacare_linha_64,0,0,0,0,0,inimigo_jacare_linha_70,0
    fdb inimigo_jacare_linha_72,0,0,0,0,inimigo_jacare_linha_77,0,0
    fdb 0,0,0,0,inimigo_jacare_linha_84,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,inimigo_jacare_linha_113,0,0,0,inimigo_jacare_linha_117,0,0
    fdb 0,inimigo_jacare_linha_121,inimigo_jacare_linha_122,inimigo_jacare_linha_123,inimigo_jacare_linha_124,inimigo_jacare_linha_125,inimigo_jacare_linha_126,inimigo_jacare_linha_127
    fdb inimigo_jacare_linha_128,inimigo_jacare_linha_129,inimigo_jacare_linha_130,inimigo_jacare_linha_131,inimigo_jacare_linha_132,inimigo_jacare_linha_133,inimigo_jacare_linha_134,inimigo_jacare_linha_135
    fdb inimigo_jacare_linha_136,inimigo_jacare_linha_137,inimigo_jacare_linha_138,inimigo_jacare_linha_139,inimigo_jacare_linha_140,inimigo_jacare_linha_141,inimigo_jacare_linha_142,inimigo_jacare_linha_143
    fdb inimigo_jacare_linha_144
inimigo_jacare_linha_0:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
inimigo_jacare_linha_14:
    fcb $8F,$8F,$8A,$00,$DF,$DF,$DA,$00,$9F,$9F,$9A,$00
inimigo_jacare_linha_15:
    fcb $85,$8F,$00,$00,$D5,$DF,$00,$00,$95,$9F,$00,$00
inimigo_jacare_linha_62:
    fcb $8F,$00,$00,$00,$DF,$00,$00,$00,$9F,$00,$00,$00
inimigo_jacare_linha_63:
    fcb $85,$00,$00,$00,$D5,$00,$00,$00,$95,$00,$00,$00
inimigo_jacare_linha_64:
    fcb $8F,$8A,$00,$00,$DF,$DA,$00,$00,$9F,$9A,$00,$00
inimigo_jacare_linha_70:
    fcb $00,$00,$8F,$8A,$00,$00,$DF,$DA,$00,$00,$9F,$9A
inimigo_jacare_linha_72:
    fcb $00,$00,$00,$8A,$00,$00,$00,$DA,$00,$00,$00,$9A
inimigo_jacare_linha_77:
    fcb $85,$8F,$8F,$00,$D5,$DF,$DF,$00,$95,$9F,$9F,$00
inimigo_jacare_linha_84:
    fcb $00,$8F,$8F,$8A,$00,$DF,$DF,$DA,$00,$9F,$9F,$9A
inimigo_jacare_linha_113:
    fcb $85,$8F,$8A,$00,$D5,$DF,$DA,$00,$95,$9F,$9A,$00
inimigo_jacare_linha_117:
    fcb $8F,$8F,$8F,$00,$DF,$DF,$DF,$00,$9F,$9F,$9F,$00
inimigo_jacare_linha_121:
    fcb $8A,$8A,$8F,$8A,$DA,$DA,$DF,$DA,$9A,$9A,$9F,$9A
inimigo_jacare_linha_122:
    fcb $8A,$8A,$8F,$8F,$DA,$DA,$DF,$DF,$9A,$9A,$9F,$9F
inimigo_jacare_linha_123:
    fcb $8A,$8A,$85,$8F,$DA,$DA,$D5,$DF,$9A,$9A,$95,$9F
inimigo_jacare_linha_124:
    fcb $00,$00,$85,$85,$00,$00,$D5,$D5,$00,$00,$95,$95
inimigo_jacare_linha_125:
    fcb $00,$00,$85,$8F,$00,$00,$D5,$DF,$00,$00,$95,$9F
inimigo_jacare_linha_126:
    fcb $00,$00,$00,$8F,$00,$00,$00,$DF,$00,$00,$00,$9F
inimigo_jacare_linha_127:
    fcb $85,$8F,$8F,$85,$D5,$DF,$DF,$D5,$95,$9F,$9F,$95
inimigo_jacare_linha_128:
    fcb $8F,$8F,$8F,$85,$DF,$DF,$DF,$D5,$9F,$9F,$9F,$95
inimigo_jacare_linha_129:
    fcb $8F,$8F,$8F,$8F,$DF,$DF,$DF,$DF,$9F,$9F,$9F,$9F
inimigo_jacare_linha_130:
    fcb $8A,$8A,$8A,$8F,$DA,$DA,$DA,$DF,$9A,$9A,$9A,$9F
inimigo_jacare_linha_131:
    fcb $85,$85,$85,$8F,$D5,$D5,$D5,$DF,$95,$95,$95,$9F
inimigo_jacare_linha_132:
    fcb $85,$85,$85,$8A,$D5,$D5,$D5,$DA,$95,$95,$95,$9A
inimigo_jacare_linha_133:
    fcb $00,$85,$8F,$8F,$00,$D5,$DF,$DF,$00,$95,$9F,$9F
inimigo_jacare_linha_134:
    fcb $85,$8F,$85,$85,$D5,$DF,$D5,$D5,$95,$9F,$95,$95
inimigo_jacare_linha_135:
    fcb $8F,$8F,$85,$85,$DF,$DF,$D5,$D5,$9F,$9F,$95,$95
inimigo_jacare_linha_136:
    fcb $8F,$8A,$85,$85,$DF,$DA,$D5,$D5,$9F,$9A,$95,$95
inimigo_jacare_linha_137:
    fcb $8A,$8A,$00,$00,$DA,$DA,$00,$00,$9A,$9A,$00,$00
inimigo_jacare_linha_138:
    fcb $8A,$8F,$8F,$8A,$DA,$DF,$DF,$DA,$9A,$9F,$9F,$9A
inimigo_jacare_linha_139:
    fcb $8A,$8F,$8F,$8F,$DA,$DF,$DF,$DF,$9A,$9F,$9F,$9F
inimigo_jacare_linha_140:
    fcb $8F,$85,$85,$85,$DF,$D5,$D5,$D5,$9F,$95,$95,$95
inimigo_jacare_linha_141:
    fcb $8F,$8A,$8A,$8A,$DF,$DA,$DA,$DA,$9F,$9A,$9A,$9A
inimigo_jacare_linha_142:
    fcb $85,$8A,$8A,$8A,$D5,$DA,$DA,$DA,$95,$9A,$9A,$9A
inimigo_jacare_linha_143:
    fcb $00,$8F,$8F,$8F,$00,$DF,$DF,$DF,$00,$9F,$9F,$9F
inimigo_jacare_linha_144:
    fcb $00,$85,$8F,$8A,$00,$D5,$DF,$DA,$00,$95,$9F,$9A
inimigos_passos:
    fcb $FF,$FF,$04,$FF,$00,$04,$FF,$01,$04,$00,$FF,$05,$00,$00,$05,$00
    fcb $01,$05,$01,$FF,$06,$01,$00,$06,$01,$01,$06
inimigos_movimentos:
    fdb inimigo_mov_0,inimigo_mov_1,inimigo_mov_2,inimigo_mov_3,inimigo_mov_4,inimigo_mov_5,inimigo_mov_6,inimigo_mov_7,inimigo_mov_8,inimigo_mov_9,inimigo_mov_10,inimigo_mov_11,inimigo_mov_12,inimigo_mov_13,inimigo_mov_14,inimigo_mov_15
inimigo_mov_0:
inimigo_repetir_0:
    fcb $0C,$FF
    fdb inimigo_repetir_0
inimigo_mov_1:
inimigo_repetir_1:
    fcb $03,$FF
    fdb inimigo_repetir_1
inimigo_mov_2:
inimigo_repetir_2:
    fcb $15,$FF
    fdb inimigo_repetir_2
inimigo_mov_3:
inimigo_repetir_3:
    fcb $09,$09,$09,$09,$0C,$0C,$0C,$0C,$0C,$0C,$0F,$0F,$0F,$0F,$FF
    fdb inimigo_repetir_3
inimigo_mov_4:
inimigo_repetir_4:
    fcb $00,$00,$00,$00,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $06,$06,$06,$06,$FF
    fdb inimigo_repetir_4
inimigo_mov_5:
inimigo_repetir_5:
    fcb $12,$12,$12,$12,$18,$18,$18,$18,$FF
    fdb inimigo_repetir_5
inimigo_mov_6:
    fcb $12,$12,$12
inimigo_repetir_6:
    fcb $15,$FF
    fdb inimigo_repetir_6
inimigo_mov_7:
    fcb $00,$00,$00,$00
inimigo_repetir_7:
    fcb $03,$FF
    fdb inimigo_repetir_7
inimigo_mov_8:
inimigo_repetir_8:
    fcb $09,$09,$09,$09,$15,$15,$15,$15,$15,$15,$15,$0F,$0F,$0F,$0F,$15
    fcb $15,$15,$15,$15,$15,$15,$FF
    fdb inimigo_repetir_8
inimigo_mov_9:
inimigo_repetir_9:
    fcb $09,$09,$09,$09,$03,$03,$03,$03,$03,$03,$03,$0F,$0F,$0F,$0F,$03
    fcb $03,$03,$03,$03,$03,$03,$FF
    fdb inimigo_repetir_9
inimigo_mov_10:
inimigo_repetir_10:
    fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $FF
    fdb inimigo_repetir_10
inimigo_mov_11:
inimigo_repetir_11:
    fcb $09,$09,$09,$09,$0F,$0F,$0F,$0F,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $15,$15,$15,$15,$FF
    fdb inimigo_repetir_11
inimigo_mov_12:
inimigo_repetir_12:
    fcb $09,$09,$09,$09,$0F,$0F,$0F,$0F,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $03,$03,$03,$03,$FF
    fdb inimigo_repetir_12
inimigo_mov_13:
inimigo_repetir_13:
    fcb $15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $FF
    fdb inimigo_repetir_13
inimigo_mov_14:
inimigo_repetir_14:
    fcb $09,$09,$09,$09,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $15,$15,$15,$15,$0F,$0F,$0F,$0F,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $03,$03,$03,$03,$03,$03,$03,$03,$FF
    fdb inimigo_repetir_14
inimigo_mov_15:
inimigo_repetir_15:
    fcb $09,$09,$09,$09,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $03,$03,$03,$03,$0F,$0F,$0F,$0F,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $15,$15,$15,$15,$15,$15,$15,$15,$FF
    fdb inimigo_repetir_15
inimigo_mov_peixe_liberto:
    fcb $09
inimigo_repetir_peixe_liberto:
    fcb $15,$15,$15,$12,$15,$15,$12,$15,$15,$12,$15,$15,$12,$15,$15,$15
    fcb $03,$03,$03,$06,$03,$03,$06,$03,$03,$06,$03,$03,$06,$03,$03,$03
    fcb $FF
    fdb inimigo_repetir_peixe_liberto
inimigos_kid_glifos:
    fcb $85,$9B,$00,$02,$82,$04,$00,$05,$00,$00,$82,$00,$85,$9B,$00,$02
    fcb $82,$04,$87,$82,$00,$07,$85,$04,$85,$9B,$00,$02,$82,$04,$00,$05
    fcb $87,$07,$03,$03,$85,$9B,$00,$02,$82,$81,$00,$82,$04,$00,$00,$82
    fcb $00,$9B,$05,$87,$81,$01,$00,$85,$00,$00,$81,$00,$00,$9B,$05,$87
    fcb $81,$01,$00,$81,$04,$87,$05,$84,$00,$9B,$05,$87,$81,$01,$04,$85
    fcb $00,$03,$03,$84,$00,$9B,$05,$82,$81,$01,$87,$81,$00,$81,$00,$00
inimigos_aranha_curso:
    fcb $28,$28,$28,$20,$18,$10,$08,$00,$00,$00,$00,$00,$00,$00,$08,$10
    fcb $18,$20
inimigos_aranha_curso_fim:
; --- Carapeba: poses para os lagos ciano e azul ---
inimigo_carapeba_cinza:
inimigo_carapeba_preto:
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$CF,$80,$80,$80,$80,$80,$80,$80,$80,$CF
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$CF,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$CF,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$CF,$80,$80,$80,$CF
    fcb $CF,$80,$CF,$CF,$CF,$80,$80,$80,$CF,$CF,$80,$CF,$CF,$CF,$80,$80
    fcb $80,$CF,$CF,$80,$CF,$CF,$CF,$80,$80,$80,$CF,$CF,$CF,$CF,$CF,$CF
    fcb $CF,$80,$CF,$CF,$80,$CF,$CF,$C5,$CF,$CF,$80,$CF,$CF,$80,$CF,$CF
    fcb $C5,$CF,$CF,$80,$CF,$CF,$80,$CF,$CF,$CF,$CF,$CF,$80,$CF,$CF,$80
    fcb $80,$80,$CF,$CF,$CF,$CF,$CF,$80,$80,$80,$80,$CF,$CF,$CF,$CF,$CF
    fcb $80,$80,$80,$80,$CF,$CF,$CF,$CF,$CF,$80,$80,$80,$80,$CF,$CF,$CF
    fcb $CF,$CF,$80,$80,$CF,$CF,$CF,$CF,$80,$80,$CF,$CF,$80,$CF,$CF,$CF
    fcb $CF,$80,$80,$CF,$CF,$80,$CF,$CF,$CF,$CF,$80,$80,$CF,$CF,$80,$CF
    fcb $CF,$CF,$CF,$80,$80,$CF,$CF,$80,$80,$CF,$CF,$80,$80,$80,$80,$CF
    fcb $CF,$80,$CF,$CF,$80,$80,$80,$80,$CF,$CF,$80,$CF,$CF,$80,$80,$80
    fcb $80,$CF,$CF,$80,$CF,$CF,$80,$80,$80,$80,$CF,$CF,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
; --- Carapeba: dados da pose intermediária sobre água ciano ---
inimigo_carapeba_ciano_meio:
    fdb carapeba_ciano_linha_0,carapeba_ciano_linha_0,carapeba_ciano_linha_0,carapeba_ciano_linha_0,carapeba_ciano_linha_1,carapeba_ciano_linha_2,carapeba_ciano_linha_1,carapeba_ciano_linha_2
    fdb carapeba_ciano_linha_3,carapeba_ciano_linha_4,carapeba_ciano_linha_3,carapeba_ciano_linha_4,carapeba_ciano_linha_5,carapeba_ciano_linha_6,carapeba_ciano_linha_7,carapeba_ciano_linha_8
    fdb carapeba_ciano_linha_9,carapeba_ciano_linha_10,carapeba_ciano_linha_9,carapeba_ciano_linha_10,carapeba_ciano_linha_11,carapeba_ciano_linha_12,carapeba_ciano_linha_11,carapeba_ciano_linha_12
    fdb carapeba_ciano_linha_13,carapeba_ciano_linha_14,carapeba_ciano_linha_13,carapeba_ciano_linha_14,carapeba_ciano_linha_0,carapeba_ciano_linha_0,carapeba_ciano_linha_0,carapeba_ciano_linha_0
carapeba_ciano_linha_0:
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80
carapeba_ciano_linha_1:
    fcb $80,$80,$80,$CF,$80,$80,$80,$80,$80,$80
carapeba_ciano_linha_2:
    fcb $80,$80,$CF,$80,$80,$80,$80,$80,$80,$80
carapeba_ciano_linha_3:
    fcb $80,$80,$CF,$CF,$CF,$80,$80,$80,$CF,$CF
carapeba_ciano_linha_4:
    fcb $80,$CF,$CF,$CF,$80,$80,$80,$CF,$CF,$80
carapeba_ciano_linha_5:
    fcb $80,$CF,$CF,$CF,$CF,$CF,$80,$CF,$CF,$80
carapeba_ciano_linha_6:
    fcb $CF,$CF,$CA,$CF,$CF,$80,$CF,$CF,$80,$80
carapeba_ciano_linha_7:
    fcb $80,$CF,$CA,$CF,$CF,$CF,$80,$CF,$CF,$80
carapeba_ciano_linha_8:
    fcb $CF,$CF,$CF,$CF,$CF,$80,$CF,$CF,$80,$80
carapeba_ciano_linha_9:
    fcb $80,$80,$80,$CF,$CF,$CF,$CF,$CF,$80,$80
carapeba_ciano_linha_10:
    fcb $80,$80,$CF,$CF,$CF,$CF,$CF,$80,$80,$80
carapeba_ciano_linha_11:
    fcb $80,$CF,$CF,$CF,$CF,$80,$80,$CF,$CF,$80
carapeba_ciano_linha_12:
    fcb $CF,$CF,$CF,$CF,$80,$80,$CF,$CF,$80,$80
carapeba_ciano_linha_13:
    fcb $80,$80,$CF,$CF,$80,$80,$80,$80,$CF,$CF
carapeba_ciano_linha_14:
    fcb $80,$CF,$CF,$80,$80,$80,$80,$CF,$CF,$80
inimigos_fundo_b:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00
; --- Kid na água: dados das poses de nado ---
; Direita e esquerda, cada uma com dois alinhamentos horizontais.
; Em cada alinhamento a cabeça é comum aos três quadros do corpo.
kid_nado_cabecas:
    fcb $00,$F5,$FF,$00,$00,$F5,$FF,$00,$00,$C5,$C5,$00,$00,$C5,$C5,$00
    fcb $00,$C5,$CF,$00,$00,$C5,$CF,$00,$00,$C5,$CF,$00,$00,$C5,$CF,$00
    fcb $00,$C5,$CA,$00,$00,$C5,$CA,$00,$00,$00,$FF,$FA,$00,$00,$FF,$FA
    fcb $00,$00,$CA,$CA,$00,$00,$CA,$CA,$00,$00,$CF,$CA,$00,$00,$CF,$CA
    fcb $00,$00,$CF,$CA,$00,$00,$CF,$CA,$00,$00,$CF,$00,$00,$00,$CF,$00
    fcb $F5,$FF,$00,$00,$F5,$FF,$00,$00,$C5,$C5,$00,$00,$C5,$C5,$00,$00
    fcb $C5,$CF,$00,$00,$C5,$CF,$00,$00,$C5,$CF,$00,$00,$C5,$CF,$00,$00
    fcb $00,$CF,$00,$00,$00,$CF,$00,$00,$00,$FF,$FA,$00,$00,$FF,$FA,$00
    fcb $00,$CA,$CA,$00,$00,$CA,$CA,$00,$00,$CF,$CA,$00,$00,$CF,$CA,$00
    fcb $00,$CF,$CA,$00,$00,$CF,$CA,$00,$00,$C5,$CA,$00,$00,$C5,$CA,$00
kid_nado_corpos:
    fcb $BA,$00,$8F,$8A,$BF,$BF,$8F,$8A,$BF,$BF,$8F,$8A,$BF,$BF,$8F,$8A
    fcb $BF,$BF,$8A,$00,$BA,$00,$00,$00,$BA,$00,$00,$00,$BA,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$BF,$BF,$8F,$8A
    fcb $BF,$BF,$8F,$8A,$BF,$BF,$8F,$8A,$BF,$BF,$8F,$8A,$BA,$B5,$8A,$00
    fcb $BA,$B5,$8A,$00,$BA,$BF,$8F,$00,$BA,$BF,$8F,$00,$00,$BF,$8F,$00
    fcb $00,$BF,$8F,$00,$00,$BA,$00,$00,$B5,$BF,$8F,$8A,$B5,$BF,$8F,$8A
    fcb $B5,$BF,$8F,$8A,$B5,$BF,$8F,$8A,$B5,$BA,$8A,$00,$B5,$BF,$00,$00
    fcb $BF,$BF,$00,$00,$BF,$BF,$00,$00,$BF,$BF,$00,$00,$BF,$BF,$00,$00
    fcb $BA,$00,$00,$00,$B5,$00,$85,$8F,$B5,$BF,$8F,$8F,$B5,$BF,$8F,$8F
    fcb $B5,$BF,$8F,$8F,$B5,$BF,$8F,$00,$B5,$00,$00,$00,$B5,$00,$00,$00
    fcb $B5,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $B5,$BF,$8F,$8F,$B5,$BF,$8F,$8F,$B5,$BF,$8F,$8F,$B5,$BF,$8F,$8F
    fcb $B5,$00,$8F,$00,$B5,$00,$8F,$00,$B5,$B5,$8F,$8A,$B5,$B5,$8F,$8A
    fcb $00,$B5,$8F,$8A,$00,$B5,$8F,$8A,$00,$B5,$00,$00,$00,$BF,$8F,$8F
    fcb $00,$BF,$8F,$8F,$00,$BF,$8F,$8F,$00,$BF,$8F,$8F,$00,$BF,$85,$00
    fcb $00,$BF,$BA,$00,$B5,$BF,$BA,$00,$B5,$BF,$BA,$00,$B5,$BF,$BA,$00
    fcb $B5,$BF,$BA,$00,$B5,$00,$00,$00,$8F,$8A,$00,$BA,$8F,$8F,$BF,$BA
    fcb $8F,$8F,$BF,$BA,$8F,$8F,$BF,$BA,$00,$8F,$BF,$BA,$00,$00,$00,$BA
    fcb $00,$00,$00,$BA,$00,$00,$00,$BA,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$8F,$8F,$BF,$BA,$8F,$8F,$BF,$BA,$8F,$8F,$BF,$BA
    fcb $8F,$8F,$BF,$BA,$00,$8F,$00,$BA,$00,$8F,$00,$BA,$85,$8F,$BA,$BA
    fcb $85,$8F,$BA,$BA,$85,$8F,$BA,$00,$85,$8F,$BA,$00,$00,$00,$BA,$00
    fcb $8F,$8F,$BF,$00,$8F,$8F,$BF,$00,$8F,$8F,$BF,$00,$8F,$8F,$BF,$00
    fcb $00,$8A,$BF,$00,$00,$B5,$BF,$00,$00,$B5,$BF,$BA,$00,$B5,$BF,$BA
    fcb $00,$B5,$BF,$BA,$00,$B5,$BF,$BA,$00,$00,$00,$BA,$85,$8F,$00,$B5
    fcb $85,$8F,$BF,$BF,$85,$8F,$BF,$BF,$85,$8F,$BF,$BF,$00,$85,$BF,$BF
    fcb $00,$00,$00,$B5,$00,$00,$00,$B5,$00,$00,$00,$B5,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$85,$8F,$BF,$BF,$85,$8F,$BF,$BF
    fcb $85,$8F,$BF,$BF,$85,$8F,$BF,$BF,$00,$85,$BA,$B5,$00,$85,$BA,$B5
    fcb $00,$8F,$BF,$B5,$00,$8F,$BF,$B5,$00,$8F,$BF,$00,$00,$8F,$BF,$00
    fcb $00,$00,$B5,$00,$85,$8F,$BF,$BA,$85,$8F,$BF,$BA,$85,$8F,$BF,$BA
    fcb $85,$8F,$BF,$BA,$00,$85,$B5,$BA,$00,$00,$BF,$BA,$00,$00,$BF,$BF
    fcb $00,$00,$BF,$BF,$00,$00,$BF,$BF,$00,$00,$BF,$BF,$00,$00,$00,$B5
               end
    endc
