; The BASIC interpreter core: start-up, the command loop, program storage,
; statement dispatch and the control-flow statements.
;
; The structure follows the Dragon ROM's so behaviour matches it closely:
; the same program, variable and stack layouts, the same error checks and
; the same text-pointer conventions (TXTPTR points at the last character
; read; CHRGET advances it).

MEMTOP          EQU $FFF0           ; top of BASIC memory (MEMSIZ at start)

; Error codes: offsets into errtab.
ERR_NF  EQU 0
ERR_SN  EQU 2
ERR_RG  EQU 4
ERR_OD  EQU 6
ERR_FC  EQU 8
ERR_OV  EQU 10
ERR_OM  EQU 12
ERR_UL  EQU 14
ERR_BS  EQU 16
ERR_DD  EQU 18
ERR_DV0 EQU 20
ERR_ID  EQU 22
ERR_TM  EQU 24
ERR_OS  EQU 26
ERR_LS  EQU 28
ERR_ST  EQU 30
ERR_CN  EQU 32
ERR_UF  EQU 34
ERR_FD  EQU 36
ERR_AO  EQU 38
ERR_DN  EQU 40
ERR_IO  EQU 42
ERR_FM  EQU 44
ERR_NO  EQU 46
ERR_IE  EQU 48
ERR_DS  EQU 50
ERR_NE  EQU 52
ERR_DF  EQU 54                      ; DragonDOS: disk full
ERR_FS  EQU 56                      ; DragonDOS: bad file name
ERR_PT  EQU 58                      ; DragonDOS: protected
ERR_FE  EQU 60                      ; DragonDOS: file exists
ERR_RE  EQU 62                      ; DragonDOS: read past the end ("FE")
ERR_TF  EQU 64                      ; DragonDOS: too many files

FORSIZ  EQU 22                      ; bytes in a FOR stack entry
GOSIZ   EQU 6                       ; bytes in a GOSUB stack entry

; ---------------------------------------------------------------------------
cold_start:
        ld sp, BOOT_STACK
        xor a
        ld (kb_head), a
        ld (kb_tail), a
        ld (devnum), a
        ld (trcflg), a
        ld (filein), a
        dec a
        ld (dosfh), a
        ld (kb_last), a
        ld (allock), a
        ld a, 1
        ld (nzlink), a
        FAR inpini                     ; joysticks and mouse
        FAR snd_init
        FAR set_init                   ; D32BASIC.CFG
        FAR ddinit                     ; which DMA is there?
        FAR grinit                     ; graphics pages, PCLEAR 4
        FAR spinit                     ; sprites: none shown
        FAR xrrun
        call grnchr
        ei
        call pginit                     ; the program's pages
        ld hl, WORKSPACE
        ld (vartab), hl
        ld hl, MEMTOP
        ld (endmem), hl
        ld (memsiz), hl
        ld (fretop), hl
        ld de, STRSPC
        or a
        sbc hl, de
        ld (stktop), hl
        ld sp, hl
        ld hl, rnd_seed
        ld de, rndx
        ld bc, 5
        ldir
        call scrtch
        ld hl, msg_banner
        call strout
        jp ready

rnd_seed:       db $80, $4F, $C7, $52, $59

; ---- errors ----------------------------------------------------------------
snerr:  ld e, ERR_SN
        jr error
fcerr:  ld e, ERR_FC
        jr error
omerr:  ld e, ERR_OM
        jr error
tmerr:  ld e, ERR_TM
        jr error
ulerr:  ld e, ERR_UL
        jr error
overr:  ld e, ERR_OV
        jr error
dv0err: ld e, ERR_DV0
        jr error
iderr:  ld e, ERR_ID
        jr error
bserr:  ld e, ERR_BS
        jr error
lserr:  ld e, ERR_LS
        jr error
; Report error E ("?xx ERROR [IN line]") and return to the command level.
error:
        ld hl, (errhk)                  ; is this while converting a line?
        ld a, h
        or l
        jr z, .no
        jp (hl)
