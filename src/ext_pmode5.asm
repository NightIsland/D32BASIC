; Next extension: PMODE 5, 256x192 in 256 colours, with two screens, and
; what it shares with PMODE 6 and 7 (ext_pmode6.asm).
;
; A Dragon gives ?FC ERROR for PMODE 5, so giving it a meaning changes no
; Dragon program. The screens are not in the workspace: each is a whole
; Layer 2 picture (48K, one byte a point) in its own Next banks, so PCLEAR,
; MEM and PEEK/POKE are unchanged. SCREEN 1 shows a screen by pointing
; Layer 2 at it, so drawing on the screen on show appears at once.
;
; The graphics statements in bas_graph*.asm work in PMODE 5 unchanged: in
; this mode a "point address" from GENADR is H = y, L = x (the bits in A
; are $FF), and the few routines that touch a point call in here.
;
; A point is reached by paging its 8K of the screen into slot 1
; ($2000-$3FFF) for a moment. This code is in slot 3 and the frame
; interrupt never touches slot 1, so that is safe with interrupts on.
; Nothing here may call the core while a screen page is in slot 1.
;
; Colours 0-8 are the Dragon's (black, then green to orange as in
; COLOR), 9-255 the Next's standard RRRGGGBB colours. They come from Layer
; 2's second palette, which only PMODE 5 shows.

P5PAGE1         EQU 24              ; screen 1: banks 12-14 (8K pages 24-29)
P5PAGE2         EQU 32              ; screen 2: banks 16-18 (8K pages 32-37)
P5FORE          EQU 5               ; colours after PMODE 5, 6 or 7: buff on
                                    ; black

; ---- set-up ------------------------------------------------------------------
; At power-on: draw on screen 1, every screen black, and the palettes.
p5init: xor a
        ld (l2geo), a
        ld (spgeo), a
        ld (p5shwn), a
        call p5use
        ld (dsp5pg), a
        ld bc, 6 << 8 | P5PAGE1
        xor a
        call p5fill
        ld bc, 6 << 8 | P5PAGE2
        xor a
        call p5fill
        ld bc, 20 << 8 | P6PAGE1    ; (both PMODE 6 and 7 screens)
        xor a
        call p5fill
        call p7pal                  ; (ext_palette.asm)
        jp p5pal

; ---- PMODE 5, 6 and 7[,screen] ---------------------------------------------------
; E = the mode.
p5pmod: ld a, e
        ld (scmode), a
        ld a, P5FORE
        ld (forclr), a
        xor a
        ld (bakclr), a
        call p5use                  ; no screen given: screen 1
        call gclast
        call chrgot
        ret z
; ",screen" (PMODE ,n in PMODE 5 to 7).
p5pgn:  call chkcom
        call getbyt
        call p5scr                  ; (checks it)
        ld a, e
        dec a
; Draw on screen A (0 or 1). A = its first page.
p5use:  ld (p5page), a
        call p5first
        ld (p5draw), a
        ret

; ---- showing a screen ---------------------------------------------------------------
; Show the screen DSP5PG in mode DSPMODE: Layer 2 there, with that mode's
; size and palette. Moving from one screen to another waits for the frame
; interrupt first, so the picture never changes part-way down.
p5disp: ld a, (dspmode)
        sub 5
        ld hl, l2geo
        cp (hl)
        jr nz, .size                ; (a new size waits by itself)
        ld a, (p5shwn)
        or a
        jr z, .set                  ; none of these screens on show
        ld b, a
        ld a, (dsp5pg)
        cp b
        jr z, .set
        halt
        jr .set
.size:  call l2size
.set:   ld a, (dsp5pg)
        ld (p5shwn), a
        srl a                       ; its 16K bank
        nextreg $12, a
        call p5shw                  ; Layer 2's palette for the mode
        nextreg $43, a
        nextreg $17, 0
        jp sprefr

