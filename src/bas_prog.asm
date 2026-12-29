; The stored program. It is kept in its own 8K Next pages, one of them at a
; time mapped in slot 4 ($8000-$9FFF), so its size is limited only by the
; machine's memory; the variables have slots 5-7 to themselves.
;
; Each page starts with a header (PG_NEXT, PG_END) and then holds whole
; lines, laid out as on a Dragon: link, number, text, 0, and a zero link
; after the last. A line never crosses into the next page, and its link is
; the address of the next line in the same page. The pages are chained in
; line order by PG_NEXT. No page is empty, unless the program is.
;
; TXPAGE is the page in slot 4, and it is always the one TXTPTR is reading
; (when TXTPTR is in BUF, it is any page of the program). So whatever saves
; a text pointer to come back to saves TXPAGE with it, and whatever looks
; elsewhere in the program puts TXPAGE back before reading on. A string
; literal is used where it is, and its descriptor names its page.
;
; The code that maps a second page does so in slot 1, so this file must
; stay in slot 0.

PG_NEXT         EQU $8000           ; the next page, 0 after the last
PG_END          EQU $8001           ; the address of the zero link at its end
PG_TXT          EQU $8008           ; the first line (a zero byte before it)
PG_TOP          EQU $A000

; The pool the pages come from: PGUSED has a byte for each, 0 if it is free.
PG_POOL         EQU 68              ; (48-67 are kept for PMODE 6 and 7)

; ---- the pool ------------------------------------------------------------------
; At start-up: how many pages are there? 96 with 1 MB of memory, 160 with
; one more chip, 224 with 2 MB or more. A page that isn't there doesn't keep
; what is written to it, or is another page as well.
pginit: ld hl, pgused
        ld de, pgused + 1
        ld bc, PG_MAX - 1
        ld (hl), 0
        ldir
        ld a, 96 - PG_POOL
        ld (pgcnt), a
        ld a, 159
        call .try
        ret nz
        ld a, 160 - PG_POOL
        ld (pgcnt), a
        ld a, 223
        call .try
        ret nz
        ld a, 224 - PG_POOL
        ld (pgcnt), a
        ret
.try:   ld hl, $8000                ; Z if page A is there
        nextreg $54, a
        ld (hl), $A5
        nextreg $54, 95
        ld (hl), $5A
        nextreg $54, a
        ld a, (hl)
        cp $A5
        ret nz
        nextreg $54, 95
        ld a, (hl)
        cp $5A
        ret

; A = a free page, now marked with use C. Carry set if there is none.
; Preserves BC, DE, HL.
pgalloc:
        push hl
        push bc
        ld hl, pgused
        ld a, (pgcnt)
        ld b, a
.lp:    ld a, (hl)
        or a
        jr z, .got
        inc hl
        djnz .lp
        pop bc
        pop hl
        scf
        ret
.got:   ld (hl), c
        ld a, (pgcnt)
        sub b
        add a, PG_POOL
        pop bc
        pop hl
        ret                         ; (no carry)

; Free page A. Preserves all but AF.
pgfree: push hl
        ld hl, pgused - PG_POOL
        add hl, a
        ld (hl), 0
        pop hl
        ret

; Free every page with use C. Preserves B, DE.
pgfall: push bc
        ld hl, pgused
        ld b, PG_MAX
.lp:    ld a, (hl)
        cp c
        jr nz, .nx
        ld (hl), 0
.nx:    inc hl
        djnz .lp
        pop bc
        ret

; A = the use of page A (0 for page 0). Preserves the rest.
pguse:  or a
        ret z
        push hl
        ld hl, pgused - PG_POOL
        add hl, a
        ld a, (hl)
        pop hl
        ret

; ---- getting about -------------------------------------------------------------
; Map program page A. Preserves all.
txmap:  ld (txpage), a
        nextreg $54, a
        ret

; HL = the program's first line, its page mapped. Z if there is none.
txfst:  ld a, (prgfst)
        call txmap
        ld hl, PG_TXT
