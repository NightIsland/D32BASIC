; Program editing commands: DEL, RENUM, EDIT.

; DEL line, DEL from-to, DEL -to, DEL from-
st_del: jp z, fcerr
        call linget
        ld hl, (linnum)
        ld (tmpptr), hl             ; the first line to delete
        call chrgot
        jr z, .src
        cp TK_MINUS
        ret nz                      ; NEWSTT gives the ?SN ERROR
        call chrget
        jr z, .toend
        call linget
        call chrgot
        jp nz, snerr
        jr .src
.toend: ld a, $FF
        ld (linnum + 1), a
.src:   ld hl, (linnum)
        push hl
        ld hl, (tmpptr)
        ld (linnum), hl
        call fndlin
        pop de
        ld (linnum), de             ; page by page
.pg:    push hl                     ; the first line to go in this page
.lp:    ld a, (hl)
        inc hl
        or (hl)
        dec hl
        jr z, .cut                  ; (Z) the rest of the page goes
        push hl
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)
        ld hl, (linnum)
        or a
        sbc hl, de                  ; carry: this line is beyond the range
        pop hl
        jr c, .cut                  ; (NZ)
        ld a, (hl)
        inc hl
        ld l, (hl)
        ld h, a
        jr .lp
.cut:   ex de, hl                   ; DE = the first line kept
        pop hl
        ld a, 0
        jr c, .do
        ld a, (PG_NEXT)             ; there may be more in the next page
.do:    push af
        call pgcut
        call pgdrop
        pop af
        ld hl, PG_TXT
        or a
        jr z, .done
        call txmap
        jr .pg
.done:  call cpdrop
        call runc
        jp ready

st_exec:
        jp st_unimpl

; EDIT line: the Dragon's line editor. Subcommands (n = an optional count):
; n<space> move right, nD delete, nC change, I insert, X add at the end,
; H cut here and add, nK<c> delete up to c, nS<c> move to c, n<left>
; move left, L list and restart, A start again, E or ENTER save, Q quit.
; While inserting, ENTER saves and SHIFT-up/'_' (escape) stops inserting.
EDESC           EQU $1B
EDDEL           EQU 8
st_edit:
        call linget
        call chrgot
        jp nz, snerr
        pop hl                      ; EDIT ends in the line-entry code
edita:  ld a, 1
        ld (edtlst), a
        call fndlin
        jp c, ulerr
        call dcrnch
        ld hl, BUF
        ld b, 0
.len:   ld a, (hl)
        or a
        jr z, .lend
        inc hl
        inc b
        jr .len
.lend:  ld a, b
        ld (edtlen), a
edtpln: ld hl, (linnum)
        call linprt
        call outspc
        ld hl, BUF
        ld a, (edtlst)
        or a
        jr nz, elstit
edtsub: ld b, 0                     ; the count
.rep:   call editin
        call isdigc
        jr c, .ndg
        sub '0'
        ld c, a
        ld a, b
        add a, a
        ld b, a
        add a, a
        add a, a
        add a, b
        add a, c
        ld b, a
        jr .rep
.ndg:   inc b                       ; a count of 0 is 1
        dec b
        jr nz, .cnt
        inc b
.cnt:   cp 'A'
        jr nz, .l
        call crdo
        jr edita
.l:     cp 'L'
        jr nz, editcr
elstit: call edtprt
        xor a
        ld (edtlst), a
        call crdo
        jr edtpln
editcr: cp 13
        jr nz, edte
        call edtprt
edtend: call crdo
        ld hl, BUF
        ld (txtptr), hl
        ld hl, $FFFF
        ld (curlin), hl
        jp edtent
edte:   cp 'E'
        jr z, edtend
        cp 'Q'
        jr nz, edtsb
        call crdo
        jp ready
edtsb:  call dosubc
        jr edtsub

