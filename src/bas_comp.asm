; ZXCOMPILE: the program as machine code (page PG_COMP).
;
; Sums, comparisons, IF, GOTO, GOSUB, RETURN, ON, FOR and NEXT become calls
; to the interpreter's own routines, with everything looked up beforehand.
; Any other statement is given to the interpreter where it stands, so every
; program runs. The two share everything: variables, the stack, errors.
;
; The code goes in pages of the pool, mapped in slot 4 as the program is,
; with TXPAGE naming the one that is there. Each starts with a copy of the
; same routines (RTBEG to RTEND), so any page can call them, and they can
; change to another page while they run.
;
; NEWSTT enters the code at the start of a line (CPLINE), so whatever moves
; the interpreter to another line leads back into it: ERROR GOTO, CONT,
; RUN 100. A statement that ends anywhere but where it should simply goes
; on in the interpreter until the end of the line.
;
; A program is compiled twice: the first time to find out where every line
; goes, the second time to use that. A statement is put together in CBUF and
; then moved to its place. If anything about it is unusual, or wrong, it is
; left to the interpreter, which will then do or say the right thing.

CMP_VARS        EQU 200             ; simple variables at most
CMP_PGS         EQU 64              ; pages of code
CMP_LTP         EQU 16              ; pages of line table, 1024 lines each
CMP_IFS         EQU 40              ; IFs, and ELSEs, in a line
CMP_DEP         EQU 40              ; levels in an expression
CBUF            EQU $7C00           ; one statement's code, up to $8000
CBUFSZ          EQU $400

; Add CALL x to the code.
    MACRO EMCALL x
        call emcal
        dw x
    ENDM

; ---- the command -----------------------------------------------------------------
; ZXCOMPILE [OFF]
st_zxcompile:
        jr z, .on
        cp TK_OFF
        jp nz, snerr
        call chrget
        ret nz
        jp cpdrop
.on:    ld a, (curlin + 1)              ; not in a program
        inc a
        jp nz, fcerr
        ld hl, (txtptr)
        push hl
        call compil
        pop hl
        jr z, .ret                      ; there is no program
        push hl
        ld hl, .msg
        call strout
        ld a, (cpgidx)                  ; the size in K, rounded up
        ld d, a
        ld e, 8
        mul d, e
        ld a, (caddr + 1)
        sub $7C
        rrca
        rrca
        and $3F
        ex de, hl
        add hl, a
        call linprt
        ld hl, .msg2
        call strout
        pop hl
.ret:   ld (cmsav), hl
        ld a, (prgfst)
        call txmap
        call clearc                     ; (the stack is empty now)
        ld hl, (cmsav)
        ld (txtptr), hl
        jp newstt
.msg:   db "COMPILED, ", 0
.msg2:  db "K", 13, 0

    IFDEF CMPTEST
; Test builds: RUN compiles by itself.
cpauto: ld a, (trcflg)
        rra
        ret c
        ld a, (curlin + 1)
        inc a
        ret nz
        ld hl, (txtptr)
        push hl
        call compil
        ld a, (prgfst)
        call txmap
        pop hl
        ld (txtptr), hl
        ret
    ENDIF

; ---- both passes -----------------------------------------------------------------
; Z: there is no program.
compil: call cpdrop
        call txfst
        ret z
        ld hl, -2048                    ; the stack goes deep
        add hl, sp
        ld de, (vartab)
        or a
        sbc hl, de
        jp c, omerr
        ld hl, 0
        ld (cvars), hl
        xor a
        ld (cpgcnt), a
        ld (cltcnt), a
        ld hl, cfail                    ; errors come to CFAIL
        ld (errhk), hl
        ld a, 1
        ld (cpass), a
        call cmpass
        ld hl, (clines)
        ld (cltop), hl
        ld hl, cpass
        inc (hl)
        call cmpass
        ld hl, 0
        ld (errhk), hl
        ld hl, trcflg
        set 0, (hl)
        or 1                            ; (NZ)
        ret

; No memory for the code.
cnomem: ld hl, 0
        ld (errhk), hl
        call cpdrop
        jp omerr

cmpass: ld a, $FF
        ld (cpgidx), a
        ld hl, 0
        ld (clines), hl
        ld hl, CBUF
        ld (cpos), hl
        call cnewpg
        call txfst
