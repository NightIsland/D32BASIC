; Next extension: ZXPRINT, text on the graphics screens.
;
;   ZXPRINT (x,y),expr[,c[,b]]
;
; prints a string or a number with its top left corner at x,y, on the
; PMODE 0 to 7 screen being drawn on: in colour c, or COLOR's foreground;
; over what is there, or on a background of colour b. Every dot of a letter
; is one point of the mode, and a letter is 8 points by 8, so letters come
; out big in the modes with big points. x and y may be off the screen: what
; doesn't fit is left out.

st_zxprint:
        call chkopn
        call .num
        push de                     ; [x]
        call chkcom
        call .num
        push de                     ; [y]
        call chkcls
        call chkcom
        call frmevl
        ld a, (valtyp)
        or a
        call z, fn_str              ; a number, as STR$ gives it
        ld hl, (facmo)
        push hl                     ; [the string]
        ld a, 1
        ld (setflg), a
        call cmcolr                 ; the colour
        ld a, (actclr)
        ld (zpfg), a
        xor a
        ld (zpopq), a
        call chrgot
        jr z, .args
        call chkcom
        call getclr                 ; and the background
        ld a, e
        ld (zpbg), a
        ld a, 1
        ld (zpopq), a
        call chrgot
        jp nz, snerr
.args:  pop hl
        call fretmp                 ; HL = the text, B its length
        pop de                      ; DE = y, scaled as PSET's
        ld a, (scmode)
        cp 2
        jr nc, .y
        sra d
        rr e
.y:     ld (zpy), de
        pop de
        ld a, (scmode)
        cp 4
        jr nc, .x
        sra d
        rr e
.x:     ld (zpx), de
        ld a, b                     ; an empty string?
        or a
        ret z
        push hl
        push bc
        call glims                  ; the last points there are, in HL and ZPYM
        ld c, a
        ld a, (scmode)
        cp 4
        jr nc, .lim
        srl l
        cp 2
        jr nc, .lim
        srl c
.lim:   ld a, c
        ld (zpym), a
        ex de, hl
        pop bc
        pop hl
.ch:    ld a, (hl)
        inc hl
        push hl
        push bc
        push de
        FAR gly8
        pop de
        push de
        jr c, .skip                 ; a control character
        ld hl, (zpx)
        bit 7, h
        jr nz, .left
        scf                         ; past the right edge: that's all
        sbc hl, de
        jr nc, .stop
        jr .draw
.left:  ld bc, 7                    ; all of it before the left one?
        add hl, bc
        bit 7, h
        jr nz, .adv
.draw:  call zpchar
.adv:   ld hl, (zpx)
        add hl, 8
        ld (zpx), hl
.skip:  pop de
        pop bc
        pop hl
        djnz .ch
        ret
.stop:  pop de
        pop bc
        pop hl
        ret

.num:   call frmnum
        jp intcnv

; Draw the letter in ZPPAT at ZPX,ZPY. DE = the last x there is.
zpchar: ld ix, zppat
        ld hl, (zpy)
        ld b, 8
.row:   push bc
        push hl
        push de
        ld a, h                     ; is this row on the screen?
        or a
        jr nz, .next
        ld a, (zpym)
        cp l
        jr c, .next
        ld (ystore), hl
        ld a, (zpfg)
        call deffor
        ld c, (ix)
        pop de
        push de
        call zprow
        ld a, (zpopq)
        or a
        jr z, .next
        ld a, (zpbg)
        call deffor
        ld a, (ix)
        cpl
        ld c, a
        pop de
        push de
        call zprow
.next:  pop de
        pop hl
        pop bc
        inc ix
        inc hl
        djnz .row
        ret

; Set the points of row YSTORE that are 1 bits in C. DE = the last x.
zprow:  ld a, c
        or a
        ret z
        ld b, 8
        ld hl, (zpx)
        bit 7, h
        jr z, .on
.clip:  sla c                       ; off the left edge
        dec b
        inc hl
        bit 7, h
        jr nz, .clip
.on:    ld (xstore), hl
        ex de, hl                   ; HL = how many more there are
        or a
        sbc hl, de
        ld a, h
        or a
        jr nz, .fit
        ld a, l
        inc a
        jr z, .fit
        cp b
        jr nc, .fit
        ld b, a
.fit:   push bc
        call genadr
        pop bc
.pt:    rlc c
        call c, grpact
        call ginx
        djnz .pt
        ret
