; Code pages. Slot 3 ($6000-$7FFF) holds one of several 8K pages of code:
;
;   PG_GRAPH   graphics and sprites
;   PG_FILES   SD card files, sampled sounds, the settings screen
;   PG_EXT     copying with the DMA, palettes, tiles, the Copper, registers
;   PG_COMP    tokenising lines, and converting them so that they run faster
;   PG_SOUND   SOUND, PLAY and background sound, PRINT USING
;
; Everything else (the core in slots 0 and 1, and slot 2) is always mapped
; and never depends on which page is there. A routine in a code page may
; call its own page and anything that is always mapped; anyone else reaches
; it with FAR or FARJP, or through the statement and function tables, which
; FARGO follows. Whatever page was there before is put back afterwards, so
; pages can call each other, and a page can call the core and end up back in
; itself. tools/page_check.py checks every build for a call that forgets.
;
; An address in a page always starts with the bits 011, so one word can say
; where the code is by using those three for the page (see FARW): 011 for
; PG_GRAPH, 111 for PG_FILES, 101 for PG_EXT, 100 for PG_COMP, 110 for
; PG_SOUND.

PG_GRAPH        EQU 30
PG_EXT          EQU 31
PG_FILES        EQU 44
PG_COMP         EQU 7
PG_SOUND        EQU 6
PG_TILES        EQU 11              ; bank 5's own upper half, which the tile
                                    ; hardware shows: the tiles or wide text
PG_TILES2       EQU 4               ; the other one, meanwhile

; A word naming routine X and its page.
    MACRO FARW x
        dw x ^ (($$x = PG_FILES) & $8000) ^ (($$x = PG_EXT) & $C000) ^ (($$x = PG_COMP) & $E000) ^ (($$x = PG_SOUND) & $A000)
    ENDM
; Call X, wherever it is. Everything but the return address is passed in and
; out as with CALL.
    MACRO FAR x
        call farcall
        FARW x
    ENDM
    MACRO FARJP x
        call farcall
        FARW x
        ret
    ENDM

; FAR: the word after the call names the routine.
farcall:
        ex (sp), hl                 ; the caller's HL waits on the stack
        push af
        ld a, (hl)
        inc hl
        ld (faradr), a
        ld a, (hl)
        inc hl
        ld (faradr + 1), a
        pop af
        ex (sp), hl
        jr farrun

; Jump to the routine HL names in a table: it may be always mapped or in
; a page. HL is not passed in.
fargo:  push af
        ld a, h
        cp $60
        jr nc, .far
        pop af
        jp (hl)
.far:   pop af
        ld (faradr), hl

; Run the routine FARADR names with its page mapped.
farrun: push hl                     ; [HL]
        ld hl, (s3page)             ; L = the page there now
        ex (sp), hl                 ; [page]
        push hl
        push af                     ; [page, HL, AF]
        ld a, (faradr + 1)
        ld h, a
        and $1F
        or $60
        ld (faradr + 1), a
        ld a, PG_GRAPH
        bit 7, h
        jr z, .map
        bit 6, h
        jr z, .no6
        ld a, PG_FILES
        bit 5, h
        jr nz, .map
        ld a, PG_SOUND
        jr .map
.no6:
        ld a, PG_EXT
        bit 5, h
        jr nz, .map
        ld a, PG_COMP
.map:   ld (s3page), a
        nextreg $53, a
        pop af
        ld hl, .back                ; [page, HL, back, routine]
        ex (sp), hl
        push hl
        ld hl, (faradr)
        ex (sp), hl
        ret
.back:  ex (sp), hl                 ; [HL], L = the old page
        push af
        ld a, l
        ld (s3page), a
        nextreg $53, a
        pop af
        pop hl
        ret
