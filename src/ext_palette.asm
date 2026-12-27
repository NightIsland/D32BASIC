; Next extension: ZXPALETTE, the colours of PMODE 5 and 6, and of PMODE 7.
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
; which only PMODE 5 and 6 show, so the text and PMODE 0-4 keep the Dragon's
; colours. A change shows at once on a screen on show.
;
; In PMODE 7, c is 0-15 and ZXPALETTE sets PMODE 7's own 16 colours, which
; are 16 entries of Layer 2's first palette that nothing else shows. At the
; start they are black, the Dragon's eight and seven more (P7XTRA).

P7OFF           EQU 5               ; they are colours $50-$5F there

st_zxpalette:
        call chrgot
        jr z, .all                  ; no colour: all of them
        call getbyt
        push af
        ld a, e
        cp 16
        jr c, .cok
        ld a, (scmode)              ; PMODE 7 has 16
        cp 7
        jp z, fcerr
.cok:   pop af
        jr nz, .more
        ld c, e                     ; ZXPALETTE c: as at the start
        ld a, e
        call p5dflt
        jp p5set
.all:   ld a, (scmode)
        cp 7
        jp z, p7pal
        jp p5pal
.more:  push de                     ; the colour waits on the stack
        call chkcom
        call getbyt
        jr nz, .rgb
        pop bc                      ; ZXPALETTE c,n: C = c
        ld a, e
        jp p5set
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
        jp palboth
p5w9:   call p5wbeg
        ld a, c
        nextreg $40, a
        ld a, l
        nextreg $44, a
        ld a, e
        and 1
        nextreg $44, a
        jp p5wend

; ?FC ERROR unless E is 0-7. Preserves the flags from GETBYT.
p5c7:   push af
        ld a, e
        cp 8
        jp nc, fcerr
        pop af
        ret

; Colour C as standard colour A (RRRGGGBB).
p5set:  ld ix, p5w8
        jp palboth
p5w8:   push af
        call p5wbeg
        ld a, c
        nextreg $40, a
        pop af
        nextreg $41, a
        jp p5wend

; Every colour as at the start: 0 black, 1-8 the Dragon's, 9-255 standard.
p5pal:  ld ix, p5wall
        jp palboth
p5wall: call p5wbeg
        nextreg $40, 0
        xor a
.all:   push af
        call p5dflt
        nextreg $41, a
        pop af
        inc a
        jr nz, .all
        jp p5wend

; PMODE 7's 16 colours as at the start.
p7pal:  ld a, $10                   ; Layer 2's first palette
        ld (palsel), a
        call p5wbeg
        ld bc, 16 << 8
        nextreg $40, P7OFF * 16
.p7:    ld a, c
        call p7dflt
        nextreg $41, a
        inc c
        djnz .p7
        jp p5wend

; A = the colour that colour A of the mode has at the start (RRRGGGBB).
p5dflt: push af
        ld a, (scmode)
        cp 7
        jr z, .p7
        pop af
        cp 9
        ret nc
        jr p5drg
.p7:    pop af
; The same for PMODE 7 (A = 0-15).
p7dflt: cp 9
        jr c, p5drg
        push hl
        ld hl, p7xtra - 9
        add hl, a
        ld a, (hl)
        pop hl
        ret
; White, light grey, dark grey, brown, dark green, dark blue, pink. (All 9 or
; more, so they are standard colours in PMODE 5 as well: see ZXSPRITE ,GET.)
p7xtra: db $FF, $92, $49, $88, $0C, $0A, $F2
p5drg:  or a
        ret z
        push hl
        ld hl, gr_pal - 1
        add hl, a
        ld a, (hl)
        pop hl
        ret

; Run the palette writer at IX twice, with the same A, BC, DE and HL: for
; Layer 2's second palette (PMODE 5), then the sprites' palette, so sprites
; have the PMODE 5 colours. In PMODE 7: once, for its own colours.
palboth:
        push af
        ld a, (scmode)
        cp 7
        jr z, .p7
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
.p7:    ld a, $10                   ; Layer 2's first palette
        ld (palsel), a
        ld a, c
        add a, P7OFF * 16
        ld c, a
        pop af
        jr .run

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
; A = $04 if a PMODE 5 or 6 screen is on show (their palette), else 0.
p5shw:  ld a, (p5shwn)
        or a
        ret z
        ld a, (dspmode)
        sub 7
        ret z
        ld a, $04
        ret