; One subcommand: A = its letter, B = its count, HL = the place in BUF.
dosubc: cp ' '
        jp z, eplop
        cp 'D'
        jr z, .del
        cp 'C'
        jr z, .chg
        cp 'I'
        jr z, editi
        cp 'X'
        jr z, editx
        cp 'H'
        jr z, .hack
        cp EDDEL
        jr z, .back
        cp 'K'
        jr z, .kill
        cp 'S'
        ret nz                      ; anything else is ignored
        xor a                       ; S: the same as K but no deleting
.kill:  ld c, a                     ; C = 0: search only
        call editin
        ld d, a                     ; D = the character to find
.srch:  ld a, (hl)
        or a
        ret z
        inc c
        dec c
        jr nz, .isk
        call chrout
        inc hl
        jr .nok
.isk:   call delchr
.nok:   ld a, (hl)
        cp d
        jr nz, .srch
        djnz .srch
        ret
.del:   ld a, (hl)
        or a
        ret z
        call delchr
        djnz .del
        ret
.chg:   ld a, (hl)
        or a
        ret z
        call editin
        jr nc, .chg                 ; ENTER, escape and delete are ignored
        ld (hl), a
        inc hl
        call chrout
        djnz .chg
        ret
.back:  call goback
        djnz .back
        ret
.hack:  ld (hl), 0
        push hl
        ld de, BUF
        or a
        sbc hl, de
        ld a, l
        ld (edtlen), a
        pop hl
editx:  call edtprt
editi:  call editin
        cp 13
        jr nz, .nocr
        pop de                      ; ENTER: end the edit
        jp editcr
.nocr:  cp EDESC
        ret z
        cp EDDEL
        jr nz, .ins
        ld de, BUF
        or a
        sbc hl, de
        add hl, de
        jr z, editi
        call goback
        call delchr
        jr editi
.ins:   ld c, a
        ld a, (edtlen)
        cp BUFLEN
        jr z, editi                 ; full: only ENTER or escape now
        ld d, h                     ; DE = the place
        ld e, l
.end:   ld a, (hl)                  ; find the end
        or a
        jr z, .mv
        inc hl
        jr .end
.mv:    ld a, (hl)                  ; move up a byte, the zero first
        inc hl
        ld (hl), a
        dec hl
        ld a, l
        cp e
        jr nz, .nx
        ld a, h
        cp d
        jr z, .put
.nx:    dec hl
        jr .mv
.put:   ld (hl), c
        inc hl
        ld a, c
        call chrout
        ld a, (edtlen)
        inc a
        ld (edtlen), a
        jr editi

; Print the rest of the line, or B characters of it (EPLOP).
edtprt: ld b, BUFLEN
eplop:  ld a, (hl)
        or a
        ret z
        call chrout
        inc hl
        djnz eplop
        ret

; Delete the character at HL.
delchr: push hl
        push de
        ld a, (edtlen)
        dec a
        ld (edtlen), a
        ld d, h
        ld e, l
.lp:    inc hl
        ld a, (hl)
        ld (de), a
        inc de
        or a
        jr nz, .lp
        pop de
        pop hl
        ret

; Move back one character (not before the start).
goback: push de
        ld de, BUF
        or a
        sbc hl, de
        add hl, de
        pop de
        ret z
        dec hl
        ld a, EDDEL
        jp chrout

; A key for the editor: carry clear for ENTER, escape and delete, carry set
; for a printable character. Others are ignored; SHIFT-up ('_') is escape.
editin: push bc
        push de
        push hl
.get:   call inchr
        cp 127
        jr nc, .get
        cp '_'
        jr nz, .ne
        ld a, EDESC
.ne:    cp 13
        jr z, .low
        cp EDESC
        jr z, .low
        cp EDDEL
        jr z, .low
        cp ' '
        jr c, .get
        scf
.low:   pop hl
        pop de
        pop bc
        ret

fn_usr:
fn_unimpl:
        jp fcerr
