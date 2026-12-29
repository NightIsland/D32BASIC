; Converting the program as it runs (page PG_COMP).
;
; The first time a line runs it is converted, and from then on the converted
; copy runs instead. Numbers, variables and expressions are only read that
; once: a sum, comparison, IF, GOTO, GOSUB, RETURN, ON, FOR or NEXT becomes
; calls to the interpreter's own routines, with everything looked up
; beforehand. Any other statement is given to the interpreter where it stands.
; The two share everything: variables, the stack, errors. The program itself
; is not changed, and a copy never outlives a change to the program, or RUN
; and CLEAR (CPDROP).
;
; The copies go in pages of the pool, mapped in slot 4 as the program is,
; with TXPAGE naming the one that is there. Each starts with the same
; routines (RTIMG), so any page can call them, and they can change to
; another page while they run. When something else needs the memory, the
; copies go (CPYIELD).
;
; NEWSTT comes here at the start of a line (CPLINE), so whatever moves the
; interpreter to another line leads back into the copies: ERROR GOTO, CONT,
; RUN 100. A statement that ends anywhere but where it should simply goes on
; in the interpreter until the end of the line.
;
; A jump to another line first is a call to RT_LINKN or RT_LINKT. The first
; time it runs, that line is found, and converted if need be, and the jump
; is put in place of the call (CLINKN).
;
; A statement is put together in CBUF and then moved to its place. If
; anything about it is unusual, or wrong, it is left to the interpreter,
; which will then do or say the right thing.

CMP_PGS         EQU 64              ; pages of code
CMP_HPS         EQU 8               ; pages of CLT, where lines are
CMP_HPN         EQU 900             ; lines in each
CMP_STK         EQU 900             ; stack it may need
CMP_IFS         EQU 40              ; IFs, and ELSEs, in a line
CMP_DEP         EQU 16              ; levels in an expression
CBUF            EQU $7C00           ; one statement's code, up to $8000
CBUFSZ          EQU $400

; Add CALL x to the code.
    MACRO EMCALL x
        call emcal
        dw x
    ENDM

; ---- finding lines ---------------------------------------------------------------
; NEWSTT: the converted line CURLIN to CRETAD and CRETPG. Carry set: there is
; none, so the interpreter does it. TXTPTR is at the line's number.
cpline: ld hl, (curlin)
        call chash
        jr nc, cfound
        ld hl, (txtptr)
        dec hl
        dec hl
        dec hl
        call cconv
        ret c
cfound: ld (cretad), de
        ld (cretpg), a
        ret

; The jump whose operands are at HL runs for the first time: to line dw, for
; CLINKN, or to the line at dw in page db, for CLINKT. Carry set: go on in
; the interpreter, at TXTPTR.
clinkn: call clinkn_slot
        ld (linnum), de
        ex de, hl
        call chash
        jr nc, clinkn_have
        call fndlin
        jp c, ulerr
        jr clinkn_conv
clinkt: call clinkn_slot
        inc hl
        ld a, (hl)
        call txmap
        push de
        inc de
        inc de
        ld a, (de)
        ld h, a
        inc de
        ld a, (de)
        ld l, a
        call chash
        pop hl
        jr nc, clinkn_have
        call cconv
        jr clinkn_done
clinkn_conv:
        call cconv
clinkn_done:
        jr nc, clinkn_have
        ld hl, (clnadr)
        dec hl
        ld (txtptr), hl
        ret
clinkn_have:
        call cfound
        ld hl, (clslot)
        ld bc, (clslpg)
        call cpatch
        or a
        ret
clinkn_slot:
        ld e, (hl)
        inc hl
        ld d, (hl)
        push hl
        ld bc, -4
        add hl, bc
        ld (clslot), hl
        ld a, (txpage)
        ld (clslpg), a
        pop hl
        ret

; Convert the line at HL, its page mapped. DE, A = the copy; carry set if
; there is no room for one.
cconv:  ld (clnadr), hl
        ld a, (cfull)
        ld hl, trcflg
        and (hl)                        ; (CFULL is of the last copies)
        scf
        ret nz
        ld (cfs2), sp
        ld hl, -CMP_STK
        add hl, sp
        ld de, (strend)
        sbc hl, de                      ; (carry set)
        ret c
        ld hl, cfail                    ; errors come to CFAIL
        ld (errhk), hl
        ld hl, trcflg
        bit 0, (hl)
        jr nz, .go
        set 0, (hl)                     ; the first line
        ld hl, CBUF
        ld (cpos), hl
        xor a
        ld (cfull), a
        ld (cpgcnt), a
        ld (chpgs), a
        dec a
        ld (cpgidx), a
        call cnewpg
        call chnew
.go:    ld hl, (chcnt)                  ; is the table full?
        ld de, CMP_HPN
        or a
        sbc hl, de
        call nc, chnew
        call cline
        ld hl, 0
        ld (errhk), hl
        call chadd
        or a
        ret

; No memory: convert no more lines.
cnomem: ld sp, (cfs2)
        ld hl, 0
        ld (errhk), hl
        ld a, 1
        ld (cfull), a
        scf
        ret