.no:    nextreg $51, CORE_PAGE + 1      ; the core back in slot 1, whatever a
                                        ; code page had there
        ld a, (txpage)
        nextreg $54, a
        ld a, e
        ld (errnum), a
        FAR zxetry                      ; ZXERROR ON: it may see to this one
        FAR nxoff                      ; no sprites, tiles, Copper
        call stkini
        xor a
        ld (devnum), a
        call errtrap                    ; ERROR GOTO
        call condcr
        call outqst
        ld hl, errtab
        ld a, (errnum)
        ld e, a
        ld d, 0
        add hl, de
        ld a, (hl)
        call chrout
        inc hl
        ld a, (hl)
        call chrout
        ld hl, msg_error
errfin: call strout
        ld hl, (curlin)
        ld a, h
        inc a
        jr z, ready
        call inprt
ready:
        FAR dos_abort
        FAR snd_stop
        call condcr
        ld hl, msg_ok
        call strout
main:
        ld a, (filein)
        or a
        jr nz, .file
        call autoin                     ; HL = BUF-1, carry = BREAK
        jr .line
.file:  FAR dos_line
.line:
        ld de, $FFFF
        ld (curlin), de
        jr c, mainbk
        ld (txtptr), hl
        call chrget
        jr z, .blank
        jr c, main1                     ; starts with a line number
        ld a, (filein)                  ; a file may hold only numbered lines
        or a
        ld e, ERR_DS
        jp nz, error
        call chkbye                     ; BYE: back to NextZXOS
        FAR crunch
        jp gone
.blank: ld a, (filein)
        or a
        jr z, main
        ld a, (eofflg)
        or a
        jr z, main
        FARJP dos_ldend                    ; the end of a file being loaded

; A numbered line: delete any old line with that number, then insert.
main1:
        call linget
        call autend                     ; an empty AUTO line
edtent: ld hl, (linnum)                 ; (EDIT comes here, TXTPTR = BUF)
        ld a, h                         ; BUFLNM is big-endian
        ld (buflnm), a
        ld a, l
        ld (buflnm + 1), a
        FAR crunch                      ; BC = length of crunched line
        ld a, (filein)
        dec a
        jr z, .slow
        inc a
        jr z, .slow
        ld a, c                         ; a file's second line or later: RUNC
        call insln                      ; can wait for the end (DOS_LDEND)
        jp main
.slow:  ld hl, $FFFF
        ld (insnum), hl
        ld a, c
        call insln
        call runc
        ld hl, filein
        ld a, (hl)
        or a
        jp z, main
        ld (hl), 2
        jp main
mainbk: xor a                           ; BREAK ends AUTO
        ld (autofl), a
        jp main

        INCLUDE "bas_prog.asm"
        INCLUDE "rt_dma.asm"

; NEW
st_new:
        ret nz
        FAR nxoff                      ; no sprites, tiles, Copper
        FAR scrfre                     ; and gives back screens 3 and 4,
        FAR smpfra                     ; and the sampled sounds
scrtch:
        call prgnew
runc:
        call txfst
        dec hl
        ld (txtptr), hl
clearc:
        ld hl, (memsiz)
        ld (fretop), hl
        call restor
        ld hl, (vartab)
        ld (arytab), hl
        ld (strend), hl
        call cpdrop
        call setvrd
        ld c, PGU_ARY                   ; the arrays and strings in pages
        call pgfall
        ld a, (hpfst)
        ld (hpcur), a
        ld hl, PG_NEXT + 3
        ld (hpptr), hl
; Reset the stack, string temporaries and CONT. Returns to the caller.
stkini:
        pop de                          ; return address
        ld hl, linmem                   ; forget where lines and variables are
        ld b, 0
        call zerob
        ld hl, arymem
        ld b, ARYREM * 4
        call zerob
        ld hl, tempst
        ld (temppt), hl
        ld sp, (stktop)
        xor a
        dec sp                          ; a zero byte so FNDFOR stops
        ld hl, 0
        add hl, sp
        ld (hl), a
        ld (oldtxt), a
        ld (oldtxt + 1), a
        ld (subflg), a
        ex de, hl
        jp (hl)

