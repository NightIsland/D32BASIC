; Next extension: ZXWIDTH, the text screen with 40 or 80 columns.
;
;   ZXWIDTH 40 / 80     24 rows of 40 or 80 characters, with lower case
;   ZXWIDTH 32          back to the Dragon's 32x16
;
; Each clears the screen, and the width stays until the next one: RUN, NEW
; and errors keep it.
;
; The wide screen is the tile hardware in its text mode, so writing a
; character is storing two bytes. It takes the place of the tiles and
; needs the same memory, page 11: LAYCFG has TLSWAP exchange the two when
; the other has to show. Here the page has the map, 32 rows of WWID cells
; of two bytes (the character; the colours), and at WD_FONT 8 bytes for
; each character. The first and last 4 rows are the border, so that the
; screen is 192 lines high like all the others and no display cuts it off.
;
; A cell's colours are a pair from the tiles' second palette: 0 the text's,
; 1 those swapped (the cursor), 2 to 9 black and each of the blocks' eight.
; Blocks, CHR$(128) up, are characters 128 to 143 in those pairs.
;
; The 32x16 screen is still there, unseen, for PEEK, POKE, SET and POINT.

WD_FONT         EQU $3800           ; in slot 1
WD_TOP          EQU 4               ; the first row of text in the map
WD_ROWS         EQU 24

st_zxwidth:
        call getbyt
        jp nz, snerr
        ld a, e
        sub 32
        jr z, .set
        ld a, e
        cp 40
        jr z, .set
        cp 80
        jp nz, fcerr
.set:   call waitfr
        ld (wwid), a
        or a
        call nz, wdraw
        call grnchr                 ; clear it
        ld a, (dspon)               ; and show it
        or a
        jp nz, samalp
        call txtcol
        jp laycfg

; Draw the letters, the first time, and the border.
wdraw:  call wdmap
        ld hl, TIL_MAP              ; all of it, for the border: black
        ld bc, 32 * 80 * 2
        ld de, (2 << 1) << 8 | ' '
.bd:    ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        dec bc
        dec bc
        ld a, b
        or c
        jr nz, .bd
        ld a, (wfok)
        or a
        jr nz, .done
        inc a
        ld (wfok), a
        ld c, ' '
.ch:    push bc
        ld a, c
        call gly8
        pop bc
        push bc
        ld e, c
        ld d, 8
        mul d, e
        ld hl, WD_FONT
        add hl, de
        ex de, hl
        ld hl, zppat
        ld bc, 8
        ldir
        pop bc
        inc c
        ld a, c
        cp 128 + 16
        jr nz, .ch
.done:  jp p5unmp

; The colours, from TXTCL.
wpal:   call p5shw                  ; (keep the palette on show)
        and $04
        or $70                      ; the tiles' second palette
        nextreg $43, a
        nextreg $40, 0
        ld hl, (txtcl)              ; L = the light one, H = the dark one
        ld a, l
        nextreg $41, a
        ld a, h
        nextreg $41, a
        nextreg $41, a
        ld a, l
        nextreg $41, a
        ld hl, sg_colours
        ld b, 8
.lp:    nextreg $41, COL_BLACK
        ld a, (hl)
        inc hl
        nextreg $41, a
        djnz .lp
        call p5shw
        nextreg $43, a
        ret

; The rest of LAYCFG, with wide text on show: sprites over it, no tiles and
; no scrolling. It covers Layer 2 completely.
laywid: ld a, PG_TILES2
        call tlswap
        nextreg $14, L2_CLEAR
        nextreg $15, $09
        nextreg $1C, 8
        nextreg $1B, 0
        nextreg $1B, 159
        nextreg $1B, 0
        nextreg $1B, 255
        nextreg $2F, 0
        nextreg $30, 0
        nextreg $31, 0
        nextreg $6F, (WD_FONT >> 8)
        ld a, (wwid)
        cp 80
        ld a, $D9                   ; 80 columns, text, the second palette
        jr z, .on
        ld a, $99
.on:    nextreg $6B, a
        xor a
        ld h, a
        ld l, a
        jp layx

; Have the tiles in page A, PG_TILES or PG_TILES2, and the wide text in the
; other one.
tlswap: ld hl, tilepg
        cp (hl)
        ret z
        ld (hl), a
        nextreg $6B, 0              ; (not while it is on show)
        di
        ld bc, $243B
        ld a, $54
        out (c), a
        inc b
        in a, (c)                   ; slot 4's page
        ei
        push af
        nextreg $51, PG_TILES
        nextreg $54, PG_TILES2
        ld hl, $2000
        ld de, $8000
.lp:    ld a, (de)
        ld c, (hl)
        ld (hl), a
        ld a, c
        ld (de), a
        inc de
        inc hl
        bit 6, h
        jr z, .lp
        pop af
        nextreg $54, a
        jp p5unmp

; Page the wide text into slot 1. Uses A.
wdmap:  ld a, (tilepg)
        xor PG_TILES ^ PG_TILES2
        nextreg $51, a
        ret

