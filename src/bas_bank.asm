; Strings and number arrays in Next pages, for when BASIC's own 24K is not
; enough. They use the same pool of pages as the program (bas_prog.asm),
; and like it are reached through slot 4.
;
; Strings: after CLEAR n with n of 8192 or more, string space is a chain of
; pages (the heap) instead of the top of the workspace. A new string is put
; together in STRBUF, and HPPUT then stores it in the heap. There, each
; string is a block: two bytes that are zero except during a garbage
; collection, the length, the text. A block never crosses into the next
; page. The descriptor points at the text and names its page.
;
; Arrays: a number array too big for the workspace keeps its header there,
; with bit 7 of the number of dimensions set, and after the sizes, in place
; of the values, a byte for each page that holds them: 1638 values a page.

; ---- the heap --------------------------------------------------------------
HP_FST          EQU $8003           ; the first block in a page
HP_USE          EQU 7600            ; what a page is reckoned to hold

; Store the string in STRBUF that DSCTMP describes, and complete DSCTMP.
; Collects garbage if there is no room; ?OS ERROR if there still is none.
hpput:  ld a, (dsctmp)
        or a
        jr nz, .some
        ld (dsctmp + 4), a          ; an empty string needs no text
        ret
.some:  xor a
        ld (garbfl), a
hpput2: ld a, (dsctmp)              ; (CHAIN: GARBFL is set, no collecting)
        ld e, a
        ld d, 0
        inc de
        inc de
        inc de                      ; DE = the block's size
        ld hl, (hpptr)
        add hl, de
        jr c, .full
        ld bc, -(PG_TOP + 1)
        add hl, bc
        jr c, .full
        ld a, (hpcur)
        nextreg $54, a
        ld (dsctmp + 4), a
        ld de, (hpptr)
        xor a
        ld (de), a
        inc de
        ld (de), a
        inc de
        ld hl, dsctmp
        ldi                         ; the length
        ld a, d
        ld (dsctmp + 2), a
        ld a, e
        ld (dsctmp + 3), a
        ld hl, strbuf
        ld a, (dsctmp)
        ld c, a
        ld b, 0
        ldir
        ld (hpptr), de
        jp txback
.full:  ld a, (hpcur)               ; on to the next page
        nextreg $54, a
        ld a, (PG_NEXT)
        or a
        jr z, .last
        ld hl, (hpptr)
        ld (PG_END), hl
        ld (hpcur), a
        ld hl, HP_FST
        ld (hpptr), hl
        jr hpput2
.last:  ld a, (garbfl)
        or a
        ld e, ERR_OS
        jp nz, error
        dec a
        ld (garbfl), a
        call hpgc
        jr hpput2

; Collect the heap's garbage, in one pass: first every descriptor writes
; its own address at the head of its block, then the blocks that got one
; move down over the ones that did not, and their descriptors follow.
hpgc:   push ix
        ld a, (hpcur)
        nextreg $54, a
        ld hl, (hpptr)
        ld (PG_END), hl
        ld hl, .mark
        ld (walkfn), hl
        call strwlk
        ld a, (hpfst)
        ld c, a                     ; C = the page moved to (slot 1)
        nextreg $51, a
        ld de, HP_FST               ; DE = the place in it
.page:  ld (hpsrc), a               ; the page moved from (slot 4)
        nextreg $54, a
        ld hl, (PG_END)
        ld (hpend), hl
        ld a, (PG_NEXT)
        ld (hpnxt), a
        ld hl, HP_FST
.blk:   push de
        ld de, (hpend)
        or a
        sbc hl, de
        add hl, de
        pop de
        jr z, .pgend
        push hl
        pop ix
        ld b, (ix + 2)              ; B = the length
        ld a, (ix + 1)
        or a
        jr nz, .live
        ld a, b                     ; garbage: step over it
        add hl, a
        inc hl
        inc hl
        inc hl
        jr .blk
.live:  push hl
        ld l, b                     ; room for it in this page?
        ld h, 0
        add hl, de
        push bc
        ld bc, 3 - (PG_TOP + 1)
        add hl, bc
        pop bc
        jr nc, .fits
        ld (PG_END - $6000), de
        ld a, (PG_NEXT - $6000)
        ld c, a
        nextreg $51, a
        ld de, HP_FST
.fits:  pop hl
        ld a, (hl)                  ; IX = its descriptor
        ld (hl), 0
        inc hl
        push hl
        ld h, (hl)
        ld l, a
        push hl
        pop ix
        pop hl
        ld (hl), 0
        dec hl
        ld (ix + 4), c
        push bc
        push hl
        ld hl, 3
        add hl, de
        ld (ix + 2), h
        ld (ix + 3), l
        pop hl
        ld a, d                     ; move the block, by way of slot 1
        sub $60
        ld d, a
        ld c, b
        ld b, 0
        inc bc
        inc bc
        inc bc
        ldir
        ld a, d
        add a, $60
        ld d, a
        pop bc
        jr .blk