.line:  ld (clnadr), hl
        call cline
        ld hl, (clnadr)
        call lnnext
        jr nz, .line
        dec hl                          ; the end: the last line's zero
        push hl
        EMCALL rt_end
        pop hl
        call em2
        call emtxp
        jp cflush

; ---- a line ----------------------------------------------------------------------
cline:  call croom
        call cltadd
        ld a, $21                       ; its number
        call em1
        ld hl, (clnnum)
        call em2
        ld a, $22
        call em1
        ld hl, curlin
        call em2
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
        jr cfstm1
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
        jr nz, cflin
        ld hl, (txtptr)
        ld (stbeg), hl
        call chrget
        jr cstmt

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
        ret z
        add hl, de
        call cpophr
        ld (elptr), hl
        jr .el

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
        jr cnext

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
        ld hl, (clnnum)                 ; look at the keyboard if it goes back
        ld de, (linnum)
        or a
        sbc hl, de
        push af
        jr c, .on
        EMCALL rt_poll
.on:    call cslotl
        pop af
        jp c, cnext
        ld hl, (stbeg)
        call em2
        call emtxp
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

con:    EMCALL rt_pol2
        call emstr
        db 2, $18, 3                    ; JR over what follows
        ld hl, (stbeg)
        call em2
        call emtxp
        call chrget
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
        ld hl, cfdir                    ; simple ones are called directly
        ld bc, cfdire - cfdir
        cpir
        jr z, .dir
        ld bc, cfpare - cfpar
        cpir
        jr z, .slow
        ld bc, cfnone - cfnon
        cpir
        jr z, .iop
        jp cfail                        ; (a string, probably)
.dir:   pop hl
        push af
        call .par
        call cforce
        pop af
        add a, a
        ld hl, fundsp
        add hl, a
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        jp emcalh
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
cfdire:
cfpar:  db FN_POS, FN_PEEK, FN_LEN, FN_VAL, FN_ASC, FN_EOF, FN_JOYSTK
        db FN_INSTR, FN_POINT, FN_PPOINT, FN_VARPTR
        db FN_ZXHIT, FN_ZXMAP, FN_ZXREG, FN_ZXKEY
cfpare:
cfnon:  db FN_MEM, FN_TIMER, FN_ERL, FN_ERR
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

; HL = where simple variable C, B will be. CLEARC makes them in this order.
cvfind: ld hl, cvtab
        ld de, WORKSPACE + 2
        ld a, (cvars)
        or a
        jr z, .new
        push af
.lp:    ld a, (hl)
        inc hl
        cp c
        ld a, (hl)
        inc hl
        jr nz, .nx
        cp b
        jr z, .got
.nx:    ex de, hl
        ld a, 7
        add hl, a
        ex de, hl
        pop af
        dec a
        push af
        jr nz, .lp
        pop af
.new:   ld a, (cvars)
        cp CMP_VARS
        jp nc, cfail
        inc a
        ld (cvars), a
        ld (hl), c
        inc hl
        ld (hl), b
        ex de, hl
        ret
.got:   pop af
        ex de, hl
        ret

; Make them (from CLEARC, with no variables yet).
cpvars: ld a, (cvars)
        or a
        ret z
        ld b, a
        ld d, a
        ld e, 7
        mul d, e
        ld hl, (vartab)
        add hl, de
        push hl
        ld de, 2 * NUMLEV + 200
        add hl, de
        ld de, (stktop)
        or a
        sbc hl, de
        pop de
        jp nc, cpdrop                   ; no room: do without the code
        ld (arytab), de
        ld (strend), de
        ld hl, cvtab
        ld de, (vartab)
.lp:    ldi
        ldi
        inc bc
        inc bc
        push bc
        ld b, 5
        xor a
.z:     ld (de), a
        inc de
        djnz .z
        pop bc
        djnz .lp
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

; Add a jump to line LINNUM, always 6 bytes.
cslotl: ld a, (cpass)
        dec a
        jr z, cslotc                    ; (not known yet)
        ld hl, (linnum)
        call cplook
        jr c, .ul
        call cslot
        jr cslotc