; HL = the address of a line, or of the zero link at the end of a page. Go
; on to the next page if it is the end of this one. Z if it is the end of
; the program (or of a direct command). Preserves BC, DE.
lnchk:  ld a, (hl)
        inc hl
        or (hl)
        dec hl
        ret nz
        bit 7, h
        ret z
        ld a, (PG_NEXT)
        or a
        ret z
        call txmap
        ld hl, PG_TXT
        jr lnchk
; HL = the line after the one at HL. Z if there is none.
lnnext: ld a, (hl)
        inc hl
        ld l, (hl)
        ld h, a
        jr lnchk

; Find line LINNUM. Carry clear: HL = that line. Carry set: not found, HL =
; the first line after it (or the end). FNDLOP looks from HL on.
fndlin:
        call txfst
fndlop:
.skip:  ld a, (PG_NEXT)             ; is it past the start of the next page?
        or a
        jr z, .lp
        ld c, a
        nextreg $54, a
        ld de, (PG_TXT + 2)         ; (big-endian)
        ld a, (linnum)
        sub d
        ld a, (linnum + 1)
        sbc a, e
        ld a, (txpage)
        nextreg $54, a
        jr c, .lp
        ld a, c
        call txmap
        ld hl, PG_TXT
        jr .skip
.lp:    call lnchk
        scf
        ret z                       ; the end of the program
        push hl
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)                  ; DE = this line's number
        ld hl, (linnum)
        ex de, hl
        or a
        sbc hl, de                  ; this - wanted
        pop hl
        ret z
        ccf
        ret c                       ; gone past it
        ld a, (hl)
        inc hl
        ld l, (hl)
        ld h, a
        jr .lp

; HL = the length of the program as on a Dragon, with its last two zeros,
; or $FFFF if it is longer. Preserves TXPAGE.
prglen: ld a, (prgfst)
        ld hl, 2
.pg:    nextreg $54, a
        ld de, (PG_END)
        add hl, de
        ld de, -PG_TXT
        jr c, .carry
        add hl, de                  ; (carry unless HL was below PG_TXT)
        jr .nx
.carry: add hl, de                  ; past 64K: carry if it still is
        jr c, .big
.nx:    ld a, (PG_NEXT)
        or a
        jr nz, .pg
        jr .end
.big:   ld hl, $FFFF
.end:   ld a, (txpage)
        nextreg $54, a
        ret

; ---- changing it ---------------------------------------------------------------
; An empty program: free its pages and start a new one.
prgnew: call lmclr
        ld c, PGU_PROG
        call pgfall
        call pgalloc
        jp c, omerr
        ld (prgfst), a
        call txmap
        ld hl, 0
        ld (PG_NEXT), hl            ; (and the bytes after it)
        ld (PG_TXT - 2), hl
        ld (PG_TXT), hl
        ld hl, PG_TXT
        ld (PG_END), hl
        ret

; Move the lines from HL to the end of this page to a new page after it.
; Preserves HL, TXPAGE. ?OM ERROR if there are no more pages.
pgsplit:
        ld c, PGU_PROG
        call pgalloc
        jp c, omerr
        push hl
        nextreg $51, a              ; the new page, at $2000
        ld c, a
        ld a, (PG_NEXT)
        ld (PG_NEXT - $6000), a
        ld a, c
        ld (PG_NEXT), a
        xor a
        ld (PG_TXT - 1 - $6000), a
        push hl
        ex de, hl
        ld hl, (PG_END)
        or a
        sbc hl, de
        push hl
        ld de, PG_TXT
        add hl, de
        ld (PG_END - $6000), hl
        pop bc
        inc bc                      ; with the zero link
        inc bc
        pop hl
        ld (PG_END), hl
        ld de, PG_TXT - $6000
        push hl
        ldir
        pop hl
        ld (hl), 0
        inc hl
        ld (hl), 0
        nextreg $51, CORE_PAGE + 1
        ld a, (txpage)              ; mend the moved lines' links
        ld c, a
        ld a, (PG_NEXT)
        nextreg $54, a
        ld hl, PG_TXT
        call chead
        ld a, c
        nextreg $54, a
        pop hl
        ret