; ---- a line ----------------------------------------------------------------------
cline:  call croom
        ld hl, (caddr)
        ld (clnst), hl
        ld a, (cpage)
        ld (clnsp), a
        ld hl, (clnadr)
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)
        ld (clnnum), de
        ld a, $21                       ; its number
        call em1
        ld hl, (clnnum)
        call em2
        ld a, $22
        call em1
        ld hl, curlin
        call em2
        EMCALL rt_poll                  ; look at the keyboard
        call emstr
        db 2, $18, 3                    ; JR over what follows
        ld hl, (clnadr)
        dec hl
        call em2
        call emtxp
        call cflush
        ld hl, (caddr)                  ; to start again if need be
        ld (clnca), hl
        ld a, (cpgidx)
        ld (clnpg), a
        ld hl, ifstk
        ld (ifptr), hl
        ld hl, elstk
        ld (elptr), hl
        ld (cfs), sp
        ld hl, (clnadr)
        dec hl
        ld (stbeg), hl
        ld de, 4
        add hl, de
        ld (txtptr), hl
        call chrget
; Compile the statement that starts with A.
cstmt:  push af
        ld hl, cfstm                    ; an error leaves it to the interpreter
        ld (cfh), hl
        call croom
        ld hl, (txtptr)
        ld (stpos), hl
        xor a
        ld (cdep), a
        pop af
        jp z, cnext
        or a
        jp p, clet
        cp TK_LET
        jr z, .let
        cp TK_REM
        jp z, clend
        cp TK_SNGQ
        jp z, clend
        cp TK_DATA
        jr z, .data
        cp TK_IF
        jp z, cif
        cp TK_ELSE
        jp z, celse
        cp TK_ZXSPRITE
        jp z, czspr
        cp TK_ZXTILE
        jp z, cztil
        cp TK_ZXSCROLL
        jp z, czscr
        cp TK_ZXCOPY
        jp z, czcpy
        ld hl, cflin                    ; these can't be left on their own
        ld (cfh), hl
        cp TK_FOR
        jp z, cfor
        cp TK_NEXT
        jp z, cnxt
        cp TK_GO
        jp z, cgo
        cp TK_RETURN
        jp z, cret
        cp TK_ON
        jp z, con
        jp cfstm1
.let:   call chrget
        jp clet
.data:  call datan
        ld (txtptr), hl

; On to the next statement in the line.
cnext:  call cflush
        call chrgot
        or a
        jr z, clend
        cp ':'
        jp nz, cflin
        ld hl, (txtptr)
        ld (stbeg), hl
        call chrget
        jp cstmt

; The end of the line: IFs with no ELSE, and what comes before an ELSE, go on
; from here.
clend:  call cflush
        call croom
.if:    call cifpop
        jr nz, .if
.el:    ld hl, (elptr)
        ld de, elstk
        or a
        sbc hl, de
        jr z, .next
        add hl, de
        call cpophr
        ld (elptr), hl
        jr .el
.next:  ld a, (txpage)                  ; then the next line, or the end
        push af
        ld hl, (clnadr)
        call lnnext
        jr z, .last
        push hl
        EMCALL rt_linkt
        jr .place
