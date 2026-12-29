; Next extension: the Copper, ZXCOPPER, and the Next's registers, ZXREG.
;
;   ZXCOPPER y,ZXPALETTE c,...  from line y down, a colour
;   ZXCOPPER y,ZXSCROLL (x,y)[,1]       ... the scrolling
;   ZXCOPPER y,ZXREG r,v                ... any register up to 127
;   ZXCOPPER (x,y),...          the same, starting part-way along line y
;   ZXCOPPER y OFF              take away what was set for line y
;   ZXCOPPER OFF                take away everything
;   ZXCOPPER "name"             have the changes in a .ZXC file instead of
;                               what was set
;   ZXREG r,v                   set Next register r to v
;   ZXREG(r)                    read it
;
; The Copper is a small processor that waits for places on the screen and
; writes registers there. The changes asked for are kept in COPTAB, in the
; order they come on the screen, and CPBUILD makes a Copper program of them.
; The frame interrupt then sends it to the Copper between two frames
; (COPISR, rt_dma.asm), so a change never shows part-way down.
;
; The program ends below the picture with the ordinary colours and
; scrolling, ready for the next frame. It runs only while a PMODE 5, 6 or 7
; screen is on show. It selects colours through the same registers as
; ZXPALETTE, which therefore waits for the end of the frame while it runs.
;
; Line 0 here is the top of the 320x256 display (NextREG $64), so the
; 256x192 picture starts at line 32.

; In page SPR_PAGE, in slot 1:
COPTAB          EQU $2900           ; the changes, 8 bytes each:
CP_Y            EQU 0               ; line
CP_X            EQU 1               ; points across / 8
CP_TYP          EQU 2               ; CPT_... below
CP_ID           EQU 3               ; colour or register
CP_VAL          EQU 4               ; its value; or x and y, two bytes each
COPMAX          EQU (COPBUF - COPTAB) / 8
COPEND          EQU COPBUF + 2046   ; the last instruction there is room for

