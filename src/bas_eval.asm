; Expression evaluation (FRMEVL), operands (EVAL), variables (PTRGET),
; arrays and integer conversions.
;
; FRMEVL works as the ROM's does: each pending operator level is a frame on
; the stack (precedence and relation mask), the left operand of an operator
; is pushed unpacked while its right operand is evaluated, and the operator
; that ends an inner level is passed back (OPPTR) to be looked at again.

PREC_REL        EQU $64             ; relational operators
PREC_NOT        EQU $5A
PREC_NEG        EQU $7D             ; unary minus

; Type checks.
frmnum: call frmevl
chknum: ld a, (valtyp)
        or a
        ret z
        jp tmerr
chkstr: ld a, (valtyp)
        or a
        ret nz
        jp tmerr

; Evaluate an expression at TXTPTR+1... FRMEVL backs up one character so
; it can be called with TXTPTR at the expression's first character.
frmevl: ld hl, (txtptr)
        dec hl
        ld (txtptr), hl
frmchk: xor a
        ld b, a
; A = precedence of the operator waiting for this operand (0: none),
; B = its relation mask. Returns with B = that mask and OPPTR = the operator
; that ended the operand (0 if none).
lpoper: ld c, a
        push bc
        ld b, 1
        call getstk
        call eval
lp_tstop:
        xor a
        ld (opmask), a
        call chrgot
.loprel:
        sub TK_GREATER
        jr c, .endrel
        cp 3
        jr nc, .endrel
        cp 1                        ; > = < to bits 1 2 4
        rla
        ld hl, opmask
        xor (hl)
        cp (hl)
        jp c, snerr                 ; the same relation twice
        ld (hl), a
        call chrget
        jr .loprel
.endrel:
        ld a, (opmask)
        or a
        jr nz, .finrel
        call chrgot
        sub TK_PLUS
        jr c, .qop
        cp 7
        jr nc, .qop
        ld c, a
        or a                        ; '+' with a string on the left
        jr nz, .notcat
        ld a, (valtyp)
        or a
        jp nz, cat
.notcat:
        ld a, c
        add a, a
        add a, c
        ld e, a
        ld d, 0
        ld hl, optab
        add hl, de
.qprec: pop bc                      ; C = waiting precedence
        push bc
        ld a, c
        cp (hl)
        jr nc, lp_unwind_chk
        ld a, (hl)
        cp PREC_REL
        call nz, chknum
        jr lp_doprec
.finrel:
        ld a, (valtyp)              ; mask = relations*2 + string flag
        rla
        ld a, (opmask)
        rla
        ld (opmask), a
        ld hl, (txtptr)
        dec hl
        ld (txtptr), hl
        xor a
        ld (valtyp), a
        ld hl, ptdorl
        jr .qprec
.qop:   ld hl, 0
; Finish this level, checking the right operand is numeric unless the
; waiting operator is a relation.
lp_unwind_chk:
        ld (opptr), hl
        pop bc
        ld a, c
        or a
        ret z
        cp PREC_REL
        ret z
        jp chknum
lp_unwind:
        ld (opptr), hl
        pop bc
        ret

; Push the left operand and operator, evaluate the right operand, apply.
lp_doprec:
        ld a, (hl)                  ; new precedence
        push hl                     ; operator entry
        ld c, a
        ld a, (facsgn)
        ld d, a
        ld a, (facexp)
        ld e, a
        push de
        ld de, (facho)
        push de
        ld de, (facmo)
        push de
        ld a, (opmask)
        ld b, a
        ld a, c
        call lpoper                 ; B = relation mask on return
        pop hl
        ld (argmo), hl
        pop hl
        ld (argho), hl
        pop hl
        ld a, l
        ld (argexp), a
        ld a, h
        ld (argsgn), a
        ld c, a
        ld a, (facsgn)
        xor c
        ld (arisgn), a
        ld a, b
        and 1
        ld (relstr), a
        ld a, b
        srl a
        ld (domask), a
        pop hl                      ; operator entry
        inc hl
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        call jphl
        ld hl, (opptr)              ; the operator that ended the operand
        ld a, h
        or l
        jr z, .none
        pop bc
        push bc
        ld a, c
        cp (hl)
        jr nc, lp_unwind
        jr lp_doprec