.ul:    ld hl, cslotb
        ld (hl), $C3
        inc hl
        ld de, ulerr
        ld (hl), e
        inc hl
        ld (hl), d
cslotc:
        ld hl, cslotb
        ld b, 6
.lp:    ld a, (hl)
        inc hl
        call em1
        djnz .lp
        ret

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
        ld c, PGU_CMP
        call pgalloc
        jp c, cnomem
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
; A = the number of page A of the code. Preserves DE.
cpgget: ld hl, cpgs
        add hl, a
        ld a, (hl)
        ret

; ---- where lines are -------------------------------------------------------------
; HL = entry HL of the table, its page mapped. Preserves BC, DE.
clt:    ld a, h
        rrca
        rrca
        and $3F
        push hl
        ld hl, cltpg
        add hl, a
        ld a, (hl)
        nextreg $54, a
        pop hl
        ld a, h
        and 3
        ld h, a
        add hl, hl
        add hl, hl
        add hl, hl
        set 7, h
        ret

; Note where the line at CLNADR goes, and its number in CLNNUM.
cltadd: ld hl, (clnadr)
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)
        ld (clnnum), de
        ld hl, (clines)
        ld a, h
        rrca
        rrca
        and $3F
        cp CMP_LTP
        jp nc, cnomem
        ld hl, cltcnt
        cp (hl)
        jr c, .have
        inc (hl)
        ld hl, cltpg
        add hl, a
        ld c, PGU_CMP
        call pgalloc
        jp c, cnomem
        ld (hl), a
.have:  ld hl, (clines)
        push hl
        call clt
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        ld de, (caddr)
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        ld a, (cpage)
        ld (hl), a
        pop hl
        inc hl
        ld (clines), hl
        ld a, (txpage)
        nextreg $54, a
        ret

; DE = where the code for line HL is, A = its page. Carry set if there is no
; such line.
cplook: ld (.num), hl
        ld de, 0                        ; DE = the first it can be,
        ld bc, (cltop)                  ; BC = the one after the last
.lp:    ld h, d
        ld l, e
        or a
        sbc hl, bc
        jr z, .end
        ld h, d
        ld l, e
        add hl, bc
        srl h
        rr l                            ; HL = the one in the middle
        push hl
        call .cmp
        pop hl
        jr c, .lo                       ; it is before the line
        ld b, h
        ld c, l
        jr .lp
.lo:    inc hl
        ex de, hl
        jr .lp
.end:   ex de, hl
        ld de, (cltop)
        or a
        sbc hl, de
        scf
        jr z, .none
        add hl, de
        call .cmp
        scf
        jr nz, .none
        inc hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld b, (hl)
        or a
.none:  ld a, (txpage)
        nextreg $54, a
        ld a, b
        ret
; Compare entry HL's number with the line: carry if it is less, Z if equal.
; HL = its last byte.
.cmp:   call clt
        push de
        ld e, (hl)
        inc hl
        ld d, (hl)
        push hl
        ex de, hl
        ld de, 0
.num    EQU $ - 2
        or a
        sbc hl, de
        pop hl
        pop de
        ret

; NEWSTT: go on in the code for line CURLIN.
cpline: ld hl, (curlin)
        call cplook
        ret c
        ld (cretad), de
        ld (cretpg), a
        ret

; ---- in every page of code -------------------------------------------------------
rtimg:
        DISP $8000
        INCLUDE "bas_comprt.asm"
rt_code:                                ; the program's code starts here
        ENT

; ---- the compiler's variables ----------------------------------------------------
cmsav:  dw 0
cpass:  db 0                            ; 1 or 2
cpos:   dw 0                            ; the place in CBUF
caddr:  dw 0                            ; where CBUF will go,
cpage:  db 0                            ; in this page,
cpgidx: db 0                            ; which is this one of CPGS
cpgcnt: db 0                            ; pages there are
cpgs:   ds CMP_PGS
cltcnt: db 0                            ; pages of line table,
cltpg:  ds CMP_LTP                      ; and them: number, address, page, 3 spare
clines: dw 0                            ; lines so far,
cltop:  dw 0                            ; and in all, once that is known
cvars:  dw 0                            ; simple variables,
cvtab:  ds 2 * CMP_VARS                 ; and their names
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
