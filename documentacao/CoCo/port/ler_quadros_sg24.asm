; Leitor do pacote produzido por gerar_port.py --quadros-independentes.
; X = início do pacote, Y = fim exclusivo, D = índice (começa em zero).
; U = página de vídeo de 6144 bytes, separada do pacote e da pilha.
; C limpo indica sucesso. C ligado indica erro, com a página possivelmente
; parcial. Troque a página no VSYNC somente em caso de sucesso.
; Altera D, X, Y, U e CC. O estado de trabalho é privado, não reentrante.
; A janela da referência é a própria parte já escrita da página.

ler_quadro_sg24:
              std sg24_indice
              stx sg24_base
              tfr y,d
              subd sg24_base
              lbcs sg24_erro
              cmpd #14
              lbcs sg24_erro
              std sg24_tamanho
              ldd ,x
              cmpd #$5347
              lbne sg24_erro
              ldd 2,x
              cmpd #$3234
              lbne sg24_erro
              ldd 4,x
              cmpd sg24_indice
              lbls sg24_erro
              cmpd #$3FFC
              lbhi sg24_erro
              lslb
              rola
              lslb
              rola
              addd #10
              cmpd sg24_tamanho
              lbhi sg24_erro
              std sg24_inicio_dados

              ldd sg24_indice
              lslb
              rola
              lslb
              rola
              addd #6
              leax d,x
              ldd ,x
              lbne sg24_erro
              ldd 4,x
              lbne sg24_erro
              ldd 2,x
              cmpd sg24_inicio_dados
              lbcs sg24_erro
              cmpd 6,x
              lbcc sg24_erro
              addd sg24_base
              std sg24_origem
              ldd 6,x
              cmpd sg24_tamanho
              lbhi sg24_erro
              addd sg24_base
              std sg24_limite
              ldx sg24_origem
              stu sg24_pagina
              tfr u,d
              addd #6144
              bcs sg24_erro
              std sg24_fim_pagina

sg24_grupo:
              cmpx sg24_limite
              bcc sg24_erro
              lda ,x+
              sta sg24_controle
              lda #8
              sta sg24_bits
sg24_token:
              cmpx sg24_limite
              bcc sg24_erro
              lda ,x+
              lsr sg24_controle
              bcs sg24_referencia
              sta ,u+
              bra sg24_avancar

sg24_referencia:
              cmpx sg24_limite
              bcc sg24_erro
              ldb ,x+
              pshs a
              lsra
              lsra
              lsra
              adda #3
              sta sg24_repeticoes
              puls a
              ora #$F8
              leay d,u
              cmpy sg24_pagina
              bcs sg24_erro
              pshs u
              cmpy ,s++
              bcc sg24_erro
sg24_copiar:
              lda ,y+
              sta ,u+
              dec sg24_repeticoes
              beq sg24_avancar
              cmpu sg24_fim_pagina
              bcs sg24_copiar
              bra sg24_erro

sg24_avancar:
              cmpu sg24_fim_pagina
              beq sg24_terminar
              dec sg24_bits
              bne sg24_token
              bra sg24_grupo
sg24_terminar:
              cmpx sg24_limite
              bne sg24_erro
              andcc #$FE
              rts
sg24_erro:
              orcc #1
              rts

sg24_indice:
              fdb 0
sg24_base:
              fdb 0
sg24_tamanho:
              fdb 0
sg24_inicio_dados:
              fdb 0
sg24_origem:
              fdb 0
sg24_limite:
              fdb 0
sg24_pagina:
              fdb 0
sg24_fim_pagina:
              fdb 0
sg24_controle:
              fcb 0
sg24_bits:
              fcb 0
sg24_repeticoes:
              fcb 0