; Mend the links from the line at HL to the end of the page (its zero link
; must be the first there is), by finding the
; zero that ends each line. Preserves BC.
chead:  ld a, (hl)
        inc hl
        or (hl)
        dec hl
        ret z
        push hl
        inc hl
        inc hl
        inc hl
        inc hl
.z:     ld a, (hl)
        inc hl
        or a
        jr nz, .z
        ex de, hl                   ; DE = next line
        pop hl
        ld (hl), d
        inc hl
        ld (hl), e
        ex de, hl
        jr chead

; Take out the lines from HL up to DE, in this page. If nothing is left of
; the page, PGDROP drops it.
pgcut:  push hl
        ld hl, (PG_END)
        or a
        sbc hl, de
        ld b, h
        ld c, l
        inc bc                      ; the zero link too
        inc bc
        pop hl
        push hl
        ex de, hl
        ldir
        dec de
        dec de
        ld (PG_END), de
        pop hl
        push hl
        call chead
        pop hl
        ret
; If this page is empty, unchain and free it, unless it is the only one.
; The first page is mapped then.
pgdrop: ld hl, (PG_END)
        ld de, PG_TXT
        or a
        sbc hl, de
        ret nz
        ld a, (PG_NEXT)
        ld e, a                     ; E = the page after it
        ld a, (txpage)
        ld d, a                     ; D = this page
        ld a, (prgfst)
        cp d
        jr nz, .find
        ld a, e
        or a
        ret z                       ; the only page
        ld (prgfst), a
        jr .free
.find:  nextreg $54, a              ; the page before it
        ld a, (PG_NEXT)
        cp d
        jr nz, .find
        ld a, e
        ld (PG_NEXT), a
.free:  ld a, d
        call pgfree
        ld a, (prgfst)
        jp txmap

; Carry set if the page has no room for DE more bytes. Preserves DE, HL.
pgroom: push hl
        ld hl, (PG_END)
        add hl, de
        push de
        ld de, -(PG_TOP - 1)        ; end + 2 + DE must not pass PG_TOP
        add hl, de
        pop de
        pop hl
        ret

; Insert the line in BUFLNM/BUF-1 (A = its length + 4, LINNUM = its
; number), replacing any old line with that number. An empty line only
; deletes. When lines come from a file, INSNUM is the last one's number (else
; $FFFF), and the search starts there if this one belongs after it.
insln:
        ld (count), a
        call lmclr
        ld hl, (linnum)
        ld de, (insnum)
        or a
        sbc hl, de
        ld hl, $FFFF
        ld (insnum), hl
        jr c, .all
        ld a, (inspg)
        call txmap
        ld hl, (insad)
        call fndlop
        jr .fnd
.all:   call fndlin
.fnd:
        jr c, .nodel
        push hl
        ld d, (hl)
        inc hl
        ld e, (hl)                  ; DE = the next line
        pop hl
        call pgcut
.nodel: ld a, (BUF - 1)             ; empty line? then only delete
        or a
        jr z, pgdrop
        ld a, (count)
        ld e, a
        ld d, 0
        call pgroom
        jr nc, .ins
        push de                     ; no room: move what follows to a new page
        call pgsplit
        pop de
        call pgroom
        jr nc, .ins
        ld a, (PG_NEXT)             ; still none: it starts that page
        call txmap
        ld hl, PG_TXT
.ins:   push hl                     ; make room at HL
        push de
        ex de, hl                   ; DE = the place
        ld hl, (PG_END)
        push hl
        or a
        sbc hl, de
        ld b, h
        ld c, l
        inc bc
        inc bc                      ; BC = bytes to move
        pop hl
        inc hl                      ; HL = the last of them
        pop de
        push hl
        add hl, de
        dec hl
        ld (PG_END), hl
        inc hl
        ex de, hl                   ; DE = where it goes
        pop hl
        lddr
        pop de
        push de
        ld hl, nzlink - 1           ; two dummy link bytes, then BUFLNM
        ld a, (count)
        ld c, a
        ld b, 0
        ldir
        ld hl, (linnum)
        ld (insnum), hl
        ld a, (txpage)
        ld (inspg), a
        pop hl
        ld (insad), hl
        jp chead

        ASSERT $ <= $2000