.none:  jr lp_unwind

jphl:   jp (hl)

; Operator table: precedence, routine.
optab:  db $79
        dw faddt
        db $79
        dw fsubt
        db $7B
        dw fmultt
        db $7B
        dw fdivt
        db $7F
        dw fpwrt
        db $50
        dw andop
        db $46
        dw orop
ptdorl: db PREC_REL
        dw dorel

; ---- operands ----------------------------------------------------------------
eval:   xor a
        ld (valtyp), a
        call chrget
        jr nc, .e2
.e1:    jp fin
.e2:    call isletc
        jr nc, isvar
        cp '.'
        jr z, .e1
        cp TK_MINUS
        jr z, domin
        cp TK_PLUS
        jr z, eval
        cp '"'
        jp z, strtxt
    cp TK_NOT
        jr nz, .e4
        ld a, PREC_NOT
        ld b, 0
        call lpoper
        call intcnv
        ld a, d
        cpl
        ld d, a
        ld a, e
        cpl
        ld e, a
        jp givabf
.e4:    cp TK_FN
        jp z, fndoer
        cp '&'
        jp z, hocons
        cp $FF
        jr z, isfun
parchk: call chkopn
        call frmevl
        jp chkcls

; A string literal at TXTPTR.
strtxt: ld hl, (txtptr)
        call strlti
st2txt: ld hl, (strng2)
        ld (txtptr), hl
        ret

domin:  ld a, PREC_NEG
        ld b, 0
        call lpoper
        jp negop

isvar:  ld a, 1
        ld (evalflg), a
        call ptrget
        ld (facmo), hl
        ld a, (valtyp)
        or a
        ret nz
ldelt:  ld a, (elpg)                ; FAC = the value at HL
        or a
        jp z, movfm
        nextreg $54, a
        call movfm
        jp txback

; A function: $FF then the function token.
isfun:  call chrget
        ld c, a                     ; token
        call chrget
        ld a, c
        cp FN_LEFTS
        jr c, .cls0
        cp FN_INKEYS
        jr nc, .fingo               ; no arguments here
        call chkopn
        ld a, c
        cp FN_POINT
        jr nc, .fingo
        push bc                     ; LEFT$, RIGHT$, MID$: string, byte
        call frmevl
        call chkcom
        call chkstr
        pop bc
        ld hl, (facmo)
        push hl
        push bc
        call getbyt
        pop bc
        pop hl
        ld b, e                     ; HL = descriptor, B = the number
        ld a, c
        jr .disp
.cls0:  push bc
        call parchk
        pop bc
.fingo: ld a, c
; A = token, HL and B = arguments for LEFT$/RIGHT$/MID$.
.disp:  push af
        push hl
        sub $80
        add a, a
        ld e, a
        ld d, 0
        ld hl, fundsp
        add hl, de
        ld e, (hl)
        inc hl
        ld d, (hl)
        pop hl
        call .go
        pop af
        ld hl, strfns               ; string results are not checked
        ld bc, strfns_end - strfns
        cpir
        ret z
        jp chknum
.go:    ld (faradr), de             ; (HL and B are passed in)
        ld a, d
        cp $60
        jp nc, farrun               ; in a code page
        push de
        pop ix
jpix:   jp (ix)
strfns: db FN_STRS, FN_CHRS, FN_HEXS, FN_LEFTS, FN_RIGHTS, FN_MIDS
        db FN_INKEYS, FN_STRINGS
strfns_end:

; ---- AND, OR, relations --------------------------------------------------------
orop:   ld a, 1
        jr andor
andop:  xor a
andor:  ld (count), a
        call intcnv
        ld (integr2), de
        call movfa
        call intcnv
        ld hl, (integr2)
        ld a, (count)
        or a
        jr nz, .or
        ld a, d
        and h
        ld d, a
        ld a, e
        and l
        ld e, a
        jp givabf
.or:    ld a, d
        or h
        ld d, a
        ld a, e
        or l
        ld e, a
        jp givabf