; HL = the cell of row A, column WCOL, with its page in slot 1. WCELL: the
; cursor's. Preserves BC, DE.
wcell:  ld a, (wrow)
wcella: push de
        add a, WD_TOP
        ld d, a
        ld a, (wwid)
        ld e, a
        mul d, e
        ld a, (wcol)
        add de, a
        ex de, hl
        pop de
        add hl, hl
        ld a, h
        add a, TIL_MAP >> 8
        ld h, a
        jr wdmap

; Write character A at the cursor, as SCROUT does on the 32x16 screen.
wscout: cp 8
        jr z, .bs
        cp 13
        jr z, .cr
        cp ' '
        ret c
        call wcode
        call wput
        ld hl, wcol
        inc (hl)
        ld a, (wwid)
        cp (hl)
        ret nz
.nl:    ld (hl), 0
        ld hl, wrow
        inc (hl)
        ld a, (hl)
        cp WD_ROWS
        ret c
        dec (hl)                    ; scroll: up a row
        xor a
        call wcella
        push hl
        ld a, 1
        call wcella
        pop de
        push hl
        or a
        sbc hl, de                  ; bytes a row
        ld e, l
        ld d, WD_ROWS - 1
        mul d, e
        ld b, d
        ld c, e
        pop hl
        push hl
        push bc
        xor a
        call wcella
        ex de, hl
        pop bc
        pop hl
        ldir
        jr wclrln
.cr:    call wclrln
        ld hl, wcol
        jr .nl
.bs:    ld a, (wcol)
        or a
        jr nz, .back
        ld a, (wrow)
        or a
        ret z                       ; can't back up from home
        dec a
        ld (wrow), a
        ld a, (wwid)
.back:  dec a
        ld (wcol), a
; Take the cursor off: a space there. Preserves all.
wcoff:  push af
        push de
        push hl
        ld de, ' '
        call wput
        pop hl
        pop de
        pop af
        ret

; Put cell DE at the cursor.
wput:   call wcell
        ld (hl), e
        inc hl
        ld (hl), d
        jp p5unmp

; Swap the colours at the cursor.
wblink: call wcell
        inc hl
        ld a, (hl)
        xor 1 << 1
        ld (hl), a
        jp p5unmp

; Clear from the cursor to the end of its row.
wclrln: call wcell
        ld a, (wcol)
        ld b, a
        ld a, (wwid)
        sub b
        ld b, a
        ld de, ' '
.lp:    ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        djnz .lp
        jp p5unmp

; Clear the wide screen to code A as CLS gives it (INVSP or a block), and
; put the cursor in the top corner.
wcls:   cp INVSP
        jr nz, .c
        ld a, ' '
.c:     call wcode
        xor a
        ld (wrow), a
        ld (wcol), a
        call wcell
        ld a, (wwid)
        ld b, a
.row:   ld c, WD_ROWS
.lp:    ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        dec c
        jr nz, .lp
        djnz .row
        jp p5unmp

; DE = the cell for character A, 32 up.
wcode:  ld d, 0
        ld e, a
        cp 128
        ret c
        rrca                        ; its colour, 0-7, is in bits 6-4
        rrca
        rrca
        and $0E
        add a, 2 << 1
        ld d, a
        ld a, e
        and $8F
        ld e, a
        ret

; PRINT @DE: put the cursor there.
wprat:  ex de, hl
        ld a, (wwid)
        ld e, a
        ld d, 0
        ld bc, -1
        or a
.lp:    inc bc
        sbc hl, de
        jr nc, .lp
        add hl, de
        ld a, b
        or a
        jp nz, fcerr
        ld a, c
        cp WD_ROWS
        jp nc, fcerr
        ld (wrow), a
        ld a, l
        ld (wcol), a
        ret

; ZPPAT = character A in an 8x8 cell: the text screen's letters without the
; blank rows, real lower case, and blocks for CHR$(128) up. Carry set, and
; nothing done, for a control character. Uses AF, BC, DE, HL.
gly8:   ld de, zppat
        cp ' '
        ret c
        cp 128
        jr nc, .sg
        cp 96
        jr nc, .low
        and $3F                     ; (as VDG codes: 32-63 and 0-31)
        ld e, a
        ld d, 12
        mul d, e
        ld hl, font_glyphs + 3
        add hl, de
        ld de, zppat
        ld bc, 7
        ldir
        xor a
        ld (de), a
        ret
.low:   sub 96
        add a, a                    ; (31 * 2 * 4 fits in a byte)
        add a, a
        ld l, a
        ld h, 0
        add hl, hl
        ld bc, font_lower
        add hl, bc
        ld bc, 8
        ldir
        or a
        ret
.sg:    ld c, a                     ; a block: bits 3-0 are its quarters
        call .half
        call .half
        or a
        ret
.half:  xor a
        bit 3, c
        jr z, .h1
        ld a, $F0
.h1:    bit 2, c
        jr z, .h2
        or $0F
.h2:    ld b, 4
.h3:    ld (de), a
        inc de
        djnz .h3
        sla c
        sla c
        ret

        INCLUDE "font8.inc"