; ---- statement execution ---------------------------------------------------
newstt:
        ei
        call iscntc
        ld hl, (txtptr)
        ld (txtbeg), hl                ; start of statement, for CONT/INPUT
        ld a, (txpage)
        ld (txtbpg), a
        ld a, (hl)
        inc hl
        or a
        jr z, .endlin
        cp ':'
        jr z, gone
        jp snerr
.endlin:
        call lnchk                      ; (it may be in the next page)
        jr nz, .line
        ld (brkflg), a                  ; the end: A = 0
        jp endcon
.line:
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)
        ld (curlin), de
        ld (txtptr), hl
    IFNDEF NOCONV
        ld a, (trcflg)
        or a
        jp m, .trace
        FAR cpline                      ; its converted copy
        jr c, gone
        jp cpgo
.trace:
    ELSE
        ld a, (trcflg)
        or a
        jr z, gone
    ENDIF
        ld a, '['
        call chrout
        ex de, hl
        call linprt
        ld a, ']'
        call chrout
gone:   ld (cpsp), sp
        ld hl, (txtptr)
        ld (zxest), hl
        call chrget
        call gone3
        jp newstt

; ---- converted lines' way in and out (bas_comp.asm) --------------------------
; They are in slot 4, so whatever puts the program there is here.

; Do the statement after TXTPTR, in page TXTBPG, then go back to CRETAD if
; it ends at CSTEND.
cpstmt: ei
        ld a, (txtbpg)
        call txmap
        ld (cpsp), sp
        ld hl, (txtptr)
        ld (zxest), hl
        ld hl, cpback
        push hl
        call chrget
        jp gone3
; The statement ZXFN, which has what it needs, in the same way. Its text ends at DE
; in page A.
cpzx:   ld (txtptr), de
        ld (cstend), de
        ld (txtbpg), a
        call txmap
        ld (cpsp), sp
        ld hl, cpback
        push hl
        ld hl, (zxfn)
        jp fargo
; A = the number at HL in ZXARG, which must be under 256. HL = the next one.
; Preserves BC, DE.
zxbyt:  ld a, (hl)
        inc hl
        push af
        ld a, (hl)
        inc hl
        or a
        jp nz, fcerr
        pop af
        ret
cpback: ld a, (trcflg)                  ; not if TRON is on, or the program
        dec a                           ; has changed
        jr nz, .int
        ld hl, (txtptr)
        ld de, (cstend)
        or a
        sbc hl, de
        jr nz, .int
        ld a, (txtbpg)
        ld hl, txpage
        cp (hl)
        jr z, cpgo
.int:   jp newstt
; RETURN to converted code from the interpreter.
cprets: pop hl
        ld (cretad), hl
        dec sp
        pop af
        or a
        jr z, cpback.int                ; the copy has gone (CPYIELD)
        ld (cretpg), a
; Go on in the code at CRETAD.
cpgo:   ld a, (cretpg)
        call txmap
        ld hl, 0
        ld (cpsp), hl
        xor a
        ld (valtyp), a
        ld hl, (cretad)
        jp (hl)
; A jump for the first time: HL points to what follows the call.
cplnkn: FAR clinkn
        jr cplnk
cplnkt: FAR clinkt
cplnk:  jr nc, cpgo
        jp newstt
; A key: see to it, then go on at DE. HL points to the statement's place.
cppoll: ld (cretad), de
        ld a, (txpage)
        ld (cretpg), a
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld a, (hl)
        ld (txtptr), de
        call txmap
        call iscntc
        jr cpgo
; Do the rest of the line after TXTPTR, in page A.
cpgone: call txmap
        jp gone
; Go on from the end of the statement at TXTPTR, in page A.
cpnew:  call txmap
        jp newstt
