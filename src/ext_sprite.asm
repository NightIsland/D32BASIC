; Next extension: hardware sprites, ZXSPRITE and ZXHIT.
;
;   ZXSPRITE p,(x,y),GET        picture p (0-63) from the 16x16 points at x,y
;                               on the PMODE 5, 6 or 7 screen being drawn on
;   ZXSPRITE s,(x,y)[,p[,f]]    show sprite s (0-127) at x,y, with picture p
;                               and flags f (1 mirror left-right, 2 mirror
;                               up-down, 4 turn a quarter, 8 double size,
;                               16 four times size)
;   ZXSPRITE s,p[,f]            change its picture and flags, not its place
;   ZXSPRITE s OFF              hide sprite s
;   ZXSPRITE OFF                hide them all
;   ZXHIT(s)                    the lowest sprite whose box overlaps sprite
;                               s's, or -1; ZXHIT(-1) is -1 if any two
;                               sprites' points have touched since last asked
;
; Sprites are drawn by the hardware over the text and every PMODE, so
; moving one never disturbs the picture. Coordinates are those of the picture
; on show: the 256x192 ones start at 32,32 in the hardware's coordinates,
; PMODE 6 and 7 at 0,0, and in PMODE 7 two points across are one of the
; hardware's. When the size on show changes, SPREFR puts the sprites where
; they belong in the new one. Colour 0 is see-through, and the colours are the
; PMODE 5 ones (ZXPALETTE writes the sprite palette too). RUN, NEW, errors
; and BREAK hide every sprite.
;
; What each sprite was last given is kept in page SPR_PAGE, mapped into
; slot 1 only between calls to the core.