; Compare ARG (left) with FAC (right) and give -1 (true) or 0.
dorel:  ld a, (relstr)
        or a
        jr nz, .str
        call chknum
        ld a, (argsgn)              ; pack ARG for FCOMP
        or $7F
        ld b, a
        ld a, (argho)
        and b
        ld (argho), a
        ld hl, argexp
        call fcomp
        jr docmp
.str:   call chkstr
        xor a
        ld (valtyp), a
        call frefac                 ; B = length, HL = text (right)
        ld a, b
        ld (dsctmp), a
        ld (dsctmp + 2), hl
        ld hl, (argmo)
        call fretmp                 ; left
        ld a, (dsctmp)
        sub b
        jr z, .stasgn
        ld a, 1
        jr nc, .stasgn
        ld a, (dsctmp)
        ld b, a
        ld a, $FF
.stasgn:
        ld (facsgn), a
        ld de, (dsctmp + 2)
        inc b
.nxt:   dec b
        jr nz, .get
        ld a, (facsgn)
        jr docmp
.get:   ld a, (de)
        ld c, a
        ld a, (hl)
        inc hl
        inc de
        cp c
        jr z, .nxt
        ld a, $FF
        jr nc, docmp
        ld a, 1
; A = sign(FAC - ARG): map to 1/2/4 and test against the relation mask.
docmp:  add a, 1
        rla
        ld hl, domask
        and (hl)
        jr z, .f
        ld a, $FF
.f:     jp float

; ---- variables -----------------------------------------------------------------

; FORPNT = the variable at HL, as PTRGET found it.
setfpt: ld (forpnt), hl
        ld a, (elpg)
        ld (forpg), a
        ret

; A = the character at HL. C if it is a letter or a digit.
isalnm: ld a, (hl)
        cp '0'
        ccf
        ret nc
        cp ':'
        ret c
        cp 'A'
        ccf
        ret nc
        cp 'Z' + 1
        ret