; FAC = the operand after TXTPTR, in page C.
cpeval: ld hl, eval
        jr cpexpr.go
; FAC = the expression at TXTPTR, which must end at CSTEND.
cpexpr: ld hl, .num
.go:    ld a, (txpage)
        push af
        ld (zxesp), sp
        ld a, c
        call txmap
        call jphl
        call chknum
.end:   pop af
        jp txmap
.num:   call frmnum
        ld hl, (txtptr)
        ld de, (cstend)
        or a
        sbc hl, de
        ret z
        jp snerr
; Someone needs pages: give up the copies, if a statement is with the
; interpreter. What the stack says of them goes too: a FOR entry's loop and a
; GOSUB entry's way back get page 0, and the program's text takes over.
; Z if there was nothing to give. Preserves BC, DE, HL.
cpyield:
        push hl
        ld hl, trcflg
        bit 0, (hl)
        jr z, .none
        ld hl, (cpsp)
        ld a, h
        or l
        jr z, .none
        push de
        push bc
.lp:    ld a, (hl)
        cp TK_SUB
        jr z, .sub
        cp TK_FOR
        jr nz, .end
        ld de, FORSIZ - 1
.zero:  add hl, de
        ld (hl), 0
        inc hl
        jr .lp
.sub:   ld de, 6
        add hl, de
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        push hl
        ld hl, cprets
        or a
        sbc hl, de
        pop hl
        jr nz, .lp                      ; the interpreter's own
        ld de, 2
        jr .zero
.end:   call cpdrop
        pop bc
        pop de
        or 1                            ; (NZ)
.none:  pop hl
        ret
; Forget the code. Preserves DE.
cpdrop: ld hl, trcflg
        res 0, (hl)
        ld c, PGU_CMP
        jp pgfall

; Execute the statement starting with A (flags from CHRGET).
gone3:
        ret z
        or a
        jp p, st_let
        cp TK_RENUM + 1
        jr nc, .notst
        sub $80
.disp:  add a, a
        ld l, a
        ld h, 0
        ld de, stmdsp
        add hl, de
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        call chrget
        jp fargo
.notst: cp TK_DOSFST
        jp c, snerr
        cp TK_DOSFST + NUM_DOS + NUM_EXT
        jr nc, .fn
        sub TK_DOSFST - NUM_STM         ; DOS entries follow RENUM's
        jr .disp
.fn:    cp $FF
        jp nz, snerr
        call chrget
        cp FN_MIDS
        jp z, lhmid
        cp FN_ZXREG
        jr nz, .tim
        call chrget
        FARJP st_zxreg
.tim:   cp FN_ZXERROR
        jr nz, .tim2
        call chrget
        FARJP st_zxerror
.tim2:  cp FN_TIMER
        jp nz, snerr
; TIMER = ticks (0-65535) sets the 50 Hz tick count.
        call chrget
        ld a, TK_EQUAL
        call synchr
        call evladr
        di
        ld (ticker), de
        ei
        ret

; A statement D32BASIC does not have: ?SN ERROR, or skipped when SETUP
; says to ignore them.
st_unimpl:
        ld a, (setign)
        or a
        jp z, snerr
        jp st_data

; Check for BREAK (and SHIFT-@ pause). Other keys are kept for INKEY$.
iscntc:
        call polcat
        ret z
.tst:   cp 3
        jr z, st_stop
        cp $13
        jr z, .hang
        ld (inkchr), a
        ret
.hang:  call polcat
        jr z, .hang
        jr .tst

; RESTORE
st_restore:
restor:
        ld hl, PG_TXT - 1
        ld (datptr), hl
        ld a, (prgfst)
        ld (datpg), a
        ret

; END / STOP
st_end:
        call chrgot
        scf                             ; carry clear (Z kept): END
        ccf
        jr ender
st_stop:
        scf
