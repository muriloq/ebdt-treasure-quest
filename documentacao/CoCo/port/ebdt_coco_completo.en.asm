; Treasure Quest for the Tandy Color Computer 1/2 with 64 KiB
; English edition with Wobblemode cover art and triangle-wave/PCM audio.
; SPDX-FileCopyrightText: Murilo Saraiva de Queiroz
; SPDX-License-Identifier: GPL-3.0-only
; Original game by Tadeu Curinga da Silva. CoCo port by Murilo Saraiva de Queiroz.
; Music by Pedro Pimenta. Cover adapted from artwork by Bitnamic / Teknamic.
; The opening cover uses Wobblemode: display technique by Simon Jonassen,
; image converter by John Christopher.
; Game and port code under the GNU General Public License, version 3.
; See LICENCA.md for music, artwork, and other contributors' credits and terms.
;
; SOURCE MAP
;   Loading   MODULE_AUDIO_LOADER, MODULE_GAME_LOADER, MODULE_DISK_LOADER
;   Cover     MODULE_COVER, MODULE_BITMAP
;   Intro     MODULE_INTRO_CONTROLLER, MODULE_INTRO_DATA, MODULE_INTRO_BANDS
;   Game      MODULE_GAME
;   Services  MODULE_AUDIO (sound, menus, replay, scenery, and enemies)
;
; GRAPHICS INDEX
;   Kid and treasures  kid_poses, kid_half_cell_poses, kid_death_poses, demo_kid_treasures
;   Creatures          enemy_frames → enemy_pose_N → enemy_scanlines
;   Lake creatures     lake_crocodile_closed, lake_crocodile_open, spider_pose_closed,
;                    spider_pose_open, compiled_animal_scanlines
;   Fish and swimming  enemy_mojarra_on_cyan, kid_swim_heads, kid_swim_bodies
;   Intro              intro_compile_sprite generates routines in the RAM cache
;
; AUDIO INDEX
;   Music           High-RAM IRQ, tracker and PCM routines in MODULE_AUDIO.
;   Score          voice_table, voice_data_0 through voice_data_3
;   Effects        efeitos.asm, effect_table, effect_irq_scanline
;   Writable code  see SELF-MODIFYING operands and the gameplay IRQ
;
; EXECUTION FLOW
;   The first cassette EXEC unpacks audio and cover art. The second prepares the game.
;   The disk loads the same modules from DECB blocks.
;   The controller at $7C00 shows the cover with music, pauses audio for the
;   animated intro, then starts the game. The instructions menu restarts the score.
;
; INTERFACES AND MEMORY
;   $2200–$2206  Cover vectors. Disk loading enters at $2206 with the bitmap already in VRAM.
;   $4000–$4012  Game vectors. $4000 is the instructions entry point.
;   $7C00–$7C2A  Intro vectors after loading. The DECB loader uses the
;                same area before the intro, with entry points at $7C00/$7C02.
;   $8000–$8093  Audio and service vectors in high RAM.
;   $0300–$03FF  Shared direct page. The active phase determines how the
;                menu and the intro interpret the bytes they reuse.
;   SG24         Pages A/B at $0400/$2400, 32 bytes per scanline and 192 scanlines.
;                Each byte controls two 4 × 1 pixel halves in the same color.
;
; The fixed entry points above are three-byte JMPs except for the two BRA
; instructions in the DECB loader. Preserve the position and order of the vectors.
; See the contracts alongside the routines for registers, flags, and state.
; Code that patches its immediate operands or generates routines at runtime
; requires writable RAM. The audio and video routines have their own timing.
;
; ASSEMBLY
; Build one MODULE_* at a time. The modules share RAM at different stages.
; Example with LWASM:
;   lwasm --6809 --format=raw --define=MODULE_GAME=1 --output=kid.bin treasure_quest.asm
; The English build uses the bitmap, text and animation from CoCo/english.
; Regenerate from the repository root with:
;   python3 -m CoCo.port.gerar_fonte_unico --english

; ========================================================================
; MODULE_AUDIO_LOADER
; Unpacks audio and cover art on the first cassette EXEC.
    ifdef MODULE_AUDIO_LOADER
; First EXEC: Audio/DEFLATE cover. Second EXEC: LZSS game.
               org $2D00          ; the temporary cover area ends at $2CFF
KID_LOAD_DESTINATION equ $8000
               pshs cc,a,b,x,y,u
               orcc #$50
               sta $FFDF
               ldx #kid_audio_packed
               ldu #KID_LOAD_DESTINATION
               ldd ,x++
               addd #KID_LOAD_DESTINATION
               tfr d,y
               bsr kid_inflate
               ; Also preserve the BASIC launcher when it starts at $1E01.
               ; The DEFLATE tables end in $2A80; the copy is later.
               pshs x
               ldx #$1E00
               ldu #$2B00
               bsr kid_copy_512
               puls x
               leax 2,x          ; jump the compacted cover size
               ldu #$0800
               ldy #$2000
               bsr kid_inflate
               pshs x
               ldx #$1E00
               ldu #$2000
               bsr kid_copy_512 ; save the last track without occupying BASIC
               ldx #$2B00
               ldu #$1E00
               bsr kid_copy_512
               puls x
               ldu #$2200
               bsr kid_copy_cover
               sta $FFDE
               puls cc,a,b,x,y,u,pc

kid_copy_512:
               ldy #256
kid_copy_512_word:
               ldd ,x++
               std ,u++
               leay -1,y
               bne kid_copy_512_word
               rts

kid_copy_cover:
               ldy ,x++
kid_copy_cover_byte:
               lda ,x+
               sta ,u+
               leay -1,y
               bne kid_copy_cover_byte
               rts

; --- kid_inflate.inc ---
; Crude DEFLATE, RFC 1951: blocks stored, fixed and dynamic.
; X = origin, U = destination, Y = exclusive end of destination.
; Returns X after the last byte of the flow and U at the end of destination.
; Executed only during the first load, with masked IRQ/FIRQ.
; History in destination itself; temporary tables $2400-$2A7F.
; It does not modify the music module after expanding to $8000.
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
              ; Invalid block: do not proceed with corrupted audio/code.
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

; Read a bit in C, preserving the registers.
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

; B bits (0..13) returns D; preserves X/Y/U.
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

; Canon Huffman: X = length counts, Y = symbols.
; Returns D = symbol, preserves X/Y/U.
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

; Mounts counts and symbols ordered from lengths.
; X = lengths, Y = counts, inf_symbols / inf_total defined.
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
kid_audio_packed:
    endc

; ========================================================================
; MODULE_GAME_LOADER
; Unpacks the game engine at $4000.
    ifdef MODULE_GAME_LOADER
; First EXEC: Audio/DEFLATE cover. Second EXEC: LZSS game.
               org $0400
KID_LOAD_DESTINATION equ $4000
               lds #$0400
               orcc #$50
               sta $FFDF
               ldx #kid_audio_packed
               ldu #KID_LOAD_DESTINATION
               ldd ,x++
               addd #KID_LOAD_DESTINATION
               tfr d,y
               bsr kid_decompress
               jmp KID_LOAD_DESTINATION

; --- kid_descompactar.inc ---
; X = flow, U = destination, Y = exclusive end. Returns X after flow.
kid_decompress:
               sty kid_lz_end
kid_lz_group:
               lda ,x+
               sta kid_lz_control
               lda #8
               sta kid_lz_bits
kid_lz_token:
               lsr kid_lz_control
               bcs kid_lz_reference
               lda ,x+
               sta ,u+
               bra kid_lz_advance
kid_lz_reference:
               ldd ,x++
               pshs a
               lsra
               lsra
               lsra
               adda #3
               sta kid_lz_repeats
               puls a
               ora #$F8
               leay d,u
kid_lz_copy:
               lda ,y+
               sta ,u+
               dec kid_lz_repeats
               bne kid_lz_copy
kid_lz_advance:
               cmpu kid_lz_end
               beq kid_lz_ready
               dec kid_lz_bits
               bne kid_lz_token
               bra kid_lz_group
kid_lz_ready:
               rts

kid_lz_end:
               fdb 0
kid_lz_control:
               fcb 0
kid_lz_bits:
               fcb 0
kid_lz_repeats:
               fcb 0
kid_audio_packed:
    endc

; ========================================================================
; MODULE_DISK_LOADER
; Installs the blocks loaded by Disk BASIC.
    ifdef MODULE_DISK_LOADER
; DECB file entry points. Loaded by Disk BASIC at $7C00.
               org $7c00
               bra copy_audio
               bra start_game
RAM_TEST      equ $2FFF

copy_audio:
               pshs cc,a,b,x,y,u
               orcc #$50
               sta $ffdf
               ; Test the high RAM without leaving changes, including if it
               ; mirror $0000 on a machine with less than 64 KiB.
               clr RAM_TEST
               lda $8000
               ldb $0000
               pshs a,b
               com $8000
               cmpa $8000
               beq without_ram_high
               cmpb $0000
               bne without_ram_high
               inc RAM_TEST
without_ram_high:
               puls a,b
               sta $8000
               stb $0000
               tst RAM_TEST
               beq return_basic
               ldx #$3000
               ldu ,x++
               ldy ,x++
               bsr copy
return_basic:
               sta $ffde
               puls cc,a,b,x,y,u,pc

start_game:
               orcc #$50
               clr $ff40         ; Stop the RS-DOS engine before leaving BASIC.
               lds #$0400
               sta $ffdf
               ; PCLEAR 4 lets you load the cover in $0E00-$25FF.
               ; outside BASIC, the descending copy can go straight to VRAM.
               ldx #$0e00
               ldu #$05e0
               ldy #$1800
               bsr copy
               ldx $27f8         ; Cover assists, stored after audio.
               ldy $27fa
               ldu #$2200
               bsr copy
               ldd #$2206         ; Cover entry that's already on VRAM.
               std $2201
               ldu $27fc
               pshs u
               ldy $27fe
               ldx #$2800
               bsr copy        ; Down, preserving the overlapping origin.
               puls x
               jmp ,x

copy:
               lda ,x+
               sta ,u+
               leay -1,y
               bne copy
               rts
    endc

; ========================================================================
; MODULE_COVER
; Displays the Wobblemode cover and plays the soundtrack.
    ifdef MODULE_COVER
; Transient module, copied by the first tape charger.
SOUND_START    equ $8000
SOUND_CONTINUE equ $8003
SOUND_KEYBOARD   equ $800F
SOUND_FIELD_COVER equ $8009         ; advance without restarting the score
INTRO_BUTTON   equ $7C2A
RST_FLAG      equ $0071
RST_BASIC    equ $0072
RST_RAM       equ $FFFE
sound_playing   equ $0317
sound_cycles    equ $0318
sound_hs_cover   equ $0340          ; 6 for NTSC, 5 for PAL
sound_samples  equ $0341
COVER_PIXELS   equ $05E0

              org $2200
              setdp $03
              jmp kid_cover
              jmp kid_cover_black
              jmp kid_cover_configure  ; $2206: disk loading has already copied the bitmap to VRAM
kid_cover:
              ; The first charge has already expanded the cover without touching the audio.
              ; The final band is at $2000 to preserve BASIC at $1E01.
              ldx #$0800
              ldu #COVER_PIXELS
kid_cover_copy:
              ldd ,x++
              std ,u++
              cmpx #$1E00
              bne kid_cover_copy
              ldx #$2000
kid_cover_copy_end:
              ldd ,x++
              std ,u++
              cmpx #$2200
              bne kid_cover_copy_end
kid_cover_configure:
              ldx #COVER_PIXELS+$1800
              ldd #$8080             ; guard scanline shown in the shifted field
kid_cover_guard:
              std ,x++
              cmpx #COVER_PIXELS+$1820
              bne kid_cover_guard
              sts cover_stack
              lda RST_FLAG
              sta cover_flag_previous
              ldd RST_BASIC
              std cover_basic_previous
              ldd RST_RAM
              std cover_ram_previous
              ldd #kid_cover_reset
              std RST_BASIC
              std RST_RAM
              lda #$55
              sta RST_FLAG
kid_cover_show:
              jsr kid_cover_field
              jsr show_base
              jsr kid_cover_field
              jsr show_mode
              jsr SOUND_START
              lda #$7F
              sta $FF02
              jsr SOUND_CONTINUE
              ; SOUND_START returns after the rising edge of FS.
              ; Reach the falling edge with the regular IRQ enabled.
              clr cover_phase
              ldb #$34
              stb $FF03
              lda $FF02
              lda #64
              ldb <sound_hs_cover
              cmpb #6
              beq cover_start_ntsc
              adda #8
cover_start_ntsc:
              jsr cover_mark_sample
kid_cover_wait:
              bsr kid_cover_keyboard
              bne kid_cover_wait
kid_cover_release:
              tst <sound_cycles
              bne kid_cover_exit
              bsr kid_cover_keyboard
              beq kid_cover_release
kid_cover_exit:
              lda cover_flag_previous
              sta RST_FLAG
              ldd cover_basic_previous
              std RST_BASIC
              ldd cover_ram_previous
              std RST_RAM
              bra kid_cover_black

kid_cover_keyboard:
              jsr cover_wobble_field
              jsr SOUND_FIELD_COVER
              tst <sound_cycles
              bne kid_cover_button
              jsr INTRO_BUTTON
              bne kid_cover_button
              jsr SOUND_KEYBOARD
              bita #8
              rts
kid_cover_button:
              clra
              rts

; The text page 2000 is between the opening and the cover program.
kid_cover_black:
              ldx #$2000
              ldd #$8080
kid_cover_clear:
              std ,x++
              std ,x++
              std ,x++
              std ,x++
              cmpx #$2200
              bne kid_cover_clear
              lda #$36
              sta $FF03
              lda $FF02
              bsr kid_cover_field
              sta $FFC6
              sta $FFC8
              sta $FFCA
              sta $FFCC
              sta $FFCF
              sta $FFD0
              sta $FFD2
              bsr kid_cover_field
              sta $FFC0
              sta $FFC2
              sta $FFC4
              lda $FF22
              anda #7
              sta $FF22
              rts

kid_cover_field:
              tst $FF03
              bpl kid_cover_field
              lda $FF02
              rts

; BASIC warm start requires a NOP at the entry point stored at $0072.
; The input also serves the CPU vector if the SAM keeps the mapped RAM.
kid_cover_reset:
              nop
              orcc #$50
              lds cover_stack
              lda #3
              tfr a,dp
              sta $FFDA           ; SAM: 64 KiB, bottom seat at zero
              sta $FFDD
              sta $FFD4
              sta $FFDF           ; Enable the high RAM that contains the track
              clr <sound_playing
              ; Restore the direction registers of the two PIAs.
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
              sta $FF23           ; silence the DAC while the video is redone
              jsr kid_cover_black

              jmp kid_cover_show

; SAM synchronization based on Simon Jonassen's kernel.
; The IRQ synthesizes samples every three HS pulses. Count the final edges
; with the IRQ masked to write V2 on scanlines 70/71 (120/121 in PAL).
cover_wobble_field:
              clrb
              lda <sound_hs_cover
              cmpa #6
              beq cover_lines_ntsc
              ldb #2
cover_lines_ntsc:
              com cover_phase
              bne cover_target
              incb
cover_target:
              lda cover_next
cover_wait_sample:
              cmpa <sound_samples
              bne cover_wait_sample
              orcc #$10
              lda $FF02             ; wait for a new FS edge
              jsr kid_cover_field
              sta $FFC4             ; V2=0, SAM mode 2
              lda <sound_samples
              adda #23
              bitb #2
              beq cover_samples_ntsc
              adda #16
cover_samples_ntsc:
              tst $FF00             ; discard the HS pulse at FS and retain the DAC phase
              andcc #$EF
cover_samples_vblank:
              cmpa <sound_samples
              bne cover_samples_vblank
              orcc #$10
              tstb
              beq cover_hs_final
cover_wait_hs:
              tst $FF01
              bpl cover_wait_hs
              lda $FF00
              decb
              bne cover_wait_hs
cover_hs_final:
              tst $FF01
              bpl cover_hs_final
cover_sam_active:
              sta $FFC5             ; V2=1, SAM mode 6
              lda #62               ; let the IRQ play until just before the next FS
              bsr cover_mark_sample
              andcc #$EF
              rts

cover_mark_sample:
              adda <sound_samples
              sta cover_next
              rts
cover_next:
              fcb 0

cover_phase:
              fcb 0
cover_flag_previous:
              fcb 0
cover_basic_previous:
              fdb 0
cover_ram_previous:
              fdb 0
cover_stack:
              fdb 0

; --- ../../mostra.asm ---

; F0–F6 select the base in 512 bytes units.
show_base:
        sta     $FFC7           ; $0600, base above the stack
        sta     $FFC9           ; $0400, page A
        sta     $FFD0
        sta     $FFCA
        sta     $FFCC
        sta     $FFCE
        sta     $FFD2
        rts

show_mode:
        sta     $FFC0           ; SAM 6, 32 bytes per line
        sta     $FFC3
        sta     $FFC5
        lda     $FF22
        anda    #$07
        ora     #$08            ; VDG alphanumeric/SG4, orange color set
        sta     $FF22
        rts

              end
    endc

; ========================================================================
; MODULE_BITMAP
; Wobblemode buffer, 6,144 bytes.
    ifdef MODULE_BITMAP
    org $0000
wobblemode_bitmap:
; Scanlines 000 through 015.
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B8,$80
    fcb $80,$0F,$B4,$B8,$80,$FC,$F8,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$1F,$80,$80,$80,$B4,$80,$80,$26,$80,$1D,$5F,$0A
    fcb $0C,$0F,$94,$98,$F4,$5F,$98,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$24,$F4,$5A,$80,$24,$60,$80,$94,$B8,$94,$9C,$F4
    fcb $F8,$9C,$60,$60,$94,$9C,$98,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$20,$7B,$60,$94,$60,$F8,$60,$9C,$80,$60,$FA,$60,$60,$94
    fcb $F8,$60,$9C,$9C,$F4,$60,$F8,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$93,$9F,$9E,$60,$9F,$9A,$9F,$60,$80,$9F,$FA,$9F,$9D,$43
    fcb $6A,$9F,$60,$60,$95,$9E,$F8,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$60,$60,$5D,$93,$6E,$79,$60,$7D,$B1,$60,$6A,$60,$2B,$91
    fcb $6A,$5D,$93,$91,$6C,$F2,$F8,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$93,$93,$92,$60,$6E,$92,$93,$80,$D1,$7A,$63,$93,$21,$60
    fcb $80,$92,$5D,$60,$91,$7D,$B2,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$F1,$60,$60,$5C,$93,$91,$74,$5C,$1B,$F1,$7B,$40,$60,$F2,$91
    fcb $F1,$5C,$5C,$93,$46,$93,$B2,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$D1,$93,$93,$92,$5F,$F1,$92,$93,$9A,$95,$70,$92,$93,$5D,$5F
    fcb $D1,$92,$93,$5F,$91,$5F,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$F1,$40,$40,$F3,$93,$9D,$40,$40,$9A,$95,$93,$F2,$40,$93,$93
    fcb $F1,$40,$40,$92,$40,$5F,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$95,$40,$9B,$D4,$40,$9D,$FF,$9F,$9A,$95,$40,$9A,$91,$40,$40
    fcb $95,$9A,$9F,$FA,$95,$FA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$F4,$FC,$40,$F4,$9C,$40,$94,$40,$F8,$40,$9C,$9A,$FC,$9C,$9C
    fcb $40,$40,$40,$98,$40,$80,$F8,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$F4,$94,$98,$D4,$40,$98,$F4,$40,$B4,$9C,$5B,$9A,$DC,$40,$40
    fcb $9C,$98,$9C,$98,$9C,$FC,$F8,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$1F,$F4,$4A,$F4,$9C,$4A,$94,$98,$05,$5F,$5B,$41,$5F,$9C,$9C
    fcb $5F,$42,$47,$5F,$5F,$5F,$F8,$80,$80,$F1,$80,$80,$80,$80,$80,$80
; Scanlines 016 through 031.
    fcb $80,$A4,$94,$9A,$94,$60,$9C,$94,$60,$4A,$9C,$94,$9C,$9C,$4A,$60
    fcb $9C,$67,$64,$98,$9C,$9C,$F8,$80,$80,$F1,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$94,$9A,$F4,$9C,$60,$94,$9C,$98,$60,$F4,$60,$60,$98,$94
    fcb $60,$F4,$F8,$7D,$60,$60,$B8,$80,$80,$F1,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$43,$9A,$95,$7E,$9F,$43,$60,$73,$9E,$95,$6A,$9F,$FA,$F5
    fcb $FE,$F4,$A4,$F8,$9C,$FC,$B8,$80,$80,$F1,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$91,$F2,$95,$92,$60,$91,$93,$7E,$7D,$F1,$20,$7D,$A1,$B1
    fcb $B2,$F4,$A2,$F8,$9C,$20,$B8,$80,$3D,$6D,$F2,$80,$80,$80,$80,$80
    fcb $80,$80,$60,$92,$95,$92,$60,$45,$60,$F2,$B2,$9C,$A3,$20,$A2,$80
    fcb $A1,$F4,$80,$F8,$9C,$20,$B8,$24,$60,$93,$F2,$80,$80,$80,$80,$80
    fcb $80,$80,$91,$F2,$95,$F2,$24,$3A,$B3,$80,$A1,$9C,$B8,$A3,$80,$80
    fcb $A2,$F4,$80,$F8,$F3,$F2,$B8,$60,$93,$60,$F2,$80,$80,$80,$80,$80
    fcb $80,$80,$5F,$F2,$46,$B2,$2E,$80,$80,$A3,$A2,$9C,$B8,$80,$80,$80
    fcb $F1,$45,$BA,$F1,$5F,$5F,$F1,$93,$5F,$93,$F2,$80,$80,$80,$80,$80
    fcb $80,$80,$93,$F2,$F1,$80,$A1,$B1,$B2,$80,$B4,$9C,$B8,$B1,$F2,$F1
    fcb $40,$45,$BA,$91,$93,$93,$F1,$40,$93,$40,$92,$80,$80,$80,$80,$80
    fcb $80,$80,$40,$A8,$F2,$AA,$80,$9D,$40,$80,$B4,$9C,$B8,$9D,$9A,$40
    fcb $9F,$9F,$BA,$40,$40,$40,$FF,$9F,$40,$9F,$FA,$80,$80,$80,$80,$80
    fcb $80,$80,$F8,$80,$A4,$80,$F4,$40,$9C,$F8,$D4,$40,$B8,$40,$F8,$9C
    fcb $40,$40,$BA,$9C,$9C,$9C,$9C,$40,$9C,$40,$98,$80,$80,$80,$80,$80
    fcb $80,$80,$B8,$A8,$80,$80,$94,$9C,$40,$98,$F4,$9C,$B8,$9C,$98,$40
    fcb $9C,$9C,$FC,$40,$40,$4A,$40,$9C,$40,$9C,$F8,$80,$80,$80,$80,$80
    fcb $80,$80,$A4,$80,$80,$80,$5F,$5F,$9C,$98,$94,$5F,$B8,$5F,$47,$9C
    fcb $5F,$5D,$94,$9C,$FC,$4A,$94,$5F,$9C,$5F,$F8,$80,$80,$80,$80,$80
    fcb $80,$80,$A8,$80,$80,$F4,$9C,$9C,$60,$4A,$94,$9C,$B8,$9C,$5D,$60
    fcb $98,$BC,$5B,$60,$F8,$05,$4C,$9C,$60,$F8,$BC,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$94,$60,$6D,$9C,$9C,$45,$60,$BC,$60,$74,$9C
    fcb $FC,$BC,$94,$9C,$BC,$FC,$94,$60,$9C,$BF,$B8,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$60,$9F,$6D,$60,$60,$95,$4A,$F1,$9F,$70,$60
    fcb $FB,$5D,$43,$60,$FA,$B7,$F5,$FD,$60,$BF,$BE,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$80,$93,$60,$F3,$93,$93,$60,$92,$D1,$60,$72,$93
    fcb $60,$5D,$91,$93,$60,$80,$39,$52,$93,$BF,$20,$80,$80,$80,$80,$80
; Scanlines 032 through 047.
    fcb $80,$80,$80,$80,$80,$60,$60,$B3,$60,$60,$93,$5D,$F1,$93,$6A,$60
    fcb $93,$92,$F1,$60,$93,$F2,$B1,$91,$60,$B2,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$F1,$93,$92,$B3,$93,$93,$60,$92,$1C,$60,$7A,$93
    fcb $60,$60,$F1,$93,$60,$92,$B1,$7B,$93,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$F1,$5F,$F3,$B2,$5F,$5F,$93,$5F,$F1,$93,$5B,$5F
    fcb $60,$92,$B1,$5F,$93,$5C,$B1,$95,$5F,$B2,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$91,$93,$F2,$80,$91,$93,$40,$92,$91,$40,$91,$93
    fcb $93,$F3,$B1,$5F,$40,$93,$80,$95,$93,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$F5,$40,$FB,$80,$40,$40,$9F,$40,$F5,$9F,$40,$40
    fcb $40,$FA,$80,$FD,$9F,$40,$B2,$95,$5F,$B2,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$94,$9C,$BC,$80,$9C,$40,$40,$98,$94,$40,$94,$9C
    fcb $FC,$BC,$B4,$BC,$40,$9C,$FA,$95,$5F,$B8,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$94,$40,$B8,$40,$40,$40,$9C,$FC,$94,$9C,$40,$5F
    fcb $BC,$FC,$94,$F8,$94,$40,$FA,$40,$5F,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$5F,$9C,$B8,$9C,$9C,$98,$5F,$98,$5F,$60,$94,$5F
    fcb $FC,$5F,$4C,$60,$60,$9C,$FA,$94,$5F,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$94,$60,$F4,$60,$60,$74,$9C,$4A,$9C,$60,$60,$9C
    fcb $60,$9C,$94,$60,$60,$60,$FA,$60,$4A,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$60,$9C,$B8,$9C,$9C,$42,$60,$9C,$60,$5A,$60,$60
    fcb $60,$60,$60,$9C,$9C,$9C,$FA,$9C,$60,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$95,$60,$B6,$60,$60,$6A,$9F,$60,$9F,$4A,$9F,$9F
    fcb $9F,$4A,$97,$60,$60,$60,$FA,$60,$9A,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$60,$93,$6D,$93,$93,$F3,$60,$93,$60,$F3,$60,$60
    fcb $60,$F2,$60,$93,$93,$60,$FA,$93,$60,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$91,$60,$7D,$60,$60,$B3,$93,$60,$93,$F3,$01,$3D
    fcb $F3,$F2,$91,$60,$60,$69,$B2,$60,$92,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$60,$93,$93,$93,$93,$B3,$60,$93,$60,$B3,$3A,$80
    fcb $20,$39,$60,$93,$93,$5D,$B2,$93,$60,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$91,$5F,$5F,$5F,$5F,$F2,$60,$5F,$92,$B3,$D1,$45
    fcb $D3,$D2,$F3,$5F,$5F,$F3,$B2,$5F,$F3,$80,$80,$80,$80,$80,$80,$80
    fcb $80,$80,$80,$80,$91,$93,$93,$93,$93,$92,$FF,$93,$F3,$F2,$C1,$C3
    fcb $40,$F2,$F3,$FF,$FF,$F3,$B1,$FF,$B3,$80,$80,$80,$80,$80,$80,$80
; Scanlines 048 through 063.
    fcb $80,$80,$80,$80,$F5,$40,$40,$40,$40,$FA,$FF,$40,$FA,$BA,$CA,$BC
    fcb $D3,$B1,$F5,$FF,$FF,$BF,$80,$FF,$FF,$80,$80,$80,$80,$EC,$F8,$80
    fcb $80,$80,$80,$80,$F5,$9C,$9C,$40,$9C,$FA,$FF,$BC,$BC,$BC,$BC,$00
    fcb $BC,$F4,$B4,$FF,$FF,$F8,$80,$FF,$F8,$80,$80,$80,$80,$40,$A8,$80
    fcb $80,$80,$80,$80,$F5,$40,$40,$FC,$5F,$BC,$F4,$FC,$F8,$D4,$BC,$BC
    fcb $D4,$B4,$D2,$FF,$FF,$00,$80,$FF,$00,$80,$80,$80,$B4,$EC,$F8,$80
    fcb $80,$80,$80,$80,$B4,$FC,$FF,$FC,$5F,$BC,$F4,$FC,$BC,$B4,$BC,$20
    fcb $FC,$C8,$D2,$B4,$B8,$A8,$80,$B8,$80,$80,$80,$80,$A4,$5B,$E8,$80
    fcb $80,$80,$80,$80,$B4,$FC,$FF,$FC,$4A,$F8,$80,$BC,$B8,$B4,$BC,$20
    fcb $80,$1E,$D2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$EC,$F8,$80
    fcb $80,$80,$80,$80,$80,$FC,$FF,$BC,$FF,$B8,$80,$80,$B4,$B4,$20,$A4
    fcb $B4,$C4,$D2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$E4,$40,$EC,$80
    fcb $80,$80,$80,$80,$80,$BD,$FF,$F8,$FF,$B8,$80,$AC,$A8,$BD,$BA,$F5
    fcb $C2,$6A,$D2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$04,$EF,$67,$80
    fcb $80,$80,$80,$80,$80,$BD,$B3,$80,$B3,$80,$80,$80,$B1,$BF,$B1,$B3
    fcb $79,$B1,$C2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$E3,$7E,$E2,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$B3,$80,$80,$80,$B1,$BF,$B3,$B3
    fcb $C1,$B3,$24,$80,$80,$80,$80,$80,$80,$80,$80,$80,$02,$E2,$1D,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$3A,$80,$80,$80,$B3,$BF,$B3,$B3
    fcb $91,$D2,$C1,$20,$80,$80,$80,$80,$80,$80,$80,$80,$54,$B3,$B3,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B3,$BF,$B3,$B3
    fcb $B3,$C2,$F3,$C3,$80,$80,$80,$80,$80,$80,$80,$80,$E1,$F1,$40,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B2,$BF,$B8,$B3
    fcb $B3,$F3,$00,$F3,$80,$80,$80,$80,$80,$80,$80,$80,$F3,$F3,$B3,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B5,$BF,$B8,$B5
    fcb $B5,$D1,$BF,$BC,$80,$80,$80,$80,$80,$80,$80,$80,$EF,$BB,$F5,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B5,$B4,$B8,$B5
    fcb $BC,$BC,$BF,$BC,$80,$80,$80,$80,$80,$80,$80,$80,$F8,$F8,$B8,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$00,$BC,$BC,$B8
    fcb $00,$BC,$BF,$BC,$80,$80,$80,$80,$80,$80,$80,$80,$BC,$F8,$FC,$80
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$BC,$BC,$BC,$F8
    fcb $B8,$BC,$BF,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$1B,$F8,$80
; Scanlines 064 through 079.
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B4,$BC,$BC,$F8
    fcb $B8,$BC,$BF,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$FC,$D8,$B8,$80
    fcb $3D,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$BC,$BC,$F4,$60
    fcb $20,$B4,$BF,$80,$80,$80,$80,$80,$80,$80,$80,$A8,$03,$BC,$B8,$80
    fcb $CB,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B6,$B8,$33,$FD
    fcb $20,$80,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$FA,$A8,$B5,$B8,$80
    fcb $2A,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$20,$B1,$3A,$FD
    fcb $B1,$80,$B8,$80,$80,$80,$80,$80,$80,$80,$B1,$B2,$B1,$1D,$B2,$80
    fcb $C3,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B3,$B2,$2E,$FD
    fcb $B3,$B1,$B1,$7D,$80,$80,$80,$80,$80,$80,$1D,$09,$1D,$F1,$03,$80
    fcb $D3,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B3,$B2,$2E,$B3
    fcb $F2,$B1,$B3,$D3,$80,$80,$80,$80,$80,$80,$80,$B3,$F1,$B3,$60,$A2
    fcb $42,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B1,$B1,$1F,$F3,$B2
    fcb $F2,$BA,$B3,$05,$80,$80,$80,$80,$80,$80,$F1,$14,$F1,$F2,$F1,$FA
    fcb $83,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D1,$B3,$B3,$40,$C8
    fcb $F2,$BA,$B3,$B3,$80,$80,$80,$80,$80,$80,$B1,$B2,$B1,$B3,$B1,$FA
    fcb $EF,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B5,$B9,$BE,$FA,$C8
    fcb $FF,$BA,$00,$B8,$80,$80,$80,$80,$80,$80,$B4,$BB,$F1,$F7,$BA,$FA
    fcb $8C,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$00,$40,$C8
    fcb $FF,$B4,$00,$80,$80,$80,$80,$80,$80,$80,$80,$FC,$FC,$F7,$80,$FA
    fcb $EC,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D4,$B4,$F8,$C8
    fcb $6F,$B4,$00,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$F8,$BC,$80,$B8
    fcb $D8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$C4,$A8,$41,$D8
    fcb $6F,$80,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$F4,$F8,$80,$80,$D8
    fcb $25,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$27,$4F,$49,$65
    fcb $6F,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B4,$F8,$80,$B4,$FA
    fcb $AC,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$28,$D8,$67,$DC
    fcb $6F,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$B8,$D4,$0A,$FA
    fcb $D7,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$04,$6A,$CF,$6A
    fcb $4A,$DA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D1,$DF,$FE,$FA
    fcb $B3,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$2A,$0F,$7B,$6A
    fcb $F2,$6A,$20,$80,$80,$80,$80,$80,$80,$80,$80,$80,$E1,$B2,$80,$21
; Scanlines 080 through 095.
    fcb $A1,$80,$80,$A1,$80,$80,$80,$80,$80,$80,$80,$80,$3A,$05,$C3,$D2
    fcb $74,$D2,$B2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$29,$20,$24,$21
    fcb $B1,$80,$80,$D1,$80,$80,$80,$80,$80,$80,$D1,$80,$09,$F3,$60,$64
    fcb $FA,$F2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D1,$C3,$80
    fcb $A3,$80,$80,$D1,$B2,$80,$80,$80,$80,$80,$80,$80,$F5,$74,$60,$42
    fcb $FA,$D2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D1,$42,$C3,$E2
    fcb $92,$80,$80,$DF,$D2,$80,$80,$80,$80,$80,$80,$80,$F5,$74,$60,$F3
    fcb $FA,$F2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$C2,$82
    fcb $EE,$80,$80,$DF,$EA,$80,$80,$80,$80,$DC,$80,$D1,$F5,$74,$60,$40
    fcb $FA,$DA,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$CB,$EE
    fcb $DC,$80,$A4,$DF,$88,$80,$80,$80,$80,$EC,$C8,$D1,$F5,$74,$FC,$F4
    fcb $40,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$CC,$DC
    fcb $B4,$B8,$D4,$D4,$E8,$80,$80,$80,$80,$8C,$CC,$D8,$80,$FC,$40,$40
    fcb $DC,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$C8,$FC
    fcb $CC,$D8,$D4,$D4,$8C,$80,$80,$80,$B4,$5B,$BC,$FC,$80,$F4,$F8,$DC
    fcb $60,$B8,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$CF,$CC,$DC
    fcb $CC,$E8,$AC,$AC,$EC,$80,$80,$80,$D4,$DC,$DC,$DC,$1F,$F4,$4A,$5D
    fcb $60,$F8,$80,$D4,$80,$80,$80,$80,$80,$80,$80,$80,$CF,$C8,$C8,$BC
    fcb $1A,$88,$DC,$D4,$8C,$80,$80,$80,$0A,$67,$67,$69,$67,$F4,$F8,$C4
    fcb $F4,$20,$80,$24,$A8,$80,$80,$80,$80,$80,$80,$80,$CF,$CC,$CC,$DC
    fcb $D7,$CA,$DA,$AF,$EF,$B2,$80,$80,$0A,$D5,$95,$9B,$DE,$01,$5D,$C4
    fcb $67,$FA,$80,$FA,$D8,$80,$80,$80,$80,$80,$80,$80,$CF,$CB,$CA,$FF
    fcb $3B,$D3,$DA,$D1,$83,$D2,$80,$80,$D1,$7B,$58,$60,$B3,$B3,$5D,$B2
    fcb $6C,$B2,$80,$FA,$D8,$80,$80,$80,$80,$80,$80,$80,$CF,$C2,$C3,$D3
    fcb $D3,$D3,$A3,$A3,$E3,$E2,$80,$80,$13,$D1,$D3,$93,$D2,$B3,$5D,$F2
    fcb $F1,$B2,$80,$3A,$D2,$80,$80,$80,$80,$80,$80,$80,$CF,$C3,$42,$F3
    fcb $20,$09,$80,$80,$83,$82,$80,$80,$0B,$25,$B3,$60,$B3,$28,$60,$F2
    fcb $46,$B2,$80,$2E,$E2,$80,$80,$80,$80,$80,$80,$80,$CF,$C2,$D3,$D3
    fcb $CA,$D3,$A3,$A3,$C1,$E2,$80,$80,$C2,$D3,$D3,$30,$D2,$B3,$F3,$F3
    fcb $F1,$80,$F5,$3B,$DC,$80,$80,$80,$80,$80,$80,$80,$C1,$D3,$1D,$F3
    fcb $CA,$D3,$80,$D1,$DF,$DA,$80,$B1,$92,$B3,$E3,$A3,$B3,$B3,$40,$B3
    fcb $40,$80,$F5,$FF,$DC,$80,$80,$80,$80,$80,$80,$80,$D2,$B3,$D3,$D3
; Scanlines 096 through 111.
    fcb $CA,$C5,$80,$AF,$DF,$DA,$80,$DD,$FA,$DB,$9A,$FF,$DA,$F5,$F5,$F9
    fcb $FF,$80,$F5,$FF,$DC,$80,$80,$80,$80,$80,$80,$80,$D5,$CC,$CA,$B7
    fcb $DC,$DC,$80,$D4,$DF,$AC,$80,$EC,$FA,$F8,$EC,$DC,$BC,$F5,$F5,$FC
    fcb $40,$80,$F5,$FF,$EC,$80,$80,$80,$80,$80,$80,$80,$D5,$9C,$CC,$A8
    fcb $D4,$C4,$80,$D4,$AC,$DC,$80,$DC,$FA,$D8,$94,$EC,$D8,$BC,$BC,$5F
    fcb $F8,$80,$F5,$F8,$D8,$80,$80,$80,$80,$80,$80,$80,$84,$8C,$98,$F8
    fcb $A4,$DC,$AC,$D4,$DF,$AC,$80,$42,$FA,$BC,$E4,$8C,$BC,$BC,$B8,$5F
    fcb $F8,$80,$80,$F4,$80,$80,$80,$80,$80,$80,$80,$80,$DC,$DC,$DC,$DC
    fcb $DA,$67,$D8,$D4,$DF,$D4,$80,$5B,$4A,$DC,$B1,$EC,$20,$0A,$F8,$B2
    fcb $80,$80,$80,$F4,$80,$80,$80,$80,$80,$80,$80,$80,$D8,$DC,$80,$BC
    fcb $DA,$DC,$E8,$D4,$DF,$AC,$D4,$A8,$FC,$BC,$B1,$DC,$B5,$BF,$27,$B2
    fcb $80,$80,$A4,$F4,$80,$80,$80,$80,$80,$80,$80,$B4,$D8,$84,$D8,$D1
    fcb $DA,$CA,$8A,$AF,$DF,$D4,$C1,$6A,$4A,$80,$B1,$27,$B5,$BF,$F5,$B2
    fcb $80,$80,$80,$1A,$0A,$80,$80,$80,$80,$80,$80,$D5,$C5,$D6,$DF,$D1
    fcb $A1,$D3,$E2,$D1,$DF,$A3,$D3,$A2,$F2,$80,$B3,$80,$B5,$09,$F3,$F3
    fcb $80,$80,$A1,$F1,$F2,$80,$80,$80,$80,$80,$80,$3E,$D3,$E2,$D1,$D2
    fcb $80,$3A,$82,$A3,$DF,$80,$E2,$20,$F2,$B1,$21,$80,$B3,$B3,$B3,$F3
    fcb $2E,$80,$80,$F1,$1D,$80,$80,$80,$80,$D1,$92,$D1,$A2,$D2,$80,$D3
    fcb $80,$D3,$E2,$D1,$C2,$A3,$D2,$A2,$80,$B1,$B3,$B3,$B1,$34,$F2,$B3
    fcb $1B,$80,$80,$80,$A1,$80,$80,$80,$A1,$6E,$C2,$D1,$D2,$80,$20,$A1
    fcb $80,$C1,$DA,$A3,$83,$D2,$80,$A2,$80,$1C,$F2,$D3,$B3,$B5,$B3,$00
    fcb $D3,$80,$80,$80,$34,$80,$80,$80,$5B,$D3,$00,$D1,$A2,$45,$D3,$D1
    fcb $80,$DF,$DA,$D1,$E3,$A2,$80,$A2,$80,$F1,$B3,$B3,$F1,$B5,$F3,$FE
    fcb $C1,$80,$D1,$80,$A1,$80,$80,$A1,$D2,$E1,$D2,$D1,$A1,$CF,$E3,$A3
    fcb $80,$DF,$DA,$AF,$8F,$DA,$80,$D4,$AA,$B5,$BE,$DF,$D8,$B5,$F5,$FE
    fcb $DF,$C8,$E1,$80,$80,$80,$80,$F5,$B2,$85,$FA,$DF,$DE,$CF,$8F,$DD
    fcb $80,$DF,$C8,$D4,$EC,$DA,$80,$A4,$80,$80,$B8,$FC,$FC,$B5,$FC,$F8
    fcb $BC,$C8,$AC,$80,$80,$80,$80,$D4,$B2,$EC,$DC,$DF,$AC,$CF,$EC,$B8
    fcb $80,$DF,$C8,$AC,$8C,$DA,$80,$80,$80,$B4,$B4,$DC,$DC,$BC,$BC,$F8
    fcb $D8,$DC,$F8,$80,$80,$80,$80,$B4,$BC,$DC,$F8,$D8,$D8,$CF,$8C,$DC
    fcb $AC,$D4,$DC,$80,$EC,$DC,$80,$80,$80,$F4,$1F,$BC,$FC,$A8,$F8,$20
    fcb $BC,$EC,$DC,$80,$80,$80,$80,$D1,$D8,$C8,$DC,$D8,$0C,$CF,$EC,$B8
; Scanlines 112 through 127.
    fcb $A1,$DC,$DC,$A4,$8C,$21,$80,$80,$80,$27,$28,$DC,$F8,$29,$F8,$20
    fcb $D4,$DC,$1E,$A8,$80,$80,$80,$D1,$EC,$65,$FC,$AC,$DA,$CF,$D4,$D8
    fcb $A1,$C4,$C4,$80,$EC,$DC,$80,$A4,$80,$02,$BC,$BC,$0A,$A4,$FC,$09
    fcb $F4,$BC,$34,$80,$80,$80,$80,$D1,$9C,$DC,$DC,$D8,$DA,$CF,$DC,$B8
    fcb $A1,$DD,$DF,$80,$DF,$AC,$80,$B5,$80,$F5,$BB,$DF,$16,$D2,$3D,$3B
    fcb $D7,$DF,$43,$80,$80,$80,$80,$D1,$EC,$BC,$BF,$AB,$DA,$C5,$42,$DF
    fcb $D2,$C1,$DF,$A3,$DF,$A3,$80,$A1,$80,$2C,$D1,$6A,$30,$B3,$20,$3A
    fcb $B3,$B3,$2A,$80,$80,$80,$80,$B1,$B2,$BC,$D1,$D3,$DA,$C5,$C2,$B2
    fcb $D2,$81,$DF,$82,$DF,$D1,$80,$20,$80,$B3,$B3,$A2,$63,$D3,$80,$B2
    fcb $D3,$D1,$60,$F2,$80,$80,$80,$80,$D1,$5D,$2E,$E1,$A2,$24,$C2,$D3
    fcb $D2,$E1,$DF,$E2,$D1,$A3,$80,$A1,$D2,$B1,$D1,$20,$2E,$E2,$20,$20
    fcb $B3,$B1,$0F,$B3,$80,$80,$80,$80,$C3,$C2,$D3,$81,$80,$CF,$C2,$80
    fcb $B8,$81,$DF,$82,$A3,$D1,$80,$1C,$D3,$B1,$B3,$B1,$3B,$82,$A2,$B2
    fcb $D2,$D1,$5F,$F2,$80,$80,$80,$80,$05,$D3,$A1,$C1,$A3,$CF,$C2,$D1
    fcb $B8,$A3,$D2,$E2,$D1,$A3,$80,$80,$D3,$D2,$80,$BB,$3B,$E2,$B3,$B8
    fcb $B3,$B1,$F1,$D2,$80,$80,$80,$80,$D3,$40,$D3,$D1,$B1,$CF,$92,$80
    fcb $B8,$D5,$D7,$8E,$A1,$D5,$80,$80,$D5,$D2,$B6,$BB,$D8,$82,$DF,$B8
    fcb $B4,$A5,$FF,$FA,$80,$80,$80,$80,$C9,$C2,$B2,$DF,$DF,$CF,$CE,$80
    fcb $D8,$80,$D7,$AC,$AC,$AC,$A8,$80,$AC,$D2,$B6,$BB,$BC,$B4,$BC,$B8
    fcb $80,$20,$D4,$D8,$80,$80,$80,$80,$B4,$B4,$D4,$DF,$F4,$CD,$C8,$B8
    fcb $F8,$80,$00,$D4,$80,$80,$D8,$80,$80,$D2,$F4,$00,$A4,$D8,$D4,$80
    fcb $80,$20,$F4,$BC,$80,$80,$80,$80,$D4,$CF,$D8,$DF,$DC,$CD,$C8,$D8
    fcb $AC,$B4,$DC,$08,$80,$AC,$DC,$A4,$AC,$C8,$BC,$A4,$1B,$BC,$B4,$80
    fcb $80,$20,$B8,$80,$80,$80,$80,$80,$C5,$CF,$F8,$DF,$E4,$CD,$DC,$B8
    fcb $80,$D4,$BC,$DC,$80,$80,$DC,$80,$94,$C8,$B3,$F4,$DC,$D4,$BC,$80
    fcb $80,$20,$A8,$28,$80,$80,$80,$80,$C5,$CF,$D8,$0C,$DC,$CD,$BC,$D8
    fcb $80,$B4,$DC,$DC,$A4,$AC,$DC,$AC,$C4,$C4,$B3,$DC,$EC,$BC,$D8,$80
    fcb $80,$80,$20,$A8,$80,$80,$80,$80,$C5,$CF,$F8,$DC,$C4,$CD,$C8,$B8
    fcb $FA,$D7,$BF,$A4,$DA,$A3,$D5,$DA,$95,$60,$B3,$EC,$DD,$DF,$BB,$80
    fcb $80,$80,$AF,$BA,$80,$80,$80,$80,$C5,$CF,$DA,$DB,$DF,$CD,$42,$B4
    fcb $D2,$B1,$D3,$D3,$A3,$80,$D3,$A3,$02,$D3,$D2,$EC,$B1,$B3,$A2,$80
    fcb $80,$80,$20,$80,$80,$80,$80,$80,$C5,$CF,$B2,$D2,$09,$C3,$C2,$B4
; Scanlines 128 through 143.
    fcb $2C,$D3,$B3,$B3,$D2,$80,$D1,$D2,$3D,$60,$F2,$20,$80,$D2,$20,$80
    fcb $A1,$B3,$20,$80,$80,$80,$80,$80,$C5,$CF,$D3,$D3,$D3,$C1,$C2,$B3
    fcb $28,$20,$D3,$D3,$D2,$80,$D3,$A3,$21,$F3,$B3,$B3,$F2,$B3,$80,$80
    fcb $39,$D3,$80,$80,$80,$80,$80,$80,$C5,$C2,$D3,$A3,$65,$5B,$63,$D3
    fcb $DA,$D3,$B3,$B2,$D2,$80,$A3,$D2,$00,$F3,$B1,$B3,$F1,$A1,$80,$80
    fcb $D3,$B3,$80,$80,$80,$80,$80,$80,$C5,$C2,$D3,$D3,$D3,$C3,$C2,$B3
    fcb $DA,$00,$D3,$D3,$D2,$80,$D3,$A2,$B3,$FA,$B1,$00,$B3,$B3,$80,$80
    fcb $E3,$A3,$A2,$80,$80,$80,$80,$80,$C5,$81,$D1,$A3,$E3,$C2,$C2,$D3
    fcb $DA,$DF,$DC,$F5,$DF,$80,$AF,$D4,$D2,$FA,$F2,$80,$80,$D1,$80,$80
    fcb $DF,$EC,$BA,$80,$80,$80,$80,$80,$C5,$DA,$DF,$D5,$8F,$CF,$DF,$BF
    fcb $DA,$80,$B4,$DC,$AC,$AC,$D4,$F4,$F4,$FC,$B8,$00,$D8,$D1,$80,$80
    fcb $C8,$8C,$D8,$80,$80,$80,$80,$80,$D4,$DC,$DF,$AC,$EC,$CF,$FC,$DC
    fcb $CA,$80,$DC,$BC,$D4,$80,$AC,$D4,$B8,$D4,$00,$AC,$CC,$C8,$80,$80
    fcb $C8,$EC,$B8,$80,$80,$80,$80,$80,$D4,$DC,$A4,$D4,$8C,$CF,$DC,$BC
    fcb $CA,$00,$1F,$D8,$DC,$80,$D4,$F4,$D8,$F4,$A4,$5B,$DC,$C8,$C8,$80
    fcb $DC,$9C,$80,$80,$80,$80,$80,$0A,$84,$8C,$DC,$A8,$EC,$CF,$C8,$DC
    fcb $CA,$CF,$D4,$80,$DC,$80,$A4,$D4,$B8,$B8,$BC,$C4,$BC,$D4,$CC,$80
    fcb $C8,$C4,$80,$80,$80,$80,$80,$D4,$D4,$9C,$B8,$D1,$8C,$CF,$62,$BC
    fcb $CA,$CF,$B8,$80,$DC,$A8,$B8,$F4,$F4,$B4,$D4,$DC,$D4,$C5,$CC,$D8
    fcb $05,$D4,$B8,$80,$80,$80,$80,$1A,$DF,$CF,$D8,$D1,$EC,$CF,$C8,$DC
    fcb $CA,$CF,$DA,$80,$BB,$0A,$DA,$AA,$D7,$BA,$BF,$2A,$BF,$C5,$D7,$CA
    fcb $3B,$E2,$D8,$80,$80,$80,$80,$D5,$DF,$CF,$BA,$D1,$DE,$C5,$DF,$BF
    fcb $CA,$7B,$6A,$D3,$D3,$D3,$B2,$B1,$12,$B1,$D3,$2C,$D3,$3B,$F3,$CA
    fcb $2C,$D3,$80,$80,$80,$80,$80,$09,$D1,$7D,$D2,$A3,$A3,$B3,$B3,$D3
    fcb $6A,$C2,$C3,$E2,$B3,$B1,$D3,$A2,$F3,$B2,$B3,$05,$B3,$D3,$D3,$2A
    fcb $A3,$01,$80,$80,$80,$80,$80,$D1,$D2,$2E,$B2,$D1,$D3,$C2,$80,$B3
    fcb $C3,$D2,$C3,$92,$D3,$D1,$B3,$80,$D2,$B1,$D2,$C2,$D3,$2E,$B3,$91
    fcb $3A,$D3,$80,$80,$80,$80,$80,$3B,$C5,$CF,$80,$A3,$C1,$CF,$D2,$D1
    fcb $CA,$F2,$C3,$E2,$B1,$F1,$D3,$80,$B3,$BA,$B3,$D2,$B3,$82,$A1,$E3
    fcb $3B,$00,$80,$80,$80,$80,$80,$D2,$C5,$CF,$D2,$D1,$D3,$CF,$C2,$B1
    fcb $CA,$D2,$C5,$D3,$D3,$D3,$B3,$80,$80,$BA,$D3,$B2,$80,$E2,$D3,$83
    fcb $E1,$E2,$80,$80,$80,$80,$80,$E2,$C5,$CF,$F2,$A3,$C1,$CF,$C3,$A3
; Scanlines 144 through 159.
    fcb $CA,$B2,$C5,$BA,$00,$BF,$DF,$80,$B1,$BA,$FF,$AC,$80,$C4,$CA,$EF
    fcb $81,$8A,$80,$80,$80,$80,$80,$8A,$C5,$CF,$DA,$D5,$95,$CF,$CE,$FA
    fcb $CA,$B8,$DC,$D4,$DC,$DC,$BC,$00,$B4,$BA,$DC,$BC,$B8,$C4,$DC,$DC
    fcb $BC,$E8,$80,$80,$80,$80,$80,$E8,$C5,$CF,$F8,$AC,$C4,$CF,$C8,$DC
    fcb $FC,$D8,$E8,$00,$00,$BC,$DC,$D8,$80,$80,$BC,$DC,$D8,$C4,$FC,$BC
    fcb $DC,$88,$80,$80,$80,$80,$80,$88,$C5,$CF,$D8,$80,$94,$CF,$CC,$BC
    fcb $B4,$E8,$D8,$D4,$DC,$DC,$BC,$B8,$80,$80,$D4,$FC,$C4,$CC,$DC,$DC
    fcb $EC,$E8,$80,$80,$80,$80,$80,$E8,$C5,$CF,$E8,$80,$C5,$CF,$C8,$D4
    fcb $09,$98,$34,$0C,$20,$B4,$DC,$D8,$A8,$80,$B4,$DC,$C4,$C8,$FC,$BC
    fcb $DC,$88,$80,$80,$80,$80,$A4,$88,$C5,$CF,$88,$AC,$C5,$CF,$CC,$D8
    fcb $F8,$CB,$C4,$F2,$DC,$DC,$BC,$BC,$80,$A4,$B2,$BC,$94,$1C,$DC,$DC
    fcb $BC,$CB,$80,$80,$80,$80,$D5,$AC,$C5,$C8,$E8,$80,$C5,$CF,$CA,$D8
    fcb $6A,$CB,$2A,$F2,$D3,$20,$DC,$DF,$80,$33,$B2,$80,$E5,$DF,$FF,$6A
    fcb $DF,$CB,$80,$80,$80,$80,$D5,$D9,$C5,$CF,$9A,$AD,$C5,$CF,$CA,$D3
    fcb $D1,$CB,$C3,$D3,$80,$D2,$D1,$B3,$80,$D1,$D2,$80,$91,$B3,$D3,$D1
    fcb $B3,$C2,$80,$80,$80,$80,$D5,$A3,$C5,$CF,$E2,$80,$C5,$CF,$D3,$20
    fcb $09,$C1,$C3,$42,$80,$80,$B1,$D3,$80,$E3,$F3,$D1,$E3,$D3,$F3,$29
    fcb $D1,$C2,$80,$80,$80,$80,$D5,$D1,$C5,$CF,$D2,$80,$C5,$CF,$D3,$1A
    fcb $09,$80,$C3,$CF,$09,$80,$D1,$B3,$D2,$83,$D3,$E1,$81,$B3,$D3,$C1
    fcb $B3,$C2,$A2,$80,$80,$80,$D3,$A3,$D1,$F2,$B1,$D2,$C5,$CF,$3A,$D2
    fcb $D3,$30,$C1,$CF,$93,$D2,$80,$D3,$D1,$E3,$B3,$D1,$E1,$D2,$B3,$00
    fcb $D3,$C3,$D2,$80,$80,$80,$D3,$80,$B1,$D3,$D1,$C2,$91,$CF,$D3,$E2
    fcb $C2,$A3,$C1,$CF,$C3,$C2,$80,$B3,$E1,$D3,$D2,$E2,$81,$F2,$D2,$E2
    fcb $F3,$C2,$A2,$80,$80,$80,$A3,$A1,$C5,$C3,$F3,$40,$E1,$CA,$D2,$82
    fcb $CB,$01,$F2,$CF,$DF,$FA,$80,$DB,$95,$FB,$A6,$DA,$ED,$DE,$B6,$9A
    fcb $DF,$CB,$DF,$80,$80,$80,$DB,$80,$C5,$9F,$CA,$FF,$D7,$CA,$DF,$EA
    fcb $CC,$01,$F4,$CF,$40,$D8,$80,$80,$EC,$D8,$D4,$A8,$98,$BC,$D4,$A8
    fcb $FC,$CB,$DF,$80,$80,$80,$DC,$80,$C5,$EC,$40,$FF,$BC,$DC,$C4,$88
    fcb $C8,$01,$D4,$C4,$DC,$B8,$80,$B4,$8C,$B8,$E4,$D4,$E8,$DC,$B4,$D1
    fcb $DC,$CB,$DF,$80,$80,$A4,$D8,$80,$C5,$8C,$FC,$FF,$D4,$DC,$DC,$E8
    fcb $CF,$01,$B4,$C4,$67,$26,$80,$D4,$EC,$D4,$DC,$C4,$80,$FC,$80,$D1
    fcb $DC,$CB,$C4,$DB,$80,$D4,$DC,$80,$C5,$EC,$FC,$F4,$67,$DC,$4A,$DC
; Scanlines 160 through 175.
    fcb $CF,$E8,$80,$40,$CC,$C8,$3A,$C4,$DC,$E4,$E8,$27,$80,$DC,$80,$D1
    fcb $8C,$CB,$D4,$DB,$80,$A4,$AC,$80,$0D,$9C,$FC,$80,$DC,$D4,$CC,$E8
    fcb $CF,$98,$80,$1A,$CC,$C8,$DC,$DC,$BC,$DC,$D8,$C8,$80,$BC,$80,$D1
    fcb $DF,$DC,$80,$DB,$80,$D4,$D8,$80,$DC,$C8,$FA,$B4,$67,$DF,$C8,$88
    fcb $CF,$CB,$80,$C5,$27,$98,$C4,$ED,$DE,$EA,$AB,$9A,$80,$D4,$A4,$D1
    fcb $DF,$8A,$80,$DB,$80,$A5,$AF,$A8,$30,$CF,$FA,$DC,$49,$DF,$CE,$EA
    fcb $CF,$2A,$80,$3E,$2C,$B2,$B2,$D1,$B3,$82,$52,$A2,$80,$80,$A1,$A2
    fcb $81,$D2,$A3,$03,$80,$D1,$D2,$A8,$A1,$C2,$FA,$DC,$C1,$C1,$C3,$82
    fcb $CF,$C1,$2E,$80,$D3,$D2,$80,$B1,$D2,$E2,$C1,$80,$80,$80,$80,$D1
    fcb $83,$D3,$D2,$D3,$80,$A2,$A2,$D1,$20,$C3,$09,$A2,$30,$C1,$C2,$E2
    fcb $CF,$C1,$D2,$80,$06,$20,$80,$D1,$B2,$D2,$29,$80,$A2,$80,$D2,$80
    fcb $DF,$82,$A3,$A3,$80,$A1,$D2,$D2,$80,$C2,$A1,$D1,$92,$C1,$C3,$82
    fcb $CF,$1C,$C2,$80,$D8,$D4,$80,$B1,$14,$B2,$29,$80,$80,$80,$D1,$80
    fcb $DF,$82,$D2,$D1,$80,$A2,$D1,$B2,$80,$5C,$30,$B1,$F2,$C1,$C2,$E2
    fcb $CF,$A8,$C2,$D1,$D8,$D4,$80,$D1,$A2,$A2,$A2,$A1,$80,$80,$B1,$D5
    fcb $DF,$DF,$A1,$A1,$80,$80,$B1,$D2,$F1,$C3,$B3,$C4,$F2,$D3,$C3,$82
    fcb $CA,$A8,$9E,$80,$D8,$D4,$80,$B5,$BF,$80,$80,$A4,$80,$80,$D5,$D5
    fcb $DF,$DF,$A4,$D5,$A2,$A2,$D5,$D4,$DF,$CD,$DF,$C4,$B3,$CF,$CA,$EA
    fcb $D4,$F8,$EC,$B8,$80,$E4,$80,$D4,$AC,$A8,$80,$A8,$80,$80,$00,$DC
    fcb $DF,$8C,$D8,$80,$A2,$A2,$D5,$D4,$B4,$C4,$E8,$C4,$BC,$CF,$CA,$88
    fcb $C4,$DC,$94,$D8,$DC,$94,$80,$B4,$B8,$80,$80,$80,$80,$80,$D8,$D4
    fcb $8C,$8C,$D8,$80,$B4,$B8,$B4,$D8,$D4,$CC,$D8,$FC,$DC,$CF,$DC,$E8
    fcb $CC,$5B,$C4,$27,$1F,$27,$80,$80,$80,$80,$80,$A8,$80,$80,$80,$1F
    fcb $DC,$8C,$D8,$DC,$DC,$D8,$D4,$0C,$0A,$67,$34,$C8,$65,$CF,$CC,$DC
    fcb $C4,$DC,$D4,$C8,$DC,$1B,$80,$80,$80,$80,$80,$80,$80,$80,$80,$D4
    fcb $D4,$8C,$DC,$DC,$DC,$D8,$D8,$D8,$D4,$C8,$24,$4A,$F8,$CF,$65,$F8
    fcb $CC,$63,$BC,$98,$80,$E8,$80,$A8,$80,$80,$D8,$80,$80,$80,$80,$20
    fcb $DC,$8C,$DA,$D8,$A8,$A8,$80,$F4,$4A,$05,$C4,$22,$64,$DC,$DC,$AC
    fcb $C5,$DB,$DA,$A8,$DA,$8A,$80,$80,$80,$80,$CA,$80,$80,$80,$80,$B1
    fcb $2B,$DF,$DA,$AF,$A3,$DA,$80,$DA,$FF,$DD,$64,$43,$C5,$C3,$BC,$32
    fcb $C3,$7B,$F2,$A8,$80,$E2,$A1,$80,$D2,$80,$D2,$80,$80,$80,$80,$80
    fcb $C3,$DF,$80,$D3,$D3,$DA,$80,$20,$FF,$C1,$64,$6C,$C5,$C3,$6D,$D3
; Scanlines 176 through 191.
    fcb $6C,$7A,$B1,$B2,$D2,$D2,$80,$D1,$80,$80,$20,$D1,$80,$80,$80,$80
    fcb $C1,$DF,$DA,$D3,$A3,$A2,$80,$D2,$F1,$C1,$5C,$6C,$D1,$3D,$C3,$B3
    fcb $C3,$CA,$D1,$D3,$B1,$B2,$A2,$D1,$D2,$80,$20,$80,$D2,$80,$80,$B1
    fcb $C1,$40,$DA,$2C,$D1,$D2,$80,$20,$B1,$49,$5C,$F3,$05,$C3,$A2,$D2
    fcb $C3,$CA,$5C,$41,$D3,$80,$80,$D2,$80,$A2,$20,$D1,$1F,$80,$80,$D1
    fcb $C1,$C2,$DA,$D3,$D3,$DF,$A2,$D1,$80,$F2,$F3,$F2,$C3,$C3,$45,$B3
    fcb $C3,$CA,$C3,$D3,$B1,$80,$80,$D1,$D2,$80,$0A,$80,$D3,$80,$80,$D2
    fcb $C1,$92,$DA,$D3,$D3,$DF,$DA,$80,$B1,$FF,$F2,$00,$C3,$D1,$D3,$D1
    fcb $CA,$CA,$9A,$EF,$DB,$80,$D5,$DE,$80,$AA,$0A,$D1,$D5,$DA,$80,$F2
    fcb $B2,$EA,$DA,$A7,$DD,$DF,$DA,$80,$F5,$FF,$B8,$F5,$CD,$CE,$D8,$FD
    fcb $CC,$CA,$A8,$88,$B4,$80,$A8,$00,$D8,$80,$0A,$D4,$D8,$DA,$80,$F4
    fcb $B2,$D8,$DA,$80,$DD,$DF,$DA,$B8,$FC,$F4,$C4,$D8,$FC,$CE,$CC,$DC
    fcb $C8,$CA,$E4,$E8,$D8,$80,$80,$D4,$80,$A8,$0A,$D4,$D4,$80,$B4,$C4
    fcb $BC,$BC,$B3,$80,$DD,$DF,$AC,$C4,$C8,$B4,$C4,$FA,$DC,$CE,$CC,$FC
    fcb $CC,$CA,$84,$D8,$80,$80,$A8,$80,$D8,$80,$0A,$D4,$80,$D8,$B4,$F4
    fcb $DC,$D8,$B3,$1F,$A4,$AC,$DC,$C4,$4A,$0A,$FC,$FA,$20,$C4,$CC,$DC
    fcb $C8,$CA,$0A,$1B,$D8,$80,$80,$D4,$20,$80,$80,$D4,$80,$DC,$80,$21
    fcb $60,$B8,$B3,$D4,$DC,$DC,$AC,$F4,$F8,$0D,$05,$FA,$20,$C4,$CC,$FC
    fcb $CF,$CA,$3F,$1B,$80,$A7,$80,$80,$DC,$80,$80,$80,$80,$20,$D8,$1F
    fcb $DC,$09,$B3,$F4,$F8,$DC,$DC,$A8,$B8,$02,$F8,$FA,$D8,$DC,$CA,$DC
    fcb $CF,$CA,$D4,$80,$D8,$A7,$80,$80,$D3,$80,$80,$80,$80,$DC,$80,$0B
    fcb $3D,$09,$B3,$D7,$FF,$AD,$D7,$D8,$80,$03,$D8,$FA,$B8,$D1,$CA,$FE
    fcb $CF,$CA,$D4,$80,$D2,$80,$80,$80,$80,$80,$80,$80,$80,$D3,$80,$6A
    fcb $41,$D3,$D3,$F3,$D3,$D2,$D2,$A2,$80,$B2,$B3,$FA,$B8,$F1,$C3,$D3
    fcb $CF,$C3,$D4,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$A3
    fcb $A3,$09,$20,$D3,$D3,$5D,$A3,$D2,$80,$80,$B1,$FA,$20,$D1,$C2,$09
    fcb $CF,$74,$B2,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
    fcb $09,$34,$D2,$E1,$F3,$D3,$D3,$D3,$80,$F2,$F1,$B3,$D2,$B1,$2E,$D3
    fcb $CF,$D3,$D2,$80,$80,$80,$D1,$80,$80,$80,$80,$80,$80,$80,$D2,$F1
    fcb $B3,$D1,$F3,$D3,$D3,$B3,$D3,$A2,$D2,$80,$B1,$D1,$80,$D1,$D3,$F2
    fcb $CF,$C2,$F2,$80,$80,$D1,$D3,$D2,$80,$80,$80,$80,$80,$80,$80,$F3
    fcb $40,$F2,$D3,$F3,$F3,$D2,$D3,$80,$80,$80,$80,$80,$80,$B1,$F3,$D3
    end
    endc

; ========================================================================
; MODULE_INTRO_CONTROLLER
; Chains the cover, animated intro, and game.
    ifdef MODULE_INTRO_CONTROLLER
; Runs in high RAM while the opening uses $0400-$3FFF.
MUSIC         equ 1
PIA_ROWS       equ $FF00
PIA_LINE       equ $FF01
PIA_COLUMNS    equ $FF02
PIA_FIELD      equ $FF03
VIDEO_B        equ $2400
SOUND_PAUSE     equ $8006
SOUND_FIELD      equ $8054
SOUND_HALF       equ $800C
SOUND_KEYBOARD    equ $800F
EFFECTS_FIELD  equ $801B

stream         equ $0307
story      equ $0309
remaining     equ $030D
control      equ $030E
bits          equ $030F
space        equ $0312
sound_present  equ $0315
keys_sound    equ $0316
sound_playing   equ $0317
kid_joystick  equ $031F
effects_active equ $031A
shortcut_intro  equ $0364
intro_cell  equ $0358
intro_background   equ $035E
intro_mode    equ $0361
intro_key   equ $0360
intro_destination equ $0365
intro_on_vsync equ $0367
intro_repeated equ $0369
intro_atlas_lower equ $036A
intro_atlas_high equ $036B
intro_atlas_extra equ $036C
intro_fixed    equ $036D
intro_plane    equ $0363
intro_input_read equ $030B
GLYPHS_LOW equ $3000
GLYPHS_UPPER  equ $0140
WINDOW_INTRO  equ $2000
SPRITES_INTRO equ $7400

              org $7C00
              setdp $03
              jmp kid_intro_start
              jmp prepare_stream
              jmp read_byte
              jmp wait_field
              jmp read_key_d
              jmp field_confirmed
              jmp synchronize_swap
              jmp adjust_base
              jmp intro_paint_tile
              jmp intro_position
              jmp intro_prepare_frame
              jmp intro_save_frame
              jmp intro_expand_atlas
              jmp intro_pin_curtains
              jmp intro_read_button
kid_intro_start:
              lds #$0400
              lda #3
              tfr a,dp
              lda #$36
              sta PIA_FIELD
              sta PIA_LINE
              lda #$7F
              sta PIA_COLUMNS
              clr <space
              clr <effects_active
              clr <sound_playing
              clr <kid_joystick
              lda #1
              sta <sound_present
              ; The vector points to the IRQ within the musical module.
              lda #$7E
              sta $010C
              sta $FEF7
              ldd #$804B
              std $010D
              std $FEF8
              std $FFF8
              jsr $2200           ; cover music plays until Space, the joystick button, or the end of the track
              clr $0071           ; After the cover, RESET starts the BASIC cold.
              jsr SOUND_PAUSE      ; the animated opening only uses video synchronization
              ldx #$2400
              ldy $23FE
              ldu #$0400
              bsr kid_intro_copy
              ldx #SPRITES_INTRO+31
              lda #$FF
intro_clear_cache:
              sta ,x
              leax 32,x
              cmpx #$7C1F
              bne intro_clear_cache
              jsr $0400
              sta <shortcut_intro

              jsr $8051           ; remove the opening before preparing $3E00

              ldx #$4000
              ldy ,x++
              ldu #$0400
              bsr kid_intro_copy
              jmp $0400

; The packer rounds the two modules to multiples of eight bytes.
kid_intro_copy:
              leay ,y
              beq kid_intro_copy_end
              tfr y,d
              bitb #7
              bne kid_intro_copy_end
kid_intro_copy_block:
              ldd ,x++
              std ,u++
              ldd ,x++
              std ,u++
              ldd ,x++
              std ,u++
              ldd ,x++
              std ,u++
              leay -8,y
              bne kid_intro_copy_block
kid_intro_copy_end:
              rts

; --- intro_teclado.inc ---
read_key_d:
              ; The D line also meets the joystick button. Check
              ; That she's high before she selects the column from D.
              tst <sound_playing
              beq read_d_line_direct
              lda <keys_sound
              bra test_line_d
read_d_line_direct:
              lda PIA_ROWS
test_line_d:
              ora #$FE
              cmpa #$FF
              beq select_d
              tsta
              rts
select_d:
              lda #$EF         ; D: column 4, row 0, low level.
              sta PIA_COLUMNS
              tst <sound_playing
              beq read_d_direct
              jsr SOUND_KEYBOARD
              bra test_d
read_d_direct:
              lda PIA_ROWS
test_d:
              ldb #$7F
              stb PIA_COLUMNS  ; Restore the Space column.
              bita #1
              rts

; --- intro_video.inc ---
adjust_base:
              ; A contains the video base in 512 bytes units.
              ldx #$FFC6
              ldb #7
adjust_bit_base:
              lsra
              bcc clear_bit_base
              sta 1,x
              bra advance_bit_base
clear_bit_base:
              sta ,x
advance_bit_base:
              leax 2,x
              decb
              bne adjust_bit_base
              rts
synchronize_swap:
              lda PIA_COLUMNS
              bsr wait_field
              tst <sound_playing
              bne half_with_sound
              bra wait_half_field
half_with_sound:
              jmp SOUND_HALF

wait_field:
              tst PIA_FIELD
              bpl wait_field
field_confirmed:
              lda PIA_COLUMNS
              tst <sound_playing
              bne field_with_sound
              tst <effects_active
              bne field_with_effects
              rts
field_with_sound:
              jmp SOUND_FIELD

field_with_effects:
              jmp EFFECTS_FIELD

wait_half_field:
              lda PIA_ROWS
              ldb #96
wait_line:
              tst PIA_LINE
              bpl wait_line
              lda PIA_ROWS
              decb
              bne wait_line
              rts


intro_read_button:
              ; With all the high columns, rows 0 and 1 are from the buttons.
              ldb #$FF
              stb PIA_COLUMNS
              tst <sound_playing
              beq intro_button_direct
              jsr SOUND_KEYBOARD
              bra intro_button_columns
intro_button_direct:
              lda PIA_ROWS
intro_button_columns:
              ldb #$7F
              stb PIA_COLUMNS
              coma
              anda #3
              beq intro_without_button
              sta <kid_joystick
intro_without_button:
              rts

; Decodes an entire reference in the window.
; bytes ready, and the common loop copies with two pointers in registers.
prepare_stream:
              std <stream
              ldd #WINDOW_INTRO
              std <story
              std <intro_input_read
              clr <bits
              rts

read_byte:
              ldx <intro_input_read
              cmpx <story
              bne intro_read_ready
              bsr intro_token
              ldx <intro_input_read
intro_read_ready:
              lda ,x+
              cmpx #VIDEO_B
              bne intro_byte_ready
              ldx #WINDOW_INTRO
intro_byte_ready:
              stx <intro_input_read
              tsta
              rts

intro_token:
              ldx <stream
              tst <bits
              bne intro_bits_ready
              lda ,x+
              sta <control
              lda #8
              sta <bits
intro_bits_ready:
              dec <bits
              lsr <control
              bcs intro_reference
              lda ,x+
              stx <stream
              ldx <story
              sta ,x+
              cmpx #VIDEO_B
              bne intro_literal_ready
              ldx #WINDOW_INTRO
intro_literal_ready:
              stx <story
              rts

intro_reference:
              ldd ,x++
              stx <stream
              pshs y,a
              lsra
              lsra
              lsra
              adda #3
              sta <remaining
              puls a
              anda #3
              addd <story
              cmpa #$24
              bcs intro_origin_ready
              suba #4
intro_origin_ready:
              tfr d,y
              ldx <story
              ldb <remaining
              cmpx #VIDEO_B-34
              bcc intro_copy_with_wrap
              cmpy #VIDEO_B-34
              bcc intro_copy_with_wrap
intro_copy_direct:
              lda ,y+
              sta ,x+
              decb
              bne intro_copy_direct
              bra intro_reference_ready
intro_copy_with_wrap:
              lda ,y+
              cmpy #VIDEO_B
              bne intro_write_reference
              ldy #WINDOW_INTRO
intro_write_reference:
              sta ,x+
              cmpx #VIDEO_B
              bne intro_count_reference
              ldx #WINDOW_INTRO
intro_count_reference:
              decb
              bne intro_copy_with_wrap
intro_reference_ready:
              stx <story
              puls y,pc

; The generator aligns the deltas so that no one crosses the end of the window.
; Produce until there is an entire picture available to the U reader.
intro_prepare_frame:
              ldd <story
              subd <intro_input_read
              bita #3
              bne intro_frame_ready
              jsr intro_token
              tst PIA_FIELD
              bpl intro_prepare_frame
              jsr [intro_on_vsync]
              bra intro_prepare_frame
intro_frame_ready:
              ldu <intro_input_read
              lda ,u+
              cmpa #$FF
              bne intro_duration_ready
              ldd #WINDOW_INTRO
              std <intro_input_read
              bra intro_prepare_frame
intro_duration_ready:
              tsta
              rts

intro_save_frame:
              cmpu #VIDEO_B
              bne intro_write_cursor
              ldu #WINDOW_INTRO
intro_write_cursor:
              stu <intro_input_read
              rts

intro_expand_atlas:
              tfr d,x
              lda ,x+
              sta <intro_repeated
              ldd ,x++
              std <intro_atlas_lower
              ldd ,x++
              std <intro_atlas_extra
              tfr x,d
              jsr prepare_stream
              clr <intro_plane
intro_expand_plane:
              clra
              ldb <intro_atlas_lower
              tfr d,y
              ldu #GLYPHS_LOW
              bsr intro_expand_bank
              tst <intro_key
              bne intro_atlas_ready
              clra
              ldb <intro_atlas_high
              beq intro_expand_extra
              tfr d,y
              ldu #GLYPHS_UPPER
              bsr intro_expand_bank
              tst <intro_key
              bne intro_atlas_ready
intro_expand_extra:
              clra
              ldb <intro_atlas_extra
              beq intro_next_plane
              tfr d,y
              ldu #$0000
              bsr intro_expand_bank
              tst <intro_key
              bne intro_atlas_ready
intro_next_plane:
              inc <intro_plane
              lda <intro_plane
              cmpa #8
              bne intro_expand_plane
intro_atlas_ready:
              rts
intro_expand_bank:
              lda <intro_plane
              leau a,u
intro_expand_glyphs:
              jsr read_byte
              sta ,u
              leau 8,u
              tst PIA_FIELD
              bpl intro_next_glyph
              jsr [intro_on_vsync]
              tst <intro_key
              bne intro_glyphs_ready
intro_next_glyph:
              leay -1,y
              bne intro_expand_glyphs
intro_glyphs_ready:
              rts

; Recalculate the address only after a jump.
; advance by the address already stored, with adjustment on the edge of the line.
intro_position:
              pshs b
              andb #$F0
              lslb
              rola
              lslb
              rola
              lslb
              rola
              adda <intro_background
              tfr d,x
              puls b
              andb #$0F
              tst <intro_mode
              bne intro_position_x
              lslb
intro_position_x:
              abx
              stx <intro_destination
              rts

; A = Atlas index, Y = Mosaic address.
intro_atlas_tile:
              ldb #8
              mul
              ldy #GLYPHS_LOW
              cmpa #4
              bcs intro_tile_address
              cmpd #184*8
              bcc intro_tile_extra
              suba #4
              ldy #GLYPHS_UPPER
intro_tile_address:
              leay d,y
              rts
intro_tile_extra:
              subd #184*8
              tfr d,y
              rts

intro_paint_tile:
              tst <intro_mode
              beq intro_tile_compiled
              cmpa <intro_repeated
              bcs intro_repeated_mono
              bsr intro_atlas_tile
              ldx <intro_destination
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
              bra intro_tile_advance_mono
intro_repeated_mono:
              bsr intro_atlas_tile
              ldd ,y
              ldx <intro_destination
              sta ,x
              stb 16,x
              sta 32,x
              stb 48,x
              sta 64,x
              stb 80,x
              sta 96,x
              stb 112,x
intro_tile_advance_mono:
              leax 1,x
              ldb #112
              bra intro_tile_advance

; Fixed entrances to the curtain, followed by the cache of the other mosaics.
intro_pin_curtains:
              tst <intro_key
              bne intro_curtains_ready
              clra
intro_pin_sprite:
              pshs a
              bsr intro_address_fixed
              lda ,s
              bsr intro_compile_sprite
              puls a
              inca
              cmpa <intro_fixed
              bcs intro_pin_sprite
intro_curtains_ready:
              rts

intro_tile_compiled:
              cmpa <intro_fixed
              bcc intro_tile_cache
              bsr intro_address_fixed
              bra intro_execute_sprite

intro_address_fixed:
              ldb #32
              mul
              addd #SPRITES_INTRO
              tfr d,y
              rts

intro_tile_cache:
              pshs a
              ldb #32
              mul
              tst <intro_fixed
              beq intro_cache_free
              anda #1
              adda #6
              bra intro_address_ready
intro_cache_free:
              anda #7
intro_address_ready:
              addd #SPRITES_INTRO
              tfr d,y
              puls a
              cmpa 31,y
              beq intro_execute_sprite
              bsr intro_compile_sprite
              bra intro_execute_sprite

intro_compile_sprite:
              sta 31,y
              pshs a,y,u
              tfr y,u
              ldx #intro_template_sprite
              ldy #24
              jsr kid_intro_copy
              puls a,y
              tfr y,x
              jsr intro_atlas_tile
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
intro_execute_sprite:
              ldx <intro_destination
              jsr ,y
              leax 2,x
              ldb #96

intro_tile_advance:
              inc <intro_cell+1
              bne intro_tile_column
              inc <intro_cell
intro_tile_column:
              lda <intro_cell+1
              bita #$0F
              bne intro_tile_ready
              abx
intro_tile_ready:
              stx <intro_destination
              tst PIA_FIELD
              bmi intro_tile_vsync
              rts
intro_tile_vsync:
              jmp [intro_on_vsync]
; Copied template for sprite RAM. The four immediate operands
; are filled with the bytes of the art before the first execution.
intro_template_sprite:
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
; MODULE_INTRO_DATA
; SG12 stage, credits, and animation deltas.
    ifdef MODULE_INTRO_DATA
; The module occupies the future demo page A. The two 3 KiB pages
; serve the stage in SG12 and monochromatic credits.
PIA_ROWS      equ $FF00
PIA_FIELD     equ $FF03
VDG_MODE      equ $FF22
VIDEO_INTRO_A equ $2400
VIDEO_INTRO_B equ $3400
VIDEO_SIZE equ 16*192
GLYPHS_LOW equ $3000          ; 128 mosaics of eight bytes
GLYPHS_UPPER  equ $0140          ; 56 mosaics below the direct page
SAM_INTRO_A   equ $FFCC
SAM_INTRO_B   equ $FFCD

INTRO_STREAM   equ $7C03
INTRO_BYTE    equ $7C06
INTRO_FIELD   equ $7C09
INTRO_KEY_D equ $7C0C
INTRO_ACK     equ $7C0F
INTRO_SYNC    equ $7C12
INTRO_BASE    equ $7C15
INTRO_PAINT  equ $7C18
INTRO_POSITION_VECTOR equ $7C1B
INTRO_READ_FRAME equ $7C1E
INTRO_SAVE  equ $7C21
intro_expand_atlas equ $7C24
INTRO_CURTAINS equ $7C27
INTRO_BUTTON   equ $7C2A
INTRO_BANDS  equ $7300
SOUND_START    equ $8000
SOUND_CONTINUE equ SOUND_START+3
SOUND_KEYBOARD   equ SOUND_START+15

sound_present  equ $0315
sound_playing   equ $0317
space        equ $0312
intro_cell  equ $0358
intro_time   equ $035A
intro_count   equ $035B
intro_glyph   equ $035C
intro_background   equ $035E
intro_next equ $035F
intro_key   equ $0360
intro_mode    equ $0361           ; 0 for SG12, 1 for monochrome
intro_clears equ $0362
intro_plane   equ $0363
intro_destination equ $0365
intro_on_vsync equ $0367
intro_repeated equ $0369
intro_atlas_lower equ $036A
intro_atlas_high equ $036B
intro_atlas_extra equ $036C

              org $0400
              setdp $03
presentation:
              ldd #intro_field_during_drawing
              std <intro_on_vsync
              clr <intro_key
              clr <intro_mode
              clr <intro_clears
              lda #1
              sta <intro_time
              ldd #VIDEO_INTRO_A
              jsr intro_clear_page
              jsr INTRO_SYNC
              lda #VIDEO_INTRO_A/$0200
              jsr INTRO_BASE
              jsr INTRO_FIELD
              sta $FFC0        ; SAM mode 4, SG12
              sta $FFC2
              sta $FFC5
              lda VDG_MODE
              anda #7
              sta VDG_MODE
              ldd #VIDEO_INTRO_B
              jsr intro_clear_page
              lda #$34
              sta <intro_background
              ldd #glyphs_color
              jsr intro_expand_atlas
              jsr INTRO_CURTAINS

              ; The cover track has already been paused by the charger.
              ldd #data_color
              jsr INTRO_STREAM

intro_frame:
              jsr INTRO_READ_FRAME
              sta <intro_next
              bne intro_new_delta
              tst <intro_mode
              lbne intro_wait
              ; Change the atlas while the stage is still visible.
              inc <intro_mode
              lda #2
              sta <intro_clears
              ldd #glyphs_mono
              jsr intro_expand_atlas
              ldd #data_mono
              jsr INTRO_STREAM
              bra intro_frame

intro_new_delta:
              tst <intro_key
              bne intro_wait
              tst <intro_clears
              beq intro_zero_delta
              ; Before the first mono deltas, clean each hidden page.
              lda <intro_background
              clrb
              pshs u
              jsr intro_clear_page
              puls u
              dec <intro_clears
              tst <intro_key
              bne intro_wait
intro_zero_delta:
              clr <intro_cell
              clr <intro_cell+1
              lda <intro_background
              clrb
              std <intro_destination
              ; The delta is already part of the image on the hidden page.
              ; $00–$BF draw a mosaic and $C0–$FC jump from 1 to 61.
              ; $FD Jump, $FE repeats and $FF closes the board.
intro_packet:
              lda ,u+
              cmpa #$C0
              bcs intro_literal
              cmpa #$FA
              bcs intro_sort_jump
              cmpa #$FC
              beq intro_literal_extended
              bcc intro_sort_jump
              jsr INTRO_BANDS
              tst <intro_key
              bne intro_wait
              bra intro_packet
intro_sort_jump:
              cmpa #$FD
              bcs intro_jump_short
              beq intro_jump_long
              cmpa #$FE
              beq intro_repeat
              jsr INTRO_SAVE
              bra intro_wait

intro_jump_short:
              suba #$BF
              bra intro_leap
intro_jump_long:
              lda ,u+
intro_leap:
              tfr a,b
              clra
              addd <intro_cell
              std <intro_cell
              jsr INTRO_POSITION_VECTOR
              bra intro_packet

intro_literal_extended:
              lda ,u+
intro_literal:
              jsr intro_paint
              tst <intro_key
              bne intro_wait
              bra intro_packet

intro_repeat:
              ldd ,u++
              std <intro_count     ; counter and mosaic index
intro_repeat_cell:
              lda <intro_glyph
              jsr intro_paint
              tst <intro_key
              bne intro_wait
              dec <intro_count
              bne intro_repeat_cell
              bra intro_packet

intro_wait:
              tst <intro_key
              bne intro_exit

intro_swap:
              ; Confirm pending fields before and after programming F3.
              ; The page that came out can only be written after the SAM recharge.
              tst PIA_FIELD
              bpl intro_program
              jsr INTRO_ACK
intro_program:
              lda <intro_next
              beq intro_final
              lda <intro_clears
              cmpa #1
              bne intro_choose_page
              ; To also change the mode, program F3 in advance.
              jsr INTRO_SYNC
intro_choose_page:
              lda <intro_background
              cmpa #$34
              beq intro_display_b
              sta SAM_INTRO_A
              bra intro_programmed
intro_display_b:
              sta SAM_INTRO_B
intro_programmed:
              lda <intro_clears
              cmpa #1
              beq intro_wait_mode
              tst PIA_FIELD
              bpl intro_wait_refill
              jsr INTRO_ACK
intro_wait_refill:
              jsr INTRO_FIELD
              bra intro_verify_keys
intro_wait_mode:
              tst PIA_FIELD
              bpl intro_wait_mode
              ; Update SAM and VDG before processing audio from the field.
              sta $FFC1        ; SAM mode 5, 16 bytes per line
              lda VDG_MODE
              anda #7
              ora #$D8         ; 128 × 192 monochrome
              sta VDG_MODE
              jsr INTRO_ACK
intro_verify_keys:
              bsr intro_read_keys
              tst <intro_key
              bne intro_exit
              lda <intro_background
              eora #$10
              sta <intro_background
              lda <intro_next
              sta <intro_time
              jmp intro_frame

intro_final:
              jsr INTRO_FIELD
              bsr intro_read_keys
intro_exit:
              lda <intro_key
              cmpa #2
              bne intro_return
              inc <space
              clra
intro_return:
              rts

intro_read_keys:
              jsr INTRO_BUTTON
              bne intro_advance
              jsr INTRO_KEY_D
              beq intro_jump_demo
              lda PIA_ROWS
intro_test_space:
              bita #8
              bne intro_return
intro_advance:
              lda #2
              sta <intro_key
              rts
intro_jump_demo:
              ; D divides the line with the right door button.
              jsr INTRO_BUTTON
              beq intro_only_d
              bra intro_advance
intro_only_d:
              lda #1
              sta <intro_key
              rts


intro_clear_page:
              std <intro_cell
              adda #VIDEO_SIZE/$0100
              tfr d,u
              ldd #$8080       ; Black on SG12
              tst <intro_mode
              beq intro_preload
              ldd #$FFFF
intro_preload:
              tfr d,x
              tfr d,y
intro_clear:
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              tst PIA_FIELD
              bpl intro_compare_limit
              pshs a,b
              bsr intro_field_during_drawing
              puls a,b
              tst <intro_mode
              beq intro_compare_limit
              tst <intro_key
              bne intro_page_ready
intro_compare_limit:
              cmpu <intro_cell
              bne intro_clear
intro_page_ready:
              rts

intro_paint equ INTRO_PAINT
intro_field_during_drawing:
              jsr INTRO_ACK
              bra intro_read_keys

; --- port_dados.inc ---
glyphs_color:
    fcb $01,$80,$38,$1E,$30
    fcb $AA,$80,$4F,$FF,$95,$17,$FF,$9A,$17,$FF,$9F,$07,$FF,$2A,$B5,$1F
    fcb $FF,$BA,$27,$FF,$BF,$07,$FF,$0D,$80,$00,$09,$0E,$14,$80,$12,$09
    fcb $20,$09,$00,$0D,$12,$13,$14,$9F,$95,$80,$9F,$28,$80,$95,$BF,$27
    fcb $C1,$0E,$27,$FC,$80,$80,$81,$37,$DA,$13,$9F,$BF,$CA,$80,$95,$07
    fcb $DC,$18,$80,$80,$BF,$0F,$F8,$07,$FF,$C5,$80,$9F,$08,$95,$95,$9F
    fcb $07,$9F,$95,$9A,$80,$9A,$00,$95,$80,$85,$BF,$80,$8A,$BF,$8A,$00
    fcb $B5,$BA,$FF,$FA,$80,$95,$CA,$C5,$C9,$07,$7C,$9F,$9F,$17,$D8,$9F
    fcb $80,$17,$DF,$07,$C6,$1D,$17,$9C,$9A,$07,$CD,$17,$EE,$17,$58,$9A
    fcb $9F,$9A,$43,$0F,$59,$0F,$AB,$8A,$80,$BF,$BA,$07,$ED,$B5,$04,$80
    fcb $85,$1F,$E5,$80,$F5,$80,$9A,$FF,$BD,$27,$31,$9A,$0F,$43,$0F,$62
    fcb $07,$92,$1F,$C9,$80,$07,$28,$5A,$80,$0F,$2F,$BF,$0F,$E9,$17,$F7
    fcb $80,$07,$FB,$01,$00,$01,$03,$04,$05,$0D,$0F,$13,$13,$C7,$2F,$C7
    fcb $07,$D9,$2F,$2A,$04,$80,$01,$07,$FC,$0F,$FF,$03,$57,$DA,$16,$D7
    fcb $9F,$BF,$BF,$C5,$C5,$C5,$7D,$0F,$52,$CA,$0F,$46,$17,$F6,$07,$96
    fcb $1F,$5A,$2F,$BF,$80,$FB,$07,$29,$07,$D3,$9F,$07,$0C,$0F,$C9,$0F
    fcb $45,$0F,$F8,$0F,$75,$BF,$07,$D4,$0E,$F6,$1E,$F5,$07,$B0,$07,$57
    fcb $07,$3E,$85,$07,$2E,$14,$85,$B5,$0E,$E8,$80,$0F,$F7,$BA,$8A,$F5
    fcb $30,$F5,$F5,$FF,$FF,$06,$DF,$CE,$54,$BA,$BA,$FF,$07,$14,$16,$53
    fcb $16,$4C,$FE,$54,$FE,$54,$2E,$54,$0F,$FD,$56,$54,$34,$CF,$CA,$7E
    fcb $54,$95,$FE,$54,$7E,$54,$C5,$80,$E4,$9A,$CF,$3E,$54,$BA,$B5,$7E
    fcb $54,$0F,$32,$16,$54,$FA,$BA,$07,$26,$BF,$0E,$4E,$FE,$54,$FE,$54
    fcb $FE,$54,$07,$30,$35,$0E,$54,$95,$FE,$54,$B5,$5E,$54,$07,$9C,$CF
    fcb $CF,$7F,$0E,$DF,$0F,$D4,$27,$A2,$07,$91,$17,$B0,$0E,$F9,$07,$EE
    fcb $9A,$35,$07,$2F,$B5,$0F,$34,$80,$E4,$A8,$2F,$EB,$09,$20,$1C,$20
    fcb $09,$17,$E8,$55,$FE,$4D,$F3,$80,$8A,$8A,$AE,$8F,$3D,$EF,$1C,$45
    fcb $1F,$A6,$C5,$07,$12,$8F,$26,$8F,$FF,$45,$CA,$0D,$CD,$2F,$EE,$1F
    fcb $CD,$1F,$E3,$27,$F5,$14,$E5,$16,$54,$85,$16,$6C,$B5,$07,$44,$C5
    fcb $9A,$9A,$CA,$0E,$16,$7B,$04,$47,$04,$BD,$BF,$1C,$A8,$0E,$EB,$0E
    fcb $BC,$17,$18,$BF,$F7,$2C,$A8,$06,$1A,$0C,$A8,$80,$9E,$54,$37,$EB
    fcb $2F,$E9,$B7,$FF,$06,$95,$87,$F6,$2F,$FF,$85,$85,$8A,$8F,$8F,$EF
    fcb $2F,$31,$1F,$F9,$4C,$ED,$2F,$FF,$9F,$3F,$FF,$0E,$ED,$0C,$E5,$63
    fcb $3E,$8B,$06,$54,$C5,$CA,$CA,$FE,$54,$07,$FD,$B5,$FE,$80,$E4,$A8
    fcb $FE,$54,$37,$FF,$2E,$54,$2E,$77,$A6,$54,$36,$53,$F5,$EE,$54,$80
    fcb $EE,$54,$B5,$86,$54,$2C,$A8,$05,$40,$0C,$A8,$BF,$FE,$54,$E6,$54
    fcb $CF,$FF,$46,$54,$5F,$FF,$CE,$54,$B5,$96,$54
data_color:
    fcb $00,$01,$FF,$01,$FD,$B7,$0B,$24,$CD,$00,$0B,$24,$FF,$01,$FB,$05
    fcb $8F,$02,$00,$08,$BF,$FD,$A7,$28,$28,$CD,$2B,$12,$2D,$0F,$FD,$28
    fcb $28,$0F,$EB,$0E,$04,$10,$00,$BF,$FD,$96,$0B,$28,$28,$24,$CB,$1C
    fcb $0B,$C1,$67,$FC,$07,$EB,$07,$DD,$04,$0C,$08,$00,$01,$BA,$FB,$04
    fcb $2C,$08,$01,$B5,$28,$FB,$04,$4C,$17,$F4,$6C,$17,$F4,$8D,$06,$40
    fcb $08,$BF,$FB,$05,$8D,$02,$0F,$FA,$91,$25,$0F,$FA,$06,$17,$EE,$07
    fcb $8C,$0F,$DC,$07,$AC,$29,$0F,$DC,$07,$CC,$17,$F4,$EC,$07,$F4,$FD
    fcb $96,$30,$2B,$C1,$2D,$CB,$87,$FC,$07,$9D,$03,$8B,$22,$0A,$07,$D9
    fcb $03,$AB,$0A,$07,$CD,$03,$CB,$1D,$17,$F4,$EB,$0F,$F4,$07,$85,$0F
    fcb $A3,$0C,$02,$10,$95,$07,$FA,$12,$0F,$FA,$07,$17,$EE,$08,$0B,$0F
    fcb $DC,$A4,$08,$2B,$0F,$DC,$08,$4B,$17,$F4,$6B,$07,$F4,$C0,$FD,$85
    fcb $0B,$C3,$24,$C9,$C7,$FC,$0F,$95,$A4,$0A,$0C,$0F,$A1,$2A,$0C,$0F
    fcb $95,$4A,$17,$F4,$12,$6A,$17,$F4,$8B,$0A,$07,$A7,$04,$8B,$02,$2A
    fcb $18,$07,$FA,$93,$0F,$FA,$07,$17,$EE,$08,$8A,$49,$0F,$DC,$08,$AA
    fcb $0F,$DC,$08,$CA,$17,$F4,$EA,$81,$07,$F4,$FD,$75,$2B,$C3,$2D,$C9
    fcb $FF,$FC,$11,$0F,$22,$02,$89,$0E,$07,$C9,$02,$A9,$0E,$E9,$07,$BD
    fcb $02,$C9,$17,$F4,$E9,$0F,$F4,$07,$75,$0F,$8D,$A8,$0A,$02,$20,$07
    fcb $FA,$14,$0F,$FA,$08,$17,$EE,$24,$09,$09,$0F,$DC,$09,$29,$0F,$DC
    fcb $09,$49,$05,$17,$F4,$69,$07,$F4,$FD,$64,$0B,$C5,$24,$4E,$C7,$FF
    fcb $FC,$37,$FC,$0F,$85,$08,$10,$0F,$91,$28,$2A,$10,$0F,$85,$48,$17
    fcb $F4,$68,$17,$F4,$89,$0E,$A1,$07,$97,$03,$89,$02,$28,$07,$FA,$95
    fcb $0F,$FA,$92,$08,$17,$EE,$09,$88,$0F,$DC,$09,$A8,$0F,$DC,$14,$09
    fcb $C8,$17,$F4,$E8,$07,$F4,$FD,$54,$2B,$38,$C5,$2D,$C7,$FF,$FC,$77
    fcb $FC,$07,$7D,$01,$87,$22,$12,$07,$B9,$01,$A7,$12,$07,$AD,$01,$C7
    fcb $1D,$17,$F4,$E7,$0F,$F4,$07,$65,$0F,$7D,$08,$02,$30,$95,$07,$FA
    fcb $16,$0F,$FA,$09,$17,$EE,$0A,$07,$0F,$DC,$A4,$0A,$27,$0F,$DC,$0A
    fcb $47,$17,$F4,$67,$07,$F4,$C0,$FD,$43,$0B,$C7,$24,$C5,$FF,$FC,$B7
    fcb $FC,$49,$0F,$75,$06,$14,$0F,$81,$26,$14,$0F,$75,$46,$25,$17,$F4
    fcb $66,$17,$F4,$87,$12,$07,$87,$02,$87,$54,$02,$38,$07,$FA,$97,$0F
    fcb $FA,$09,$17,$EE,$0A,$92,$86,$0F,$DC,$0A,$A6,$0F,$DC,$0A,$C6,$17
    fcb $F4,$82,$E6,$07,$F4,$F2,$2B,$C7,$2D,$C5,$FF,$FC,$71,$F7,$FC,$FF
    fcb $FF,$00,$FF,$FF,$FF,$FF,$C7,$FF,$01,$10,$FB,$00,$85,$16,$07,$49
    fcb $00,$A5,$16,$E9,$07,$3D,$00,$C5,$17,$F4,$E5,$0F,$F4,$06,$F5,$0F
    fcb $0D,$A8,$06,$02,$40,$07,$FA,$18,$0F,$FA,$0A,$17,$EE,$24,$0B,$05
    fcb $0F,$DC,$0B,$25,$0F,$DC,$0B,$45,$05,$17,$F4,$65,$07,$F4,$E1,$0B
    fcb $C9,$24,$C3,$8F,$FF,$FC,$FF,$FC,$27,$FC,$06,$73,$00,$04,$18,$0F
    fcb $72,$54,$24,$18,$0F,$66,$44,$17,$F4,$64,$17,$F4,$85,$42,$16,$07
    fcb $78,$01,$85,$02,$48,$07,$FA,$99,$25,$0F,$FA,$0A,$17,$EE,$0B,$84
    fcb $0F,$DC,$0B,$A4,$29,$0F,$DC,$0B,$C4,$17,$F4,$E4,$07,$F4,$D1,$2B
    fcb $78,$C9,$2D,$C3,$FF,$FC,$FF,$FC,$67,$FC,$0F,$5E,$03,$52,$1A,$0F
    fcb $6A,$23,$1A,$0F,$6A,$43,$17,$F4,$63,$11,$17,$F4,$84,$18,$04,$07
    fcb $64,$04,$02,$50,$25,$07,$FA,$1A,$0F,$FA,$0B,$04,$0F,$EE,$0B,$83
    fcb $49,$0F,$DC,$0B,$A3,$0F,$DC,$0B,$C3,$17,$F4,$E3,$C1,$07,$F4,$D0
    fcb $0B,$CB,$24,$C1,$FF,$FC,$FF,$FC,$03,$67,$FC,$0F,$5E,$83,$02,$58
    fcb $BF,$FB,$00,$02,$9B,$07,$FA,$C0,$28,$CB,$28,$C1,$2B,$7C,$CB,$2D
    fcb $FF,$FC,$FF,$FC,$77,$FC,$07,$A4,$0F,$92,$82,$15,$17,$92,$9C,$07
    fcb $FA,$0B,$07,$EE,$24,$0B,$CD,$AF,$FF,$FD,$E7,$FD,$0F,$B9,$0F,$A6
    fcb $81,$17,$A6,$9D,$07,$FA,$C0,$28,$CD,$28,$2B,$CD,$2D,$FF,$FD,$D7
    fcb $FD,$09,$07,$BB,$FF,$01,$0F,$B6,$C5,$2C,$0C,$C5,$92,$2D,$5F,$FA
    fcb $26,$09,$3F,$FA,$25,$08,$0F,$FA,$04,$00,$00,$07,$FA,$C4,$2F,$00
    fcb $00,$23,$42,$C4,$07,$F8,$2C,$00,$00,$0C,$0F,$F8,$25,$48,$00,$00
    fcb $08,$07,$F8,$C3,$2E,$0C,$B7,$22,$50,$C3,$2D,$27,$1E,$07,$FF,$1D
    fcb $0F,$F3,$0A,$31,$0F,$F6,$21,$2B,$C3,$07,$D6,$07,$D4,$C3,$2D,$F5
    fcb $9F,$F6,$26,$0F,$F6,$09,$FF,$F6,$1C,$56,$9F,$F6,$0F,$38,$86,$FF
    fcb $FC,$19,$BC,$00,$D6,$00,$00,$CD,$17,$FD,$9A,$CC,$0F,$21,$CB,$17
    fcb $FB,$07,$2F,$22,$CB,$0F,$1A,$52,$CB,$07,$7B,$09,$CB,$0F,$D8,$CA
    fcb $1F,$1B,$C9,$5F,$07,$0C,$0F,$0A,$17,$15,$1F,$BE,$17,$15,$C4,$1F
    fcb $F4,$C9,$C9,$57,$F9,$C8,$2F,$1F,$F8,$23,$C7,$C7,$F7,$16,$F1,$E3
    fcb $07,$95,$7F,$F7,$FF,$01,$D5,$17,$7C,$3F,$FB,$17,$72,$03,$17,$FB
    fcb $0E,$85,$CB,$00,$C1,$00,$CA,$2F,$51,$07,$FB,$23,$C9,$2C,$07,$FA
    fcb $0C,$07,$64,$C1,$00,$00,$08,$C8,$2E,$00,$C3,$00,$22,$D4,$C7,$1D
    fcb $07,$FA,$0A,$07,$B5,$C3,$17,$AF,$3F,$FA,$8A,$26,$07,$FA,$09,$87
    fcb $FA,$00,$C5,$00,$2F,$FC,$5F,$07,$88,$07,$B7,$0F,$A2,$47,$9E,$1F
    fcb $FA,$2E,$07,$FA,$22,$65,$27,$92,$26,$07,$FA,$09,$C9,$07,$C3,$27
    fcb $8E,$25,$4D,$07,$FA,$08,$4F,$B8,$0F,$FC,$C6,$2F,$07,$FB,$23,$2A
    fcb $C5,$7F,$FA,$2C,$07,$FA,$0C,$4F,$FA,$FF,$01,$7E,$D4,$1F,$A8,$4F
    fcb $FA,$1F,$9C,$1F,$FA,$17,$22,$17,$90,$2F,$4D,$07,$FB,$23,$27,$30
    fcb $17,$8A,$C6,$2E,$07,$BE,$22,$94,$C5,$1D,$07,$FA,$0A,$7F,$A6,$C5
    fcb $26,$07,$FA,$FE,$09,$87,$FA,$47,$56,$07,$82,$07,$B7,$0F,$A2,$47
    fcb $9E,$1F,$FA,$AF,$1F,$22,$4E,$C2,$0F,$28,$1F,$8E,$25,$07,$FA,$08
    fcb $5F,$0E,$84,$C7,$00,$04,$D8,$C7,$00,$23,$C3,$7F,$FA,$DA,$2C,$07
    fcb $FA,$0C,$47,$FA,$07,$0C,$D3,$DE,$5E,$36,$AC,$26,$C6,$4E,$CA,$17
    fcb $8A,$C4,$2E,$07,$BE,$22,$C3,$DA,$1D,$07,$FA,$0A,$7F,$A6,$04,$C2
    fcb $C7,$04,$C3,$7F,$FA,$FF,$2F,$1C,$07,$FC,$07,$82,$AE,$56,$1F,$22
    fcb $4E,$C2,$0F,$28,$1F,$8E,$9A,$25,$07,$FA,$08,$4F,$B8,$0F,$FC,$C2
    fcb $2F,$07,$FB,$D4,$23,$C1,$7F,$FA,$2C,$07,$FA,$0C,$4F,$FA,$2F,$8A
    fcb $A8,$C0,$90,$C3,$B7,$88,$C7,$07,$8A,$C7,$57,$8C,$66,$C9,$FF,$8E
    fcb $37,$8E,$CB,$0C,$27,$FC,$07,$94,$E5,$00,$90,$E1,$06,$FF,$01,$FD
    fcb $49,$06,$84,$FD,$3B,$0F,$F8,$85,$06,$F3,$0D,$07,$F9,$40,$BA,$0D
    fcb $CB,$02,$FF,$FF,$1C,$00,$FD,$20,$89,$B2,$FD,$3D,$02,$07,$EB,$67
    fcb $90,$04,$E0,$B2,$07,$F9,$45,$06,$E0,$90,$FF,$20,$01,$E7,$90,$DB
    fcb $06,$0F,$FA,$FD,$3B,$42,$A6,$07,$EC,$64,$A6,$E2,$0E,$07,$F9,$88
    fcb $08,$0E,$EB,$68,$07,$F9,$B5,$68,$E2,$66,$11,$07,$F9,$A8,$06,$EF
    fcb $0F,$F9,$6B,$02,$FD,$42,$3C,$0F,$A5,$47,$06,$E2,$02,$17,$F9,$DD
    fcb $21,$07,$C1,$FD,$66,$90,$C1,$0F,$B3,$69,$B2,$88,$FD,$3B,$15,$07
    fcb $F8,$A5,$15,$ED,$0F,$C6,$84,$A7,$7D,$17,$BF,$8B,$15,$DA,$7D,$07
    fcb $F9,$88,$86,$06,$C3,$0F,$E4,$65,$90,$DF,$07,$C0,$50,$E9,$73,$F9
    fcb $90,$0F,$FA,$DC,$07,$F4,$D7,$94,$73,$EE,$17,$FA,$CB,$07,$8B,$E4
    fcb $0E,$0F,$E2,$20,$FD,$46,$06,$E0,$73,$07,$F9,$68,$73,$84,$DF,$B8
    fcb $07,$F9,$89,$B8,$FD,$3C,$0F,$C5,$88,$C6,$15,$CF,$0F,$B0,$D7,$68
    fcb $C1,$0F,$F9,$48,$B9,$0E,$DF,$1F,$F9,$DD,$63,$07,$F9,$B8,$44,$0E
    fcb $DE,$0F,$F9,$84,$B3,$F2,$0F,$45,$69,$08,$03,$D9,$B3,$0F,$69,$98
    fcb $C1,$03,$FF,$00,$01,$E8,$90,$FD,$3C,$98,$FF,$01,$48,$E6,$90,$C0
    fcb $07,$8D,$E5,$99,$17,$FB,$D0,$91,$07,$DA,$F7,$0E,$F0,$0F,$3D,$6A
    fcb $02,$0F,$04,$20,$FD,$87,$06,$FD,$3D,$0F,$9B,$B7,$B2,$12,$CC,$1F
    fcb $F9,$DF,$64,$07,$F9,$D6,$13,$C0,$21,$0F,$F9,$CA,$0E,$CA,$13,$0F
    fcb $94,$3F,$CF,$11,$16,$E7,$75,$EF,$3F,$07,$F9,$76,$0E,$D0,$80,$75
    fcb $FF,$01,$F9,$0E,$FD,$3B,$07,$EB,$08,$F6,$0F,$C1,$17,$FA,$C0,$0F
    fcb $FF,$01,$90,$F8,$0F,$EF,$03,$0F,$A7,$03,$DE,$0F,$B6,$90,$8A,$15
    fcb $EE,$94,$0E,$7B,$94,$CD,$0F,$C4,$48,$C9,$0E,$CA,$0F,$4A,$B4,$A6
    fcb $17,$43,$7A,$24,$B2,$F8,$0E,$8F,$79,$15,$0E,$C2,$49,$A2,$42,$EE
    fcb $07,$D0,$F5,$90,$D1,$A2,$0F,$FA,$D0,$42,$A3,$07,$ED,$48,$A3,$DD
    fcb $A0,$0E,$54,$A0,$11,$17,$88,$78,$0E,$CB,$0F,$EB,$85,$A3,$F1,$21
    fcb $0F,$81,$B8,$3F,$E0,$12,$0E,$F2,$1B,$C1,$21,$0F,$F9,$D5,$18,$C0
    fcb $1B,$0E,$8D,$05,$EC,$42,$18,$07,$F9,$7B,$15,$EA,$05,$07,$F9,$4A
    fcb $84,$0F,$EF,$07,$AE,$F4,$06,$D3,$0F,$0F,$FA,$42,$C0,$07,$C3,$F6
    fcb $A3,$EC,$99,$0E,$7B,$99,$84,$D2,$BA,$0F,$88,$BA,$FD,$3B,$7C,$0E
    fcb $1D,$44,$7C,$D1,$0E,$FD,$B7,$BB,$CF,$0F,$F9,$86,$88,$A3,$EF,$BB
    fcb $07,$F9,$77,$06,$CD,$0F,$92,$84,$47,$A3,$0E,$62,$E4,$9C,$E0,$A3
    fcb $0F,$FA,$24,$C1,$A1,$05,$D9,$A1,$CF,$07,$F4,$E8,$A0,$42,$CE,$07
    fcb $FA,$E6,$A0,$C0,$A0,$0F,$FA,$CF,$89,$07,$6E,$F7,$3F,$1D,$E5,$75
    fcb $06,$C3,$0E,$4A,$08,$76,$3F,$C2,$0F,$F9,$74,$40,$C0,$3F,$49,$17
    fcb $F9,$C2,$11,$0F,$3D,$11,$D0,$0F,$87,$8A,$48,$BA,$F9,$AF,$07,$F9
    fcb $C4,$40,$0F,$FA,$B6,$48,$15,$CC,$40,$17,$F9,$CF,$9E,$07,$F9,$C7
    fcb $88,$9E,$C1,$9C,$07,$F9,$C8,$3F,$C0,$1F,$F9,$02,$B5,$0E,$CB,$B5
    fcb $EC,$31,$33,$CD,$57,$02,$59,$07,$F5,$F7,$31,$33,$CA,$4A,$C1,$10
    fcb $57,$59,$CA,$35,$07,$F3,$FF,$C4,$4A,$10,$51,$CD,$35,$39,$0F,$F6
    fcb $C5,$47,$CE,$42,$32,$1F,$F8,$53,$CD,$32,$3B,$0F,$F6,$C6,$08,$4B
    fcb $CE,$36,$1F,$F8,$4E,$CD,$36,$38,$41,$0F,$F6,$C7,$4E,$50,$CD,$38
    fcb $17,$D2,$C8,$08,$4C,$CE,$37,$1F,$F8,$55,$CD,$37,$3D,$21,$0F,$F6
    fcb $C9,$49,$CE,$34,$1F,$F8,$52,$CD,$84,$34,$3A,$0F,$F6,$CA,$45,$CE
    fcb $30,$1F,$F8,$10,$54,$CD,$30,$3C,$0F,$F6,$CB,$54,$CE,$00,$3C,$D5
    fcb $B2,$CE,$40,$CE,$A6,$CE,$01,$0C,$F5,$FF,$F2,$B2,$04,$CD,$40,$06
    fcb $30,$CD,$A6,$1A,$CD,$07,$F1,$0F,$EF,$F4,$05,$20,$CE,$15,$CE,$1C
    fcb $CE,$0D,$D5,$FF,$F3,$08,$7D,$DE,$60,$0F,$F8,$F5,$03,$CE,$11,$10
    fcb $CE,$17,$CE,$12,$17,$EC,$00,$DE,$00,$01,$0F,$F8,$F6,$05,$01,$03
    fcb $05,$02,$01,$00,$05,$C8,$04,$14,$07,$04,$19,$0E,$00,$15,$C9,$02
    fcb $10,$C0,$16,$0F,$15,$00,$C8,$1B,$12,$18,$1B,$13,$0D,$13,$0F,$24
    fcb $54,$FF,$FF,$FF,$FF,$6F,$FF,$01,$D2,$2C,$C7,$44,$0C,$C5,$2F,$FC
    fcb $26,$C7,$09,$17,$FC,$25,$00,$C7,$08,$C5,$00,$C7,$00,$C4,$2F,$01
    fcb $07,$FB,$23,$C3,$2C,$C9,$0C,$C3,$25,$00,$C9,$08,$C2,$2E,$00,$C9
    fcb $00,$22,$00,$C1,$1D,$CB,$0A,$C1,$2C,$CB,$0C,$11,$37,$FC,$26,$CB
    fcb $09,$3F,$FC,$C0,$04,$05,$02,$03,$27,$34,$C0,$09,$C1,$00,$C0,$06
    fcb $24,$15,$11,$27,$2D,$C0,$00,$07,$F1,$1A,$1C,$8C,$17,$C0,$1F,$25
    fcb $0F,$F1,$C1,$13,$12,$27,$1F,$7A,$C0,$06,$FA,$D2,$07,$94,$0F,$8B
    fcb $47,$87,$1F,$FA,$2E,$11,$07,$FA,$22,$C3,$2C,$07,$FA,$0C,$C3,$26
    fcb $59,$07,$FA,$09,$C3,$07,$78,$27,$73,$25,$07,$FA,$08,$90,$C1,$00
    fcb $CB,$00,$4F,$FC,$C0,$2A,$07,$FB,$2A,$20,$67,$FB,$24,$07,$FB,$0B
    fcb $3F,$FB,$FF,$01,$5E,$D1,$1F,$AE,$4F,$FA,$1F,$A2,$1F,$FA,$25,$07
    fcb $FA,$08,$45,$17,$96,$2F,$07,$FB,$23,$C1,$2C,$07,$FA,$0C,$69,$1F
    fcb $90,$C0,$29,$07,$BE,$1F,$67,$AF,$BF,$FB,$CD,$FF,$27,$FD,$07,$8D
    fcb $07,$C2,$0F,$AD,$47,$A9,$1F,$FA,$1F,$33,$1F,$9D,$DA,$26,$07,$FA
    fcb $09,$17,$39,$47,$99,$CD,$97,$FD,$07,$AD,$BE,$D0,$1F,$CB,$4F,$FA
    fcb $1F,$BF,$1F,$FA,$36,$E0,$C0,$6E,$FB,$6F,$17,$C3,$9E,$CB,$6F,$21
    fcb $27,$95,$CF,$FF,$18,$0F,$D9,$FA,$00,$14,$1A,$42,$CF,$24,$C3,$91
    fcb $64,$00,$9B,$9B,$9B,$0E,$C3,$0B,$24,$C3,$20,$06,$06,$9B,$3F,$92
    fcb $17,$F6,$63,$63,$10,$65,$65,$65,$60,$07,$F6,$C2,$B2,$7D,$01,$15
    fcb $82,$C3,$0B,$FD,$FF,$C2,$00,$C0,$72,$00,$27,$FD,$00,$C4,$17,$FA
    fcb $1F,$FF,$07,$B6,$04,$40,$10,$4C,$FD,$FF,$FD,$43,$45,$51,$C4,$0F
    fcb $0F,$FB,$DF,$D3,$6F,$EB,$F7,$FA,$06,$12,$4A,$D3,$80,$4A,$47,$4B
    fcb $4F,$4D,$49,$45,$1F,$F2,$31,$8F,$DA,$FC,$C0,$D0,$57,$79,$4F,$9A
    fcb $6F,$FE,$10,$0F,$9D,$78,$C0,$47,$ED,$C1,$96,$78,$06,$CD,$FF,$FD
    fcb $C7,$FD,$FE,$10,$9D,$FF,$01,$E0,$00,$97,$FE,$0E,$9D,$FF,$D2,$FF
    fcb $B4,$0F,$B4,$C0,$6F,$FF,$01,$C0,$00,$97,$0F,$FB,$07,$F6,$0A,$C1
    fcb $0F,$F6,$C1,$07,$F6,$FF,$00,$01,$C2,$55,$0F,$F4,$C2,$0F,$EA,$C3
    fcb $0F,$F6,$C3,$0F,$F6,$C4,$55,$0F,$F6,$C4,$0F,$F6,$C5,$0F,$F6,$C5
    fcb $0F,$F6,$C6,$55,$0F,$F6,$C6,$0F,$F6,$C7,$0F,$F6,$C7,$0F,$F6,$C8
    fcb $55,$0F,$F6,$C8,$0F,$F6,$C9,$0F,$F6,$C9,$0F,$F6,$CA,$55,$0F,$F6
    fcb $CA,$0F,$F6,$CB,$0F,$F6,$CB,$0F,$F6,$CC,$55,$0F,$F6,$CC,$0F,$F6
    fcb $CD,$0F,$F6,$CD,$0F,$F6,$CE,$AC,$00,$CE,$1F,$FA,$17,$F8,$DE,$27
    fcb $F8,$EE,$27,$F8,$54,$FD,$3F,$2F,$F7,$4F,$2F,$F7,$5F,$2F,$F7,$6F
    fcb $55,$2F,$F7,$7F,$2F,$F7,$8F,$2F,$F7,$9F,$2F,$F7,$AF,$55,$2F,$F7
    fcb $BF,$2F,$F7,$CF,$2F,$F7,$DF,$2F,$F7,$EF,$AD,$2F,$F7,$FF,$37,$F7
    fcb $37,$DB,$FF,$37,$DA,$FF,$3F,$D9,$54,$FD,$40,$3F,$F5,$50,$3F,$F5
    fcb $60,$0F,$F5,$79,$21,$17,$F5,$70,$00,$CE,$6E,$17,$F7,$7F,$79,$AA
    fcb $00,$1F,$F8,$6E,$1F,$F8,$7E,$27,$F0,$7E,$27,$F0,$AA,$7D,$27,$F0
    fcb $7D,$27,$F0,$7C,$27,$F0,$7C,$27,$F0,$AA,$7B,$27,$F0,$7B,$27,$F0
    fcb $7A,$27,$F0,$7A,$27,$F0,$AA,$79,$27,$F0,$79,$27,$F0,$78,$27,$F0
    fcb $78,$27,$F0,$AA,$77,$27,$F0,$77,$27,$F0,$76,$27,$F0,$76,$27,$F0
    fcb $AA,$75,$27,$F0,$75,$27,$F0,$74,$27,$F0,$74,$27,$F0,$AA,$73,$27
    fcb $F0,$73,$27,$F0,$72,$27,$F0,$72,$27,$F0,$8A,$71,$27,$F0,$71,$27
    fcb $F0,$61,$6E,$CE,$1F,$F7,$56,$51,$07,$F7,$27,$F5,$41,$37,$F5,$F0
    fcb $37,$F6,$E0,$F5,$37,$F6,$D0,$37,$F6,$C0,$2F,$F6,$37,$D9,$37,$DA
    fcb $37,$DB,$55,$37,$DC,$B0,$2F,$F7,$A0,$2F,$F7,$90,$2F,$F7,$80,$55
    fcb $2F,$F7,$70,$2F,$F7,$60,$2F,$F7,$50,$2F,$F7,$40,$D5,$27,$F7,$EF
    fcb $27,$F8,$DF,$27,$F8,$CF,$2F,$F8,$2F,$FA,$82,$0E,$07,$E4,$9C,$7A
    fcb $CD,$06,$15,$0F,$FD,$14,$63,$13,$0F,$F2,$AD,$47,$F2,$E0,$AD,$0E
    fcb $02,$CE,$0F,$FE,$0D,$FF,$01,$E1,$43,$CE,$05,$0F,$FE,$12,$0F,$F6
    fcb $74,$CD,$43,$0F,$CD,$10,$43,$0E,$CD,$12,$07,$E8,$E2,$AA,$CE,$20
    fcb $7F,$CE,$10,$CE,$67,$0F,$F6,$0E,$CD,$80,$7F,$0E,$CD,$10,$0E,$CD
    fcb $67,$07,$E8,$06,$E3,$2F,$D0,$07,$F6,$A5,$CD,$43,$7D,$CD,$00,$43
    fcb $A4,$CD,$12,$1A,$FF,$01,$E4,$00,$A5,$0E,$CD,$7D,$0E,$CD,$A4,$0E
    fcb $B4,$CD,$1A,$07,$DA,$E5,$2F,$DA,$07,$F6,$60,$17,$DA,$05,$0F,$F4
    fcb $E6,$07,$DC,$B1,$0E,$CD,$40,$73,$08,$CD,$66,$0D,$0F,$F2,$43,$CD
    fcb $B1,$43,$8B,$17,$F2,$07,$E4,$E7,$0F,$B2,$04,$CE,$41,$17,$B3,$42
    fcb $E8,$07,$D7,$04,$0E,$CD,$41,$1F,$B3,$E9,$1B,$37,$B3,$2F,$F6,$60
    fcb $04,$05,$17,$FF,$01,$EA,$40,$66,$CE,$0F,$FE,$07,$CC,$EA,$40,$07
    fcb $B4,$17,$FD,$1A,$35,$07,$D6,$EB,$57,$33,$EC,$4F,$3D,$07,$F2,$43
    fcb $CD,$80,$7F,$43,$CD,$10,$43,$CD,$67,$07,$D6,$0A,$ED,$37,$5F,$60
    fcb $04,$3F,$A5,$CE,$7D,$CE,$16,$A4,$07,$B1,$07,$F6,$DE,$07,$F8,$FD
    fcb $E0,$FE,$14,$40,$9D,$06,$87,$E3,$16,$D0,$C9,$40,$FC,$00,$D5,$C2
    fcb $0D,$C9,$8B,$72,$CE,$81,$04,$CE,$87,$1F,$E7,$FF,$CE,$FC,$D4,$8A
    fcb $00,$CD,$8F,$62,$CD,$FC,$CB,$83,$CD,$98,$FC,$C9,$82,$0F,$D4,$0C
    fcb $AF,$00,$C8,$07,$D4,$00,$00,$C2,$00,$C8,$8B,$72,$00,$CC,$80,$FC
    fcb $C5,$81,$00,$CC,$69,$BF,$15,$D1,$02,$CD,$07,$D0,$00,$CC,$8F,$62
    fcb $00,$CC,$44,$BE,$00,$07,$E6,$CC,$00,$00,$37,$A1,$C7,$11,$0F,$CD
    fcb $C3,$0D,$C7,$07,$CD,$CD,$FC,$CA,$A0,$00,$CC,$BD,$FC,$C4,$17,$CD
    fcb $CC,$37,$CD,$20,$FC,$C2,$00,$CD,$6A,$0F,$9C,$FF,$CB,$85,$0F,$D4
    fcb $CC,$0F,$D6,$81,$00,$CD,$87,$17,$D9,$6E,$CB,$3F,$D9,$1F,$74,$17
    fcb $EA,$CA,$2F,$D7,$57,$7A,$CA,$8B,$97,$7A,$17,$47,$C4,$0F,$CF,$C6
    fcb $00,$C4,$6F,$7A,$16,$C9,$7F,$7A,$1F,$49,$C3,$0F,$CF,$C7,$0D,$C3
    fcb $2D,$57,$73,$C8,$8F,$73,$1F,$9F,$C2,$0F,$D0,$C8,$00,$2A,$C2,$6F
    fcb $6C,$C7,$BE,$E6,$C1,$0F,$CD,$C9,$0D,$5A,$C1,$6F,$6C,$C6,$87,$6C
    fcb $17,$9C,$C0,$0F,$CF,$CA,$74,$00,$C0,$57,$6C,$C5,$97,$6C,$17,$9F
    fcb $0F,$D1,$CB,$BA,$0D,$6F,$6E,$C4,$B6,$DA,$36,$82,$4F,$72,$C3,$9E
    fcb $DE,$EA,$CD,$7E,$55,$C2,$AE,$E2,$CC,$8E,$52,$0C,$8D,$0D,$FC,$1A
    fcb $43,$07,$CE,$12,$57,$75,$17,$E7,$CF,$89,$43,$00,$CC,$6B,$8D,$12
    fcb $CC,$BD,$86,$CD,$10,$FC,$C7,$FC,$C8,$0F,$A0,$C1,$00,$FC,$00,$D2
    fcb $42,$CC,$00,$8E,$71,$CC,$00,$80,$FC,$C6,$80,$CC,$00,$85,$61,$1F
    fcb $EA,$A1,$07,$D4,$CC,$00,$6B,$8D,$07,$C2,$84,$07,$FC,$86,$88,$17
    fcb $75,$07,$D5,$CD,$00,$8E,$70,$07,$D6,$40,$CE,$CD,$00,$FC,$C3,$83
    fcb $27,$EB,$D0,$A9,$07,$D6,$6C,$8D,$07,$EE,$C1,$07,$AA,$6A,$17,$21
    fcb $AA,$43,$07,$D6,$12,$17,$D6,$C6,$07,$E8,$CD,$27,$EC,$81,$07,$AD
    fcb $12,$6B,$8D,$CD,$BD,$86,$07,$E8,$AD,$27,$81,$C4,$3F,$AC,$3F,$82
    fcb $C4,$8F,$82,$C5,$8F,$82,$B6,$C5,$2F,$D6,$4F,$82,$C6,$47,$AC,$17
    fcb $82,$FF,$14,$00,$57,$17,$E7,$27,$D2,$4F,$7D,$C7,$8F,$7D,$C7,$8F
    fcb $7D,$C8,$75,$8F,$7D,$C8,$8F,$7D,$C9,$6F,$7D,$1F,$EC,$87,$82,$CA
    fcb $55,$8F,$82,$CA,$8F,$82,$CB,$8F,$82,$CB,$8F,$82,$CC,$D5,$87,$82
    fcb $CC,$97,$82,$CD,$8F,$82,$CD,$8F,$82,$0C,$D5,$0C,$00,$CD,$17,$FD
    fcb $17,$F1,$A4,$FC,$D5,$CD,$40,$8B,$72,$CE,$81,$CE,$87,$17,$F1,$FC
    fcb $C0,$D3,$8A,$CD,$8F,$62,$CD,$25,$5C,$07,$ED,$80,$E4,$A5,$CE,$40
    fcb $CE,$AC,$C7,$07,$D9,$D0,$00,$C3,$B7,$C7,$6C,$D1,$CD,$07,$D0,$74
    fcb $D1,$24,$E4,$60,$07,$9B,$02,$C6,$0F,$CD,$C4,$74,$BA,$C6,$6C,$CD
    fcb $CC,$37,$CD,$2C,$CD,$07,$02,$A4,$74,$D0,$06,$CB,$3F,$D9,$3C,$D0
    fcb $E4,$00,$DE,$00,$C4,$D1,$0F,$D4,$C6,$00,$C4,$6F,$75,$CA,$97,$75
    fcb $17,$42,$A2,$C3,$0F,$CD,$C7,$B7,$C3,$6F,$75,$C9,$77,$75,$8B,$07
    fcb $9E,$0E,$DF,$C2,$0F,$CF,$C8,$00,$C2,$57,$6E,$16,$C8,$97,$6E,$17
    fcb $9F,$C1,$0F,$D0,$C9,$B7,$C1,$2D,$6F,$6C,$C7,$97,$6C,$17,$9D,$C0
    fcb $0F,$CD,$CA,$00,$3A,$C0,$6F,$6C,$C6,$87,$6C,$17,$9C,$0F,$D0,$CB
    fcb $B7,$BD,$57,$6E,$C5,$9E,$DC,$07,$A1,$2E,$B0,$57,$72,$C4,$AE,$DE
    fcb $74,$CD,$A9,$0F,$D1,$8C,$5F,$76,$5F,$E7,$1D,$E0,$E5,$20,$0E,$CE
    fcb $0E,$CC,$43,$05,$95,$12,$8E,$04,$70,$CD,$45,$42,$C3,$43,$FC,$D1
    fcb $89,$28,$CC,$12,$77,$4D,$42,$E5,$07,$78,$CD,$AC,$A5,$07,$D4,$B7
    fcb $5D,$3F,$C4,$AC,$0D,$6A,$B7,$5D,$3F,$57,$07,$A7,$07,$FE,$07,$D3
    fcb $0D,$65,$3C,$C5,$85,$3C,$E5,$6F,$16,$BF,$05,$0E,$07,$F0,$64,$B9
    fcb $C6,$84,$B9,$1F,$A4,$C0,$D1,$07,$D0,$CB,$0D,$C0,$64,$B2,$C7,$8C
    fcb $B2,$1F,$A0,$DA,$C1,$07,$CF,$CA,$07,$FA,$67,$6F,$C8,$8F,$6F,$17
    fcb $9E,$A2,$C2,$07,$CF,$C9,$0D,$C2,$6F,$6D,$C9,$8C,$26,$AA,$CA,$84
    fcb $26,$CA,$94,$26,$CB,$8C,$26,$CB,$B6,$EA,$D9,$06,$D0,$D2,$C6,$07
    fcb $FA,$67,$7B,$CC,$B6,$E8,$06,$CE,$50,$D2,$C5,$0D,$C6,$67,$74,$CD
    fcb $BE,$E8,$C7,$61,$07,$A2,$C7,$00,$00,$CD,$07,$F5,$37,$BB,$C7,$00
    fcb $40,$FC,$D5,$C4,$0D,$C7,$8B,$72,$40,$CD,$00,$81,$CD,$00,$87,$3F
    fcb $E8,$FC,$C4,$D4,$8A,$07,$E8,$8F,$62,$CD,$25,$5F,$0F,$E6,$14,$43
    fcb $CE,$07,$FE,$C6,$07,$CE,$00,$C4,$12,$BA,$C6,$6D,$5C,$CD,$07,$CE
    fcb $75,$5C,$1F,$B3,$C5,$0F,$CD,$78,$C5,$0D,$C5,$64,$CE,$27,$08,$07
    fcb $C8,$07,$67,$C5,$8B,$54,$C7,$1F,$95,$C4,$0F,$C8,$C6,$12,$C4,$4C
    fcb $C5,$C5,$1F,$AE,$C4,$0F,$CB,$C6,$0D,$C4,$64,$BE,$1F,$E3,$A2,$C3
    fcb $0F,$C9,$C7,$0D,$C3,$6F,$5E,$CA,$97,$5E,$45,$17,$96,$C2,$0F,$CD
    fcb $C8,$12,$C2,$6C,$2C,$C9,$17,$37,$CD,$3F,$65,$17,$9C,$C1,$0F,$CF
    fcb $C9,$0D,$C1,$5D,$54,$2A,$C8,$3F,$D2,$47,$6C,$17,$9F,$C0,$0F,$D0
    fcb $CA,$34,$12,$C0,$6F,$6C,$C7,$BE,$CA,$0F,$CE,$CB,$0D,$ED,$6F,$6E
    fcb $C6,$87,$6E,$0F,$9E,$10,$34,$10,$2E,$D7,$0F,$88,$29,$04,$0E,$00
    fcb $CC,$1C,$0D,$CE,$25,$AF,$C5,$43,$99,$0D,$DF,$12,$6D,$55,$2A,$0D
    fcb $B4,$CD,$60,$5D,$B6,$55,$1C,$6E,$60,$65,$2A,$C7,$8D,$2A,$C7,$75
    fcb $2A,$FF,$5E,$00,$7F,$FF,$1C,$7C,$2F,$C2,$3D,$1D,$C8,$8C,$98,$C9
    fcb $D5,$84,$98,$C9,$94,$98,$CA,$8F,$6E,$CA,$84,$98,$4C,$6E,$55,$3F
    fcb $82,$CB,$8F,$82,$CC,$87,$82,$CC,$97,$82,$CD,$FD,$8F,$82,$CD,$8F
    fcb $82,$0D,$13,$04,$83,$0F,$FD,$17,$F1,$06,$20,$80,$CD,$8B,$72,$CE
    fcb $81,$CE,$87,$17,$F1,$85,$06,$28,$CD,$54,$91,$E6,$40,$0E,$CD,$17
    fcb $FD,$B1,$14,$F9,$C5,$1A,$0D,$0C,$F8,$FC,$8D,$E7,$14,$AA,$A9,$1C
    fcb $FC,$00,$C3,$6D,$C1,$CC,$7D,$C1,$E7,$15,$92,$A9,$1C,$FE,$0D,$C2
    fcb $55,$2F,$CB,$8D,$2F,$E6,$2F,$3A,$E1,$14,$FC,$C8,$60,$00,$C1,$FC
    fcb $97,$4F,$31,$14,$F5,$70,$C9,$1A,$0D,$C0,$FC,$93,$3F,$94,$14,$C1
    fcb $60,$8E,$00,$FC,$91,$2F,$99,$0C,$F0,$CB,$1A,$8C,$5F,$66,$CB,$77
    fcb $E3,$37,$B3,$E7,$24,$D2,$CD,$12,$5D,$E1,$27,$E8,$AB,$0C,$CE,$5D
    fcb $DE,$C8,$85,$DE,$C8,$95,$DE,$C9,$8D,$DE,$AA,$C9,$8D,$DE,$CA,$8D
    fcb $60,$CA,$8D,$60,$CB,$87,$82,$AA,$CB,$97,$82,$CC,$8F,$82,$CC,$8F
    fcb $82,$CD,$8F,$82,$96,$CD,$8F,$82,$25,$36,$CE,$65,$37,$CD,$00,$95
    fcb $36,$02,$FF,$3C,$00,$E8,$A5,$CE,$7D,$CE,$A4,$6D,$1D,$64,$1A,$0D
    fcb $64,$FD,$31,$E8,$15,$31,$1D,$62,$00,$83,$15,$62,$E5,$31,$E8,$60
    fcb $CE,$7D,$D1,$15,$9D,$AC,$60,$C1,$FD,$33,$0F,$A1,$D0,$15,$A3,$00
    fcb $0D,$70,$FB,$FD,$39,$1F,$3D,$40,$15,$BF,$67,$72,$6F,$E5,$24,$26
    fcb $2E,$00,$AA,$CD,$46,$A9,$C9,$8E,$A9,$CA,$86,$2B,$CA,$96,$2B,$AA
    fcb $CB,$8E,$2B,$CB,$8E,$2B,$CC,$8E,$2B,$CC,$8F,$82,$3A,$CD,$87,$82
    fcb $CD,$97,$82,$36,$01,$46,$02,$CD,$00,$AB,$A6,$01,$07,$ED,$E9,$0C
    fcb $BC,$73,$1E,$3D,$12,$0E,$3D,$21,$FE,$0A,$E9,$0E,$CE,$0E,$1E,$3B
    fcb $0D,$C1,$03,$FE,$0C,$07,$9E,$60,$CD,$43,$7D,$CE,$3E,$19,$16,$37
    fcb $12,$60,$4E,$09,$1F,$E5,$CD,$73,$3E,$A8,$C0,$FC,$D2,$0F,$E4,$C0
    fcb $16,$77,$CE,$26,$F6,$AA,$CB,$8E,$F6,$CC,$86,$F6,$CC,$96,$F6,$CD
    fcb $8E,$78,$5E,$CD,$8E,$78,$26,$CC,$0F,$FD,$54,$CC,$CE,$A6,$CC,$EA
    fcb $80,$A5,$0E,$CD,$04,$CE,$41,$C1,$16,$FC,$7C,$1A,$C1,$66,$CB,$7F
    fcb $E2,$3D,$19,$FC,$39,$94,$39,$EB,$20,$9C,$AD,$CD,$06,$15,$07,$FD
    fcb $C0,$00,$D0,$00,$CA,$63,$13,$07,$FA,$CE,$27,$53,$37,$E6,$80,$CD
    fcb $63,$13,$E2,$FE,$40,$00,$34,$30,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
    fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$3F,$FF
glyphs_mono:
    fcb $0B,$59,$00,$00,$01
    fcb $00,$FF,$00,$03,$0F,$3F,$C0,$C3,$CF,$80,$F0,$F3,$FC,$00,$00,$00
    fcb $03,$07,$FF,$00,$0F,$0F,$3F,$3F,$C0,$C0,$C3,$C3,$80,$CF,$F3,$F3
    fcb $F3,$FC,$FC,$FF,$17,$FF,$00,$0F,$0F,$30,$CF,$F0,$F0,$FF,$FF,$02
    fcb $00,$0F,$FF,$0C,$0F,$0F,$F0,$F0,$F3,$F2,$FF,$3F,$FF,$00,$00,$3F
    fcb $F6,$37,$F5,$FF,$A7,$0F,$FF,$00,$7F,$9F,$3F,$C0,$F7,$F9,$1F,$6F
    fcb $00,$06,$0E,$60,$79,$89,$6C,$6F,$FF,$00,$F6,$FE,$93,$0F,$1F,$1F
    fcb $6F,$76,$00,$86,$9F,$F1,$F1,$F9,$F9,$9E,$F9,$00,$01,$06,$10,$60
    fcb $61,$96,$9F,$9F,$00,$66,$67,$6E,$16,$19,$61,$91,$96,$18,$98,$99
    fcb $91,$FF,$A7,$0F,$FF,$2F,$9F,$34,$00,$CB,$F2,$F9,$6F,$0F,$09,$0A
    fcb $90,$00,$2D,$89,$9C,$9F,$8F,$F9,$FA,$63,$00,$7F,$5F,$6F,$2F,$76
    fcb $D2,$6F,$F5,$00,$F6,$F6,$F6,$99,$89,$75,$76,$57,$00,$07,$66,$60
    fcb $6F,$7F,$99,$82,$9A,$00,$65,$66,$25,$65,$62,$7D,$66,$66,$43,$FF
    fcb $A7,$3F,$A7,$1F,$0F,$08,$09,$17,$A7,$EF,$60,$F9,$F9,$63,$1F,$6F
    fcb $17,$A7,$07,$A8,$F7,$00,$99,$E9,$16,$16,$61,$01,$66,$60,$00,$7F
    fcb $9F,$89,$62,$99,$19,$66,$26,$20,$66,$72,$9D,$76,$76,$47,$A7,$3F
    fcb $FC,$00,$FF,$33,$C0,$F3,$FF,$C3,$FF,$00,$00,$FF,$CC,$FF,$0F,$FF
    fcb $FF,$03,$33,$23,$07,$F6,$07,$E1,$C0,$CF,$F3,$27,$4E,$6F,$08,$00
    fcb $09,$F0,$2B,$89,$FC,$FF,$8F,$FF,$00,$F9,$03,$7F,$6F,$1F,$4F,$76
    fcb $D4,$00,$0F,$F6,$F1,$F0,$F7,$9E,$89,$76,$00,$76,$67,$67,$61,$06
    fcb $4F,$EF,$BF,$00,$12,$F9,$6B,$16,$46,$06,$44,$ED,$8C,$40,$41,$FF
    fcb $A7,$37,$A7,$F6,$6F,$6F,$06,$F5,$04,$2B,$86,$2E,$F5,$5F,$4F,$79
    fcb $D4,$6F,$20,$F5,$F7,$F6,$F6,$9A,$0E,$F5,$67,$65,$00,$66,$6F,$6F
    fcb $99,$92,$9A,$6B,$56,$C0,$45,$65,$64,$6D,$66,$65,$FF,$A7,$0F,$A7
    fcb $40,$7F,$6F,$34,$CB,$F7,$F6,$0E,$43,$90,$00,$79,$F6,$9C,$9F,$FF
    fcb $F9,$FE,$63,$02,$0F,$06,$F4,$09,$86,$6F,$F1,$F7,$F6,$00,$F9,$69
    fcb $F6,$01,$09,$10,$60,$96,$00,$66,$9F,$9F,$69,$67,$9E,$1B,$69,$C0
    fcb $61,$61,$96,$98,$96,$96,$FF,$A7,$0F,$A7,$03,$FD,$91,$75,$91
data_mono:
    fcb $00,$01,$DF,$16,$0E,$05,$12,$05,$10,$05,$17,$FE,$09,$0F,$F6,$0A
    fcb $04,$05,$18,$05,$E0,$22,$05,$1B,$05,$21,$07,$F0,$07,$F6,$07,$F0
    fcb $80,$06,$05,$25,$05,$09,$24,$02,$07,$F0,$01,$07,$F6,$1F,$15,$17
    fcb $19,$17,$11,$17,$CA,$1D,$07,$FC,$11,$0F,$F6,$FD,$83,$17,$C6,$07
    fcb $C0,$28,$16,$0E,$C5,$07,$F7,$09,$07,$C3,$21,$0A,$10,$04,$C5,$05
    fcb $1C,$07,$F5,$25,$24,$02,$09,$07,$F5,$17,$0F,$17,$D3,$11,$1F,$15
    fcb $FF,$0F,$FF,$90,$FF,$90,$FF,$90,$37,$90,$D7,$3A,$FF,$01,$50,$FD
    fcb $FF,$F5,$48,$1F,$FA,$4D,$0F,$F9,$F6,$4A,$56,$1F,$FA,$4C,$0F,$F9
    fcb $F7,$55,$1F,$FA,$39,$29,$0F,$F9,$F8,$46,$1F,$FA,$42,$0F,$F9,$F9
    fcb $42,$22,$3C,$0F,$F9,$FD,$3B,$53,$27,$F9,$C8,$41,$91,$17,$F7,$45
    fcb $41,$3B,$17,$F8,$46,$52,$27,$F9,$51,$17,$B8,$FD,$47,$58,$27,$F9
    fcb $3F,$17,$F8,$48,$CA,$4B,$27,$F9,$2D,$17,$F8,$49,$49,$27,$F9,$17
    fcb $71,$90,$FD,$4A,$3A,$2C,$17,$F8,$4B,$51,$27,$F9,$08,$C6,$0B,$0D
    fcb $37,$FF,$0C,$C3,$04,$C9,$50,$0A,$C3,$14,$20,$37,$FF,$1E,$17,$DB
    fcb $53,$11,$57,$DD,$28,$C9,$33,$7F,$DD,$63,$28,$34,$08,$C7,$2B,$33
    fcb $17,$F5,$64,$50,$C7,$32,$11,$27,$F7,$35,$C5,$2A,$1F,$F5,$65,$45
    fcb $C5,$22,$4F,$27,$F7,$03,$C3,$08,$1F,$F5,$66,$2E,$44,$C3,$30,$27
    fcb $F7,$27,$C1,$37,$1F,$F5,$67,$48,$44,$C1,$2F,$27,$F7,$26,$36,$1F
    fcb $F6,$68,$40,$31,$4E,$FF,$01,$FE,$10,$0F,$F5,$58,$41,$17,$F5,$20
    fcb $01,$FF,$01,$CF,$07,$EF,$CA,$16,$00,$0F,$FF,$57,$FA,$13,$0F,$FA
    fcb $FF,$01,$E6,$53,$17,$F8,$0F,$FF,$C6,$22,$37,$F6,$00,$7F,$F6,$FF
    fcb $B4,$01,$E3,$27,$F6,$C8,$A7,$F8,$07,$DD,$DF,$2F,$F5,$EA,$C7,$6F
    fcb $F7,$C8,$5F,$DC,$CB,$67,$FB,$07,$5D,$07,$3F,$52,$60,$17,$50,$FD
    fcb $70,$0F,$3E,$40,$1F,$ED,$C0,$D5,$1F,$ED,$D0,$07,$F2,$C9,$07,$D7
    fcb $CC,$47,$FC,$07,$E9,$C6,$E8,$7F,$29,$27,$9A,$FD,$E5,$07,$17,$F1
    fcb $4F,$FA,$AA,$1A,$27,$E5,$E3,$BF,$CA,$E3,$67,$9C,$C9,$1F,$7A,$84
    fcb $FF,$E0,$07,$F8,$DF,$01,$01,$23,$3E,$35,$24,$21,$01,$17,$E7,$FD
    fcb $51,$6F,$EA,$01,$01,$00,$29,$54,$47,$43,$4A,$3E,$57,$40,$50,$3F
    fcb $56,$3D,$38,$27,$DA,$61,$6F,$EA,$01,$14,$01,$17,$3D,$D8,$11,$0F
    fcb $DA,$FE,$10,$00,$A3,$1F,$D7,$77,$E7,$20,$00,$FF,$16,$3A,$00,$0C
    fcb $6D,$8C,$07,$CA,$0C,$77,$17,$FA,$06,$07,$CA,$0C,$8B,$72,$1A,$44
    fcb $53,$07,$C6,$2C,$59,$17,$F6,$1C,$5F,$C6,$AB,$2C,$65,$07,$D6,$E3
    fcb $2C,$2D,$C7,$2C,$34,$C7,$2C,$3B,$A2,$C7,$2C,$42,$FF,$01,$E7,$2C
    fcb $0B,$C7,$2C,$12,$8A,$C8,$24,$1A,$C7,$2C,$21,$FF,$01,$EB,$0F,$DF
    fcb $EA,$CB,$0F,$E3,$CB,$0F,$E6,$CB,$0F,$EA,$07,$5B,$1E,$38,$AA,$00
    fcb $1E,$38,$00,$0E,$38,$00,$1E,$38,$00,$1E,$38,$14,$00,$C2,$07,$A3
    fcb $CC,$07,$B2,$CC,$05,$1C,$60,$05,$CC,$17,$0F,$17,$0E,$89,$17,$90
    fcb $CA,$5B,$07,$FC,$0F,$FA,$1C,$0F,$FA,$07,$E7,$11,$0F,$E5,$E6,$A2
    fcb $09,$07,$E4,$13,$CA,$09,$07,$51,$22,$07,$FA,$D0,$25,$24,$03,$CA
    fcb $0F,$7E,$13,$0E,$02,$07,$37,$00,$16,$0E,$CA,$22,$05,$21,$0A,$04
    fcb $30,$CA,$25,$24,$02,$07,$FA,$07,$E5,$1F,$15,$55,$07,$E5,$EA,$07
    fcb $E7,$CC,$07,$E9,$CC,$07,$EB,$CC,$ED,$07,$ED,$C2,$1F,$7A,$0E,$38
    fcb $00,$05,$7F,$4C,$5C,$16,$08,$03,$06,$38,$6F,$EA,$00,$00,$28,$50
    fcb $45,$2E,$00,$44,$31,$4E,$2F,$30,$4F,$32,$33,$65,$27,$DA,$61,$6F
    fcb $EA,$00,$00,$4C,$21,$07,$DA,$00,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
    fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$77,$FF
              end
    endc

; ========================================================================
; MODULE_INTRO_BANDS
; Drawing operations for curtains and title lettering.
    ifdef MODULE_INTRO_BANDS
; SG12 operations on the hidden page. U walks the intro delta stream.
PIA_FIELD      equ $FF03
intro_background    equ $035E
intro_on_vsync equ $0367
intro_fixed    equ $036D
band_height   equ $036F
band_write  equ $0370

              org $7300
              setdp $03
intro_bands:
              cmpa #$FA
              beq intro_copy_band

; $FB, two-byte displacement, width, height, value.
intro_fill:
              ldd ,u++
              adda <intro_background
              tfr d,x
              ldd ,u++
              stb <band_height
              cmpa #2
              beq intro_fill_column
              ; Each STD,Y+ has two bytes. Enter at the end of the sequence
              ; in the position corresponding to the width of the line.
              nega
              ldy #intro_end_write
              leay a,y
              sty <band_write
              lda ,u+
              tfr a,b
intro_fill_line:
              tfr x,y
              jsr [band_write]
              leax 32,x
              jsr intro_band_field
              dec <band_height
              bne intro_fill_line
              rts

intro_fill_column:
              lsrb
              lsrb
              stb <band_height
              lda ,u+
              tfr a,b
intro_fill_four:
              std ,x
              std 32,x
              std 64,x
              std 96,x
              leax 128,x
              jsr intro_band_field
              dec <band_height
              bne intro_fill_four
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
intro_end_write:
              rts

; $FA, destination line, source line, height. Copy up
; leaving intact columns 0 and 31 of the frame.
intro_copy_band:
              clr <intro_fixed      ; the scroll follows the last curtain scene
              lda ,u+
              ldb #32
              mul
              adda <intro_background
              tfr d,x
              leax 1,x
              lda ,u+
              ldb #32
              mul
              adda <intro_background
              tfr d,y
              leay 1,y
              lda ,u+
              sta <band_height
intro_copy_line:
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
              bsr intro_band_field
              dec <band_height
              bne intro_copy_line
              rts
intro_band_field:
              tst PIA_FIELD
              bmi intro_band_vsync
              rts
intro_band_vsync:
              pshs a,b,x,y,u
              jsr [intro_on_vsync]
              puls a,b,x,y,u,pc
              end
    endc

; ========================================================================
; MODULE_GAME
; SG24 engine and records for all 314 rooms.
    ifdef MODULE_GAME
; SPDX-FileCopyrightText: Murilo Saraiva de Queiroz
; SPDX-License-Identifier: GPL-3.0-only
; Original game by Tadeu Curinga da Silva. See LICENCA.md for credits and license scope.
; SG24 viewer using the room records in tabela_salas.asm.
; Fixed upper terrain and compiled creature frames. Entry point at $4000.
; Assemble with lwasm --6809 --format=raw --output=visualizador.bin visualizador_salas_custom_animadas.asm

; SG24 viewer. CLOADM / EXEC.
; QUADROS_SG24 selects an indexed package in place of the test records.
PAGE_A       equ $0400
PAGE_B       equ $2400
END_A          equ $1C00
END_B          equ $3C00
wave_sg24_even  equ END_B
wave_sg24_odd equ wave_sg24_even+64
PIA_FIELD_FLAG      equ $FF03
VDG_MODE_SETTING       equ $FF22
SIZE_ROOM   equ 10
HEIGHT_FLOOR_UPPER equ 4
ROOMS          equ 313
KID_MENU       equ $801E
KID_EFFECT     equ $8021
KID_EFFECTS_FIELD equ $801B
KID_COMMAND_DEMO equ $8024
KID_SHAPE_VINE equ $8027
KID_ADVANCE_VINE equ $802A
KID_FRAME_CROCODILE equ $802D
KID_ENEMIES_INVALIDATE equ $8030
KID_ENEMIES_PREPARE equ $8033
KID_ENEMIES_ADVANCE equ $8036
KID_ENEMIES_DRAW equ $8039
KID_ENEMIES_RESTORE equ $803C
KID_ENEMIES_COLLISION equ $803F
KID_CLOCK_START equ $8042
KID_SPIDER_STEP equ $8045
KID_MOJARRA equ $8048
KID_JOYSTICK_AXES equ $8057
KID_MENU_EVENT equ $805A
KID_DRAW_SWIM equ $805D
KID_ROTATE_FLOOR equ $8060
KID_FLASHING_FLOOR equ $8063
KID_POINTS_DEMO equ $8066
KID_FINAL      equ $8069
KID_SCENERY    equ $806C
KID_CRUSHERS_COLLISION equ $806F
KID_LAKE_INTEGER equ $8072
KID_CHEAT_EXIT equ $8075
KID_PREPARE_EXIT equ $8078
KID_FINISH_EXIT equ $807B
KID_FPS_FRAME equ $807E
KID_CADENCE_ZX81 equ $8081
KID_FPS_WAIT equ $8084
KID_KEYBOARD_GAME equ $8087
KID_FLOOR_COLUMN equ $808A
KID_COPY_TEXT equ $808D
KID_ANIMALS_DRAW equ $8090
KID_SPIDER_DRAW_THREAD equ $8093
; It identifies the spider for the viewers who call the generic painter.
lines_spider equ KID_ANIMALS_DRAW
lines_crocodiles_lake_sg24 equ KID_ANIMALS_DRAW
kid_fps_elapsed equ $03C3
kid_fps_pending equ $03C4
kid_fish_freed equ $03C5
kid_demo_mode  equ $0378
kid_joystick   equ $031F
kid_phase_panels equ $0357
kid_code     equ $0370
kid_menu_keyboard equ $0373
kid_menu_neutral equ $03C6
kid_entry_test equ $036E
kid_enter_state equ $036F
KID_TESTS     equ 9

              org $4000
              jmp start
              ; The menu in high RAM uses the same treasure drawing routine.
              jmp kid_paint_treasure
              jmp kid_joystick_button
              jmp read_keyboard
              jmp kid_keyboard_menu
              jmp kid_keyboard_menu_music ; $400F: instructions with audio IRQ
              jmp kid_restore_4x32 ; $4012: restoration shared with enemies

; teclado.asm
; Game input for the CoCo 1/2 keyboard.
; Call once per frame with X pointing to a status byte
; (zero at the beginning) and B with the column to restore, usually $7F.
; Returns A = keys held, B = newly pressed keys.
; Use the PIA of the keyboard initialized by Color BASIC.

KEY_SPACE   equ 1
KEY_LEFT equ 2
KEY_RIGHT  equ 4
KEY_LOWER    equ 8
KEY_UPPER     equ 16
KEY_SHIFT    equ $20
KEY_D        equ $40
KEY_I        equ $80
KEYBOARD_LINES equ $FF00
KEYBOARD_COLUMNS equ $FF02
KEYBOARD_CONTROL_COLUMNS equ $FF03

read_controls:
              pshs cc,b
              orcc #$50
              jsr KID_KEYBOARD_GAME
              bita #KEY_SHIFT
              beq controls_without_shift
              eora #KEY_SHIFT+KEY_SPACE
              ora #KEY_SPACE
controls_without_shift:
              jsr kid_joystick_button
              tst <kid_joystick
              beq store_controls
              jsr KID_JOYSTICK_AXES
store_controls:
              ldb 1,s
              stb KEYBOARD_COLUMNS
              puls cc,b
              tfr a,b
              eorb ,x
              sta ,x
              andb ,x
              rts

read_keyboard:
              ; Arrows and Space close the same line. Enable only the
              ; output of the tested column at low level.
              ; pull-ups define the level without competing with the output.
              ldb KEYBOARD_CONTROL_COLUMNS
              pshs b
              andb #$FB
              stb KEYBOARD_CONTROL_COLUMNS
              ldb KEYBOARD_COLUMNS    ; DDRB
              pshs b
              clrb
              stb KEYBOARD_COLUMNS    ; All in high impedance
              ldb 1,s
              stb KEYBOARD_CONTROL_COLUMNS
              clrb
              stb KEYBOARD_COLUMNS    ; output latch with DDRB still zeroed
              ldb 1,s
              andb #$FB
              stb KEYBOARD_CONTROL_COLUMNS
              clra
              ldb #$80
              stb KEYBOARD_COLUMNS
              nop
              nop
              ldb KEYBOARD_LINES
              bitb #$40
              bne read_space
              ora #KEY_SHIFT
read_space:
              bitb #$08
              bne read_left
              ora #KEY_SPACE
read_left:
              ldb #$20
              stb KEYBOARD_COLUMNS
              nop
              nop
              ldb KEYBOARD_LINES
              bitb #$08
              bne read_right
              ora #KEY_LEFT
read_right:
              ldb #$40
              stb KEYBOARD_COLUMNS
              nop
              nop
              ldb KEYBOARD_LINES
              bitb #$08
              bne read_lower
              ora #KEY_RIGHT
read_lower:
              ldb #$10
              stb KEYBOARD_COLUMNS
              nop
              nop
              ldb KEYBOARD_LINES
              bitb #$08
              bne read_upper
              ora #KEY_LOWER
read_upper:
              ldb #$08
              stb KEYBOARD_COLUMNS
              nop
              nop
              ldb KEYBOARD_LINES
              bitb #$08
              bne keyboard_read
              ora #KEY_UPPER
keyboard_read:
              ldb 1,s
              stb KEYBOARD_CONTROL_COLUMNS
              ldb #$7F
              stb KEYBOARD_COLUMNS
              ldb 1,s
              andb #$FB
              stb KEYBOARD_CONTROL_COLUMNS
              puls b
              stb KEYBOARD_COLUMNS
              puls b
              stb KEYBOARD_CONTROL_COLUMNS
              rts

; No low column: Lines 0 and 1 indicate only the buttons.
; Memorize the used door, and with both activated, prioritize the right.
kid_joystick_button:
              ldb #$FF
              stb KEYBOARD_COLUMNS
              ldb KEYBOARD_LINES
              comb
              andb #3
              beq kid_joystick_without_button
              stb <kid_joystick
              ora #KEY_SPACE
kid_joystick_without_button:
              rts

; Bit 5 distinguishes the physical space from the joystick button for the cheat.
kid_keyboard_menu:
              pshs cc
              orcc #$50
              bsr kid_keyboard_menu_music
              puls cc,pc
kid_keyboard_menu_music:
              ; Finish the main scan inside the field, even with audio.
              pshs cc
              orcc #$50
              jsr read_keyboard
              puls cc
              ; The remaining key readings can be stopped.
              anda #$DF          ; Shift is the jump during the match.
              bita #KEY_SPACE
              beq kid_menu_read_d
              ora #$20
kid_menu_read_d:
              ldb #$EF
              stb KEYBOARD_COLUMNS
              ldb KEYBOARD_LINES
              bitb #1
              bne kid_menu_read_i
              ora #KEY_D
kid_menu_read_i:
              ldb #$FD
              stb KEYBOARD_COLUMNS
              ldb KEYBOARD_LINES
              bitb #2
              bne kid_menu_read_button
              ora #KEY_I
kid_menu_read_button:
              tsta
              beq kid_menu_without_keyboard
              ldb #1
              stb <kid_menu_keyboard
kid_menu_without_keyboard:
              bsr kid_joystick_button
              tstb
              beq kid_menu_axes
              clr <kid_menu_keyboard
              anda #$3F           ; the buttons also lower the lines of D and I
kid_menu_axes:
              bita #30
              bne kid_menu_restore_column
              tst <kid_menu_keyboard
              bne kid_menu_restore_column
              pshs cc
              orcc #$50            ; only ADC shares DAC with IRQ
              jsr KID_JOYSTICK_AXES
              puls cc
              tst <kid_menu_neutral
              bne kid_menu_restore_column
              bita #30
              beq kid_menu_joystick_neutral
              anda #$E1          ; waits for centered axes before accepting directions
              bra kid_menu_restore_column
kid_menu_joystick_neutral:
              inc <kid_menu_neutral
kid_menu_restore_column:
              ldb #$7F
              stb KEYBOARD_COLUMNS
              rts

kid_read_enter:
              pshs cc
              orcc #$50
              ldb #$FE
              stb KEYBOARD_COLUMNS
              lda KEYBOARD_LINES
              ldb #$7F
              stb KEYBOARD_COLUMNS
              puls cc,pc


start:
              orcc #$50
              lds #$3E00           ; preserve black page above stack
              clr kid_entry_test
              clr kid_enter_state
              jsr $804E
              clr state_keys
              ldd #1
              std room
              clr visible_page
              clr phase_room
              clr phase_skull
              clr phase_lift
              jsr expand_waves
              jsr kid_new_game
              clr kid_fields
              clr kid_message
              ldd #count_rooms+1
              std limit_rooms
              ldx #PAGE_A
              ldu #END_A
              jsr clear
              jsr KID_MENU
              tst <kid_fish_freed
              beq kid_menu_exited
              lda brick_walls_fish_089
              anda #$FC
              sta brick_walls_fish_089
kid_menu_exited:
              lds #$4000
              lda #KEY_SPACE
              sta state_keys

update:
              ldx #PAGE_B
              ldu #END_B
              tst visible_page
              beq prepare_page
              ldx #PAGE_A
              ldu #END_A
prepare_page:
              jsr kid_render_frame
              jsr kid_synchronize
              tst visible_page
              bne show_a
              sta $FFCF
              inc visible_page
              bra wait_page
show_a:
              sta $FFCE
              clr visible_page
wait_page:
              ; SAM only reloads the address on the next FS. The page
              ; previous page is available for drawing after this edge.
              jsr wait_field
              clr kid_fields
entries:
              jsr KID_FPS_FRAME
              ldd room
              cmpd #313
              lbeq KID_FINAL
              jsr KID_CHEAT_EXIT
              lda <kid_demo_mode
              cmpa #1
              beq kid_demo_interruptible
              cmpa #4
              bne kid_entry_step
kid_demo_interruptible:
              jsr KID_MENU_EVENT
              bita #KEY_I
              lbne kid_demo_menu
              bita #KEY_SPACE
              lbne kid_demo_game_real
kid_entry_step:
              lda <kid_code
              cmpa #KID_TESTS
              bne kid_without_enter
              tst kid_message
              bne kid_without_enter
              jsr kid_read_enter
              anda #$40
              cmpa <kid_enter_state
              beq kid_without_enter
              sta <kid_enter_state
              bne kid_without_enter   ; high line: loose key
              jsr kid_jump_room
              inc phase_room
              bra update
kid_without_enter:
              lda kid_subframe
              beq kid_step_complete
              cmpa #2
              bne kid_finish_half_step
              jsr kid_swap_room
              inc phase_room
kid_finish_half_step:
              clr kid_subframe
              clr kid_half
              jmp update
kid_step_complete:
              lda kid_message
              cmpa #2
              beq kid_demo_menu
              tsta
              bne kid_demo_end_visible
              tst kid_death
              beq kid_step_alive
              clra
              clrb
              jsr kid_update
              tst kid_death
              lbne update
              tst kid_message
              lbne update
              inc phase_room
              jmp update
kid_step_alive:
              jsr kid_read_movement
              lda kid_demo_mode
              cmpa #3
              beq kid_demo_menu
              tst kid_death
              bne kid_half_step_arm
              tst kid_message
              lbne update
              jsr KID_ADVANCE_VINE
              jsr KID_ENEMIES_ADVANCE
              bra kid_end_step_visual
kid_demo_end_visible:
              tst kid_demo_mode
              lbeq update
              lda kid_message_lines
              cmpa #40
              beq kid_demo_menu
              jmp update
kid_demo_menu:
              jmp start
kid_end_step_visual:
              clr kid_subframe
              jsr kid_advance_floor
              tst kid_exit
              beq kid_swap_room_now
              lda #2
              sta kid_subframe
              inc phase_room
              jmp update
kid_swap_room_now:
              jsr kid_swap_room
              inc phase_room
kid_half_step_arm:
              ; Keep the original logical phase increase; only the
              ; interpolated SG24 presentation is omitted.
              clr kid_half
              jmp update
kid_demo_game_real:
              clr kid_demo_mode
              clr kid_message
              lda #KEY_SPACE
              sta state_keys
              jsr KID_CLOCK_START
              ldd #1
              std room
              jsr kid_new_game
              clr phase_room
              clr phase_skull
              clr phase_lift
              jmp update

synchronize:
              lda KEYBOARD_COLUMNS
wait_field equ KID_FPS_WAIT
              jmp KID_FPS_WAIT

clear:
              pshs x
              ldd #$8080
              tfr d,x
              tfr d,y
kid_clear_block:
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              pshu a,b,x,y
              cmpu ,s
              bne kid_clear_block
              leas 2,s
              rts


; renderizar_sala_sg24.asm
; X = destination, A = color SG24, B = width in bytes, Y = height in lines.
rectangle:
              cmpb #32
              bne rectangle_narrow
              jmp kid_rectangle_wide
rectangle_narrow:
              pshs x,b
rectangle_pixel:
              sta ,x+
              decb
              bne rectangle_pixel
              puls b,x
              leax 32,x
              leay -1,y
              bne rectangle
              rts

; X points to the cleared hidden page and U to the ten-byte room record.
; The art tables contain their own masks, without copying glyphs from the ZX81.
render_room:
              stx hidden_page
              stu record
              jsr kid_prepare_scenery
              bsr sky
render_room_elements:
              bsr lake
              jsr kid_count_field   ; meets the audio before the other objects
              jsr floor
              jsr walls
              jsr vine
              jsr obstacles
              jsr open_gap_lift
              jsr crocodiles_of_lake
              jsr spiders
              jmp skull_large

  sky:
      clrb
      bra sky_prepare
  sky_update:
      ldb #1
  sky_prepare:
      ldu record
      ldx hidden_page
      ldy #draw_top_sg24
      jmp KID_SCENERY

lake:
              ldu record
              lda 3,u
              bita #$80
              bne lake_present
              rts
lake_present:
              ldx hidden_page
              leax 3328,x          ; top reference: line 104
              ldy #72
              bita #$20
              beq color_lake
              leax 768,x           ; bottom reference: line 128
              ldy #48
color_lake:
              lda #104
              cmpy #72
              beq lake_store_surface
              lda #128
lake_store_surface:
              sta kid_water_y
              lda 3,u
              tst kid_only_waves
              beq height_lake_ready
              ldy #14              ; greater displacement (6) + wave height (8)
              bita #$20
              bne height_lake_ready
              ldb 7,u
              bitb #3
              beq height_lake_ready
              ldy #24              ; Recomposes the water to the base of alligators
height_lake_ready:
              bita #$40
              beq color_lake_cyan
              lda #$A0
              bra color_lake_ready
color_lake_cyan:
              lda #$D0
color_lake_ready:
              sta color_wave
              pshs y               ; height to the treadmill
              lda phase_room
              lsra                 ; changes the wave every two paces
              anda #15
              pshs a
              lsra
              ldu #oscillation_wave
              lda a,u
              pshs a               ; vertical displacement
              ldb #32
              mul
              leax d,x
              ldb 1,s
              negb
              andb #15
              lsrb
              stb phase_wave
              ldu #wave_sg24_even
              bcc wave_lut_ready
              ldu #wave_sg24_odd
wave_lut_ready:
              ldy #8
wave_line:
              ldb phase_wave
wave_column:
              lda b,u
              ora color_wave
              sta ,x
              sta 8,x
              sta 16,x
              sta 24,x
              leax 1,x
              incb
              andb #7
              cmpb phase_wave
              bne wave_column
              leax 24,x
              leau 8,u
              leay -1,y
              bne wave_line
              ldd 2,s
              subb ,s
              subb #8
              tfr d,y
              leas 4,s
              leay ,y
              beq wave_end
              lda color_wave
              ora #$0F
              ldb #32
              jmp rectangle
wave_end:
              rts

; A senoid in half characters, with two alignment tables.
; The phase shifts the wave 4 pixels and moves the level from -2 to +2 lines.
oscillation_wave:
    fcb $04,$05,$06,$05,$04,$03,$02,$03
; Decompress both lookup tables once into the area after the second SG24 page.
expand_waves:
              ldx #wave_sg24_even
              ldu #waves_packed
expand_wave_byte:
              lda ,u+
              ldb #4
              pshs b
expand_wave_cell:
              clrb
              lsla
              bcc expand_wave_right
              orb #$0A
expand_wave_right:
              lsla
              bcc expand_wave_write
              orb #$05
expand_wave_write:
              stb ,x+
              dec ,s
              bne expand_wave_cell
              leas 1,s
              cmpx #wave_sg24_odd+64
              bne expand_wave_byte
              rts
waves_packed:
    fcb $00,$1C,$00,$3E,$00,$7F,$00,$7F,$80,$FF,$80,$FF,$C1,$FF,$E3,$FF
    fcb $00,$38,$00,$7C,$00,$FE,$00,$FE,$01,$FF,$01,$FF,$83,$FF,$C7,$FF

; The three arrangements use the anchors of the aquatic strip.
crocodiles_of_lake:
              ldu record
              ldb 7,u
              andb #3
              beq without_crocodiles
              pshs b
              decb
              lslb
              ldy #crocodiles_anchors
              ldy b,y
crocodiles_next:
              ldx hidden_page
              leax 3072,x          ; top in y=96, frame base in y=128
              ldb ,y+
              abx
              pshs y
              jsr kid_phase_crocodile
              bita #4
              beq crocodile_closes
              ldu #lake_crocodile_open
              bra crocodile_pose_ready
crocodile_closes:
              ldu #lake_crocodile_closed
crocodile_pose_ready:
              jsr KID_ANIMALS_DRAW
              jsr kid_count_field
              puls y
              dec ,s
              bne crocodiles_next
              leas 1,s
without_crocodiles:
              rts
crocodiles_anchors:
              fdb crocodiles_one,crocodiles_two,crocodiles_three
crocodiles_one:
              fcb 14
crocodiles_two:
              fcb 9,18
crocodiles_three:
              fcb 6,14,22

floor:
              ldu record
              lda #$8F             ; bit 7 clean: gray floor in green
              ldb 6,u
              bpl store_color
              lda #$DF             ; bit 7 connected: solid floor in cyan
store_color:
              sta color_floor
              andb #$7F
              bne floor_mask
              bra floor_moving_gap
floor_mask:
              clra
              lslb
              rola
              lslb
              rola
              ldx #masks_floor
              leax d,x
              cmpx #end_masks_floor
              bcs mask_valid
              ldx #masks_floor    ; basic pattern for index without art
mask_valid:
              lda phase_room
              jsr KID_ROTATE_FLOOR
              stx kid_mask_floor
              tfr x,u
              ldx hidden_page
              leax 3328,x
              ldb #4
group_floor:
              lda ,u+
              pshs b
              ldb #8
cell_floor:
              lsla
              bcc space_floor
              pshs a
              lda color_floor
              jsr KID_FLOOR_COLUMN
              puls a
space_floor:
              leax 1,x
              decb
              bne cell_floor
              puls b
              decb
              bne group_floor
              rts

; Index zero: two edges that move away and return around the center.
; The open columns keep the background already drawn.
floor_moving_gap:
              ldb kid_phase_floor
              ldx #kid_widths_floor
              ldb b,x
              stb kid_half_floor
              pshs b
              ldx hidden_page
              leax 3328,x
              lda color_floor
              ldy #HEIGHT_FLOOR_UPPER
              jsr rectangle
              ldx hidden_page
              leax 3328,x
              ldb ,s
              negb
              addb #32
              abx
              puls b
              lda color_floor
              ldy #HEIGHT_FLOOR_UPPER
              jmp rectangle

walls:
              ldx #positions_walls
              ldu record
              ldb 5,u
              andb #$0F
              lslb
              lslb
              lslb
              lslb
              stb mask_wall
next_wall:
              ldd ,x++
              pshs x
              ldx hidden_page
              leax d,x
              ldb mask_wall
              lslb
              stb mask_wall
              bcc jump_wall
              bsr draw_brick_wall
jump_wall:
              puls x
              cmpx #end_positions ; fixed nonempty table of four positions
              bne next_wall
end_walls:
              rts

; Five eight-line spins, with four empty lines between them.
; Eight segments of four pixels per line; unconnected joints.
draw_brick_wall:
              leax 128,x
              ldy #5
brick_wall_course:
              tfr y,d
              andb #1
              lslb
              lslb
              lslb
              ldu #profile_brick_wall
              leau b,u
              pshs y
              ldy #4
brick_wall_even:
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
              bne brick_wall_even
              puls y
              leax 128,x
              leay -1,y
              bne brick_wall_course
              rts
profile_brick_wall:
              fcb $FA,$FF,$FA,$FA,$BA,$BF,$BA,$BA
              fcb $FF,$FA,$FF,$FA,$BF,$BA,$BF,$BA

vine:
              ldu record
              lda 7,u
              bita #4
              beq without_vine
              lda phase_room
              clr vine_mirror
              jsr KID_SHAPE_VINE
              bra vine_prepare_drawing
              ldu a,y
vine_prepare_drawing:
              ldx hidden_page
              ldd #$F5FA
              jsr kid_store_anchor_vine
              std 15,x             ; fixed point at the exact centre
              leax 32,x
vine_segment:
              ldb ,u+
              cmpb #$FF
              bne vine_segment_present
              jmp kid_end_vine
vine_segment_present:
              tst vine_mirror
              beq vine_column
              negb
              addb #63
vine_column:
              lsrb
              stb kid_vine_x
              abx
              lda #$FA
              bcc vine_stroke
              lda #$F5
vine_stroke:
              pshs a
              clra
              ldb ,u+
              tfr d,y
              puls a
              ldb #1
              jsr kid_paint_segment_vine
              tfr x,d
              andb #$E0           ; returns the next row's zero column
              tfr d,x
              bra vine_segment
without_vine:
              rts

; Original arches sampled in SG24 lines of 4 x 1.
; store the absolute half column and the amount of equal lines.

; Open the passage only at the height of the upper floor.
open_gap_lift:
              ldu record
              lda 5,u
              bita #$20
              beq without_gap_lift
              ldx hidden_page
              leax 3342,x          ; row 104, column 14
              lda #$80
              ldb #3
              ldy #HEIGHT_FLOOR_UPPER
              jmp rectangle
without_gap_lift:
              rts

lift:
              ldu record
              lda 5,u
              bita #$20
              beq without_lift
              pshs a               ; bit 4 chooses the starting edge
              lda phase_lift
lift_direction:
              puls b
              bitb #$10
              beq lift_position
              nega
              adda #18
lift_position:
              tfr a,b
              lslb
              lslb
              addb #104
              stb kid_lift_y
              ldy #8
              cmpa #18
              bne lift_height_ready
              leay -4,y            ; at the bottom, for before the text
lift_height_ready:
              ldb #128             ; four lines of 32 bytes per step
              mul
              ldx hidden_page
              leax 3342,x          ; row 104, column 14
              leax d,x
              lda #$9F
              ldb #3
              jsr rectangle
              leax 1,x             ; center, just below the platform
              ldd hidden_page
              addd #5647           ; end of rod: line 176, column 15
              pshs a,b
lift_shaft:
              cmpx ,s
              bcc lift_shaft_ready
              lda #$9F
              sta ,x
              lda #$FF
              sta 32,x
              leax 64,x
              bra lift_shaft
lift_shaft_ready:
              leas 2,s
without_lift:
              rts

treasure:
              ldu record
              lda 3,u
              bita #$10
              bne without_treasure
              tfr a,b
              andb #7
              beq without_treasure
              ldx hidden_page
              bita #8
              bne treasure_lower
              leax 2202,x          ; row 68, column 26
              bra select_treasure
treasure_lower:
              leax 4506,x          ; row 140, column 26
select_treasure:
             cmpb #3
             bne kid_treasure_aligned
             leax 128,x           ; chest ends four lines before the others
kid_treasure_aligned:
             tfr b,a
kid_paint_treasure:
             deca
             lsla
             ldu #demo_kid_treasures
             ldu a,u
             ldy #demo_kid_treasures_lines
kid_paint_groups_compiled:
             cmpy #KID_ANIMALS_DRAW
             bne kid_paint_treasure_compiled
             jmp KID_ANIMALS_DRAW
kid_paint_treasure_compiled:
             pshs y
kid_treasure_demo_group:
             lda ,u+
             beq kid_paint_groups_end
             pshs a
             clra
             ldb ,u+
             lslb
             rola
             ldy 1,s
             ldy d,y
kid_treasure_demo_scan:
             jsr ,y
             leax 32,x
             dec ,s
             bne kid_treasure_demo_scan
             leas 1,s
             bra kid_treasure_demo_group
kid_paint_groups_end:
             puls y,pc

without_treasure:
              rts

; U = pairs (repeticos, index), followed by 0.
; Y = line dictionary SG24. B = width. X = destination.

obstacles:
              ldu record
              lda 7,u
              bita #$80
              beq obstacle_panel
              ldx hidden_page
              leax 3333,x          ; row 104, column 5
              jsr kid_phase_flashing
              bcc gap_flashing_open
              ldu #colors_flashing_floor
gap_flashing_line:
              lda ,u+
              ldb #22
              ldy #1
              jsr rectangle
              cmpu #colors_flashing_floor_end
              bne gap_flashing_line
              bra obstacle_panel
gap_flashing_open:
              lda #$80
              ldb #22
              ldy #HEIGHT_FLOOR_UPPER
              jsr rectangle
obstacle_panel:
              ldu record
              lda 7,u
              bita #$40
              beq end_obstacles
              ldx hidden_page
              leax 1792+6,x        ; three walls: line 56, column 6
              ldb #3
              bita #$10
              bne panel_height
              leax 4,x             ; two walls begin in column 10
              decb
panel_height:
              bita #$20
              beq panel_phase
              leax 2304,x          ; Bottom range: line 128
panel_phase:
              stb panels_remaining
              ; Like in ZX81, the passageway only opens when the panels are gone.
              lda <kid_phase_panels
              cmpa #14
              bcc end_obstacles
              ; Each fixed 8x8 tile changes solid <-> hatched on the next
              ; gifted page, including stationary/transition/death frames.
              ; Collision gates visibility; page selection controls this checkerboard.
              ; First page presented ($2400): # / # / # # #.
              ; Next page ($0400): # / # # / # #.
              lda hidden_page ; $0400 / $2400: page bit 5 alleyames phase bit 2
              lsra
              lsra
              lsra
              anda #4
              sta phase_wall
next_panel:
              pshs x
              ldy #24
panel_even:
              tfr y,d
              decb
              eorb phase_wall
              bitb #4
              beq panel_alternating
              ldd #$EAEF
              std ,x
              lda #$EA
              sta 2,x
              ldd #$E5EF
              std 32,x
              lda #$E5
              bra panel_even_ready
panel_alternating:
              ldd #$EFEA
              std ,x
              lda #$EF
              sta 2,x
              ldd #$EFE5
              std 32,x
              lda #$EF
panel_even_ready:
              sta 34,x
              leax 64,x
              leay -1,y
              bne panel_even
              puls x
              leax 8,x
              dec panels_remaining
              bne next_panel
end_obstacles:
              rts
colors_flashing_floor:
              fcb $8F,$DF,$9F,$BF  ; green, cyan, yellow, red
colors_flashing_floor_end:


spiders:
              ldu record
              lda 4,u
              bita #$C0
              bne without_spiders
              tfr a,b
              andb #$18
              beq without_spiders
              lsrb
              lsrb
              subb #2
              ldy #spiders_anchors
              ldy b,y
              anda #7
              lsla
              lsla
              lsla
              lsla
              lsla
              sta spiders_heights
              ldb ,y+
              stb panels_remaining
              stb kid_num_spiders
              ldx #kid_spider_positions
              stx kid_spider_cursor
next_spider:
              ldx hidden_page
              ldb ,y+
              abx
              pshs y
              tst kid_erasing_spider
              bne kid_erase_spider
              ldb kid_subframe
              tst kid_death
              beq spider_step
              clrb
spider_step:
              jsr KID_SPIDER_STEP
              lsl spiders_heights
              bcc spider_thread_ready
              adda #72
spider_thread_ready:
              jsr kid_record_spider
              tfr a,b
              tstb
              beq spider_body
              jsr KID_SPIDER_DRAW_THREAD
spider_body:
              leax -3,x
              jsr kid_phase_spider
              bita #1
              beq spider_closes
              ldu #spider_pose_open
              bra spider_pose_ready
spider_closes:
              ldu #spider_pose_closed
spider_pose_ready:
              jsr KID_ANIMALS_DRAW
spider_next:
              puls y
              dec panels_remaining
              bne next_spider
without_spiders:
              rts
kid_erase_spider:
              leax -3,x
              ldy #104
              lsl spiders_heights
              bcc kid_erase_spider_body
              leay 72,y
kid_erase_spider_body:
              ldd #$8080
kid_erase_spider_line:
              std ,x
              std 2,x
              std 4,x
              sta 6,x
              leax 32,x
              leay -1,y
              bne kid_erase_spider_line
              bra spider_next
kid_erasing_spider:
              fcb 0
spiders_anchors:
              fdb spiders_one,spiders_two,spiders_three
spiders_one:
              fcb 1,15
spiders_two:
              fcb 2,9,22
spiders_three:
              fcb 3,6,16,26


; Draw the skull and the bullet only in the final scene mode.
skull_large:
              ldu record
              lda 4,u
              anda #$DF
              cmpa #7
              beq skull_present
              rts
skull_present:
              ; The following table begins in the next color.
              ldb phase_skull
              stb band_skull
              jsr skull_next_color
              stb phase_skull
              ldx hidden_page
              ldu #shape_skull
              bsr skull_draw_profile
              ; The color covers part of the text and orbit.
              ; small regions before displaying the page.
              jsr skull_draw_eye
              ldx hidden_page
              leax 402,x          ; Skull text: row 12, column 18
              ldu #text_skull
              ldb #4
              ldy #3
              jsr scene_text
              ldx hidden_page
              leax 385,x          ; Balao text: row 12, column 1
              ldu #text_speech_bubble_final
              ldb #10
              ldy #4
              jmp scene_text

skull_draw_profile:
              ldy #skull_coverage
              clr ,y
              clr 5,y
              clr 10,y
              clr 15,y
              clr 20,y
              clr 25,y
skull_group:
              lda ,u+
              cmpa #$FF
              bne skull_group_present
              rts
skull_group_present:
              tfr a,b
              andb #3
              bne skull_count_ready
              ldb ,u+
skull_count_ready:
              pshs b             ; lines to draw
              ldy #skull_coverage
              pshs x
              ldx #skull_masks
              ldb #6
              pshs b
skull_update:
              lsla
              bcc skull_same_byte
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
skull_same_byte:
              leay 5,y
              dec ,s
              bne skull_update
              leas 1,s
              puls x
skull_line:
              ldy #palette_skull
              ldb band_skull
              ldb b,y
              pshs b
              ldy #skull_coverage
              ldb #6
              pshs b
skull_byte:
              lda ,y+
              beq skull_byte_empty
              ldb ,s
              cmpb #4
              ldb 1,s
              bcs skull_palette_band
              ldb #$C0             ; beige edge of balao
skull_palette_band:
              cmpa #$FF
              bne skull_byte_partial
              orb #$0F              ; four cells filled in two gravicuses
              tfr b,a
              std ,x++
              std ,x++
              bra skull_jump_masks
skull_byte_empty:
              leax 4,x              ; preserves the background
skull_jump_masks:
              leay 4,y
              bra skull_next_byte
skull_byte_partial:
              pshs b
              ldd ,y++
              bsr skull_paint_even
              ldd ,y++
              bsr skull_paint_even
              leas 1,s
skull_next_byte:
              dec ,s
              bne skull_byte
              leas 2,s
              leax 8,x
              ldb band_skull
              bsr skull_next_color ; advance the color with each physical line
              stb band_skull
              dec ,s
              bne skull_line
              leas 1,s
              jmp skull_group

; D brings the two expanded masks. Zero preserves the background cell.
skull_paint_even:
              tsta
              beq skull_paint_right
              ora 2,s
              tstb
              beq skull_paint_left
              orb 2,s
              std ,x++
              rts
skull_paint_left:
              sta ,x
              leax 2,x
              rts
skull_paint_right:
              tstb
              beq skull_jump_even
              orb 2,s
              stb 1,x
skull_jump_even:
              leax 2,x
              rts

skull_masks:
              fdb $0000,$0005,$000A,$000F,$0500,$0505,$050A,$050F
              fdb $0A00,$0A05,$0A0A,$0A0F,$0F00,$0F05,$0F0A,$0F0F

; Two entirely empty cells in the orbit, from line 32 to 43.
skull_draw_eye:
              ldx hidden_page
              leax 1039,x           ; 32 * 32 + 15
              ldu #shape_eye
              ldy #12
skull_line_eye:
              ldd ,u++
              std ,x
              leax 32,x
              leay -1,y
              bne skull_line_eye
              rts

skull_next_color:
              incb
              cmpb #palette_skull_end-palette_skull
              bcs skull_color_ready
              clrb
skull_color_ready:
              rts

palette_skull:
              fcb $80,$D0,$90,$F0,$B0  ; green, cyan, yellow, orange, red
palette_skull_end:
shape_eye:
              fcb $C5,$80,$C5,$80          ; upper tip of the sclera
              fcb $CF,$CA,$CF,$CA,$CF,$CA
              fcb $CA,$CA,$CA,$CA          ; 4 x 2 black pupil
              fcb $CF,$CA,$CF,$CA,$CF,$CA
              fcb $C5,$80,$C5,$80

; X = destination, U = text, B = width, Y = number of text lines.
scene_text:
              pshs b,y
scene_text_line:
              ldy #12
scene_text_repeat:
              pshs x,y,u
              ldb 6,s
              jsr KID_COPY_TEXT
              puls x,y,u
              leax 32,x
              leay -1,y
              bne scene_text_repeat
              ldb ,s
              leau b,u
              dec 2,s
              bne scene_text_line
              leas 3,s
              rts
phase_skull:
              fcb 0
phase_lift:
              fcb 0
band_skull:
              fcb 0
skull_coverage:
              ; Each byte of the profile is next to its four SG24 masks.
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0
              fcb 0,0,0,0,0


; The type in the low nibble selects mask and color. The high nibble
; indicates the horizontal position. Each pair has its own track.
; --- movimento_kid.inc ---
; Kid in room coordinates. X and the central column (1..30).
; Y and the first line under the feet, on video lines SG24.
KID_HEIGHT      equ 32
KID_FLOOR        equ 104
KID_GROUND        equ 176
KID_ROTATION_DEATH  equ 11
KID_TIME_DEATH equ 30+KID_ROTATION_DEATH
; DP = $03 during the game. X/Y form the initial word of the position.
kid_x         equ $03C7
kid_y         equ $03C8
kid_direction   equ $03C9
kid_pose      equ $03CA
kid_jump      equ $03CB
kid_dx        equ $03CD
kid_dy        equ $03CE
kid_keys    equ $03CF
kid_stuck   equ $03D0
kid_lock_vine equ $03D1
kid_exit     equ $03D2
kid_lockout_jump equ $031E
kid_phase_gap equ $035C

kid_start:
              clr kid_phase_floor
              ldd #1*256+KID_FLOOR
              std <kid_x
              sta kid_entry_x
              clr <kid_direction
kid_clear_movement:
              bsr kid_zero_movement
kid_reset_room:
              bsr kid_reset_state
              jmp kid_invalidate_cache
kid_zero_movement:
              clr <kid_lockout_jump
              clr <kid_pose
              ldd #0
              std <kid_jump
              rts

kid_reset_state:
              jsr KID_ENEMIES_INVALIDATE
              clr <kid_phase_gap
              ; The original draws the panels twice before the first
              ; key: in the mounting and updating of the normal screen.
              lda #2
              sta <kid_phase_panels
              clr <kid_stuck
              clr <kid_lock_vine
              clr <kid_exit
              clr kid_half
              clr kid_subframe
              clr kid_death
              clr kid_lift_active
              clr kid_phase_fall
              clr kid_origin_fall
              rts

kid_prepare_scenery:
              ldd #0
              std kid_mask_floor
              lda #$FF
              sta kid_lift_y
              sta kid_vine_y
              sta kid_water_y
              clr kid_num_spiders
              rts

; X was in column zero, a line below the last segment drawn.
kid_end_vine:
              tfr x,d
              subd hidden_page
              bsr kid_line_of_offset
              deca
              sta kid_vine_y
              ldu kid_vine_cursor
              ldd #0
              std ,u
              rts

; D = video offset. Returns the line in A.
kid_line_of_offset:
              lslb
              rola
              lslb
              rola
              lslb
              rola
              rts

kid_read_movement:
              tst kid_subframe
              beq kid_read_step
              rts
kid_read_step:
              clr kid_half
              ldd <kid_x
              std kid_origin
              lda <kid_stuck
              sta kid_origin_vine
              tst <kid_demo_mode
              bne kid_test_objects_zx
              ldx #state_keys
              ldb #$7F
              jsr read_controls
              tst <kid_entry_test
              bmi kid_controls_without_entry
kid_test_objects_zx:
              tst kid_death
              bne kid_entry_read
              pshs a,b
              jsr kid_demo_test_vine
              ; Test the mouth in the same frame displayed before the new key.
              jsr kid_mouth_crocodile
              bcs kid_hit_enemy
              ; The spiders have already advanced in the previous design, as in the ZX81.
              ; Test before the new key, without mixing new Kid and old spider.
              jsr kid_collision_spiders
              bcs kid_hit_enemy
              ; The original elevator erases and reprints the Kid without the test
              ; Overlay while transporting it (ZX81 $57DE-$57F5).
              tst kid_lift_active
              beq kid_test_creatures_zx
              lda phase_lift
              cmpa #18
              bcs kid_objects_read_zx
kid_test_creatures_zx:
              lda <kid_stuck
              ldx #kid_x
              jsr KID_ENEMIES_COLLISION
              bcs kid_hit_enemy
kid_objects_read_zx:
              puls a,b
              tst kid_demo_mode
              beq kid_entry_read
              jsr KID_COMMAND_DEMO
              bcc kid_entry_read
              lda #3
              sta kid_demo_mode
              rts
kid_hit_enemy:
              leas 2,s
              jmp kid_die
kid_controls_without_entry:
              anda #KEY_LEFT+KEY_RIGHT
              cmpa #KEY_LEFT
              beq kid_turn_left
              cmpa #KEY_RIGHT
              bne kid_without_turn
              clra
              bra kid_store_direction
kid_turn_left:
              lda #1
kid_store_direction:
              sta <kid_direction
kid_without_turn:
              rts
kid_entry_read:
              bsr kid_update
              lda kid_origin+1
              ldx #kid_x
              jmp KID_PREPARE_EXIT
              ; The interpolation uses only two points already solved by physics.
kid_movement_read:
              rts

; A = maintained controls, B = controls that were pressed in this frame.
kid_update:
              sta <kid_keys
              tst kid_death
              beq kid_alive
              dec kid_death
              bne kid_update_end
              bra kid_end_death
kid_alive:
              ; TWO=3 on ZX81: completes the descent before accepting another key.
              lsr kid_lock_vine
              bcs kid_descend_vine_zx
              tst <kid_stuck
              beq kid_walk_or_jump
              lda <kid_keys
              bita #KEY_LOWER
              bne kid_release_vine
              jsr kid_follow_vine
              bra kid_check_hazards
kid_release_vine:
              inc <kid_lock_vine
              lda #3
              jsr KID_EFFECT
kid_descend_vine_zx:
              clr <kid_stuck
              clr <kid_lockout_jump
              lda <kid_direction
              bne kid_descend_vine_left
              inc <kid_x
              bra kid_descend_vine_floor
kid_descend_vine_left:
              dec <kid_x
kid_descend_vine_floor:
              lda #KID_FLOOR
              sta <kid_y
              ; Forged release of the ZX81 only embarks; transport begins
              ; in the following reading, different from boarding when walking.
              bra kid_hazards_after_lift
kid_walk_or_jump:
              jsr kid_movement
              tst kid_death
              bne kid_update_end
kid_check_hazards:
              ; The ZX81 reads the key, moves the Kid and only moves the elevator.
              ; Includes the first transport on the own boarding step.
              jsr kid_follow_lift
kid_hazards_after_lift:
              lda <kid_y
              suba #28
              ldb <kid_x
              jsr kid_brick_walls
              bcs kid_die
              lda <kid_y
              suba #4
              ldb <kid_x
              jsr kid_brick_walls
              bcs kid_die
              lda <kid_y
              ldb <kid_x
              jsr kid_in_platform
              bcc kid_test_pickup
              lda phase_lift
              cmpa #18
              bcc kid_test_pickup
              jsr kid_activate_lift
kid_test_pickup:
              jmp kid_collect_treasure
kid_update_end:
              rts

kid_die:
              lda #7
              jsr KID_EFFECT
              lda #KID_TIME_DEATH
              sta kid_death
              clr <kid_exit
              clr <kid_stuck
              rts

kid_end_death:
              lda <kid_code
              cmpa #KID_TESTS
              beq kid_respawn
              lda scoreboard+31
              cmpa #$30
              beq kid_open_message
              dec scoreboard+31
              tst kid_demo_mode
              bne kid_open_message
              lda scoreboard+31
              cmpa #$30
              bne kid_respawn
kid_open_message:
              lda #1
              sta kid_message
              clr kid_message_lines
              clr kid_message_key
              rts

kid_respawn:
              jsr kid_zero_movement
              jsr kid_reset_state
              clr phase_room
              clr phase_lift
              bsr kid_find_floors
              bcs kid_entry_ready
kid_without_entry:
              lda #2
              sta <kid_exit        ; room without secure support, returns to 001
kid_entry_ready:
              lda #$FF
              sta phase_room        ; the next frame begins in phase zero
              ldu record
              bra kid_floor_assemble
              rts

; Look for backup within the Y distance, first on the preferred floor.
kid_find_floors:
              ldy #30
              lda #KID_FLOOR
              sta <kid_y
kid_find_floors_y:
              pshs y
              jsr kid_find_entry
              puls y
              bcs kid_floors_ready
              lda <kid_y
              eora #$D8             ; 104 XOR 176: try the other time
              sta <kid_y
              jmp kid_find_entry
kid_floors_ready:
              rts

; A screen entry requires support at the edge itself.
kid_find_edge:
              ldy #1
              bra kid_find_floors_y

; The original cycle progresses in the step of the game, never in the intermediate frame.
kid_advance_floor:
              ldu record
              lda 6,u
              anda #$7F
              bne kid_sound_wall
              tst <kid_exit        ; in ZX81 the exit already mounts the destination room
              bne kid_sound_floor_end
              bsr kid_floor_advance_phase
              cmpa #18
              beq kid_sound_opened
              cmpa #38
              beq kid_sound_closed_action
kid_sound_wall:
              ; The ZX81 mounts the screen with the panels lit and has already advanced
              ; two steps in the phase, then alternate every 14 steps.
              lda 7,u
              bita #$40
              beq kid_sound_flashing_floor
              lda <kid_phase_panels
              inca
              cmpa #28
              bcs kid_store_phase_panels
              clra
kid_store_phase_panels:
              sta <kid_phase_panels
              bne kid_sound_flashing_floor
              lda #12
              jmp KID_EFFECT
kid_sound_flashing_floor:
              lda 7,u
              bita #$80
              beq kid_sound_floor_end
              lda <kid_phase_gap
              inca
              cmpa #9
              bcs kid_flashing_store
              clra
kid_flashing_store:
              sta <kid_phase_gap
              cmpa #6
              beq kid_sound_opened
              tsta
              bne kid_sound_floor_end
kid_sound_closed_action:
              lda #11
              jmp KID_EFFECT
kid_sound_opened:
              lda #10
              jmp KID_EFFECT
kid_sound_floor_end:
              rts

; The ZX81 draws once on the page being prepared and once on the active page
; The clock continues where the last hole left off.
kid_floor_assemble:
              lda 6,u
              anda #$7F
              bne kid_sound_floor_end
              bsr kid_floor_advance_phase
kid_floor_advance_phase:
              inc kid_phase_floor
              lda kid_phase_floor
              cmpa #kid_widths_floor_end-kid_widths_floor
              bcs kid_phase_floor_ready
              clr kid_phase_floor
kid_phase_floor_ready:
              rts

; Solid columns on each side. ZX81 WAIT keeps 18 steps
; closed and 15 open, with the edges advancing two columns per step.
kid_widths_floor:
              fcb 16,16,16,16,16,16,16,16,16
              fcb 16,16,16,16,16,16,16,16,16
              fcb 15,13,11,9,7
              fcb 5,5,5,5,5,5,5,5,5,5,5,5,5,5,5
              fcb 7,9,11,13,15
kid_widths_floor_end:

kid_find_entry:
              lda kid_entry_x
              sta <kid_x
              ldb #1
              cmpa #1
              beq kid_direction_entry
              negb
kid_direction_entry:
              stb <kid_dx
kid_test_entry:
              lda <kid_y
              suba #24
              ldb <kid_x
              jsr kid_brick_walls
              bcs kid_next_entry
              lda <kid_y
              cmpa #KID_GROUND
              bcc kid_try_floor_lower
              ldb <kid_x
              jsr kid_terrain
              bcs kid_accept_entry
kid_next_entry:
              lda <kid_x
              adda <kid_dx
              sta <kid_x
              leay -1,y
              bne kid_test_entry
              lda kid_entry_x
              sta <kid_x
              andcc #$FE
              rts
kid_accept_entry:
              orcc #1
              rts
kid_try_floor_lower:
              orcc #1             ; the bottom floor supports even submerged
              rts

kid_movement:
              jsr kid_check_water
              bcs kid_direction_movement
              ldd <kid_jump
              lbne kid_execute_jump
kid_direction_movement:
              ldd #0
              std <kid_dx          ; dy=0: current frame support when starting jump
              lda <kid_keys
              anda #KEY_LEFT+KEY_RIGHT
              cmpa #KEY_LEFT
              beq kid_command_left
              cmpa #KEY_RIGHT
              bne kid_test_jump
              clr <kid_direction
              inc <kid_dx
              bra kid_test_jump
kid_command_left:
              lda #1
              sta <kid_direction
              dec <kid_dx
kid_test_jump:
              jsr kid_check_water
              lbcs kid_swim
              ; BANDEIRA_PULO clears only when the jump input is released
              ; outside the previous trajectory, even if Space has already been released into the air.
              lda <kid_keys
              bita #KEY_SPACE
              beq kid_release_jump
              tst <kid_lockout_jump
              bne kid_walk
              lda <kid_y
              ldb <kid_x
              jsr kid_support
              bcc kid_walk
kid_jump_with_support:
              ldu #kid_jump_vertical
              tst <kid_dx
              beq kid_start_jump
              ldu #kid_jump_lateral
kid_start_jump:
              inc <kid_lockout_jump
              lda #4
              jsr KID_EFFECT
              clr <kid_lock_vine
              clr kid_phase_fall
              clr kid_origin_fall
              stu <kid_jump
              bra kid_execute_jump
kid_release_jump:
              clr <kid_lockout_jump
kid_walk:
              tst <kid_dx
              beq kid_stopped
              jsr kid_shift_x
              bcc kid_stopped
              lda <kid_y
              ldb <kid_x
              jsr kid_support
              bcc kid_step_without_sound
              lda #1
              jsr KID_EFFECT
kid_step_without_sound:
              inc <kid_pose
              lda <kid_pose
              cmpa #3
              bcs kid_gravity
kid_stopped:
              clr <kid_pose
kid_gravity:
              ; During transport the elevator solves the height after the
              ; lateral movement, even in the last step to the floor.
              tst kid_lift_active
              beq kid_gravity_normal
              lda <kid_y
              cmpa kid_lift_y
              bne kid_gravity_normal
              lda phase_lift
              cmpa #18
              bcs kid_movement_end
kid_gravity_normal:
              tst kid_death
              bne kid_movement_end
              ldb kid_phase_fall
              ldx #kid_fall_speeds
              lda b,x
              cmpb #7
              bcc kid_apply_gravity
              inc kid_phase_fall
kid_apply_gravity:
              jmp kid_move_vertical
kid_fall_speeds:
              fcb 2,3,4,6,8,10,12,16
kid_movement_end:
              rts

kid_swim:
              lda <kid_y
              cmpa #KID_GROUND
              lbne kid_die     ; only the side entrance through the bottom allows swimming
              jsr kid_interrupt_jump
              bra kid_shift_x

kid_execute_jump:
              ldu <kid_jump
              lda ,u+
              cmpa #$7F
              beq kid_end_jump
              ldb ,u+
              stb <kid_pose
              ; In ZX81, the marker closes the jump along with its last
              ; The next reading can move the Kid.
              ldb ,u
              cmpb #$7F
              bne kid_jump_store
              ldu #0
kid_jump_store:
              stu <kid_jump
              pshs a
              bsr kid_shift_x
              puls a
              tst kid_death
              bne kid_movement_end
              bra kid_move_vertical
kid_end_jump:
              ldd #0
              std <kid_jump
              bra kid_gravity

; ZX81 PULO_* (version 2019, $7B0F, $7B1E and $7B2D).
; The original linear displacement uses a 33-byte step per line.
; Here each pair holds the vertical delta in pixels and pose 0, 1 or 2.
kid_jump_lateral:
              fcb $F0,0,$F0,1,0,2,0,1,16,0,16,0,$7F
kid_jump_vertical:
              fcb $F0,0,$F8,1,$F8,2,0,1,0,2,8,1,8,0,16,0,$7F

; C indicates that there was displacement or passage from the room.
kid_shift_x:
              lda <kid_dx
              beq kid_stationary
              adda <kid_x
              pshs a
              tfr a,b
              addb <kid_dx          ; column ahead of the center of the sprite
              cmpb #32
              bcc kid_can_walk
              lda <kid_y
              suba #28
              jsr kid_brick_walls
              bcs kid_side_blocked
              ldb ,s
              addb <kid_dx
              lda <kid_y
              suba #4
              jsr kid_brick_walls
              bcs kid_side_blocked
kid_can_walk:
              puls a
              tsta
              beq kid_exit_of_room
              cmpa #31
              beq kid_exit_of_room
              sta <kid_x
              orcc #1
              rts
kid_exit_of_room:
              lda <kid_dx
              sta <kid_exit
              orcc #1
              rts
kid_side_blocked:
              leas 1,s
              jsr kid_die
kid_stationary:
              andcc #$FE
              rts

; Sweep the route lines, including floors of a single trace.
kid_move_vertical:
              tsta
              beq kid_vertical_end
              bmi kid_ascend
              sta <kid_dy
              tst kid_origin_fall
              bne kid_descend_line
              lda <kid_y
              sta kid_origin_fall
kid_descend_line:
              lda <kid_y
              ldb <kid_x
              jsr kid_support
              bcs kid_land
              lda <kid_y
              cmpa kid_origin_fall
              bne kid_fall_without_sound
              ldd <kid_jump
              bne kid_fall_without_sound
              lda #6
              jsr KID_EFFECT
kid_fall_without_sound:
              inc <kid_y
              jsr kid_check_water
              lbcs kid_die     ; Crossing the falling surface is fatal
              tst <kid_stuck
              bne kid_vertical_end
              lda <kid_y
              cmpa #KID_GROUND
              bne kid_continue_fall
              lda kid_origin_fall
              cmpa #144
              bcc kid_land    ; step down on exiting platform
              jmp kid_die
kid_continue_fall:
              dec <kid_dy
              bne kid_descend_line
kid_vertical_end:
              rts
kid_ascend:
              nega
              sta <kid_dy
kid_ascend_line:
              lda <kid_y
              cmpa #KID_HEIGHT+1
              bcs kid_interrupt_jump
              suba #KID_HEIGHT+1
              ldb <kid_x
              jsr kid_terrain
              bcs kid_hit_ceiling
              dec <kid_y
              tst <kid_stuck
              bne kid_vertical_end
              dec <kid_dy
              bne kid_ascend_line
              rts
kid_hit_ceiling:
              lda <kid_y
              suba #KID_HEIGHT+1
              ldb <kid_x
              jsr kid_brick_walls
              bcc kid_interrupt_jump
              jmp kid_die
kid_land:
              lda <kid_y
              ldb <kid_x
              jsr kid_brick_walls
              bcc kid_interrupt_jump
              jmp kid_die
kid_interrupt_jump:
              clr kid_phase_fall
              clr kid_origin_fall
              ldd #0
              std <kid_jump
              rts

kid_follow_lift:
              lda kid_lift_y
              cmpa #$FF
              beq kid_lift_end
              tst kid_lift_active
              beq kid_board
              bra kid_lift_zx_step
kid_board:
              cmpa <kid_y
              bne kid_lift_end
kid_verify_boarding:
              ldb <kid_x
              cmpb #14
              bcs kid_lift_end
              cmpb #17
              bcc kid_lift_end
              tst <kid_stuck
              bne kid_lift_end
              sta <kid_y
              bsr kid_activate_lift
              lda <kid_y
              bra kid_lift_zx_step
kid_lift_end:
              andcc #$FE
              rts

; In the ZX81 the lift runs a character in each logical step.
kid_lift_zx_step:
              cmpa <kid_y
              bne kid_lift_end
              ldb phase_lift
              cmpb #18
              bcc kid_lift_end
              addb #2
              stb phase_lift
              ldx record
              ldb 5,x
              bitb #$10
              beq kid_lift_zx_descent
              suba #16
kid_lift_zx_descent:
              adda #8
              sta <kid_y
              ; kid_movement has already processed horizontal movement.
              ; Upon reaching the floor, the next key returns to normal.
kid_lift_carried:
              orcc #1
              rts

kid_activate_lift:
              tst kid_lift_active
              bne kid_lift_already_active
              lda #9
              jsr KID_EFFECT
kid_lift_already_active:
              lda #1
              sta kid_lift_active
              clr <kid_pose
              bra kid_interrupt_jump

; A = row under the pes, B = central column. C = support surface.
kid_support:
              cmpa #KID_GROUND
              lbcc kid_solid
              bsr kid_support_crocodile
              bcs kid_support_ready
              bsr kid_in_platform
              bcc kid_terrain
kid_support_ready:
              rts

; The jacares complete the support range in y=104.
; Keep A and B, in particular when the column is not supported.
kid_support_crocodile:
              cmpa #KID_FLOOR
              bne kid_without_platform
              pshs a
              bsr kid_band_crocodile
              puls a,pc

; The first three columns of the open frame are the mouth.
; (last column) and the right behind the mouth serve as support.
kid_mouth_crocodile:
              bsr kid_phase_crocodile
              bita #4
              beq kid_without_platform
              lda <kid_y
              cmpa #KID_FLOOR
              bne kid_without_platform
              ldb <kid_x
              bsr kid_band_crocodile
              bcc kid_without_platform
              cmpa #3
              rts
kid_in_platform:
              cmpa kid_lift_y
              bne kid_without_platform
              cmpb #14
              bcs kid_without_platform
              cmpb #17
              rts
kid_without_platform:
              andcc #$FE
              rts
kid_phase_crocodile:
              jmp KID_FRAME_CROCODILE

; B = column. C active and A relative to the first column of the creature.
kid_band_crocodile:
              ldx record
              lda 7,x
              anda #3
              beq kid_without_platform
              pshs a
              deca
              lsla
              ldx #crocodiles_anchors
              ldx a,x
kid_find_crocodile:
              tfr b,a
              suba ,x+
              cmpa #5
              bcs kid_found_crocodile
              dec ,s
              bne kid_find_crocodile
kid_found_crocodile:
              leas 1,s
              rts
kid_terrain:
              cmpa #KID_FLOOR
              bcs kid_brick_walls
              cmpa #KID_FLOOR+HEIGHT_FLOOR_UPPER
              bcc kid_brick_walls
              ldu record
              lda 5,u
              bita #$20
              beq kid_test_flashing_floor
              cmpb #13
              beq kid_solid
              cmpb #17
              beq kid_solid
              cmpb #14
              bcs kid_test_flashing_floor
              cmpb #17
              bcs kid_free
kid_test_flashing_floor:
              lda 7,u
              bita #$80
              beq kid_test_mask
              cmpb #5
              bcs kid_test_mask
              cmpb #27
              bcc kid_test_mask
              ; The original redesigns the floor before solving this gravity.
              lda <kid_phase_gap
              ldb <kid_dy          ; dy>0: Gravity uses the redesigned floor
              jsr KID_FLASHING_FLOOR
              bcs kid_solid
              bra kid_free
kid_test_mask:
              ldu kid_mask_floor
              beq kid_test_gap
              tfr b,a
              anda #7
              ldx #kid_bits
              lda a,x
              lsrb
              lsrb
              lsrb
              bita b,u
              bne kid_solid
              bra kid_free
kid_test_gap:
              cmpb kid_half_floor
              bcs kid_solid
              negb
              addb #31
              cmpb kid_half_floor
              bcs kid_solid
kid_free:
              andcc #$FE
              rts
kid_solid:
              orcc #1
              rts

kid_bits:
              fcb $80,$40,$20,$10,8,4,2,1

; Walls have collided by the outline of the spins.
; block movement during the visible phase used by obstaculo_painel.
kid_brick_walls:
              ldu record
              jsr KID_CRUSHERS_COLLISION
              bcs kid_solid
              tst 5,u
              beq kid_test_panel
              ldx #kid_limits_brick_walls
              pshs a
              lda 5,u
kid_next_brick_wall:
              bita ,x
              beq kid_brick_wall_next
              lda ,s
              cmpa 1,x
              bcs kid_brick_wall_reload
              cmpa 2,x
              bcc kid_brick_wall_reload
              cmpb 3,x
              bcs kid_brick_wall_reload
              cmpb 4,x
              bcc kid_brick_wall_reload
              puls a
              bra kid_solid
kid_brick_wall_reload:
              lda 5,u
kid_brick_wall_next:
              leax 5,x
              cmpx #kid_limits_brick_walls_end
              bne kid_next_brick_wall
              puls a
kid_test_panel:
              pshs a
              lda <kid_phase_panels
              cmpa #14
              bcc kid_without_panel
              lda 7,u
              bita #$40
              beq kid_without_panel
              bita #$20
              bne kid_panel_lower
              puls a
              cmpa #56
              bcs kid_free
              cmpa #104
              bcc kid_free
              bra kid_panel_columns
kid_panel_lower:
              puls a
              cmpa #128
              bcs kid_free
              cmpa #176
              bcc kid_free
kid_panel_columns:
              lda 7,u
              bita #$10
              beq kid_two_panels
              subb #6
              cmpb #24
              bcc kid_free
              bra kid_width_panel
kid_two_panels:
              subb #10
              cmpb #16
              lbcc kid_free
kid_width_panel:
              andb #7
              cmpb #3
              lbcs kid_solid
              jmp kid_free
kid_without_panel:
              leas 1,s
              jmp kid_free

kid_limits_brick_walls:
              fcb 8,48,104,1,5
              fcb 4,48,104,27,31
              fcb 2,120,176,1,5
              fcb 1,120,176,27,31
kid_limits_brick_walls_end:

; The original closes by six steps and opens by three (time of nine).
; The counters recharge frame still keeps the seat out.
kid_phase_flashing:
              lda <kid_phase_gap
              cmpa #6
              rts

; C = feet below the average surface. The ripple only affects the drawing.
kid_check_water:
              lda kid_water_y
              cmpa <kid_y
              rts

; Test your hands against the line corresponding to the drawn rope.
; Hold height remains the same as the rope swings.
kid_try_vine:
              rts
kid_follow_vine:
              bra kid_demo_follow_vine
kid_vine_end:
              rts

; The ZX81 tests the tip of the string before reading the keyboard on the 8 pixel grid.
kid_demo_test_vine:
              tst <kid_stuck
              bne kid_vine_end
              lda kid_vine_y
              cmpa #64
              bne kid_vine_end
              lda <kid_y
              cmpa #72
              bcs kid_vine_end
              cmpa #96
              bhi kid_vine_end
              lda <kid_x
              suba kid_vine_x
              adda #3
              cmpa #6
              bhi kid_vine_end
              clr <kid_direction
              cmpa #3
              bcs kid_demo_grab_vine
              inc <kid_direction
kid_demo_grab_vine:
              jsr kid_interrupt_jump
              inc <kid_stuck
              lda #2
              jsr KID_EFFECT
kid_demo_follow_vine:
              ldb kid_vine_x
              tst <kid_direction
              bne kid_demo_vine_left
              subb #2
              bra kid_demo_vine_position
kid_demo_vine_left:
              addb #2
kid_demo_vine_position:
              stb <kid_x
              lda #96
              sta <kid_y
              rts

; A = Video line on string, B = column. Backbuffer list
; There are two tracks on the anchor, followed by a record per line.
kid_column_of_vine:
              ldb #3
              mul
              ldx kid_vine_saved
              leax d,x
              ldb 4,x
              andb #31
              rts

kid_jump_room:
              jsr kid_zero_movement
              lda #1
              sta <kid_entry_test
              ldb #30
              tst <kid_direction
              beq kid_edge_exit
              ldb #1
kid_edge_exit:
              stb kid_entry_x
              lda <kid_y
              cmpa #128
              lda #KID_FLOOR
              bcs kid_test_edge_exit
              lda #KID_GROUND
kid_test_edge_exit:
              sta <kid_y
              pshs a
              jsr kid_find_edge
              puls a
              bcs kid_exit_found
              sta <kid_y
kid_exit_found:
              tst <kid_direction
              bne kid_room_left
              bra kid_room_right
; Switch over the edge after displaying the current room frame.
kid_swap_room:
              tst kid_message
              bne kid_room_end
              lda <kid_exit
              beq kid_room_end
              ldx #kid_x
              jsr KID_FINISH_EXIT
              bmi kid_room_left
              cmpa #2
              beq kid_room_restart
kid_room_right:
              lda #1
              sta <kid_x
              sta kid_entry_x
              ldd room
              addd #1
              cmpd limit_rooms
              bcs kid_room_ready
              ldd #0
              bra kid_room_ready
kid_room_left:
              lda #30
              sta <kid_x
              sta kid_entry_x
              ldd room
              bne kid_room_backtrack
              ldd limit_rooms
kid_room_backtrack:
              subd #1
kid_room_ready:
              std room
              ; Mounting the other page also advances the rope in the ZX81.
              jsr KID_ADVANCE_VINE
kid_reset_entry:
              lda #$FF             ; entries increase, therefore starts at zero
              sta phase_room
              clr phase_skull
              clr phase_lift
              jmp kid_reset_room
kid_room_end:
              rts
kid_room_restart:
              ldd #1
              std room
              jsr kid_start
              bra kid_reset_entry

kid_draw:
              tst <kid_entry_test
              bpl kid_draw_present
              rts
kid_draw_present:
              tst kid_death
              bne kid_draw_ground
              lda <kid_y
              cmpa #KID_GROUND
              bne kid_draw_ground
              jsr kid_check_water
              bcc kid_draw_ground
              jsr kid_rectangle_sprite
              lda phase_room
              ldb <kid_direction
              lslb
              orb kid_half
              jmp KID_DRAW_SWIM
kid_draw_ground:
              tst kid_half
              beq kid_draw_state
              bra kid_draw_half
kid_draw_state:
              lda kid_death
              beq kid_draw_alive
              cmpa #KID_ROTATION_DEATH+1
              bcs kid_draw_death
              bita #1
              beq kid_end_drawing
kid_draw_alive:
              lda <kid_y
              suba #KID_HEIGHT
              ldb #32
              mul
              ldx hidden_page
              leax d,x
              ldb <kid_x
              decb
              abx
              ldb <kid_pose
              tst <kid_stuck
              beq kid_pose_direction
              ldb #3
kid_pose_direction:
              tst <kid_direction
              beq kid_pose_index
              addb #4
kid_pose_index:
              lslb
              ldu #kid_poses
              ldu b,u
              ldy #kid_lines
              ldb #3
              tst kid_death
              bne kid_draw_flash
kid_paint_alive:
              jmp kid_paint_groups_compiled

kid_draw_flash:
              pshs x
              jsr kid_paint_groups_compiled
              puls x
              leax 1,x
              ldu #kid_glyph_death
              ldy #8
kid_line_of_flash:
              lda ,u+
              sta ,x
              leax 32,x
              leay -1,y
              bne kid_line_of_flash
              rts

kid_draw_death:
              bsr kid_rectangle_sprite
              ldb #KID_ROTATION_DEATH
              subb kid_death
              andb #3
              tst <kid_direction
              beq kid_frame_death
              addb #4
kid_frame_death:
              lslb
              ldu #kid_death_poses
              ldu b,u
              ldy #kid_lines_death
              ldb #4
              jmp kid_paint_groups_compiled
kid_end_drawing:
              rts

kid_draw_half:
              bsr kid_rectangle_sprite
              ldb <kid_pose
              tst <kid_direction
              beq kid_half_index
              addb #3
kid_half_index:
              lslb
              ldu #kid_half_cell_poses
              ldu b,u
              ldy #kid_lines_half
              ldb #4
              jmp kid_paint_groups_compiled

; Origin of the retangle encompassing normal and death poses.
kid_rectangle_sprite:
              lda <kid_y
              suba #KID_HEIGHT
              ldb #32
              mul
              ldx hidden_page
              leax d,x
              tst kid_half
              beq kid_column_entire
              ldb kid_half_column
              bra kid_base_sprite
kid_column_entire:
              ldb <kid_x
              decb
              cmpb #29
              bcs kid_base_sprite
              ldb #28
kid_base_sprite:
              abx
              rts

; --- kid_backbuffer.inc ---
; Each page saves the background of Kid's previous rectangle, four bytes wide by 32 scanlines.
KID_BACKGROUND_A    equ END_A
KID_BACKGROUND_B    equ END_A+128
KID_VINE_A    equ END_A+256
KID_VINE_B    equ KID_VINE_A+240

kid_invalidate_cache:
              ldd #$FFFF
              std kid_cache_a
              std kid_cache_b
              rts

; X = start of hidden page, U = end.
kid_render_frame:
              stx hidden_page
              lda kid_message
              cmpa #2
              bne kid_render_game
              jmp kid_draw_help
kid_render_game:
              clr kid_page_reused
              pshs u
              ldd room
              lslb
              rola
              pshs a,b
              lslb
              rola
              lslb
              rola
              addd ,s++
              ldu #room_zero_preview_record
              leau d,u
              cmpu record
              beq kid_scenery_same_room
              jsr kid_floor_assemble
kid_scenery_same_room:
              stu record
              ldd room
              jsr KID_ENEMIES_PREPARE

              ldx #kid_cache_a
              tst visible_page
              bne kid_cache_selected
              ldx #kid_cache_b
kid_cache_selected:
              stx kid_cache_current
              ldd 6,x
              std kid_vine_saved
              tst kid_message
              beq kid_search_cache
              ldd room
              ora #$80
              cmpd ,x
              bne kid_search_cache
              puls u
              jmp kid_message_in_scenery

kid_search_cache:
              ldd room
              cmpd ,x
              beq kid_restore_background
              std ,x
              puls u
              jsr kid_zero_vine_saved
              jsr kid_draw_scenery
              lda <kid_entry_test
              cmpa #1
              lbne kid_save_background
              lda <kid_y
              pshs a
              jsr kid_find_edge
              puls a
              bcs kid_clear_arrival
              sta <kid_y
              lda #31
              suba kid_entry_x
              sta kid_entry_x
              jsr kid_find_edge
              bcs kid_clear_arrival
              lda #KID_FLOOR
              sta <kid_y
              lda #$FF             ; Show the room without the Kid if both edges fail
              sta <kid_entry_test
              bra kid_save_background
kid_clear_arrival:
              clra
              ldx #kid_x
              jsr KID_ENEMIES_COLLISION
              bcc kid_clear_treasure_arrival
              lda #$FF
              sta ,x               ; deactivate the slot and look for other overlaps
              bra kid_clear_arrival
kid_clear_treasure_arrival:
              jsr kid_collect_treasure
              clr <kid_entry_test
              bra kid_save_background

kid_restore_background:
              inc kid_page_reused
              ldu 4,x
              ldx 2,x
              jsr kid_restore_4x32
kid_restore_objects:
              jsr kid_restore_treasure
              ldx hidden_page
              ldy #kid_count_field
              jsr KID_ENEMIES_RESTORE
              jsr kid_restore_vine
              puls u
              jsr kid_update_scenery
kid_save_background:
              ldx hidden_page
              ldu record
              ldb kid_subframe
              tst kid_death
              beq kid_show_mojarra
              clrb
kid_show_mojarra:
              lda phase_room
              jsr KID_MOJARRA
              ldx hidden_page
              ldy #kid_count_field
              lda kid_subframe
              tst kid_death
              beq kid_show_enemies
              clra
kid_show_enemies:
              jsr KID_ENEMIES_DRAW
kid_save_objects:
              jsr kid_draw_treasure
              jsr kid_draw_points
              tst kid_message
              beq kid_save_sprite
              ldx kid_cache_current
              lda ,x
              ora #$80
              sta ,x
              jmp kid_message_in_scenery
kid_save_sprite:
              jsr kid_rectangle_sprite
              ldu kid_cache_current
              stx 2,u
              ldu 4,u
              ; Start at the end to stack the lines in the order of the cache.
              leau 128,u
              leax 28*32,x
              lda #8
              pshs a
kid_save_lines:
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
              bne kid_save_lines
              leas 1,s
              jmp kid_draw


kid_draw_scenery:
              ldx hidden_page
              jsr clear
              jsr kid_count_field
              ldx hidden_page
              ldu record
              clr kid_only_waves
              jsr render_room
              bra kid_draw_footer

; Each mobile element recomposes only its region.
kid_update_scenery:
              inc kid_erasing_spider
              jsr spiders
              clr kid_erasing_spider
              jsr sky_update
              ldy record
              lda 5,y
              bita #$20
              beq kid_update_panels
              ldx hidden_page
              leax 3342,x          ; platform and rod, columns 14–16
              lda #$80
              ldb #3
              ldy #72
              jsr rectangle
              lda #$DF             ; the bottom platform covers the edge of the footer
              ldy #4
              jsr rectangle
              ldy record
kid_update_panels:
              lda 7,y
              bita #$40
              beq kid_use_bands
              jsr kid_erase_panels
              ldy record
kid_use_bands:
              bra kid_update_bands
kid_draw_footer:
              jsr display_number
              jmp lift

; In light rooms, only the wave band, the moving floor, and the vine change.
kid_update_bands:
              lda 7,y
              bita #3
              beq kid_update_band_floor
              ldx hidden_page
              leax 3072,x          ; 32-line range of mouths
              lda #$80
              ldy #32
              jsr kid_rectangle_wide
              ldy record
kid_update_band_floor:
              lda 5,y
              bita #$C0
              bne kid_erase_floor
              lda 6,y
              anda #$7F
              beq kid_erase_floor
              lda 7,y
              bita #$80
              beq kid_test_lake
kid_erase_floor:
              ldx hidden_page
              leax 3328,x
              lda #$80
              ldb #32
              ldy #HEIGHT_FLOOR_UPPER
              jsr rectangle
kid_test_lake:
              ldu record
              lda 3,u
              bita #$80
              beq kid_update_floor
              ldx hidden_page
              leax 3328,x
              bita #$20
              beq kid_erase_waves
              leax 768,x
kid_erase_waves:
              lda #$80
              ldb #32
              ldy #14
              jsr rectangle
              inc kid_only_waves
              jsr KID_LAKE_INTEGER ; spiders and fish rebuild the water to the footer
              beq kid_do_waves
              clr kid_only_waves
kid_do_waves:
              jsr lake
              clr kid_only_waves
kid_update_floor:
              ldu record
              lda 7,u
              bita #$83
              bne kid_redo_floor
              jsr KID_LAKE_INTEGER
              bne kid_redo_floor
              lda 3,u
              anda #$A0
              cmpa #$80
              beq kid_redo_floor
              lda 6,u
              anda #$7F
              beq kid_redo_floor
              lda 5,u
              bita #$C0
              beq kid_brick_walls_affected
kid_redo_floor:
              jsr floor
kid_brick_walls_affected:
              ldu record
              lda 7,u
              bita #3
              bne kid_redo_brick_walls
              jsr KID_LAKE_INTEGER
              bne kid_redo_brick_walls
              lda 3,u
              anda #$A0
              cmpa #$A0
              bne kid_update_objects
              lda 5,u
              bita #3
              beq kid_update_objects
kid_redo_brick_walls:
              jsr walls
kid_update_objects:
              jsr kid_count_field
              jsr vine
              jsr obstacles
              jsr open_gap_lift
              jsr crocodiles_of_lake
              jsr spiders
              jsr skull_large
              jmp lift


; It only restores the three columns occupied by each panel.
; It crosses the lower strip, and recomposed soon after on that bottom.
kid_erase_panels:
              ldx hidden_page
              leax 1792+6,x
              ldb #3
              bita #$10
              bne kid_art_panel_height
              leax 4,x
              decb
kid_art_panel_height:
              bita #$20
              beq kid_art_panel_empty
              leax 2304,x
              lda 3,y
              bita #$80
              beq kid_art_panel_empty
              bita #$40
              beq kid_art_panel_cyan
              lda #$AF
              bra kid_art_panel_background
kid_art_panel_cyan:
              lda #$DF
              bra kid_art_panel_background
kid_art_panel_empty:
              lda #$80
kid_art_panel_background:
              pshs b
kid_erase_panel:
              pshs x
              ldb #3
              ldy #48
              jsr rectangle
              puls x
              leax 8,x
              dec ,s
              bne kid_erase_panel
              leas 1,s
              rts

; The page only keeps the addresses and bytes covered by the rope.
kid_zero_vine_saved:
              pshs u
              ldu kid_vine_saved
              ldd #0
              std ,u
              puls u,pc
kid_restore_vine:
              ldu kid_vine_saved
kid_restore_stroke:
              ldx ,u++
              beq kid_restored_vine
              lda ,u+
              sta ,x
              bra kid_restore_stroke
kid_restored_vine:
              rts
kid_store_anchor_vine:
              pshs a,b,u
              ldu kid_vine_saved
              leax 15,x
              stx ,u++
              lda ,x+
              sta ,u+
              stx ,u++
              lda ,x
              sta ,u+
              leax -16,x
              stu kid_vine_cursor
              puls a,b,u,pc
kid_paint_segment_vine:
              pshs u
              ldu kid_vine_cursor
kid_paint_stroke_vine:
              stx ,u++
              ldb ,x
              stb ,u+
              sta ,x
              leax 32,x
              leay -1,y
              bne kid_paint_stroke_vine
              stu kid_vine_cursor
              puls u,pc

; U points to the saved bottom, X points to the four-byte rectangle for 32 lines.
kid_restore_4x32:
              lda #8
              pshs a
kid_restore_lines:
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
              bne kid_restore_lines
              leas 1,s
              rts

; Path to lake and footer. X = destination, A = color, Y = height.
kid_rectangle_wide:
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
kid_rectangle_line:
              ; Five blocks of six bytes and the final pair complete the line.
              pshu d,x,y
              pshu d,x,y
              pshu d,x,y
              pshu d,x,y
              pshu d,x,y
              pshu d
              cmpu 3,s
              bne kid_rectangle_line
              puls x
              puls cc
              leas 2,s
              ldy #0
              ldb #32
              puls u,pc

kid_cache_a:
              fdb $FFFF,0,KID_BACKGROUND_A,KID_VINE_A,0,KID_TREASURE_A
kid_cache_b:
              fdb $FFFF,0,KID_BACKGROUND_B,KID_VINE_B,0,KID_TREASURE_B
kid_cache_current:
              fdb 0
kid_vine_saved:
              fdb 0
kid_vine_cursor:
              fdb 0
kid_only_waves:
              fcb 0
kid_page_reused:
              fcb 0

; The normal step equals the six silent capture fields.
; Book the last field for SAM recharge after programming F4.
kid_count_field:
              tst <kid_fps_pending
              beq kid_counted_field
              clr <kid_fps_pending
              inc kid_fields
              jmp KID_EFFECTS_FIELD
kid_counted_field:
              rts
kid_synchronize:
              bsr kid_count_field
              lda #3
              tst kid_subframe
              bne kid_cadence_ready
              lda #6
              ldb kid_death
              beq kid_cadence_movement
              cmpb #KID_ROTATION_DEATH+1
              bcc kid_cadence_flash
              lda #8
              bra kid_cadence_ready
kid_cadence_flash:
              lda #4
              bra kid_cadence_ready
kid_cadence_movement:
              tst kid_message
              bne kid_cadence_ready
              jsr KID_CADENCE_ZX81
kid_cadence_ready:
              suba <kid_fps_elapsed
              bcs kid_program_page
              cmpa #2
              bcs kid_program_page
              deca
kid_wait_field:
              pshs a
              jsr wait_field
              puls a
              deca
              bne kid_wait_field
kid_program_page:
              rts
kid_fields:
              fcb 0
; --- kid_mensagem.inc ---
; The end lines of GAME are SG24 on the still lively scene.
kid_message_in_scenery:
              ldb kid_message_lines
              cmpb #16
              bcc kid_message_third
              inc kid_message_lines
              cmpb #8
              bcs kid_message_first
              ldb #2
              bra kid_show_end
kid_message_first:
              ldb #1
              bra kid_show_end
kid_message_third:
              tst kid_demo_mode
              beq kid_message_third_ready
              inc kid_message_lines
kid_message_third_ready:
              ldb #3
kid_show_end:
              cmpb kid_message_stage
              beq kid_end_without_sound
              lda #8
              jsr KID_EFFECT
kid_end_without_sound:
              stb kid_message_stage
              ldu #kid_end_bands
kid_next_band:
              lda ,u+
              beq kid_read_message
              cmpa kid_message_stage
              bhi kid_read_message
              ldb ,u+
              pshs b
              ldd ,u++
              addd hidden_page
              tfr d,x
              ldy ,u++
              pshs u
              tfr y,u
              ldb 2,s
              ldy #5
              bsr kid_band_sg24
              puls u
              leas 1,s
              bra kid_next_band

kid_band_sg24:
              pshs x,b
kid_band_pixel:
              lda ,u+
              sta ,x
              sta 32,x
              leax 1,x
              decb
              bne kid_band_pixel
              puls b,x
              leax 64,x
              leay -1,y
              bne kid_band_sg24
              rts

kid_draw_help:
              jsr clear
              lda #4
              sta kid_message_stage
              ldx hidden_page
              leax 1924,x
              ldu #kid_text_help
              ldb #24
              ldy #4
              jsr scene_text
kid_read_message:
              pshs cc
              orcc #$50
              lda kid_message_stage
              cmpa #3
              bcs kid_message_end
              clra
              sta KEYBOARD_COLUMNS
              lda KEYBOARD_LINES
              anda #$7F
              cmpa #$7F
              bne kid_message_pressed
              lda #1
              sta kid_message_key
              bra kid_restore_keyboard
kid_message_pressed:
              tst kid_message_key
              beq kid_restore_keyboard
              clr kid_message_key
              lda #$FD
              sta KEYBOARD_COLUMNS
              lda KEYBOARD_LINES
              bita #2
              bne kid_message_restart
              lda #2
              sta kid_message
              bra kid_restore_keyboard
kid_message_restart:
              clr kid_demo_mode
              jsr KID_CLOCK_START
              clr kid_message
              ldd #1
              std room
              bsr kid_new_game
              clr phase_skull
              clr phase_lift
              lda #$FF
              sta phase_room
kid_restore_keyboard:
              lda #$7F
              sta KEYBOARD_COLUMNS
kid_message_end:
              puls cc,pc

kid_message:
              fcb 0
kid_message_lines:
              fcb 0
kid_message_stage:
              fcb 0
kid_message_key:
              fcb 0
; --- kid_tesouros.inc ---
; One mark per room in RAM, separate from the original records.
KID_TREASURES       equ KID_VINE_B+240
KID_TREASURE_A     equ KID_TREASURES+40
KID_TREASURE_B     equ KID_TREASURE_A+120

kid_new_game:
              ldx #KID_TREASURES
kid_clear_treasures:
              clr ,x+
              cmpx #KID_TREASURES+40
              bne kid_clear_treasures
              ldd #$3030
              std scoreboard+7
              std scoreboard+9
              std scoreboard+11
              lda #$39
              sta scoreboard+31
              jmp kid_start

; X = byte of the room, A = mask to mark or consult.
kid_bit_treasure:
              ldd room
              andb #7
              ldx #kid_bits
              lda b,x
              pshs a
              ldd room
              ; Index room/8 to 000..313. Keep the calculation without ROR,
              ; whose signed offset in Ghidra’s 6809 SLEIGH
              ; invalidates the verification of treasures in rooms 128.255.
              lsrb
              lsrb
              lsrb
              tsta
              beq kid_index_treasure
              orb #32
kid_index_treasure:
              ldx #KID_TREASURES
              leax b,x
              puls a,pc

; A = attribute, B = type.
kid_treasure_available:
              ldu record
              lda 3,u
              bita #$10
              bne kid_treasure_absent
              tfr a,b
              andb #7
              beq kid_treasure_absent
              pshs a,b
              bsr kid_bit_treasure
              bita ,x
              puls a,b
              bne kid_treasure_absent
              orcc #1
              rts
kid_treasure_absent:
              andcc #$FE
              rts

kid_collect_treasure:
              lda <kid_x
              cmpa #25
              bcs kid_outside_treasure
              cmpa #30
              bcs kid_test_treasure
kid_outside_treasure:
              rts
kid_test_treasure:
              bsr kid_treasure_available
              bcc kid_outside_treasure
              stb kid_kind_treasure
              ldx #kid_treasure_masks
              decb
              lslb
              ldu b,x
              ldb ,u+
              stb kid_lines_treasure
              bita #8
              bne kid_pickup_lower
              lda #68
              bra kid_pickup_height
kid_pickup_lower:
              lda #140
kid_pickup_height:
              sta kid_top_treasure
              ldb <kid_pose
              tst <kid_stuck
              beq kid_pickup_direction
              ldb #3
kid_pickup_direction:
              tst <kid_direction
              beq kid_pickup_pose
              addb #4
kid_pickup_pose:
              lda #32
              mul
              ldx #kid_masks_collision
              leax d,x
              ldb #32
              lda <kid_y
              suba #KID_HEIGHT
              suba kid_top_treasure
              bcc kid_pickup_below
              nega
              cmpa #32
              bcc kid_without_pickup
              leax a,x
              ldb #32
              pshs a
              subb ,s+
              bra kid_pickup_intersection
kid_pickup_below:
              cmpa kid_lines_treasure
              bcc kid_without_pickup
              leau a,u
              nega
              adda kid_lines_treasure
              sta kid_lines_treasure
kid_pickup_intersection:
              cmpb kid_lines_treasure
              bcs kid_pickup_count
              ldb kid_lines_treasure
kid_pickup_count:
              stb kid_lines_treasure
kid_pickup_line:
              lda ,x+
              ldb <kid_x
              subb #27
              beq kid_pickup_test
              bmi kid_pickup_left
kid_pickup_right:
              lsra
              lsra
              decb
              bne kid_pickup_right
              bra kid_pickup_test
kid_pickup_left:
              lsla
              lsla
              incb
              bne kid_pickup_left
kid_pickup_test:
              bita ,u+
              bne kid_mark_treasure
              dec kid_lines_treasure
              bne kid_pickup_line
kid_without_pickup:
              rts

; Type 1 is worth 1,000, 2 is worth 2,000, up to 7, as in ZX81.
kid_mark_treasure:
              jsr kid_bit_treasure
              ora ,x
              sta ,x
              tst <kid_entry_test
              bne kid_points_end   ; discard by overlay in jump with Enter
              lda #5
              jsr KID_EFFECT
              ldx #scoreboard+9
              lda ,x
              adda kid_kind_treasure
kid_add_digit:
              cmpa #$3A
              bcs kid_write_points
              suba #10
              sta ,x
              cmpx #scoreboard+7
              beq kid_points_end
              lda ,-x
              inca
              bra kid_add_digit
kid_write_points:
              sta ,x
kid_points_end:
              rts

kid_draw_points:
              ldx hidden_page
              leax 5767,x
              ldu #scoreboard+7
              ldb #6
              jsr KID_POINTS_DEMO
              ldy #1
              jsr scene_text
              lda <kid_code
              cmpa #KID_TESTS
              beq kid_points_end
              ldx hidden_page
              leax 5791,x
              ldu #scoreboard+31
              ldb #1
              ldy #1
              jmp scene_text

; The bottom under the treasure and conserved to take the graph in the same step.
kid_draw_treasure:
              ldu kid_cache_current
              ldd #0
              std 8,u
              jsr kid_treasure_available
              bcc kid_without_treasure_visible
              ldx hidden_page
              bita #8
              bne kid_save_treasure_lower
              leax 2202,x
              bra kid_save_treasure
kid_save_treasure_lower:
              leax 4506,x
kid_save_treasure:
              ldu kid_cache_current
              stx 8,u
              ldu 10,u
              ldy #40
kid_save_line_treasure:
              ldd ,x
              std ,u++
              lda 2,x
              sta ,u+
              leax 32,x
              leay -1,y
              bne kid_save_line_treasure
              jmp treasure
kid_without_treasure_visible:
              rts

kid_restore_treasure:
              ldu kid_cache_current
              ldx 8,u
              beq kid_restored_treasure
              ldu 10,u
              ldy #40
kid_restore_line_treasure:
              ldd ,u++
              std ,x
              lda ,u+
              sta 2,x
              leax 32,x
              leay -1,y
              bne kid_restore_line_treasure
kid_restored_treasure:
              rts

kid_kind_treasure:
              fcb 0
kid_lines_treasure:
              fcb 0
kid_top_treasure:
              fcb 0
; --- kid_aranhas.inc ---
; In each frame the drawing routine registers central column and height of the
; The green mask of the body excludes the beige thread from the colisao.
kid_phase_spider:
              lda phase_room
              rts

kid_record_spider:
              pshs a,x
              tfr x,d
              andb #31
              ldx kid_spider_cursor
              stb ,x+
              lda ,s
              sta ,x+
              stx kid_spider_cursor
              puls a,x,pc

kid_collision_spiders:
              ldb kid_num_spiders
              beq kid_without_collision_spider
              pshs b
              ldy #kid_spider_positions
kid_test_spider:
              lda <kid_x
              suba ,y
              adda #3
              cmpa #7
              bcc kid_next_collision_spider
              ldx #kid_bits
              lda a,x
              sta kid_spider_bit
              ldu #kid_spider_mask_closed
              bsr kid_phase_spider
              bita #1
              beq kid_height_spider
              ldu #kid_spider_mask_open
kid_height_spider:
              lda <kid_y
              suba #KID_HEIGHT
              suba 1,y
              bcc kid_overlay_spider
              lda <kid_y
              suba 1,y
              bcs kid_next_collision_spider
              beq kid_next_collision_spider
              bra kid_spider_count
kid_overlay_spider:
              cmpa #kid_spider_mask_closed_end-kid_spider_mask_closed
              bcc kid_next_collision_spider
              leau a,u
              nega
              adda #kid_spider_mask_closed_end-kid_spider_mask_closed
              cmpa #KID_HEIGHT
              bcs kid_spider_count
              lda #KID_HEIGHT
kid_spider_count:
              tfr a,b
              lda kid_spider_bit
kid_spider_line:
              bita ,u+
              bne kid_touched_spider
              decb
              bne kid_spider_line
kid_next_collision_spider:
              leay 2,y
              dec ,s
              bne kid_test_spider
              leas 1,s
kid_without_collision_spider:
              andcc #$FE
              rts
kid_touched_spider:
              leas 1,s
              orcc #1
              rts

kid_num_spiders:
              fcb 0
kid_spider_positions:
              fcb 0,0,0,0,0,0
kid_spider_cursor:
              fdb 0
kid_spider_bit:
              fcb 0

kid_mask_floor:
              fdb 0
kid_half_floor:
              fcb 0
kid_phase_floor:
              fcb 0
kid_lift_y:
              fcb 0
kid_lift_previous:
              fcb 0
kid_vine_x:
              fcb 0
kid_vine_y:
              fcb 0
kid_vine_height:
              fcb 0
kid_vine_candidate:
              fcb 0
kid_vine_sample:
              fcb 0
kid_entry_x:
              fcb 0
kid_death:
              fcb 0
kid_lift_active:
              fcb 0
kid_water_y:
              fcb 0
kid_phase_fall:
              fcb 0
kid_origin_fall:
              fcb 0
kid_origin:
              fdb 0
kid_origin_vine:
              fcb 0
kid_half:
              fcb 0
kid_half_column:
              fcb 0
kid_subframe:
              fcb 0
display_number:
              ldx hidden_page
              leax 5632,x          ; bottom track first line, y=176
              lda #$DF             ; Cyan band of the SG24 wheel
              ldb #32
              ldy #4
              jsr rectangle
              ldd room
              ldx #scoreboard+20
              ldu #100
              bsr digit_decimal
              ldu #10
              bsr digit_decimal
              orb #$30
              stb ,x
              ldx hidden_page
              leax 5760,x
              ldu #scoreboard
              ldb #32
              ldy #1
              lda <kid_code
              cmpa #KID_TESTS
              beq display_infinite
              jmp scene_text

display_infinite:
              ldb #14
              jsr scene_text
              leax -370,x          ; go back to the first row and advance 14 columns
              ldu #scoreboard+15
              ldb #8
              ldy #1
              jsr scene_text
              leax -376,x          ; first line, after the room number
              ldu #text_infinite
              ldb #10
              ldy #1
              jmp scene_text
text_infinite:
              fcb $20,$09,$0E,$06,$09,$0E,$09,$14,$05,$20

digit_decimal:
              pshs a
              lda #$30
              sta ,x
              puls a
              pshs u
subtract_digit:
              cmpd ,s
              bcs end_digit
              subd ,s
              inc ,x
              bra subtract_digit
end_digit:
              puls u
              leax 1,x
              rts

hidden_page:
              fdb 0
record:
              fdb 0
vine_mirror:
              fcb 0
color_wave:
              fcb 0
phase_wave:
              fcb 0
color_floor:
              fcb 0
mask_wall:
              fcb 0
phase_wall:
              fcb 0
spiders_heights:
              fcb 0
panels_remaining:
              fcb 0
; SCORE  000000  ROOM 001  LIVES 9
scoreboard:
    fcb $13,$03,$0F,$12,$05,$20,$20,$30,$30,$30,$30,$30,$30,$20,$20,$12
    fcb $0F,$0F,$0D,$20,$30,$30,$31,$20,$20,$0C,$09,$16,$05,$13,$20,$39

state_keys:
              fcb 0
room:
              fdb 0
visible_page:
              fcb 0
limit_rooms:
              fdb 0
phase_room:
              fcb 0


count_rooms equ 313
; The forecast record of 000 occupies the ten bytes immediately before 001.
room_zero_preview_record:
    fcb $00,$00,$00,$00,$40,$0A,$06,$00,$75,$00
room_records:
    fcb $00,$00,$00,$00,$41,$00,$02,$00,$75,$00  ; record 001
    fcb $00,$00,$00,$00,$42,$00,$03,$00,$75,$00  ; record 002
    fcb $00,$00,$01,$00,$43,$00,$04,$00,$75,$00  ; record 003
    fcb $D1,$00,$10,$00,$44,$00,$04,$00,$75,$00  ; record 004
    fcb $00,$00,$01,$00,$45,$00,$05,$00,$71,$00  ; record 005
    fcb $00,$00,$00,$01,$46,$00,$00,$00,$72,$00  ; record 006
    fcb $00,$00,$01,$00,$00,$00,$06,$04,$72,$00  ; record 007
    fcb $00,$00,$00,$A0,$00,$00,$06,$04,$00,$00  ; record 008
    fcb $C2,$00,$10,$00,$47,$00,$07,$00,$71,$00  ; record 009
    fcb $00,$00,$00,$A0,$48,$00,$88,$00,$00,$00  ; record 010
    fcb $71,$00,$00,$02,$49,$00,$04,$00,$3D,$BD  ; record 011
    fcb $00,$00,$00,$00,$4A,$26,$09,$00,$00,$00  ; record 012
    fcb $3D,$BD,$01,$00,$4B,$00,$02,$00,$79,$00  ; record 013
    fcb $72,$00,$01,$00,$4C,$00,$02,$00,$42,$C2  ; record 014
    fcb $C4,$00,$00,$0B,$4D,$38,$09,$00,$00,$00  ; record 015
    fcb $00,$00,$00,$00,$4E,$01,$8A,$00,$34,$94  ; record 016
    fcb $00,$00,$00,$A0,$4F,$00,$0B,$02,$00,$00  ; record 017
    fcb $35,$00,$10,$00,$70,$00,$0C,$00,$73,$00  ; record 018
    fcb $00,$00,$00,$84,$00,$00,$86,$0C,$00,$00  ; record 019
    fcb $D5,$00,$12,$00,$51,$00,$00,$00,$25,$05  ; record 020
    fcb $00,$00,$00,$00,$08,$00,$02,$00,$44,$B4  ; record 021
    fcb $82,$62,$21,$00,$72,$00,$07,$00,$62,$82  ; record 022
    fcb $53,$D3,$11,$00,$53,$00,$8D,$00,$53,$D3  ; record 023
    fcb $54,$D4,$10,$00,$54,$00,$08,$00,$7D,$00  ; record 024
    fcb $72,$00,$30,$00,$55,$00,$04,$00,$B9,$D9  ; record 025
    fcb $00,$00,$00,$E0,$76,$00,$0E,$00,$00,$00  ; record 026
    fcb $3C,$8C,$03,$05,$57,$00,$02,$00,$5D,$AD  ; record 027
    fcb $B2,$00,$AD,$00,$58,$00,$04,$00,$32,$00  ; record 028
    fcb $4C,$AD,$00,$00,$59,$00,$00,$00,$4D,$AC  ; record 029
    fcb $00,$00,$00,$00,$7A,$23,$09,$00,$00,$00  ; record 030
    fcb $22,$72,$33,$00,$5B,$26,$09,$00,$93,$C3  ; record 031
    fcb $0D,$ED,$07,$0E,$7C,$00,$0B,$00,$42,$00  ; record 032
    fcb $6F,$8F,$00,$00,$5D,$00,$02,$00,$4F,$AF  ; record 033
    fcb $00,$00,$00,$00,$16,$00,$01,$00,$00,$00  ; record 034
    fcb $00,$00,$0D,$0F,$00,$00,$01,$00,$25,$00  ; record 035
    fcb $43,$B3,$0D,$00,$5E,$00,$88,$00,$C2,$A1  ; record 036
    fcb $39,$72,$00,$03,$65,$38,$09,$00,$AC,$D1  ; record 037
    fcb $C5,$00,$A0,$00,$49,$31,$09,$00,$5D,$00  ; record 038
    fcb $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; record 039
    fcb $00,$00,$00,$E0,$42,$00,$0F,$0B,$00,$00  ; record 040
    fcb $00,$00,$00,$09,$00,$22,$90,$04,$B6,$00  ; record 041
    fcb $00,$00,$00,$00,$00,$00,$82,$64,$00,$00  ; record 042
    fcb $12,$32,$00,$00,$00,$30,$11,$04,$D4,$F4  ; record 043
    fcb $00,$00,$00,$A0,$A4,$00,$0B,$80,$00,$00  ; record 044
    fcb $00,$00,$01,$02,$48,$80,$92,$00,$6C,$8C  ; record 045
    fcb $00,$00,$00,$00,$4B,$00,$13,$00,$77,$00  ; record 046
    fcb $2C,$4C,$01,$04,$6D,$00,$14,$00,$77,$00  ; record 047
    fcb $57,$D7,$AA,$00,$CE,$00,$02,$00,$87,$A7  ; record 048
    fcb $52,$D2,$70,$C0,$80,$00,$15,$08,$00,$00  ; record 049
    fcb $86,$B6,$00,$07,$00,$00,$16,$04,$1D,$3D  ; record 050
    fcb $22,$89,$3D,$00,$6F,$20,$17,$00,$95,$00  ; record 051
    fcb $04,$F4,$04,$00,$52,$00,$18,$00,$41,$C1  ; record 052
    fcb $3B,$7B,$00,$00,$74,$3C,$19,$00,$AB,$DB  ; record 053
    fcb $00,$00,$00,$00,$00,$31,$1A,$04,$1C,$5B  ; record 054
    fcb $27,$D7,$30,$E0,$63,$00,$9B,$01,$00,$00  ; record 055
    fcb $B2,$00,$FE,$00,$56,$00,$15,$00,$32,$00  ; record 056
    fcb $98,$00,$A1,$05,$73,$00,$15,$00,$58,$88  ; record 057
    fcb $00,$00,$00,$AB,$18,$00,$82,$00,$00,$00  ; record 058
    fcb $5B,$9B,$00,$A0,$5A,$00,$80,$08,$00,$00  ; record 059
    fcb $7A,$00,$10,$00,$55,$00,$0A,$00,$5A,$8A  ; record 060
    fcb $00,$00,$00,$00,$19,$20,$1C,$00,$3A,$94  ; record 061
    fcb $6E,$9E,$00,$00,$00,$00,$1D,$00,$6E,$9E  ; record 062
    fcb $00,$00,$00,$0E,$05,$00,$01,$00,$00,$00  ; record 063
    fcb $2E,$4E,$D9,$00,$77,$00,$1E,$00,$BA,$00  ; record 064
    fcb $85,$65,$20,$00,$C6,$40,$1F,$70,$24,$DE  ; record 065
    fcb $B2,$D2,$17,$00,$6C,$30,$01,$00,$B2,$D2  ; record 066
    fcb $00,$00,$00,$00,$14,$31,$20,$00,$00,$00  ; record 067
    fcb $7C,$00,$00,$A0,$DC,$40,$8F,$00,$76,$00  ; record 068
    fcb $B4,$D4,$10,$00,$4A,$03,$09,$00,$63,$73  ; record 069
    fcb $4D,$CD,$CE,$00,$79,$00,$02,$00,$2F,$4F  ; record 070
    fcb $4B,$BF,$11,$00,$D8,$00,$A1,$00,$4E,$B1  ; record 071
    fcb $00,$00,$00,$C0,$BD,$00,$21,$00,$00,$00  ; record 072
    fcb $00,$00,$00,$03,$00,$00,$82,$00,$00,$00  ; record 073
    fcb $55,$C5,$33,$00,$5E,$00,$22,$00,$1A,$8A  ; record 074
    fcb $64,$E7,$1D,$00,$7B,$00,$05,$00,$0A,$38  ; record 075
    fcb $00,$00,$00,$87,$00,$00,$23,$0C,$00,$00  ; record 076
    fcb $D9,$00,$05,$00,$00,$00,$00,$04,$09,$29  ; record 077
    fcb $32,$B2,$33,$00,$48,$40,$09,$00,$08,$E8  ; record 078
    fcb $7B,$00,$06,$00,$89,$80,$04,$00,$1B,$0B  ; record 079
    fcb $AE,$00,$00,$03,$50,$00,$A4,$00,$A1,$D1  ; record 080
    fcb $27,$47,$54,$00,$71,$00,$25,$00,$23,$43  ; record 081
    fcb $E4,$00,$00,$C0,$62,$00,$26,$08,$00,$00  ; record 082
    fcb $A2,$00,$00,$01,$C1,$22,$89,$00,$32,$A7  ; record 083
    fcb $00,$00,$00,$0A,$1C,$30,$01,$00,$9C,$AC  ; record 084
    fcb $4A,$B8,$31,$00,$08,$00,$8B,$80,$62,$8C  ; record 085
    fcb $00,$00,$0B,$00,$6E,$40,$27,$00,$E5,$C5  ; record 086
    fcb $00,$00,$00,$00,$00,$30,$28,$04,$AD,$DD  ; record 087
    fcb $6F,$9B,$00,$00,$56,$39,$29,$00,$4E,$84  ; record 088
    fcb $00,$00,$0D,$00,$7E,$03,$19,$00,$3A,$00  ; record 089
    fcb $B4,$D4,$90,$A9,$CC,$00,$8C,$00,$7F,$A1  ; record 090
    fcb $00,$00,$00,$01,$00,$03,$21,$74,$5D,$9D  ; record 091
    fcb $E5,$00,$33,$00,$85,$00,$95,$50,$E5,$00  ; record 092
    fcb $00,$00,$03,$00,$4D,$00,$2A,$00,$78,$00  ; record 093
    fcb $6E,$9E,$00,$00,$4F,$00,$00,$00,$6B,$96  ; record 094
    fcb $22,$00,$EE,$00,$7D,$01,$00,$00,$0A,$3A  ; record 095
    fcb $27,$00,$20,$A3,$44,$00,$02,$08,$00,$00  ; record 096
    fcb $00,$00,$01,$00,$04,$26,$09,$00,$D3,$00  ; record 097
    fcb $02,$00,$DF,$0E,$60,$00,$2B,$00,$93,$B2  ; record 098
    fcb $34,$74,$00,$00,$41,$00,$AC,$70,$64,$A4  ; record 099
    fcb $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; record 100
    fcb $57,$A7,$00,$00,$1F,$00,$2D,$00,$00,$00  ; record 101
    fcb $00,$00,$00,$04,$04,$38,$89,$00,$AC,$CD  ; record 102
    fcb $9D,$BD,$00,$0C,$42,$04,$2E,$00,$1D,$4D  ; record 103
    fcb $5C,$DC,$00,$00,$C5,$39,$09,$50,$2C,$4C  ; record 104
    fcb $74,$AE,$00,$00,$00,$00,$AF,$04,$44,$54  ; record 105
    fcb $53,$BF,$30,$00,$43,$22,$09,$00,$83,$93  ; record 106
    fcb $00,$00,$00,$07,$67,$22,$09,$00,$DB,$00  ; record 107
    fcb $32,$00,$A0,$00,$0C,$00,$12,$00,$B4,$E4  ; record 108
    fcb $2D,$6D,$03,$0D,$44,$00,$B0,$00,$2D,$6D  ; record 109
    fcb $05,$EC,$0D,$00,$10,$30,$31,$00,$38,$68  ; record 110
    fcb $00,$00,$00,$A0,$00,$00,$32,$06,$61,$81  ; record 111
    fcb $58,$00,$7A,$03,$46,$00,$0F,$03,$58,$88  ; record 112
    fcb $00,$00,$00,$E0,$48,$00,$B3,$08,$00,$00  ; record 113
    fcb $52,$32,$55,$00,$69,$00,$00,$00,$52,$32  ; record 114
    fcb $3B,$00,$03,$02,$4A,$03,$8B,$80,$5A,$8A  ; record 115
    fcb $A9,$C9,$E0,$80,$4B,$00,$B4,$08,$00,$00  ; record 116
    fcb $1C,$E2,$00,$C0,$24,$00,$02,$00,$00,$00  ; record 117
    fcb $BC,$EC,$00,$A0,$8C,$00,$B5,$50,$00,$00  ; record 118
    fcb $C2,$E2,$00,$00,$00,$22,$36,$64,$83,$D3  ; record 119
    fcb $6D,$8D,$00,$89,$54,$0C,$82,$00,$00,$00  ; record 120
    fcb $02,$E2,$01,$00,$4F,$00,$02,$03,$BF,$00  ; record 121
    fcb $59,$A9,$03,$00,$1B,$00,$37,$00,$32,$00  ; record 122
    fcb $BC,$FC,$00,$0F,$00,$00,$38,$00,$BC,$F4  ; record 123
    fcb $23,$D3,$00,$00,$00,$00,$01,$64,$23,$D3  ; record 124
    fcb $02,$32,$FE,$00,$4E,$00,$39,$00,$92,$C2  ; record 125
    fcb $00,$00,$03,$0F,$10,$38,$31,$00,$5B,$BB  ; record 126
    fcb $2A,$8A,$30,$0F,$50,$00,$3A,$00,$00,$00  ; record 127
    fcb $00,$00,$00,$0F,$00,$00,$BB,$04,$00,$00  ; record 128
    fcb $26,$56,$00,$07,$F1,$41,$16,$00,$25,$45  ; record 129
    fcb $87,$B7,$0C,$07,$92,$02,$00,$00,$87,$B7  ; record 130
    fcb $21,$00,$C0,$A7,$73,$00,$02,$08,$00,$00  ; record 131
    fcb $A8,$D8,$70,$80,$75,$00,$3C,$00,$02,$22  ; record 132
    fcb $82,$62,$22,$00,$96,$00,$3D,$00,$82,$62  ; record 133
    fcb $00,$00,$00,$00,$00,$03,$BE,$05,$68,$88  ; record 134
    fcb $CC,$F4,$01,$A0,$00,$00,$BF,$04,$FE,$00  ; record 135
    fcb $49,$B9,$00,$00,$46,$00,$02,$00,$49,$B9  ; record 136
    fcb $3D,$AD,$00,$00,$44,$00,$02,$00,$3D,$AD  ; record 137
    fcb $41,$B1,$00,$00,$46,$00,$02,$00,$41,$B1  ; record 138
    fcb $46,$B6,$00,$00,$44,$00,$02,$00,$46,$B6  ; record 139
    fcb $43,$B3,$00,$00,$46,$00,$02,$00,$43,$B3  ; record 140
    fcb $4B,$BB,$00,$00,$44,$00,$02,$00,$4B,$BB  ; record 141
    fcb $44,$B4,$00,$00,$46,$00,$02,$00,$44,$B4  ; record 142
    fcb $47,$B7,$00,$00,$44,$00,$02,$00,$47,$B7  ; record 143
    fcb $4E,$BE,$00,$00,$46,$00,$02,$00,$4E,$BE  ; record 144
    fcb $4C,$BC,$00,$00,$44,$00,$02,$00,$4C,$BC  ; record 145
    fcb $4F,$BF,$00,$00,$46,$00,$02,$00,$4F,$BF  ; record 146
    fcb $72,$00,$11,$00,$84,$00,$02,$00,$72,$00  ; record 147
    fcb $75,$00,$11,$00,$86,$00,$02,$00,$75,$00  ; record 148
    fcb $78,$00,$11,$00,$84,$00,$02,$00,$78,$00  ; record 149
    fcb $7A,$00,$11,$00,$86,$00,$02,$00,$7A,$00  ; record 150
    fcb $00,$00,$00,$09,$4F,$20,$09,$00,$00,$00  ; record 151
    fcb $00,$00,$00,$01,$6E,$00,$0C,$00,$00,$00  ; record 152
    fcb $00,$00,$00,$02,$4E,$00,$40,$00,$00,$00  ; record 153
    fcb $00,$00,$00,$03,$6E,$00,$41,$00,$00,$00  ; record 154
    fcb $00,$00,$00,$04,$4E,$00,$42,$00,$00,$00  ; record 155
    fcb $00,$00,$00,$05,$6E,$00,$43,$00,$00,$00  ; record 156
    fcb $00,$00,$00,$06,$4E,$00,$44,$00,$00,$00  ; record 157
    fcb $00,$00,$00,$07,$6E,$00,$45,$00,$00,$00  ; record 158
    fcb $48,$A8,$03,$00,$4E,$04,$02,$61,$21,$C2  ; record 159
    fcb $00,$00,$00,$00,$25,$0C,$02,$00,$D4,$00  ; record 160
    fcb $02,$E2,$04,$00,$04,$00,$0F,$00,$B2,$D2  ; record 161
    fcb $7D,$F5,$00,$00,$00,$30,$46,$04,$73,$AD  ; record 162
    fcb $58,$98,$03,$00,$00,$00,$01,$03,$58,$98  ; record 163
    fcb $81,$B1,$03,$01,$B7,$31,$20,$00,$21,$51  ; record 164
    fcb $43,$D3,$00,$00,$00,$22,$47,$04,$9A,$BA  ; record 165
    fcb $BF,$00,$30,$A0,$58,$00,$48,$00,$00,$00  ; record 166
    fcb $6E,$D4,$00,$C0,$00,$00,$49,$0C,$00,$00  ; record 167
    fcb $5C,$9C,$00,$00,$5C,$03,$8B,$80,$5C,$9C  ; record 168
    fcb $00,$00,$00,$00,$7A,$23,$CA,$00,$4D,$AD  ; record 169
    fcb $52,$D2,$11,$00,$59,$00,$00,$00,$52,$D2  ; record 170
    fcb $4A,$AA,$30,$00,$7B,$00,$4B,$00,$72,$F5  ; record 171
    fcb $BC,$00,$05,$03,$5D,$00,$4C,$00,$2C,$0C  ; record 172
    fcb $F4,$00,$00,$04,$00,$20,$98,$04,$5E,$8E  ; record 173
    fcb $00,$00,$00,$8B,$18,$00,$01,$00,$00,$00  ; record 174
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; record 175
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; record 176
    fcb $00,$00,$00,$00,$1F,$00,$01,$00,$00,$00  ; record 177
    fcb $18,$48,$00,$00,$7E,$31,$4D,$00,$00,$00  ; record 178
    fcb $4F,$AF,$00,$00,$5D,$00,$02,$00,$6F,$8F  ; record 179
    fcb $42,$00,$70,$A6,$7C,$00,$00,$00,$00,$00  ; record 180
    fcb $25,$00,$DD,$07,$41,$00,$15,$00,$25,$00  ; record 181
    fcb $00,$00,$00,$A0,$10,$00,$CE,$08,$00,$00  ; record 182
    fcb $00,$00,$00,$E0,$46,$00,$4F,$58,$00,$00  ; record 183
    fcb $00,$00,$00,$81,$68,$80,$92,$08,$00,$00  ; record 184
    fcb $00,$00,$00,$00,$00,$03,$18,$07,$6D,$8D  ; record 185
    fcb $23,$53,$33,$00,$49,$26,$09,$00,$92,$D1  ; record 186
    fcb $8D,$B3,$03,$03,$54,$39,$09,$00,$24,$54  ; record 187
    fcb $2F,$5F,$00,$0D,$56,$26,$09,$00,$8B,$BB  ; record 188
    fcb $C8,$00,$A0,$00,$4B,$39,$09,$00,$36,$64  ; record 189
    fcb $22,$00,$DA,$00,$4D,$26,$09,$00,$C2,$00  ; record 190
    fcb $84,$B4,$09,$00,$50,$39,$09,$00,$92,$B2  ; record 191
    fcb $A6,$C6,$A3,$00,$51,$26,$09,$00,$36,$C6  ; record 192
    fcb $9C,$BC,$03,$02,$52,$39,$09,$00,$29,$59  ; record 193
    fcb $22,$00,$D0,$E0,$76,$00,$0E,$00,$00,$00  ; record 194
    fcb $25,$00,$D0,$A0,$D9,$00,$80,$00,$00,$00  ; record 195
    fcb $00,$00,$03,$03,$00,$00,$50,$00,$D7,$00  ; record 196
    fcb $00,$00,$00,$0B,$00,$22,$D1,$04,$B5,$00  ; record 197
    fcb $00,$00,$00,$C0,$04,$00,$52,$08,$00,$00  ; record 198
    fcb $E9,$00,$00,$0D,$12,$22,$53,$00,$39,$59  ; record 199
    fcb $00,$00,$00,$00,$7F,$00,$01,$00,$00,$00  ; record 200
    fcb $77,$00,$00,$0F,$00,$00,$D4,$00,$77,$00  ; record 201
    fcb $7C,$00,$00,$00,$00,$00,$01,$00,$00,$00  ; record 202
    fcb $00,$00,$0C,$00,$00,$00,$01,$00,$42,$C2  ; record 203
    fcb $00,$00,$0F,$00,$00,$00,$01,$00,$4A,$CA  ; record 204
    fcb $00,$00,$04,$00,$00,$00,$01,$00,$48,$C8  ; record 205
    fcb $00,$00,$09,$00,$00,$00,$01,$00,$45,$C5  ; record 206
    fcb $00,$00,$0D,$00,$00,$00,$01,$00,$29,$A9  ; record 207
    fcb $00,$00,$03,$00,$00,$00,$01,$00,$4D,$CD  ; record 208
    fcb $00,$00,$01,$00,$00,$00,$01,$00,$53,$D3  ; record 209
    fcb $00,$00,$00,$01,$00,$31,$55,$04,$00,$00  ; record 210
    fcb $00,$00,$00,$E0,$00,$00,$02,$04,$00,$00  ; record 211
    fcb $00,$00,$00,$A0,$08,$00,$02,$00,$00,$00  ; record 212
    fcb $00,$00,$00,$E0,$10,$00,$02,$00,$00,$00  ; record 213
    fcb $00,$00,$00,$A0,$18,$00,$02,$00,$00,$00  ; record 214
    fcb $00,$00,$00,$E0,$00,$00,$1B,$01,$00,$00  ; record 215
    fcb $00,$00,$00,$A0,$00,$00,$0B,$02,$00,$00  ; record 216
    fcb $00,$00,$00,$E0,$00,$00,$18,$03,$00,$00  ; record 217
    fcb $00,$00,$00,$A0,$00,$00,$02,$40,$00,$00  ; record 218
    fcb $00,$00,$00,$E0,$00,$00,$02,$50,$00,$00  ; record 219
    fcb $00,$00,$00,$A0,$00,$00,$0B,$80,$00,$00  ; record 220
    fcb $00,$00,$00,$E0,$00,$00,$8B,$80,$00,$00  ; record 221
    fcb $00,$00,$00,$A0,$00,$00,$00,$00,$00,$00  ; record 222
    fcb $00,$00,$00,$E0,$00,$00,$80,$00,$00,$00  ; record 223
    fcb $00,$00,$00,$A0,$24,$00,$02,$00,$00,$00  ; record 224
    fcb $00,$00,$00,$E0,$04,$00,$02,$00,$00,$00  ; record 225
    fcb $00,$00,$00,$A0,$00,$00,$D6,$04,$00,$00  ; record 226
    fcb $00,$00,$00,$E0,$00,$00,$56,$04,$00,$00  ; record 227
    fcb $00,$00,$00,$80,$00,$00,$86,$0C,$00,$00  ; record 228
    fcb $00,$00,$00,$C0,$00,$00,$06,$0C,$00,$00  ; record 229
    fcb $00,$00,$00,$00,$00,$26,$09,$00,$00,$00  ; record 230
    fcb $00,$00,$00,$00,$00,$39,$09,$00,$00,$00  ; record 231
    fcb $00,$00,$00,$E0,$00,$80,$12,$00,$00,$00  ; record 232
    fcb $00,$00,$00,$80,$00,$80,$EF,$08,$00,$00  ; record 233
    fcb $00,$00,$0A,$00,$41,$00,$57,$00,$A6,$C6  ; record 234
    fcb $76,$00,$13,$00,$E7,$00,$58,$00,$62,$82  ; record 235
    fcb $3A,$00,$76,$00,$48,$00,$59,$40,$2A,$0A  ; record 236
    fcb $21,$D1,$00,$00,$49,$00,$00,$00,$21,$D1  ; record 237
    fcb $BC,$00,$AA,$E0,$8D,$00,$00,$00,$BC,$00  ; record 238
    fcb $23,$53,$33,$01,$D6,$22,$5A,$00,$84,$93  ; record 239
    fcb $00,$00,$0D,$00,$00,$00,$10,$00,$72,$A2  ; record 240
    fcb $00,$00,$0F,$00,$74,$00,$01,$00,$82,$B2  ; record 241
    fcb $07,$00,$00,$0F,$24,$34,$5B,$00,$84,$AC  ; record 242
    fcb $79,$A9,$00,$0F,$57,$00,$01,$00,$79,$A9  ; record 243
    fcb $6D,$9D,$00,$0F,$77,$00,$01,$00,$6D,$9D  ; record 244
    fcb $71,$A1,$00,$0F,$57,$00,$01,$00,$71,$A1  ; record 245
    fcb $76,$A6,$00,$0F,$77,$00,$01,$00,$76,$A6  ; record 246
    fcb $73,$A3,$00,$0F,$57,$00,$01,$00,$73,$A3  ; record 247
    fcb $7B,$AB,$00,$0F,$77,$00,$01,$00,$7B,$AB  ; record 248
    fcb $74,$A4,$00,$0F,$57,$00,$01,$00,$74,$A4  ; record 249
    fcb $77,$A7,$00,$0F,$77,$00,$01,$00,$77,$A7  ; record 250
    fcb $7E,$AE,$00,$0F,$57,$00,$01,$00,$7E,$AE  ; record 251
    fcb $7C,$AC,$00,$0F,$77,$00,$01,$00,$7C,$AC  ; record 252
    fcb $7F,$AF,$00,$0F,$57,$00,$01,$00,$7F,$AF  ; record 253
    fcb $22,$00,$DD,$0F,$7D,$00,$5C,$00,$22,$00  ; record 254
    fcb $25,$00,$DD,$0F,$7D,$00,$5C,$00,$25,$00  ; record 255
    fcb $28,$00,$DD,$0F,$7D,$00,$5C,$00,$28,$00  ; record 256
    fcb $2A,$00,$DD,$0F,$7D,$00,$5C,$00,$2A,$00  ; record 257
    fcb $00,$00,$00,$0F,$25,$00,$01,$00,$00,$00  ; record 258
    fcb $00,$00,$03,$0F,$78,$0C,$5D,$50,$B2,$00  ; record 259
    fcb $53,$8F,$00,$07,$00,$31,$5E,$04,$64,$8C  ; record 260
    fcb $6C,$D4,$00,$00,$00,$00,$5F,$04,$4D,$FD  ; record 261
    fcb $D6,$00,$00,$00,$00,$00,$60,$04,$04,$D6  ; record 262
    fcb $51,$81,$0A,$00,$BA,$00,$8B,$80,$A4,$C5  ; record 263
    fcb $24,$44,$DA,$00,$5B,$03,$00,$00,$B4,$00  ; record 264
    fcb $9C,$00,$12,$00,$5C,$00,$61,$03,$7D,$00  ; record 265
    fcb $5C,$9C,$00,$A0,$50,$00,$62,$0A,$00,$00  ; record 266
    fcb $22,$82,$33,$01,$73,$00,$63,$00,$52,$B2  ; record 267
    fcb $A4,$C4,$FE,$00,$CF,$00,$64,$00,$24,$44  ; record 268
    fcb $74,$84,$1D,$ED,$4C,$80,$65,$00,$00,$00  ; record 269
    fcb $23,$33,$33,$00,$08,$02,$66,$00,$A3,$B3  ; record 270
    fcb $2A,$AA,$30,$00,$52,$00,$67,$00,$2A,$AA  ; record 271
    fcb $28,$A8,$30,$00,$72,$00,$67,$00,$28,$A8  ; record 272
    fcb $25,$A5,$30,$00,$52,$00,$67,$00,$25,$A5  ; record 273
    fcb $22,$A2,$30,$00,$72,$00,$67,$00,$22,$A2  ; record 274
    fcb $2F,$AF,$30,$01,$5A,$00,$67,$00,$2F,$AF  ; record 275
    fcb $2C,$AC,$30,$00,$7A,$00,$67,$00,$2C,$AC  ; record 276
    fcb $21,$A1,$33,$00,$5A,$00,$67,$00,$21,$A1  ; record 277
    fcb $27,$A7,$03,$02,$7A,$00,$67,$00,$27,$A7  ; record 278
    fcb $44,$94,$33,$00,$54,$00,$68,$00,$44,$94  ; record 279
    fcb $2B,$8B,$30,$00,$74,$00,$69,$00,$2B,$8B  ; record 280
    fcb $53,$83,$30,$00,$54,$00,$6A,$00,$53,$83  ; record 281
    fcb $26,$86,$33,$00,$74,$00,$6B,$00,$26,$86  ; record 282
    fcb $A1,$D1,$33,$00,$56,$00,$6C,$00,$A1,$D1  ; record 283
    fcb $2D,$CD,$03,$00,$76,$00,$6D,$00,$2D,$CD  ; record 284
    fcb $29,$59,$30,$03,$56,$00,$6E,$00,$29,$59  ; record 285
    fcb $52,$D2,$12,$00,$A8,$00,$02,$00,$52,$D2  ; record 286
    fcb $55,$D5,$12,$00,$88,$00,$02,$00,$55,$D5  ; record 287
    fcb $58,$D8,$12,$00,$A9,$00,$02,$00,$58,$D8  ; record 288
    fcb $5A,$DA,$12,$00,$89,$00,$02,$00,$5A,$DA  ; record 289
    fcb $39,$69,$21,$00,$4B,$00,$02,$00,$39,$69  ; record 290
    fcb $4D,$CD,$12,$00,$C2,$00,$02,$00,$5D,$DD  ; record 291
    fcb $51,$D1,$12,$00,$82,$00,$02,$00,$51,$D1  ; record 292
    fcb $56,$D6,$12,$00,$61,$00,$02,$00,$56,$D6  ; record 293
    fcb $53,$D3,$12,$00,$41,$00,$02,$00,$53,$D3  ; record 294
    fcb $5B,$DB,$12,$00,$D4,$00,$02,$00,$5B,$DB  ; record 295
    fcb $54,$D4,$12,$00,$94,$00,$02,$00,$54,$D4  ; record 296
    fcb $57,$D7,$12,$00,$FB,$00,$02,$00,$57,$D7  ; record 297
    fcb $5C,$9C,$21,$00,$5B,$00,$02,$00,$5C,$9C  ; record 298
    fcb $5F,$DF,$12,$00,$5A,$00,$02,$00,$5F,$DF  ; record 299
    fcb $00,$00,$00,$C0,$7F,$00,$02,$00,$00,$00  ; record 300
    fcb $00,$00,$00,$81,$5F,$00,$82,$00,$00,$00  ; record 301
    fcb $00,$00,$00,$C2,$7F,$00,$02,$00,$00,$00  ; record 302
    fcb $00,$00,$00,$83,$5F,$00,$82,$00,$00,$00  ; record 303
    fcb $00,$00,$00,$C4,$7F,$00,$02,$00,$00,$00  ; record 304
    fcb $00,$00,$00,$85,$5F,$00,$82,$00,$00,$00  ; record 305
    fcb $00,$00,$00,$C6,$7F,$00,$02,$00,$00,$00  ; record 306
    fcb $00,$00,$00,$87,$5F,$00,$82,$00,$00,$00  ; record 307
    fcb $00,$00,$00,$C7,$BF,$00,$02,$00,$00,$00  ; record 308
    fcb $00,$00,$00,$87,$DF,$00,$82,$00,$00,$00  ; record 309
    fcb $D1,$00,$10,$C0,$7F,$00,$02,$00,$00,$00  ; record 310
    fcb $00,$00,$00,$80,$5F,$00,$82,$08,$00,$00  ; record 311
    fcb $71,$00,$00,$C7,$7F,$00,$02,$00,$00,$00  ; record 312
    fcb $00,$00,$00,$A0,$07,$04,$12,$00,$00,$00  ; record 313
room_records_end:
brick_walls_fish_089 equ room_zero_preview_record+895 ; room 89, byte 5 (bits 0 and 1)
fish_crawling_089 equ room_zero_preview_record+898 ; Room 89, byte 8 (first bottom slot)
masks_floor:
    fcb $FF,$FF,$FF,$FF  ; index 0: solid floor
shapes_ground:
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

end_masks_floor:
positions_walls:
    fdb 1409,1435,3713,3739  ; row 44/116, columns 1/27
end_positions:

; --- kid_sg24.inc ---
; Generated by python3 -m CoCo.port.gerar_kid_sg24.
kid_poses:
    fdb kid_right_0
    fdb kid_right_1
    fdb kid_right_2
    fdb kid_right_3
    fdb kid_left_0
    fdb kid_left_1
    fdb kid_left_2
    fdb kid_left_3
kid_right_0:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$03,$04,$04,$04,$05,$08,$06
    fcb $04,$07,$00
kid_right_1:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$03,$04,$04,$04,$05,$04,$08
    fcb $04,$09,$04,$0A,$00
kid_right_2:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$03,$04,$04,$04,$05,$04,$0B
    fcb $04,$0C,$04,$0D,$00
kid_right_3:
    fcb $02,$00,$02,$01,$03,$02,$01,$01,$04,$0E,$04,$0F,$04,$05,$04,$10
    fcb $04,$11,$04,$12,$00
kid_left_0:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$16,$04,$17,$04,$18,$08,$19
    fcb $04,$07,$00
kid_left_1:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$16,$04,$17,$04,$18,$04,$10
    fcb $04,$1A,$04,$1B,$00
kid_left_2:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$16,$04,$17,$04,$18,$04,$1C
    fcb $04,$0C,$04,$1D,$00
kid_left_3:
    fcb $02,$13,$02,$14,$03,$15,$01,$14,$04,$1E,$04,$1F,$04,$18,$04,$08
    fcb $04,$20,$04,$21,$00
kid_lines:
    fdb kid_lines_0,kid_lines_1,kid_lines_2,kid_lines_3,kid_lines_4,kid_lines_5,kid_lines_6,kid_lines_7,kid_lines_8,kid_lines_9,kid_lines_10,kid_lines_11,kid_lines_12,kid_lines_13,kid_lines_14,kid_lines_15,kid_lines_16,kid_lines_17,kid_lines_18,kid_lines_19,kid_lines_20,kid_lines_21,kid_lines_22,kid_lines_23,kid_lines_24,kid_lines_25,kid_lines_26,kid_lines_27,kid_lines_28,kid_lines_29,kid_lines_30,kid_lines_31,kid_lines_32,kid_lines_33
kid_lines_0:
    ldd #$F5FF
    std ,x
    rts
kid_lines_1:
    ldd #$C5CF
    std ,x
    rts
kid_lines_2:
    ldd #$C5C5
    std ,x
    rts
kid_lines_3:
    ldd #$C5CA
    std ,x
    rts
kid_lines_4:
    ldd #$8F8A
    std 1,x
    rts
kid_lines_5:
    lda #$8A
    sta 1,x
    rts
kid_lines_6:
    lda #$BA
    sta 1,x
    rts
kid_lines_7:
    lda #$BF
    sta 1,x
    rts
kid_lines_8:
    ldd #$B5BF
    std ,x
    rts
kid_lines_9:
    ldd #$BFB5
    std ,x
    rts
kid_lines_10:
    ldd #$BAB5
    std ,x
    sta 2,x
    rts
kid_lines_11:
    ldd #$BAB5
    std 1,x
    rts
kid_lines_12:
    ldd #$BFBF
    std ,x
    sta 2,x
    rts
kid_lines_13:
    lda #$BA
    sta ,x
    rts
kid_lines_14:
    ldd #$C5CA
    std ,x
    lda #$85
    sta 2,x
    rts
kid_lines_15:
    ldd #$8F8F
    std 1,x
    rts
kid_lines_16:
    ldd #$BFBA
    std 1,x
    rts
kid_lines_17:
    lda #$BA
    sta 2,x
    rts
kid_lines_18:
    lda #$BF
    sta 2,x
    rts
kid_lines_19:
    ldd #$FFFA
    std 1,x
    rts
kid_lines_20:
    ldd #$CFCA
    std 1,x
    rts
kid_lines_21:
    ldd #$CACA
    std 1,x
    rts
kid_lines_22:
    ldd #$C5CA
    std 1,x
    rts
kid_lines_23:
    ldd #$858F
    std ,x
    rts
kid_lines_24:
    lda #$85
    sta 1,x
    rts
kid_lines_25:
    lda #$B5
    sta 1,x
    rts
kid_lines_26:
    ldd #$BABF
    std 1,x
    rts
kid_lines_27:
    ldd #$B5BA
    std ,x
    sta 2,x
    rts
kid_lines_28:
    ldd #$BAB5
    std ,x
    rts
kid_lines_29:
    lda #$B5
    sta 2,x
    rts
kid_lines_30:
    ldd #$8AC5
    std ,x
    lda #$CA
    sta 2,x
    rts
kid_lines_31:
    ldd #$8F8F
    std ,x
    rts
kid_lines_32:
    lda #$B5
    sta ,x
    rts
kid_lines_33:
    lda #$BF
    sta ,x
    rts
kid_half_cell_poses:
    fdb kid_right_0
    fdb kid_right_1
    fdb kid_right_2
    fdb kid_half_left_0
    fdb kid_half_left_1
    fdb kid_half_left_2
kid_half_left_0:
    fcb $02,$0E,$02,$0F,$03,$10,$01,$0F,$04,$11,$04,$12,$04,$13,$08,$14
    fcb $04,$07,$00
kid_half_left_1:
    fcb $02,$0E,$02,$0F,$03,$10,$01,$0F,$04,$11,$04,$12,$04,$13,$04,$15
    fcb $04,$16,$04,$17,$00
kid_half_left_2:
    fcb $02,$0E,$02,$0F,$03,$10,$01,$0F,$04,$11,$04,$12,$04,$13,$04,$18
    fcb $04,$0C,$04,$19,$00
kid_lines_half:
    fdb kid_lines_19,kid_lines_20,kid_lines_21,kid_lines_half_3,kid_lines_half_4,kid_lines_24,kid_lines_25,kid_lines_half_7,kid_lines_16,kid_lines_half_9,kid_lines_half_10,kid_lines_half_11,kid_lines_half_12,kid_lines_32,kid_lines_half_14,kid_lines_half_15,kid_lines_half_16,kid_lines_half_17,kid_lines_4,kid_lines_half_19,kid_lines_17,kid_lines_half_21,kid_lines_half_22,kid_lines_half_23,kid_lines_half_24,kid_lines_half_25
kid_lines_half_3:
    lda #$CF
    sta 1,x
    rts
kid_lines_half_4:
    ldd #$858F
    std 1,x
    rts
kid_lines_half_7:
    ldd #$B5BA
    std 1,x
    rts
kid_lines_half_9:
    ldd #$B5BA
    std ,x
    lda #$BA
    sta 2,x
    rts
kid_lines_half_10:
    lda #$B5
    sta ,x
    lda #$BF
    sta 2,x
    rts
kid_lines_half_11:
    lda #$B5
    sta 1,x
    lda #$BA
    sta 3,x
    rts
kid_lines_half_12:
    ldd #$B5BF
    std ,x
    ldd #$BFBA
    std 2,x
    rts
kid_lines_half_14:
    ldd #$F5FF
    std 1,x
    rts
kid_lines_half_15:
    ldd #$C5CF
    std 1,x
    rts
kid_lines_half_16:
    ldd #$C5C5
    std 1,x
    rts
kid_lines_half_17:
    lda #$CF
    sta 2,x
    rts
kid_lines_half_19:
    lda #$8A
    sta 2,x
    rts
kid_lines_half_21:
    ldd #$B5BF
    std 1,x
    rts
kid_lines_half_22:
    ldd #$B5B5
    std 1,x
    lda #$BA
    sta 3,x
    rts
kid_lines_half_23:
    lda #$BF
    sta 1,x
    lda #$BA
    sta 3,x
    rts
kid_lines_half_24:
    lda #$B5
    sta ,x
    lda #$BA
    sta 2,x
    rts
kid_lines_half_25:
    lda #$BA
    sta 3,x
    rts
kid_masks_collision:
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
demo_kid_treasures:
    fdb kid_treasure_demo_1,kid_treasure_demo_2,kid_treasure_demo_3,kid_treasure_demo_4,kid_treasure_demo_5,kid_treasure_demo_6,kid_treasure_demo_7
kid_treasure_demo_1:
    fcb $0C,$00,$02,$01,$02,$02,$02,$03,$02,$04,$01,$05,$01,$06,$02,$07
    fcb $01,$06,$01,$08,$01,$06,$01,$05,$02,$04,$02,$03,$02,$02,$02,$01
    fcb $00
kid_treasure_demo_2:
    fcb $0B,$00,$01,$09,$01,$02,$01,$01,$03,$02,$04,$09,$02,$0A,$02,$0B
    fcb $02,$0A,$02,$0C,$02,$0A,$02,$09,$02,$02,$01,$01,$00
kid_treasure_demo_3:
    fcb $01,$0D,$03,$0E,$08,$0F,$0C,$10,$08,$0F,$04,$00,$00
kid_treasure_demo_4:
    fcb $0C,$00,$02,$11,$02,$12,$02,$13,$02,$14,$01,$15,$01,$16,$02,$17
    fcb $01,$16,$01,$18,$01,$16,$01,$15,$02,$14,$02,$13,$02,$12,$02,$11
    fcb $00
kid_treasure_demo_5:
    fcb $0A,$00,$01,$05,$01,$14,$01,$02,$01,$12,$01,$02,$01,$19,$01,$09
    fcb $01,$19,$01,$04,$01,$14,$01,$0B,$01,$1A,$01,$04,$01,$14,$01,$0C
    fcb $01,$1B,$01,$04,$01,$14,$01,$09,$01,$19,$01,$09,$01,$12,$01,$02
    fcb $01,$12,$01,$04,$01,$15,$00
kid_treasure_demo_6:
    fcb $01,$1C,$01,$1D,$06,$1E,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$01,$1C
    fcb $01,$1D,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$06,$1E
    fcb $01,$1C,$01,$1D,$01,$1C,$01,$1D,$01,$1C,$01,$1D,$03,$1E,$01,$1C
    fcb $00
kid_treasure_demo_7:
    fcb $08,$00,$01,$11,$03,$12,$01,$14,$02,$1A,$01,$14,$02,$1B,$01,$14
    fcb $01,$19,$01,$14,$02,$1A,$01,$14,$02,$1B,$01,$14,$01,$19,$01,$14
    fcb $02,$1A,$01,$14,$02,$1B,$01,$14,$01,$19,$00
demo_kid_treasures_lines:
    fdb demo_kid_treasures_lines_0,kid_lines_half_3,demo_kid_treasures_lines_2,demo_kid_treasures_lines_3,demo_kid_treasures_lines_4,demo_kid_treasures_lines_5,demo_kid_treasures_lines_6,demo_kid_treasures_lines_7,demo_kid_treasures_lines_8,demo_kid_treasures_lines_9,demo_kid_treasures_lines_10,demo_kid_treasures_lines_11,demo_kid_treasures_lines_12,demo_kid_treasures_lines_13,demo_kid_treasures_lines_14,demo_kid_treasures_lines_15,demo_kid_treasures_lines_16,demo_kid_treasures_lines_17,demo_kid_treasures_lines_18,demo_kid_treasures_lines_19,demo_kid_treasures_lines_20,demo_kid_treasures_lines_21,demo_kid_treasures_lines_22,demo_kid_treasures_lines_23,demo_kid_treasures_lines_24,demo_kid_treasures_lines_25,demo_kid_treasures_lines_26,demo_kid_treasures_lines_27,demo_kid_treasures_lines_28,demo_kid_treasures_lines_29,demo_kid_treasures_lines_30
demo_kid_treasures_lines_0:
    rts
demo_kid_treasures_lines_2:
    ldd #$C5CF
    std ,x
    lda #$CA
    sta 2,x
    rts
demo_kid_treasures_lines_3:
    lda #$C5
    sta ,x
    lda #$CA
    sta 2,x
    rts
demo_kid_treasures_lines_4:
    lda #$CF
    sta ,x
    sta 2,x
    rts
demo_kid_treasures_lines_5:
    lda #$CA
    sta ,x
    lda #$C5
    sta 2,x
    rts
demo_kid_treasures_lines_6:
    ldd #$CACF
    std ,x
    lda #$C5
    sta 2,x
    rts
demo_kid_treasures_lines_7:
    ldd #$CACA
    std ,x
    lda #$C5
    sta 2,x
    rts
demo_kid_treasures_lines_8:
    ldd #$CAC5
    std ,x
    lda #$C5
    sta 2,x
    rts
demo_kid_treasures_lines_9:
    ldd #$CFCF
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_10:
    ldd #$CFC0
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_11:
    ldd #$CFC5
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_12:
    ldd #$CFCA
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_13:
    lda #$FF
    sta 1,x
    rts
demo_kid_treasures_lines_14:
    ldd #$F5FF
    std ,x
    lda #$FA
    sta 2,x
    rts
demo_kid_treasures_lines_15:
    ldd #$FFFF
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_16:
    ldd #$6464
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_17:
    lda #$9F
    sta 1,x
    rts
demo_kid_treasures_lines_18:
    ldd #$959F
    std ,x
    lda #$9A
    sta 2,x
    rts
demo_kid_treasures_lines_19:
    lda #$95
    sta ,x
    lda #$9A
    sta 2,x
    rts
demo_kid_treasures_lines_20:
    lda #$9F
    sta ,x
    sta 2,x
    rts
demo_kid_treasures_lines_21:
    lda #$9A
    sta ,x
    lda #$95
    sta 2,x
    rts
demo_kid_treasures_lines_22:
    ldd #$9A9F
    std ,x
    lda #$95
    sta 2,x
    rts
demo_kid_treasures_lines_23:
    ldd #$9A9A
    std ,x
    lda #$95
    sta 2,x
    rts
demo_kid_treasures_lines_24:
    ldd #$9A95
    std ,x
    lda #$95
    sta 2,x
    rts
demo_kid_treasures_lines_25:
    ldd #$9F9F
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_26:
    ldd #$9F95
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_27:
    ldd #$9F9A
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_28:
    ldd #$648F
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_29:
    ldd #$64DF
    std ,x
    sta 2,x
    rts
demo_kid_treasures_lines_30:
    lda #$64
    sta ,x
    sta 2,x
    rts
kid_treasure_masks:
    fdb kid_treasure_demo_1_mask,kid_treasure_demo_2_mask,kid_treasure_demo_3_mask,kid_treasure_demo_4_mask,kid_treasure_demo_5_mask,kid_treasure_demo_6_mask,kid_treasure_demo_7_mask
kid_treasure_demo_1_mask:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$0C,$1E
    fcb $1E,$12,$12,$33,$33,$21,$2D,$29,$29,$2D,$25,$2D,$21,$33,$33,$12
    fcb $12,$1E,$1E,$0C,$0C
kid_treasure_demo_2_mask:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$3F,$1E,$0C,$1E
    fcb $1E,$1E,$3F,$3F,$3F,$3F,$33,$33,$37,$37,$33,$33,$3B,$3B,$33,$33
    fcb $3F,$3F,$1E,$1E,$0C
kid_treasure_demo_3_mask:
    fcb $28,$00,$00,$00,$00,$0C,$1E,$1E,$1E,$3F,$3F,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$3F,$3F,$3F,$3F,$00,$00,$00,$00
kid_treasure_demo_4_mask:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$0C,$1E
    fcb $1E,$12,$12,$33,$33,$21,$2D,$29,$29,$2D,$25,$2D,$21,$33,$33,$12
    fcb $12,$1E,$1E,$0C,$0C
kid_treasure_demo_5_mask:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$21,$33,$1E,$1E,$1E
    fcb $3F,$3F,$3F,$33,$33,$37,$37,$33,$33,$3B,$3B,$33,$33,$3F,$3F,$3F
    fcb $1E,$1E,$1E,$33,$21
kid_treasure_demo_6_mask:
    fcb $24,$3F,$3F,$33,$33,$33,$33,$33,$33,$3F,$3F,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$3F,$3F,$3F,$3F,$33,$33,$33,$33,$33,$33,$3F,$3F,$3F,$3F,$3F
    fcb $3F,$33,$33,$33,$3F
kid_treasure_demo_7_mask:
    fcb $24,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$1E,$1E,$1E,$33,$37,$37
    fcb $33,$3B,$3B,$33,$3F,$33,$37,$37,$33,$3B,$3B,$33,$3F,$33,$37,$37
    fcb $33,$3B,$3B,$33,$3F
lake_crocodile_closed:
    fcb $08,$00,$01,$01,$03,$02,$01,$03,$02,$04,$01,$05,$04,$06,$03,$07
    fcb $01,$08,$01,$09,$02,$0A,$01,$0B,$04,$00,$00
lake_crocodile_open:
    fcb $04,$00,$01,$0C,$03,$0D,$01,$0E,$02,$0F,$01,$10,$03,$11,$01,$12
    fcb $04,$13,$01,$14,$02,$15,$01,$16,$03,$17,$01,$18,$04,$00,$00
spider_pose_closed:
    fcb $08,$19,$08,$1A,$01,$1B,$02,$1C,$02,$1D,$02,$1E,$01,$1F,$01,$20
    fcb $02,$21,$01,$22,$03,$23,$01,$24,$04,$25,$01,$26,$03,$27,$01,$22
    fcb $02,$21,$01,$20,$01,$28,$02,$29,$05,$2A,$01,$2B,$03,$2C,$00
spider_pose_open:
    fcb $08,$19,$08,$1A,$01,$1B,$02,$1C,$02,$1D,$02,$1E,$01,$1F,$01,$20
    fcb $02,$21,$01,$22,$03,$23,$01,$24,$04,$25,$01,$26,$03,$27,$01,$22
    fcb $02,$21,$01,$20,$01,$28,$02,$29,$02,$2A,$02,$2D,$01,$2E,$04,$2F
    fcb $00
kid_spider_mask_closed:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$44,$44,$44,$44,$44,$44,$44,$44
    fcb $C6,$E6,$E6,$A6,$A6,$AE,$AE,$AA,$BA,$FA,$FA,$7A,$7E,$7E,$7E,$7C
    fcb $38,$38,$38,$38,$7C,$7E,$7E,$7E,$7A,$FA,$FA,$BA,$AA,$AE,$AE,$A6
    fcb $A6,$A6,$A6,$A6,$24,$2C,$2C,$2C
kid_spider_mask_closed_end:
kid_spider_mask_open:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$44,$44,$44,$44,$44,$44,$44,$44
    fcb $C6,$E6,$E6,$A6,$A6,$AE,$AE,$AA,$BA,$FA,$FA,$7A,$7E,$7E,$7E,$7C
    fcb $38,$38,$38,$38,$7C,$7E,$7E,$7E,$7A,$FA,$FA,$BA,$AA,$AE,$AE,$A6
    fcb $A6,$E6,$E6,$C6,$44,$44,$44,$44
kid_spider_mask_open_end:
kid_death_poses:
    fdb kid_death_right_0
    fdb kid_death_right_1
    fdb kid_death_right_2
    fdb kid_death_right_3
    fdb kid_death_left_0
    fdb kid_death_left_1
    fdb kid_death_left_2
    fdb kid_death_left_3
kid_death_right_0:
    fcb $02,$00,$02,$01,$01,$02,$03,$01,$04,$03,$04,$04,$04,$05,$04,$06
    fcb $04,$07,$04,$08,$00
kid_death_right_1:
    fcb $04,$09,$04,$0A,$03,$0B,$01,$0C,$04,$0D,$04,$0E,$04,$0F,$08,$10
    fcb $00
kid_death_right_2:
    fcb $04,$11,$04,$07,$04,$12,$04,$13,$04,$14,$04,$15,$03,$16,$01,$17
    fcb $02,$16,$02,$18,$00
kid_death_right_3:
    fcb $04,$19,$04,$1A,$04,$1B,$01,$1C,$03,$1D,$04,$1E,$04,$1F,$08,$10
    fcb $00
kid_death_left_0:
    fcb $02,$20,$02,$21,$01,$22,$03,$21,$04,$23,$04,$24,$04,$25,$04,$06
    fcb $04,$26,$04,$27,$00
kid_death_left_1:
    fcb $04,$1F,$04,$1E,$03,$1D,$01,$1C,$04,$1B,$04,$1A,$04,$19,$08,$10
    fcb $00
kid_death_left_2:
    fcb $04,$28,$04,$26,$04,$29,$04,$2A,$04,$2B,$04,$15,$03,$2C,$01,$2D
    fcb $02,$2C,$02,$2E,$00
kid_death_left_3:
    fcb $04,$0F,$04,$0E,$04,$0D,$01,$0C,$03,$0B,$04,$0A,$04,$09,$08,$10
    fcb $00
kid_lines_death:
    fdb kid_lines_0,kid_lines_1,kid_lines_2,kid_lines_3,kid_lines_4,kid_lines_5,kid_lines_11,kid_lines_12,kid_lines_13,kid_lines_33,kid_lines_death_10,kid_lines_death_11,kid_lines_death_12,kid_lines_death_13,kid_lines_death_14,kid_lines_death_15,demo_kid_treasures_lines_0,kid_lines_29,kid_lines_28,kid_lines_24,kid_lines_23,kid_lines_22,kid_lines_20,kid_lines_21,kid_lines_19,kid_lines_death_25,kid_lines_death_26,kid_lines_death_27,kid_lines_death_28,kid_lines_death_29,kid_lines_death_30,kid_lines_death_31,kid_lines_death_32,kid_lines_death_33,kid_lines_death_34,kid_lines_death_35,kid_lines_half_4,kid_lines_death_37,kid_lines_death_38,kid_lines_death_39,kid_lines_6,kid_lines_death_41,kid_lines_half_19,kid_lines_death_43,kid_lines_half_15,kid_lines_half_16,kid_lines_half_14
kid_lines_death_10:
    lda #$B5
    sta ,x
    ldd #$85CF
    std 2,x
    rts
kid_lines_death_11:
    ldd #$B5BF
    std ,x
    ldd #$8FCF
    std 2,x
    rts
kid_lines_death_12:
    ldd #$B5BF
    std ,x
    ldd #$8FC5
    std 2,x
    rts
kid_lines_death_13:
    lda #$B5
    sta ,x
    ldd #$8ACF
    std 2,x
    rts
kid_lines_death_14:
    lda #$B5
    sta ,x
    lda #$8A
    sta 2,x
    rts
kid_lines_death_15:
    ldd #$B5BA
    std ,x
    rts
kid_lines_death_25:
    ldd #$B5BA
    std 2,x
    rts
kid_lines_death_26:
    lda #$85
    sta 1,x
    lda #$BA
    sta 3,x
    rts
kid_lines_death_27:
    ldd #$CF85
    std ,x
    lda #$BA
    sta 3,x
    rts
kid_lines_death_28:
    ldd #$CA8F
    std ,x
    ldd #$BFBA
    std 2,x
    rts
kid_lines_death_29:
    ldd #$CF8F
    std ,x
    ldd #$BFBA
    std 2,x
    rts
kid_lines_death_30:
    ldd #$CF8A
    std ,x
    lda #$BA
    sta 3,x
    rts
kid_lines_death_31:
    lda #$BF
    sta 3,x
    rts
kid_lines_death_32:
    ldd #$FFFA
    std 2,x
    rts
kid_lines_death_33:
    ldd #$CFCA
    std 2,x
    rts
kid_lines_death_34:
    ldd #$CACA
    std 2,x
    rts
kid_lines_death_35:
    ldd #$C5CA
    std 2,x
    rts
kid_lines_death_37:
    lda #$85
    sta 2,x
    rts
kid_lines_death_38:
    ldd #$BFBF
    std 1,x
    sta 3,x
    rts
kid_lines_death_39:
    lda #$B5
    sta 3,x
    rts
kid_lines_death_41:
    ldd #$BAB5
    std 2,x
    rts
kid_lines_death_43:
    ldd #$8F8A
    std 2,x
    rts
kid_glyph_death:
    fcb $CF,$CF,$CF,$CF,$CA,$CF,$CF,$CF
kid_end_bands:
    fcb 1,18
    fdb 3591,kid_end_pixels_1
    fcb 2,26
    fdb 3971,kid_end_pixels_2
    fcb 2,14
    fdb 4361,kid_end_pixels_3
    fcb 3,20
    fdb 4742,kid_end_pixels_4
    fcb 3,24
    fdb 5124,kid_end_pixels_5
    fcb 0
kid_end_pixels_1:
    fcb $9F,$9A,$95,$90,$9A,$9A,$9F,$9A,$90,$90,$9F,$9A,$9A,$9A,$9F,$9A
    fcb $9F,$90,$9A,$90,$9A,$9A,$9F,$9A,$9A,$90,$90,$90,$9A,$9A,$9A,$9A
    fcb $9A,$90,$9A,$9A,$9A,$9A,$9F,$9A,$9F,$9A,$9F,$90,$90,$90,$9A,$9A
    fcb $9A,$9A,$9F,$90,$9F,$90,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$90,$90,$90
    fcb $9A,$9A,$9A,$9A,$9A,$90,$9A,$9A,$9F,$9A,$9A,$9A,$9A,$9A,$9F,$9A
    fcb $90,$90,$9F,$9A,$95,$90,$9F,$9A,$9A,$9A
kid_end_pixels_2:
    fcb $9F,$90,$9F,$90,$9F,$9A,$9F,$9A,$9F,$9A,$90,$90,$95,$90,$9F,$90
    fcb $9A,$9A,$90,$90,$9A,$9A,$9F,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$9A,$90
    fcb $9A,$90,$9A,$90,$90,$90,$9A,$9A,$9A,$9A,$9A,$9A,$90,$90,$9A,$9A
    fcb $9A,$90,$9A,$9A,$9F,$90,$9F,$90,$9F,$90,$9F,$9A,$9F,$9A,$90,$90
    fcb $9F,$9A,$9A,$9A,$95,$90,$90,$90,$9F,$90,$9F,$90,$95,$90,$9A,$90
    fcb $9A,$9A,$9A,$90,$90,$9A,$90,$9A,$90,$90,$9A,$9A,$9A,$9A,$95,$90
    fcb $90,$90,$9A,$9A,$9A,$90,$95,$90,$9A,$90,$9A,$9A,$9F,$9A,$9F,$9A
    fcb $9F,$9A,$90,$90,$9A,$9A,$9A,$9A,$95,$90,$90,$90,$9A,$9A,$9F,$9A
    fcb $95,$90
kid_end_pixels_3:
    fcb $9F,$9A,$9F,$9A,$90,$90,$9F,$90,$9A,$90,$95,$90,$9A,$9A,$95,$90
    fcb $9A,$9A,$90,$90,$9A,$9A,$9A,$90,$9A,$9A,$9A,$9A,$95,$90,$9A,$9A
    fcb $90,$90,$9F,$90,$9A,$90,$9F,$9A,$95,$90,$95,$90,$9A,$9A,$90,$90
    fcb $9A,$90,$9A,$90,$9A,$9A,$95,$90,$95,$90,$9F,$9A,$90,$90,$9A,$90
    fcb $9F,$9A,$9A,$9A,$95,$90
kid_end_pixels_4:
    fcb $9F,$9A,$9F,$90,$90,$90,$9A,$9A,$9F,$9A,$9A,$9A,$90,$90,$9F,$9A
    fcb $9F,$9A,$9F,$90,$9A,$9A,$9A,$9A,$90,$90,$9A,$9A,$95,$90,$9A,$9A
    fcb $90,$90,$9A,$90,$9A,$9A,$9A,$9A,$9A,$9A,$9F,$90,$90,$90,$90,$90
    fcb $95,$90,$90,$90,$90,$90,$9F,$90,$9A,$9A,$9F,$90,$9A,$9A,$9A,$9A
    fcb $90,$90,$90,$90,$95,$90,$90,$90,$90,$90,$9A,$90,$9A,$9A,$9A,$9A
    fcb $9F,$9A,$9A,$9A,$90,$90,$90,$90,$9F,$9A,$90,$90,$90,$90,$9A,$90
    fcb $9F,$9A,$9A,$9A
kid_end_pixels_5:
    fcb $9F,$9A,$9F,$90,$9F,$9A,$9F,$9A,$9F,$90,$9A,$9A,$9F,$9A,$9F,$9A
    fcb $9F,$9A,$9F,$9A,$9F,$90,$9F,$9A,$95,$90,$9A,$9A,$9A,$90,$95,$90
    fcb $9A,$9A,$9A,$9A,$9A,$90,$95,$90,$95,$90,$9A,$9A,$9A,$9A,$9A,$90
    fcb $95,$90,$9A,$9A,$9F,$9A,$95,$90,$9F,$90,$9A,$9A,$9A,$90,$95,$90
    fcb $95,$90,$9A,$9A,$9A,$9A,$9F,$9A,$95,$90,$9A,$9A,$90,$9A,$95,$90
    fcb $9A,$9A,$9A,$9A,$9A,$90,$95,$90,$95,$90,$9A,$9A,$9A,$9A,$90,$9A
    fcb $9F,$9A,$9A,$9A,$9F,$9A,$95,$90,$9A,$9A,$9F,$9A,$9F,$9A,$95,$90
    fcb $9F,$9A,$9F,$9A,$9A,$9A,$9F,$9A
kid_text_help:
    fcb $0C,$05,$06,$14,$2F,$12,$09,$07,$08,$14,$3A,$20,$0D,$0F,$16,$05
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$13,$10,$01,$03,$05,$3A,$20,$0A
    fcb $15,$0D,$10,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $04,$0F,$17,$0E,$3A,$20,$12,$05,$0C,$05,$01,$13,$05,$20,$16,$09
    fcb $0E,$05,$20,$20,$20,$20,$20,$20,$10,$12,$05,$13,$13,$20,$01,$0E
    fcb $19,$20,$0B,$05,$19,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
; --- caveira_sg24.inc ---
; Profile SG24. The high six bits indicate bytes that change.
; The low two bits save the height of the group. If zero, read the height
; in the next byte. Each bit of the profile covers a trace of 4 x 1.
shape_skull:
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
text_skull:
    fcb $47,$41,$4D,$45,$4F,$56,$45,$52,$60,$60,$60,$60
text_speech_bubble_final:
    fcb $17,$05,$0C,$0C,$20,$04,$0F,$0E,$05,$21,$19,$0F,$15,$20,$02,$05
    fcb $01,$14,$20,$20,$14,$08,$05,$20,$07,$01,$0D,$05,$21,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20

; --- topos_sg24.inc ---
; Bank SG24 generated from the CoCo/sg24/creates/ceu.
; sky_draw from CoCo/demo/topos.inc, with variables in the program area.
; A = attribute (bits 4-0: pattern, bit 5: variant). X = destination.
; Write 40 lines of 32 bytes. Avanca X. Altera A, B, Y, U and CC.
draw_top_sg24:
              tfr a,b
              anda #$1F
              sta top_sg24_pattern
              andb #$20
              stb top_sg24_variant
              lda #40
              ldb top_sg24_pattern
              mul
              ldy #top_sg24_masks
              leay d,y
              sty top_sg24_bitmap
              lda #18
              ldb top_sg24_pattern
              mul
              ldy #top_sg24_palettes
              leay d,y
              tst top_sg24_variant
              beq top_sg24_palette_ok
              leay 9,y
top_sg24_palette_ok:
              lda ,y+
              sta top_sg24_clear
              sty top_sg24_ink
              clr top_sg24_scan
top_sg24_line:
              ldy top_sg24_bitmap
              ldb top_sg24_scan
              andb #$FC        ; four bytes of mask for four lines
              leau b,y
              ldy top_sg24_ink
              ldb top_sg24_scan
              andb #7
              ldb b,y
              lda top_sg24_clear
              pshs a,b
              lda #4
              sta top_sg24_bytes
top_sg24_mask_byte:
              lda ,u+
              orcc #1           ; sentinel: closes after the eight bits of the mask
              rola
top_sg24_pixel:
              bcc top_sg24_background
              ldb 1,s
              bra top_sg24_pixel_ok
top_sg24_background:
              ldb ,s
top_sg24_pixel_ok:
              stb ,x+
              lsla
              bne top_sg24_pixel
              dec top_sg24_bytes
              bne top_sg24_mask_byte
              leas 2,s
              inc top_sg24_scan
              lda top_sg24_scan
              cmpa #40
              bne top_sg24_line
              rts

top_sg24_pattern:
    fcb 0
top_sg24_variant:
    fcb 0
top_sg24_bitmap:
    fdb 0
top_sg24_ink:
    fdb 0
top_sg24_clear:
    fcb 0
top_sg24_scan:
    fcb 0
top_sg24_bytes:
    fcb 0

top_sg24_masks:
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

top_sg24_palettes:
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
; MODULE_AUDIO
; Audio, instructions, scenery, enemies, and replay in high RAM.
    ifdef MODULE_AUDIO
; Three square-wave synthesis and noise by the COCo 1/2 DAC.
; HSYNC's IRQ follows the technique presented in the Coco Town Asm Sound series.
; Release pattern: three triangulars and PCM percussion. To compare,
; define KID_MUSICA_QUADRADA and/or KID_MUSICA_RUIDO in the assembly line.
PIA_ROWS       equ $FF00
PIA_LINE       equ $FF01
PIA_COLUMNS    equ $FF02
PIA_FIELD      equ $FF03
DAC            equ $FF20
DAC_CONTROL    equ $FF21
SOUND_ENABLE   equ $FF23

; DP = $03, shared with the main program.
MUSIC_HEIGHTS_PACKED equ 1
keys_sound     equ $0316
sound_playing    equ $0317
sound_cycles     equ $0318
effects_active equ $031A
music_demo_active equ $031D
end_video      equ $0310
voice_a          equ $0320
end_voices      equ $033C
mix        equ $033C
lfsr           equ $033D
dac_low        equ $033E
time_fraction   equ $033F
limit_time   equ $0340
sound_samples   equ $0341
start_field   equ $0342
phase_percussion equ $0343
perc_mask      equ $0345
kid_joystick   equ $031F

               org $8000
               jmp sound_start
               jmp sound_continue
               jmp sound_pause
               jmp sound_field
               jmp sound_half
               jmp sound_keyboard
               jmp effects_start
               jmp effects_stop
               jmp effects_event
               jmp effects_field
               jmp kid_menu
               jmp kid_trigger_effect
               jmp kid_next_command
               jmp kid_vine_zx_shape
               jmp kid_vine_zx_advance
               jmp kid_crocodile_zx_frame
               jmp enemies_invalidate
               jmp enemies_prepare
               jmp enemies_advance
               jmp enemies_draw
               jmp enemies_restore
               jmp enemies_collision
               jmp kid_zx_clock_start
               jmp enemies_spider_step
               jmp enemies_mojarra
               jmp sound_irq
               jmp kid_video_black
               jmp kid_video_intro_black
               jmp sound_field_in_loop
               jmp kid_joystick_axes
               jmp kid_menu_event
               jmp kid_draw_swim
               jmp kid_rotate_floor
               jmp kid_next_phase_flashing
               jmp kid_points_demo
               jmp kid_final
               jmp scenery_draw
               jmp crushers_collision
               jmp scenery_lake_integer
               jmp kid_cheat_exit
               jmp kid_prepare_exit
               jmp kid_finish_exit
               jmp kid_fps_frame
               jmp kid_cadence_zx81
               jmp kid_fps_wait
               jmp kid_keyboard_game
               jmp scenery_floor_column
               jmp scenery_copy_text
               jmp kid_animals_draw
               jmp kid_spider_draw_thread

; HSYNC IRQ. The melody and percussion patch the operands below in RAM.
sound_irq:
; SELF-MODIFYING: LDX operand points at the active wavetable.
sound_wave_instructions:
               ldx #sound_wave_square+128
               ; One sample every three HSYNC. Recognition occurs after
               ; the second edge, before leaving the IRQ and accept the third.
               ; The immediate operands stay in RAM and avoid six readings
               ; The sheet music writes each step in 16 bits.
; SELF-MODIFYING: each voice stores its phase in the LDD operand.
phase_a_instructions:
               ldd #0
; SELF-MODIFYING: the tracker sets each voice's ADDD phase step.
step_a_instructions:
               addd #0
               std phase_a_instructions+1
               lda a,x
               sta <mix

phase_b_instructions:
               ldd #0
step_b_instructions:
               addd #0
               std phase_b_instructions+1
               lda a,x
               adda <mix
               sta <mix

phase_c_instructions:
               ldd #0
step_c_instructions:
               addd #0
               std phase_c_instructions+1
               lda a,x
               adda <mix

; SELF-MODIFYING: the JMP selects noise or PCM percussion.
sound_percussion_selector:
               jmp sound_noise_original
sound_pcm_exit:
               ; Add the PCM sample directly to the accumulator of the three voices.
; SELF-MODIFYING: LDB holds the current percussion sample index.
sound_pcm_index_instructions:
               ldb #$80
               inc sound_pcm_index_instructions+1
; SELF-MODIFYING: LDX points to a sample or the silence table.
sound_pcm_base_instructions:
               ldx #sound_pcm_silence+128
               adda b,x
               ora <dac_low
               sta DAC
               inc <sound_samples
               lda PIA_ROWS
               rti
sound_noise_original:
               sta <mix
               lda <lfsr
               lsla
               bcc sound_noise
               eora #$1D
sound_noise:
               sta <lfsr
               anda <perc_mask
               adda <mix
               ora <dac_low
               sta DAC
               lda PIA_ROWS
               sta <keys_sound
               inc <sound_samples
               rti

sound_start:
               ; CA2 and CB2 select DAC. Keep IRQs of PIA 0 disabled.
               lda #$36
               sta PIA_LINE
               sta PIA_FIELD
               lda #$34
               jsr sound_activate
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
               clr <time_fraction
               clr <sound_samples
               clr <sound_cycles

               ; Count a field to track the original 50 Hz also in PAL.
               lda PIA_COLUMNS
sound_first_field:
               tst PIA_FIELD
               bpl sound_first_field
               lda PIA_COLUMNS
               lda PIA_ROWS
               ldy #0
sound_measurement:
               tst PIA_FIELD
               bmi sound_measured
               tst PIA_LINE
               bpl sound_measurement
               lda PIA_ROWS
               leay 1,y
               bra sound_measurement
sound_measured:
               lda #6
               cmpy #285
               bcs sound_rate
               deca
sound_rate:
               sta <limit_time
               lda PIA_COLUMNS

sound_reset:
               pshs y
               ldx #voice_a
               ldy #voice_table
sound_first_note:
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
               jsr sound_new_note
               puls y
               leax 7,x
               cmpx #end_voices
               bne sound_first_note
               jsr sound_pcm_start
               puls y
               rts

sound_continue:
               inc <sound_playing
               lda #$3C
               jsr sound_activate
               lda PIA_ROWS
               sta <keys_sound
               lda #$37
               sta PIA_LINE
               andcc #$EF
               rts

sound_pause:
               orcc #$10
               clr <sound_playing
               lda #$36
               sta PIA_LINE
               lda PIA_ROWS
               lda #$34
               jmp sound_activate

sound_field:
               pshs a,b,x,y,u
               jsr sound_key_s
               lda <sound_samples
               sta <start_field
               tst <sound_cycles
               bne sound_field_ready
               jsr sound_frame
               bne sound_field_ready
               inc <sound_cycles
sound_field_ready:
               puls a,b,x,y,u,pc

sound_field_in_loop:
               bsr sound_field
               tst <sound_cycles
               beq sound_field_in_loop_ready
               pshs a,b,x,y,u
               orcc #$10
               clr <sound_cycles
               bsr sound_reset
               andcc #$EF
               puls a,b,x,y,u,pc
sound_field_in_loop_ready:
               rts

; A = keyboard and button controls. Read the axes only in the game,
; between bursts of effects, with the IRQ masked by the control reader.
kid_joystick_axes:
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
               stb PIA_FIELD     ; left door
kid_joystick_horizontal:
               bita #6          ; arrows have priority on the horizontal axis
               bne kid_joystick_vertical
               ldb #$56         ; lower dead zone threshold, 21/63
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bmi kid_joystick_right
               ora #2
               bra kid_joystick_vertical
kid_joystick_right:
               ldb #$AA         ; upper threshold, 42/63
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bpl kid_joystick_vertical
               ora #4
kid_joystick_vertical:
               bita #24
               bne kid_joystick_restore
               ldb #$3E
               stb PIA_LINE      ; vertical axis of the same door
               ldb #$56
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bmi kid_joystick_lower
               ora #16
               bra kid_joystick_restore
kid_joystick_lower:
               ldb #$AA
               stb DAC
               nop
               nop
               tst PIA_ROWS
               bpl kid_joystick_restore
               ora #8
kid_joystick_restore:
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

sound_half:
               lda <sound_samples
               suba <start_field
               cmpa #32
               bcs sound_half
               rts

sound_keyboard:
               lda <sound_samples
sound_new_sample:
               cmpa <sound_samples
               beq sound_new_sample
               lda PIA_ROWS
               sta <keys_sound
               rts

; Keep the requested PIA control separate from the physical mute gate.
; Clocking and PCM advancement continue, and joystick reads cannot unmute us.
sound_activate:
               pshs cc,a
               sta sound_control
               tst sound_muted
               beq sound_activate_exit
               anda #$F7
sound_activate_exit:
               sta SOUND_ENABLE
               puls cc,a,pc

sound_key_s:
               pshs cc,a,b
               orcc #$50
               ldb PIA_COLUMNS
               pshs b
               lda #$F7         ; S: keyboard column 3, row 2
               sta PIA_COLUMNS
               lda PIA_ROWS
               bita #4
               bne sound_s_released
               tst sound_s_held
               bne sound_s_ready
               inc sound_s_held
               com sound_muted
               lda sound_control
               bsr sound_activate
               bra sound_s_ready
sound_s_released:
               clr sound_s_held
sound_s_ready:
               puls b
               stb PIA_COLUMNS
               puls cc,a,b,pc

; Loaded once with the sound module; menu/game initialization preserves mute.
sound_control:
               fcb $34
sound_muted:
               fcb 0
sound_s_held:
               fcb 0

sound_frame:
               ; Z signals the end of the score.
               lda <time_fraction
               adda #5
               cmpa <limit_time
               bcc sound_advance
               sta <time_fraction
               bra sound_in_execution
sound_advance:
               suba <limit_time
               sta <time_fraction
               ldx #voice_a
sound_voice:
               dec 6,x
               bne sound_next_voice
               bsr sound_new_note
               beq sound_end_score
sound_next_voice:
               leax 7,x
               cmpx #end_voices
               bne sound_voice
sound_in_execution:
               lda #1
               rts
sound_end_score:
               clra
               rts

sound_new_note:
               ldu 4,x
               lda ,u+
               beq sound_end_soundtrack
sound_note_packed:
               bita #1
               bne sound_note_literal
               ldy #table_commands_musical+128
               ldd a,y
               bra sound_note_even_ready
sound_note_literal:
               ldd ,u++
sound_note_even_ready:
               stu 4,x
               sta 6,x
               clra
               lslb
               rola
               ldy #table_heights
               ldd d,y
               ldy 2,x
               std ,y
               cmpx #voice_a+21
               bne sound_pcm_not_and_drums
               bsr sound_pcm_note
sound_pcm_not_and_drums:
               cmpd #0
               bne sound_note_ready
               ldy ,x
               std ,y
sound_note_ready:
               lda #1
sound_end_soundtrack:
               rts

; --- musica_pcm.inc ---
; 256-sample hi-hat one shots. MIDI attacks last two 50 Hz frames: at the
; measured three-HSYNC sample rate, note-off always precedes pointer wrap.
sound_pcm_start:
               ldx #sound_noise_original
               tst sound_dynamic_mode
               beq sound_pcm_start_ready
               ldx #sound_pcm_exit
sound_pcm_start_ready:
               stx sound_percussion_selector+1
               ldx #sound_wave_square+128
               tst sound_dynamic_mode
               beq sound_pcm_wave_ready
               ldx #sound_wave_triangular+128
sound_pcm_wave_ready:
               stx sound_wave_instructions+1
               rts
sound_pcm_note:
               pshs a,b,x
               stb sound_pcm_id
               tsta
               bne sound_pcm_note_ready
               tstb
               beq sound_pcm_turn_off
               lslb
               ldx #sound_pcm_tables
               ldx b,x
               stx sound_pcm_base_instructions+1
               lda #$80
               sta sound_pcm_index_instructions+1
               ldd #$2000
               std <perc_mask
               bra sound_pcm_note_ready
sound_pcm_turn_off:
               ldx #sound_pcm_silence+128
               stx sound_pcm_base_instructions+1
               ldd #0
               std <perc_mask
sound_pcm_note_ready:
               puls a,b,x,pc
sound_pcm_id:
               fcb 0
sound_dynamic_mode:
               fcb 1


; --- efeitos.asm ---
; PCM Rajadas with up to two effects.
PAIRS_BY_EFFECT equ 7
effect_a        equ $0348
effect_b        equ $034C
effect_events  equ $0350
effect_letters   equ $0352
effect_fraction   equ $0353
effect_pairs    equ $0354
effect_age_a  equ $0355
effect_age_b  equ $0356

effects_start:
               ldd #0
               std <effect_a
               std <effect_b
               std <effect_letters
               ldd #effects_of_demo
               std <effect_events
               inc <effects_active
               lda <dac_low
               sta DAC
               lda #$3C
               jmp sound_activate

effects_stop:
               clr <effects_active
               lda #$34
               jmp sound_activate

effects_event:
               ldy <effect_events
               ldd ,y++
               sty <effect_events
               tsta
               bmi effects_text
               beq effect_event_ready
               pshs b
               bsr effect_trigger
               puls a
               tsta
               bne effect_trigger
effect_event_ready:
               rts
effects_text:
               stb <effect_letters
               rts

effect_trigger:
               deca
               lsla
               lsla
               ldx #effect_table
               leax a,x
               ldu #effect_a
               tst <effect_a
               beq effect_choose_a
               tst <effect_b
               beq effect_choose_b
               lda <effect_age_a
               cmpa <effect_age_b
               bhi effect_choose_a
effect_choose_b:
               ldu #effect_b
               clr <effect_age_b
               bra effect_start_channel
effect_choose_a:
               clr <effect_age_a
effect_start_channel:
               ldd ,x
               std ,u
               ldd 2,x
               std 2,u
               rts

effects_field:
               pshs a,b,x,u
               jsr sound_key_s
               tst <effect_letters
               beq effect_search_samples
               dec <effect_letters
               lda #8
               bsr effect_trigger
effect_search_samples:
               ldx <effect_a
               bne effect_test_b
               ldu <effect_b
               beq effect_field_ready
               ldx #effect_silence
               bra effect_play
effect_test_b:
               ldu <effect_b
               bne effect_play
               ldu #effect_silence
effect_play:
               tst kid_fps_active
               beq effect_play_polling
               jsr effect_prepare_irq
               lbra effect_time_field
effect_play_polling:
               lda #PAIRS_BY_EFFECT
               sta <effect_pairs
               tst PIA_ROWS
effect_sample_double:
effect_sample_4bit:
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
               bsr effect_two_hsync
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
               bsr effect_two_hsync
               sta DAC
               dec <effect_pairs
               bne effect_sample_double
               lda <dac_low
               bsr effect_two_hsync
               sta DAC

               ; Advance the range at 50 Hz in PAL and NTSC.
effect_time_field:
               lda <effect_fraction
               adda #5
               cmpa <limit_time
               bcc effect_advance
               sta <effect_fraction
effect_field_ready:
               puls a,b,x,u,pc
effect_advance:
               suba <limit_time
               sta <effect_fraction
               ldd <effect_a
               beq effect_advance_b
               inc <effect_age_a
               addd #PAIRS_BY_EFFECT
               cmpd <effect_a+2
               bcs effect_save_a
               ldd #0
effect_save_a:
               std <effect_a
effect_advance_b:
               ldd <effect_b
               beq effect_field_ready
               inc <effect_age_b
               addd #PAIRS_BY_EFFECT
               cmpd <effect_b+2
               bcs effect_save_b
               ldd #0
effect_save_b:
               std <effect_b
               bra effect_field_ready

effect_two_hsync:
effect_hsync:
               tst PIA_LINE
               bpl effect_hsync
               tst PIA_ROWS
effect_hsync_next:
               tst PIA_LINE
               bpl effect_hsync_next
               tst PIA_ROWS
               rts

effect_silence:
               fcb 0,0,0,0,0,0,0

; Prepare outside the IRQ. One voice can use almost the entire DAC; with two
; voices divide the gain by two before recording the buffer.
effect_prepare_irq:
               tst effect_irq_remaining
               bne effect_irq_in_use
               pshs y
               ldy #effect_irq_buffer+14
               lda #PAIRS_BY_EFFECT
               sta <effect_pairs
               cmpu #effect_silence
               beq effect_irq_one_voice
               cmpx #effect_silence
               bne effect_irq_even
               tfr u,x
effect_irq_one_voice:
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
               dec <effect_pairs
               bne effect_irq_one_voice
               bra effect_irq_present
effect_irq_even:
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
               dec <effect_pairs
               bne effect_irq_even
effect_irq_present:
               pshs cc
               orcc #$10
               lda #15
               sta effect_irq_remaining
               tst PIA_ROWS
               lda #$37
               sta PIA_LINE
               puls cc,y
effect_irq_in_use:
               rts

effect_irq_scanline:
               tst PIA_LINE
               bpl effect_irq_return
               ldb effect_irq_remaining
               beq effect_irq_return
               decb
               stb effect_irq_remaining
               beq effect_irq_stop
               ldx #effect_irq_buffer-1
               lda b,x
               ora <dac_low
               sta DAC
               ; Recognize the HSYNC after writing.
               ; arrives during the service and is recognized next to the first.
               tst PIA_ROWS
effect_irq_return:
               rti
effect_irq_stop:
               lda #$36
               sta PIA_LINE
               lda <dac_low
               sta DAC
               tst PIA_ROWS
               rti
effect_irq_remaining:
               fcb 0
effect_irq_buffer:
               fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
; --- kid_menu.asm ---
; Two SG24 pages (treasures) and one text page (credits).
; The SAM latches the selected page at the next VSYNC edge.
MENU_CREDITS  equ $2000          ; reuses the LZ buffer after preparing both screens
menu_key     equ $0374
menu_page    equ $0375
menu_wait    equ $0376
kid_code     equ $0370
kid_demo_mode  equ $0378
kid_demo_cursor equ $0379
kid_demo_remaining equ $037B
kid_demo_keys equ $037C
kid_vine_zx_phase equ $037D
kid_crocodile_zx_phase equ $03C0
kid_intro_shortcut equ $0364
kid_code_replay equ $0371
kid_replay_key equ $0372
kid_menu_keyboard equ $0373
kid_menu_neutral equ $03C6
kid_demo_end   equ $03C1
kid_fish_freed equ $03C5

; Read I without passing by the code recognitionr: the other keys do not
; Can't undo endless lives, can't start a new match with Espaco.
kid_cheat_exit:
               lda <kid_code
               cmpa #9
               bne kid_cheat_exit_end
               jsr $400C
               bita #$80
               beq kid_cheat_exit_end
               jmp $4000
kid_cheat_exit_end:
               rts

; The ZX81 border handler drawrs CARA at its anticipated height, then applications
; the jump's next height to the destination room. Keep these two positions
; separate during CoCo's extra presentation field. X = Kid, A = old feet Y.
kid_prepare_exit:
               tst 11,x           ; kid_exit
               beq kid_prepare_exit_end
               ldb 1,x
               stb kid_exit_destination_y
               sta 1,x
kid_prepare_exit_end:
               rts

; A is the exit side; reste N for the caller's left/right branch.
kid_finish_exit:
               ldb kid_exit_destination_y
               stb 1,x
               tsta
               rts
kid_exit_destination_y:
               fcb 0

; The final frame is already visible. Read raw controls here so neither
; cheat matcher nor replay, physics or drawing advances while paused.
kid_final:
               jsr kid_fps_stop
               jsr effects_stop
               jsr sound_start
               jsr sound_continue
kid_final_release:
               bsr kid_final_field
               bsr kid_final_button
               bcs kid_final_release
kid_final_wait:
               bsr kid_final_field
               bsr kid_final_button
               bcc kid_final_wait
               clr <kid_code
               clr <kid_code_replay
               clr <kid_replay_key
               clr <kid_demo_mode
               clr <kid_intro_shortcut
               jmp $4000       ; fresh instructions; menu clears all code state

kid_final_button:
               ; In the break only Space and the button matter. DAC gets the music.
               jsr $4009
               jsr $4006
               ldb #$7F
               stb PIA_COLUMNS
               lsra
               rts

kid_final_field:
               jsr kid_menu_field
               jsr kid_fps_paused
               jmp sound_field_in_loop

kid_menu:
               jsr kid_fps_stop
               lda #3
               tfr a,dp
               clr <sound_playing
               clr <effects_active
               clr <menu_page
               clr <kid_demo_mode
               clr <kid_code
               clr <kid_code_replay
               clr <kid_replay_key
               clr <kid_menu_keyboard
               clr <kid_menu_neutral
               clr <kid_fish_freed
               clr kid_hadouken_step
               jsr effects_stop
               lda #$7E
               sta $FEF7
               sta $010C
               ldd #sound_irq
               std $FEF8
               std $010D
               std $FFF8
               tst <kid_intro_shortcut
               beq kid_menu_pages
               clr <kid_intro_shortcut
               jsr kid_menu_replay
               clra
               jsr kid_menu_show
               jmp kid_menu_effects
kid_menu_pages:
               ldy #$2400
               ldx #kid_menu_data_1
               jsr kid_menu_paint
               ldx #$2400
               ldu #kid_menu_treasures_1
               jsr kid_menu_paint_treasures
               lda #1
               jsr kid_menu_show
               ldy #$0400
               ldx #kid_menu_data_2
               jsr kid_menu_paint
               ldx #$0400
               ldu #kid_menu_treasures_2
               jsr kid_menu_paint_treasures
               ldx #kid_menu_data_credits
               ldu #MENU_CREDITS
kid_menu_copy_credits:
               ldd ,x++
               std ,u++
               cmpu #MENU_CREDITS+512
               bne kid_menu_copy_credits
               jsr sound_start
               lda sound_muted
               coma
               sta kid_menu_sound_displayed
               jsr kid_menu_status_sound
               jsr sound_continue
               lda #$FF
               sta <menu_key
kid_menu_recount:
               ldd #720
               std <menu_wait
kid_menu_wait:
               jsr kid_menu_field
               tst <sound_playing
               beq kid_menu_entry
               jsr sound_field
               jsr kid_menu_status_sound
               tst <sound_cycles
               bne kid_menu_demo
kid_menu_entry:
               jsr $400F         ; matrix with active audio, ADC with masked IRQ
               tsta
               bne kid_menu_key_active
               ; Release the keys rearms the shortcuts without going through the recognizers.
               ldb kid_hadouken_step
               cmpb #4
               bne kid_menu_key_release
               clr kid_hadouken_step
kid_menu_key_release:
               clr <kid_replay_key
               clr <menu_key
               bra kid_menu_decrement
kid_menu_key_active:
               jsr kid_hadouken
               jsr kid_menu_process
               bita #1
               bne kid_menu_play
               bita #$40
               bne kid_menu_demo
kid_menu_decrement:
               ldd <menu_wait
               subd #1
               std <menu_wait
               bne kid_menu_wait
kid_menu_alternate:
               inc <menu_page
               lda <menu_page
               cmpa #1
               beq kid_menu_page_two
               cmpa #2
               beq kid_menu_page_credits
               clr <menu_page
               sta $FFC9          ; B at $2400
               sta $FFCF
               bra kid_menu_mode_sg24
kid_menu_page_two:
               sta $FFC9          ; A at $0400
               sta $FFCE
kid_menu_mode_sg24:
               jsr kid_menu_field
               sta $FFC3
               sta $FFC5
               bra kid_menu_page_displayed
kid_menu_page_credits:
               sta $FFC8          ; Text at $2000
               sta $FFCF
               jsr kid_menu_field
               sta $FFC2
               sta $FFC4
kid_menu_page_displayed:
               jmp kid_menu_recount

kid_menu_demo:
               bsr kid_menu_replay
               bra kid_menu_play
kid_menu_replay:
               inc <kid_demo_mode
               clr <kid_code
               lda #$FF
               sta <menu_key
               ldx #kid_demo_data
               ldd #kid_demo_data_end
kid_demo_start:
               std kid_demo_end
               jsr ppm_start
               clr <kid_demo_remaining
               clr <kid_demo_keys
               rts
kid_menu_play:
               jsr sound_pause
               ; Show B while cleaning page A.
               sta $FFC9
               sta $FFCF
               bsr kid_menu_field
               sta $FFC3
               sta $FFC5
               ldx #$0400
               ldd #$8080
kid_menu_clear:
               std ,x++
               cmpx #$1C00
               bne kid_menu_clear
               sta $FFCE
               bsr kid_menu_field
kid_menu_effects:
               clr <effect_fraction
               jsr kid_zx_clock_start
               jsr kid_fps_start
               jmp effects_start

kid_menu_field:
               tst PIA_FIELD
               bpl kid_menu_field
               tst PIA_COLUMNS
               rts

; The base exchange is prepared in the field prior to the mode change.
; A = 0 for page A black, 1 for instructions ready in B.
kid_menu_show:
               bsr kid_menu_field
               sta $FFC6
               sta $FFC9
               sta $FFCA
               sta $FFCC
               sta $FFD0
               sta $FFD2
               tsta
               beq kid_menu_show_a
               sta $FFCF
               bra kid_menu_sg24
kid_menu_show_a:
               sta $FFCE
kid_menu_sg24:
               bsr kid_menu_field
               sta $FFC0
               sta $FFC3
               sta $FFC5
               lda $FF22
               anda #7
               sta $FF22
               rts

; Blank the intro first. Its page B extends to $3FFF.
kid_video_intro_black:
               ldx #$2000
               clra
               bsr kid_video_swap_black

; This page is out of the game's destination and preparation area.
kid_video_black:
               ldx #$3E00
               lda #1
kid_video_swap_black:
               leay 512,x
               pshs a,y
               ldd #$8080
kid_video_clear:
               std ,x++
               std ,x++
               std ,x++
               std ,x++
               cmpx 1,s
               bne kid_video_clear
               lda #$36
               sta PIA_FIELD
               tst PIA_COLUMNS
               bsr kid_menu_field
               puls a,y
               ldx #$FFC6
               tsta
               beq kid_video_bits_ready
               leax 1,x
kid_video_bits_ready:
               ldb #4
kid_video_bit:
               sta ,x
               leax 2,x
               decb
               bne kid_video_bit
               sta $FFCF
               sta $FFD0
               sta $FFD2
               jsr kid_menu_field
               sta $FFC0
               sta $FFC2
               sta $FFC4
               lda $FF22
               anda #7
               sta $FF22
               rts

kid_menu_event:
               jsr $400C         ; joystick keyboard and axes, with IRQ masked in reading
kid_menu_process:
               pshs a
               jsr kid_code_complete
               puls a
               tfr a,b
               eora <menu_key
               stb <menu_key
               pshs b
               anda ,s+

; Just count new keys. Space needs to be the ninth event.
kid_menu_code:
               tsta
               beq kid_code_ready
               ldb <kid_code
               cmpb #8
               bne kid_code_compare
               bita #1
               beq kid_code_compare
               lda #$21          ; button and Space close the old code
kid_code_compare:
               ldx #kid_sequence
               cmpa b,x
               bne kid_code_wrong
               inc <kid_code
               ldb <kid_code
               cmpb #9
               bne kid_code_ready
               pshs a
               lda #5
               jsr kid_confirm_code
               puls a
kid_code_ready:
               rts
kid_code_wrong:
               clr <kid_code
               rts
kid_sequence:
               fcb 16,16,8,8,2,4,2,4,$21

; Low, low+right, right, button. Step 4 consumes the whole
; Final pressure so that it is not interpreted as "playing".
kid_hadouken:
               pshs a
               ldb kid_hadouken_step
               cmpb #4
               bne kid_hadouken_entry
               bita #1
               bne kid_hadouken_consume
               clr kid_hadouken_step
               clrb
kid_hadouken_entry:
               bita #1
               bne kid_hadouken_button
               anda #30
               beq kid_hadouken_end
               ldx #kid_hadouken_directions
               cmpa b,x
               beq kid_hadouken_advance
               tstb
               beq kid_hadouken_reset
               decb
               cmpa b,x
               beq kid_hadouken_end
kid_hadouken_reset:
               clrb
               cmpa ,x
               bne kid_hadouken_write
kid_hadouken_advance:
               incb
kid_hadouken_write:
               stb kid_hadouken_step
kid_hadouken_end:
               puls a,pc
kid_hadouken_button:
               cmpb #3
               bne kid_hadouken_end
               inc kid_hadouken_step
               lda #1
               sta <kid_fish_freed
               lda #4
               jsr kid_confirm_code
kid_hadouken_consume:
               leas 1,s
               clra
               rts
kid_hadouken_directions:
               fcb 8,12,4,0
kid_hadouken_step:
               fcb 0

; VDG text footer. Repeat the character line in the 12 scanlines.
kid_menu_status_sound:
               lda sound_muted
               cmpa kid_menu_sound_displayed
               beq kid_menu_sound_ready
               sta kid_menu_sound_displayed
               ldx #kid_menu_sound_on
               tsta
               beq kid_menu_sound_draw
               ldx #kid_menu_sound_muted
kid_menu_sound_draw:
               ldu #$1A91
               ldy #12
kid_menu_sound_line:
               ldb #13
               pshs x,u
kid_menu_sound_letter:
               lda ,x+
               sta ,u
               sta $2000,u
               leau 1,u
               decb
               bne kid_menu_sound_letter
               puls x,u
               leau 32,u
               leay -1,y
               bne kid_menu_sound_line
               ldu #MENU_CREDITS+15*32+17
               ldb #13
kid_menu_sound_credits:
               lda ,x+
               sta ,u+
               decb
               bne kid_menu_sound_credits
kid_menu_sound_ready:
               rts
kid_menu_sound_displayed:
               fcb 0
kid_menu_sound_on:
               fcb $53,$7A,$60,$53,$4F,$55,$4E,$44,$60,$4F,$4E,$60,$60
kid_menu_sound_muted:
               fcb $53,$7A,$60,$53,$4F,$55,$4E,$44,$60,$4F,$46,$46,$60

kid_menu_paint:
               stx menu_lz_origin
               ldd #$2000
               std menu_lz_write
               std menu_lz_input_read
               clr menu_lz_bits
               leau 6144,y
               stu <end_video
kid_menu_block:
               tfr y,u
               jsr kid_menu_byte
               beq kid_menu_graphic
               ldb #12
kid_menu_repeat:
               sta ,u
               leau 32,u
               decb
               bne kid_menu_repeat
               bra kid_menu_advance
kid_menu_graphic:
               ldb #12
kid_menu_pixels:
               jsr kid_menu_byte
               sta ,u
               leau 32,u
               decb
               bne kid_menu_pixels
kid_menu_advance:
               leay 1,y
               tfr y,d
               andb #31
               bne kid_menu_block
               leay 352,y
               cmpy <end_video
               bne kid_menu_block
               rts

kid_trigger_effect:
               pshs cc,a,b,x,u
               jsr effect_trigger
               puls cc,a,b,x,u,pc

kid_menu_paint_treasures:
               ldd ,u++
kid_menu_treasure:
               pshs x,a,b
               ldd ,u++
               leax d,x
               pshs u
               lda 2,s
               jsr $4003             ; painter compiled shared with the game
               puls u
               puls a,b,x
               inca
               decb
               bne kid_menu_treasure
               rts

; Delivers a keyboard step to the same path used by the actual input.
; C indicates end of table. A = maintained, B = newly pressed.
kid_next_command:
               lda <kid_demo_mode
               cmpa #2
               beq kid_demo_external
               ldd ppm_remaining
               beq kid_demo_exhausted
               subd #1
               std ppm_remaining
               jsr ppm_next
               bra kid_demo_buttons
kid_demo_external:
               ldx <kid_demo_cursor
               lda ,x
kid_demo_buttons:
               tfr a,b
               eorb <kid_demo_keys
               sta <kid_demo_keys
               andb <kid_demo_keys
               andcc #$FE
               rts
kid_demo_exhausted:
               orcc #1
               rts

kid_controls_replay:
               fcb 0,1,2,3,4,5,8

; New cardinal directions; diagonals are ignored without losing the prefix.
kid_code_complete:
               tst <kid_demo_mode
               bne kid_replay_ignore
               bita #1
               beq kid_replay_direction
               lda #1             ; Accept Space/button, even with maintained direction
               bra kid_replay_cardinal
kid_replay_direction:
               anda #31
               beq kid_replay_neutral
               tfr a,b
               decb
               pshs a
               andb ,s+
               bne kid_replay_ignore
kid_replay_cardinal:
               cmpa <kid_replay_key
               beq kid_replay_ignore
               sta <kid_replay_key
               ldb <kid_code_replay
               ldx #kid_sequence_replay
               cmpa b,x
               bne kid_replay_wrong
               inc <kid_code_replay
               ldb <kid_code_replay
               cmpb #9
               bne kid_replay_ignore
               lda #4
               sta <kid_demo_mode
               ldx #kid_replay_data
               ldd #kid_replay_data_end
               jsr kid_demo_start
               lda #2             ; grab the vine
               bra kid_confirm_code
kid_replay_neutral:
               clr <kid_replay_key
kid_replay_ignore:
               rts
kid_replay_wrong:
               clr <kid_code_replay
               cmpa #16
               bne kid_replay_ignore
               inc <kid_code_replay
               rts
kid_sequence_replay:
               fcb 16,4,8,2,16,4,8,2,1

; Play the full effect before resuming the song or starting the demo.
kid_confirm_code:
               pshs a,b,x,y,u
               jsr sound_pause
               jsr effects_start
               lda ,s
               jsr effect_trigger
kid_confirm_field:
               jsr kid_menu_field
               jsr effects_field
               ldd <effect_a
               bne kid_confirm_field
               jsr effects_stop
               jsr sound_continue
               puls a,b,x,y,u,pc

kid_points_demo:
               lda <kid_demo_mode
               cmpa #4
               bne kid_points_demo_ready
               ldu #kid_name_replay
               ldb #7
kid_points_demo_ready:
               rts
kid_name_replay:
               fcb 13,21,18,9,12,15,17

; --- kid_menu_lz.inc ---
; 1 KiB LZSS window, used only in instructions. During the game,
; $2000–$23FF again stores the saved creature backgrounds for page A.
menu_lz_origin equ $0307
menu_lz_write equ $0309
menu_lz_input_read equ $030B
menu_lz_remaining equ $030D
menu_lz_control equ $030E
menu_lz_bits equ $030F

; Returns A and Z as LDA ,X+, preserving B/Y/U.
kid_menu_byte:
               pshs b,y
               ldx menu_lz_input_read
               cmpx menu_lz_write
               bne kid_menu_byte_ready
               bsr kid_menu_token
               ldx menu_lz_input_read
kid_menu_byte_ready:
               lda ,x+
               cmpx #$2400
               bne kid_menu_byte_save
               ldx #$2000
kid_menu_byte_save:
               stx menu_lz_input_read
               tsta
               puls b,y,pc

kid_menu_token:
               ldx menu_lz_origin
               tst menu_lz_bits
               bne kid_menu_token_ready
               lda ,x+
               sta menu_lz_control
               lda #8
               sta menu_lz_bits
kid_menu_token_ready:
               dec menu_lz_bits
               lsr menu_lz_control
               bcs kid_menu_reference
               lda ,x+
               stx menu_lz_origin
               ldx menu_lz_write
               sta ,x+
               cmpx #$2400
               bne kid_menu_token_save
               ldx #$2000
kid_menu_token_save:
               stx menu_lz_write
               rts
kid_menu_reference:
               ldd ,x++
               stx menu_lz_origin
               pshs a
               lsra
               lsra
               lsra
               adda #3
               sta menu_lz_remaining
               puls a
               anda #3
               addd menu_lz_write
               cmpa #$24
               bcs kid_menu_ref_ready
               suba #4
kid_menu_ref_ready:
               tfr d,y
               ldx menu_lz_write
kid_menu_copy_ref:
               lda ,y+
               cmpy #$2400
               bne kid_menu_ref_write
               ldy #$2000
kid_menu_ref_write:
               sta ,x+
               cmpx #$2400
               bne kid_menu_ref_count
               ldx #$2000
kid_menu_ref_count:
               dec menu_lz_remaining
               bne kid_menu_copy_ref
               bra kid_menu_token_save
; --- kid_fps.asm ---
; VSYNC counts all fields, including during drawing, and capture
; In the asynchronous build, HSYNC only fires during the PCM blast.
kid_fps_elapsed equ $03C3
kid_fps_pending equ $03C4
kid_fps_start:
               clr kid_fps_fields
               clr kid_fps_frames
               clr kid_fps_value
               lda <limit_time  ; 6 NTSC, 5 PAL, set by sound_start
               ldb #10
               mul
               stb kid_fps_hz
               inc kid_fps_active
               clr <kid_fps_elapsed
               clr <kid_fps_pending
               clr kid_keyboard_previous
               clr kid_keyboard_pending
               clr kid_pacing_started
               ldd #0
               std kid_pacing_fraction
               std kid_pacing_balance
               lda <limit_time
               cmpa #6
               beq kid_pacing_frac_ntsc
               ldd #54110        ; PAL: about 5,826 fields per page
               bra kid_pacing_frac_ready
kid_pacing_frac_ntsc:
               ldd #61434        ; NTSC: about 6,937 fields per page
kid_pacing_frac_ready:
               std kid_pacing_increment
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
               bmi kid_fps_irq_field
               jmp effect_irq_scanline
kid_fps_irq_field:
               inc <kid_fps_elapsed
               inc kid_fps_fields
               lda #1
               sta <kid_fps_pending
               lda PIA_COLUMNS    ; recognition FS independently of rendering
               tst kid_pacing_started
               beq kid_pacing_counted
               ldd kid_pacing_balance
               subd #1
               std kid_pacing_balance
kid_pacing_counted:
               tst kid_demo_mode  ; independent of the embedded replay's inputs
               bne kid_fps_irq_count
               jsr $4009          ; scan the keyboard, without touching the DAC
               tfr a,b
               eora kid_keyboard_previous
               stb kid_keyboard_previous
               anda kid_keyboard_previous
               ora kid_keyboard_pending
               sta kid_keyboard_pending
kid_fps_irq_count:
               lda kid_fps_fields
               cmpa kid_fps_hz
               bcs kid_fps_irq_end
               clr kid_fps_fields
               lda kid_fps_frames
               sta kid_fps_value
               clr kid_fps_frames
kid_fps_irq_end:
               rti

; Called with stops masked. A held direction takes priority over a
; latched direction if the player changed sides within the logical step.
kid_keyboard_game:
               jsr $4009
               ldb kid_keyboard_pending
               clr kid_keyboard_pending
               bita #6
               beq kid_keyboard_merge
               andb #$F9
kid_keyboard_merge:
               pshs b
               ora ,s+
               rts
kid_keyboard_previous:
               fcb 0
kid_keyboard_pending:
               fcb 0

kid_fps_wait:
               tst kid_fps_active
               beq kid_fps_wait_hardware
kid_fps_wait_irq:
               tst <kid_fps_pending
               beq kid_fps_wait_irq
               clr <kid_fps_pending
               jmp effects_field
kid_fps_wait_hardware:
               tst PIA_FIELD
               bpl kid_fps_wait_hardware
               lda PIA_COLUMNS
               jmp effects_field

kid_fps_stop:
               orcc #$10
               clr kid_fps_active
               lda #$36
               clr effect_irq_remaining
               sta PIA_LINE
               sta PIA_FIELD
               ldd #sound_irq
               std $FEF8
               std $010D
               std $FFF8
               rts

kid_fps_frame:
               pshs cc,a,b,x,u
               lda kid_demo_mode
               cmpa #4
               bne kid_pacing_frame_ready
               orcc #$10
               sta kid_pacing_started
               ldd kid_pacing_fraction
               addd kid_pacing_increment
               std kid_pacing_fraction
               ldd kid_pacing_balance
               adcb <limit_time
               adca #0
               std kid_pacing_balance
kid_pacing_frame_ready:
               inc kid_fps_frames
               clr <kid_fps_elapsed
               puls cc,a,b,x,u,pc
kid_fps_active:
               fcb 0
kid_fps_fields:
               fcb 0
kid_fps_frames:
               fcb 0
kid_fps_value:
               fcb 0
kid_fps_hz:
               fcb 60
kid_fps_paused:
               rts

; The long demo uses a cumulative deadline from the first page displayed.
; The VSync watch absorbs the cost of transitions and heavy rooms in
; Later steps. The cadence of the manual game remains at 100 ms.
kid_cadence_zx81:
               lda kid_demo_mode
               cmpa #4
               bne kid_pacing_minimum
               pshs cc,b
               orcc #$10
               ldd kid_pacing_balance
               addb <kid_fps_elapsed
               adca #0
               bmi kid_pacing_balance_negative
               bne kid_pacing_ceiling
               cmpb <limit_time
               bcs kid_pacing_balance_negative
               cmpb #9
               bcc kid_pacing_ceiling
               tfr b,a
               puls cc,b,pc
kid_pacing_ceiling:
               lda #9
               puls cc,b,pc
kid_pacing_balance_negative:
               puls cc,b
kid_pacing_minimum:
               lda <limit_time
               rts
kid_pacing_started:
               fcb 0
kid_pacing_balance:
               fdb 0
kid_pacing_fraction:
               fdb 0
kid_pacing_increment:
               fdb 0
; --- kid_corda_zx.asm ---
; Keeps the original tip at each step. SG24 interpolates
; the curve to this end from the anchor fixed in the center of the screen.
kid_vine_zx_delta equ $037E
kid_vine_zx_sign equ $037F
kid_vine_zx_buffer equ $0380

kid_zx_clock_start:
               ; Status after setting up room 001 and prepare the first step.
               lda #2
               sta <kid_vine_zx_phase
               deca
               sta <kid_crocodile_zx_phase
               bra enemies_invalidate

kid_vine_zx_advance:
               inc <kid_vine_zx_phase
               lda <kid_vine_zx_phase
               cmpa #44
               bcs kid_vine_zx_phase_ready
               clr <kid_vine_zx_phase
kid_vine_zx_phase_ready:
               inc <kid_crocodile_zx_phase
               lda <kid_crocodile_zx_phase
               cmpa #34
               bcs kid_crocodile_zx_phase_ready
               clr <kid_crocodile_zx_phase
kid_crocodile_zx_phase_ready:
               rts

kid_crocodile_zx_frame:
               lda <kid_crocodile_zx_phase
               cmpa #17
               bcs kid_crocodile_zx_closed
               lda #4
               rts
kid_crocodile_zx_closed:
               clra
               rts

kid_vine_zx_shape:
               ldx #kid_vine_zx_tips
               lda <kid_vine_zx_phase
               lda a,x
               lsla
               suba #31
               sta <kid_vine_zx_sign
               bpl kid_vine_zx_amplitude
               nega
kid_vine_zx_amplitude:
               sta <kid_vine_zx_delta
               ldy #kid_vine_zx_curve
               ldx #64
               ldu #kid_vine_zx_buffer
               ldd #$1F00
               std ,u++
kid_vine_zx_line:
               lda ,y+
               ldb <kid_vine_zx_delta
               mul
               addd #128
               tst <kid_vine_zx_sign
               bpl kid_vine_zx_blend
               nega
kid_vine_zx_blend:
               adda #31
               cmpa -2,u
               beq kid_vine_zx_extend
               sta ,u+
               clr ,u+
kid_vine_zx_extend:
               inc -1,u
               leax -1,x
               bne kid_vine_zx_line
               lda #$FF
               sta ,u
               ldu #kid_vine_zx_buffer
               rts
; --- kid_inimigos.asm ---
; Four creature slots. Each slot holds frame, column, baseline.
; Both tracks share their motion pointers, as in the ZX81.
; Page A reuses the opening window after the game is loaded.
; Each drawing routine initializes its flags before the first restore.
enemies_background_a equ $2000

; DP = $03. Transient design status and pair/impare palettes.
; The restorer loads the X/Y position as a word.
enemies_color              equ $03D3
enemies_x                equ $03D4
enemies_y                equ $03D5
enemies_y_half         equ $03D6
enemies_pixels           equ $03D7
enemies_repeats       equ $03D8
enemies_color_above        equ $03D9
enemies_color_below       equ $03DB
enemies_palette           equ $03DD
enemies_band_second    equ $03DE
enemies_band_first   equ $03DF
KID_RESTORE_4X32_GAME    equ $4012

enemies_invalidate:
              clr scenery_phase
              clr crushers_phase
              clr enemies_ready
              clr enemies_spider_phase
              rts

; D = room. U points to the record of the room and is preserved.
enemies_prepare:
              tst enemies_ready
              bne enemies_prepared
              pshs a,b,u
              lda 2,u
              lsra
              lsra
              lsra
              anda #30
              ldx #enemies_movements
              ldy a,x
              sty enemies_move_upper
              puls a,b
              cmpd #89
              bne enemies_move_lower_original
              lda 5,u
              bita #3
              bne enemies_move_lower_original
              ldy #enemy_move_fish_freed
              bra enemies_move_lower_ready
enemies_move_lower_original:
              lda 2,u
              anda #15
              lsla
              ldy a,x
enemies_move_lower_ready:
              sty enemies_move_lower
              ldx #enemies_slots
              ldy #enemies_indices
enemies_create_slot:
              ldb ,y+
              lda b,u
              tfr a,b
              andb #15
              beq enemies_slot_empty
              lsra
              lsra
              lsra
              anda #30
              sta 1,x
              lda ,y+
              sta 2,x
              pshs y
              ldy #enemies_first
              decb
              lda b,y
              puls y
              bra enemies_write_slot
enemies_slot_empty:
              leay 1,y
              lda #$FF
enemies_write_slot:
              sta ,x
              leax 3,x
              cmpx #enemies_slots_end
              bne enemies_create_slot
              inc enemies_ready
              bsr enemies_advance
              ldx #enemies_deltas
enemies_zero_deltas:
              clr ,x+
              cmpx #enemies_deltas_end
              bne enemies_zero_deltas
              puls u
enemies_prepared:
              rts

enemies_advance:
              tst enemies_ready
              beq enemies_prepared
              inc scenery_phase
              inc crushers_phase
              lda crushers_phase
              cmpa #22
              bcs crushers_advance_ready
              clr crushers_phase
crushers_advance_ready:
              inc enemies_spider_phase
              lda enemies_spider_phase
              cmpa #enemies_spider_travel_end-enemies_spider_travel
              bcs enemies_spider_phase_ready
              clr enemies_spider_phase
enemies_spider_phase_ready:
              ldx #enemies_slots
              ldu #enemies_move_upper
enemies_band:
              ldy ,u
              ldb ,y+
              tst ,y
              bpl enemies_store_move
              ldy 1,y
enemies_store_move:
              sty ,u++
              ldy #enemies_steps
              leay b,y
              bsr enemies_move_slot
              bsr enemies_move_slot
              cmpx #enemies_slots_end
              bne enemies_band
              rts

enemies_move_slot:
              tst ,x
              bmi enemies_next_slot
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
              bsr enemies_descriptor
              ldb 2,y
              lda b,u
              sta ,x
              puls u
enemies_next_slot:
              leax 3,x
              rts

; A = table index. U = descriptor, D is destroyed.
enemies_descriptor_size equ 8
enemies_descriptor:
              ldb #enemies_descriptor_size
              mul
              ldu #enemy_frames
              leau d,u
              rts

; X = base of page. Y = routine of the game that counts a pending VSYNC.
; The background is stored in the drawing order and recovered in reverse order.
enemies_page:
              stx enemies_base
              sty enemies_count_field
              ldu #enemies_background_a
              cmpx #$0400
              beq enemies_page_ready
              ldu #enemies_background_b
enemies_page_ready:
              rts

enemies_draw:
              sta enemies_half
              bsr enemies_page
              ldx #enemies_slots
enemies_draw_slot:
              pshs x,u
              lda ,x
              bpl enemies_draw_active
              jmp enemies_draw_empty
enemies_draw_active:
              ldd 1,x
              sta <enemies_x
              subb #3
              lslb
              lslb
              lslb
              jsr enemies_position_visual
              stb <enemies_y
              addb #16
              stb <enemies_y_half
              subb #16
              std ,u++
              stu enemies_background_cursor
              lda ,x
              bsr enemies_descriptor
              lda 7,u
              anda #$7F
enemies_palette_ready:
              sta <enemies_palette
              cmpa #4
              bne enemies_band_ready
              dec <enemies_y_half ; eye y=12.14 in both poses; track since y=15
enemies_band_ready:
              jsr enemies_prepare_color
              jsr enemies_prepare_edge
              ldu ,u
              lda <enemies_y
              jsr enemies_address_line
enemies_group:
              lda ,u+
              lbeq enemies_draw_next
              sta <enemies_repeats
              clra
              ldb ,u+
              std enemies_index_line
              clr enemies_line_fast
              clr enemies_line_fast+1
              lda <enemies_palette
              bne enemies_group_crocodile
              cmpb #(enemy_scanlines_compiled_color-enemy_scanlines_compiled)/2
              bcc enemies_group_data
enemies_group_compiled:
              tst enemies_half_column
              bne enemies_group_data
              lslb
              ldy #enemy_scanlines_compiled
              ldy b,y
              sty enemies_line_fast
              bra enemies_group_data
enemies_group_crocodile:
              cmpa #4
              bne enemies_group_color
              tst enemies_half_column
              bne enemies_group_data
              lda <enemies_x
              cmpa #28
              bcc enemies_group_data
              ; The coloured seat covers the contiguous lines without displacement.
              ldd enemies_index_line
              lslb
              rola
              ldy #enemies_crocodiles_colored
              ldy d,y
              sty enemies_line_fast
              bra enemies_group_ready
enemies_group_color:
              tstb
              beq enemies_group_compiled ; the empty line serves for any palette
              cmpb #(enemy_scanlines_compiled_color-enemy_scanlines_compiled)/2
              bcs enemies_group_data
              cmpb #(enemy_scanlines_compiled_end-enemy_scanlines_compiled)/2
              bcs enemies_group_compiled
enemies_group_data:
              ldd enemies_index_line
              lslb
              rola
              lslb
              rola
              ldy #enemy_scanlines
              leay d,y
              tst enemies_half_column
              beq enemies_group_ready
              ldb #4
              jsr enemies_shift_line
enemies_group_ready:
              pshs u
              ldu enemies_background_cursor
enemies_draw_line:
              lda <enemies_palette
              beq enemies_draw_without_palette
              cmpa #4
              bne enemies_recolor_line
              ldd enemies_line_fast
              bne enemies_draw_without_palette
enemies_recolor_line:
              jsr enemies_color_line
enemies_draw_without_palette:
              lda <enemies_y
              cmpa #176
              bcs enemies_draw_visible
              jmp enemies_draw_clip
enemies_draw_visible:
              pshs x,y
              ldb <enemies_band_first
              beq enemies_draw_contiguous
              lda <enemies_band_second
              pshs a
enemies_draw_edge_band:
              tst <enemies_palette
              beq enemies_draw_edge_original
enemies_draw_edge_color:
              lda ,x
              sta ,u+
              lda ,y+
              beq enemies_draw_edge_without_color
              bita #15
              beq enemies_draw_edge_write_color
              anda #15
              ora <enemies_color
enemies_draw_edge_write_color:
              sta ,x
enemies_draw_edge_without_color:
              leax 1,x
              decb
              bne enemies_draw_edge_color
              bra enemies_draw_edge_end_band
enemies_draw_edge_original:
              lda ,x
              sta ,u+
              lda ,y+
              beq enemies_draw_edge_original_next
              sta ,x
enemies_draw_edge_original_next:
              leax 1,x
              decb
              bne enemies_draw_edge_original
enemies_draw_edge_end_band:
              ldb ,s
              beq enemies_draw_edge_ready
              clr ,s
              leax -32,x
              bra enemies_draw_edge_band
enemies_draw_edge_ready:
              leas 1,s
              bra enemies_draw_pixels_ready
enemies_draw_contiguous:
              ldd ,x
              std ,u++
              ldd 2,x
              std ,u++
              ldd enemies_line_fast
              beq enemies_draw_width
              tfr d,y
              lda <enemies_palette
              cmpa #4
              beq enemies_draw_crocodile
              jsr ,y
              bra enemies_draw_pixels_ready
enemies_draw_crocodile:
              lda <enemies_y
              bita #1
              beq enemies_crocodile_write
              cmpa <enemies_y_half
              bcc enemies_crocodile_yellow
              leay 4,y
              bra enemies_crocodile_write
enemies_crocodile_yellow:
              leay 8,y
enemies_crocodile_write:
              lda ,y
              beq enemies_crocodile_celula1
              sta ,x
enemies_crocodile_celula1:
              lda 1,y
              beq enemies_crocodile_celula2
              sta 1,x
enemies_crocodile_celula2:
              lda 2,y
              beq enemies_crocodile_celula3
              sta 2,x
enemies_crocodile_celula3:
              lda 3,y
              beq enemies_draw_pixels_ready
              sta 3,x
              bra enemies_draw_pixels_ready
enemies_draw_width:
              ldb enemies_width
              cmpb #5
              bne enemies_draw_choose_loop
              lda 4,x
              sta ,u+
enemies_draw_choose_loop:
              tst <enemies_palette
              beq enemies_draw_original
enemies_draw_color:
              lda ,y+
              beq enemies_draw_without_color
              bita #15
              beq enemies_draw_write_color
              anda #15
              ora <enemies_color
enemies_draw_write_color:
              sta ,x
enemies_draw_without_color:
              leax 1,x
              decb
              bne enemies_draw_color
              bra enemies_draw_pixels_ready
enemies_draw_original:
              lda ,y+
              beq enemies_draw_original_next
              sta ,x
enemies_draw_original_next:
              leax 1,x
              decb
              bne enemies_draw_original
enemies_draw_pixels_ready:
              puls x,y
              bra enemies_draw_line_ready
enemies_draw_clip:
              ldb enemies_width
              leau b,u
enemies_draw_line_ready:
              leax 32,x
              inc <enemies_y
              bne enemies_draw_without_wrap_y
              ldx enemies_base
              ldb <enemies_x
              abx
enemies_draw_without_wrap_y:
              dec <enemies_repeats
              lbne enemies_draw_line
              stu enemies_background_cursor
              puls u
              lbra enemies_group
enemies_draw_empty:
              sta ,u
enemies_draw_next:
              puls x,u
              jsr enemies_service_field
              leau 162,u
              leax 3,x
              cmpx #enemies_slots_end
              lbne enemies_draw_slot
              rts

; The adjoining paths use zero as the marker for the first track.
enemies_prepare_edge:
              ldb <enemies_x
              cmpb #28
              bcc enemies_prepare_edge_width
              clr <enemies_band_first
              rts
enemies_prepare_edge_width:
              lda enemies_width
; A = width, B = initial column. Save the two counts for the whole sprite.
enemies_divide_band:
              negb
              addb #32
              stb <enemies_band_first
              suba <enemies_band_first
              bcc enemies_divide_band_end
              adda <enemies_band_first
              sta <enemies_band_first
              clra
enemies_divide_band_end:
              sta <enemies_band_second
              rts

enemies_restore:
              jsr enemies_page
              leau 486,u
              ldy #4
enemies_restore_slot:
              pshs y,u            ; Y turns given from line; counter saved by slot
              ldd ,u++
              bmi enemies_restore_next
              ; Bit 5 indicates width of five bytes. From y=145
              ; Some line of sprite is out of the game range.
              cmpa #28
              bhi enemies_restore_clipped
              cmpb #144
              bhi enemies_restore_clipped
              sta <enemies_x
              tfr b,a
              jsr enemies_address_line
              jsr KID_RESTORE_4X32_GAME
              bra enemies_restore_next
enemies_restore_clipped:
              pshs b
              ldb #4
              bita #32
              beq enemies_restore_width
              incb
enemies_restore_width:
              stb enemies_width
              anda #31
              puls b
              std <enemies_x
              bsr enemies_prepare_edge
              lda #32
              sta <enemies_repeats
              lda <enemies_y
              bsr enemies_address_line
enemies_restore_line:
              lda <enemies_y
              cmpa #176
              bcc enemies_restore_clip
              ldb <enemies_band_first
              bne enemies_restore_edge
              pulu d,y            ; S remains available for audio IRQs
              std ,x
              sty 2,x
              lda enemies_width
              cmpa #5
              bne enemies_restore_line_ready
              lda ,u+
              sta 4,x
              bra enemies_restore_line_ready
enemies_restore_clip:
              ldb enemies_width
              leau b,u
enemies_restore_line_ready:
              leax 32,x
              inc <enemies_y
              bne enemies_restore_without_wrap_y
              ldx enemies_base
              ldb <enemies_x
              abx
enemies_restore_without_wrap_y:
              dec <enemies_repeats
              bne enemies_restore_line
enemies_restore_next:
              puls y,u
              bsr enemies_service_field
              leau -162,u
              leay -1,y
              bne enemies_restore_slot
              rts

enemies_restore_edge:
              lda <enemies_band_second
              pshs a,x
enemies_restore_edge_band:
              lda ,u+
              sta ,x+
              decb
              bne enemies_restore_edge_band
              ldb ,s
              beq enemies_restore_edge_ready
              clr ,s
              leax -32,x
              bra enemies_restore_edge_band
enemies_restore_edge_ready:
              puls a,x
              bra enemies_restore_line_ready

enemies_service_field:
              pshs a,b,x,y,u
              ldx enemies_count_field
              jsr ,x
              puls a,b,x,y,u,pc

enemies_address_line:
              ldb #32
              mul
              ldx enemies_base
              leax d,x
              ldb <enemies_x
              abx
              rts

; A = final column, B = final line. Logical deltas remain intact.
enemies_position_visual:
              clr enemies_half_column
              pshs a
              lda #4
              sta enemies_width
              tst enemies_half
              beq enemies_position_normal
              ; The line uses the delta of four pixels, including in diagonals.
              lda 13,x
              lsla
              lsla
              nega
              pshs a
              addb ,s+
              tst 12,x
              beq enemies_position_normal
              inc enemies_half_column
              inc enemies_width
              puls a
              tst 12,x
              bmi enemies_position_left
              deca
enemies_position_left:
              anda #31
              sta <enemies_x
              ora #32
              rts
enemies_position_normal:
              puls a,pc

; It turns the SG24 line of the compiled pose into five cells.
; two colors find the same cell, prevails the right half.
enemies_shift_line:
              pshs u
              ldu #enemies_line_half
              stb enemies_shift_remaining
              clr enemies_half_previous
enemies_shift_cell:
              ldb ,y+
              lda enemies_half_previous
              bitb #$0A
              beq enemies_shift_store
              anda #$0A
              pshs a
              tfr b,a
              anda #$F0
              ora ,s+
              ora #$05
enemies_shift_store:
              sta ,u+
              clr enemies_half_previous
              bitb #5
              beq enemies_shift_next
              andb #$F0
              orb #$0A
              stb enemies_half_previous
enemies_shift_next:
              dec enemies_shift_remaining
              bne enemies_shift_cell
              lda enemies_half_previous
              sta ,u
              ldy #enemies_line_half
              puls u,pc

; X points to x, y, direction and pose of the Kid. A indicates if it is on the rope.
; Compares ZX81 cells, such as $4FA2–$4FA8. C = collision.
; In case of collision, X points to the slot found.
enemies_arrival_test equ $036E    ; kid_entry_test in the game module
enemies_collision:
              stx crushers_kid
              tsta
              bne enemies_collision_vine
              lda 3,x
              bra enemies_collision_direction
enemies_collision_vine:
              lda #3
enemies_collision_direction:
              tst 2,x
              beq enemies_collision_pose
              adda #4
enemies_collision_pose:
              ldb #12
              mul
              ldy #enemies_kid_glyphs
              leay d,y
              sty enemies_kid_pose
              ldd ,x
              deca
              decb
              lsrb
              lsrb
              lsrb
              std enemies_kid_x
              ldx #enemies_slots
enemies_collision_slot:
              lda ,x
              bmi enemies_collision_next
              lda enemies_kid_y
              suba 2,x
              adda #3
              cmpa #7
              bcc enemies_collision_next
              suba #3
              sta enemies_line_relative
              lda enemies_kid_x
              suba 1,x
              adda #2
              anda #31
              cmpa #6
              bcc enemies_collision_next
              suba #2
              sta enemies_column_relative
              lda ,x
              jsr enemies_descriptor
              ldu 2,u
              ldy enemies_kid_pose
              lda #4
              sta <enemies_repeats
enemies_collision_line:
              lda enemies_line_relative
              cmpa #4
              bcc enemies_collision_jump_line
              lsla
              lsla
              sta enemies_index
              lda enemies_column_relative
              sta enemies_column
              ldb #3
              stb <enemies_pixels
enemies_collision_pixel:
              ldb ,y+
              beq enemies_collision_pixel_ready
              lda enemies_column
              cmpa #4
              bcc enemies_collision_pixel_ready
              adda enemies_index
              lda a,u
              beq enemies_collision_pixel_ready
              tst enemies_arrival_test
              bne enemies_touched
              pshs b
              cmpa ,s+
              bne enemies_touched
enemies_collision_pixel_ready:
              inc enemies_column
              dec <enemies_pixels
              bne enemies_collision_pixel
              bra enemies_collision_line_ready
enemies_collision_jump_line:
              leay 3,y
enemies_collision_line_ready:
              inc enemies_line_relative
              dec <enemies_repeats
              bne enemies_collision_line
enemies_collision_next:
              leax 3,x
              cmpx #enemies_slots_end
              lbne enemies_collision_slot
              andcc #$FE
              rts
enemies_touched:
              orcc #1
              rts

enemies_spider_step:
              pshs b,u
              lda enemies_spider_phase
              ldu #enemies_spider_travel
              tstb
              beq enemies_spider_full
              tfr a,b
              tsta
              beq enemies_spider_wrap
              decb
              bra enemies_spider_half
enemies_spider_wrap:
              ldb #enemies_spider_travel_end-enemies_spider_travel
              decb
enemies_spider_half:
              lda a,u
              adda b,u
              lsra
              puls b,u,pc
enemies_spider_full:
              lda a,u
              puls b,u,pc

; Calculate the pair/impare pairs and the band once per creature.
; The hot line only consults height and parity.
enemies_prepare_color:
              pshs y
              ldb <enemies_palette
              lslb
              ldy #enemies_colors
              ldd b,y
              std <enemies_color_above
              std <enemies_color_below
              ldb <enemies_palette
              cmpb #3
              bne enemies_prepare_invader
              ldd #$B0B0
              std <enemies_color_below
enemies_prepare_invader:
              cmpb #5
              bne enemies_prepare_crocodile
              ldd #$E0E0
              std <enemies_color_above
enemies_prepare_crocodile:
              cmpb #4
              bne enemies_prepare_color_end
              lda #$90
              sta <enemies_color_below+1
enemies_prepare_color_end:
              puls y,pc
enemies_color_line:
              ldb <enemies_y
              cmpb <enemies_y_half
              bcc enemies_color_line_below
              lsrb
              bcs enemies_color_line_odd
              lda <enemies_color_above
              bra enemies_color_ready
enemies_color_line_odd:
              lda <enemies_color_above+1
              bra enemies_color_ready
enemies_color_line_below:
              lsrb
              bcs enemies_color_line_below_odd
              lda <enemies_color_below
              bra enemies_color_ready
enemies_color_line_below_odd:
              lda <enemies_color_below+1
enemies_color_ready:
              sta <enemies_color
              rts
; X = page, U = record, A = phase of the room, B = half step.
enemies_mojarra:
              stb enemies_half
              stx enemies_base
              ldb 7,u
              bitb #8
              lbeq enemies_mojarra_end
              ldb 3,u
              lbpl enemies_mojarra_end
              stx enemies_base
              nega
              adda #22
              anda #31
              sta <enemies_x
              lda #128
              bitb #$20
              beq enemies_mojarra_y
              lda #144
enemies_mojarra_y:
              sta <enemies_y
              lda #8
              sta <enemies_palette
              ldu #enemy_mojarra_on_cyan
              bitb #$40
              bne enemies_mojarra_blue
              tst enemies_half
              beq enemies_mojarra_color
              inc enemies_half     ; 2: Half step with cyan contour
              ldu #enemy_mojarra_cyan_half
              bra enemies_mojarra_color
enemies_mojarra_blue:
              dec <enemies_palette
              ldu #enemy_mojarra_black
enemies_mojarra_color:
              jsr enemies_prepare_color
              lda #9
              tst enemies_half
              beq enemies_mojarra_width
              inca                  ; half cell displacement requires a tenth byte
enemies_mojarra_width:
              ldb <enemies_x
              jsr enemies_divide_band
              ldy #32
enemies_mojarra_line:
              bsr enemies_color_line
              lda <enemies_y
              jsr enemies_address_line
              lda enemies_half
              beq enemies_mojarra_columns
              pshs u,y
              deca
              bne enemies_mojarra_line_cyan
              tfr u,y
              ldb #9
              jsr enemies_shift_line
              tfr y,u
              bra enemies_mojarra_columns
enemies_mojarra_line_cyan:
              ldu ,u
enemies_mojarra_columns:
              ldd <enemies_band_second
              pshs a
enemies_mojarra_pixel:
              lda ,u+
              anda #$0F            ; $80 in the pose, $00 after shifting half a cell
              beq enemies_mojarra_transparent
              ora <enemies_color
              sta ,x
enemies_mojarra_transparent:
              leax 1,x
              decb
              bne enemies_mojarra_pixel
              ldb ,s
              beq enemies_mojarra_end_band
              clr ,s
              leax -32,x
              bra enemies_mojarra_pixel
enemies_mojarra_end_band:
              leas 1,s
              lda enemies_half
              beq enemies_mojarra_next
              puls u,y
              deca
              bne enemies_mojarra_table
              leau 9,u
              bra enemies_mojarra_next
enemies_mojarra_table:
              leau 2,u
enemies_mojarra_next:
              inc <enemies_y
              leay -1,y
              bne enemies_mojarra_line
enemies_mojarra_end:
              rts

enemies_colors:
              fcb 0,0,$80,$D0,$F0,$90,$F0,$B0,$80,$D0
              fcb $E0,$80,$C0,$C0,$F0,$B0,$A0,$E0

; The complete water band is repainted before this sprite on each page.
; No previous fish pixels or cached fish background survive the next frame.

enemies_indices:
              fcb 0,12,1,12,8,21,9,21
enemies_ready:
              fcb 0
enemies_slots:
              fcb $FF,0,0,$FF,0,0,$FF,0,0,$FF,0,0
enemies_slots_end:
enemies_deltas:
              fcb 0,0,0,0,0,0,0,0,0,0,0,0
enemies_deltas_end:
enemies_move_upper:
              fdb 0
enemies_move_lower:
              fdb 0
enemies_spider_phase:
              fcb 0
enemies_base:
              fdb 0
enemies_count_field:
              fdb 0
enemies_background_cursor:
              fdb 0
enemies_kid_pose:
              fdb 0
enemies_kid_x:
              fcb 0
enemies_kid_y:
              fcb 0
enemies_line_relative:
              fcb 0
enemies_column_relative:
              fcb 0
enemies_column:
              fcb 0
enemies_index:
              fcb 0
enemies_half:
              fcb 0
enemies_half_column:
              fcb 0
enemies_width:
              fcb 4
enemies_half_previous:
              fcb 0
enemies_line_half:
              fcb 0,0,0,0,0,0,0,0,0,0
enemies_shift_remaining:
              fcb 0
enemies_index_line:
              fdb 0
enemies_line_fast:
              fdb 0
; --- kid_animais_desenho.asm ---
; X = video address, U = pose. Select parity at the beginning
; from each group, then switch between the lines already colored.
kid_animals_draw:
              pshs y
kid_animals_group:
              lda ,u+
              beq kid_animals_drawing_end
              pshs a
              clra
              ldb ,u+
              lslb
              rola
              lslb
              rola
              ldy #compiled_animal_scanlines
              leay d,y
              tfr x,d
              bitb #32
              bne kid_animals_line_odd
kid_animals_line_even:
              jsr [,y]
              leax 32,x
              dec ,s
              beq kid_animals_group_end
kid_animals_line_odd:
              jsr [2,y]
              leax 32,x
              dec ,s
              bne kid_animals_line_even
kid_animals_group_end:
              leas 1,s
              bra kid_animals_group
kid_animals_drawing_end:
              puls y,pc

; B = wire height, greater than zero. X returns in the body line.
kid_spider_draw_thread:
              lda #$C5
kid_spider_thread_line:
              sta ,x
              leax 32,x
              decb
              bne kid_spider_thread_line
              rts

; --- animais_linhas_compiladas.inc ---
compiled_animal_scanlines:
    fdb compiled_animal_scanlines_0,compiled_animal_scanlines_0,compiled_animal_scanlines_2,compiled_animal_scanlines_3,compiled_animal_scanlines_4,compiled_animal_scanlines_5,compiled_animal_scanlines_6,compiled_animal_scanlines_7,compiled_animal_scanlines_8,compiled_animal_scanlines_9,compiled_animal_scanlines_10,compiled_animal_scanlines_11,compiled_animal_scanlines_12,compiled_animal_scanlines_13,compiled_animal_scanlines_14,compiled_animal_scanlines_15,compiled_animal_scanlines_16,compiled_animal_scanlines_17,compiled_animal_scanlines_18,compiled_animal_scanlines_19,compiled_animal_scanlines_20,compiled_animal_scanlines_21,compiled_animal_scanlines_22,compiled_animal_scanlines_23,compiled_animal_scanlines_24,compiled_animal_scanlines_25,compiled_animal_scanlines_26,compiled_animal_scanlines_27,compiled_animal_scanlines_28,compiled_animal_scanlines_29,compiled_animal_scanlines_30,compiled_animal_scanlines_31,compiled_animal_scanlines_32,compiled_animal_scanlines_33,compiled_animal_scanlines_34,compiled_animal_scanlines_35,compiled_animal_scanlines_4,compiled_animal_scanlines_37,compiled_animal_scanlines_38,compiled_animal_scanlines_39,compiled_animal_scanlines_32,compiled_animal_scanlines_41,compiled_animal_scanlines_30,compiled_animal_scanlines_43,compiled_animal_scanlines_28,compiled_animal_scanlines_45,compiled_animal_scanlines_26,compiled_animal_scanlines_47,compiled_animal_scanlines_24,compiled_animal_scanlines_49,compiled_animal_scanlines_50,compiled_animal_scanlines_50,compiled_animal_scanlines_52,compiled_animal_scanlines_53,compiled_animal_scanlines_54,compiled_animal_scanlines_55,compiled_animal_scanlines_56,compiled_animal_scanlines_57,compiled_animal_scanlines_58,compiled_animal_scanlines_59,compiled_animal_scanlines_60,compiled_animal_scanlines_61,compiled_animal_scanlines_62,compiled_animal_scanlines_63,compiled_animal_scanlines_64,compiled_animal_scanlines_65,compiled_animal_scanlines_66,compiled_animal_scanlines_67,compiled_animal_scanlines_68,compiled_animal_scanlines_69,compiled_animal_scanlines_70,compiled_animal_scanlines_71,compiled_animal_scanlines_72,compiled_animal_scanlines_73,compiled_animal_scanlines_74,compiled_animal_scanlines_75,compiled_animal_scanlines_76,compiled_animal_scanlines_77,compiled_animal_scanlines_78,compiled_animal_scanlines_79,compiled_animal_scanlines_80,compiled_animal_scanlines_81,compiled_animal_scanlines_82,compiled_animal_scanlines_83,compiled_animal_scanlines_84,compiled_animal_scanlines_85,compiled_animal_scanlines_86,compiled_animal_scanlines_87,compiled_animal_scanlines_88,compiled_animal_scanlines_89,compiled_animal_scanlines_90,compiled_animal_scanlines_91,compiled_animal_scanlines_92,compiled_animal_scanlines_93,compiled_animal_scanlines_94,compiled_animal_scanlines_95
compiled_animal_scanlines_0:
    rts
compiled_animal_scanlines_2:
    lda #$8A
    sta 4,x
    rts
compiled_animal_scanlines_3:
    lda #$DA
    sta 4,x
    rts
compiled_animal_scanlines_4:
    ldd #$858F
    std 3,x
    rts
compiled_animal_scanlines_5:
    ldd #$D5DF
    std 3,x
    rts
compiled_animal_scanlines_6:
    ldd #$858F
    std ,x
    ldd #$8F8F
    std 2,x
    lda #$85
    sta 4,x
    rts
compiled_animal_scanlines_7:
    ldd #$D5DF
    std ,x
    ldd #$DFDF
    std 2,x
    lda #$D5
    sta 4,x
    rts
compiled_animal_scanlines_8:
    ldd #$8F8F
    std ,x
    std 2,x
    lda #$85
    sta 4,x
    rts
compiled_animal_scanlines_9:
    ldd #$DFDF
    std ,x
    std 2,x
    lda #$D5
    sta 4,x
    rts
compiled_animal_scanlines_10:
    ldd #$8F8F
    std ,x
    std 2,x
    sta 4,x
    rts
compiled_animal_scanlines_11:
    ldd #$9F9F
    std ,x
    std 2,x
    sta 4,x
    rts
compiled_animal_scanlines_12:
    ldd #$8A8A
    std ,x
    std 2,x
    lda #$8F
    sta 4,x
    rts
compiled_animal_scanlines_13:
    ldd #$9A9A
    std ,x
    std 2,x
    lda #$9F
    sta 4,x
    rts
compiled_animal_scanlines_14:
    ldd #$8585
    std ,x
    std 2,x
    lda #$8F
    sta 4,x
    rts
compiled_animal_scanlines_15:
    ldd #$9595
    std ,x
    std 2,x
    lda #$9F
    sta 4,x
    rts
compiled_animal_scanlines_16:
    ldd #$8585
    std ,x
    std 2,x
    lda #$8A
    sta 4,x
    rts
compiled_animal_scanlines_17:
    ldd #$9595
    std ,x
    std 2,x
    lda #$9A
    sta 4,x
    rts
compiled_animal_scanlines_18:
    ldd #$858F
    std ,x
    ldd #$8F8F
    std 2,x
    rts
compiled_animal_scanlines_19:
    ldd #$959F
    std ,x
    ldd #$9F9F
    std 2,x
    rts
compiled_animal_scanlines_20:
    ldd #$8F8F
    std ,x
    std 2,x
    rts
compiled_animal_scanlines_21:
    ldd #$9F9F
    std ,x
    std 2,x
    rts
compiled_animal_scanlines_22:
    ldd #$858F
    std ,x
    ldd #$8F8A
    std 2,x
    rts
compiled_animal_scanlines_23:
    ldd #$959F
    std ,x
    ldd #$9F9A
    std 2,x
    rts
compiled_animal_scanlines_24:
    ldd #$858F
    std ,x
    lda #$8F
    sta 2,x
    rts
compiled_animal_scanlines_25:
    ldd #$D5DF
    std ,x
    lda #$DF
    sta 2,x
    rts
compiled_animal_scanlines_26:
    ldd #$8F8F
    std ,x
    ldd #$8F8A
    std 2,x
    rts
compiled_animal_scanlines_27:
    ldd #$DFDF
    std ,x
    ldd #$DFDA
    std 2,x
    rts
compiled_animal_scanlines_28:
    ldd #$8A8A
    std ,x
    ldd #$8A8F
    std 2,x
    sta 4,x
    rts
compiled_animal_scanlines_29:
    ldd #$DADA
    std ,x
    ldd #$DADF
    std 2,x
    sta 4,x
    rts
compiled_animal_scanlines_30:
    ldd #$8A8A
    std ,x
    ldd #$8A8F
    std 2,x
    lda #$8F
    sta 4,x
    rts
compiled_animal_scanlines_31:
    ldd #$DADA
    std ,x
    ldd #$DADF
    std 2,x
    lda #$DF
    sta 4,x
    rts
compiled_animal_scanlines_32:
    ldd #$8A8A
    std ,x
    ldd #$8A85
    std 2,x
    lda #$8F
    sta 4,x
    rts
compiled_animal_scanlines_33:
    ldd #$DADA
    std ,x
    ldd #$DAD5
    std 2,x
    lda #$DF
    sta 4,x
    rts
compiled_animal_scanlines_34:
    ldd #$8585
    std 3,x
    rts
compiled_animal_scanlines_35:
    ldd #$D5D5
    std 3,x
    rts
compiled_animal_scanlines_37:
    ldd #$959F
    std 3,x
    rts
compiled_animal_scanlines_38:
    lda #$8F
    sta 4,x
    rts
compiled_animal_scanlines_39:
    lda #$9F
    sta 4,x
    rts
compiled_animal_scanlines_41:
    ldd #$9A9A
    std ,x
    ldd #$9A95
    std 2,x
    lda #$9F
    sta 4,x
    rts
compiled_animal_scanlines_43:
    ldd #$9A9A
    std ,x
    ldd #$9A9F
    std 2,x
    lda #$9F
    sta 4,x
    rts
compiled_animal_scanlines_45:
    ldd #$9A9A
    std ,x
    ldd #$9A9F
    std 2,x
    sta 4,x
    rts
compiled_animal_scanlines_47:
    ldd #$9F9F
    std ,x
    ldd #$9F9A
    std 2,x
    rts
compiled_animal_scanlines_49:
    ldd #$959F
    std ,x
    lda #$9F
    sta 2,x
    rts
compiled_animal_scanlines_50:
    lda #$C5
    sta 3,x
    rts
compiled_animal_scanlines_52:
    lda #$85
    sta 1,x
    lda #$C5
    sta 3,x
    lda #$85
    sta 5,x
    rts
compiled_animal_scanlines_53:
    lda #$95
    sta 1,x
    lda #$C5
    sta 3,x
    lda #$95
    sta 5,x
    rts
compiled_animal_scanlines_54:
    ldd #$8585
    std ,x
    lda #$C5
    sta 3,x
    ldd #$8585
    std 5,x
    rts
compiled_animal_scanlines_55:
    ldd #$9595
    std ,x
    lda #$C5
    sta 3,x
    ldd #$9595
    std 5,x
    rts
compiled_animal_scanlines_56:
    ldd #$8585
    std ,x
    ldd #$8AC5
    std 2,x
    ldd #$8F85
    std 5,x
    rts
compiled_animal_scanlines_57:
    ldd #$9595
    std ,x
    ldd #$9AC5
    std 2,x
    ldd #$9F95
    std 5,x
    rts
compiled_animal_scanlines_58:
    lda #$85
    sta ,x
    ldd #$8AC5
    std 2,x
    ldd #$8A85
    std 5,x
    rts
compiled_animal_scanlines_59:
    lda #$95
    sta ,x
    ldd #$9AC5
    std 2,x
    ldd #$9A95
    std 5,x
    rts
compiled_animal_scanlines_60:
    lda #$85
    sta ,x
    ldd #$8FC5
    std 2,x
    ldd #$858A
    std 4,x
    sta 6,x
    rts
compiled_animal_scanlines_61:
    lda #$95
    sta ,x
    ldd #$9FC5
    std 2,x
    ldd #$959A
    std 4,x
    sta 6,x
    rts
compiled_animal_scanlines_62:
    lda #$85
    sta ,x
    ldd #$85C5
    std 2,x
    sta 4,x
    sta 6,x
    rts
compiled_animal_scanlines_63:
    lda #$95
    sta ,x
    ldd #$95C5
    std 2,x
    sta 4,x
    sta 6,x
    rts
compiled_animal_scanlines_64:
    lda #$85
    sta ,x
    ldd #$858F
    std 2,x
    lda #$8F
    sta 4,x
    lda #$85
    sta 6,x
    rts
compiled_animal_scanlines_65:
    lda #$95
    sta ,x
    ldd #$959F
    std 2,x
    lda #$9F
    sta 4,x
    lda #$95
    sta 6,x
    rts
compiled_animal_scanlines_66:
    ldd #$858A
    std ,x
    ldd #$858F
    std 2,x
    lda #$8F
    sta 4,x
    sta 6,x
    rts
compiled_animal_scanlines_67:
    ldd #$959A
    std ,x
    ldd #$959F
    std 2,x
    lda #$9F
    sta 4,x
    sta 6,x
    rts
compiled_animal_scanlines_68:
    ldd #$8A85
    std 1,x
    ldd #$8F8F
    std 3,x
    lda #$8A
    sta 6,x
    rts
compiled_animal_scanlines_69:
    ldd #$9A95
    std 1,x
    ldd #$9F9F
    std 3,x
    lda #$9A
    sta 6,x
    rts
compiled_animal_scanlines_70:
    ldd #$8F8F
    std 1,x
    std 3,x
    ldd #$8F8A
    std 5,x
    rts
compiled_animal_scanlines_71:
    ldd #$9F9F
    std 1,x
    std 3,x
    ldd #$9F9A
    std 5,x
    rts
compiled_animal_scanlines_72:
    ldd #$858F
    std 1,x
    ldd #$8F8F
    std 3,x
    sta 5,x
    rts
compiled_animal_scanlines_73:
    ldd #$959F
    std 1,x
    ldd #$9F9F
    std 3,x
    sta 5,x
    rts
compiled_animal_scanlines_74:
    ldd #$858F
    std 2,x
    lda #$8F
    sta 4,x
    rts
compiled_animal_scanlines_75:
    ldd #$959F
    std 2,x
    lda #$9F
    sta 4,x
    rts
compiled_animal_scanlines_76:
    ldd #$858F
    std 1,x
    ldd #$8585
    std 3,x
    lda #$8F
    sta 5,x
    rts
compiled_animal_scanlines_77:
    ldd #$959F
    std 1,x
    ldd #$9595
    std 3,x
    lda #$9F
    sta 5,x
    rts
compiled_animal_scanlines_78:
    ldd #$8F8F
    std 1,x
    ldd #$8585
    std 3,x
    ldd #$8F8A
    std 5,x
    rts
compiled_animal_scanlines_79:
    ldd #$9F9F
    std 1,x
    ldd #$9595
    std 3,x
    ldd #$9F9A
    std 5,x
    rts
compiled_animal_scanlines_80:
    lda #$85
    sta ,x
    sta 2,x
    sta 4,x
    sta 6,x
    rts
compiled_animal_scanlines_81:
    lda #$95
    sta ,x
    sta 2,x
    sta 4,x
    sta 6,x
    rts
compiled_animal_scanlines_82:
    lda #$85
    sta ,x
    lda #$8F
    sta 2,x
    ldd #$858A
    std 4,x
    sta 6,x
    rts
compiled_animal_scanlines_83:
    lda #$95
    sta ,x
    lda #$9F
    sta 2,x
    ldd #$959A
    std 4,x
    sta 6,x
    rts
compiled_animal_scanlines_84:
    lda #$85
    sta ,x
    lda #$8A
    sta 2,x
    ldd #$8A85
    std 5,x
    rts
compiled_animal_scanlines_85:
    lda #$95
    sta ,x
    lda #$9A
    sta 2,x
    ldd #$9A95
    std 5,x
    rts
compiled_animal_scanlines_86:
    lda #$8A
    sta 2,x
    sta 5,x
    rts
compiled_animal_scanlines_87:
    lda #$9A
    sta 2,x
    sta 5,x
    rts
compiled_animal_scanlines_88:
    lda #$8F
    sta 2,x
    ldd #$858A
    std 4,x
    rts
compiled_animal_scanlines_89:
    lda #$9F
    sta 2,x
    ldd #$959A
    std 4,x
    rts
compiled_animal_scanlines_90:
    ldd #$8585
    std ,x
    lda #$8A
    sta 2,x
    ldd #$8F85
    std 5,x
    rts
compiled_animal_scanlines_91:
    ldd #$9595
    std ,x
    lda #$9A
    sta 2,x
    ldd #$9F95
    std 5,x
    rts
compiled_animal_scanlines_92:
    ldd #$8585
    std ,x
    std 5,x
    rts
compiled_animal_scanlines_93:
    ldd #$9595
    std ,x
    std 5,x
    rts
compiled_animal_scanlines_94:
    lda #$85
    sta 1,x
    sta 5,x
    rts
compiled_animal_scanlines_95:
    lda #$95
    sta 1,x
    sta 5,x
    rts
; --- kid_cenario.asm ---
; Scenery shares the creation clock: one step per original ZX81 command.
scenery_floor_column:
              sta ,x
              sta 32,x
              sta 64,x
              sta 96,x
              rts

; B = width in bytes. Y is temporary and the caller restores X, Y and U.
scenery_copy_text:
              clra
              lsrb
              tfr d,y
              bcc scenery_text_pairs
              lda ,u+
              sta ,x+
scenery_text_pairs:
              leay ,y
              beq scenery_text_end
scenery_text_word:
              ldd ,u++
              std ,x++
              leay -1,y
              bne scenery_text_word
scenery_text_end:
              rts

; X = page, U = room, Y = existing SG24 sky renderer.
scenery_draw:
              pshs b,x,y,u
              lda 4,u
              bita #$C0
              lbeq scenery_without_clouds
              anda #$C0
              cmpa #$40
              bne scenery_moving
              tst ,s
              bne scenery_return
              lda 4,u
              jsr ,y
              bra scenery_return
scenery_moving:
              ldb scenery_phase
              andb #31
              cmpa #$80
              beq scenery_direction
              negb
              andb #31
scenery_direction:
              ldu #scenery_phase_a
              cmpx #$0400
              beq scenery_page
              leau 1,u
scenery_page:
              tfr b,a
              suba ,u
              stb ,u
              tst ,s
              bne scenery_delta
              pshs b
              ldu 6,s
              lda 4,u
              jsr ,y
              puls a
              ldx 1,s
scenery_delta:
              anda #31
              beq scenery_return
              cmpa #1
              beq scenery_left
              cmpa #31
              beq scenery_right
              cmpa #2
              lbeq scenery_left_double
              cmpa #30
              lbeq scenery_right_double
              tfr a,b
              bsr scenery_scroll
scenery_return:
              puls b,x,y,u,pc
scenery_left:
              ldu #40
scenery_left_line:
              lda ,x
              pshs a
              ldb #15
              stb scenery_repeats
scenery_left_even:
              ldd 1,x
              std ,x++
              dec scenery_repeats
              bne scenery_left_even
              ldb 1,x
              stb ,x+
              puls a
              sta ,x+
              leau -1,u
              cmpu #0
              bne scenery_left_line
              bra scenery_return
scenery_right:
              ldu #40
scenery_right_line:
              lda 31,x
              pshs a
              leax 32,x
              ldb #15
              stb scenery_repeats
scenery_right_even:
              ldd -3,x
              std ,--x
              dec scenery_repeats
              bne scenery_right_even
              lda -2,x
              sta ,-x
              puls a
              sta ,-x
              leax 32,x
              leau -1,u
              cmpu #0
              bne scenery_right_line
              bra scenery_return
scenery_scroll:
              stb scenery_offset
              ldu #40
scenery_scroll_line:
              pshs x
              ldy #scenery_line
              ldb scenery_offset
scenery_scroll_copy:
              lda ,x+
              sta ,y+
              decb
              bne scenery_scroll_copy
              puls y
              ldb #32
              subb scenery_offset
scenery_scroll_move:
              lda ,x+
              sta ,y+
              decb
              bne scenery_scroll_move
              pshs x
              ldx #scenery_line
              ldb scenery_offset
scenery_scroll_pixel:
              lda ,x+
              sta ,y+
              decb
              bne scenery_scroll_pixel
              puls x
              leau -1,u
              cmpu #0
              bne scenery_scroll_line
scenery_end:
              rts
; The alternate page was two steps without updating. Turn the whole line
; with words, no buffer or byte ties. S remains the IRQ stack.
scenery_left_double:
              ldy #40
scenery_left_double_line:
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
              bne scenery_left_double_line
              jmp scenery_return
scenery_right_double:
              ldy #40
scenery_right_double_line:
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
              bne scenery_right_double_line
              jmp scenery_return
scenery_without_clouds:
              puls b,x,y,u
              jsr crushers_kind
              lbne scenery_end
              stx enemies_base
              lda #16
              bitb #1
              beq crushers_base
              lda #88
crushers_base:
              sta crushers_ceiling
              sta crushers_lines
              lda #$BF
crushers_sky:
              ldb #32
crushers_sky_line:
              sta ,x+
              decb
              bne crushers_sky_line
              dec crushers_lines
              bne crushers_sky
              clr crushers_column
              lda crushers_phase
crushers_module:
              cmpa #22
              bcs crushers_phase_ready
              suba #22
              bra crushers_module
crushers_phase_ready:
              cmpa #12
              bcs crushers_height_ready
              nega
              adda #22
crushers_height_ready:
              sta crushers_height
crushers_band:
              ldb crushers_column
              lsrb
              bcs crushers_first
              lda #11
              suba crushers_height
              bra crushers_extrusion
crushers_first:
              lda crushers_height
crushers_extrusion:
              lsla
              lsla
              lsla
              sta crushers_lines
              lda crushers_ceiling
              ldb #32
              mul
              ldx enemies_base
              leax d,x
              ldb crushers_column
              lslb
              lslb
              addb #6
              abx
              ldy #88
crushers_band_line:
              lda #$80
              tst crushers_lines
              beq crushers_paint
              dec crushers_lines
              lda #$BF
crushers_paint:
              sta ,x
              sta 1,x
              sta 2,x
              sta 3,x
              leax 32,x
              leay -1,y
              bne crushers_band_line
              inc crushers_column
              lda crushers_column
              cmpa #5
              bne crushers_band
              rts

; Preserve the terrain caller's coordinates and registers; return C=solid.
crushers_collision:
              pshs a,b,x,y,u
              ldx crushers_kid
              lbeq crushers_free
              cmpb ,x               ; prospective edge checks before the move
              lbne crushers_free
              jsr crushers_kind
              lbne crushers_free
              lda #2
              bitb #1
              beq crushers_col_base
              lda #11
crushers_col_base:
              sta crushers_ceiling
              lda 4,u
              anda #32
              beq crushers_col_gray
              lda #$80
              bra crushers_col_color
crushers_col_gray:
              lda #8
crushers_col_color:
              sta crushers_code
              lda crushers_phase
              cmpa #12
              bcs crushers_col_phase
              nega
              adda #22
crushers_col_phase:
              sta crushers_height
              ldd ,x
              deca
              sta crushers_x
              decb
              lsrb
              lsrb
              lsrb
              subb #3
              stb crushers_y
              lda 3,x
              tst 9,x
              beq crushers_col_direction
              lda #3
crushers_col_direction:
              tst 2,x
              beq crushers_col_pose
              adda #4
crushers_col_pose:
              ldb #12
              mul
              ldy #enemies_kid_glyphs
              leay d,y
              lda #4
              sta crushers_lines
crushers_col_line:
              clr crushers_column
crushers_col_cell:
              lda ,y+
              beq crushers_col_next
              cmpa crushers_code
              beq crushers_col_next ; original same-glyph collection rule
              ldb crushers_x
              addb crushers_column
              andb #31
              lda crushers_ceiling
              subb #6
              cmpb #20
              bcc crushers_col_test
              lsrb
              lsrb
              bitb #1
              bne crushers_col_odd
              adda #11
              suba crushers_height
              bra crushers_col_test
crushers_col_odd:
              adda crushers_height
crushers_col_test:
              cmpa crushers_y
              bhi crushers_reached
crushers_col_next:
              inc crushers_column
              lda crushers_column
              cmpa #3
              bne crushers_col_cell
              inc crushers_y
              dec crushers_lines
              bne crushers_col_line
crushers_free:
              puls a,b,x,y,u
              andcc #$FE
              rts
crushers_reached:
              puls a,b,x,y,u
              orcc #1
              rts
crushers_kind:
              ldb 4,u
              andb #$DF
              cmpb #4
              beq crushers_kind_end
              cmpb #5
crushers_kind_end:
              rts
scenery_phase:
              fcb 0
crushers_phase:
              fcb 0
scenery_phase_a:
              fcb 0,0
scenery_repeats:
              fcb 0
scenery_offset:
              fcb 0
crushers_ceiling:
              fcb 0
crushers_lines:
              fcb 0
crushers_column:
              fcb 0
crushers_height:
              fcb 0
scenery_line:
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

crushers_kid:
              fdb 0
crushers_x:
              fcb 0
crushers_y:
              fcb 0
crushers_code:
              fcb 0

; Recompose all water below fish/spiders, then replace floor and walls.
; U is the room record. A/Z reports when a full redraw is needed.
scenery_lake_integer:
              lda 7,u
              anda #8
              bne scenery_lake_end
              lda 4,u
              bita #$C0
              beq scenery_lake_spiders
              clra
              rts
scenery_lake_spiders:
              anda #$18
scenery_lake_end:
              rts
; --- kid_ppm.asm ---
; Adaptive order-1 PPM, escape to uniform order -1, rANS state >= 256.
; Counts rescale at 128. The byte stream is never expanded into RAM.
ppm_start:
              ldd ,x++
              std ppm_remaining
              ldd ,x++
              std ppm_state
              stx <kid_demo_cursor
              lda #7
              sta ppm_context
              ldx #ppm_counts
              ldb #56
ppm_zero:
              clr ,x+
              decb
              bne ppm_zero
              rts

ppm_next:
              lda ppm_context
              ldb #7
              mul
              ldx #ppm_counts
              leax d,x
              stx ppm_line
              ldb #7
              clra
ppm_total:
              adda ,x+
              decb
              bne ppm_total
              inca
              sta ppm_divisor+1
              ldx ppm_line
              ldy #ppm_limits
              clr ppm_sum
              ldb #7
              pshs b
ppm_template:
              lda ,x+
              adda ppm_sum
              sta ppm_sum
              ldb #255
              mul
              ; Cumulative < divider <= 128, hence A < divider and the
              ; quotient fits in B. Eight restoring steps replace up to
              ; 254 restored subtractions, with exactly the same CDF.
              pshs x
              ldx #8
ppm_divide:
              lslb
              rola
              cmpa ppm_divisor+1
              bcs ppm_divide_bit_ready
              suba ppm_divisor+1
              incb
ppm_divide_bit_ready:
              leax -1,x
              bne ppm_divide
              tfr b,a
              puls x
              sta ,y+
              dec ,s
              bne ppm_template
              leas 1,s
              ldx #ppm_limits
              clr ppm_lower
              clrb
              lda ppm_state+1
ppm_choose:
              cmpa ,x
              bcs ppm_found
              pshs a
              lda ,x+
              sta ppm_lower
              puls a
              incb
              cmpb #7
              bne ppm_choose
              clra                  ; escape upper bound = 256
              bra ppm_frequency
ppm_found:
              lda ,x
ppm_frequency:
              suba ppm_lower
              stb ppm_symbol
              sta ppm_frequency_value
              beq ppm_event_ready  ; initial escape has frequency 256
              lda ppm_state+1
              suba ppm_lower
              sta ppm_remainder
              bsr ppm_event
ppm_event_ready:
              lda ppm_symbol
              cmpa #7
              bne ppm_update
              lda ppm_state+1
              tfr a,b
              andb #31
              stb ppm_remainder
              lsra
              lsra
              lsra
              lsra
              lsra
              sta ppm_symbol
              lda #32
              sta ppm_frequency_value
              bsr ppm_event
ppm_update:
              ldx ppm_line
              ldb ppm_symbol
              inc b,x
              stb ppm_context
              lda ppm_divisor+1
              cmpa #128
              bcs ppm_control
              ldb #7
ppm_reduce:
              lda ,x
              inca
              lsra
              sta ,x+
              decb
              bne ppm_reduce
ppm_control:
              ldb ppm_symbol
              ldx #kid_controls_replay
              lda b,x
              rts

ppm_event:
              lda ppm_state
              ldb ppm_frequency_value
              mul
              addb ppm_remainder
              adca #0
              tsta
              bne ppm_normalized
              tfr b,a
              ldx <kid_demo_cursor
              ldb ,x+
              stx <kid_demo_cursor
ppm_normalized:
              std ppm_state
              rts
ppm_state:
              fdb 256
ppm_remaining:
              fdb 0
ppm_divisor:
              fdb 1
ppm_line:
              fdb 0
ppm_context:
              fcb 7
ppm_sum:
              fcb 0
ppm_quotient:
              fcb 0
ppm_lower:
              fcb 0
ppm_symbol:
              fcb 0
ppm_frequency_value:
              fcb 0
ppm_remainder:
              fcb 0
ppm_limits:
              fcb 0,0,0,0,0,0,0
ppm_counts:
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
              fcb 0,0,0,0,0,0,0,0,0,0,0,0,0,0
; --- kid_nado.asm ---
kid_swim_head_bytes equ 10*4
kid_swim_body_bytes equ 11*4
kid_swim_axis_bytes equ 44*3

; X = Kid's rectangle, A = phase, B = direction * 2 + half column.
; Head shared between the three poses, with two hair lines.
kid_draw_swim:
              pshs b
              lsra
              anda #3
              cmpa #3
              bne kid_swim_frame
              lda #1
kid_swim_frame:
              ldb #kid_swim_body_bytes
              mul
              ldu #kid_swim_bodies
              leau d,u
              puls a
              pshs a
              ldb #kid_swim_axis_bytes
              mul
              leau d,u
              pshs u
              lda 2,s
              ldb #kid_swim_head_bytes
              mul
              ldu #kid_swim_heads
              leau d,u
              leax 192,x
              ldy #10
              bsr kid_swim_lines
              puls u
              leas 1,s
              ldy #11
              bsr kid_swim_lines
              leau -4,u
              ldy #3
kid_swim_boot:
              bsr kid_swim_line
              leau -4,u
              leay -1,y
              bne kid_swim_boot
              rts
kid_swim_lines:
              bsr kid_swim_line
              leay -1,y
              bne kid_swim_lines
              rts
kid_swim_line:
              ldb #4
kid_swim_cell:
              lda ,u+
              beq kid_swim_transparent
              sta ,x
kid_swim_transparent:
              leax 1,x
              decb
              bne kid_swim_cell
              leax 28,x
              rts
; The visual phase advances a character of the ZX81 by logical step.
; A = phase, U = record, X = source mask. Returns the mask in X.
; The opening area is free during the game. Drawing and collision
; use the same address, updated before drawing each page.
floor_rotated    equ $0358
kid_rotate_floor:
               ldb 5,u
               bmi kid_rotate_left
               bitb #$40
               beq kid_rotate_end
               nega
kid_rotate_left:
               anda #31
               beq kid_rotate_end
               pshs a
               ldd ,x
               std <floor_rotated
               ldd 2,x
               std <floor_rotated+2
               ldx #floor_rotated
               ldb ,s+
kid_rotate_column:
               lda ,x
               lsla
               rol 3,x
               rol 2,x
               rol 1,x
               rol ,x
               decb
               bne kid_rotate_column
kid_rotate_end:
               rts
; A = phase displayed, B = vertical displacement (zero at start jump).
; C indicates current support to jump or after upgrading the floor to gravity.
kid_next_phase_flashing:
               tstb
               beq kid_flashing_floor_compare
               inca
               cmpa #9
               bcs kid_flashing_floor_compare
               clra
kid_flashing_floor_compare:
               cmpa #6
               rts
; --- port_dados.inc ---
voice_table:
    fdb phase_a_instructions+1,step_a_instructions+1,voice_data_0
    fdb phase_b_instructions+1,step_b_instructions+1,voice_data_1
    fdb phase_c_instructions+1,step_c_instructions+1,voice_data_2
    fdb phase_percussion,perc_mask,voice_data_3
table_heights:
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
table_commands_musical:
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
voice_data_0:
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
voice_data_1:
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
voice_data_2:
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
voice_data_3:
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
sound_pcm_tables:
 fdb sound_pcm_silence+128,sound_pcm_closed+128,sound_pcm_open+128
sound_pcm_silence:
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
sound_pcm_closed:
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
sound_pcm_open:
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
sound_wave_square:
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
sound_wave_triangular:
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
effect_table:
    fdb effect_1,effect_1_end
    fdb effect_2,effect_2_end
    fdb effect_3,effect_3_end
    fdb effect_4,effect_4_end
    fdb effect_5,effect_5_end
    fdb effect_6,effect_6_end
    fdb effect_7,effect_7_end
    fdb effect_8,effect_8_end
    fdb effect_9,effect_9_end
    fdb effect_10,effect_10_end
    fdb effect_11,effect_11_end
    fdb effect_12,effect_12_end
effect_1:
    fcb $54,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$00,$00,$10,$01,$00,$00,$00
effect_1_end:
effect_2:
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
effect_2_end:
effect_3:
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
effect_3_end:
effect_4:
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
effect_4_end:
effect_5:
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
effect_5_end:
effect_6:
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
effect_6_end:
effect_7:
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
effect_7_end:
effect_8:
    fcb $FB,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    fcb $00,$00,$00,$00,$00,$F4,$00,$00,$0B,$80,$0F,$40,$00,$00,$00,$00
    fcb $00,$00,$00
effect_8_end:
effect_9:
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
effect_9_end:
effect_10:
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
effect_10_end:
effect_11:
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
effect_11_end:
effect_12:
    fcb $77,$77,$77,$77,$77,$77,$77,$54,$74,$52,$55,$24,$72,$72,$00,$00
    fcb $00,$00,$00,$00,$00,$24,$52,$42,$42,$44,$44,$55
effect_12_end:
effects_of_demo:
    fcb $00,$00
kid_menu_data_1:
    fcb $02,$60,$2F,$FF,$54,$52,$45,$41,$53,$55,$00,$52,$45,$60,$51,$55
    fcb $45,$53,$54,$05,$37,$E9,$20,$27,$FF,$0C,$05,$06,$14,$2F,$00,$12
    fcb $09,$07,$08,$14,$3A,$20,$0D,$10,$0F,$16,$05,$20,$5F,$FF,$04,$0F
    fcb $17,$00,$0E,$3A,$20,$12,$05,$0C,$05,$01,$40,$13,$05,$20,$16,$09
    fcb $0E,$2F,$DF,$80,$03,$FF,$FF,$07,$FF,$13,$09,$0C,$16,$05,$12,$60
    fcb $20,$03,$0F,$09,$0E,$67,$A7,$1F,$E0,$31,$00,$30,$30,$30,$20,$10
    fcb $14,$13,$20,$F5,$77,$FF,$00,$1F,$DF,$CF,$17,$FA,$FF,$F3,$FF,$F3
    fcb $FF,$F3,$FF,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF
    fcb $F3,$FF,$F3,$07,$D7,$F3,$FF,$FF,$0F,$FF,$0D,$0F,$0E,$05,$19,$B0
    fcb $20,$02,$01,$07,$76,$20,$1F,$E0,$32,$FE,$00,$FF,$FF,$6C,$FF,$F3
    fcb $FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$3F,$FF,$F3,$FF
    fcb $F3,$FF,$F3,$FE,$00,$FF,$FF,$07,$FF,$0A,$05,$00,$17,$05,$0C,$20
    fcb $03,$08,$05,$13,$1A,$14,$96,$00,$33,$B6,$00,$0F,$FF,$13,$10,$01
    fcb $00,$03,$05,$2F,$02,$15,$14,$14,$0F,$00,$0E,$2F,$13,$08,$09,$06
    fcb $14,$3A,$20,$20,$0A,$15,$0D,$10,$0F,$E4,$60,$60,$00,$44,$7A,$60
    fcb $44,$45,$4D,$4F,$60,$01,$9F,$FF
kid_menu_data_2:
    fcb $06,$80,$FF,$FF,$07,$FF,$07,$0F,$0C,$04,$20,$60,$03,$0F,$09,$0E
    fcb $20,$6F,$FF,$1F,$E0,$34,$80,$30,$30,$30,$20,$10,$14,$13,$77,$E1
    fcb $F4,$20,$00,$1F,$DF,$CF,$17,$FA,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$FF
    fcb $F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$07
    fcb $D7,$F3,$FF,$FF,$0F,$FF,$04,$09,$01,$0D,$0F,$00,$0E,$04,$20,$0D
    fcb $05,$04,$01,$0C,$D0,$0C,$09,$0F,$0E,$66,$00,$35,$FE,$00,$FF,$6C
    fcb $FF,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF
    fcb $F3,$1F,$FF,$F3,$FF,$F3,$FE,$00,$FF,$FF,$07,$FF,$16,$01,$0C,$00
    fcb $15,$01,$02,$0C,$05,$20,$02,$01,$40,$0E,$0B,$0E,$0F,$14,$05,$66
    fcb $00,$36,$FF,$FE,$00,$FF,$6C,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FF
    fcb $F3,$FF,$F3,$3F,$FF,$F3,$FF,$F3,$FF,$F3,$FF,$F3,$FE,$00,$17,$FF
    fcb $10,$12,$00,$05,$03,$09,$0F,$15,$13,$20,$03,$B0,$08,$05,$13,$14
    fcb $4E,$40,$1F,$E0,$37,$B6,$20,$01,$1F,$E0,$09,$20,$01,$14,$20,$05
    fcb $0E,$00,$04,$3A,$20,$09,$0E,$13,$14,$12,$C0,$15,$03,$14,$09,$0F
    fcb $0E,$17,$D2,$ED,$A6
kid_menu_data_credits:
    fcb $60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$43,$52,$45,$44
    fcb $49,$54,$53,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$0F,$12,$09,$07,$09,$0E,$01,$0C,$20,$01,$15,$14,$08
    fcb $0F,$12,$20,$01,$0E,$04,$20,$04,$05,$13,$09,$07,$0E,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$14,$01,$04,$05,$15,$20,$03,$15,$12,$09,$0E
    fcb $07,$01,$20,$04,$01,$20,$13,$09,$0C,$16,$01,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$14,$01,$0E,$04,$19,$20,$03,$0F,$0C,$0F,$12,$20,$03
    fcb $0F,$0D,$10,$15,$14,$05,$12,$20,$10,$0F,$12,$14,$20,$20,$20,$20
    fcb $20,$20,$20,$0D,$15,$12,$09,$0C,$0F,$20,$13,$01,$12,$01,$09,$16
    fcb $01,$20,$04,$05,$20,$11,$15,$05,$09,$12,$0F,$1A,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$0D,$15,$13
    fcb $09,$03,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$10,$05,$04,$12,$0F,$20,$10
    fcb $09,$0D,$05,$0E,$14,$01,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$03,$0F,$16,$05,$12
    fcb $20,$01,$12,$14,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$02,$09,$14,$0E
    fcb $01,$0D,$09,$03,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$03,$0F,$16,$05,$12,$20,$17,$0F
    fcb $02,$02,$0C,$05,$0D,$0F,$04,$05,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$13,$09,$0D,$0F,$0E,$20,$0A
    fcb $0F,$0E,$01,$13,$13,$05,$0E,$20,$20,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$26,$20,$0A,$0F,$08,$0E,$20,$03,$08
    fcb $12,$09,$13,$14,$0F,$10,$08,$05,$12,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$04,$3A,$20,$04,$05,$0D,$0F,$20,$20,$20,$20,$20,$20,$20
    fcb $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
kid_menu_treasures_1:
    fcb 1,3
    fdb 1153,2689,4225
kid_menu_treasures_2:
    fcb 4,4
    fdb 1,1537,3073,4609
kid_demo_data:
    fcb $02,$B9,$2C,$92,$54,$A6,$1F,$07,$78,$0D,$2D,$4E,$7A,$83,$77,$1D
    fcb $A7,$08,$48,$AC,$0E,$C7,$02,$12,$97,$65,$44,$07,$47,$D9,$3B,$B2
    fcb $AB,$3C,$AF,$D3,$44,$CE,$E5,$3C,$C2,$A8,$46,$76,$8A,$51,$CB,$EC
    fcb $D6,$D7,$79,$9C,$60
kid_demo_data_end:
kid_replay_data:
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
kid_replay_data_end:
kid_vine_zx_tips:
    fcb $05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F,$10,$11,$12,$13,$14
    fcb $15,$16,$17,$18,$19,$1A,$1B,$1A,$19,$18,$17,$16,$15,$14,$13,$12
    fcb $11,$10,$0F,$0E,$0D,$0C,$0B,$0A,$09,$08,$07,$06
kid_vine_zx_curve:
    fcb $00,$00,$01,$01,$02,$02,$03,$04,$05,$06,$08,$09,$0B,$0C,$0E,$10
    fcb $12,$14,$16,$19,$1B,$1E,$21,$24,$27,$2A,$2D,$31,$34,$38,$3C,$40
    fcb $44,$48,$4C,$51,$55,$5A,$5F,$64,$69,$6E,$73,$79,$7E,$84,$8A,$8F
    fcb $95,$9C,$A2,$A8,$AF,$B6,$BC,$C3,$CA,$D1,$D9,$E0,$E8,$EF,$F7,$FF
enemies_first:
    fcb $00,$04,$08,$0C,$10,$14,$18,$1E,$22,$24,$28,$2A,$2E,$2F,$33
enemy_frames:
    fdb enemy_pose_0,enemy_glyphs_0
    fcb $01,$01,$01,$00
    fdb enemy_pose_1,enemy_glyphs_1
    fcb $02,$02,$02,$00
    fdb enemy_pose_2,enemy_glyphs_2
    fcb $03,$03,$03,$00
    fdb enemy_pose_3,enemy_glyphs_3
    fcb $00,$00,$00,$00
    fdb enemy_pose_4,enemy_glyphs_4
    fcb $05,$05,$05,$00
    fdb enemy_pose_5,enemy_glyphs_5
    fcb $06,$06,$06,$00
    fdb enemy_pose_6,enemy_glyphs_6
    fcb $07,$07,$07,$00
    fdb enemy_pose_7,enemy_glyphs_7
    fcb $04,$04,$04,$00
    fdb enemy_pose_8,enemy_glyphs_8
    fcb $09,$09,$09,$00
    fdb enemy_pose_9,enemy_glyphs_9
    fcb $0A,$0A,$0A,$00
    fdb enemy_pose_10,enemy_glyphs_10
    fcb $0B,$0B,$0B,$00
    fdb enemy_pose_11,enemy_glyphs_11
    fcb $08,$08,$08,$00
    fdb enemy_pose_12,enemy_glyphs_12
    fcb $0D,$0D,$0F,$01
    fdb enemy_pose_13,enemy_glyphs_13
    fcb $0C,$0C,$0E,$01
    fdb enemy_pose_14,enemy_glyphs_14
    fcb $0D,$0F,$0F,$01
    fdb enemy_pose_15,enemy_glyphs_15
    fcb $0C,$0E,$0E,$01
    fdb enemy_pose_16,enemy_glyphs_16
    fcb $11,$11,$13,$02
    fdb enemy_pose_17,enemy_glyphs_17
    fcb $10,$10,$12,$02
    fdb enemy_pose_18,enemy_glyphs_18
    fcb $11,$13,$13,$02
    fdb enemy_pose_19,enemy_glyphs_19
    fcb $10,$12,$12,$02
    fdb enemy_pose_20,enemy_glyphs_20
    fcb $15,$15,$15,$00
    fdb enemy_pose_21,enemy_glyphs_21
    fcb $16,$16,$16,$00
    fdb enemy_pose_22,enemy_glyphs_22
    fcb $17,$17,$17,$00
    fdb enemy_pose_23,enemy_glyphs_23
    fcb $14,$14,$14,$00
    fdb enemy_pose_24,enemy_glyphs_24
    fcb $19,$19,$1C,$03
    fdb enemy_pose_25,enemy_glyphs_25
    fcb $1A,$1A,$1D,$03
    fdb enemy_pose_26,enemy_glyphs_26
    fcb $18,$18,$1B,$03
    fdb enemy_pose_27,enemy_glyphs_27
    fcb $19,$1C,$1C,$03
    fdb enemy_pose_28,enemy_glyphs_28
    fcb $1A,$1D,$1D,$03
    fdb enemy_pose_29,enemy_glyphs_29
    fcb $18,$1B,$1B,$03
    fdb enemy_pose_30,enemy_glyphs_30
    fcb $1F,$1F,$21,$04
    fdb enemy_pose_31,enemy_glyphs_31
    fcb $1E,$1E,$20,$84
    fdb enemy_pose_32,enemy_glyphs_32
    fcb $1F,$21,$21,$04
    fdb enemy_pose_33,enemy_glyphs_33
    fcb $1E,$20,$20,$84
    fdb enemy_pose_34,enemy_glyphs_34
    fcb $23,$23,$23,$05
    fdb enemy_pose_35,enemy_glyphs_35
    fcb $22,$22,$22,$05
    fdb enemy_pose_36,enemy_glyphs_36
    fcb $25,$25,$27,$06
    fdb enemy_pose_37,enemy_glyphs_37
    fcb $24,$24,$26,$06
    fdb enemy_pose_38,enemy_glyphs_38
    fcb $25,$27,$27,$06
    fdb enemy_pose_39,enemy_glyphs_39
    fcb $24,$26,$26,$06
    fdb enemy_pose_40,enemy_glyphs_40
    fcb $29,$29,$29,$00
    fdb enemy_pose_41,enemy_glyphs_41
    fcb $28,$28,$28,$00
    fdb enemy_pose_42,enemy_glyphs_42
    fcb $2B,$2B,$2B,$00
    fdb enemy_pose_43,enemy_glyphs_43
    fcb $2C,$2C,$2C,$00
    fdb enemy_pose_44,enemy_glyphs_44
    fcb $2D,$2D,$2D,$00
    fdb enemy_pose_45,enemy_glyphs_45
    fcb $2A,$2A,$2A,$00
    fdb enemy_pose_46,enemy_glyphs_46
    fcb $2E,$2E,$2E,$00
    fdb enemy_pose_47,enemy_glyphs_47
    fcb $30,$30,$30,$00
    fdb enemy_pose_48,enemy_glyphs_48
    fcb $31,$31,$31,$00
    fdb enemy_pose_49,enemy_glyphs_49
    fcb $32,$32,$32,$00
    fdb enemy_pose_50,enemy_glyphs_50
    fcb $2F,$2F,$2F,$00
    fdb enemy_pose_51,enemy_glyphs_51
    fcb $34,$34,$34,$00
    fdb enemy_pose_52,enemy_glyphs_52
    fcb $33,$33,$33,$00
enemy_pose_0:
    fcb $08,$00,$01,$11,$03,$07,$01,$12,$03,$13,$04,$14,$04,$15,$03,$16
    fcb $04,$07,$01,$11,$00
enemy_glyphs_0:
    fcb $00,$00,$00,$00,$81,$07,$82,$00,$07,$81,$80,$00,$84,$80,$07,$00
enemy_pose_1:
    fcb $08,$00,$01,$11,$04,$07,$03,$16,$04,$15,$04,$14,$03,$13,$01,$12
    fcb $03,$07,$01,$11,$00
enemy_glyphs_1:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$82,$84,$80,$00,$84,$82,$07,$00
enemy_pose_2:
    fcb $08,$00,$01,$11,$04,$07,$03,$16,$04,$17,$04,$13,$03,$14,$01,$18
    fcb $03,$07,$01,$11,$00
enemy_glyphs_2:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$80,$07,$81,$00,$84,$81,$07,$00
enemy_pose_3:
    fcb $08,$00,$01,$11,$03,$07,$01,$18,$03,$14,$04,$13,$04,$17,$03,$16
    fcb $04,$07,$01,$11,$00
enemy_glyphs_3:
    fcb $00,$00,$00,$00,$81,$84,$82,$00,$80,$82,$84,$00,$84,$80,$07,$00
enemy_pose_4:
    fcb $01,$19,$04,$01,$03,$02,$01,$1A,$03,$06,$04,$05,$04,$1B,$03,$09
    fcb $04,$02,$04,$01,$01,$19,$00
enemy_glyphs_4:
    fcb $87,$80,$80,$04,$80,$07,$81,$80,$80,$81,$80,$80,$02,$80,$80,$01
enemy_pose_5:
    fcb $01,$19,$04,$01,$04,$02,$03,$09,$04,$1B,$04,$05,$03,$06,$01,$1A
    fcb $03,$02,$04,$01,$01,$19,$00
enemy_glyphs_5:
    fcb $87,$80,$80,$04,$80,$84,$80,$80,$80,$82,$84,$80,$02,$80,$80,$01
enemy_pose_6:
    fcb $01,$19,$04,$01,$04,$02,$03,$09,$04,$1C,$04,$06,$03,$05,$01,$1D
    fcb $03,$02,$04,$01,$01,$19,$00
enemy_glyphs_6:
    fcb $87,$80,$80,$04,$80,$80,$07,$80,$80,$07,$81,$80,$02,$80,$80,$01
enemy_pose_7:
    fcb $01,$19,$04,$01,$03,$02,$01,$1D,$03,$05,$04,$06,$04,$1C,$03,$09
    fcb $04,$02,$04,$01,$01,$19,$00
enemy_glyphs_7:
    fcb $87,$80,$80,$04,$80,$82,$84,$80,$80,$80,$82,$80,$02,$80,$80,$01
enemy_pose_8:
    fcb $01,$1E,$01,$1F,$01,$20,$01,$1E,$04,$00,$01,$21,$01,$22,$01,$23
    fcb $01,$21,$01,$1E,$01,$1F,$01,$20,$01,$1E,$01,$24,$01,$25,$01,$26
    fcb $01,$24,$01,$27,$01,$28,$01,$29,$01,$27,$04,$03,$01,$2A,$02,$2B
    fcb $01,$2A,$00
enemy_glyphs_8:
    fcb $00,$01,$00,$00,$01,$06,$02,$00,$86,$00,$06,$00,$09,$08,$09,$00
enemy_pose_9:
    fcb $01,$2C,$01,$2D,$01,$2E,$01,$2C,$01,$1F,$01,$20,$01,$1E,$01,$1F
    fcb $01,$2F,$01,$30,$01,$31,$01,$2F,$01,$32,$01,$33,$01,$34,$01,$32
    fcb $01,$35,$01,$36,$01,$37,$01,$35,$01,$38,$01,$39,$01,$3A,$01,$38
    fcb $01,$2E,$03,$03,$01,$2A,$02,$2B,$01,$2A,$00
enemy_glyphs_9:
    fcb $00,$06,$00,$00,$87,$00,$01,$00,$04,$01,$06,$00,$09,$08,$09,$00
enemy_pose_10:
    fcb $01,$2C,$01,$2D,$01,$2E,$01,$2C,$04,$00,$01,$20,$01,$1E,$01,$1F
    fcb $01,$20,$01,$22,$01,$23,$01,$21,$01,$22,$04,$00,$01,$27,$01,$28
    fcb $01,$29,$01,$27,$04,$03,$01,$2A,$02,$2B,$01,$2A,$00
enemy_glyphs_10:
    fcb $00,$02,$00,$00,$04,$86,$87,$00,$87,$00,$04,$00,$09,$08,$09,$00
enemy_pose_11:
    fcb $01,$1E,$01,$1F,$01,$20,$01,$1E,$01,$2D,$01,$2E,$01,$2C,$01,$2D
    fcb $01,$3B,$01,$3C,$01,$3D,$01,$3B,$01,$39,$01,$3A,$01,$38,$01,$39
    fcb $01,$1F,$01,$20,$01,$1E,$01,$1F,$01,$27,$01,$28,$01,$29,$01,$27
    fcb $04,$03,$01,$2A,$02,$2B,$01,$2A,$00
enemy_glyphs_11:
    fcb $00,$86,$00,$00,$06,$00,$06,$00,$87,$01,$04,$00,$09,$08,$09,$00
enemy_pose_12:
    fcb $01,$3E,$02,$3F,$02,$3E,$02,$40,$01,$41,$01,$42,$02,$43,$05,$0C
    fcb $01,$0F,$02,$10,$01,$40,$04,$44,$01,$40,$02,$10,$01,$41,$04,$00
    fcb $00
enemy_glyphs_12:
    fcb $8B,$04,$00,$00,$00,$84,$00,$00,$07,$03,$00,$00,$03,$03,$00,$00
enemy_pose_13:
    fcb $08,$00,$01,$3E,$02,$3F,$01,$3E,$01,$40,$02,$10,$01,$0F,$04,$0C
    fcb $01,$0F,$02,$10,$01,$40,$04,$44,$01,$40,$02,$10,$01,$41,$00
enemy_glyphs_13:
    fcb $00,$00,$00,$00,$8B,$83,$00,$00,$83,$81,$00,$00,$82,$83,$00,$00
enemy_pose_14:
    fcb $01,$43,$02,$42,$02,$43,$02,$0F,$01,$41,$01,$3F,$02,$3E,$05,$44
    fcb $01,$40,$02,$10,$01,$0F,$04,$0C,$01,$0F,$02,$10,$01,$41,$04,$00
    fcb $00
enemy_glyphs_14:
    fcb $87,$8B,$00,$00,$07,$00,$00,$00,$03,$84,$00,$00,$03,$03,$00,$00
enemy_pose_15:
    fcb $08,$00,$01,$43,$02,$42,$01,$43,$01,$0F,$02,$10,$01,$40,$04,$44
    fcb $01,$40,$02,$10,$01,$0F,$04,$0C,$01,$0F,$02,$10,$01,$41,$00
enemy_glyphs_15:
    fcb $00,$00,$00,$00,$83,$8B,$00,$00,$82,$83,$00,$00,$83,$81,$00,$00
enemy_pose_16:
    fcb $04,$00,$01,$45,$03,$46,$04,$47,$01,$48,$02,$49,$01,$4A,$03,$4B
    fcb $01,$4C,$01,$4D,$01,$4C,$02,$4D,$01,$4E,$02,$4F,$05,$50,$00
enemy_glyphs_16:
    fcb $00,$00,$83,$04,$83,$00,$01,$05,$85,$94,$80,$01,$03,$85,$85,$00
enemy_pose_17:
    fcb $01,$45,$02,$46,$01,$51,$01,$48,$02,$49,$01,$4A,$03,$4B,$01,$4C
    fcb $01,$4D,$01,$4C,$02,$4D,$01,$4E,$02,$4F,$05,$50,$08,$00,$00
enemy_glyphs_17:
    fcb $83,$00,$03,$05,$85,$94,$80,$01,$03,$85,$85,$00,$00,$00,$00,$00
enemy_pose_18:
    fcb $04,$00,$01,$42,$03,$0F,$04,$0D,$01,$3F,$02,$52,$01,$4A,$03,$4B
    fcb $01,$53,$01,$54,$01,$53,$02,$54,$01,$55,$02,$56,$05,$57,$00
enemy_glyphs_18:
    fcb $87,$83,$00,$00,$85,$02,$00,$83,$02,$80,$94,$05,$00,$05,$05,$03
enemy_pose_19:
    fcb $01,$42,$02,$0F,$01,$41,$01,$3F,$02,$52,$01,$4A,$03,$4B,$01,$53
    fcb $01,$54,$01,$53,$02,$54,$01,$55,$02,$56,$05,$57,$08,$00,$00
enemy_glyphs_19:
    fcb $85,$03,$00,$83,$02,$80,$94,$05,$00,$05,$05,$03,$00,$00,$00,$00
enemy_pose_20:
    fcb $08,$00,$01,$58,$03,$59,$01,$5A,$03,$5B,$03,$5C,$03,$5D,$02,$5C
    fcb $03,$5B,$01,$5A,$03,$59,$01,$58,$00
enemy_glyphs_20:
    fcb $00,$00,$00,$00,$07,$07,$82,$00,$00,$00,$95,$00,$82,$82,$07,$00
enemy_pose_21:
    fcb $08,$00,$01,$5E,$02,$5F,$02,$60,$01,$61,$02,$62,$05,$63,$02,$64
    fcb $06,$63,$02,$64,$01,$00,$00
enemy_glyphs_21:
    fcb $00,$00,$00,$00,$81,$95,$82,$00,$82,$00,$81,$00,$82,$00,$81,$00
enemy_pose_22:
    fcb $08,$00,$01,$65,$03,$66,$01,$67,$03,$68,$03,$69,$03,$6A,$02,$69
    fcb $03,$68,$01,$67,$03,$66,$01,$65,$00
enemy_glyphs_22:
    fcb $00,$00,$00,$00,$81,$84,$84,$00,$95,$00,$00,$00,$84,$81,$81,$00
enemy_pose_23:
    fcb $09,$00,$02,$64,$06,$63,$02,$64,$05,$63,$03,$62,$03,$6B,$01,$5F
    fcb $01,$5E,$00
enemy_glyphs_23:
    fcb $00,$00,$00,$00,$07,$00,$84,$00,$07,$00,$84,$00,$84,$95,$07,$00
enemy_pose_24:
    fcb $01,$6C,$01,$6D,$02,$6E,$03,$6F,$04,$0A,$01,$70,$01,$6C,$02,$71
    fcb $01,$43,$0D,$0C,$02,$43,$01,$00,$00
enemy_glyphs_24:
    fcb $00,$8B,$80,$00,$87,$81,$07,$00,$00,$85,$00,$00,$00,$81,$00,$00
enemy_pose_25:
    fcb $01,$6C,$01,$6D,$02,$6E,$03,$6F,$04,$0A,$01,$70,$01,$6C,$02,$71
    fcb $01,$43,$05,$0C,$03,$6C,$01,$57,$02,$6E,$02,$72,$02,$73,$01,$45
    fcb $00
enemy_glyphs_25:
    fcb $00,$8B,$80,$00,$87,$81,$07,$00,$00,$81,$04,$00,$87,$05,$84,$00
enemy_pose_26:
    fcb $01,$6C,$01,$6D,$02,$6E,$03,$6F,$04,$0A,$01,$70,$01,$6C,$02,$71
    fcb $01,$43,$04,$0C,$04,$74,$01,$0E,$02,$75,$01,$4D,$04,$45,$00
enemy_glyphs_26:
    fcb $00,$8B,$80,$00,$87,$81,$07,$00,$04,$85,$00,$00,$03,$03,$84,$00
enemy_pose_27:
    fcb $01,$0F,$01,$76,$02,$77,$03,$10,$04,$40,$01,$41,$01,$0F,$02,$71
    fcb $01,$43,$0D,$42,$02,$43,$01,$00,$00
enemy_glyphs_27:
    fcb $80,$8B,$00,$00,$84,$82,$04,$00,$00,$05,$00,$00,$00,$82,$00,$00
enemy_pose_28:
    fcb $01,$0F,$01,$76,$02,$77,$03,$10,$04,$40,$01,$41,$01,$0F,$02,$71
    fcb $01,$43,$05,$42,$03,$0F,$01,$0D,$02,$77,$02,$74,$02,$78,$01,$44
    fcb $00
enemy_glyphs_28:
    fcb $80,$8B,$00,$00,$84,$82,$04,$00,$87,$82,$00,$00,$07,$85,$04,$00
enemy_pose_29:
    fcb $01,$0F,$01,$76,$02,$77,$03,$10,$04,$40,$01,$41,$01,$0F,$02,$71
    fcb $01,$43,$04,$42,$04,$72,$01,$4D,$02,$75,$01,$0E,$04,$44,$00
enemy_glyphs_29:
    fcb $80,$8B,$00,$00,$84,$82,$04,$00,$00,$05,$87,$00,$07,$03,$03,$00
enemy_pose_30:
    fcb $04,$00,$01,$0F,$03,$0E,$01,$79,$02,$7A,$01,$7B,$03,$7C,$01,$7D
    fcb $04,$7E,$01,$7B,$02,$7A,$01,$79,$03,$0E,$01,$0F,$04,$00,$00
enemy_glyphs_30:
    fcb $83,$83,$04,$00,$01,$01,$84,$9B,$04,$04,$83,$80,$03,$03,$01,$00
enemy_pose_31:
    fcb $08,$00,$01,$48,$03,$7D,$01,$7F,$02,$80,$01,$81,$04,$82,$03,$83
    fcb $01,$84,$01,$4D,$02,$75,$01,$71,$04,$00,$00
enemy_glyphs_31:
    fcb $00,$00,$00,$00,$83,$83,$81,$9B,$86,$86,$86,$80,$03,$03,$03,$00
enemy_pose_32:
    fcb $04,$00,$01,$46,$03,$85,$01,$86,$02,$87,$01,$88,$03,$89,$01,$40
    fcb $04,$3E,$01,$88,$02,$87,$01,$86,$03,$85,$01,$46,$04,$00,$00
enemy_glyphs_32:
    fcb $00,$87,$83,$83,$9B,$07,$02,$02,$80,$83,$87,$87,$00,$02,$03,$03
enemy_pose_33:
    fcb $08,$00,$01,$3F,$03,$40,$01,$8A,$02,$8B,$01,$81,$04,$8C,$03,$8D
    fcb $01,$8E,$01,$54,$02,$8F,$01,$90,$04,$00,$00
enemy_glyphs_33:
    fcb $00,$00,$00,$00,$9B,$82,$83,$83,$80,$06,$06,$06,$00,$03,$03,$03
enemy_pose_34:
    fcb $01,$42,$04,$0F,$03,$0E,$01,$91,$03,$92,$03,$0E,$01,$0F,$09,$0D
    fcb $02,$93,$02,$3F,$02,$3E,$01,$00,$00
enemy_glyphs_34:
    fcb $81,$80,$04,$00,$82,$82,$05,$00,$85,$85,$00,$00,$81,$02,$01,$00
enemy_pose_35:
    fcb $01,$42,$04,$0F,$03,$0E,$01,$91,$03,$92,$03,$0E,$01,$0F,$09,$0D
    fcb $02,$77,$02,$0C,$02,$70,$01,$00,$00
enemy_glyphs_35:
    fcb $81,$80,$04,$00,$82,$82,$05,$00,$85,$85,$00,$00,$03,$85,$04,$00
enemy_pose_36:
    fcb $04,$00,$04,$94,$01,$95,$03,$96,$04,$97,$04,$46,$04,$98,$04,$97
    fcb $04,$99,$00
enemy_glyphs_36:
    fcb $00,$83,$00,$83,$81,$8B,$04,$05,$04,$04,$07,$05,$84,$80,$01,$82
enemy_pose_37:
    fcb $04,$00,$04,$43,$01,$99,$03,$9A,$04,$97,$04,$79,$04,$47,$04,$9B
    fcb $04,$0F,$00
enemy_glyphs_37:
    fcb $00,$83,$00,$00,$81,$8B,$04,$07,$01,$01,$07,$05,$84,$80,$01,$03
enemy_pose_38:
    fcb $04,$00,$04,$9C,$01,$9D,$03,$9E,$04,$9F,$04,$0F,$04,$A0,$04,$9F
    fcb $04,$A1,$00
enemy_glyphs_38:
    fcb $83,$00,$83,$00,$85,$87,$8B,$82,$85,$84,$87,$87,$81,$02,$80,$07
enemy_pose_39:
    fcb $04,$00,$04,$A2,$01,$A1,$03,$A3,$04,$9F,$04,$86,$04,$0D,$04,$A4
    fcb $04,$46,$00
enemy_glyphs_39:
    fcb $00,$00,$83,$00,$84,$87,$8B,$82,$85,$84,$02,$02,$03,$02,$80,$07
enemy_pose_40:
    fcb $08,$00,$01,$A5,$02,$A6,$01,$A7,$01,$A8,$03,$A9,$04,$AA,$04,$AB
    fcb $03,$AC,$01,$AD,$01,$AE,$02,$AF,$01,$B0,$00
enemy_glyphs_40:
    fcb $00,$00,$00,$00,$00,$03,$82,$00,$05,$06,$85,$00,$84,$83,$00,$00
enemy_pose_41:
    fcb $08,$00,$01,$B0,$02,$AF,$01,$AE,$01,$AD,$03,$AC,$04,$AB,$04,$AA
    fcb $03,$A9,$01,$A8,$01,$A7,$02,$A6,$01,$A5,$00
enemy_glyphs_41:
    fcb $00,$00,$00,$00,$81,$03,$00,$00,$05,$86,$85,$00,$00,$83,$07,$00
enemy_pose_42:
    fcb $0D,$00,$03,$03,$07,$B1,$01,$25,$05,$00,$02,$03,$01,$00,$00
enemy_glyphs_42:
    fcb $00,$00,$00,$00,$00,$83,$00,$00,$05,$08,$85,$00,$00,$83,$00,$00
enemy_pose_43:
    fcb $09,$00,$02,$03,$05,$00,$01,$B2,$06,$B3,$01,$B2,$05,$00,$02,$03
    fcb $01,$00,$00
enemy_glyphs_43:
    fcb $00,$00,$00,$00,$00,$03,$00,$00,$85,$08,$85,$00,$00,$83,$00,$00
enemy_pose_44:
    fcb $09,$00,$02,$03,$05,$00,$01,$25,$07,$B1,$03,$03,$05,$00,$00
enemy_glyphs_44:
    fcb $00,$00,$00,$00,$00,$03,$00,$00,$05,$08,$85,$00,$00,$03,$00,$00
enemy_pose_45:
    fcb $09,$00,$02,$03,$05,$00,$01,$B4,$06,$B5,$01,$B4,$05,$00,$02,$03
    fcb $01,$00,$00
enemy_glyphs_45:
    fcb $00,$00,$00,$00,$00,$03,$00,$00,$05,$08,$05,$00,$00,$83,$00,$00
enemy_pose_46:
    fcb $01,$08,$01,$04,$01,$08,$01,$04,$01,$08,$01,$04,$01,$08,$01,$04
    fcb $01,$08,$01,$04,$01,$0A,$01,$0B,$01,$0A,$01,$0B,$01,$0A,$01,$04
    fcb $01,$0A,$01,$0B,$01,$54,$01,$B6,$01,$54,$01,$B6,$01,$54,$01,$0B
    fcb $01,$54,$01,$B7,$01,$B8,$01,$B6,$01,$31,$01,$30,$01,$31,$01,$30
    fcb $00
enemy_glyphs_46:
    fcb $00,$00,$05,$00,$00,$85,$80,$00,$00,$80,$80,$05,$02,$03,$07,$03
enemy_pose_47:
    fcb $08,$00,$01,$B9,$04,$BA,$03,$BB,$04,$BC,$04,$BB,$03,$BD,$01,$BE
    fcb $03,$BA,$01,$B9,$00
enemy_glyphs_47:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$82,$82,$80,$00,$84,$83,$07,$00
enemy_pose_48:
    fcb $08,$00,$01,$B9,$04,$BA,$03,$BB,$04,$BF,$04,$C0,$03,$C1,$01,$C2
    fcb $03,$BA,$01,$B9,$00
enemy_glyphs_48:
    fcb $00,$00,$00,$00,$81,$80,$82,$00,$80,$81,$85,$00,$84,$81,$07,$00
enemy_pose_49:
    fcb $08,$00,$01,$B9,$03,$BA,$01,$BE,$03,$BD,$04,$BB,$04,$BF,$03,$BB
    fcb $04,$BA,$01,$B9,$00
enemy_glyphs_49:
    fcb $00,$00,$00,$00,$81,$03,$82,$00,$80,$84,$84,$00,$84,$80,$07,$00
enemy_pose_50:
    fcb $08,$00,$01,$B9,$03,$BA,$01,$C3,$03,$C4,$04,$C5,$04,$BC,$03,$BB
    fcb $04,$BA,$01,$B9,$00
enemy_glyphs_50:
    fcb $00,$00,$00,$00,$81,$07,$82,$00,$05,$07,$80,$00,$84,$80,$07,$00
enemy_pose_51:
    fcb $08,$00,$01,$45,$03,$C6,$01,$6C,$03,$71,$01,$C7,$03,$C8,$03,$C9
    fcb $01,$CA,$03,$71,$01,$0F,$03,$CB,$01,$44,$00
enemy_glyphs_51:
    fcb $00,$00,$00,$00,$87,$80,$06,$00,$80,$06,$80,$00,$06,$80,$01,$00
enemy_pose_52:
    fcb $08,$00,$01,$44,$03,$CB,$01,$0F,$03,$71,$01,$CA,$03,$C9,$03,$C8
    fcb $01,$C7,$03,$71,$01,$6C,$03,$C6,$01,$45,$00
enemy_glyphs_52:
    fcb $00,$00,$00,$00,$86,$80,$04,$00,$80,$86,$80,$00,$02,$80,$86,$00
enemy_scanlines:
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
enemy_scanlines_compiled:
    fdb enemy_line_compiled_0,enemy_line_compiled_1,enemy_line_compiled_2,enemy_line_compiled_3,enemy_line_compiled_4,enemy_line_compiled_5,enemy_line_compiled_6,enemy_line_compiled_7,enemy_line_compiled_8,enemy_line_compiled_9,enemy_line_compiled_10,enemy_line_compiled_11
enemy_scanlines_compiled_color:
    fdb enemy_line_compiled_color_0,enemy_line_compiled_color_1,enemy_line_compiled_color_2,enemy_line_compiled_color_3,enemy_line_compiled_color_4
enemy_scanlines_compiled_end:
enemy_line_compiled_0:
    rts
enemy_line_compiled_1:
    ldd #$BFBF
    std 1,x
    rts
enemy_line_compiled_2:
    ldd #$B5BF
    std ,x
    ldd #$BFBA
    std 2,x
    rts
enemy_line_compiled_3:
    lda #$9F
    sta 1,x
    rts
enemy_line_compiled_4:
    lda #$DA
    sta 2,x
    rts
enemy_line_compiled_5:
    ldd #$BFBA
    std ,x
    ldd #$BFBF
    std 2,x
    rts
enemy_line_compiled_6:
    ldd #$BFBF
    std ,x
    ldd #$B5BF
    std 2,x
    rts
enemy_line_compiled_7:
    ldd #$F5FF
    std ,x
    lda #$FA
    sta 2,x
    rts
enemy_line_compiled_8:
    lda #$8A
    sta 2,x
    rts
enemy_line_compiled_9:
    ldd #$BFBF
    std ,x
    std 2,x
    rts
enemy_line_compiled_10:
    ldd #$858F
    std 1,x
    rts
enemy_line_compiled_11:
    ldd #$D5DF
    std 1,x
    rts
enemy_line_compiled_color_0:
    lda <enemies_color
    ora #$05
    sta 1,x
    rts
enemy_line_compiled_color_1:
    lda <enemies_color
    ora #$05
    sta ,x
    sta 1,x
    rts
enemy_line_compiled_color_2:
    lda <enemies_color
    ora #$0F
    sta ,x
    sta 1,x
    lda <enemies_color
    ora #$0A
    sta 2,x
    rts
enemy_line_compiled_color_3:
    lda <enemies_color
    ora #$05
    sta ,x
    lda <enemies_color
    ora #$0F
    sta 1,x
    rts
enemy_line_compiled_color_4:
    lda <enemies_color
    ora #$0F
    sta ,x
    sta 1,x
    rts
enemies_crocodiles_colored:
    fdb enemy_crocodile_line_0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,enemy_crocodile_line_14,enemy_crocodile_line_15
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,enemy_crocodile_line_62,enemy_crocodile_line_63
    fdb enemy_crocodile_line_64,0,0,0,0,0,enemy_crocodile_line_70,0
    fdb enemy_crocodile_line_72,0,0,0,0,enemy_crocodile_line_77,0,0
    fdb 0,0,0,0,enemy_crocodile_line_84,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,0,0,0,0,0,0,0
    fdb 0,enemy_crocodile_line_113,0,0,0,enemy_crocodile_line_117,0,0
    fdb 0,enemy_crocodile_line_121,enemy_crocodile_line_122,enemy_crocodile_line_123,enemy_crocodile_line_124,enemy_crocodile_line_125,enemy_crocodile_line_126,enemy_crocodile_line_127
    fdb enemy_crocodile_line_128,enemy_crocodile_line_129,enemy_crocodile_line_130,enemy_crocodile_line_131,enemy_crocodile_line_132,enemy_crocodile_line_133,enemy_crocodile_line_134,enemy_crocodile_line_135
    fdb enemy_crocodile_line_136,enemy_crocodile_line_137,enemy_crocodile_line_138,enemy_crocodile_line_139,enemy_crocodile_line_140,enemy_crocodile_line_141,enemy_crocodile_line_142,enemy_crocodile_line_143
    fdb enemy_crocodile_line_144
enemy_crocodile_line_0:
    fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
enemy_crocodile_line_14:
    fcb $8F,$8F,$8A,$00,$DF,$DF,$DA,$00,$9F,$9F,$9A,$00
enemy_crocodile_line_15:
    fcb $85,$8F,$00,$00,$D5,$DF,$00,$00,$95,$9F,$00,$00
enemy_crocodile_line_62:
    fcb $8F,$00,$00,$00,$DF,$00,$00,$00,$9F,$00,$00,$00
enemy_crocodile_line_63:
    fcb $85,$00,$00,$00,$D5,$00,$00,$00,$95,$00,$00,$00
enemy_crocodile_line_64:
    fcb $8F,$8A,$00,$00,$DF,$DA,$00,$00,$9F,$9A,$00,$00
enemy_crocodile_line_70:
    fcb $00,$00,$8F,$8A,$00,$00,$DF,$DA,$00,$00,$9F,$9A
enemy_crocodile_line_72:
    fcb $00,$00,$00,$8A,$00,$00,$00,$DA,$00,$00,$00,$9A
enemy_crocodile_line_77:
    fcb $85,$8F,$8F,$00,$D5,$DF,$DF,$00,$95,$9F,$9F,$00
enemy_crocodile_line_84:
    fcb $00,$8F,$8F,$8A,$00,$DF,$DF,$DA,$00,$9F,$9F,$9A
enemy_crocodile_line_113:
    fcb $85,$8F,$8A,$00,$D5,$DF,$DA,$00,$95,$9F,$9A,$00
enemy_crocodile_line_117:
    fcb $8F,$8F,$8F,$00,$DF,$DF,$DF,$00,$9F,$9F,$9F,$00
enemy_crocodile_line_121:
    fcb $8A,$8A,$8F,$8A,$DA,$DA,$DF,$DA,$9A,$9A,$9F,$9A
enemy_crocodile_line_122:
    fcb $8A,$8A,$8F,$8F,$DA,$DA,$DF,$DF,$9A,$9A,$9F,$9F
enemy_crocodile_line_123:
    fcb $8A,$8A,$85,$8F,$DA,$DA,$D5,$DF,$9A,$9A,$95,$9F
enemy_crocodile_line_124:
    fcb $00,$00,$85,$85,$00,$00,$D5,$D5,$00,$00,$95,$95
enemy_crocodile_line_125:
    fcb $00,$00,$85,$8F,$00,$00,$D5,$DF,$00,$00,$95,$9F
enemy_crocodile_line_126:
    fcb $00,$00,$00,$8F,$00,$00,$00,$DF,$00,$00,$00,$9F
enemy_crocodile_line_127:
    fcb $85,$8F,$8F,$85,$D5,$DF,$DF,$D5,$95,$9F,$9F,$95
enemy_crocodile_line_128:
    fcb $8F,$8F,$8F,$85,$DF,$DF,$DF,$D5,$9F,$9F,$9F,$95
enemy_crocodile_line_129:
    fcb $8F,$8F,$8F,$8F,$DF,$DF,$DF,$DF,$9F,$9F,$9F,$9F
enemy_crocodile_line_130:
    fcb $8A,$8A,$8A,$8F,$DA,$DA,$DA,$DF,$9A,$9A,$9A,$9F
enemy_crocodile_line_131:
    fcb $85,$85,$85,$8F,$D5,$D5,$D5,$DF,$95,$95,$95,$9F
enemy_crocodile_line_132:
    fcb $85,$85,$85,$8A,$D5,$D5,$D5,$DA,$95,$95,$95,$9A
enemy_crocodile_line_133:
    fcb $00,$85,$8F,$8F,$00,$D5,$DF,$DF,$00,$95,$9F,$9F
enemy_crocodile_line_134:
    fcb $85,$8F,$85,$85,$D5,$DF,$D5,$D5,$95,$9F,$95,$95
enemy_crocodile_line_135:
    fcb $8F,$8F,$85,$85,$DF,$DF,$D5,$D5,$9F,$9F,$95,$95
enemy_crocodile_line_136:
    fcb $8F,$8A,$85,$85,$DF,$DA,$D5,$D5,$9F,$9A,$95,$95
enemy_crocodile_line_137:
    fcb $8A,$8A,$00,$00,$DA,$DA,$00,$00,$9A,$9A,$00,$00
enemy_crocodile_line_138:
    fcb $8A,$8F,$8F,$8A,$DA,$DF,$DF,$DA,$9A,$9F,$9F,$9A
enemy_crocodile_line_139:
    fcb $8A,$8F,$8F,$8F,$DA,$DF,$DF,$DF,$9A,$9F,$9F,$9F
enemy_crocodile_line_140:
    fcb $8F,$85,$85,$85,$DF,$D5,$D5,$D5,$9F,$95,$95,$95
enemy_crocodile_line_141:
    fcb $8F,$8A,$8A,$8A,$DF,$DA,$DA,$DA,$9F,$9A,$9A,$9A
enemy_crocodile_line_142:
    fcb $85,$8A,$8A,$8A,$D5,$DA,$DA,$DA,$95,$9A,$9A,$9A
enemy_crocodile_line_143:
    fcb $00,$8F,$8F,$8F,$00,$DF,$DF,$DF,$00,$9F,$9F,$9F
enemy_crocodile_line_144:
    fcb $00,$85,$8F,$8A,$00,$D5,$DF,$DA,$00,$95,$9F,$9A
enemies_steps:
    fcb $FF,$FF,$04,$FF,$00,$04,$FF,$01,$04,$00,$FF,$05,$00,$00,$05,$00
    fcb $01,$05,$01,$FF,$06,$01,$00,$06,$01,$01,$06
enemies_movements:
    fdb enemy_move_0,enemy_move_1,enemy_move_2,enemy_move_3,enemy_move_4,enemy_move_5,enemy_move_6,enemy_move_7,enemy_move_8,enemy_move_9,enemy_move_10,enemy_move_11,enemy_move_12,enemy_move_13,enemy_move_14,enemy_move_15
enemy_move_0:
enemy_repeat_0:
    fcb $0C,$FF
    fdb enemy_repeat_0
enemy_move_1:
enemy_repeat_1:
    fcb $03,$FF
    fdb enemy_repeat_1
enemy_move_2:
enemy_repeat_2:
    fcb $15,$FF
    fdb enemy_repeat_2
enemy_move_3:
enemy_repeat_3:
    fcb $09,$09,$09,$09,$0C,$0C,$0C,$0C,$0C,$0C,$0F,$0F,$0F,$0F,$FF
    fdb enemy_repeat_3
enemy_move_4:
enemy_repeat_4:
    fcb $00,$00,$00,$00,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $06,$06,$06,$06,$FF
    fdb enemy_repeat_4
enemy_move_5:
enemy_repeat_5:
    fcb $12,$12,$12,$12,$18,$18,$18,$18,$FF
    fdb enemy_repeat_5
enemy_move_6:
    fcb $12,$12,$12
enemy_repeat_6:
    fcb $15,$FF
    fdb enemy_repeat_6
enemy_move_7:
    fcb $00,$00,$00,$00
enemy_repeat_7:
    fcb $03,$FF
    fdb enemy_repeat_7
enemy_move_8:
enemy_repeat_8:
    fcb $09,$09,$09,$09,$15,$15,$15,$15,$15,$15,$15,$0F,$0F,$0F,$0F,$15
    fcb $15,$15,$15,$15,$15,$15,$FF
    fdb enemy_repeat_8
enemy_move_9:
enemy_repeat_9:
    fcb $09,$09,$09,$09,$03,$03,$03,$03,$03,$03,$03,$0F,$0F,$0F,$0F,$03
    fcb $03,$03,$03,$03,$03,$03,$FF
    fdb enemy_repeat_9
enemy_move_10:
enemy_repeat_10:
    fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $FF
    fdb enemy_repeat_10
enemy_move_11:
enemy_repeat_11:
    fcb $09,$09,$09,$09,$0F,$0F,$0F,$0F,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $15,$15,$15,$15,$FF
    fdb enemy_repeat_11
enemy_move_12:
enemy_repeat_12:
    fcb $09,$09,$09,$09,$0F,$0F,$0F,$0F,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $03,$03,$03,$03,$FF
    fdb enemy_repeat_12
enemy_move_13:
enemy_repeat_13:
    fcb $15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $FF
    fdb enemy_repeat_13
enemy_move_14:
enemy_repeat_14:
    fcb $09,$09,$09,$09,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $15,$15,$15,$15,$0F,$0F,$0F,$0F,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $03,$03,$03,$03,$03,$03,$03,$03,$FF
    fdb enemy_repeat_14
enemy_move_15:
enemy_repeat_15:
    fcb $09,$09,$09,$09,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
    fcb $03,$03,$03,$03,$0F,$0F,$0F,$0F,$15,$15,$15,$15,$15,$15,$15,$15
    fcb $15,$15,$15,$15,$15,$15,$15,$15,$FF
    fdb enemy_repeat_15
enemy_move_fish_freed:
    fcb $09
enemy_repeat_fish_freed:
    fcb $15,$15,$15,$12,$15,$15,$12,$15,$15,$12,$15,$15,$12,$15,$15,$15
    fcb $03,$03,$03,$06,$03,$03,$06,$03,$03,$06,$03,$03,$06,$03,$03,$03
    fcb $FF
    fdb enemy_repeat_fish_freed
enemies_kid_glyphs:
    fcb $85,$9B,$00,$02,$82,$04,$00,$05,$00,$00,$82,$00,$85,$9B,$00,$02
    fcb $82,$04,$87,$82,$00,$07,$85,$04,$85,$9B,$00,$02,$82,$04,$00,$05
    fcb $87,$07,$03,$03,$85,$9B,$00,$02,$82,$81,$00,$82,$04,$00,$00,$82
    fcb $00,$9B,$05,$87,$81,$01,$00,$85,$00,$00,$81,$00,$00,$9B,$05,$87
    fcb $81,$01,$00,$81,$04,$87,$05,$84,$00,$9B,$05,$87,$81,$01,$04,$85
    fcb $00,$03,$03,$84,$00,$9B,$05,$82,$81,$01,$87,$81,$00,$81,$00,$00
enemies_spider_travel:
    fcb $28,$28,$28,$20,$18,$10,$08,$00,$00,$00,$00,$00,$00,$00,$08,$10
    fcb $18,$20
enemies_spider_travel_end:
enemy_mojarra_on_cyan:
enemy_mojarra_black:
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
enemy_mojarra_cyan_half:
    fdb mojarra_cyan_line_0,mojarra_cyan_line_0,mojarra_cyan_line_0,mojarra_cyan_line_0,mojarra_cyan_line_1,mojarra_cyan_line_2,mojarra_cyan_line_1,mojarra_cyan_line_2
    fdb mojarra_cyan_line_3,mojarra_cyan_line_4,mojarra_cyan_line_3,mojarra_cyan_line_4,mojarra_cyan_line_5,mojarra_cyan_line_6,mojarra_cyan_line_7,mojarra_cyan_line_8
    fdb mojarra_cyan_line_9,mojarra_cyan_line_10,mojarra_cyan_line_9,mojarra_cyan_line_10,mojarra_cyan_line_11,mojarra_cyan_line_12,mojarra_cyan_line_11,mojarra_cyan_line_12
    fdb mojarra_cyan_line_13,mojarra_cyan_line_14,mojarra_cyan_line_13,mojarra_cyan_line_14,mojarra_cyan_line_0,mojarra_cyan_line_0,mojarra_cyan_line_0,mojarra_cyan_line_0
mojarra_cyan_line_0:
    fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80
mojarra_cyan_line_1:
    fcb $80,$80,$80,$CF,$80,$80,$80,$80,$80,$80
mojarra_cyan_line_2:
    fcb $80,$80,$CF,$80,$80,$80,$80,$80,$80,$80
mojarra_cyan_line_3:
    fcb $80,$80,$CF,$CF,$CF,$80,$80,$80,$CF,$CF
mojarra_cyan_line_4:
    fcb $80,$CF,$CF,$CF,$80,$80,$80,$CF,$CF,$80
mojarra_cyan_line_5:
    fcb $80,$CF,$CF,$CF,$CF,$CF,$80,$CF,$CF,$80
mojarra_cyan_line_6:
    fcb $CF,$CF,$CA,$CF,$CF,$80,$CF,$CF,$80,$80
mojarra_cyan_line_7:
    fcb $80,$CF,$CA,$CF,$CF,$CF,$80,$CF,$CF,$80
mojarra_cyan_line_8:
    fcb $CF,$CF,$CF,$CF,$CF,$80,$CF,$CF,$80,$80
mojarra_cyan_line_9:
    fcb $80,$80,$80,$CF,$CF,$CF,$CF,$CF,$80,$80
mojarra_cyan_line_10:
    fcb $80,$80,$CF,$CF,$CF,$CF,$CF,$80,$80,$80
mojarra_cyan_line_11:
    fcb $80,$CF,$CF,$CF,$CF,$80,$80,$CF,$CF,$80
mojarra_cyan_line_12:
    fcb $CF,$CF,$CF,$CF,$80,$80,$CF,$CF,$80,$80
mojarra_cyan_line_13:
    fcb $80,$80,$CF,$CF,$80,$80,$80,$80,$CF,$CF
mojarra_cyan_line_14:
    fcb $80,$CF,$CF,$80,$80,$80,$80,$CF,$CF,$80
enemies_background_b:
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
kid_swim_heads:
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
kid_swim_bodies:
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
