; Next extension: ZXPALETTE, the colours of PMODE 5 and 6, and of PMODE 7.
;
;   ZXPALETTE                   every colour back as at the start
;   ZXPALETTE c                 colour c back as at the start
;   ZXPALETTE c,n               colour c the Next's standard colour n
;   ZXPALETTE c,r,g,b           colour c red r, green g, blue b (0-7 each)
;   ZXPALETTE c,a$              colours c, c + 1 and so on the standard colours
;                               whose numbers are the characters of a$
;
; c and n are 0-255. At the start colour 0 is black, 1-8 the Dragon's
; colours (as in COLOR) and 9-255 the standard colours, so
; FOR C=1 TO 8:ZXPALETTE C,C:NEXT gives the standard colours throughout, as
; a Next picture (.SL2) expects. The colours are Layer 2's second palette,
; which only PMODE 5 and 6 show, so the text and PMODE 0-4 keep the Dragon's
; colours; sprites and tiles have the same colours in palettes of their own.
; A change shows at once on a screen on show.
;
; In PMODE 7, c is 0-15 and ZXPALETTE sets PMODE 7's own 16 colours, which
; are 16 entries of Layer 2's first palette that nothing else shows. At the
; start they are black, the Dragon's eight and seven more (P7XTRA).
;
; What every colour is set to is kept in page SPR_PAGE, for the Copper to go
; back to.
;
; A value is two bytes: RRRGGGBB, and the last bit of blue. One RRRGGGBB,
; L2_CLEAR, is what Layer 2 has for see-through, so it is given one more step
; of green.

P7OFF           EQU 5               ; PMODE 7's are colours $50-$5F there

PAL5            EQU $2400           ; the values, in slot 1: PMODE 5's 256
PAL7            EQU $2600           ; and PMODE 7's 16

st_zxpalette:
        call chrgot
        jr z, .all                  ; no colour: all of them
        call palarg
.one:   ld d, e
        ld e, l
        call palptm
        push hl
        nextreg $51, SPR_PAGE
        ld (hl), e
        inc hl
        ld (hl), d
        call p5unmp
        ld b, 1
.write: ld a, (copmod)              ; the Copper uses the same registers, so
        or a                        ; wait for it to finish the frame
        jr z, .now
        push bc
        call waitfr
        pop bc
        ld a, b
        cp 32
        call nc, cphold             ; (so many might take too long)
.now:   pop hl
        call palwr
        jp cprebs
.all:   ld a, (scmode)
        cp 7
        jr z, .all7
        call p5pal
        jp cprebs
.all7:  call p7pal
        jp cprebs

; "c[,n]" or "c,r,g,b" to the end of the statement: C = the colour, L, E =
; its value.
palarg: call getbyt
        push af
        ld a, e
        cp 16
        jr c, .cok
        ld a, (scmode)              ; PMODE 7 has 16
        cp 7
        jp z, fcerr
.cok:   pop af
        jr nz, .more
        ld c, e                     ; c: as at the start
        ld a, e
        call p5dflt
        jr pal8
.more:  push de                     ; the colour waits on the stack
        call chkcom
        call frmevl
        ld a, (valtyp)
        or a
        jr nz, palstr
        call conint
        jr nz, .rgb
        pop bc                      ; c,n: C = c
        ld a, e
        jr pal8
.rgb:   call p5c7                   ; c,r,g,b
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
        ld l, a                     ; L = RRRGGGBB, E = b's last bit
        ld a, e
        and 1
        ld e, a
        pop bc                      ; C = the colour
        jr palfix
; L, E = the value of standard colour A: the hardware sets the last bit of
; blue if either of the others is. Preserves BC.
pal8:   ld l, a
        ld e, 0
        and 3
        jr z, palfix
        inc e
palfix: ld a, l
        cp L2_CLEAR
        ret nz
        ld l, L2_CLEAR + 4
        ret

