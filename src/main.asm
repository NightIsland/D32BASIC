; D32BASIC - Dragon BASIC for the ZX Spectrum Next
; Copyright (C) 2026 the D32BASIC authors. Licensed under the GNU GPL v3.
;
; Memory map (see docs/spec/memory-map.md):
;   $0000-$3FFF  interpreter core, RAM pages 16-17 paged over the ROM area
;   $4000-$5FFF  text screen buffer, system variables, boot code, screen,
;                keyboard and the way into esxDOS
;   $6000-$7FFF  one of the code pages (rt_page.asm): graphics; files, sound
;                and settings
;   $8000-$9FFF  one of the pages the program is kept in (bas_prog.asm)
;   $A000-$FFFF  BASIC workspace (variables, stack, strings)
; Layer 2 (256x192) lives in banks 9-11 and 19-21 (two pictures, so
; SCREEN can draw out of sight); the PMODE 5 screens in banks 12-14 and
; 16-18; the PMODE 6 and 7 screens in banks 24-28 and 29-33.

        DEVICE ZXSPECTRUMNEXT
        OPT --zxnext

        INCLUDE "config.inc"
        INCLUDE "sysvars.asm"

CORE_PAGE       EQU 16
L2_BANK         EQU 9
BOOT_STACK      EQU $FF00           ; in the workspace, unused at boot
WORKSPACE       EQU $A000

; ===========================================================================
; Always mapped: boot and runtime, after the system variables
; ===========================================================================
        MMU 2, 10
        ORG sysvars_end
boot:
        di
        nextreg $07, 3                  ; 28 MHz
        ld bc, $243B                    ; no memory contention, even at
        ld a, $08                       ; 3.5 MHz (NextREG $08 bit 6; bit 7
        out (c), a                      ; written as 0 leaves paging alone)
        inc b
        in a, (c)
        and $7F
        or $40
        out (c), a
        ld sp, BOOT_STACK
    IF TESTMODE
        call load_autotype              ; while RST $08 still reaches esxDOS
    ENDIF
        nextreg $50, CORE_PAGE          ; core code over the ROM area
        nextreg $51, CORE_PAGE + 1
        nextreg $12, L2_BANK            ; Layer 2: 256x192, banks 9-11
        nextreg $13, L2_BANK            ; and every write goes there (see
        ld a, L2_BANK                   ; rt_flip.asm)
        ld (l2cur), a
        nextreg $70, 0
        nextreg $14, L2_CLEAR           ; transparency: a colour neither Layer 2
                                        ; palette holds
        nextreg $16, 0
        nextreg $17, 0
        nextreg $4A, 0                  ; black behind everything
        nextreg $64, 32                 ; lines count from the top of 320x256
        nextreg $1C, 1                  ; reset the Layer 2 clip window
        nextreg $18, 0
        nextreg $18, 255
        nextreg $18, 0
        nextreg $18, 191
        nextreg $68, $90                ; ULA off: Layer 2 is the screen;
                                        ; extra keys kept out of the matrix
        ld bc, L2_PORT
        ld a, 2                         ; Layer 2 visible
        out (c), a
        xor a                           ; black border
        out ($FE), a
        im 1
        jp cold_start

        INCLUDE "rt_page.asm"
        INCLUDE "rt_esxdos.asm"
        INCLUDE "rt_screen.asm"
        INCLUDE "rt_flip.asm"
        INCLUDE "rt_keyboard.asm"
        INCLUDE "bas_cmdstr.asm"
    IF TESTMODE
        INCLUDE "testmode.asm"
    ENDIF
slot2_end:
        ASSERT slot2_end <= SMPBUF

; The last 256 bytes of slot 2: the sampled sound on its way to the DACs
; (rt_sndint.asm), or D32BASIC.CFG being read or written.
        ORG $5F00
SMPBUF:
cfgbuf: ds 256

; ===========================================================================
; Code pages: each mapped into slot 3 ($6000-$7FFF) while it is needed
; (rt_page.asm)
; ===========================================================================
        MMU 3, PG_GRAPH
        ORG $6000
        INCLUDE "bas_graph.asm"
        INCLUDE "bas_graph2.asm"
        INCLUDE "ext_pmode5.asm"
        INCLUDE "ext_pmode6.asm"
        INCLUDE "ext_sprite.asm"
        INCLUDE "ext_print.asm"
graph_page_end:
        ASSERT graph_page_end <= $8000

        MMU 3, PG_EXT
        ORG $6000
        INCLUDE "ext_blit.asm"
        INCLUDE "ext_palette.asm"
        INCLUDE "ext_tile.asm"
        INCLUDE "ext_copper.asm"
        INCLUDE "ext_input.asm"
        INCLUDE "ext_width.asm"
        INCLUDE "bas_renum.asm"
