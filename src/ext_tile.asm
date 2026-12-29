; Next extension: the tile layer, ZXTILE and ZXMAP; ZXSCROLL; and how the
; picture, tiles and sprites are layered.
;
;   ZXTILE t,(x,y),GET          tile picture t (0-175) from the 8x8 points at
;                               x,y on the PMODE 5, 6 or 7 screen drawn on
;   ZXTILE (x,y),t[,f[,b]]      put tile t in cell x,y, with flags f (1 mirror
;                               left-right, 2 mirror up-down, 4 turn a quarter)
;                               and colours from block b (0-15)
;   ZXTILE (x1,y1)-(x2,y2),t[,f[,b]]    fill a box of cells
;   ZXTILE (x,y),a$[,f[,b]]     a row of tiles, one for each character
;   ZXTILE (x1,y1)-(x2,y2),a$[,f[,b]]   the same along the rows of a box, so a
;                               box one cell wide is a column
;   ZXTILE ON[,n]               show the tiles: n is 0 behind the picture, 1
;                               between it and the sprites, 2 over both
;   ZXTILE OFF                  hide them
;   ZXMAP(x,y)                  the tile in a cell
;   ZXSCROLL (x,y)[,1]          the point of the picture, or of the tiles, to
;                               have at the top left corner
;
; The map is 40x32 cells and cell 0,0 is at the picture's top left corner, so
; in the 256x192 modes 32x24 cells show. The hardware reads the map and the
; tiles from bank 5 only, so they have its upper half, page 11: first the
; map, two bytes a cell (the tile; the block and flags), then the tiles, 32
; bytes each, two points a byte. A point is one of 16 colours, the first of
; them see-through, and a cell's block says which 16 of PMODE 5's 256. A
; tile keeps the block its picture was drawn in, for ZXTILE without b.
; The page is reached through slot 1. The wide text (ext_width.asm) needs the
; same place, so whichever isn't showing waits in PG_TILES2.

TIL_MAX         EQU 176
TIL_MAP         EQU $2000           ; in slot 1
TIL_PIC         EQU TIL_MAP + 40 * 32 * 2
TIL_BLK         EQU $2800           ; in page SPR_PAGE: each tile's block
        ASSERT TIL_PIC + TIL_MAX * 32 = $4000