; ZXPALETTE c,a$ (but not in ZXCOPPER).
palstr: pop bc                      ; C = c
        pop hl
        ld de, st_zxpalette.one
        or a
        sbc hl, de
        jp nz, tmerr
        push bc
        call chrgot
        jp nz, snerr
        call frefac                 ; HL = the text, B its length
        pop de
        ld c, e
        or a
        ret z
        ld a, (scmode)              ; there are 256 colours, or 16
        cp 7
        ld a, 16
        jr z, .p7
        xor a
.p7:    sub c
        jr z, .fits
        cp b
        jp c, fcerr
.fits:  push bc
.lp:    push hl
        ld a, (hl)
        call pal8
        ld d, l
        call palptm
        nextreg $51, SPR_PAGE
        ld (hl), d
        inc hl
        ld (hl), e
        call p5unmp
        pop hl
        inc hl
        inc c
        djnz .lp
        pop bc
        call palptm
        push hl
        jp st_zxpalette.write

; ?FC ERROR unless E is 0-7. Preserves the flags from GETBYT.
p5c7:   push af
        ld a, e
        cp 8
        jp nc, fcerr
        pop af
        ret

; HL = where the value of colour C of PMODE 7, or of 5 and 6, is kept, going
; by SCMODE. Preserves the rest but AF.
palptm: ld a, (scmode)
        jr palp
; The same for colour A, going by CPMODE.
palptr: ld c, a
        ld a, (cpmode)
palp:   cp 7
        ld h, PAL7 >> 9
        jr z, .p7
        ld h, PAL5 >> 9
.p7:    ld l, c
        add hl, hl
        ret

; Write B colours to the hardware from C on, HL = where they are kept: in
; PMODE 5 and 6 for Layer 2, the tiles and the sprites. In PMODE 7 just for
; Layer 2.
palwr:  ld a, h
        cp PAL7 >> 8
        jr z, .p7
        ld a, $50                   ; Layer 2's second palette
        call .run
        ld a, $30                   ; the tiles' first
        call .run
        ld a, $20                   ; the sprites' first
.run:   push bc
        push hl
        ld e, a
        call p5shw                  ; (keep the palette on show)
        and $04
        or e
        nextreg $43, a
        ld a, c
        nextreg $40, a
        nextreg $51, SPR_PAGE
.lp:    ld a, (hl)
        nextreg $44, a
        inc hl
        ld a, (hl)
        nextreg $44, a
        inc hl
        djnz .lp
        call p5unmp
        call p5shw
        nextreg $43, a
        pop hl
        pop bc
        ret
.p7:    ld a, c
        add a, P7OFF * 16
        ld c, a
        ld a, $10                   ; Layer 2's first palette
        jr .run

; Every colour as at the start: 0 black, 1-8 the Dragon's, 9-255 standard.
p5pal:  call cphold
        nextreg $51, SPR_PAGE
        ld hl, PAL5
        ld bc, 0
.lp:    ld a, c
        call p5dfl5
        call palput
        djnz .lp
        call p5unmp
palr5:  ld hl, PAL5
        ld bc, 0
        jp palwr
; PMODE 7's 16 colours as at the start.
p7pal:  call cphold
        nextreg $51, SPR_PAGE
        ld hl, PAL7
        ld bc, 16 << 8
.lp:    ld a, c
        call p7dflt
        call palput
        djnz .lp
        call p5unmp
palr7:  ld hl, PAL7
        ld bc, 16 << 8
        jp palwr
palput: push hl                     ; standard colour A at HL
        call pal8
        ld a, l
        pop hl
        ld (hl), a
        inc hl
        ld (hl), e
        inc hl
        inc c
        ret
; Every colour as it was last set.
palrst: call palr7
        jr palr5

; Stop the Copper for a moment, as so many colours take too long to change
; between frames. (CPREBS starts it again.)
cphold: nextreg $62, 0
        ret

; A = the colour that colour A of the mode has at the start (RRRGGGBB).
p5dflt: push af
        ld a, (scmode)
        cp 7
        jr nz, .p5
        pop af
        jr p7dflt
.p5:    pop af
; The same for PMODE 5 and 6.
p5dfl5: cp 9
        ret nc
        jr p5drg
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
        ld hl, sg_colours - 1
        add hl, a
        ld a, (hl)
        pop hl
        ret
