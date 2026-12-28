; Next extension: the tile layer, ZXTILE and ZXMAP; ZXSCROLL; and how the
; picture, tiles and sprites are layered.
;
;   ZXTILE t,(x,y),GET          tile picture t (0-175) from the 8x8 points at
;                               x,y on the PMODE 5, 6 or 7 screen drawn on
;   ZXTILE (x,y),t[,f[,b]]      put tile t in cell x,y, with flags f (1 mirror
;                               left-right, 2 mirror up-down, 4 turn a quarter)
;                               and colours from block b (0-15)
;   ZXTILE (x1,y1)-(x2,y2),t[,f[,b]]    fill a box of cells
;   ZXTILE (x,y),a$             a row of tiles, one for each character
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
        call chrgot
        cp TK_MINUS
        jr z, .box
        push de
        call chkcom
        call frmevl
        ld a, (valtyp)
        or a
        jr nz, .str
        call conint
        pop bc
        ld h, b                     ; one cell
        ld l, c
        jr .fill
.box:   push de
        call chrget
        call tlcell
        push de
        call chkcom
        call getbyt
        pop hl                      ; HL and BC = the corners, E = t
        pop bc
.fill:  ld a, h                     ; put them in order: BC the top left
        cp b
        jr nc, .o1
        ld h, b
        ld b, a
.o1:    ld a, l
        cp c
        jr nc, .o2
        ld l, c
        ld c, a
.o2:    push hl
        push bc
        ld a, e
        cp TIL_MAX
        jp nc, fcerr
        push de
        call tlblk                  ; D = the attributes, C = more to come?
        ld c, a
        pop de
        ld d, c
        call tlattr
        pop bc
        pop hl
        ld a, l                     ; L, H = cells across, down
        sub c
        inc a
        ld l, a
        ld a, h
        sub b
        inc a
        ld h, a
        push hl
        ld h, b
        ld l, c
        push de
        call tladr                  ; HL = the first cell
        pop de
        pop bc
        call tlmap
.frow:  push bc
        push hl
        ld b, c
.fc:    ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        djnz .fc
        pop hl
        ld bc, 80
        add hl, bc
        pop bc
        djnz .frow
        jp p5unmp

.str:   call frefac                 ; HL = the text, B its length
        pop de
        ex de, hl
        ld c, l                     ; C = x
        push bc
        push de
        call tladr
        pop de
        pop bc
        inc b
        jr .snx
.sch:   ld a, c                     ; up to the edge of the map
        cp 40
        jr nc, .sx
        ld a, (de)
        cp TIL_MAX
        jp nc, fcerr
        push de
        ld e, a
        call tlblk
        call tlmap
        ld (hl), e
        inc hl
        ld (hl), a
        inc hl
        pop de
        inc de
        inc c
.snx:   djnz .sch
.sx:    call p5unmp
        call chrgot
        ret z
        jp snerr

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

; "[,f[,b]]" to the end of the statement: D = the attributes, from those
; the tile has. Preserves E.
tlattr: call chrgot
        ret z
        push de
        call chkcom
        call getbyt
        push af
        ld a, e
        cp 8
        jp nc, fcerr
        pop af
        pop bc                      ; B = attributes, C = tile
        ld d, 0                     ; the hardware's bits: 8 left-right, 4
        rr e                        ; up-down, 2 turn
        jr nc, .f1
        set 3, d
.f1:    rr e
        jr nc, .f2
        set 2, d
.f2:    rr e
        jr nc, .f3
        set 1, d
.f3:    push af                     ; (Z from GETBYT: the end)
        ld a, b
        or d
        ld d, a
        ld e, c
        pop af
        call chrgot
        ret z
        push de
        call chkcom
        call getbyt
        jp nz, snerr
        ld a, e
        cp 16
        jp nc, fcerr
        pop de
        swapnib
        ld b, a
        ld a, d
        and $0F
        or b
        ld d, a
        ret

; ---- ZXMAP ------------------------------------------------------------------------------
fn_zxmap:
        call tlcell
        ex de, hl
        call tladr
        call tlmap
        ld e, (hl)
        call p5unmp
        jp sngflt

; ---- ZXSCROLL ---------------------------------------------------------------------------
st_zxscroll:
        call scarg
        jp nz, snerr
        ld hl, psx
        or a
        jr z, .pic
        ld hl, tsx
.pic:   ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        ld (hl), c
        inc hl
        ld (hl), b
        call laycfg
        jp cprebs                   ; the Copper starts from it (ext_copper.asm)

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
        ld de, (tsx)
        ld bc, (tsy)
        call tilreg
        nextreg $31, a
        ld a, h
        nextreg $2F, a
        ld a, l
        nextreg $30, a
        ld a, $81                   ; on, over the ULA's (blank) picture
.tiles: nextreg $6B, a
        ld a, (dspon)
        or a
        jr z, .text
        ld de, (psx)
        ld bc, (psy)
        call picreg
        nextreg $17, a
        jr layx
.text:  ld h, a                     ; (the text scrolls by itself)
        ld l, a
layx:    ld a, l
        nextreg $16, a
        ld a, h
        nextreg $71, a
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