; At power-on: no map, no tiles.
tlinit: call tlmap
        ld hl, $2000
        ld bc, $2000
        xor a
        call filrun
        nextreg $51, SPR_PAGE
        ld hl, CPTOP                ; (the Copper's notes are before it)
        ld bc, TIL_BLK + TIL_MAX - CPTOP
        xor a
        call filrun
        call p5unmp
        nextreg $6E, $20            ; where the map is in bank 5
        nextreg $4C, 0              ; colour 0 is see-through
        jp laycfg

; ---- ZXTILE -------------------------------------------------------------------------
TLBUF           EQU rlbuf           ; a tile being grabbed (free between statements)
TL1             EQU rlbuf           ; or two corners (y, x),
TL2             EQU rlbuf + 2
TLF             EQU rlbuf + 4       ; the flags as the hardware has them,
TLB             EQU rlbuf + 5       ; and the block, $FF for each tile's own

st_zxtile:
        call chrgot
        cp TK_OFF
        jp z, .off
        cp TK_ON
        jp z, .on
        cp '('
        jp z, .put
        call getbyt                 ; ZXTILE t,(x,y),GET
        ld a, e
        cp TIL_MAX
        jp nc, fcerr
        push de                     ; [t]
        call chkcom
        call chkopn
        call evladr
        push de
        call chkcom
        call getbyt
        push de
        call chkcls
        call chkcom
        ld a, TK_GET
        call synchr
        jp nz, snerr
        FAR glims                   ; is it all on the screen?
        ld c, a                     ; HL, C = the last point
        pop de                      ; E = y
        ld a, e
        ld (ystore), a
        xor a
        ld (ystore + 1), a
        ld a, e
        add a, 7
        jp c, fcerr
        cp c
        jr z, .yok
        jp nc, fcerr
.yok:   pop de                      ; DE = x
        ld (xstore), de
        ld bc, -7
        ld a, (scmode)
        cp 7
        jr nz, .w
        ld c, -15 & $FF
.w:     add hl, bc
        or a
        sbc hl, de
        jp c, fcerr
        ld hl, TLBUF
        ld de, $08FF                ; D = rows, E = the block, not known yet
.row:   ld bc, (xstore)
        push bc
        ld b, 8
.pt:    FAR p5rdpt                  ; A = the point
        ld c, a
        and $0F
        jr z, .clr
        inc e
        jr nz, .known
        ld a, c                     ; the first that isn't see-through says
        swapnib                     ; which block
        and $0F
        ld e, a
        inc e
.known: dec e
.clr:   ld a, c
        rld                         ; into the byte, from the right
        bit 0, b
        jr z, .half
        inc hl
.half:  push hl
        ld hl, (xstore)
        inc hl
        ld a, (scmode)
        cp 7
        jr nz, .one
        inc hl                      ; PMODE 7: every other point, so that it
.one:   ld (xstore), hl             ; is the size it was drawn
        pop hl
        djnz .pt
        pop bc
        ld (xstore), bc
        ld a, (ystore)
        inc a
        ld (ystore), a
        dec d
        jr nz, .row
        ld a, e
        inc e
        jr nz, .blk
        xor a                       ; (it is all see-through)
.blk:   pop de                      ; E = t
        ld c, a
        nextreg $51, SPR_PAGE
        ld hl, TIL_BLK
        ld d, 0
        add hl, de
        ld (hl), c
        call tlmap
        ld d, 32
        mul d, e
        ld hl, TIL_PIC
        add hl, de
        ex de, hl
        ld hl, TLBUF
        ld bc, 32
        ldir
        jp p5unmp

.off:   call chrget
        xor a
        ld (tilon), a
        jp laycfg
.on:    call chrget
        ld e, 1
        jr z, .ord
        call chkcom
        call getbyt
        jp nz, snerr
        ld a, e
        cp 3
        jp nc, fcerr
.ord:   ld a, e
        ld (tilord), a
        ld a, 1
        ld (tilon), a
        jp laycfg

.put:   call tlcell                 ; DE = the cell
        push de
        ld d, $FF                   ; (no other corner)
        call chrgot
        cp TK_MINUS
        jr nz, .cell
        call chrget
        call tlcell
.cell:   push de
        call chkcom
        call frmevl
        ld a, (valtyp)
        or a
        jr nz, .str
        call conint
        call tlarg
        pop hl
        pop bc
        ld a, h
        inc a
        jr nz, .box
        ld h, b
        ld l, c
.box:   ld (TL1), bc
        ld (TL2), hl
; Fill the box TL1, TL2 with tile E.
tlfill: ld a, e
        cp TIL_MAX
        jp nc, fcerr
        call tlatt
        call tlord
        push de
        call tladr                  ; HL = the first cell
        pop de
        call tlmap
.row:   push bc
        push hl
        ld b, c
.cell:  ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        djnz .cell
        pop hl
        ld bc, 80
        add hl, bc
        pop bc
        djnz .row
        jp p5unmp

st_zxtile.str:
        ld hl, (facmo)
        push hl
        call chrgot
        call tlarg
        pop hl
        call fretmp                 ; HL = the text, B its length
        pop de
        ex (sp), hl
        ld a, d
        inc a
        jr nz, .sbox
        ld d, h                     ; no box: up to the edge of the map
        ld e, 39
.sbox:  ld (TL1), hl
        ld (TL2), de
        ld a, b
        ld ixl, a                   ; IXL = characters left
        call tlord
        pop de                      ; DE = the text
.srow:  push hl
        push bc
        push de
        call tladr
        pop de
.sch:   ld a, ixl
        or a
        jr z, .sx
        dec ixl
        ld a, (de)
        cp TIL_MAX
        jp nc, fcerr
        inc de
        push de
        ld e, a
        call tlatt
        call tlmap
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        call p5unmp
        pop de
        dec c
        jr nz, .sch
        pop bc
        pop hl
        inc h
        djnz .srow
        ret
.sx:    pop bc
        pop hl
        ret

; From converted code: the numbers are in ZXARG, and ZXFORM says which there are
; besides x, y and t: 1 another corner, 2 f, 4 b.
zxtil:  ld a, (zxform)
        ld c, a
        ld hl, zxarg
        call zxcell
        ld (TL1), de
        ld (TL2), de
        bit 0, c
        jr z, .t
        call zxcell
        ld (TL2), de
.t:     call zxbyt
        push af
        call tlnon
        bit 1, c
        jr z, .go
        call zxbyt
        call tlflg
        bit 2, c
        jr z, .go
        call zxbyt
        call tlblo
.go:    pop af
        ld e, a
        jp tlfill
; DE = the cell (y, x) at HL in ZXARG.
zxcell: call zxbyt
        cp 40
        jr nc, .bad
        ld e, a
        call zxbyt
        ld d, a
        cp 32
        ret c
.bad:   jp fcerr

; "[,f[,b]]" to the end of the statement, to TLF and TLB. Preserves E.
tlarg:  call tlnon
        call chrgot
        ret z
        push de
        call chkcom
        call getbyt
        ld a, e
        call tlflg
        call chrgot
        jr z, .end
        call chkcom
        call getbyt
        jp nz, snerr
        ld a, e
        call tlblo
.end:   pop de
        ret
; Neither.
tlnon:  xor a
        ld (TLF), a
        dec a
        ld (TLB), a
        ret
; TLF = flags A as the hardware's bits: 8 left-right, 4 up-down, 2 turn.
tlflg:  cp 8
        jr nc, zxcell.bad
        push bc
        ld b, a
        xor a
        rr b
        jr nc, .f1
        set 3, a
.f1:    rr b
        jr nc, .f2
        set 2, a
.f2:    rr b
        jr nc, .f3
        set 1, a
.f3:    ld (TLF), a
        pop bc
        ret
; TLB = block A.
tlblo:  cp 16
        jr nc, zxcell.bad
        ld (TLB), a
        ret

; D = the attributes for tile E, from TLF and TLB. Preserves the rest but AF.
tlatt:  ld a, (TLB)
        swapnib
        cp $FF
        call z, tlblk
        ld d, a
        ld a, (TLF)
        or d
        ld d, a
        ret

; The box TL1, TL2: HL = its top left cell (y, x), B, C = rows, columns.
tlord:  ld hl, (TL1)
        ld bc, (TL2)
        ld a, b
        cp h
        jr nc, .o1
        ld b, h
        ld h, a
.o1:    ld a, c
        cp l
        jr nc, .o2
        ld c, l
        ld l, a
.o2:    ld a, b
        sub h
        inc a
        ld b, a
        ld a, c
        sub l
        inc a
        ld c, a
        ret

; "(x,y)", a cell: D = y, E = x.
tlcell: call chkopn
        call getbyt
        ld a, e
        cp 40
        jp nc, fcerr
        push de
        call chkcom
        call getbyt
        ld a, e
        cp 32
        jp nc, fcerr
        call chkcls
        ld a, e
        pop de
        ld d, a
        ret

; Page the map and the tiles into slot 1. Preserves all.
tlmap:  push af
        ld a, (tilepg)
        nextreg $51, a
        pop af
        ret

; HL = the address of cell H, L (y, x) in slot 1. Uses A, DE.
tladr:  ld d, h
        ld e, 40
        mul d, e
        ld a, l
        ex de, hl
        add hl, a
        add hl, hl
        ld a, h
        add a, TIL_MAP >> 8
        ld h, a
        ret

; A = the block tile E was drawn in, as attributes. Preserves the rest.
tlblk:  push hl
        nextreg $51, SPR_PAGE
        ld hl, TIL_BLK
        ld a, e
        add hl, a
        ld a, (hl)
        swapnib
        call p5unmp
        pop hl
        ret

; ---- ZXMAP ------------------------------------------------------------------------------
fn_zxmap:
        call tlcell
        jr zxmap.do
; From converted code, x and y in ZXARG.
zxmap:  ld hl, zxarg
        call zxcell
.do:    ex de, hl
        call tladr
        call tlmap
        ld e, (hl)
        call p5unmp
        jp sngflt

; ---- ZXSCROLL ---------------------------------------------------------------------------
st_zxscroll:
        call scarg
        jp nz, snerr
; Only the registers for that one are written, so whatever ZXREG has set stays.
scset:  or a
        jr nz, .til
        ld (psx), de
        ld (psy), bc
        call laypic
        xor a
        jr .cop
.til:   ld (tsx), de
        ld (tsy), bc
        ld a, (tilon)
        or a
        jr z, .set
        ld a, (dspon)               ; (wide text on show has the tiles'
        or a                        ; registers)
        ld a, (wwid)
        jr z, .w
        xor a
.w:     or a
        call z, laytil
.set:   ld a, 1
.cop:   jp cpscrl                   ; the Copper starts from it (ext_copper.asm)

; From converted code: x and y are in ZXARG, and n if ZXFORM is 1.
zxscr:  ld a, (zxform)
        or a
        ld hl, zxarg + 4
        call nz, zxbyt
        cp 2
        jp nc, fcerr
        ld de, (zxarg)
        ld bc, (zxarg + 2)
        jr scset

; "(x,y)[,1]": DE = x, BC = y, A = 1 for the tiles. Z at the end of the
; statement.
scarg:  call chkopn
        call frmnum
        call intcnv
        push de
        call chkcom
        call frmnum
        call intcnv
        push de
        call chkcls
        ld e, 0
        jr z, .end
        call chkcom
        call getbyt
        ld a, e
        cp 2
        jp nc, fcerr
.end:   push de
        call chrgot
        pop hl
        ld a, l                     ; (the flags are CHRGOT's)
        pop bc
        pop de
        ret

; Scroll DE, BC (x, y) as the registers want it, for the picture on show: HL
; = x, A = y.
picreg: ld a, (l2geo)
        or a
        jr z, .small
        cp 2
        jr nz, .p6
        sra d                       ; PMODE 7: two points at a time
        rr e
.p6:    push bc
        ld bc, 320
        call wrap
        pop bc
        ld a, c
        ret
.small: push de
        ld d, b
        ld e, c
        ld bc, 192
        call wrap
        ld a, l
        pop de
        ld h, 0
        ld l, e
        ret
; The same for the tiles.
tilreg: ld a, c
        push af
        ld bc, 320
        call wrap
        pop af
        ld e, a
        ld a, (l2geo)
        or a
        ld a, e
        ret nz
        ld de, 320 - 32             ; the picture starts 32 in and 32 down
        add hl, de
        ex de, hl
        call wrap
        add a, 256 - 32
        ret
; HL = DE (signed) brought into 0 to BC - 1. Preserves A, BC, DE.
wrap:   ld h, d
        ld l, e
        bit 7, h
        jr z, .pos
.neg:   add hl, bc
        jr nc, .neg
        ret
.pos:   or a
.sub:   sbc hl, bc
        jr nc, .sub
        add hl, bc
        ret

; ---- the layers ---------------------------------------------------------------------------
; Set the hardware's order of layers, the tiles and the scrolling for what
; is on show.
laycfg: ld a, (dspon)
        or a
        jr nz, .pict
        ld a, (wwid)                ; wide text on show?
        or a
        jp nz, laywid               ; (ext_width.asm)
.pict:  ld a, (tilon)
        or a
        ld bc, L2_CLEAR             ; B = the order, C = the see-through colour
        jr z, .ord                  ; no tiles: S L U
        ld a, (tilord)
        ld b, $08                   ; 1: S U L
        dec a
        jr z, .ord
        ld b, $10                   ; 2: U S L
        dec a
        jr z, .ord
        ld b, 0                     ; 0: S L U, with black see-through if a
        ld a, (p5shwn)              ; PMODE 5 to 7 screen is on show
        or a
        jr z, .ord
        ld c, b
.ord:   ld a, c
        nextreg $14, a
        ld a, (l2geo)               ; sprites show, over the border as well if
        or a                        ; the picture covers it
        ld a, $01
        jr z, .spr
        ld a, $03
.spr:   or b
        nextreg $15, a
        ld a, (tilon)
        or a
        jr z, .tiles
        ld a, PG_TILES
        call tlswap
        nextreg $6F, (TIL_PIC >> 8)
        nextreg $1C, 8              ; tiles only where the picture is
        ld a, (l2geo)
        or a
        ld bc, $009F
        ld de, $00FF
        jr nz, .clip
        ld bc, $108F
        ld de, $20DF
.clip:  ld a, b
        nextreg $1B, a
        ld a, c
        nextreg $1B, a
        ld a, d
        nextreg $1B, a
        ld a, e
        nextreg $1B, a
        call laytil
        ld a, $81                   ; on, over the ULA's (blank) picture
.tiles: nextreg $6B, a
; The picture's scrolling.
laypic: ld a, (dspon)
        or a
        jr z, .text
        ld de, (psx)
        ld bc, (psy)
        call picreg
        nextreg $17, a
        jr layx
.text:  ld h, a                     ; (the text scrolls by itself)
        ld l, a
layx:   ld a, l
        nextreg $16, a
        ld a, h
        nextreg $71, a
        ret

; The tiles' scrolling.
laytil: ld de, (tsx)
        ld bc, (tsy)
        call tilreg
        nextreg $31, a
        ld a, h
        nextreg $2F, a
        ld a, l
        nextreg $30, a
        ret

; While the settings screen is up: no sprites, no tiles. LAYCFG puts them
; back.
layoff: nextreg $15, 0
        nextreg $6B, 0
        ret

; RUN, NEW, errors and BREAK: no sprites, tiles, scrolling, Copper or sound. The
; pictures and the map are kept. Preserves all but AF.
nxoff:  push bc
        push de
        push hl
        push ix
        ld hl, 0
        ld (psx), hl
        ld (psy), hl
        ld (tsx), hl
        ld (tsy), hl
        xor a
        ld (tilon), a
        call cpoff
        call laycfg
        FAR spoff
        call smpoff                 ; and no background or sampled sound
        FAR musoff
        pop ix
        pop hl
        pop de
        pop bc
        ret
