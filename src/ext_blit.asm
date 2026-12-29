; Copying and filling rectangles of the PMODE 5, 6 and 7 screens: PCLS,
; PCOPY, LINE's filled boxes, screens 3 and 4, and the statement
;
;   ZXCOPY [s,](x1,y1)-(x2,y2) TO [d,](x,y)[,c]
;
; which copies a rectangle of screen s to x,y on screen d, leaving out
; colour c. Without s or d it is the screen being drawn on. Any part of the
; rectangle that is off screen s or falls off screen d is left out, so every
; number here can be negative.
;
; The zxnDDMA (core 3.03.00 on) does a whole rectangle by itself, reaching
; memory by its physical address. Without one, the CPU goes through the
; rectangle a line at a time, with the older DMA for the long lines.
;
; To BLIT a screen is lines of 256 bytes: the rows of PMODE 5, the columns of
; PMODE 6 and 7. In PMODE 7 a byte is two points, so ZXCOPY rounds x down to
; an even number, and leaves out a pair of points only if both are colour c.

; ---- which DMA? --------------------------------------------------------------
; At start-up: copy a byte, with the zxnDDMA's commands for physical addresses
; first. An older DMA takes them for others that do no harm, and copies the
; byte to PRBTO; the zxnDDMA copies it to the same place in PMODE 6's
; second screen (which is cleared later). From SpecNext's
; zxnddma_compare.asm.
PRB_PAGE        EQU ($B4000 - $40000) / $2000

ddinit: nextreg $51, PRB_PAGE
        xor a
        ld (ddma), a
        ld ($2000 + (prbto & $1FFF)), a
        ld hl, .prg
        ld b, .end - .prg
        call dmago
        ld a, ($2000 + (prbto & $1FFF))
        cp $5A
        jp nz, p5unmp
        ld (ddma), a
        jp p5unmp
.prg:   db $83, $C3
        db $D7, ($40000 + CORE_PAGE * $2000) >> 16
        db $DB, $0B
        db $DF, $01                 ; physical addresses
        db $83, $83, $83, $83       ; (end whatever an older DMA thinks it is
        db $83, $83, $83, $83       ; in the middle of)
        db $7D
        dw prbfrm, 1
        db $14, $10
        db $AD
        dw prbto
        db $82, $CF, $87
.end:
        ASSERT (prbto >> 13) = 2 && CORE_PAGE = 16 && prbfrm < $2000

; ---- the copier --------------------------------------------------------------
; Copy BLN lines of BLM bytes from BLSP/BLSL/BLSM to BLDP/BLDL/BLDM, or fill
; them with BLKEY. The two may overlap.
blit:   xor a
        ld (blup), a
        ld (blbuf), a
        ld a, 32                    ; lines at a time: 8K, or fewer going
        ld (blband), a              ; backwards, so that they don't overlap
        ld a, (blflg)
        and 8
        jr nz, .loop
        ld a, (blsp)
        ld hl, bldp
        cp (hl)
        jr nz, .loop                ; different screens
        ld hl, (bldl)
        ld de, (blsl)
        or a
        sbc hl, de
        jr c, .loop
        jr nz, .back
        ld a, (blsm)                ; along the same lines: to the right needs
        ld hl, bldm                 ; a buffer
        sub (hl)
        jr nc, .loop
        ld (blbuf), a
        jr .loop
.back:  ld a, h                     ; to later lines: last ones first
        or a
        jr nz, .b32
        ld a, l
        cp 32
        jr nc, .b32
        ld (blband), a
.b32:   ld a, 1
        ld (blup), a
        ld bc, (bln)
        ld hl, (blsl)
        add hl, bc
        ld (blsl), hl
        ld hl, (bldl)
        add hl, bc
        ld (bldl), hl
.loop:  ld hl, (bln)                ; BC = lines this time
        ld a, h
        or l
        ret z
        ld a, (smpon)               ; one line, if a sampled sound is playing
        or a
        ld a, 1
        jr nz, .lines
        ld a, (blband)
