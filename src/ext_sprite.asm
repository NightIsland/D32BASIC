; Next extension: hardware sprites, ZXSPRITE and ZXHIT.
;
;   ZXSPRITE p,(x,y),GET        picture p (0-63) from the 16x16 points at x,y
;                               on the PMODE 5, 6 or 7 screen being drawn on
;   ZXSPRITE s,(x,y)[,p[,f[,b]]]    show sprite s (0-127) at x,y, with picture
;                               p, flags f (1 mirror left-right, 2 mirror
;                               up-down, 4 turn a quarter, 8 double size,
;                               16 four times size) and its colours moved on by
;                               b blocks of 16 (0-15)
;   ZXSPRITE s,p[,f[,b]]        change all but its place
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

SPR_PAGE        EQU 45              ; (palettes, tiles and the Copper use it too)
SPR_TAB         EQU $2000           ; 128 entries of SPR_LEN bytes
SPR_LEN         EQU 8
SP_X            EQU 0               ; x + SP_OFF, 0-1023
SP_Y            EQU 2               ; y + SP_OFF, 32-543
SP_PAT          EQU 4               ; picture
SP_FLG          EQU 5               ; flags as given
SP_ST           EQU 6               ; bit 0 shown, bit 1 picture given
SP_BLK          EQU 7               ; blocks its colours are moved on by
SP_OFF          EQU 64              ; (so they are never negative)

; ---- set-up and hiding ----------------------------------------------------------
; At power-on (LAYCFG turns the sprites on, ext_tile.asm): colour 0
; see-through, none shown, every picture blank.
spinit: nextreg $4B, 0              ; colour 0 is see-through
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
; What is asked for, as an entry of the table. Picture, flags and blocks are $FF
; if they weren't given. (Free between statements.)
SPWK            EQU rlbuf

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
        call spgpf                  ; ZXSPRITE s,p[,f[,b]]
        pop de
        ld c, 0
        jp spdo
.pos:   call chrget                 ; (x,y)
        call frmnum
        call intcnv
        call spcrdx
        push hl
        call chkcom
        call frmnum
        call intcnv
        call spcrd
        ld (SPWK + SP_Y), hl
        pop hl
        ld (SPWK + SP_X), hl
        call chkcls
        jr nz, .more
        call spnone
        jr .show
.more:  call chkcom
        cp TK_GET
        jp z, .grab
        ld hl, (SPWK + SP_X)
        push hl
        ld hl, (SPWK + SP_Y)
        push hl
        call spgpf                  ; ,p[,f[,b]]
        pop hl
        ld (SPWK + SP_Y), hl
        pop hl
        ld (SPWK + SP_X), hl
.show:  pop de                      ; E = the sprite
        ld c, 1
        jr spdo
; ZXSPRITE s OFF: hide one sprite.
.off1:  call chrget
spoff1: call spnum
        nextreg $34, a
        nextreg $38, 0
        nextreg $51, SPR_PAGE
        call spent
        ld de, SP_ST
        add hl, de
        res 0, (hl)
        nextreg $51, CORE_PAGE + 1
        ret

; Do what SPWK says to sprite E. C = 1 if it says where, else 0.
spdo:   call spnum
        ld b, a                     ; B = the sprite
        nextreg $51, SPR_PAGE
        call spent                  ; HL = its entry
        push hl
        bit 0, c
        ld de, SPWK
        jr z, .stay
        push bc
        ex de, hl
        ldi
        ldi
        ldi
        ldi
        ex de, hl
        pop bc
        jr .pic
.stay:  add hl, 4
.pic:   pop de
        push de
        ld a, e
        add a, SP_ST
        ld e, a                     ; DE = its state
        ld a, (de)
        or c                        ; shown now, if it has a place
        ld c, a
        ld a, (SPWK + SP_PAT)
        cp $FF
        jr z, .nop
        ld (hl), a                  ; the picture is given
        set 1, c
        jr .flg
.nop:   bit 1, c                    ; not given: the one it has, or its own
        jr nz, .flg                 ; number if it never had one
        ld a, b
        and 63
        ld (hl), a
.flg:   inc hl
        ld a, (SPWK + SP_FLG)
        cp $FF
        jr z, .nof
        ld (hl), a
.nof:   inc hl
        ld (hl), c
        inc hl
        ld a, (SPWK + SP_BLK)
        cp $FF
        jr z, .nob
        ld (hl), a
.nob:   pop hl
        ld a, b
        bit 0, c
        call nz, spshow             ; (hidden: it stays hidden)
        nextreg $51, CORE_PAGE + 1
        ret

; From converted code: the numbers are in ZXARG, and ZXFORM says which there are
; besides s: 1 x and y, 2 p, 4 f, 8 b, 16 OFF.
zxspr:  ld hl, zxform
        ld c, (hl)
        ld hl, zxarg
        call zxbyt
        ld b, a                     ; B = s
        ld e, a
        bit 4, c
        jp nz, spoff1
        bit 0, c
        jr z, .nop
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        push hl
        call spcrdx
        ld (SPWK + SP_X), hl
        pop hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        push hl
        call spcrd
        ld (SPWK + SP_Y), hl
        pop hl