; ---- points -------------------------------------------------------------------------
; A = the colour of the point GENADR gave as HL and A. Preserves all but AF.
p5get:  push hl
        push af
        ld a, (scmode)
        cp 6
        jp nc, p6get
        pop af
        call p5map
        ld a, (hl)
        call p5unmp
        pop hl
        ret

; Set the point GENADR gave as HL and A to ACTCLR; PNTCHF records a change.
; Preserves all but the flags.
p5pact: push af
        push hl
        ld a, (scmode)
        cp 6
        jp nc, p6pact
        call p5map
p5put:  ld a, (actclr)
        cp (hl)
        jr z, p5putx
p5puta: ld (hl), a
        ld a, 1
        ld (pntchf), a
p5putx: call p5unmp
        pop hl
        pop af
        ret

; PAINT's border test: Z if XSTORE,YSTORE has the border colour. HL, A = the
; point.
p5brd:  call genadr
        ld c, a
        call p5get
        ld b, a
        ld a, (pntclr)
        cp b
        ld a, c
        ret

; PPOINT(x,y) in PMODE 5 to 7: the colour. HL, C = the point.
p5ppnt: ld a, c
        call p5get
        ld e, a
        jp sngflt

; ---- PCLS and PCOPY -------------------------------------------------------------------
; PCLS: fill the screen being drawn on with colour A.
p5pcls: ld b, a
        ld a, (scmode)
        cp 7
        ld a, b
        jr nz, .one
        swapnib                     ; PMODE 7: two points a byte
        or b
.one:   call p5pgs
        ld hl, p5draw
        ld c, (hl)
; Fill B 8K pages from page C with A.
p5fill:
.pg:    push bc
        push af
        ld a, c
        nextreg $51, a
        pop af
        ld hl, $2000
        ld de, $2001
        ld bc, $1FFF
        ld (hl), a
        ldir
        pop bc
        inc c
        djnz .pg
        jp p5unmp

; B = the 8K pages in a screen of this mode. Preserves the rest but the
; flags.
p5pgs:  push af
        ld a, (scmode)
        cp 6
        ld b, 6
        jr c, .x
        ld b, 10
.x:     pop af
        ret

; PCOPY screen TO screen: the whole picture, 128 bytes at a time through
; P5BUF, so only slot 1 is ever paged and interrupts stay on.
P5BUF           EQU rlbuf           ; FREAD's line buffer, free between statements
p5pcop: call getbyt
        call p5scr
        push af
        ld a, TK_TO
        call synchr
        call getbyt
        call p5scr
        ld e, a                     ; E = to
        pop af
        ld d, a                     ; D = from
        ld hl, $2000                ; HL = where in the 8K page
        call p5pgs
.pg:    push bc
.ch:    ld a, d
        nextreg $51, a
        push de
        ld de, P5BUF
        ld bc, 128
        ldir
        pop de
        ld a, e
        nextreg $51, a
        push de
        ld de, -128
        add hl, de
        ex de, hl                   ; DE = the same place
        ld hl, P5BUF
        ld bc, 128
        ldir
        ex de, hl                   ; HL = the next place
        pop de
        ld a, h
        cp $40
        jr nz, .ch
        ld h, $20
        inc d
        inc e
        pop bc
        djnz .pg
        jp p5unmp
; ---- GET and PUT ----------------------------------------------------------------------
; One array byte a point, row by row (in PMODE 6 and 7 column by column,
; as the screen is). XSTORE,YSTORE is the top left corner, X2STOR+1 points a
; row and Y2STOR+1 rows. PUT's action applies to each point: PSET copies,
; PRESET copies inverted, AND and OR combine with the screen, NOT inverts the
; screen. The array must hold the whole area, or ?FC ERROR before anything
; is copied.
p5gtpt: ld hl, (x2stor)
        inc hl
        ld de, (y2stor)
        inc de
        ld a, (scmode)
        cp 6
        jr c, .row5
        ex de, hl                   ; PMODE 6 and 7: "rows" are columns
.row5:  ld (p5cols), hl
        ld (p5rows), de
        ld b, d
        ld c, e
        ex de, hl
        ld hl, 0                    ; A, HL = points in all
        xor a