.lines: ld c, a
        ld b, 0
        or a
        sbc hl, bc
        jr nc, .n
        ld bc, (bln)
        ld hl, 0
.n:     ld (bln), hl
        ld a, (blup)
        or a
        jr z, .fwd
        push bc
        call .down
        pop bc
        call .band
        jr .loop
.fwd:   push bc
        call .band
        pop bc
        ld hl, (blsl)
        add hl, bc
        ld (blsl), hl
        ld hl, (bldl)
        add hl, bc
        ld (bldl), hl
        jr .loop
.down:  ld hl, (blsl)
        or a
        sbc hl, bc
        ld (blsl), hl
        ld hl, (bldl)
        or a
        sbc hl, bc
        ld (bldl), hl
        ret

; C lines, 32 at most.
.band:  ld a, (ddma)
        or a
        jp z, .cpu
        ld a, (blbuf)
        or a
        jp nz, .cpu
        ld a, c
        ld (.rows), a
        ld hl, (blm)
        ld (.len), hl
        ld a, (blkey)
        ld (.key), a
        ld (.val), a
        ld a, (blflg)
        or 3                        ; physical addresses, rectangle
        ld (.flg), a
        ld hl, (blsl)
        ld a, (blsp)
        call .phys
        ld (.srcx), a
        ld h, l
        ld a, (blsm)
        ld l, a
        ld (.src), hl
        ld hl, (bldl)
        ld a, (bldp)
        call .phys
        ld (.dstx), a
        ld h, l
        ld a, (bldm)
        ld l, a
        ld (.dst), hl
        ld hl, .prg
        ld b, .end - .prg
        jp dmago
; A, L = bits 23-16 and 15-8 of the physical address of line HL from page A.
.phys:  ld d, a
        ld e, 32
        mul d, e
        add hl, de
        ld a, h
        add a, $40000 >> 16
        ret
.prg:   db $83, $C3                 ; stop, reset
        db $D7
.srcx:  db 0
        db $DB
.dstx:  db 0
        db $E3                      ; the length of a line
.len:   dw 0
        db $E7                      ; the lines
.rows:  dw 0
        db $EB                      ; from line to line, in each
        dw 256
        db $EF
        dw 256
        db $F3                      ; the byte left out
.key:   db 0
        db $F7                      ; and the one to fill with
.val:   db 0
        db $DF
.flg:   db 0
        db $7D
.src:   dw 0
        dw 1                        ; (not used)
        db $54, $02
        db $50, $02
        db $AD
.dst:   dw 0
        db $82, $CF, $87
.end:

; The same with the CPU: from slot 1 to slot 4.
.cpu:   ld b, c
        ld hl, (blsl)
        ld de, (bldl)
.line:  push bc
        push hl
        push de
        ex de, hl
        ld a, (bldp)
        call .map
        nextreg $54, a
        ld a, h
        add a, $80
        ld h, a
        ld a, (bldm)
        ld l, a
        ex de, hl                   ; DE = to
        ld a, (blflg)
        bit 3, a
        jr nz, .fill
        ld a, (blsp)
        call .map
        nextreg $51, a
        ld a, h
        add a, $20
        ld h, a
        ld a, (blsm)
        ld l, a                     ; HL = from
        ld bc, (blm)
        ld a, (blbuf)
        or a
        jr z, .nobuf
        push de
        push bc
        ld de, strbnc
        call cpyrun
        pop bc
        pop de
        ld hl, strbnc
.nobuf: ld a, (blflg)
        bit 2, a
        jr z, .plain
        ld a, (blkey)
        ldirx
        jr .next
.plain: call cpyrun
        jr .next
.fill:  ex de, hl
        ld bc, (blm)
        ld a, (blkey)
        call filrun
.next:  pop de
        pop hl
        inc hl
        inc de
        pop bc
        djnz .line
        call p5unmp
        jp txback
