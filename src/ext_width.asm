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

st_zxwidth:
        jp snerr
