; Next extension: ZXPALETTE, the colours of PMODE 5.
;
;   ZXPALETTE                   every colour back as at the start
;   ZXPALETTE c                 colour c back as at the start
;   ZXPALETTE c,n               colour c the Next's standard colour n
;   ZXPALETTE c,r,g,b           colour c red r, green g, blue b (0-7 each)
;
; c and n are 0-255. At the start colour 0 is black, 1-8 the Dragon's
; colours (as in COLOR) and 9-255 the standard colours, so
; FOR C=1 TO 8:ZXPALETTE C,C:NEXT gives the standard colours throughout, as
; a Next picture (.SL2) expects. The colours are Layer 2's second palette,
; which only PMODE 5 shows, so the text and PMODE 0-4 keep the Dragon's
; colours. A change shows at once on a PMODE 5 screen on show.

st_zxpalette:
        call chrgot
        jr z, p5pal                 ; no colour: all of them
        call getbyt
        jr nz, .more
        ld c, e                     ; ZXPALETTE c: as at the start
        ld a, e
        call p5dflt
        jr p5set
.more:  push de                     ; the colour waits on the stack
        call chkcom
        call getbyt
        jr nz, .rgb
        pop bc                      ; ZXPALETTE c,n: C = c
        ld a, e
        jr p5set
.rgb:   call p5c7                   ; ZXPALETTE c,r,g,b
        push de                     ; r
        call chkcom
        call getbyt
        call p5c7
        push de                     ; g
        call chkcom
        call getbyt
        call p5c7                   ; E = b
        jp nz, snerr
        pop hl                      ; L = g
        pop bc                      ; C = r
        ld a, c                     ; A = RRRGGGBB from r, g and the top
        rlca                        ; two bits of b
        rlca
        rlca
        or l
        rlca
        rlca
        ld l, a
        ld a, e
        srl a
        or l
        ld l, a                     ; L = RRRGGGBB, E bit 0 = b's last bit
        pop bc                      ; C = the colour
        ld ix, p5w9
        jr palboth
p5w9:   call p5wbeg
        ld a, c
        nextreg $40, a
        ld a, l
        nextreg $44, a
        ld a, e
        and 1
        nextreg $44, a
        jr p5wend

; ?FC ERROR unless E is 0-7. Preserves the flags from GETBYT.
p5c7:   push af
        ld a, e
        cp 8
        jp nc, fcerr
        pop af
        ret

; Colour C as standard colour A (RRRGGGBB).
p5set:  ld ix, p5w8
        jr palboth
p5w8:   push af
        call p5wbeg
        ld a, c
        nextreg $40, a
        pop af
        nextreg $41, a
        jr p5wend

; Every colour as at the start: 0 black, 1-8 the Dragon's, 9-255 standard.
p5pal:  ld ix, p5wall
        jr palboth
p5wall: call p5wbeg
        nextreg $40, 0
        xor a
.all:   push af
        call p5dflt
        nextreg $41, a
        pop af
        inc a
        jr nz, .all
        jr p5wend

; A = the colour that colour A has at the start (RRRGGGBB).
p5dflt: or a
        ret z
        cp 9
        ret nc
        push hl
        ld hl, gr_pal - 1
        add hl, a
        ld a, (hl)
        pop hl
        ret

; Run the palette writer at IX twice, with the same A, BC, DE and HL: for
; Layer 2's second palette (PMODE 5), then the sprites' palette, so sprites
; have the PMODE 5 colours.
palboth:
        push af
        ld a, $50
        ld (palsel), a
        pop af
        call .run
        push af
        ld a, $20
        ld (palsel), a
        pop af
.run:   push af
        push bc
        push de
        push hl
        call jpix
        pop hl
        pop de
        pop bc
        pop af
        ret

; Start and end writing the palette PALSEL names (NextREG $43), keeping
; Layer 2's palette on show (bit 2) as it is.
p5wbeg: push af
        push hl
        call p5shw
        ld hl, palsel
        or (hl)
        nextreg $43, a
        pop hl
        pop af
        ret
p5wend: call p5shw
        nextreg $43, a
        ret
; A = $04 if a PMODE 5 screen is on show (its palette), else 0.
p5shw:  ld a, (p5shwn)
        or a
        ret z
        ld a, $04
        ret