; Line HL of the screen at page A: A = the page it is in, H = the line there.
; Preserves BC, DE.
.map:   push bc
        ld c, a
        ld a, l
        and $E0
        or h                        ; (H is 0 or 1)
        rlca
        rlca
        rlca
        add a, c
        ld c, a
        ld a, l
        and $1F
        ld h, a
        ld a, c
        pop bc
        ret

; ---- PCLS and PCOPY -------------------------------------------------------------
; PCLS: fill the screen being drawn on with colour A.
p5pcls: call blbyte
        ld hl, p5draw
        ld c, (hl)
        call blpgs
; Fill B 8K pages from page C with A.
scrfil: ld (blkey), a
        ld a, c
        ld (bldp), a
        ld a, 8
blwhol: ld (blflg), a               ; whole lines, 32 to a page
        ld l, b
        ld h, 32
        ld d, l
        ld e, h
        mul d, e
        ld (bln), de
        ld hl, 256
        ld (blm), hl
        ld hl, 0
        ld (blsl), hl
        ld (bldl), hl
        ld a, l
        ld (blsm), a
        ld (bldm), a
        jp blit

; A = the byte that is all colour A in this mode.
blbyte: ld b, a
        ld a, (scmode)
        cp 7
        ld a, b
        ret nz
        swapnib                     ; PMODE 7: two points a byte
        or b
        ret

; B = the 8K pages in a screen of this mode. Preserves the rest but the
; flags.
blpgs:  push af
        ld a, (scmode)
        cp 6
        ld b, 6
        jr c, .x
        ld b, 10
.x:     pop af
        ret

; PCOPY screen TO screen: the whole picture.
p5pcop: call getbyt
        call p5scr
        push af
        ld a, TK_TO
        call synchr
        call getbyt
        call p5scr
        ld (bldp), a
        pop af
        ld (blsp), a
        call blpgs
        xor a
        jr blwhol

; ---- screens 3 and 4 ------------------------------------------------------------
; Make screen A (2 or 3) of this mode, from the pool of pages the program
; and strings use (bas_prog.asm): from the top down, so the program can grow,
; and on an even page, as Layer 2 needs. It starts black. A = its first page.
; ?OM ERROR if there is no room. Preserves BC, DE, HL.
scralc: push bc
        push de
        push hl
        ld e, a                     ; E = the screen
        call blpgs                  ; B = pages
.again: ld a, (pgcnt)
        sub b
        and $FE
        ld c, a                     ; C = where to try
.try:   ld hl, pgused
        ld a, c
        add hl, a
        push bc
        xor a
.look:  or (hl)
        inc hl
        djnz .look
        pop bc
        jr z, .got
        dec c
        dec c
        ld a, c
        inc a
        inc a
        jr nz, .try
        call cpyield                    ; converted lines have some
        jp z, omerr
        jr .again
.got:   push bc
.mark:  dec hl
        ld (hl), PGU_SCR
        djnz .mark
        pop bc
        ld a, c
        add a, PG_POOL
        ld c, a
        ld a, e
        call p5tabe
        ld (hl), c
        push bc
        xor a
        call scrfil
        pop bc
        ld a, c
        pop hl
        pop de
        pop bc
        ret

; NEW: give back the pages of screens 3 and 4.
scrfre: ld c, PGU_SCR
        call pgfall
        ld hl, 0
        ld (p5tab + 2), hl
        ld (p5tab + 6), hl
        ld a, (p5page)
        cp 2
        ret c
        xor a
        ld (p5page), a
        call p5first
        ld (p5draw), a
        ret

; ---- filled boxes ---------------------------------------------------------------
; LINE ...,BF in PMODE 5 to 7: fill XSTORE,YSTORE to X2STOR,Y2STOR with ACTCLR.
boxfil: ld hl, (xstore)             ; put the corners in order
        ld de, (x2stor)
        call blord
        ld (xstore), hl
        ld (x2stor), de
        ld hl, (ystore)
        ld de, (y2stor)
        call blord
        ld (ystore), hl
        ld (y2stor), de
        ld a, (scmode)
        cp 7
        jr nz, .in
        ld a, (xstore)              ; PMODE 7: half a byte at the left edge?
        rra
        jr nc, .le
        FAR yline
        ld hl, (xstore)
        inc hl
        ld (xstore), hl
        ex de, hl
        ld hl, (x2stor)
        or a
        sbc hl, de
        ret c
