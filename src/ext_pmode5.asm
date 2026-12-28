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
; PCLS, PCOPY and filled boxes are in ext_blit.asm.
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
        FAR scrfil
        ld bc, 6 << 8 | P5PAGE2
        xor a
        FAR scrfil
        ld bc, 20 << 8 | P6PAGE1    ; (both PMODE 6 and 7 screens)
        xor a
        FAR scrfil
        FAR p7pal                   ; (ext_palette.asm)
        FAR p5pal
        FARJP tlinit                ; (ext_tile.asm)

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
; Draw on screen A (0 to 3; 0 if that one doesn't exist in this mode). A =
; its first page.
p5use:  ld (p5page), a
        call p5first
        or a
        jr z, p5use                 ; (A = 0)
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
        jr z, .txt                  ; none of these screens on show
        ld b, a
        ld a, (dsp5pg)
        cp b
        jr z, .set
        call waitfr
        jr .set
.txt:   ld a, (wwid)                ; wide text goes just before the picture
        or a                        ; comes
        jr z, .set
        call waitfr
        jr .set
.size:  push af
        FAR cpstop                  ; (its program is for the old size)
        pop af
        call l2size
.set:   ld a, (dsp5pg)
        ld (p5shwn), a
        FAR laycfg                  ; the scrolling (ext_tile.asm)
        ld a, (p5shwn)
        srl a                       ; its 16K bank
        nextreg $12, a
        call p5shw                  ; Layer 2's palette for the mode
        nextreg $43, a
        FAR cpsync                  ; and the Copper (ext_copper.asm)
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

; A = the colour of the point XSTORE,YSTORE of the PMODE 5 to 7 screen drawn
; on, whatever the mode. Preserves the rest.
p5rdpt: push hl
        push de
        ld a, (scmode)
        cp 6
        jr c, .p5
        call p6adr
        jr .get
.p5:    ld hl, (ystore - 1)         ; H = y
        ld a, (xstore)
        ld l, a
.get:   call p5get
        pop de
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
        call cpyrun                 ; GET: screen to array
        jr .next
.put:   ld a, (.op)
        or a
        jr nz, .putlp
        ex de, hl                   ; PUT with no action: array to screen
        call cpyrun
        ex de, hl
        jr .next
.putlp: ld a, (de)
.op:    nop
        nop
        ld (hl), a
        inc hl
        inc de
        dec bc
        ld a, b
        or c
        jr nz, .putlp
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