ender:  ret nz                          ; END/STOP must end the statement
        push af
        ld hl, (txtptr)
        ld (txtbeg), hl
        ld a, (txpage)
        ld (txtbpg), a
        pop af
        ld a, 0
        rra                             ; bit 7 = print BREAK
        ld (brkflg), a
        pop hl                          ; drop the NEWSTT return
endcon:
        ld hl, (curlin)
        ld a, h
        and l
        inc a
        jr z, .direct
        ld (oldlin), hl
        ld hl, (txtbeg)
        ld (oldtxt), hl
        ld a, (txtbpg)
        ld (oldpg), a
.direct:
        xor a
        ld (devnum), a
        ld a, (brkflg)
        or a
        jp p, ready
        FAR nxoff                      ; no sprites, tiles, Copper
        ld hl, msg_break
        jp errfin

; CONT
st_cont:
        ret nz
        ld e, ERR_CN
        ld hl, (oldtxt)
        ld a, h
        or l
        jp z, error
        ld (txtptr), hl
        ld a, (oldpg)
        call txmap
        ld hl, (oldlin)
        ld (curlin), hl
        ret

; CLEAR [strings[,memtop]]
st_clear:
        jp z, clearc
        call frmnum
        ld a, (facsgn)
        or a
        jp m, fcerr
        ld a, (facexp)                  ; 8192 or more: strings in pages, and
        ld b, 0                         ; none in the workspace
        cp $8E
        ld de, 0
        jr c, .few
        FAR hpneed                      ; B = the number of them
        push bc
        ld de, 0
        jr .n
.few:   push bc
        call posint                     ; DE = string space
.n:     push de
        ld hl, (memsiz)
        call chrgot
        jr z, .cur
        call chkcom
        call evladr                     ; DE = new memory size
        ld a, d                         ; a Dragon RAM address (1536 up)
        cp $80                          ; is &H7A00 higher here, as for
        jr nc, .top                     ; PEEK and POKE
        cp $06
        jr nc, .dragon
        ld hl, (memsiz)                 ; below 1536: keep the current top
        jr .cur
.dragon:
        ld hl, $7A00
        add hl, de
        ex de, hl
.top:   dec de
        ld hl, (endmem)
        or a
        sbc hl, de
        jr c, .om
        ex de, hl
.cur:   pop de                          ; HL = memsiz, DE = string space
        push hl
        or a
        sbc hl, de                      ; new stack top
        jr c, .om2
        push hl
        ld de, 2 * NUMLEV
        or a
        sbc hl, de
        jr c, .om3
        ld de, (vartab)
        or a
        sbc hl, de
        jr c, .om3
        pop hl
        ld (stktop), hl
        pop hl
        ld (memsiz), hl
        pop bc
        FAR hpset
        jp clearc
.om3:   pop hl
.om2:   pop hl
        jp omerr
.om:    pop de
        jp omerr

; RUN [line]
st_run:
        push af
        FAR nxoff                      ; no sprites, tiles, Copper
        call errclr
        FAR xrrun                      ; PLAY and DRAW defaults
        pop af
        jp z, runc
        cp '"'
        jr nz, .line
        FARJP st_runf
.line:
        call clearc
        jr runc2

; GO TO / GO SUB
st_go:
        ld b, a
ongo:   call chrget
        ld a, b
        cp TK_TO
        jr z, st_goto
        cp TK_SUB
        jp nz, snerr
gosub:
        ld b, 3
        call getstk
        ld a, (txpage)                  ; the entry goes on top of our return:
        push af                         ; page (one byte), text pointer, line,
        inc sp                          ; token
        ld hl, (txtptr)
        push hl
        ld hl, (curlin)
        push hl
        dec sp
        ld hl, 0
        add hl, sp
        ld (hl), TK_SUB
runc2:  call st_goto
        jp newstt