.le:    ld a, (x2stor)              ; and at the right edge?
        rra
        jr c, .re
        ld hl, (xstore)
        push hl
        ld hl, (x2stor)
        ld (xstore), hl
        FAR yline
        pop hl
        ld (xstore), hl
        ex de, hl
        ld hl, (x2stor)
        or a
        sbc hl, de
        ret z
        ld hl, (x2stor)
        dec hl
        ld (x2stor), hl
.re:    ld hl, xstore + 1           ; the rest in bytes
        srl (hl)
        dec hl
        rr (hl)
        ld hl, x2stor + 1
        srl (hl)
        dec hl
        rr (hl)
.in:    ld a, (actclr)
        call blbyte
        ld (blkey), a
        ld a, 8
        ld (blflg), a
        ld a, (p5draw)
        ld (bldp), a
        ld hl, (x2stor)             ; BC = bytes across, DE = rows
        ld de, (xstore)
        or a
        sbc hl, de
        inc hl
        ld b, h
        ld c, l
        ld hl, (y2stor)
        ld de, (ystore)
        or a
        sbc hl, de
        inc hl
        ex de, hl
        ld a, (scmode)
        cp 6
        jr nc, .cols
        ld (bln), de
        ld (blm), bc
        ld hl, (ystore)
        ld a, (xstore)
        jr .go
.cols:  ld (bln), bc
        ld (blm), de
        ld hl, (xstore)
        ld a, (ystore)
.go:    ld (bldl), hl
        ld (bldm), a
        jp blit

; HL, DE in order, the smaller in HL.
blord:  or a
        sbc hl, de
        add hl, de
        ret c
        ex de, hl
        ret

; ---- ZXCOPY ---------------------------------------------------------------------
st_zxcopy:
        ld a, (scmode)
        cp 5
        jp c, fcerr
        call chrgot
        call cpscr
        ld (blsp), a
        ld hl, cprect               ; the rectangle
        call cppt
        ld a, TK_MINUS
        call synchr
        ld hl, cprect + 4
        call cppt
        ld a, TK_TO
        call synchr
        call cpscr
        ld (bldp), a
        ld hl, cpdx                 ; and where to
        call cppt
        ld a, 0
        jr z, cpydo
        call chkcom                 ; ,c: the colour to leave out
        call getbyt
        jp nz, snerr
cpyky:  FAR getclx                  ; (0-15 in PMODE 7)
        ld a, e
        call blbyte
        ld (blkey), a
        ld a, 4
; Copy CPRECT of screen BLSP to CPDX, CPDY on BLDP.
cpydo:  ld (blflg), a
        ld hl, (cprect)             ; across
        ld de, (cprect + 4)
        ld a, (scmode)
        cp 7
        jr nz, .x
        sra h                       ; PMODE 7: in bytes
        rr l
        sra d
        rr e
        ld bc, (cpdx)
        sra b
        rr c
        ld (cpdx), bc
.x:     cp 6
        ld bc, 256
        jr c, .xl
        ld bc, 320
.xl:    ld (cplim), bc
        ld bc, (cpdx)
        call .clip
        ret c
        ld (cprect), hl
        ld (cpdx), de
        push bc                     ; [bytes or points across]
        ld a, (scmode)
        cp 6
        ld hl, 192
        jr c, .yl
        ld h, 1
        ld l, 0