SPR_PAGE        EQU 45              ; the other half of bank 22 (OVL_SETUP's)
SPR_TAB         EQU $2000           ; 128 entries of SPR_LEN bytes
SPR_LEN         EQU 8
SP_X            EQU 0               ; x + SP_OFF, 0-1023
SP_Y            EQU 2               ; y + SP_OFF, 32-543
SP_PAT          EQU 4               ; picture
SP_FLG          EQU 5               ; flags as given
SP_ST           EQU 6               ; bit 0 shown, bit 1 picture given
SP_OFF          EQU 64              ; (so they are never negative)

; ---- set-up and hiding ----------------------------------------------------------
; At power-on: sprites on over everything (clipped to the picture), colour 0
; see-through, none shown, every picture blank.
spinit: nextreg $15, $01            ; (SPRSON) sprites visible, S over L2 over ULA
        nextreg $4B, 0              ; colour 0 is see-through
        nextreg $51, SPR_PAGE
        ld hl, SPR_TAB
        ld de, SPR_TAB + 1
        ld bc, 128 * SPR_LEN - 1
        ld (hl), 0
        ldir
        nextreg $51, CORE_PAGE + 1
        ld bc, $303B                ; every picture see-through
        xor a
        out (c), a
        ld c, $5B
        ld d, 64
.pic:   ld b, 0                     ; 256 points (B is only the count)
.pt:    out (c), a
        djnz .pt
        dec d
        jr nz, .pic
        ; (and hide them all)

; Hide every sprite (RUN, NEW, errors, BREAK, ZXSPRITE OFF). Their pictures
; and positions are kept. Preserves all but AF.
spoff:  push bc
        push hl
        nextreg $51, SPR_PAGE
        ld hl, SPR_TAB + SP_ST
        ld bc, 128 << 8             ; B = count, C = sprite
.lp:    res 0, (hl)
        ld a, c
        nextreg $34, a
        nextreg $38, 0              ; not visible
        inc c
        ld a, l
        add a, SPR_LEN
        ld l, a
        jr nc, .nc
        inc h
.nc:    djnz .lp
        nextreg $51, CORE_PAGE + 1
        pop hl
        pop bc
        ret

; HL = sprite A's entry (slot 1 must hold SPR_PAGE). Preserves BC, DE.
spent:  ld l, a
        ld h, 0
        add hl, hl
        add hl, hl
        add hl, hl
        ld a, h
        or SPR_TAB >> 8
        ld h, a
        ret

; ---- ZXSPRITE ---------------------------------------------------------------------
SPWK            EQU rlbuf           ; x and y while parsing (free between statements)

st_zxsprite:
        cp TK_OFF
        jr nz, .num
        call chrget                 ; ZXSPRITE OFF
        jp spoff
.num:   call getbyt                 ; E = the sprite or picture
        cp TK_OFF
        jp z, .off1
        push de
        call chkcom
        cp '('
        jr z, .pos
        call spgpf                  ; ZXSPRITE s,p[,f]
        pop de
        call spnum
        nextreg $51, SPR_PAGE
        push af
        call spent
        pop af
        push af
        call spsetp                 ; HL = its state
        pop af
        bit 0, (hl)
        jr z, .x                    ; hidden: it stays hidden
        ld de, -SP_ST
        add hl, de
        call spshow
.x:     nextreg $51, CORE_PAGE + 1
        ret
.pos:   call chrget                 ; (x,y)
        call frmnum
        call spcrdx
        ld (SPWK + SP_X), hl
        call chkcom
        call frmnum
        call spcrd
        ld (SPWK + SP_Y), hl
        call chkcls
        ld bc, $FFFF                ; B = picture, C = flags: not given
        jr z, .show
        call chkcom
        cp TK_GET
        jp z, .grab
        call spgpf                  ; ,p[,f]
.show:  pop de                      ; E = the sprite
        call spnum
        nextreg $51, SPR_PAGE
        push af
        call spent                  ; HL = its entry
        ld de, (SPWK + SP_X)
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        ld de, (SPWK + SP_Y)
        ld (hl), e
        inc hl
        ld (hl), d
        dec hl
        dec hl
        dec hl
        pop af
        push af
        call spsetp                 ; HL = its state
        set 0, (hl)                 ; shown
        ld de, -SP_ST
        add hl, de
        pop af
        call spshow
        nextreg $51, CORE_PAGE + 1
        ret
; ZXSPRITE s OFF: hide one sprite.
.off1:  call chrget
        call spnum
        nextreg $34, a
        nextreg $38, 0
        nextreg $51, SPR_PAGE
        call spent
        ld de, SP_ST
        add hl, de
        res 0, (hl)
        nextreg $51, CORE_PAGE + 1
        ret
; ZXSPRITE p,(x,y),GET: picture p from the screen being drawn on.
.grab:  call chrget                 ; past GET
        jp nz, snerr
        pop de                      ; E = the picture
        ld a, e
        cp 64
        jp nc, fcerr
        call glims                  ; the area must be on the screen
        push af
        ld a, (scmode)
        ld bc, -15
        cp 7
        jr nz, .xl
        ld c, -31 & $FF             ; (32 points across in PMODE 7)
.xl:    add hl, bc
        ld bc, (SPWK + SP_X)
        call spgcrd
        ld (xstore), bc
        pop af
        ld l, a
        ld h, 0
        ld bc, -15
        add hl, bc
        ld bc, (SPWK + SP_Y)
        call spgcrd
        ld (ystore), bc
        ld a, e
        ld bc, $303B                ; upload to picture E
        out (c), a
        ld a, (scmode)
        cp 6
        jr nc, .big
        ld a, (ystore)
        ld h, a
        ld a, (xstore)
        ld l, a
        ld b, 16
.row:   push bc
        push hl
        call p5map                  ; that row of the screen in slot 1
        ld bc, $105B                ; its 16 points to the pattern port
        otir
        pop hl
        pop bc
        inc h
        djnz .row
        jp p5unmp
.big:   call genadr                 ; PMODE 6 and 7: a point at a time
        ld b, 16
.brow:  push bc
        push hl
        push af
        ld b, 16
.bpt:   push af
        call p5get
        call spclr
        out ($5B), a
        pop af
        call ginx
        ld c, a
        ld a, (scmode)
        cp 7
        ld a, c
        call z, ginx                ; PMODE 7: every other point across, so
        djnz .bpt                   ; the sprite is the size it was drawn
        pop af
        pop hl
        pop bc
        inc l                       ; down a row
        djnz .brow
        ret

; BC = a sprite coordinate less SP_OFF; ?FC ERROR if it is negative or over
; HL. Preserves DE.
spgcrd: push hl
        ld h, b
        ld l, c
        ld bc, -SP_OFF
        add hl, bc
        jp nc, fcerr
        ld b, h
        ld c, l
        pop hl
        or a
        sbc hl, bc
        ret nc
        jp fcerr

; A = the sprite colour for colour A of the mode. PMODE 7's 9-15 become the
; standard colours they start as. Preserves the rest.
spclr:  push af
        ld a, (scmode)
        cp 7
        jr z, .p7
        pop af
        ret
.p7:    pop af
        cp 9
        ret c
        jp p7dflt

; "p[,f]" to the end of the statement: B = the picture, C = the flags (or
; $FF), checked.
spgpf:  call getbyt
        ld a, e
        cp 64
        jp nc, fcerr
        ld b, a
        ld c, $FF
        call chrgot
        ret z
        push bc
        call chkcom
        call getbyt
        pop bc
        jp nz, snerr
        ld a, e
        cp 32
        jp nc, fcerr
        ld c, a
        ret

; A = sprite E, else ?FC ERROR. Preserves BC.
spnum:  ld a, e
        cp 128
        jp nc, fcerr
        ret

; Set the picture B and flags C of sprite A's entry at HL, where given
; (B, C = $FF: not given). With no picture, a sprite that never had one
; gets its own number. HL = its state on return. Preserves AF, BC.
spsetp: push af
        ld de, SP_PAT
        add hl, de
        inc b
        jr z, .nop
        dec b
        ld (hl), b                  ; picture given
        inc hl
        inc hl
        set 1, (hl)
        dec hl
        dec hl
        jr .pat
.nop:   dec b
        inc hl                      ; not given: the one it has, or its own
        inc hl                      ; number if it never had one
        bit 1, (hl)
        dec hl
        dec hl
        jr nz, .pat
        and 63
        ld (hl), a
.pat:   inc hl                      ; the flags, if given
        inc c
        jr z, .nof
        dec c
        ld (hl), c
        jr .st
.nof:   dec c
.st:    inc hl
        pop af
        ret

; HL = the FAC as a sprite coordinate plus SP_OFF, else ?FC ERROR. From -32
; to 479, or from -64 to 959 across in PMODE 7.
spcrdx: ld a, (scmode)
        cp 7
        jr nz, spcrd
        call intcnv
        ld hl, SP_OFF
        add hl, de
        ld a, h
        cp 4
        jp nc, fcerr
        ret
spcrd:  call intcnv
        ld hl, 32
        add hl, de
        ld a, h
        cp 2
        jp nc, fcerr
        ld de, SP_OFF - 32
        add hl, de
        ret

; The size on show may have changed (L2GEO): put every sprite where it
; belongs in the new one.
sprefr: ld a, (l2geo)
        ld hl, spgeo
        cp (hl)
        ret z
        ld (hl), a
        nextreg $51, SPR_PAGE
        ld b, 128
.lp:    ld a, b
        dec a
        push bc
        push af
        call spent
        push hl
        ld de, SP_ST
        add hl, de
        bit 0, (hl)
        pop hl
        jr z, .no
        pop af
        push af
        call spshow
.no:    pop af
        pop bc
        djnz .lp
        nextreg $51, CORE_PAGE + 1
        ret

; Write the hardware attributes of sprite A from its entry at HL (slot 1
; holds SPR_PAGE).
spshow: nextreg $34, a
        ld e, (hl)
        inc hl
        ld d, (hl)                  ; DE = x + SP_OFF
        inc hl
        ld c, (hl)
        inc hl
        ld b, (hl)                  ; BC = y + SP_OFF
        inc hl
        push hl
        ex de, hl
        ld de, 32 - SP_OFF          ; the picture starts at 32,32 or 0,0
        ld a, (l2geo)
        or a
        jr z, .off
        ld e, -SP_OFF & $FF
.off:   cp 2
        jr nz, .chk
        add hl, de                  ; PMODE 7: two points to one
        sra h
        rr l
        jr .y
.chk:   ld a, l                     ; past the hardware's range (it was put
        sub 32                      ; there in PMODE 7): not shown
        ld a, h
        sbc a, 0
        cp 2
        jr nc, .hide
        add hl, de
