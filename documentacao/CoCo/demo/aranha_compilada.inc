; A aranha avança a cada campo. Os outros sprites e a carapeba
; usam campos diferentes, com uma atualização a cada oito campos.
atualiza_compilados:
              jsr avanca_aranha
              jsr aranha
              lda <ritmo_lento
              inca
              anda #7
              sta <ritmo_lento
              beq avanca_compilados
              cmpa #1
              beq atualiza_outros
              cmpa #2
              beq peixe_parcial
              cmpa #3
              beq peixe_parcial
              rts
avanca_compilados:
              jsr avanca
atualiza_outros:
              jmp animar_sprites

; O outro quadro que já está no buffer deixa nove colunas ocupadas
; pelo peixe. A fase seguinte atualiza essas colunas mais uma.
peixe_parcial:
              ldx <buffer
              leax 120*32,x
              ldy #peixe_linhas
              sty <fonte_peixe
              clra
              ldb <fase_peixe
              lslb
              ldu #peixe_copias
              ldu d,u
              stu <copia_peixe
              lda #72
              sta <repeticoes
linha_peixe_parcial:
              ldy <fonte_peixe
              ldu ,y++
              sty <fonte_peixe
              leau 23,u
              jsr [copia_peixe]
              leax 32,x
              dec <repeticoes
              bne linha_peixe_parcial
              rts