.yl:    ld bc, (cpdy)               ; down
        ld (cplim), hl
        ld hl, (cprect + 2)
        ld de, (cprect + 6)
        call .clip
        pop ix                      ; IX = across, BC = down
        ret c
        ld a, (scmode)
        cp 6
        jr nc, .cols
        ld (blsl), hl
        ld (bldl), de
        ld (bln), bc
        ld (blm), ix
        ld a, (cprect)
        ld (blsm), a
        ld a, (cpdx)
        ld (bldm), a
        jp blit
.cols:  ld a, l
        ld (blsm), a
        ld a, e
        ld (bldm), a
        ld (blm), bc
        ld (bln), ix
        ld hl, (cprect)
        ld (blsl), hl
        ld hl, (cpdx)
        ld (bldl), hl
        jp blit

; Points HL to DE, in either order, go to BC, all signed, and those from the
; limit up or below 0 aren't there, at either end. HL = the first that is
; copied, DE = where it goes, BC = how many. Carry set if there are none.
.clip:  ld a, h                     ; in order, the smaller in HL
        xor $80
        ld h, a
        ld a, d
        xor $80
        ld d, a
        call blord
        ld a, h
        xor $80
        ld h, a
        ld a, d
        xor $80
        ld d, a
        rla
        ret c                       ; all of it before the edge
        bit 7, h
        jr z, .lo
        push de                     ; -HL of them are: start at 0, which goes
        ex de, hl                   ; that much further on
        ld h, b
        ld l, c
        or a
        sbc hl, de
        ld b, h
        ld c, l
        pop de
        ld hl, 0
        scf
        ret pe                      ; (past 32767)
.lo:    push hl
        ld hl, (cplim)
        dec hl
        or a
        sbc hl, de
        jr nc, .hi
        add hl, de                  ; the last is past the other edge
        ex de, hl
.hi:    pop hl
        ex de, hl
        or a
        sbc hl, de
        ret c
        inc hl                      ; HL = the count, DE = the first
        bit 7, b
        jr z, .right
        add hl, bc                  ; off the left: skip -BC of them
        ld a, h
        or l
        scf
        ret z
        bit 7, h
        scf
        ret nz
        ex de, hl
        or a
        sbc hl, bc
        ex de, hl
        ld bc, 0
.right: push de                     ; [first]
        push hl                     ; [first, count]
        ld hl, (cplim)
        or a
        sbc hl, bc                  ; HL = the room
        jr z, .none
        jr c, .none
        ld d, b
        ld e, c                     ; DE = where to
        pop bc                      ; BC = the count
        or a
        sbc hl, bc
        add hl, bc
        jr nc, .fit
        ld b, h                     ; or the room, if that is less
        ld c, l
.fit:   pop hl
        or a
        ret
.none:  pop hl
        pop hl
        scf
        ret

; "[screen,]" before a bracket: A = the screen's first page.
cpscr:  cp '('
        ld a, (p5draw)
        ret z
        call getbyt
        call p5scr
        push af
        call chkcom
        pop af
        ret
; "(x,y)": two words at HL. A, Z = what follows.
cppt:   call chkopn
        call .num
        call chkcom
        call .num
        jp chkcls
.num:   push hl
        call frmnum
        call intcnv
        pop hl
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        ret

; From converted code: the numbers are in ZXARG, and ZXFORM says which there are
; besides the six coordinates: 1 s, 2 d, 4 c.
zxcpy:  ld a, (scmode)
        cp 5
        jp c, fcerr
        ld a, (zxform)
        ld c, a
        ld hl, zxarg
        rr c
        call zxscn
        ld (blsp), a
        ld de, cprect
        ld b, 8
.lp:    ld a, (hl)
        inc hl
        ld (de), a
        inc de
        djnz .lp
        rr c
        call zxscn
        ld (bldp), a
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (cpdx), de
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (cpdy), de
        rr c
        ld a, 0
        jp nc, cpydo
        call zxbyt
        ld e, a
        jp cpyky
; A = the first page of the screen at HL, if carry is set, or of the one being
; drawn on. Preserves C.
zxscn:  ld a, (p5draw)
        ret nc
        call zxbyt
        ld e, a
        jp p5scr