.y:     ld a, l                     ; attribute 0: x, low 8 bits
        nextreg $35, a
        ld a, h
        ld h, b
        ld l, c
        ld c, a                     ; C bit 0 = x bit 8
        add hl, de
        ld a, l                     ; attribute 1: y, low 8 bits
        nextreg $36, a
        ld b, h                     ; B bit 0 = y bit 8
        pop hl
        ld d, (hl)                  ; D = the picture
        inc hl
        ld e, (hl)                  ; E = the flags
        ld a, c                     ; attribute 2: mirrors, turn, x bit 8
        and 1
        bit 0, e
        jr z, .m1
        or $08                      ; 1: mirror left-right
.m1:    bit 1, e
        jr z, .m2
        or $04                      ; 2: mirror up-down
.m2:    bit 2, e
        jr z, .m3
        or $02                      ; 4: turn a quarter
.m3:    nextreg $37, a
        ld a, d                     ; attribute 3: visible, 5 bytes, picture
        or $C0
        nextreg $38, a
        ld a, e                     ; attribute 4: 8-bit picture, the size
        rrca                        ; across and down, y bit 8
        rrca
        rrca
        and 3                       ; 0-3: 1, 2, 4 or 8 times
        ld l, a
        add a, a
        add a, a
        add a, l
        add a, a                    ; (size << 3) | (size << 1)
        ld l, a
        ld a, b
        and 1
        or l
        nextreg $39, a
        ret