CPTOP           EQU $2700           ; a bit for each colour (then the picture's
                                    ; and the tiles' scrolling, a byte each)
                                    ; the program sets for line 0
CPOLD           EQU CPTOP + CPBITS  ; and that the one before it did
CPBITS          EQU 32 + 2
CPFAKE          EQU CPOLD + CPBITS  ; an entry for .BASE

CPT_COL         EQU 0               ; a colour of PMODE 5 and 6
CPT_COL7        EQU 1               ; or PMODE 7
CPT_PIC         EQU 2               ; the picture's scrolling
CPT_TIL         EQU 3               ; the tiles'
CPT_REG         EQU 4               ; a register

CPNEW           EQU rlbuf           ; the change being read (free between
                                    ; statements)
CPSEEN          EQU rlbuf + 8       ; a bit for each colour put back

st_zxcopper:
        call chrgot
        cp TK_OFF
        jr nz, .pos
        call chrget                 ; ZXCOPPER OFF
        call cpoff
        jp laycfg
.pos:   cp '('
        ld l, 0
        jr nz, .line
        call chkopn                 ; (x,y)
        call evladr
        push de
        call chkcom
        call getbyt
        call chkcls
        FAR glims
        pop bc
        or a
        sbc hl, bc
        jp c, fcerr
        ld l, c                     ; x / 8, 0-79
        ld h, b
        ld b, 3
.x8:    srl h
        rr l
        djnz .x8
        push hl
        jr .y
.line:  push hl
        call frmevl
        ld a, (valtyp)
        or a
        jp nz, .file
        call conint
        cp TK_OFF
        jp z, cpdel
.y:     FAR glims
        cp e
        jp c, fcerr
        pop hl
        ld d, l
        ld (CPNEW), de              ; (y, x)
        call chkcom
        cp TK_ZXPALETTE
        jr z, .pal
        cp TK_ZXSCROLL
        jr z, .scr
        cp $FF
        jp nz, snerr
        call chrget
        cp FN_ZXREG
        jp nz, snerr
        call chrget                 ; ZXREG r,v
        call regarg
        bit 7, c
        jp nz, fcerr                ; (the Copper can't reach those)
        ld b, c
        ld c, CPT_REG
        ld d, 0
        jr .set
.pal:   call chrget                 ; ZXPALETTE c[...]
        jp z, snerr
        call palarg
        ld b, c
        ld d, e
        ld e, l
        ld a, (scmode)
        cp 7
        ld c, CPT_COL
        jr nz, .set
        ld c, CPT_COL7
        jr .set
.scr:   call chrget                 ; ZXSCROLL (x,y)[,1]
        call scarg
        jp nz, snerr
        ld (CPNEW + CP_VAL + 2), bc
        ld b, 0
        ld c, CPT_PIC
        or a
        jr z, .set
        ld c, CPT_TIL
.set:   ld (CPNEW + CP_TYP), bc
        ld (CPNEW + CP_VAL), de
        call cpfind
        call z, cpquik              ; there is one already: just a new value?
        ret c
        call cpins
        call cprun
        ret nc
        ld a, (CPNEW)               ; too much: without the new one, then
        ld e, a
        call cpfind
        call cpdel1
        call cprebs
        jp omerr
.file:  pop hl
        FARJP cpload                ; (ext_zxfile.asm)

; Make the program, if only to see that it fits, and run it if a screen it is
; for is on show. Carry set if it didn't fit.
cprun:  ld a, (p5shwn)
        or a
        ld a, (scmode)
        jr z, .bld
        ld a, (dspmode)
        ld (copmod), a
.bld:   call cpbuild
        ret c
        ld a, (copmod)
        ld (copdty), a
        ret

; ---- ZXCOPPER "name" ---------------------------------------------------------
; CPLOAD (ext_zxfile.asm) reads the file and calls these. The Copper goes on
; with its old program until the new one is made.

; Start the table again, for the file's changes.
cpfnew: ld hl, 0
        ld (copn), hl
        ret

; Put CPNEW in it, if it is right: carry set if it isn't.
cpfadd: call cpfchk
        ret c
        call cpins
        or a
        ret

; Is the change in CPNEW, from a file, one that ZXCOPPER could have made in this
; mode? Carry set if not.
cpfchk: ld de, (CPNEW)              ; D = x / 8, E = y
        FAR glims
        cp e
        ret c
        ld b, 3
.x8:    srl h
        rr l
        djnz .x8
        ld a, l
        cp d
        ret c
        ld a, (CPNEW + CP_ID)
        ld c, a
        ld a, (CPNEW + CP_TYP)
        cp CPT_REG
        jr z, .reg
        jr nc, .bad
        cp CPT_PIC
        ret nc
        ld b, a                     ; a colour, of this mode?
        ld a, (scmode)
        cp 7
        ld a, CPT_COL
        jr nz, .col
        inc a
.col:   cp b
        jr nz, .bad
        or a
        jr z, .val
        ld a, c
        cp 16
        ccf
        ret c
.val:   ld hl, (CPNEW + CP_VAL)
        ld a, h
        cp 2
        ccf
        ret c
        call palfix
        ld a, l
        ld (CPNEW + CP_VAL), a
        or a
        ret
.reg:   bit 7, c
        jp z, regok
.bad:   scf
        ret

; Run what is in it now.
cpfend: ld hl, (copn)
        ld a, h
        or l
        jr z, .none
        call cprun
        ret nc
        call .none
        jp omerr
.none:  call cpoff
        jp laycfg

; ZXCOPPER y OFF: E = y. (x is on the stack.)
cpdel:  pop hl
        call chrget
        jp nz, snerr
        nextreg $51, SPR_PAGE
        ld hl, COPTAB
        ld bc, (copn)
.lp:    ld a, b
        or c
        jr z, .end
        dec bc
        ld a, (hl)
        cp e
        jr nz, .nx
        push bc
        push de
        call cpdel1
        pop de
        pop bc
        jr .lp                      ; (the next one is here now)
.nx:    ld a, 8
        add hl, a
        jr .lp
.end:   call p5unmp
        ld hl, (copn)
        ld a, h
        or l
        jp nz, cprebs
        call cpstop
        jp laycfg

; ---- the table -------------------------------------------------------------------
; Take the entry at HL out, the ones after it down by one. Preserves HL. Slot
; 1 has SPR_PAGE before and after.
cpdel1: nextreg $51, SPR_PAGE
        push hl
        ex de, hl
        call cpend                  ; HL = the end
        ld bc, -8
        add hl, bc
        or a
        sbc hl, de
        ld b, h
        ld c, l                     ; BC = bytes after it
        ld hl, 8
        add hl, de
        ld a, b
        or c
        jr z, .none
        ldir
.none:  ld hl, (copn)
        dec hl
        ld (copn), hl
        pop hl
        ret

; HL = the end of the table. Preserves BC, DE.
cpend:  ld hl, (copn)
        add hl, hl
        add hl, hl
        add hl, hl
        ld a, h
        add a, COPTAB >> 8
        ld h, a
        ret

; Find CPNEW's place. Z: HL = the entry for the same place and target.
; NZ: HL = where to put it, after everything up to the same place.
cpfind: nextreg $51, SPR_PAGE
        ld hl, COPTAB
        ld bc, (copn)
.lp:    ld a, b
        or c
        jr z, .no
        dec bc
        ld a, (CPNEW + CP_Y)
        cp (hl)
        jr c, .no
        jr nz, .nx
        inc hl
        ld a, (CPNEW + CP_X)
        cp (hl)
        dec hl
        jr c, .no
        jr nz, .nx
        push hl
        inc hl
        inc hl
        ld a, (CPNEW + CP_TYP)
        cp (hl)
        jr nz, .diff
        inc hl
        ld a, (CPNEW + CP_ID)
        cp (hl)
.diff:  pop hl
        ret z
.nx:    ld a, 8
        add hl, a
        jr .lp
.no:    or 1
        ret

; Put CPNEW in the table.
cpins:  call cpfind
        jr z, .put
        push hl
        ld hl, (copn)
        ld de, COPMAX
        or a
        sbc hl, de
        jp nc, omerr
        call cpend
        pop de                      ; DE = its place
        push de
        push hl
        or a
        sbc hl, de
        ld b, h
        ld c, l                     ; BC = bytes to move up
        pop hl
        ld a, b
        or c
        jr z, .none
        ld d, h
        ld e, l
        dec hl
        ld a, 7
        add de, a
        lddr
.none:  ld hl, (copn)
        inc hl
        ld (copn), hl
        pop hl
.put:   ex de, hl
        ld hl, CPNEW
        ld bc, 8
        ldir
        jp p5unmp

; ---- running it --------------------------------------------------------------------
; A PMODE 5 to 7 screen is on show now (DSPMODE): run what there is.
cpsync: ld hl, (copn)
        ld a, h
        or l
        ret z
        ld a, (dspmode)
        ld hl, copmod
        cp (hl)
        ret z                       ; it is running
        ld (hl), a
; Something the program starts from has changed: make it again, if it is
; running.
cprebs: ld a, (copmod)
        or a
        ret z
        call cpbuild
        ld a, 1
        ld (copdty), a
        ret

; The same when only the scrolling of the picture (A = 0) or the tiles has changed:
; not if the program has nothing to do with it.
cpscrl: add a, CPT_PIC
        ld c, a
        ld a, (copmod)
        or a
        ret z
        ld a, (copn + 1)
        or a
        jr nz, cprebs
        nextreg $51, SPR_PAGE
        ld hl, CPOLD + 32 - CPT_PIC
        ld a, c
        add hl, a
        ld a, (hl)
        or a
        jr nz, cprebs
        ld a, (copn)
        ld b, a
        ld hl, COPTAB + CP_TYP
.lp:    ld a, (hl)
        cp c
        jr z, cprebs
        ld a, 8
        add hl, a
        djnz .lp
        jp p5unmp

; Forget all the changes.
cpoff:  ld hl, 0
        ld (copn), hl
; Stop the Copper, if it is running, and put back the colours it may have
; changed. (LAYCFG puts back the scrolling.)
cpstop: ld a, (copmod)
        or a
        ret z
        di
        xor a
        ld (copmod), a
        ld (copdty), a
        nextreg $62, a
        ei
        jp palrst

; ---- a new value -----------------------------------------------------------------
; CPNEW is for the same as the entry at HL. If the program is running and as
; many instructions do for it, only change those: carry set. Slot 1 has
; SPR_PAGE.
cpquik: ld a, (p5shwn)
        or a
        ret z
        ld a, (dspmode)
        ld c, a
        ld a, (copmod)
        cp c
        jp nz, .not
        ld a, (cpmode)              ; the program last made is for it
        cp c
        jp nz, .not
        ld a, (cpfull)
        or a
        ret nz
        push ix
        push iy
        push hl
        ld ix, CPNEW
        call cpsize
        pop ix                      ; IX = the entry
        jp z, .no
        ld b, a
        call cpsize
        cp b
        jp nz, .no
        ld a, (CPNEW + CP_X)        ; in PMODE 6 and 7 a few places along a line
        or a                        ; are the same to the Copper
        jr z, .x
        ld a, c
        cp 6
        ld a, (CPNEW + CP_X)
        jr c, .x
        jr z, .six
        rra
        jp c, .no
.six:   cp 4
        jp c, .no
.x:     call cpwhen                 ; DE = its wait
        ld hl, (cptp)
        jr c, .at
        ld hl, COPBUF
.find:  ld a, (hl)
        inc hl
        cp d
        jr nz, .nx
        ld a, (hl)
        cp e
        jr z, .got
.nx:    inc a
        jr z, .no                   ; (it is always there)
        inc hl
        jr .find
.got:   inc hl
.at:    push ix                     ; after it, what comes first in the table
        ld de, -8
.bk:    ld a, ixl
        cp COPTAB & $FF
        jr nz, .prev
        ld a, ixh
        cp COPTAB >> 8
        jr z, .top
.prev:  add ix, de
        ld bc, (CPNEW)
        ld a, (ix + CP_Y)
        cp c
        jr nz, .top
        ld a, (ix + CP_X)
        cp b
        jr nz, .top
        call cpsize
        add a, a
        add hl, a
        jr .bk
.top:   pop de                      ; DE = the entry again
        push hl
        pop iy
        push de
        pop ix
        ld hl, CPNEW
        ld bc, 8
        ldir
        xor a
        ld (copdty), a
        call cpent
        ld a, (copmod)
        ld (copdty), a
        call p5unmp
        pop iy
        pop ix
        scf
        ret
.no:    pop iy
        pop ix
.not:   or a
        ret

; A = the instructions for the entry at IX, after the wait. Z: none, as it is for
; another mode. Preserves the rest.
cpsize: ld a, (ix + CP_TYP)
        cp CPT_REG
        jr z, .one
        cp CPT_TIL
        jr z, .three
        cp CPT_PIC
        jr z, .pic
        push bc
        ld b, a
        ld a, (cpmode)
        cp 7
        ld a, b
        pop bc
        jr z, .p7
        xor CPT_COL7
.p7:    or a                        ; (1: a colour of this mode)
        ret z
        ld a, (ix + CP_VAL)
        and 3
        jr z, .z
        ld a, 1
.z:     cp (ix + CP_VAL + 1)
        jr nz, .three
.two:   ld a, 2
        or a
        ret
.pic:   ld a, (l2geo)
        or a
        jr z, .two
.three: ld a, 3
        or a
        ret
.one:   ld a, 1
        or a
        ret

; ---- making the program ----------------------------------------------------------------
; For mode A: from COPTAB to COPBUF, COPLEN bytes. Carry set if it didn't fit
; (what did is a good program all the same).
cpbuild:
        ld (cpmode), a
        push ix
        push iy
        xor a
        ld (copdty), a              ; (not while it is being changed)
        ld (cpfull), a
        ld h, a
        ld l, a
        ld (cplast), hl
        ld hl, CPSEEN
        ld b, CPBITS
.clr:   ld (hl), a
        inc hl
        djnz .clr
        nextreg $51, SPR_PAGE
        ld hl, cptook               ; what the program running now set for line
        ld a, (hl)                  ; 0. (The last one made may never have run:
        ld (hl), 0                  ; then add to what the one before it set.)
        sub 1
        sbc a, a
        ld c, a
        ld hl, CPOLD
        ld de, CPTOP
        ld b, CPBITS
.old:   ld a, (hl)
        and c
        ex de, hl
        or (hl)
        ld (hl), 0
        ex de, hl
        ld (hl), a
        inc hl
        inc de
        djnz .old
        ld iy, COPBUF
        ld hl, .chg                 ; the changes, down the screen
        call .each
        ld de, $8000 | 256          ; below the picture, what the next frame
        call cpemit                 ; starts with
        ld hl, .base
        call .each
        ld (cptp), iy
        ld hl, .top
        call .each
        call .rest
        ld (iy + 0), $FF            ; wait for ever
        ld (iy + 1), $FF
        push iy
        pop hl
        ld de, 2 - COPBUF
        add hl, de
        ld (coplen), hl
        call p5unmp
        pop iy
        pop ix
        ld a, (cpfull)
        rra
        ret

; Do HL for each entry at IX that has to do with this mode.
.each:  ld (.do + 1), hl
        ld ix, COPTAB
        ld bc, (copn)
.lp:    ld a, b
        or c
        ret z
        dec bc
        push bc
        ld a, (cpmode)
        cp 7
        ld a, CPT_COL               ; the other modes' colours don't count
        jr z, .p7
        inc a
.p7:    cp (ix + CP_TYP)
.do:    call nz, 0
        ld bc, 8
        add ix, bc
        pop bc
        jr .lp

.chg:   call cpwhen                 ; DE = the wait
        ret c                       ; (before the first line)
        ld hl, (cplast)
        or a
        sbc hl, de
        jp z, cpent
        ld (cplast), de
        call cpemit
        jp cpent
; A change for line 0 is made here, for the next frame, and is still there when
; another program takes over.
.top:   call cpwhen
        ret nc
        ld a, (ix + CP_TYP)
        cp CPT_REG
        ld hl, CPTOP
        call nz, cpbit
        jp cpent

; So put back what the program before this one set there and this one has
; nothing to do with. If there is no room, that is not an error.
.rest:  ld a, (cpfull)
        push af
        ld ix, CPFAKE
        ld (ix + CP_TYP), CPT_COL
        ld a, (cpmode)
        cp 7
        ld hl, CPOLD
        ld de, 32 << 8              ; D = bytes of colours, E = the colour
        jr nz, .r
        ld d, 16 / 8
.r:     ld a, (hl)
        or a
        jr nz, .some
        ld a, 8                     ; (mostly there are none)
        add a, e
        ld e, a
        jr .rn
.some:  ld b, 8
.rb:    ld (ix + CP_ID), e
        push hl
        push de
        call .put
        pop de
        pop hl
        inc e
        djnz .rb
.rn:    inc hl
        dec d
        jr nz, .r
        ld (ix + CP_TYP), CPT_PIC
        call .put
        ld (ix + CP_TYP), CPT_TIL
        call .put
        pop af
        ld (cpfull), a
        ret
.put:   push bc
        ld hl, CPOLD
        call cptst
        call nz, .base
        pop bc
        ret

; What the entry's target is without the Copper, once for each target.
.base:  ld a, (ix + CP_TYP)
        cp CPT_REG
        ret z                       ; (not known: up to the program)
        ld hl, CPSEEN
        call cpbit
        ret nz                      ; done already
        ld a, (ix + CP_TYP)
        cp CPT_PIC
        jr nc, .scr
        ld a, (ix + CP_ID)
        call palptr                 ; HL = its value
        ld e, (hl)
        inc hl
        ld d, (hl)
        jr cpcol
.scr:   jr nz, .til
        ld de, (psx)
        ld bc, (psy)
        jp cppic
.til:   ld de, (tsx)
        ld bc, (tsy)
        jp cptil

; Set the bit for the entry at IX (not a register) in the ones at HL. NZ if it
; was set already.
cpbit:  call cptst
        ret nz
        ld a, b
        or (hl)
        ld (hl), a
        xor a
        ret
; Test it: HL = the byte it is in, B = the bit. Preserves DE.
cptst:  ld a, (ix + CP_TYP)
        cp CPT_PIC
        jr c, .col
        add a, 32 - CPT_PIC
        add hl, a
        ld b, 1
        jr .bit
.col:   ld a, (ix + CP_ID)
        ld b, a
        rrca
        rrca
        rrca
        and $1F
        add hl, a
        ld a, b
        and 7
        ld b, a
        inc b
        ld a, $80
.sh:    rlca
        djnz .sh
        ld b, a
.bit:   ld a, b
        and (hl)
        ret

; The instructions for the entry at IX.
cpent:  ld e, (ix + CP_VAL)
        ld d, (ix + CP_VAL + 1)
        ld a, (ix + CP_TYP)
        cp CPT_PIC
        jr c, cpcol
        ld c, (ix + CP_VAL + 2)
        ld b, (ix + CP_VAL + 3)
        jr z, cppic
        cp CPT_TIL
        jr z, cptil
        ld d, (ix + CP_ID)          ; a register
        jr cpemit

; Colour (IX + CP_ID) = E (RRRGGGBB) and D (the last bit of blue).
cpcol:  push de
        ld e, (ix + CP_ID)
        ld a, (cpmode)
        cp 7
        jr nz, .p5
        ld a, e
        add a, P7OFF * 16
        ld e, a
.p5:    ld d, $40
        call cpemit
        pop de
        ld a, e                     ; one write does if the last bit is what
        and 3                       ; the hardware makes it by itself
        jr z, .z
        ld a, 1
.z:     cp d
        ld a, d
        ld d, $41
        jr z, cpemit
        ld d, $44
        call cpemit
        ld e, a
        jr cpemit

; The picture's scrolling: DE, BC = x, y.
cppic:  call picreg
        ld c, a
        ld d, $16
        ld e, l
        call cpemit
        ld a, (l2geo)
        or a
        jr z, .y
        ld d, $71
        ld e, h
        call cpemit
.y:     ld d, $17
        ld e, c
        jr cpemit
; The tiles'.
cptil:  call tilreg
        ld c, a
        ld d, $2F
        ld e, h
        call cpemit
        ld d, $30
        ld e, l
        call cpemit
        ld d, $31
        ld e, c
; Add instruction DE. Preserves all but the flags.
cpemit: push hl
        push iy
        pop hl
        push de
        ld de, COPEND
        or a
        sbc hl, de
        pop de
        pop hl
        jr z, .full
        ld (iy + 0), d
        ld (iy + 1), e
        inc iy
        inc iy
        ret
.full:  push hl
        ld hl, cpfull
        ld (hl), 1
        pop hl
        ret

; DE = the WAIT for the entry at IX. A change at the start of a line is made
; in the border at the end of the line before. Carry set if that is before
; line 0: it goes at the end of the program instead. In PMODE 6 and 7 the
; first 32 points are on the end of the line before as well, too near the
; end of it to wait for, so they count as the start.
cpwhen: ld a, (ix + CP_X)
        ld l, (ix + CP_Y)
        ld h, 0
        ld c, a
        ld a, (cpmode)
        cp 6
        ld a, c
        jr c, .p5
        jr z, .p6
        srl a                       ; PMODE 7: 16 points to 8 of the hardware's
.p6:    sub 4
        jr nc, .in
        ld a, h
        or l
        scf
        ret z
.start: dec hl
        ld a, 38
        jr .in
.p5:    ld de, 32
        add hl, de
        or a
        jr z, .start
.in:    add a, a                    ; 1HHHHHHV VVVVVVVV
        or h
        or $80
        ld d, a
        ld e, l
        or a
        ret

; ---- ZXREG ------------------------------------------------------------------------------
st_zxreg:
        call regarg
        ld a, c
        ld bc, $243B
        di
        out (c), a
        inc b
        out (c), e
        ei
        ret

; "r,v" to the end of the statement: C = r, E = v. ?FC ERROR for the
; registers that would stop D32BASIC working: the memory map, reset and
; machine type, and interrupts.
regarg: call getbyt
        push de
        call chkcom
        call getbyt
        jp nz, snerr
        pop bc
        call regok
        ret nc
        jp fcerr
; Carry set if register C is one of those. Preserves BC, E.
regok:  ld hl, .tab
.lp:    ld a, (hl)                  ; the first of a range, how many
        inc hl
        or a
        ret z
        ld d, a
        ld a, c
        sub d
        cp (hl)
        inc hl
        jr nc, .lp
        ret
.tab:   db $02, 3                   ; reset, machine type, ROM mapping
        db $10, 1                   ; core and board
        db $20, 1                   ; interrupts
        db $22, 2
        db $50, 8                   ; MMU
        db $8C, 1                   ; alternate ROM
        db $8E, 2                   ; paging
        db $B8, 4                   ; divMMC entry points
        db $C0, $20                 ; interrupts, I/O traps
        db 0

fn_zxreg:
        call parchk
        call conint
        ld bc, $243B
        di
        out (c), e
        inc b
        in e, (c)
        ei
        jp sngflt
