; Detokenising (DCRNCH) and LIST.

; DCRNCH: expand the program line at HL into BUF as ASCII, zero-terminated.
; Returns HL = the line's link address (unchanged by this routine's caller).
dcrnch:
        ld de, BUF
        xor a
        ld (de), a
        inc hl
        inc hl
        inc hl
        inc hl
.lp:    ld a, (hl)
        inc hl
        or a
        ret z
        jp m, .tok
        cp ':'                      ; drop the ':' before ELSE and '
        jr nz, .ch
        ld a, (hl)
        cp TK_ELSE
        jr z, .lp
        cp TK_SNGQ
        jr z, .lp
        ld a, ':'
.ch:    call bufchr
        jr .lp
.tok:   cp $FF
        jr z, .fn
        sub $80
        cp NUM_NORMAL
        jr nc, .bad
        ld ix, reslst
        jr .find
.fn:    ld a, (hl)
        inc hl
        sub $80
        cp NUM_FUN
        jr nc, .bad
        ld ix, funlst
.find:  or a
        jr z, .copy
.sk:    bit 7, (ix+0)
        inc ix
        jr z, .sk
        dec a
        jr nz, .sk
.copy:  ld a, (ix+0)
        inc ix
        ld c, a
        call bufchr
        bit 7, c
        jr z, .copy
        jr .lp
.bad:   ld a, '!'
        jr .ch

; Store A (bit 7 cleared) at DE in BUF unless BUF is full; keep a zero after.
bufchr:
        push hl
        ld hl, -(BUF + BUFLEN - 1)
        add hl, de
        pop hl
        ret c
        and $7F
        ld (de), a
        inc de
        xor a
        ld (de), a
        ret

; LIST [from][-[to]]
; LLIST: LIST to the printer. There is none, so the listing goes nowhere.
st_llist:
        push af
        ld a, 2
        ld (devnum), a
        pop af
st_list:
        push af
        call linget
        ld a, (txpage)
        push af
        call fndlin
        ld (lstptr), hl
        ld a, (txpage)
        ld (lstpg), a
        pop af
        call txmap
        pop af
        jr z, .toend
        call chrgot
        jr z, .go
        cp TK_MINUS
        ret nz
        call chrget
        jr z, .toend
        call linget
        jr z, .go
        ret
.toend: ld hl, $FFFF
        ld (linnum), hl
.go:    pop hl                      ; never return to NEWSTT
        ld a, (lstpg)
        call txmap
.lp:    call condcr
        ld a, (txpage)              ; BREAK: CONT needs the statement's page
        push af
        ld a, (txtbpg)
        call txmap
        call iscntc
        pop af
        call txmap
        ld hl, (lstptr)
        call lnchk
        jr nz, .notend
.end:   xor a
        ld (devnum), a
        jp ready
.notend:
        push hl
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)                  ; DE = line number
        ld hl, (linnum)
        or a
        sbc hl, de
        pop hl
        jr c, .end
        push hl
        ex de, hl
        call linprt
        call outspc
        pop hl
        push hl
        call dcrnch
        pop hl
        ld a, (hl)                  ; follow the link
        inc hl
        ld l, (hl)
        ld h, a
        ld (lstptr), hl
        ld hl, BUF
        call strout
        jr .lp
