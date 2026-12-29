; The routines at the start of every page of converted lines (bas_comp.asm).
; They are called from the code after them. Many take what they need from
; the bytes after the call. "dw text / db page" is a place in the program.
;
; Only what is always mapped may be used here, and another page may only
; be mapped in slot 4 by jumping to the core (CPGO and the rest, basic.asm).

; ---- jumps -----------------------------------------------------------------------
; dw address / db page: go there.
rt_far: pop hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld a, (hl)
        ex de, hl
; Go to HL in page A. (Every page has this code, so it goes on.)
rt_go:  ld de, txpage
        ex de, hl
        cp (hl)
        ex de, hl
        jr z, .same
        ld (de), a
        nextreg $54, a
.same:  jp (hl)

; To line dw, or the line at dw in page db, for the first time (CLINKN).
rt_linkn:
        pop hl
        jp cplnkn
rt_linkt:
        pop hl
        jp cplnkt

; Look at the keyboard, for BREAK, INKEY$ and PEEK(135). After the call: a JR,
; then the statement's place, for CONT.
rt_poll:
        ld a, (kb_head)
        ld hl, kb_tail
        cp (hl)
        ret z
        pop de
        ld h, d
        ld l, e
        inc hl
        inc hl
        jp cppoll

; ---- the interpreter -------------------------------------------------------------
; dw txtbeg, before its first character, its end / db page: do a statement.
rt_istmt:
        pop hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (txtbeg), de
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (txtptr), de
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (cstend), de
        ld a, (txpage)
        ld (cretpg), a
        ld a, (hl)
        ld (txtbpg), a
        inc hl
        ld (cretad), hl
        jp cpstmt

; dw txtbeg, before the first statement / db page: do the line.
rt_line:
        pop hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (txtbeg), de
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (txtptr), de
        ld a, (hl)
        ld (txtbpg), a
        jp cpgone

; dw text / db page: the end of the program.
rt_end: pop hl
; Go on in the interpreter at the place HL points to.
rt_text:
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld a, (hl)
        ld (txtptr), de
        jp cpnew

; dw text - 1 / db page: FAC = an operand.
rt_iopnd:
        pop hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (txtptr), de
        ld c, (hl)
        inc hl
        push hl
        jp cpeval

; dw text, its end / db page: FAC = an expression.
rt_inum:
        pop hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (txtptr), de
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (cstend), de
        ld c, (hl)
        inc hl
        push hl
        jp cpexpr

; ---- GOSUB, RETURN, ON -----------------------------------------------------------
; dw text / db page / the jump. The entry on the stack is an interpreter's,
; so that its RETURN works, but the return address under it is CPRETS, with
; the way back into the code under that.
rt_gosub:
        ld b, 6
        call getstk
        pop hl                          ; the place
        ld d, h
        ld e, l
        add de, 9
        ld b, d                         ; BC = the way back,
        ld c, e
        add de, -6                      ; DE = the jump
rt_gsb: ld a, (txpage)
        push af
        inc sp
        push bc
        ld bc, cprets
        push bc
        ld c, (hl)
        inc hl
        ld b, (hl)
        inc hl
        ld a, (hl)
        push af
        inc sp
        push bc
        ld hl, (curlin)
        push hl
        dec sp
        ld hl, 0
        add hl, sp
        ld (hl), TK_SUB
        ex de, hl
        jp (hl)

rt_ret: ld hl, 0
        add hl, sp
        ld bc, FORSIZ
.for:   ld a, (hl)
        cp TK_FOR
        jr nz, .sub
        add hl, bc
        jr .for
.sub:   ld sp, hl
        cp TK_SUB
        ld e, ERR_RG
        jp nz, error
        inc sp
        pop hl
        ld (curlin), hl
        pop hl
        ld (txtptr), hl
        dec sp
        pop bc                          ; B = the page
        pop hl
        ld de, cprets
        or a
        sbc hl, de
        jr nz, .int
        pop hl
        dec sp
        pop af
        or a
        jp nz, rt_go
        ld a, b                         ; its copy has gone (CPYIELD)
        jp cpnew
.int:   add hl, de                      ; it came from the interpreter
        push hl
        ld a, b
        jp strt2

; ON: the number, 0-255, in the FAC to CPVAL.
rt_onv: call posint
        ld a, d
        or a
        jp nz, fcerr
        ld a, e
        ld (cpval), a
        ret
; db how many / that many jumps.
rt_on:  pop hl
        call rt_pick
        jr c, .go
        ex de, hl