; HL = the place in VARMEM for the name in C, B. Preserves BC, DE.
vmslot: ld a, b
        rrca
        rrca                        ; (a string's bit 7 counts too)
        xor b
        add a, c
        add a, a
        or $80
        ld l, a
        ld h, high varmem
        ret

; Find (or create) the variable named at TXTPTR. Returns HL = VARPNT =
; pointer to its value, ELPG = its page if it is in an array in pages,
; else 0. VALTYP is set from its type.
;
; A simple variable that has been found before, written without spaces, takes
; the quick way: its name is read here and VARMEM says where it is. Nothing
; is changed until that is certain, so anything else can start again below.
ptrget: ld hl, (txtptr)
        ld a, (hl)
        ld c, a                     ; C, B = the name
        sub 'A'
        cp 26
        jr nc, ptrgta
        inc hl
        ld b, 0
        call isalnm
        jr nc, .type
        ld b, a
.rest:  inc hl
        call isalnm
        jr c, .rest
.type:  cp ' '
        jr z, ptrgta
        ld e, 0                     ; E = its type
        cp '$'
        jr nz, .num
        dec e
        set 7, b
        inc hl
        ld a, (hl)
        cp ' '
        jr z, ptrgta
.num:   cp '('                      ; an array, unless SUBFLG forbids them
        jr z, ptrgta
        push hl
        call vmslot
        ld a, (hl)
        inc l
        ld h, (hl)
        ld l, a
        inc h
        dec h
        jr z, .no                   ; nothing remembered
        ld a, (hl)
        inc hl
        cp c
        jr nz, .no
        ld a, (hl)
        cp b
        jr nz, .no
        inc hl
        ld (varpnt), hl
        ld a, e
        ld (valtyp), a
        ld (varnam), bc
        xor a
        ld (elpg), a
        ld (subflg), a
        ld (evalflg), a
        ex de, hl
        pop hl
        ld (txtptr), hl
        ex de, hl
        ret
.no:    pop hl

ptrgta: ld b, 0
        call chrgot
ptrgt1: push af
        ld a, b
        ld (dimflg), a
        pop af
ptrgt2: ld (varnam), a
        call chrgot
        call isletc
        jp c, snerr
        ld b, 0
        xor a
        ld (valtyp), a
        call chrget
        jr c, .issec
        call isletc
        jr c, .nosec
.issec: ld b, a
.eatem: call chrget
        jr c, .eatem
        call isletc
        jr nc, .eatem
.nosec: cp '$'
        jr nz, .notstr
        ld a, $FF
        ld (valtyp), a
        ld a, b
        add a, $80
        ld b, a
        call chrget
.notstr:
        ld c, a
        ld a, b
        ld (varnam + 1), a
        ld a, (subflg)
        or c
        cp '('
        jp z, isary
        xor a
        ld (subflg), a
        ld a, (evalflg)
        ld c, a
        xor a
        ld (evalflg), a
        ld (elpg), a
fndvar: ld hl, (vartab)             ; VARNAM; C = 0: make it (bas_comp.asm)
.lopfn:
        ld de, (arytab)
        or a
        sbc hl, de
        add hl, de
        jr z, .notfns
        ld a, (varnam)
        cp (hl)
        inc hl
        jr nz, .notit
        ld a, (varnam + 1)
        cp (hl)
        jr z, .found
.notit: ld de, 6
        add hl, de
        jr .lopfn
.found: ex de, hl                   ; DE = the name's second byte
        ld bc, (varnam)
        call vmslot                 ; remember where it is
        dec de
        ld (hl), e
        inc l
        ld (hl), d
        inc de
        ex de, hl
        inc hl
        ld (varpnt), hl
        ret
.notfns:
        ld a, c                     ; reading an unset variable: zero,
        or a                        ; without creating it
        ld hl, zero5
        ret nz
        ld hl, (strend)             ; make room for a new entry
        ld (hightr), hl
        ld de, 7
        add hl, de
        ld (highds), hl
        ld hl, (arytab)
        ld (lowtr), hl
        call bltu
        ld hl, (highds)
        ld (strend), hl
        ld hl, (lowds)
        ld (arytab), hl
        ld hl, (lowtr)
        ld a, (varnam)
        ld (hl), a
        inc hl
        ld a, (varnam + 1)
        ld (hl), a
        inc hl
        ld (varpnt), hl
        push hl
        xor a
        ld b, 5
.clr:   ld (hl), a
        inc hl
        djnz .clr
        pop hl
        ret

zero5:  db 0, 0, 0, 0, 0

; An array element. Indices go on the stack, last on top.
isary:  xor a                       ; (EVAL's flag is for simple variables)
        ld (evalflg), a
        ld a, (dimflg)
        ld b, a
        ld a, (valtyp)
        ld c, a
        push bc
        ld b, 0                     ; number of dimensions
.indlop:
        ld hl, (varnam)
        push hl
        push bc
        call intidx                 ; DE = index
        pop bc
        pop hl
        ld (varnam), hl
        pop hl                      ; DIMFLG/VALTYP stay on top
        push de
        push hl
        inc b
        call chrgot
        cp ','
        jr z, .indlop
        ld a, b
        ld (count), a
        call chkcls
        pop bc
        ld a, c
        ld (valtyp), a
        ld a, b
        ld (dimflg), a
isaryc: xor a                       ; (converted code comes here)
        ld (elpg), a
        ld bc, (varnam)             ; ARYMEM: where was it last time?
        call arslot
        ld a, (hl)
        inc hl
        cp c
        jr nz, .srch
        ld a, (hl)
        inc hl
        cp b
        jr nz, .srch
        ld e, (hl)
        inc hl
        ld d, (hl)
        ld hl, (arytab)
        add hl, de
        jr .gotary
.srch:  ld hl, (arytab)
.lopfda:
        ld de, (strend)
        or a
        sbc hl, de
        add hl, de
        jr z, .notfdd
        ld a, (varnam)
        cp (hl)
        jr nz, .next
        inc hl
        ld a, (varnam + 1)
        cp (hl)
        dec hl
        jr z, .found
.next:  push hl
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)
        pop hl
        add hl, de
        jr .lopfda
.found: push hl                     ; remember it
        ld de, (arytab)
        or a
        sbc hl, de
        ex de, hl
        ld bc, (varnam)             ; (its first letter in C)
        call arslot
        ld (hl), c
        inc hl
        ld (hl), b
        inc hl
        ld (hl), e
        inc hl
        ld (hl), d
        pop hl
.gotary:
        ld a, (dimflg)
        or a
        ld e, ERR_DD
        jp nz, error
        ld a, (count)
        push hl
        ld de, 4
        add hl, de
        xor (hl)
        and $7F                     ; (bit 7: in pages)
        pop hl
        jp nz, bserr
        jp .getdef
.notfdd:
        ld de, 1                    ; build a new array at STREND
        ld (curtol), de
        ld a, (varnam)
        ld (hl), a
        inc hl
        ld a, (varnam + 1)
        ld (hl), a
        dec hl
        ld a, (count)
        push hl
        ld de, 4
        add hl, de
        ld (hl), a
        ld b, a
        call getstk
        pop hl
        ld (arypnt), hl
.loppta:
        ld de, 11                   ; default size
        ld a, (dimflg)
        or a
        jr z, .notdim
        pop de
        inc de
.notdim:
        push hl
        ld bc, 5
        add hl, bc
        ld (hl), d
        inc hl
        ld (hl), e
        pop hl
        call umult
        ld (curtol), de
        inc hl
        inc hl
        ld a, (count)
        dec a
        ld (count), a
        jr nz, .loppta
        ld (tmpptr), hl             ; HL + 5 = the end of its header
        ld a, (valtyp)
        or a
        jr nz, .ws
        FAR arydim
        jr c, .zdone                ; its values are in pages
.ws:    ld de, (curtol)             ; HL + 5 * values + 5 = new STREND
        ld h, d
        ld l, e
        add hl, hl
        jp c, bserr
        add hl, hl
        jp c, bserr
        add hl, de
        jp c, bserr
        ld de, (tmpptr)
        add hl, de
        jp c, omerr
        ld bc, 5
        add hl, bc
        jp c, omerr
        push hl
        call reason
        pop hl
        ld (strend), hl
        ld de, (tmpptr)             ; zero the values
        ex de, hl
        ld bc, 5
        add hl, bc                  ; HL = first value byte
.zer:   or a
        sbc hl, de
        add hl, de
        jr z, .zdone
        ld (hl), 0
        inc hl
        jr .zer
.zdone: ld hl, (strend)
        ld de, (arypnt)
        or a
        sbc hl, de                  ; total length
        ex de, hl
        inc hl
        inc hl
        ld (hl), d
        inc hl
        ld (hl), e
        dec hl
        dec hl
        dec hl
        ld a, (dimflg)
        or a
        ret nz
.getdef:
        push hl
        ld de, 4
        add hl, de
        ld a, (hl)
        ld c, a
        and $7F
        ld (count), a
        ld a, c
        and $80
        ld (elpg), a                ; (bit 7: in pages)
        pop hl
        ld de, 0
.inlpnm:
        ld (curtol), de
        pop de                      ; an index
        ld (indice), de
        push hl
        ld bc, 5
        add hl, bc
        ld a, d                     ; index >= size: ?BS ERROR
        cp (hl)
        jr c, .ok
        jp nz, bserr
        inc hl
        ld a, e
        cp (hl)
        jp nc, bserr
.ok:    pop hl
        ld de, (curtol)
        ld a, d
        or e
        ld de, (indice)
        jr z, .nomult
        call umult
        ex de, hl
        ld bc, (indice)
        add hl, bc
        ex de, hl
.nomult:
        inc hl
        inc hl
        ld a, (count)
        dec a
        ld (count), a
        jr nz, .inlpnm
        ld a, (elpg)
        or a
        jr nz, .paged
        push hl                     ; HL + 5 + DE*5
        ld h, d
        ld l, e
        add hl, hl
        add hl, hl
        add hl, de
        pop de
        add hl, de
        ld de, 5
        add hl, de
        ld (varpnt), hl
        ret

; In pages: value DE is value DE mod ARY_PG of page DE / ARY_PG, whose
; number is that far into the list at HL + 5.
.paged: ld bc, 4
        add hl, bc
        ex de, hl
        ld bc, ARY_PG
        or a
.div:   inc de
        sbc hl, bc
        jr nc, .div
        add hl, bc
        ld a, (de)
        ld (elpg), a
        ld d, h
        ld e, l
        add hl, hl
        add hl, hl
        add hl, de
        ld a, h
        add a, $80
        ld h, a
        ld (varpnt), hl
        ret

; HL = the place in ARYMEM for the array named C, B. Preserves BC, DE.
arslot: ld a, b
        rrca                        ; (a string's bit 7 counts too)
        xor b
        add a, c
        and ARYREM - 1
        add a, a
        add a, a
        ld hl, arymem
        add hl, a
        ret

; DE = CURTOL * the 16-bit size at (HL+5) (big-endian). ?BS ERROR on
; overflow. Preserves HL.
umult:  push hl
        ld bc, 5
        add hl, bc
        ld b, (hl)
        inc hl
        ld c, (hl)
        ld hl, 0
        ld de, (curtol)
        ld a, 16
.l:     add hl, hl
        jp c, bserr
        sla e
        rl d
        jr nc, .n
        add hl, bc
        jp c, bserr
.n:     dec a
        jr nz, .l
        ex de, hl
        pop hl
        ret

; ---- integer conversions -------------------------------------------------------
n32768: db $90, $80, $00, $00, $00
intidx: call chrget
intid2: call frmnum
posint: call chknum
        ld a, (facsgn)
        or a
        jp m, fcerr
; DE = the FAC as a signed 16-bit integer, else ?FC ERROR.
intcnv: call chknum
        ld a, (facexp)
        cp $90
        jr nc, .big
        ld de, (facho)              ; the whole part of the top 16 bits:
        ld c, e
        ld e, d
        ld d, c
        sub $81
        jr c, .small                ; (less than 1)
        ld c, a
        ld a, 15
        sub c
        ld b, a
        ld h, d
        ld l, e
        bsrl de, b
        ld a, (facsgn)
        or a
        jp p, .got
        ld c, e                     ; below zero, down to the next whole
        ld a, d                     ; number: is anything left over?
        push af
        bsla de, b
        sbc hl, de                  ; (carry clear from OR A)
        ld de, (facmo)
        ld a, h
        or l
        or d
        or e
        pop de
        ld e, c
        jr z, .neg
        inc de
.neg:   xor a
        sub e
        ld e, a
        sbc a, a
        sub d
        ld d, a
.got:   ld a, d
        ld (facmo), a
        ld a, e
        ld (faclo), a
        ret
.small: ld de, 0
        ld a, (facexp)
        or a
        jr z, .got
        ld a, (facsgn)
        or a
        jp p, .got
        dec de
        jr .got
.big:   ld hl, n32768
        call fcomp
        jp nz, fcerr
        ld de, $8000
        jr .got

; FAC = unsigned 16-bit DE.
givuns: ld c, 0
        jr givint
; FAC = signed 16-bit DE.
givabf: ld c, 0
        bit 7, d
        jr z, givint
        dec c
        ld hl, 0
        or a
        sbc hl, de
        ex de, hl
; FAC = DE, with the sign C.
givint: xor a
        ld (valtyp), a
        ld (facmo), a
        ld (faclo), a
        ld (facov), a
        ld a, $90
        ex de, hl
        inc h
        dec h
        jr nz, .top
        ld h, l
        ld l, 0
        ld a, $88
        inc h
        dec h
        jr nz, .top
        xor a                       ; 0
        ld c, a
        jr .ok
.sh:    add hl, hl
        dec a
.top:   bit 7, h
        jr z, .sh
.ok:    ld (facexp), a
        ld a, c
        ld (facsgn), a
        ld a, h
        ld (facho), a
        ld a, l
        ld (facmoh), a
        ret
; FAC = unsigned byte E.
sngflt: ld d, 0
        jr givabf

; E = a byte expression (0-255); A and flags = the next character.
gtbytc: call chrget
getbyt: call frmnum
conint: call posint
        ld a, d
        or a
        jp nz, fcerr
        jp chrgot

; DE = an address expression (0-65535).
evladr: call frmnum
getadr: ld a, (facsgn)
        or a
        jp m, fcerr
        ld a, (facexp)
        cp $91
        jp nc, fcerr
        call qint
        ld a, (facmo)
        ld d, a
        ld a, (faclo)
        ld e, a
        ret