st_goto:
        call chrgot
        call linget
        call lmslot                     ; is the line remembered?
        ld a, (hl)
        or a
        jr z, .search
        ld c, a                         ; C = its page
        inc l
        ld e, (hl)
        inc l
        ld d, (hl)
        ex de, hl                       ; HL = the line, if it is still
        nextreg $54, a                  ; the one with that number
        push hl
        inc hl
        inc hl
        ld a, (linnum + 1)
        cp (hl)
        jr nz, .other
        inc hl
        ld a, (linnum)
        cp (hl)
        jr nz, .other
        pop hl
        ld a, c
        ld (txpage), a
        jr dexptr
.other: pop hl
        ld a, (txpage)
        nextreg $54, a
.search:
        call remn                       ; HL = end of this line
        inc hl
        ex de, hl
        ld hl, (curlin)
        ld bc, (linnum)
        or a
        sbc hl, bc                      ; curlin - target
        ex de, hl
        jr c, .fwd                      ; target after: search from here
        call txfst
.fwd:   call fndlop
        jp c, ulerr
        ex de, hl                       ; remember it
        call lmslot
        ld a, (txpage)
        ld (hl), a
        inc l
        ld (hl), e
        inc l
        ld (hl), d
        ex de, hl
dexptr: dec hl
        ld (txtptr), hl
        ret

; RETURN
; HL = the place in LINMEM for line LINNUM. Preserves BC, DE.
lmslot: ld hl, (linnum)
        ld a, l
        rrca                            ; (lines often go up in tens)
        xor h
        and 31
        add a, a
        add a, a
        ld l, a
        ld h, high linmem
        ret

; Forget where lines are, and converted ones: the program is changing.
; Preserves DE.
lmclr:  ld hl, trcflg
        bit 0, (hl)
        call nz, cpdrop
        ld hl, linmem
        ld b, 128
; Zero B bytes at HL.
zerob:  ld (hl), 0
        inc hl
        djnz zerob
        ret

st_return:
        ret nz
        ld hl, $FFFF                    ; a FOR variable pointer never matches
        ld (forpnt), hl
        call fndfor
        ld sp, hl
        cp TK_SUB
        jr z, .ok
        ld e, ERR_RG
        jp error
.ok:    inc sp
        pop hl
        ld (curlin), hl
        pop hl
        ld (txtptr), hl
        dec sp
        pop af                          ; A = the page
strt2:  call txmap
; DATA: skip to the end of the statement.
st_data:
        call datan
        ld (txtptr), hl
        ret
; REM: skip to the end of the line.
st_rem:
        call remn
        ld (txtptr), hl
        ret

; Find the end of the statement (DATAN) or line (REMN) from TXTPTR,
; stepping over quoted text and counting IFs. HL = the terminator, A = it.
datan:  ld c, ':'
        jr remer0
remn:   ld c, 0
remer0: ld b, 0                         ; B = the other terminator
        ld hl, (txtptr)
.loop:  ld a, (hl)
        or a
        ret z
        cp c
        ret z
        inc hl
        cp '"'
        jr nz, .notq
        ld a, b                         ; swap terminators
        ld b, c
        ld c, a
        jr .loop
.notq:  cp $FF
        jr nz, .notfn
        inc hl                          ; skip the function token's 2nd byte
        jr .loop
.notfn: cp TK_IF
        jr nz, .loop
        push hl
        ld hl, ifcnt
        inc (hl)
        pop hl
        jr .loop

; IF expr THEN ... [ELSE ...]
st_if:
        call frmnum
        call chrgot
        cp TK_GO
        jr z, .go
        SYNCHK TK_THEN
.go:    ld a, (facexp)
        or a
        jr nz, docond
        xor a
        ld (ifcnt), a
.skip:  call st_data
        or a
        ret z                           ; end of line: no ELSE
        call chrget
        cp TK_ELSE
        jr nz, .skip
        ld hl, ifcnt
        dec (hl)
        jp p, .skip
        call chrget
docond: ld hl, (txtptr)
        dec hl
        ld (zxest), hl
        call chrgot
        jp c, st_goto
        jp gone3