.last:  dec hl                          ; (the last line's zero)
        push hl
        EMCALL rt_end
.place: pop hl
        call em2
        call emtxp
        call cflush
        pop af
        jp txmap

; An error, or something not seen to here: E, the error, is not used.
cfail:  ld sp, (cfs)
        ld hl, (cfh)
        jp (hl)

; Leave this statement to the interpreter.
cfstm:  ld hl, CBUF
        ld (cpos), hl
        ld hl, (stpos)
        ld (txtptr), hl
cfstm1: EMCALL rt_istmt
        ld hl, (stbeg)
        call em2
        ld hl, (stpos)
        dec hl
        call em2
        call datan
        ld (txtptr), hl
        call em2
        call emtxp
        jp cnext

; Leave the whole line to it.
cflin:  ld sp, (cfs)
        ld hl, CBUF
        ld (cpos), hl
        ld hl, (clnca)
        ld (caddr), hl
        ld a, (clnpg)
        ld (cpgidx), a
        call cpgget
        ld (cpage), a
        EMCALL rt_line
        ld hl, (clnadr)
        dec hl
        call em2
        ld de, 4
        add hl, de
        call em2
        call emtxp
        jp cflush

; ---- LET -------------------------------------------------------------------------
clet:   call isletc
        jp c, cfail
        call cname
        cp '('
        jr z, .ary
        call cvfind
        push hl
        call .expr
        pop hl
        call emldhl
        EMCALL movmf
        jp cnext
.ary:   call carr
        EMCALL setfpt
        call .expr
        EMCALL movvf
        jp cnext
.expr:  SYNCHK TK_EQUAL
        call cfrm
        call cforce
; Fail unless the statement ends here.
cendst: call chrgot
        ret z
        jp cfail

; ---- GOTO, GOSUB, RETURN, ON -----------------------------------------------------
cgo:    call chrget
        cp TK_SUB
        jr z, cgosub
        cp TK_TO
        jp nz, cfail
        call chrget
cgoto:  call chrgot
        call linget
        call datan
        ld (txtptr), hl
        call cslotl
        jp cnext
cgosub: call chrget
        call linget
        call datan
        ld (txtptr), hl
        push hl
        EMCALL rt_gosub
        pop hl
        call em2
        call emtxp
        call cslotl
        jp cnext

cret:   call chrget
        jp nz, cfail
        ld a, $C3
        call em1
        ld hl, rt_ret
        call em2
        jp cnext

con:    call chrget
        call cfrm
        call cforce
        EMCALL rt_onv
        SYNCHK TK_GO
        cp TK_SUB
        jr z, .sub
        cp TK_TO
        jp nz, cfail
        EMCALL rt_on
        call .list
        jp cnext
.sub:   EMCALL rt_ongs
        ld hl, 0                        ; the end of the statement: see below
        call em2
        call emtxp
        call .list
        ld hl, (cpos)
        push hl
        ld hl, (conp)
        dec hl
        dec hl
        dec hl
        ld (cpos), hl
        ld hl, (txtptr)
        call em2
        pop hl
        ld (cpos), hl
        jp cnext
.list:  ld hl, (cpos)
        ld (conp), hl
        call em1                        ; how many
        ld b, 0
.lp:    push bc
        call chrget
        call linget
        push af
        call cslotl
        pop af
        pop bc
        inc b
        cp ','
        jr z, .lp
        ld hl, (conp)
        ld (hl), b
        jp cendst

; ---- ZX statements ---------------------------------------------------------------
; Those that games use most, in the forms that take numbers. Each number is worked
; out and pushed, and RT_ZX hands them to the routine. CZN counts them and CZF
; says which there are. Any other form is left to the interpreter.

czspr:  call czini                      ; ZXSPRITE s,
        call carg
        cp TK_OFF
        ld a, 16
        jr z, .off
        SYNCHK ','
        cp '('
        jr nz, .p
        call czpt                       ; (x,y)
        ld a, 1
        ld (czf), a
        call chrgot
        jr z, .end
        SYNCHK ','
.p:     ld bc, (2 << 8) | 8             ; p[,f[,b]]
        call czlst
        jr .end
.off:   ld (czf), a
        call chrget
        jp nz, cfail
.end:   ld hl, (czrt)
czend:  call czcall
        jp cnext

cztil:  call czini                      ; ZXTILE (x,y)
        cp '('
        jp nz, cfail
        call czpt
        cp TK_MINUS
        jr nz, .t
        call chrget                     ; -(x2,y2)
        call czpt
        ld a, 1
        ld (czf), a
.t:     SYNCHK ','
        call carg                       ; ,t[,f[,b]]
        ld bc, (2 << 8) | 4
        call czopt
        ld hl, (czrt + 2)
        jr czend

czscr:  call czini                      ; ZXSCROLL (x,y)[,n]
        call czpt
        ld bc, (1 << 8) | 1
        call czopt
        ld hl, (czrt + 4)
        jr czend

czcpy:  call czini                      ; ZXCOPY [s,](x1,y1)-(x2,y2)
        ld b, $81
        call .scr
        call czpt
        SYNCHK TK_MINUS
        call czpt
        SYNCHK TK_TO                    ; TO [d,](x,y)[,c]
        ld b, 2
        call .scr
        call czpt
        ld bc, (4 << 8) | 4
        call czopt
        ld hl, (czrt + 6)
        call czcall
        ld hl, (txtptr)                 ; (bit 7: a new screen may need the
        call em2                        ; pages the code is in)
        call emtxp
        jp cnext
.scr:   cp '('
        ld a, b
        jr nz, .num
        and $80
        jp czbit
.num:   call czbit
        call carg
        SYNCHK ','
        ret

; Start: A = the character after the statement's name.
czini:  ld hl, 0
        ld (czn), hl                    ; (and CZF)
        jp chrget

; "(x,y)". A and flags = what follows.
czpt:   SYNCHK '('
        call carg
        SYNCHK ','
        call carg
        jp chkcls

; What there may be of a list of numbers: B = CZF's bit for the first, C = for
; the last there can be.
czopt:  call chrgot
        ret z
        SYNCHK ','
czlst:  ld a, b
        call czbit
        push bc
        call carg
        pop bc
        ret z
        ld a, b
        cp c
        jp z, cfail
        SYNCHK ','
        sla b
        jr czlst

; Set the bits A in CZF. Preserves BC.
czbit:  ld hl, czf
        or (hl)
        ld (hl), a
        ret

; Code for a number, whole and pushed. A and flags = what follows.
carg:   ld hl, czn
        inc (hl)
        call cfrm
        ld a, (lzk)
        cp 2
        jr z, .con
        dec a
        jr z, .var
        call cforce
        EMCALL intcnv
        jr .push
.var:   ld hl, (lzv)
        call emldhl
        EMCALL rt_int
        jr .push
.con:   ld hl, lzc
        call movfm
        call intcnv
        ld a, $11                       ; LD DE, n
        call em1
        ex de, hl
        call em2
.push:  ld a, $D5                       ; PUSH DE
        call em1
        jp chrgot

; Code to call the routine HL (FARW) with them.
czcall: push hl
        EMCALL rt_zx
        ld hl, (czn)
        call em2
        pop hl
        jp em2

czrt:   FARW zxspr
        FARW zxtil
        FARW zxscr
        FARW zxcpy
        FARW zxmap

; ---- FOR, NEXT -------------------------------------------------------------------
cfor:   call chrget
        call isletc
        jp c, cfail
        call cname
        cp '('
        jp z, cfail
        call cvfind
        push hl
        SYNCHK TK_EQUAL
        call cfrm
        call cforce
        pop hl
        call emldhl
        EMCALL rt_for1
        call datan
        call em2
        call emtxp
        SYNCHK TK_TO
        call cfrm
        call cforce
        EMCALL rt_for2
        call chrgot
        cp TK_STEP
        jr z, .step
        EMCALL rt_for1s
        jr .end
.step:  call chrget
        call cfrm
        call cforce
        EMCALL rt_for3
.end:   call cendst
        jp cnext

cnxt:   call chrget
        ld hl, 0
        jr z, .one
.lp:    call isletc
        jp c, cfail
        call cname
        cp '('
        jp z, cfail
        call cvfind
.one:   push hl
        EMCALL rt_next
        pop hl
        call em2
        ld hl, (stbeg)
        call em2
        call emtxp
        call chrgot
        jp z, cnext
        cp ','
        jp nz, cfail
        call chrget
        jr .lp

; ---- IF, ELSE --------------------------------------------------------------------
cif:    ld hl, .slow
        ld (cfh), hl
        call chrget
        ld hl, (txtptr)
        ld (stpos), hl
        call cfrm
        call chrgot
        cp TK_GO
        jr z, .test
        cp TK_THEN
        jp nz, cfail
.test:  ld hl, cflin
        ld (cfh), hl
        ld a, (lzk)
        cp 3
        jr z, .or
        dec a
        jr z, .var
        call cforce
        ld hl, facexp
        jr .lda
.var:   ld hl, (lzv)
.lda:   ld a, $3A
        call em1
        call em2
.or:    call emstr
        db 3, $B7, $20, 6               ; OR A : JR NZ over a jump
        call cflush
        ld hl, (ifptr)
        call cpshhr
        ld (ifptr), hl
        call chrgot
        cp TK_GO
        jr nz, .then
        or a
        jp cstmt
.then:
        call chrget
; After THEN or ELSE.
.do:    jp c, cgoto
        jp cstmt
; With strings in it, or anything else unusual: the interpreter works it out.
.slow:  ld hl, cflin
        ld (cfh), hl
        ld hl, CBUF
        ld (cpos), hl
        EMCALL rt_inum
        ld hl, (stpos)
        call em2
.find:  ld a, (hl)
        or a
        jp z, cfail
        cp ':'
        jp z, cfail
        cp TK_THEN
        jr z, .got
        cp TK_GO
        jr z, .got
        inc hl
        cp $FF
        jr z, .skip
        cp '"'
        jr nz, .find
.quote: ld a, (hl)
        or a
        jp z, cfail
        cp '"'
        jr z, .skip
        inc hl
        jr .quote
.skip:  inc hl
        jr .find
.got:   ld (txtptr), hl
        call em2
        call emtxp
        xor a
        ld (lzk), a
        jp .test

celse:  ld hl, cflin
        ld (cfh), hl
        ld hl, (elptr)                  ; coming from above: on to the end
        call cpshhr
        ld (elptr), hl
        call croom
        call cifpop
        jp z, clend                     ; with no IF, nothing leads here
        call chrget
        jp cif.do

; Leave room for a jump, and note at HL (IFSTK or ELSTK) where it is.
cpshhr: ld a, (cpgidx)
        ld (hl), a
        inc hl
        ld de, (caddr)
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        ld a, l                         ; (each has 128 bytes)
        and $7F
        cp CMP_IFS * 3
        jp nc, cfail
        push hl
        call emstr
        db 6, 0, 0, 0, 0, 0, 0
        call cflush
        pop hl
        ret
; Make the last jump at HL come here. HL = the new end.
cpophr: dec hl
        ld d, (hl)
        dec hl
        ld e, (hl)
        dec hl
        push hl
        ld a, (hl)
        call cpgget
        ld c, a
        ex de, hl
        ld de, (caddr)
        ld a, (cpage)
        call cpatch
        pop hl
        ret
; The last IF's jump comes here. Z if there is none.
cifpop: ld hl, (ifptr)
        ld de, ifstk
        or a
        sbc hl, de
        ret z
        add hl, de
        call cpophr
        ld (ifptr), hl
        or 1
        ret

; ---- expressions -----------------------------------------------------------------
; These follow FRMEVL and EVAL step by step, but make code. What an operand
; is, is kept in LZK, so that code is only made when it is known what for:
;   0  in the FAC
;   1  the variable at LZV
;   2  the constant in LZC
;   3  true or false: A is 0 or not
; There is no code yet for 1 and 2.
cfrm:   ld hl, (txtptr)
        dec hl
        ld (txtptr), hl
        xor a
        ld b, a
; A = the waiting precedence, B = its relations. Returns with B and COP, the
; operator after it.
cexpr:  ld c, a
        push bc
        ld hl, cdep
        inc (hl)
        ld a, (hl)
        cp CMP_DEP
        jp nc, cfail
        call ceval
        xor a
        ld (opmask), a
        call chrgot
.rel:   sub TK_GREATER
        jr c, .endrel
        cp 3
        jr nc, .endrel
        cp 1
        rla
        ld hl, opmask
        xor (hl)
        cp (hl)
        jp c, cfail
        ld (hl), a
        call chrget
        jr .rel
.endrel:
        ld a, (opmask)
        or a
        ld b, 8
        jr nz, .finrel
        call chrgot
        sub TK_PLUS - 1
        jr c, .none
        jr z, .none
        cp 8
        jr c, .op
.none:  xor a
        jr .op
.finrel:
        ld hl, (txtptr)                 ; (as FRMEVL does)
        dec hl
        ld (txtptr), hl
        ld a, b
.op:    ld (cop), a
; Do the operator that follows if it comes before the one that is waiting.
.look:  ld a, (cop)
        ld hl, coptab - 1
        add hl, a
        or a
        pop bc
        jr z, .ret
        ld a, c
        cp (hl)
        jr c, .do
.ret:   ld hl, cdep
        dec (hl)
        ret
.do:    push bc
        ld c, (hl)
        ld a, (cop)
        push af
        ld b, a
        ld a, (lzk)
        cp 3
        jr nz, .num
        ld a, b                         ; a truth stays one for AND and OR
        sub 6
        cp 2
        jr nc, .force
        ld a, $F5                       ; PUSH AF
        call em1
        jr .keep
.force: push bc
        call cforce
        pop bc
.num:   ld a, (lzk)
        or a
        jr nz, .keep
        ld hl, (cpos)
        ld (lzv), hl                    ; (it may be taken out again)
        push bc
        EMCALL rt_push
        pop bc
.keep:  ld hl, (lzk)                    ; keep what the left operand is
        push hl
        ld hl, (lzk + 2)
        push hl
        ld hl, (lzk + 4)
        push hl
        ld hl, (lzk + 6)
        push hl
        ld a, (opmask)
        ld b, a
        ld a, c
        call cexpr
        pop hl
        ld (lfk + 6), hl
        pop hl
        ld (lfk + 4), hl
        pop hl
        ld (lfk + 2), hl
        pop hl
        ld (lfk), hl
        pop af
        call cbin
        jr .look

; Code for operator A (B = the relations, for 8), the left operand LFK and
; the right one LZK.
cbin:   ld c, a
        ld a, (lfk)
        cp 3
        jr z, .bool
        ld a, c
        cp 8
        jr z, .rel
        push bc
        call .args
        pop bc
        ld b, 0
        jr nz, .op                      ; Z: the left one is in memory
        ld b, 7
.op:    ld a, c
        add a, b
        add a, a
        ld hl, copad - 2
        add hl, a
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        call emcalh
        xor a
.kind:  ld (lzk), a
        ret

; AND or OR with a truth, which was pushed, on the left.
.bool:  ld a, (lzk)
        cp 3
        jr z, .both
        push bc
        call cforce
        ld a, $F1                       ; POP AF
        call em1
        EMCALL rt_argb
        pop bc
        ld b, 0
        jr .op
.both:  ld a, c
        cp 7
        jr z, .or
        call emstr
        db 5, $D1, $B7, $28, 1, $7A     ; POP DE : OR A : JR Z, + 1 : LD A, D
        ret
.or:    call emstr
        db 2, $D1, $B2                  ; POP DE : OR D
        ret

.rel:   push bc
        call .lazy
        jr nz, .rl
        call .right                     ; in memory, against the FAC
        jr .cmp
.rl:    ld a, (lzk)
        dec a
        cp 2
        jr nc, .stk
        ld hl, (lfk + 1)                ; the FAC against memory: the other way
        ld (cpos), hl
        call clea
        pop bc
        ld a, b
        and 2
        srl b
        jr nc, .nolt
        or 4
.nolt:  srl b
        srl b
        adc a, 0
        ld b, a
        push bc
.cmp:   EMCALL fcomp
        jr .mask
.stk:   call cforce
        EMCALL rt_pop
        EMCALL rt_cmpa
.mask:  call emstr
        db 4, $C6, 1, $17, $E6          ; ADD A, 1 : RLA : AND n
        pop bc
        ld a, b
        call em1
        ld a, 3
        jp .kind

; Is the left operand in memory? Z if so.
.lazy:  ld a, (lfk)
        or a
        jr z, .nz
        xor a
        ret
.nz:    inc a
        ret
; Put the right operand in the FAC and the address of the left one in HL.
.right: call cforce
        ld hl, lfk
        ld de, lzk
        ld bc, 8
        ldir
        jp clea
; Get both ready. Z: the left one is in memory, at HL; otherwise in ARG.
.args:  call .lazy
        jr nz, .fac
        call .right
        xor a
        ret
.fac:   ld a, (lzk)
        dec a
        cp 2
        jr nc, .popl
        ld hl, (lfk + 1)                ; it needn't have been pushed
        ld (cpos), hl
        call clea
        EMCALL rt_rl
        or 1
        ret
.popl:  call cforce
        EMCALL rt_pop
        or 1
        ret

; Precedences and routines of + - * / ^ AND OR and the relations.
coptab: db $79, $79, $7B, $7B, $7F, $50, $46, PREC_REL
copad:  dw faddt, fsubt, fmultt, fdivt, fpwrt, andop, orop
        dw fadd, fsub, fmult, fdiv, rt_pow, rt_and, rt_or

; Code to put the operand in the FAC, if it isn't there.
cforce: ld a, (lzk)
        or a
        ret z
        cp 3
        jr z, .tf
        call clea
        EMCALL movfm
.done:  xor a
        ld (lzk), a
        ret
.tf:    EMCALL rt_tf
        jr .done

; Code for HL = the address of the operand, a variable or a constant.
clea:   ld a, (lzk)
        dec a
        ld hl, (lzv)
        jp z, emldhl
        ld hl, (lzc + 1)                ; 0 and 1 are always there
        ld a, h
        or l
        ld hl, (lzc + 3)
        or h
        or l
        jr nz, .in
        ld a, (lzc)
        ld hl, zero5
        or a
        jp z, emldhl
        ld hl, fone
        cp $81
        jp z, emldhl
.in:    call chere
        ld de, 5
        add hl, de
        call emldhl
        call emstr
        db 2, $18, 5                    ; JR over it
        ld hl, lzc
        ld b, 5
.lp:    ld a, (hl)
        inc hl
        call em1
        djnz .lp
        ret

; An operand.
ceval:  call chrget
        jr nc, .e2
.num:   call fin
.const: ld hl, lzc
        call movmf
        ld a, 2
        ld (lzk), a
        ld a, (facov)
        or a
        ret z
        push af                         ; the rounding byte counts as well
        call cforce
        ld a, $3E
        call em1
        pop af
        call em1
        ld a, $32
        call em1
        ld hl, facov
        jp em2
.e2:    call isletc
        jr nc, .var
        cp '.'
        jr z, .num
        cp TK_MINUS
        jr z, .minus
        cp TK_PLUS
        jr z, ceval
        cp TK_NOT
        jr z, .not
        cp TK_FN
        jp z, .fn
        cp '&'
        jr z, .hex
        cp $FF
        jp z, .fun
.par:   call chkopn
        call cfrm
        jp chkcls
.hex:   call hocons
        jr .const

.var:   call cname
        cp '('
        jr z, .ary
        call cvfind
        ld (lzv), hl
        ld a, 1
        ld (lzk), a
        ret
.ary:   call carr
        EMCALL ldelt
.fac:   xor a
        ld (lzk), a
        ret

.minus: ld a, PREC_NEG
        ld b, 0
        call cexpr
        ld a, (lzk)
        cp 2
        jr nz, .neg
        ld a, (lzc)                     ; a negative constant
        or a
        ret z
        ld hl, lzc + 1
        ld a, (hl)
        xor $80
        ld (hl), a
        ret
.neg:   call cforce
        EMCALL negop
        ret
.not:   ld a, PREC_NOT
        ld b, 0
        call cexpr
        ld a, (lzk)
        cp 3
        jr z, .notb
        call cforce
        EMCALL rt_not
        ret
.notb:  call emstr
        db 3, $FE, 1, $9F               ; CP 1 : SBC A, A
        ret

.fun:   ld hl, (txtptr)
        dec hl
        push hl
        call chrget
        ld c, a
        call chrget
        ld a, c
        cp FN_ZXMAP
        jr z, .map
        ld hl, cfdir                    ; simple ones are called directly
        ld bc, cfdire - cfdir
        cpir
        jr z, .dir
        ld bc, cfpare - cfpar
        cpir
        jr z, .slow
        ld bc, cfnone - cfnon
        cpir
        jp z, .iop
        jp cfail                        ; (a string, probably)
.dir:   pop hl
        push af
        call .par
        call cforce
        pop af
        ld c, a
        add a, a
        ld hl, fundsp
        add hl, a
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        ld a, c
        cp FN_ZXHIT
        jr c, .core
        add hl, 3                       ; (these start with CALL PARCHK)
.core:  ld a, h
        cp $60
        jp c, emcalh
        push hl
        EMCALL rt_fn
        pop hl
        jp em2
; ZXMAP(x,y): perhaps among the numbers of a ZX statement.
.map:   pop hl
        ld hl, (czn)
        push hl
        call czpt
        ld hl, 2
        ld (czn), hl
        ld hl, (czrt + 8)
        call czcall
        pop hl
        ld (czn), hl
        jp .fac
; FN: a name comes first.
.fn:    ld hl, (txtptr)
        dec hl
        push hl
.fnn:   call chrget
        jr c, .fnn
        call isletc
        jr nc, .fnn
; The interpreter works out this operand. Skip what is in brackets.
.slow:  call chrgot
        cp '('
        jp nz, cfail
        ld hl, (txtptr)
        ld b, 0
.sk:    ld a, (hl)
        inc hl
        or a
        jp z, cfail
        cp ':'
        jp z, cfail
        cp $FF
        jr z, .sk2
        cp '"'
        jr z, .skq
        cp '('
        jr nz, .sk1
        inc b
.sk1:   cp ')'
        jr nz, .sk
        djnz .sk
        dec hl
        ld (txtptr), hl
        call chrget
.iop:   EMCALL rt_iopnd
        pop hl
        call em2
        call emtxp
        jp .fac
.skq:   ld a, (hl)
        or a
        jp z, cfail
        cp '"'
        jr z, .sk2
        inc hl
        jr .skq
.sk2:   inc hl
        jr .sk

cfdir:  db FN_SGN, FN_INT, FN_ABS, FN_RND, FN_SQR, FN_LOG, FN_EXP, FN_SIN
        db FN_COS, FN_TAN, FN_ATN, FN_FIX
        db FN_PEEK, FN_JOYSTK, FN_ZXHIT, FN_ZXREG, FN_ZXBUSY
        db FN_ZXERROR
cfdire:
cfpar:  db FN_POS, FN_LEN, FN_VAL, FN_ASC, FN_EOF
        db FN_INSTR, FN_POINT, FN_PPOINT, FN_VARPTR
        db FN_ZXKEY
cfpare:
cfnon:  db FN_MEM, FN_TIMER, FN_ERL, FN_ERR, FN_ZXVER
cfnone:

; ---- variables -------------------------------------------------------------------
; Read the name that starts with A, as PTRGET does. C, B = it, A = what
; follows. Fails if it is a string.
cname:  ld c, a
        ld b, 0
        call chrget
        jr c, .sec
        call isletc
        jr c, .end
.sec:   ld b, a
.eat:   call chrget
        jr c, .eat
        call isletc
        jr nc, .eat
.end:   cp '$'
        ret nz
        jp cfail

; HL = the simple variable C, B, made if there is none. (It stays where it
; is until CLEAR, which drops the copies.)
cvfind: ld (varnam), bc
        ld c, 0
        call fndvar
        ld hl, (varpnt)
        ret

; Code for the address of an element of array C, B. The character is '('.
carr:   push bc
        EMCALL rt_ast
        ld b, 0
.lp:    push bc
        call chrget
        call cfrm
        call cforce
        EMCALL rt_idx
        pop bc
        inc b
        call chrgot
        cp ','
        jr z, .lp
        ld c, b
        push bc
        call chkcls
        pop bc
        ld a, 1                         ; LD BC, name
        call em1
        pop hl
        call em2
        ld a, $3E                       ; LD A, number of dimensions
        call em1
        ld a, c
        call em1
        EMCALL rt_ary
        ret

; ---- making code -----------------------------------------------------------------
; Add byte A to the statement. Preserves all.
em1:    push hl
        ld hl, (cpos)
        bit 7, h
        jp nz, cfail                    ; too long
        ld (hl), a
        inc hl
        ld (cpos), hl
        pop hl
        ret
; Add word HL. Preserves BC, DE, HL.
em2:    ld a, l
        call em1
        ld a, h
        jr em1
; Add LD HL, HL.
emldhl: ld a, $21
        call em1
        jr em2
; Add CALL HL.
emcalh: ld a, $CD
        call em1
        jr em2
; EMCALL. Preserves BC, DE, HL.
emcal:  ex (sp), hl
        push de
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ex de, hl
        call emcalh
        ex de, hl
        pop de
        ex (sp), hl
        ret
; Add the bytes after the call: how many, then them.
emstr:  pop hl
        ld b, (hl)
        inc hl
.lp:    ld a, (hl)
        inc hl
        call em1
        djnz .lp
        jp (hl)
; Add TXPAGE.
emtxp:  ld a, (txpage)
        jr em1
; HL = the address the next byte will have.
chere:  ld hl, (cpos)
        ld de, (caddr)
        add hl, de
        ld de, -CBUF
        add hl, de
        ret

; Add a jump to line LINNUM: 6 bytes, for CPATCH.
cslotl: EMCALL rt_linkn
        ld hl, (linnum)
        call em2
        jr em1

; CSLOTB = a jump to DE in page A.
cslot:  ld hl, cpage
        cp (hl)
        ld hl, cslotb
        jr nz, .far
        ld (hl), $C3
        inc hl
        ld (hl), e
        inc hl
        ld (hl), d
        ret
.far:   ld (cslotb + 5), a
        ld (cslotb + 3), de
        ld (hl), $CD
        ld de, rt_far
        inc hl
        ld (hl), e
        inc hl
        ld (hl), d
        ret

; At HL in page C, put a jump to DE in page A.
cpatch: push hl
        push bc
        ld b, a                         ; is it a near one, there?
        ld a, (cpage)
        push af
        ld a, c
        ld (cpage), a
        ld a, b
        call cslot
        pop af
        ld (cpage), a
        pop bc
        pop de
        ld a, c
        nextreg $54, a
        ld hl, cslotb
        ld bc, 6
        ldir
        ld a, (txpage)
        nextreg $54, a
        ret

; Move the statement to its place.
cflush: ld hl, (cpos)
        ld de, CBUF
        or a
        sbc hl, de
        ret z
        ld b, h
        ld c, l
        ld a, (cpage)
        nextreg $54, a
        ex de, hl
        ld de, (caddr)
        ldir
        ld (caddr), de
        ld a, (txpage)
        nextreg $54, a
        ld hl, CBUF
        ld (cpos), hl
        ret

; Go on in a new page unless this one has room for any statement.
croom:  ld hl, (caddr)
        ld de, -($A000 - CBUFSZ - 8)
        add hl, de
        ret nc
        ld hl, (caddr)
        ld a, (cpage)
        ld c, a
        push hl
        push bc
        call cnewpg
        pop bc
        pop hl
        ld a, (cpage)
        ld de, rt_code
        jr cpatch

; CPAGE = the next page of code.
cnewpg: ld a, (cpgidx)
        inc a
        ld (cpgidx), a
        ld hl, cpgcnt
        cp (hl)
        jr c, .old
        cp CMP_PGS
        jp nc, cnomem
        inc (hl)
        call cpage1
        ld b, a
        ld a, (cpgidx)
        ld hl, cpgs
        add hl, a
        ld (hl), b
        ld a, b
        nextreg $54, a
        ld hl, rtimg
        ld de, $8000
        ld bc, rt_code - $8000
        ldir
        ld a, (txpage)
        nextreg $54, a
.old:   ld hl, rt_code
        ld (caddr), hl
        ld a, (cpgidx)
        call cpgget
        ld (cpage), a
        ret
; A = a page from the pool. From the top down: the program and arrays take them
; from the bottom, so the memory is in one piece when these are given back.
cpage1: ld a, (pgcnt)
        ld b, a
        ld hl, pgused - 1
        add hl, a
.lp:    ld a, (hl)
        or a
        jr z, .got
        dec hl
        djnz .lp
        jp cnomem
.got:   ld (hl), PGU_CMP
        ld a, b
        add a, PG_POOL - 1
        ret

; A = the number of page A of the code. Preserves DE.
cpgget: ld hl, cpgs
        add hl, a
        ld a, (hl)
        ret

; ---- the lines there are ---------------------------------------------------------
; CLT, a table of 1024 entries: number, address, page (0: free), 3 spare. A
; line is at its number mod 1024 or the next free place after that. When one
; table has enough there is another.

; HL = the entry for line HL in the table in slot 4. Preserves BC, DE.
chent:  ld a, h
        and 3
        ld h, a
        add hl, hl
        add hl, hl
        add hl, hl
        set 7, h
        ret
; The next one.
chnext: ld a, l
        add a, 8
        ld l, a
        ret nc
        inc h
        res 5, h
        ret

; A new table.
chnew:  ld a, (chpgs)
        cp CMP_HPS
        jp nc, cnomem
        call cpage1
        ld hl, chpgs
        inc (hl)
        ld e, (hl)
        ld d, 0
        add hl, de
        ld (hl), a
        nextreg $54, a
        ld hl, $8000
        ld de, $8001
        ld bc, $1FFF
        ld (hl), l
        ldir
        ld hl, 0
        ld (chcnt), hl
chback: ld a, (txpage)
        nextreg $54, a
        ret

; Add line CLNNUM, at CLNST in page CLNSP. DE, A = those.
chadd:  ld a, (chpgs)
        ld hl, chpgs
        add hl, a
        ld a, (hl)
        nextreg $54, a
        ld hl, (clnnum)
        call chent
        jr .look
.nx:    ld a, l
        and $F8
        ld l, a
        call chnext
.look:  ld a, l
        add a, 4
        ld l, a
        ld a, (hl)
        or a
        jr nz, .nx
        ld a, (clnsp)
        ld (hl), a
        dec hl
        ld de, (clnst)
        ld (hl), d
        dec hl
        ld (hl), e
        dec hl
        ld bc, (clnnum)
        ld (hl), b
        dec hl
        ld (hl), c
        ld hl, (chcnt)
        inc hl
        ld (chcnt), hl
        call chback
        ld a, (clnsp)
        ret

; DE, A = the copy of line HL. Carry set if there is none.
chash:  ld a, (trcflg)
        rra
        ccf
        ret c
        ld b, h
        ld c, l
        ld hl, chpgs
        ld a, (hl)
        cp 1
        ret c                           ; (no room for even one)
        ld e, a
.table: inc hl
        ld a, (hl)
        nextreg $54, a
        push hl
        ld h, b
        ld l, c
        call chent
.lp:    push hl
        ld a, (hl)
        inc hl
        cp c
        ld a, (hl)
        inc hl
        jr nz, .no
        cp b
        jr nz, .no
        ld c, e                         ; (the count, if this one is free)
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld a, (hl)
        or a
        jr nz, .got
        ld e, c                         ; line 0 and a free entry look alike
        ld c, 0
        jr .none
.no:    inc hl
        inc hl
        ld a, (hl)
        or a
        jr z, .none
        pop hl
        call chnext
        jr .lp
.none:  pop hl
        pop hl
        dec e
        jr nz, .table
        call chback
        scf
        ret
.got:   pop hl
        pop hl
        ld b, a
        call chback
        ld a, b
        or a
        ret

; ---- in every page of code -------------------------------------------------------
rtimg:
        DISP $8000
        INCLUDE "bas_comprt.asm"
rt_code:                                ; the program's code starts here
        ENT

; ---- variables ----------------------------------------------------
cpos:   dw 0                            ; the place in CBUF
caddr:  dw 0                            ; where CBUF will go,
cpage:  db 0                            ; in this page,
cpgidx: db 0                            ; which is this one of CPGS
cpgcnt: db 0                            ; pages there are
cpgs:   ds CMP_PGS
cfull:  db 0                            ; 1: no more room
cfs2:   dw 0                            ; CNOMEM: the stack pointer
chpgs:  ds 1 + CMP_HPS                  ; how many CLTs, and their pages
chcnt:  dw 0                            ; lines in the last
clslot: dw 0                            ; CLINKN: the jump,
clslpg: db 0, 0                         ; and its page
clnst:  dw 0                            ; the line's copy
clnsp:  db 0
clnadr: dw 0                            ; the line,
clnnum: dw 0                            ; its number,
clnca:  dw 0                            ; and where its code starts
clnpg:  db 0
stbeg:  dw 0                            ; TXTBEG for the statement,
stpos:  dw 0                            ; and its first character
cfs:    dw 0                            ; CFAIL: the stack pointer,
cfh:    dw 0                            ; and what to do
conp:   dw 0
cop:    db 0                            ; the operator: 1 to 8, or none
cdep:   db 0                            ; levels
czn:    db 0                            ; numbers for a ZX statement,
czf:    db 0                            ; and which there are
lzk:    db 0                            ; an operand: what it is,
lzv:    dw 0                            ; its address
lzc:    ds 5                            ; or its value
lfk:    ds 8                            ; the left one
cslotb: ds 6
        ALIGN 128
ifstk:  ds 128                          ; IFs' jumps: page (of CPGS), address
elstk:  ds 128                          ; and those before an ELSE
ifptr:  dw 0
elptr:  dw 0