.mul:   add hl, de
        adc a, 0
        dec bc
        push af
        ld a, b
        or c
        jr z, .muld
        pop af
        jr .mul
.muld:  pop af
        ld c, a
        ld a, (arypl + 1)
        or a
        jr z, .ws
        ex de, hl                   ; an array in pages
        ld hl, (arylft)
        or a
        sbc hl, de
        ld a, (arylft + 2)
        sbc a, c
        jp c, fcerr
        jr .fits
.ws:    ld a, c
        or a
        jp nz, fcerr
        ld de, (aryidx)
        add hl, de                  ; the last array byte used
        jp c, fcerr
        ld de, (aryfin)
        or a
        sbc hl, de
        jp nc, fcerr
.fits:
        ld hl, $0000                ; the action, as two instructions
        ld a, (gtptfl)
        or a
        jr z, .act
        ld a, (ggrpfl)
        or a
        jr z, .act                  ; PUT with no action: copy
        ld a, (putac0)
        add a, a
        add a, a
        ld b, a
        ld a, (putac1)
        add a, b                    ; PSET 1, PRESET 4, OR 9, AND 2, NOT 15
        cp 4
        ld hl, $002F                ; PRESET: cpl
        jr z, .act
        cp 9
        ld hl, $00B6                ; OR: or (hl)
        jr z, .act
        cp 2
        ld hl, $00A6                ; AND: and (hl)
        jr z, .act
        cp 15
        ld hl, $2F7E                ; NOT: ld a,(hl) / cpl
        jr z, .act
        ld hl, $0000                ; PSET: as it is
.act:   ld (.op), hl
        ld de, (aryidx)
        ld (p7gtpt.op), hl
        inc de                      ; DE = the array's first byte
        push de
        call genadr                 ; the first point
        pop de
.row:   push hl
        push af
        ld a, (arypl + 1)           ; an array in pages: a row at a time goes
        or a                        ; by way of STRBNC
        jr z, .rowm
        ld a, (gtptfl)
        or a
        call nz, p5xfer
        ld de, strbnc
.rowm:  ld a, (scmode)
        cp 6
        jr z, .r6
        jp nc, .r7
        call p5map
        jr .map
.r7:    pop af
        push af
        call p7gtpt                 ; PMODE 7: a column of half bytes
        jr .next
.r6:    pop af
        push af
        call p6map
.map:   ld bc, (p5cols)
        ld a, (gtptfl)
        or a
        jr nz, .put
        ldir                        ; GET: screen to array
        jr .next
.put:   ld a, (de)
.op:    nop
        nop
        ld (hl), a
        inc hl
        inc de
        dec bc
        ld a, b
        or c
        jr nz, .put
.next:  call p5unmp
        ld a, (arypl + 1)
        or a
        jr z, .nxr
        ld a, (gtptfl)
        or a
        call z, p5xfer
.nxr:   ld hl, (p5rows)
        dec hl
        ld (p5rows), hl
        ld a, h
        or l
        jr z, .end
        pop af
        pop hl
        call p5nxr
        jr .row
.end:   pop af
        pop hl
        ret

; The next row down, or in PMODE 6 and 7 column across. Preserves DE.
p5nxr:  push af
        ld a, (scmode)
        cp 6
        jr nc, .x
        pop af
        inc h
        ret
.x:     pop af
        jp ginx

; Copy a row between the array and STRBNC: from it for PUT, to it for GET.
; Preserves HL.
p5xfer:  push hl
        ld hl, strbnc
        ld bc, (p5cols)
.xl:    push de
        call garysb                 ; IX = the next array byte
        pop de
        ld a, (gtptfl)
        or a
        jr z, .xg
        ld a, (ix + 0)
        ld (hl), a
        jr .xn
.xg:    ld a, (hl)
        ld (ix + 0), a
.xn:    inc hl
        dec bc
        ld a, b
        or c
        jr nz, .xl
        pop hl
        ret