; ON expr GOTO/GOSUB line,line...
st_on:
        call getbyt                     ; E = value
        ld a, e
        ld (faclo), a
        call chrgot
        SYNCHK TK_GO
        cp TK_SUB
        jr z, .ok
        cp TK_TO
        jp nz, snerr
.ok:    ld b, a
.loop:  ld hl, faclo
        dec (hl)
        jp z, ongo
        push bc
        call chrget
        call linget
        pop bc
        cp ','
        jr z, .loop
        ret

; Read a line number at TXTPTR into LINNUM (0-63999). A = terminator.
linget:
        push af
        ld hl, 0
        ld (linnum), hl
        pop af
.more:  ret nc
        sub '0'
        ld c, a
        ld hl, (linnum)
        ld a, h
        cp 25                           ; must stay below 64000
        jp nc, snerr
        add hl, hl
        ld d, h
        ld e, l
        add hl, hl
        add hl, hl
        add hl, de
        ld b, 0
        add hl, bc
        ld (linnum), hl
        call chrget
        jr .more

; Find a FOR entry on the stack for variable FORPNT (any FOR if FORPNT is
; zero, setting FORPNT). Called directly from a statement routine. Z set:
; found, HL = the entry. Otherwise HL = the first non-FOR entry, A = its
; token.
fndfor:
        ld hl, 4
        add hl, sp
.loop:  ld a, (hl)
        cp TK_FOR
        ret nz
        push hl
        inc hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        ld hl, (forpnt)
        ld a, h
        or l
        jr z, .set
        or a
        sbc hl, de
        jr z, .found
        pop hl
        ld de, FORSIZ
        add hl, de
        jr .loop
.set:   ld (forpnt), de
.found: pop hl
        xor a
        ret

; Make room for B two-byte entries on the stack, else ?OM ERROR.
getstk:
        ld l, b
        ld h, 0
        add hl, hl
        ld de, (strend)
        add hl, de
; HL = an address; ?OM ERROR unless it is NUMLEV*2 bytes below the stack.
reason:
        ld de, 2 * NUMLEV
        add hl, de
        jp c, omerr
        ex de, hl
        ld hl, 4                        ; our return plus the caller's
        add hl, sp
        or a
        sbc hl, de
        ret nc
        jp omerr

; Move LOWTR..HIGHTR up so it ends at HIGHDS. LOWDS = new start of block.
bltu:
        ld hl, (highds)
        call reason
        ld hl, (hightr)
        ld de, (lowtr)
        or a
        sbc hl, de                      ; bytes to move
        ld b, h
        ld c, l
        ld hl, (hightr)
        dec hl
        ld de, (highds)
        dec de
        ld a, b
        or c
        jr z, .none
        lddr
.none:  inc de
        ld (lowds), de
        ret

; FOR var = start TO limit [STEP step]
st_for:
        ld a, $80
        ld (subflg), a
        call st_let
        call fndfor
        pop bc                          ; drop the NEWSTT return
        jr nz, .new
        ld de, FORSIZ                   ; drop the old entry and all after it
        add hl, de
        ld sp, hl
.new:   ld b, 11
        call getstk
        call datan                      ; HL = end of statement
        xor a                           ; (where converted code has the start
        push af                         ; of the loop, and 0 here)
        inc sp
        push af
        ld a, (txpage)
        push af
        inc sp                          ; page (one byte),
        push hl                         ; text pointer, then line number
        ld hl, (curlin)
        push hl
        SYNCHK TK_TO
        call frmnum                     ; the limit
        ld hl, -5
        add hl, sp
        ld sp, hl
        call movmf                      ; limit, packed
        ld hl, fone
        call movfm
        call chrgot
        cp TK_STEP
        jr nz, .one
        call chrget
        call frmnum
.one:   call sign
        ld b, a                         ; B = sign of step
        ld hl, -6
        add hl, sp
        ld sp, hl
        push hl
        call movmf                      ; step at (SP), sign after it
        pop hl
        ld de, 5
        add hl, de
        ld (hl), b
        ld hl, (forpnt)
        push hl
        dec sp
        ld hl, 0
        add hl, sp
        ld (hl), TK_FOR
        jp newstt