.go:    jp (hl)
; dw text / db page / db how many / the jumps.
rt_ongs:
        ld b, 6
        call getstk
        pop hl
        push hl
        inc hl
        inc hl
        inc hl
        call rt_pick
        jr nc, .none
        ld b, d
        ld c, e
        ex de, hl                       ; DE = the jump, BC = after them all
        pop hl
        jp rt_gsb
.none:  pop hl
        ex de, hl
        jp (hl)
; HL = the number of jumps. DE = what follows them, and with carry set
; HL = the one wanted.
rt_pick:
        ld a, (cpval)
        ld c, (hl)
        inc hl
        ld d, c
        ld e, 6
        mul d, e
        ex de, hl
        add hl, de
        ex de, hl                       ; HL = the first, DE = after them
        dec a                           ; (0 becomes 255)
        cp c
        ret nc
        ld b, d
        ld c, e
        ld d, a
        ld e, 6
        mul d, e
        add hl, de
        ld d, b
        ld e, c
        scf
        ret

; ---- FOR, NEXT -------------------------------------------------------------------
; The entries are the interpreter's (see ST_FOR), with the start of the loop's
; code and its page at the end.
; HL = the variable, FAC = its first value / dw text / db page.
rt_for1:
        call movmf
        ld (forpnt), hl
        ex de, hl
        pop bc
        ld hl, 0                        ; is there one for it already?
        add hl, sp
.lp:    ld a, (hl)
        cp TK_FOR
        jr nz, .new
        inc hl
        ld a, (hl)
        inc hl
        cp e
        jr nz, .nx
        ld a, (hl)
        cp d
        jr nz, .nx
        add hl, FORSIZ - 2
        ld sp, hl
        jr .new
.nx:    add hl, FORSIZ - 2
        jr .lp
.new:   push bc
        ld b, 11
        call getstk
        pop hl
        push af                         ; three bytes, filled in below
        inc sp
        push af
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld a, (hl)
        inc hl
        push af
        inc sp
        push de
        ld de, (curlin)
        push de
        jp (hl)
; FAC = the limit.
rt_for2:
        pop de
        ld hl, -5
        add hl, sp
        ld sp, hl
        call movmf
        ex de, hl
        jp (hl)
; STEP 1, or the FAC.
rt_for1s:
        ld hl, fone
        call movfm
rt_for3:
        call sign
        pop de
        ld hl, -6
        add hl, sp
        ld sp, hl
        push af
        call movmf
        add hl, 5
        pop af
        ld (hl), a
        ld hl, (forpnt)
        push hl
        dec sp
        ld hl, 0
        add hl, sp
        ld (hl), TK_FOR
        add hl, FORSIZ - 3
        ld (hl), e                      ; the loop starts here
        inc hl
        ld (hl), d
        inc hl
        ld a, (txpage)
        ld (hl), a
        ex de, hl
        jp (hl)

; dw variable, or 0 / dw txtbeg / db page.
rt_next:
        pop hl
        ld (cpsav), hl
        ld a, (kb_head)
        ld de, kb_tail
        ex de, hl
        cp (hl)
        ex de, hl
        jr nz, .key
.go:    ld e, (hl)
        inc hl
        ld d, (hl)
        ld hl, 0
        add hl, sp
.lp:    ld a, (hl)
        cp TK_FOR
        ld a, ERR_NF
        jr nz, .err
        ld a, d
        or e
        jr z, .got
        inc hl
        ld a, (hl)
        inc hl
        cp e
        jr nz, .nx
        ld a, (hl)
        cp d
        jr z, .got2
.nx:    add hl, FORSIZ - 2
        jr .lp
.key:   inc hl
        inc hl
        ld de, .key2
        jp cppoll
.key2:  ld hl, (cpsav)
        jr .go
.err:   ld e, a
        jp error
.got2:  dec hl
        dec hl