.hide:  pop hl
        nextreg $38, 0
        ret

; ---- ZXHIT ------------------------------------------------------------------------
fn_zxhit:
        call parchk
        call intcnv                 ; DE = s
        ld a, d
        and e
        inc a
        jr nz, .one
        ld bc, $303B                ; ZXHIT(-1): the hardware's collision
        in a, (c)                   ; bit (reading clears it)
        ld de, 0
        and 1
        jp z, givabf
        dec de
        jp givabf
.one:   ld a, d
        or a
        jp nz, fcerr
        ld a, e
        cp 128
        jp nc, fcerr
        ld c, a                     ; C = s
        nextreg $51, SPR_PAGE
        call spent
        push hl
        pop ix                      ; IX = its entry
        ld de, $FFFF                ; DE = the answer: none yet
        bit 0, (ix + SP_ST)
        jr z, .done
        ld b, 0                     ; B = the sprite being tried
        ld iy, SPR_TAB
.try:   ld a, b
        cp c
        jr z, .next
        bit 0, (iy + SP_ST)
        jr z, .next
        call sphit2
        jr nc, .next
        ld e, b
        ld d, 0
        jr .done
.next:  push de
        ld de, SPR_LEN
        add iy, de
        pop de
        inc b
        bit 7, b
        jr z, .try
.done:  nextreg $51, CORE_PAGE + 1
        jp givabf

; Carry set if the boxes of the sprites at IX and IY overlap. Preserves BC,
; DE, IX, IY.
sphit2: push de
        push bc
        ld a, (ix + SP_FLG)
        call spsize
        push de
        ld a, (iy + SP_FLG)
        call spsize
        ld b, d
        ld c, e                     ; BC = IY's size
        pop de                      ; DE = IX's size
        inc ix
        inc ix
        inc iy
        inc iy
        call .axis                  ; down
        dec ix
        dec ix
        dec iy
        dec iy
        jr nc, .x
        ld a, (l2geo)               ; and across: in PMODE 7 a sprite covers
        cp 2                        ; twice as many points
        jr nz, .one
        sla c
        rl b
        sla e
        rl d
.one:   call .axis
.x:     pop bc
        pop de
        ret
; Carry if (IX) to (IX) + DE overlaps (IY) to (IY) + BC.
.axis:  ld l, (iy + 0)
        ld h, (iy + 1)
        add hl, bc
        push de
        ld e, (ix + 0)
        ld d, (ix + 1)
        or a
        sbc hl, de
        pop de
        jr c, .n
        jr z, .n
        ld l, (ix + 0)
        ld h, (ix + 1)
        add hl, de
        push bc
        ld c, (iy + 0)
        ld b, (iy + 1)
        or a
        sbc hl, bc
        pop bc
        jr c, .n
        jr z, .n
        scf
        ret
.n:     or a
        ret

; DE = the width of a sprite with flags A: 16, 32, 64 or 128.
spsize: rrca
        rrca
        rrca
        and 3
        ld de, 16
        ret z
.l:     sla e
        rl d
        dec a
        jr nz, .l
        ret