; NEXT [var[,var...]]
st_next:
        ld hl, 0
        jr z, stxfor
getfor: call ptrget
stxfor: ld (forpnt), hl
        call fndfor
        jr z, .have
        ld e, ERR_NF
        jp error
.have:  ld sp, hl
        inc hl
        inc hl
        inc hl
        call movfm                      ; the step
        ld hl, 8
        add hl, sp
        ld a, (hl)
        ld (facsgn), a
        ld hl, (forpnt)
        call fadd
        ld hl, (forpnt)
        call movmf
        ld hl, 9
        add hl, sp
        call fcomp                      ; A = sign(var - limit)
        ld hl, 8
        add hl, sp
        sub (hl)
        jr z, .done
        ld hl, 14
        add hl, sp
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (curlin), de
        ld e, (hl)
        inc hl
        ld d, (hl)
        ld (txtptr), de
        inc hl
        ld a, (hl)
        call txmap
        jp newstt
.done:  ld hl, FORSIZ
        add hl, sp
        ld sp, hl
        call chrgot
        cp ','
        jp nz, newstt
        call chrget
        call getfor                     ; leaves a dummy return address

; TRON / TROFF
st_tron:
        ld hl, trcflg
        set 7, (hl)
        ret
st_troff:
        ld hl, trcflg
        res 7, (hl)
        ret

; ---- character scanning ----------------------------------------------------

; CHRGET: advance TXTPTR and read the character there, skipping spaces.
; CHRGOT: read the current character again. Z = end of statement (0 or
; ':'), C = a digit. Preserves BC, DE, HL.
; These run more than anything else, so they are written for speed.
chrgot:
        push hl
        ld hl, (txtptr)
        ld a, (hl)
        cp ' '
        jr z, chrspc
        pop hl
        cp ':'
        ret nc
        cp '0'
        ccf                             ; digit: C set
        inc a                           ; zero: Z set
        dec a
        ret
chrget:
        push hl
        ld hl, (txtptr)
chrspc: inc hl
        ld a, (hl)
        cp ' '
        jr z, chrspc
        ld (txtptr), hl
        pop hl
        cp ':'
        ret nc
        cp '0'
        ccf
        inc a
        dec a
        ret

; The current character must equal A; skip it, else ?SN ERROR.
synchr:
        push hl
        ld hl, (txtptr)
        cp (hl)
        pop hl
        jp nz, snerr
        jr chrget
chkcom: SYNCHK ','
        ret
chkopn: SYNCHK '('
        ret
chkcls: SYNCHK ')'
        ret

; Is A a letter? Carry clear if so.
isletc:
        cp 'A'
        ret c
        cp 'Z' + 1
        ccf
        ret

        INCLUDE "bas_io.asm"
        INCLUDE "bas_list.asm"
        INCLUDE "bas_eval.asm"
        INCLUDE "bas_stmt.asm"
        INCLUDE "bas_string.asm"
        INCLUDE "bas_float.asm"
        INCLUDE "bas_fout.asm"
        INCLUDE "bas_trans.asm"
        INCLUDE "bas_edit.asm"
        INCLUDE "bas_using.asm"
        INCLUDE "bas_ddos.asm"

; ---- tables and messages ---------------------------------------------------
        INCLUDE "tables_gen.inc"

errtab: db "NFSNRGODFCOVOMULBSDD/0IDTMOSLSSTCNUFFDAODNIOFMNOIEDSNE"
        db "DFFSPTFEFETF"
msg_error:      db " ERROR", 0
msg_in:         db " IN ", 0
msg_ok:         db "OK", 13, 0
msg_break:      db 13, "BREAK", 0
msg_banner:     db "D32BASIC 2.0 FOR SPECTRUM NEXT", 13
                db "DRAGON 32 COMPATIBLE BASIC", 13, 13, 0
