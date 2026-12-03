; Overlay pages: code kept in its own 8K page and mapped into slot 1
; ($2000-$3FFF, over the second half of the core) only while it runs. Bank
; 5 is nearly full, so code that is self-contained and seldom used lives
; in an overlay page instead: so far the settings screen and D32BASIC.CFG
; (rt_setup.asm, page OVL_SETUP).
;
; The rules for overlay code, while its page is in slot 1:
;
; * It may call the core in slot 0 ($0000-$1FFF) and anything in bank 5,
;   but nothing that can reach the core's code in $2000-$3FFF (most of
;   the maths functions, EDIT, PRINT USING, the DragonDOS statements).
;   tools/overlay_check.py checks this from the listing.
; * esxDOS can't see it: DOS_CALL pages the ROM over slots 0 and 1, so a
;   file name or buffer for esxDOS must be in bank 5. DOS_CALL puts back
;   the page S1PAGE names afterwards, not always the core.
; * The frame interrupt is safe: it never runs code in slot 1.
; * An error goes back to the core: ERROR maps it in again.
;
; S1PAGE is the page meant to be in slot 1. OVCALL saves it and puts it
; back afterwards, so an overlay can be called again while it is in use
; (GRAPH pressed while the settings screen is open).

; The entry points: each calls its routine in the overlay.
set_init:
        ld hl, ov_set_init
        jr ovset
setovl: ld hl, ov_setovl
ovset:  ld a, OVL_SETUP
; Call HL in overlay page A, then put back the page that was there before.
; BC, DE and IX are passed in; AF, BC, DE, HL and IX come back.
ovcall: push hl
        ld hl, (s1page)             ; L = the page there now
        ex (sp), hl                 ; (it waits on the stack)
        call s1map
        call jphl
        ex (sp), hl                 ; L = the old page
        push af
        ld a, l
        call s1map
        pop af
        pop hl
        ret

; Map page A into slot 1.
s1map:  ld (s1page), a
        nextreg $51, a
        ret