.nop:   call spnone
        bit 1, c
        jr z, .go
        ld d, 64
        call zxbytd
        ld (SPWK + SP_PAT), a
        bit 2, c
        jr z, .go
        ld d, 32
        call zxbytd
        ld (SPWK + SP_FLG), a
        bit 3, c
        jr z, .go
        ld d, 16
        call zxbytd
        ld (SPWK + SP_BLK), a
.go:    ld e, b
        ld a, c
        and 1
        ld c, a
        jp spdo

; A = the next number at HL, ?FC ERROR unless it is under D. Preserves BC, DE.
zxbytd: call zxbyt
        cp d
        ret c
        jp fcerr

; No picture, flags or blocks given. Preserves BC, DE, HL.
spnone: ld a, $FF
        ld (SPWK + SP_PAT), a
        ld (SPWK + SP_FLG), a
        ld (SPWK + SP_BLK), a
        ret

st_zxsprite.grab:
; ZXSPRITE p,(x,y),GET: picture p from the screen being drawn on.
        call chrget                 ; past GET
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
        FARJP p7dflt

; "p[,f[,b]]" to the end of the statement, to SPWK, checked.
spgpf:  call getbyt
        push af
        ld a, e
        cp 64
        jp nc, fcerr
        pop af
        push de
        ld de, $FFFF                ; E = f, D = b
        jr z, .end
        push de
        call chkcom
        call getbyt
        push af
        ld a, e
        cp 32
        jp nc, fcerr
        pop af
        pop bc
        ld d, $FF
        jr z, .end
        push de
        call chkcom
        call getbyt
        jp nz, snerr
        ld a, e
        cp 16
        jp nc, fcerr
        pop de
        ld d, a
.end:   ld a, e
        ld (SPWK + SP_FLG), a
        ld a, d
        ld (SPWK + SP_BLK), a
        pop de
        ld a, e
        ld (SPWK + SP_PAT), a
        ret

; A = sprite E, else ?FC ERROR. Preserves BC.
spnum:  ld a, e
        cp 128
        jp nc, fcerr
        ret

; HL = DE as a sprite coordinate plus SP_OFF, else ?FC ERROR. From -32
; to 479, or from -64 to 959 across in PMODE 7.
spcrdx: ld a, (scmode)
        cp 7
        jr nz, spcrd
        ld hl, SP_OFF
        add hl, de
        ld a, h
        cp 4
        jp nc, fcerr
        ret
spcrd:  ld hl, 32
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
.m3:    ld c, a
        inc hl                      ; and the blocks
        inc hl
        ld a, (hl)
        swapnib
        or c
        nextreg $37, a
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
        call spnum
        nextreg $51, SPR_PAGE
        call sphit
        nextreg $51, CORE_PAGE + 1
        jp givabf

; DE = the lowest sprite whose box overlaps sprite A's, or -1.
;
; A box from P, N points long, overlaps one from Q, M points long, if P - Q + N - 1
; is 0 to N + M - 2, so one unsigned comparison does for each direction. N and M
; are nearly always 16.
sphit:  ld c, a                     ; C = s
        call spent
        push hl
        pop ix                      ; IX = its entry
        ld de, -1
        bit 0, (ix + SP_ST)
        ret z
        ld a, (ix + SP_FLG)
        call spsize
        ld (HTSIZ), de
        ld b, 128
        ld hl, SPR_TAB + SP_ST
        ld de, SPR_LEN
.lp:    bit 0, (hl)
        jr nz, .shown
.nx:    add hl, de
        djnz .lp
        ld de, -1
        ret
.shown: ld a, 128
        sub b
        cp c
        jr z, .nx                   ; itself
        push bc
        push hl
        dec l                       ; (entries don't cross 256 bytes)
        ld a, (hl)                  ; its flags
        and $18
        ld de, 16
        jr z, .s16
        ld a, (hl)
        call spsize
.s16:   push de                     ; [M]
        dec l
        dec l
        ld b, (hl)
        dec l
        ld c, (hl)                  ; BC = its y
        dec l
        push hl                     ; [M, its x + 1]
        ld l, (ix + SP_Y)
        ld h, (ix + SP_Y + 1)
        or 1                        ; (NZ: a point down is a point)
        call .axis
        pop hl
        pop de
        jr nc, .no
        ld b, (hl)
        dec l
        ld c, (hl)                  ; BC = its x
        ld l, (ix + SP_X)
        ld h, (ix + SP_X + 1)
        ld a, (l2geo)               ; in PMODE 7 a sprite covers twice as many
        cp 2                        ; points across
        push de
        call .axis
        pop de
.no:    pop hl
        pop bc
        ld de, SPR_LEN
        jr nc, .nx
        ld a, 128
        sub b
        ld e, a
        ld d, 0
        ret

; Carry if HL to HL + (HTSIZ) overlaps BC to BC + DE, both twice as long if Z is
; set.
.axis:  push bc
        ld bc, (HTSIZ)
        jr nz, .single
        sla c
        rl b
        sla e
        rl d
.single:
        add hl, bc
        dec hl                      ; P + N - 1
        ex de, hl
        add hl, bc
        dec hl                      ; N + M - 1
        ex de, hl
        pop bc
        or a
        sbc hl, bc                  ; - Q
        jr c, .before
        sbc hl, de
        ret
.before:
        or a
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

HTSIZ           EQU rlbuf + 8       ; (ZXHIT may be in a ZXSPRITE's brackets)