ext_page_end:
        ASSERT ext_page_end <= $8000

        MMU 3, PG_FILES
        ORG $6000
        INCLUDE "rt_dos.asm"
        INCLUDE "rt_random.asm"
        INCLUDE "bas_bank.asm"
        INCLUDE "ext_zxfile.asm"
        INCLUDE "ext_zxsample.asm"
        INCLUDE "rt_setup.asm"
files_page_end:
        ASSERT files_page_end <= $8000

        MMU 3, PG_SOUND
        ORG $6000
        INCLUDE "rt_sound.asm"
        INCLUDE "ext_zxplay.asm"
        INCLUDE "ext_zxerror.asm"
        INCLUDE "bas_using.asm"
sound_page_end:
        ASSERT sound_page_end <= $8000

        MMU 3, PG_COMP
        ORG $6000
        INCLUDE "bas_comp.asm"
        INCLUDE "bas_crunch.asm"
comp_page_end:
        ASSERT comp_page_end <= CBUF

; ===========================================================================
; Core: RAM pages 16-17 at $0000-$3FFF
; ===========================================================================
        MMU 0 1, CORE_PAGE
        ORG $0000
        di
        jp boot

        ORG $0038
        jp isr

; Where each interrupt goes in mode 2, which is used while a sampled sound
; plays (rt_sndint.asm): the CTC's channel 0 is number 3, the frame number 11.
        ORG $0040
im2tab: dw isrnon, isrnon, isrnon, smpisr, isrnon, isrnon, isrnon, isrnon
        dw isrnon, isrnon, isrnon, isr, isrnon, isrnon, isrnon, isrnon

        ORG $0066
        retn

        ORG $0070
; Frame interrupt, 50 Hz. While a sampled sound plays, its interrupts are let
; in meanwhile.
isr:
        push af
        push bc
        push de
        push hl
        ld a, (smpon)
        or a
        jr z, .im1
        ei
.im1:   ld bc, L2_PORT              ; what is being drawn may have the picture
        in a, (c)                   ; over slots 0 and 1 for writing
        push af
        and $FE
        out (c), a
        call copisr
        call frtick
        pop af
        ld bc, L2_PORT
        out (c), a
        pop hl
        pop de
        pop bc
        pop af
isrnon: ei
        reti

        INCLUDE "rt_sndint.asm"
        INCLUDE "basic.asm"
core_end:
        ASSERT core_end <= $3E40

; What converted lines (bas_comp.asm) shares with the core.
        ORG $3E40
errhk:  dw 0                        ; where ERROR goes while a line is converted, or 0
cretad: dw 0                        ; where the code goes on,
cretpg: db 0                        ; and its page
cstend: dw 0                        ; where the interpreter should stop
cpsav:  dw 0
cpval:  db 0                        ; ON's number
cpsp:   dw 0                        ; the stack at the interpreter's statement, or 0
; The numbers a converted ZX statement or function was given (RT_ZX), which of
; them there are, and the routine that takes them.
ZXARGN          EQU 9
zxarg:  ds 2 * ZXARGN
zxform: db 0
zxfn:   dw 0
        ASSERT $ <= $3E70

; Where arrays were last found, from ARYTAB: the name and how far on (arrays move
; when a variable is made, but all together). STKINI empties it.
ARYREM          EQU 32              ; (a power of 2, to 64)
        ORG $3E70
arymem: ds ARYREM * 4

; Where lines and variables were last found, so that they are not searched
; for every time. An entry is only a hint: it is used if what is there still
; has the right number or name. LMCLR and STKINI empty them.
        ORG $3F00
linmem: ds 128                      ; 32 lines: page (0: none), address, 0
varmem: ds 128                      ; 64 variables: address of the name, or 0

; ===========================================================================
    IFDEF NOCONV
        SAVENEX OPEN "build/d32basic-itest.nex", boot, BOOT_STACK
    ELSEIF TESTMODE
      IFDEF CARDWAIT
        SAVENEX OPEN "build/d32basic-wait.nex", boot, BOOT_STACK
      ELSE
        SAVENEX OPEN "build/d32basic-test.nex", boot, BOOT_STACK
      ENDIF
    ELSE
        SAVENEX OPEN "build/d32basic.nex", boot, BOOT_STACK
    ENDIF
        SAVENEX CORE 3, 0, 0
        SAVENEX CFG 0, 0, 0, 0
        SAVENEX AUTO
        SAVENEX CLOSE