.pgend: ld a, (hpcur)               ; was that the last page in use?
        ld hl, hpsrc
        cp (hl)
        ld a, (hpnxt)
        jp nz, .page
        ld a, c
        ld (hpcur), a
        ld (hpptr), de
        nextreg $51, CORE_PAGE + 1
        pop ix
        jp txback
.mark:  ld a, (ix + 0)
        or a
        ret z
        ld a, (ix + 4)
        call pguse
        cp PGU_STR
        ret nz
        ld a, (ix + 4)
        nextreg $54, a
        ld h, (ix + 2)
        ld l, (ix + 3)
        dec hl
        dec hl
        push ix
        pop de
        ld (hl), d
        dec hl
        ld (hl), e
        ret

; B = the pages a heap for n characters takes, n in the FAC. ?OM ERROR if
; there are not that many.
hpneed: call get32
        ld a, (rfpos + 3)
        or a
        jp nz, omerr
        ld b, a
        ld a, (rfpos + 2)
        ld c, a
        ld hl, (rfpos)
        ld de, HP_USE
.sub:   inc b
        jp z, omerr
        or a
        sbc hl, de
        ld a, c
        sbc a, 0
        ld c, a
        jr nc, .sub
        ld hl, pgused               ; free, or freed by CLEAR
        ld de, (pgcnt - 1)          ; D = pages in the pool
        ld e, 0
.cnt:   ld a, (hl)
        cp PGU_PROG
        jr z, .nx
        cp PGU_SCR
        jr z, .nx
        inc e
.nx:    inc hl
        dec d
        jr nz, .cnt
        ld a, e
        cp b
        ret nc
        jp omerr

; Make a new heap of B pages (none if B is 0) and free the old one, and the
; arrays. CLEARC must follow.
hpset:  call cpdrop
        ld c, PGU_STR
        call pgfall
        ld c, PGU_ARY
        call pgfall
        ld e, 0                     ; E = the page after
        inc b
        jr .nx
.lp:    ld c, PGU_STR
        call pgalloc
        nextreg $54, a
        ld hl, PG_NEXT
        ld (hl), e
        ld e, a
.nx:    djnz .lp
        ld a, e
        ld (hpfst), a
        jp txback

; BCDE = the characters the heap has room for (nearly: each string takes
; three more, and a little is lost at the end of a page).
hproom: ld hl, PG_TOP
        ld de, (hpptr)
        or a
        sbc hl, de
        ex de, hl
        ld c, 0
        ld a, (hpcur)
.pg:    nextreg $54, a
        ld a, (PG_NEXT)
        or a
        jr z, .end
        inc c
        jr .pg
.end:   call txback
        ld a, c                     ; 8K for each page not reached yet
        and 7
        rrca
        rrca
        rrca
        add a, d
        ld d, a
        ld a, c
        rra
        rra
        rra
        and $1F
        adc a, 0
        ld c, a
        ld b, 0
        ret

; ---- arrays ----------------------------------------------------------------
; A new number array: should its values go in pages? ARYPNT = its header,
; TMPPTR + 5 = the end of that, CURTOL = the number of values. Carry clear:
; no, nothing is done. Carry set: they are there, all zero, and STREND is
; set. They go in pages if they would leave the workspace less than 8K free
; (512 bytes, for an array under 512 bytes) and there are enough pages.
arydim: ld hl, (curtol)             ; C:HL = bytes
        ld d, h
        ld e, l
        ld c, 0
        add hl, hl
        rl c
        add hl, hl
        rl c
        add hl, de
        ld a, c
        adc a, 0
        jr nz, .pages
        ld b, 2                     ; B = 256ths to be left
        ld a, h
        cp b
        jr c, .small
        ld b, $20
.small: ld de, (tmpptr)
        add hl, de
        jr c, .pages
        ex de, hl
        ld hl, 0
        add hl, sp
        or a
        sbc hl, de
        jr c, .pages
        ld a, h
        cp b
        ret nc
.pages: ld hl, (curtol)
        ld de, ARY_PG
        ld b, 0                     ; B = pages
.div:   inc b
        or a
        sbc hl, de
        jr z, .cnt
        jr nc, .div
.cnt:   ld hl, pgused               ; are there that many?
        ld a, (pgcnt)
        ld c, a
        ld e, 0
.ct:    ld a, (hl)
        or a
        jr nz, .ct2
        inc e
.ct2:   inc hl
        dec c
        jr nz, .ct
        ld a, e
        cp b
        jr nc, .fits
        call cpyield                ; converted lines have some
        jr nz, .cnt
        or a
        ret
.fits:
        ld hl, (tmpptr)
        ld de, 5
        add hl, de
        push hl                     ; the list of pages
        ld e, b
        add hl, de
        push hl
        call reason
        pop hl
        ld (strend), hl
        pop hl
.new:   ld c, PGU_ARY
        call pgalloc
        ld (hl), a
        inc hl
        nextreg $54, a
        push hl
        push bc
        ld hl, $8000
        ld de, $8001
        ld bc, $1FFF
        ld (hl), 0
        ldir
        pop bc
        pop hl
        djnz .new
        call txback
        ld hl, (arypnt)
        ld de, 4
        add hl, de
        set 7, (hl)
        scf
        ret