.got:   ld sp, hl
        inc hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (forpnt), de
        call movfm                      ; the step
        add hl, 5
        ld a, (hl)
        ld (facsgn), a
        ld hl, (forpnt)
        call fadd
        ld hl, (forpnt)
        call movmf
        ld hl, 9
        add hl, sp
        call fcomp                      ; A = sign(variable - limit)
        ld hl, 8
        add hl, sp
        sub (hl)
        jr z, .done
        add hl, 6
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (curlin), de
        push hl                         ; (HL = the text's place)
        add hl, 3
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld a, (hl)
        pop hl
        or a
        jp z, rt_text                   ; the interpreter's FOR
        ex de, hl
        jp rt_go
.done:  add hl, FORSIZ - 8
        ld sp, hl
        ld hl, (cpsav)
        add hl, 5
        jp (hl)

; ---- sums ------------------------------------------------------------------------
; Put the FAC on the stack as the left operand.
rt_push:
        pop de
        ld hl, (facmo)
        push hl
        ld hl, (facho)
        push hl
        ld hl, facsgn
        ld b, (hl)
        ld a, (facexp)
        ld c, a
        push bc
        ex de, hl
        jp (hl)
; Take it off, into ARG.
rt_pop: pop de
        pop hl
        ld a, l
        ld (argexp), a
        ld a, h
        ld (argsgn), a
        ld c, a
        ld a, (facsgn)
        xor c
        ld (arisgn), a
        pop hl
        ld (argho), hl
        pop hl
        ld (argmo), hl
        ex de, hl
        jp (hl)
; The FAC is the left operand and the right one is at HL.
rt_rl:  push hl
        call movaf
        pop hl
        call movfm
        ld hl, argsgn
        ld a, (facsgn)
        xor (hl)
        ld (arisgn), a
        ret
; Compare ARG with the FAC, as FCOMP does.
rt_cmpa:
        ld a, (argsgn)
        or $7F
        ld b, a
        ld a, (argho)
        and b
        ld (argho), a
        ld hl, argexp
        jp fcomp

; FAC = (HL) ^ FAC, and so on.
rt_pow: call conupk
        jp fpwrt
rt_and: call conupk
        jp andop
rt_or:  call conupk
        jp orop
rt_not: call intcnv
        ld a, d
        cpl
        ld d, a
        ld a, e
        cpl
        ld e, a
        jp givabf

; A truth (A is 0 or not) to the FAC, -1 or 0.
rt_tf:  or a
        jr z, .f
        ld a, $FF
.f:     jp float
; And to ARG.
rt_argb:
        or a
        jr z, .f
        ld a, $81
.f:     ld (argexp), a
        ld hl, $0080
        ld (argho), hl
        ld h, l
        ld l, 0
        ld h, l
        ld (argmo), hl
        dec a
        ld (argsgn), a
        ret

; ---- ZX statements and functions ---------------------------------------------------
; DE = the variable at HL as a whole number, as INTCNV.
rt_int: ld a, (hl)
        sub $81
        cp 15
        jr nc, .slow                    ; under 1, or 32768 and more
        ld c, a
        inc hl
        ld d, (hl)
        bit 7, d
        jr nz, .neg
        set 7, d
        inc hl
        ld e, (hl)
        ld a, 15
        sub c
        ld b, a
        bsrl de, b
        ret
.neg:   dec hl
.slow:  call movfm
        jp intcnv

; db how many numbers were pushed, which they are / the routine (FARW): go to it.
; If bit 7 of the second byte is set, the statement may need the pages the code
; is in, so it is done as RT_ISTMT does one: dw the end of its text / db page.
rt_zx:  pop hl
        ld b, (hl)
        inc hl
        ld a, (hl)
        ld (zxform), a
        inc hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (zxfn), de
        ld (cpsav), hl
        ld hl, zxarg
        ld a, b
        add a, a
        add hl, a
.lp:    pop de
        dec hl
        ld (hl), d
        dec hl
        ld (hl), e
        djnz .lp
        ld hl, (cpsav)
        ld a, (zxform)
        rla
        jr c, .text
        push hl
        ld hl, (zxfn)
        jp fargo
.text:  ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld a, (hl)
        inc hl
        ld (cretad), hl
        ld c, a
        ld a, (txpage)
        ld (cretpg), a
        ld a, c
        jp cpzx

; The routine (FARW) of a function that takes the FAC.
rt_fn:  pop hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        push hl
        ex de, hl
        jp fargo

; ---- arrays ----------------------------------------------------------------------
; The indices go on the stack as ISARY has them, over a return address.
rt_ast: pop hl
        ld de, rt_aret
        push de
        jp (hl)
rt_idx: call posint
        pop hl
        push de
        jp (hl)
; BC = the name, A = how many indices. HL = the element, ELPG = its page.
rt_ary: pop hl
        ld (cpsav), hl
        ld (varnam), bc
        ld (count), a
        xor a
        ld (dimflg), a
        jp isaryc
rt_aret:
        ld de, (cpsav)
        push de
        ret
