; Entrada de jogo para o teclado do CoCo 1/2.
; Chame uma vez por quadro com X apontando para um byte de estado
; (zerado no início) e B com a coluna a restaurar, normalmente $7F.
; Retorna A = teclas mantidas, B = teclas recém pressionadas.
; Usa a PIA do teclado inicializada pelo Color BASIC.

TECLA_ESPACO   equ 1
TECLA_ESQUERDA equ 2
TECLA_DIREITA  equ 4
TECLA_BAIXO    equ 8
TECLADO_LINHAS equ $FF00
TECLADO_COLUNAS equ $FF02

ler_controles:
              pshs cc,b
              orcc #$50
              clra
              ldb #$7F
              stb TECLADO_COLUNAS
              ldb TECLADO_LINHAS
              bitb #$08
              bne ler_esquerda
              ora #TECLA_ESPACO
ler_esquerda:
              ldb #$DF
              stb TECLADO_COLUNAS
              ldb TECLADO_LINHAS
              bitb #$08
              bne ler_direita
              ora #TECLA_ESQUERDA
ler_direita:
              ldb #$BF
              stb TECLADO_COLUNAS
              ldb TECLADO_LINHAS
              bitb #$08
              bne ler_baixo
              ora #TECLA_DIREITA
ler_baixo:
              ldb #$EF
              stb TECLADO_COLUNAS
              ldb TECLADO_LINHAS
              bitb #$08
              bne guardar_controles
              ora #TECLA_BAIXO
guardar_controles:
              puls b
              stb TECLADO_COLUNAS
              puls cc
              tfr a,b
              eorb ,x
              sta ,x
              andb ,x
              rts
