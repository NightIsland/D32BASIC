; Strings: descriptors, temporaries, string space and garbage collection,
; and the string functions.
;
; A descriptor is 5 bytes: length, 0, address (big-endian), 0, the same
; shape as a variable's value. Strings live in string space (FRETOP up to
; MEMSIZ) or, for literals in a stored program, in the program text itself.
; Results of string expressions are kept in a small stack of temporary
; descriptors (TEMPST); FACMO holds a pointer to the current descriptor.

; ---- allocation ------------------------------------------------------------

; Reserve A bytes of string space for a new string. Sets DSCTMP (length
; and address) and FRESPC. Returns HL = address. The current FAC descriptor
; pointer is saved in DSCPNT first, as the string functions expect.
strini: ld hl, (facmo)
        ld (dscpnt), hl
strspa: ld c, a
        ld a, (hpfst)
        or a
        ld a, c
        jr z, .ws
        ld hl, strbuf               ; put together there: see HPPUT
        ld (frespc), hl
        ld (dsctmp), a
        ld a, $FF
        ld (dsctmp + 4), a
        ret
.ws:    push af
        call getspa
        pop af
        ld (dsctmp), a
        ld a, h
        ld (dsctmp + 2), a
        ld a, l
        ld (dsctmp + 3), a
        xor a
        ld (dsctmp + 4), a
        ret

; HL = A bytes of string space (garbage collecting once if needed), also
; stored in FRESPC. ?OS ERROR if there is still no room. Preserves A.
getspa: push bc
        ld b, a
        xor a
        ld (garbfl), a
.try:   ld e, b
        ld d, 0
        ld hl, (fretop)
        or a
        sbc hl, de
        jr c, .full
        ld de, (stktop)             ; string space ends at the stack
        or a
        sbc hl, de
        jr c, .full
        add hl, de
        ld (fretop), hl
        ld (frespc), hl
        ld a, b
        pop bc
        ret
.full:  ld a, (garbfl)
        or a
        ld e, ERR_OS
        jp nz, error
        push bc
        call garbag
        pop bc
        ld a, $FF
        ld (garbfl), a
        jr .try

; DSCTMP's text is complete: if strings are in pages, store it there.
strcmt: ld a, (dsctmp + 4)
        inc a
        ret nz
        FARJP hpput

; Push DSCTMP on the temporary stack and make it the FAC's value.
putnew: call strcmt
        ld hl, (temppt)
        ld de, tempend
        or a
        sbc hl, de
        jr nz, .ok
        ld e, ERR_ST
        jp error
.ok:    add hl, de
        ld (lastpt), hl
        ld (facmo), hl
        ex de, hl
        ld hl, dsctmp
        ld bc, STRSIZ
        ldir
        ld (temppt), de
        ld a, $FF
        ld (valtyp), a
        ret

; ---- literals --------------------------------------------------------------

; String literal: HL points at the opening quote.
strlti: inc hl
        ld a, '"'
        ld (charac), a
        ld (endchr), a
; Make a string of the text at HL, ending at a zero or at the CHARAC or
; ENDCHR character. A closing quote is skipped. STRNG2 = the character after
; the string. Literals in the stored program are used where they are; other
; text (the input buffer, number output) is copied into string space.
strlit: ld (strng1), hl
        ld b, 0
.scan:  ld a, (hl)
        or a
        jr z, .end
        ld c, a
        ld a, (charac)
        cp c
        jr z, .term
        ld a, (endchr)
        cp c
        jr z, .term
        inc hl
        inc b
        jr .scan
.term:  ld a, c
        cp '"'
        jr nz, .end
        inc hl
.end:   ld (strng2), hl
        ld hl, (strng1)
        call inprog
        ld a, b
        jr c, .copy
        ld (dsctmp), a              ; point into the program text
        ld a, h
        ld (dsctmp + 2), a
        ld a, l
        ld (dsctmp + 3), a
        ld a, (txpage)
        ld (dsctmp + 4), a
        jp putnew
.copy:  call strspa
        ld hl, (strng1)
        ld a, (dsctmp)
        ld b, a
        call movstr
        jp putnew

; Carry clear if HL lies in the program text (slot 4). Preserves all but AF.
inprog: ld a, h
        and $E0
        xor $80
        ret z
        scf
        ret

; Carry clear if a string in page A is in the program text.
dscprg: call pguse
        cp PGU_PROG
        ret z
        scf
        ret

; Copy B bytes from HL to FRESPC, advancing FRESPC.
movstr: ld de, (frespc)
        ld a, b
        or a
        jr z, .done
        ld c, b
        ld b, 0
        ldir
.done:  ld (frespc), de
        ret

; Copy the string whose descriptor is at HL to FRESPC.
movins: call dsctxt
        jr movstr

; B = length, HL = address and A = page (0: always mapped) of the string
; whose descriptor is at HL. Preserves DE.
dscget: push de
        ld b, (hl)
        inc hl
        inc hl
        ld d, (hl)
        inc hl
        ld e, (hl)
        inc hl
        ld a, (hl)
        ex de, hl
        pop de
        ret

; The same, ready to be read: B = length, HL = the text.
dsctxt: call dscget
; Make the string at HL in page A, B characters, readable: if its page isn't
; the one in slot 4, copy it to a buffer. There are two buffers, used in
; turn, so two strings can be read at once. Preserves BC, DE.
strmap: or a
        ret z
        push hl
        ld hl, txpage
        cp (hl)
        pop hl
        ret z
        push de
        push bc
        nextreg $54, a
        ld a, (bncsel)
        xor 1
        ld (bncsel), a
        add a, strbnc >> 8
        ld d, a
        ld e, strbnc & $FF
        push de
        ld c, b
        ld b, 0
        inc bc                      ; (never zero; the buffer has 256)
        ldir
        ld a, (txpage)
        nextreg $54, a
        pop hl
        pop bc
        pop de
        ret

; ---- freeing temporaries ---------------------------------------------------

; Check the FAC is a string, then free it: B = A = length, HL = address.
frestr: call chkstr
frefac: ld hl, (facmo)
; Free the descriptor at HL if it is the newest temporary, and its text if
; that is the newest string. Returns B = A = length, HL = the text, ready to
; be read. STRAD, STRPG = where it really is, for a string to be read later.
fretmp: push hl
        call fretms
        pop hl
        push af                     ; Z: it was a temporary
        call dscget
        ld (strad), hl
        ld (strpg), a
        pop af
        jr nz, .ret
        push de
        ld de, (fretop)             ; at the bottom of string space?
        or a
        sbc hl, de
        add hl, de
        jr nz, .nofre
        push hl
        ld e, b
        ld d, 0
        add hl, de
        ld (fretop), hl
        pop hl
.nofre: pop de
.ret:   ld a, (strpg)
        call strmap
        ld a, b
        ret

; Pop the descriptor at HL off the temporary stack if it is the newest.
; Z if it was.
fretms: ld de, (lastpt)
        or a
        sbc hl, de
        ret nz
        ld (temppt), de
        ld hl, -STRSIZ
        add hl, de
        ld (lastpt), hl
        xor a
        ret

; ---- garbage collection ----------------------------------------------------

; Move every string in string space up to the top, highest first.
garbag: ld a, (hpfst)
        or a
        jr z, .ws
        FARJP hpgc
.ws:    push ix
        ld hl, gcchk
        ld (walkfn), hl
        call .gc
        pop ix
        ret
.gc:    ld hl, (memsiz)
        ld (fretop), hl
.pass:  ld hl, (stktop)
        ld (grbtop), hl             ; highest address found so far
        ld hl, 0
        ld (grbpnt), hl
        call strwlk
.move:  ld hl, (grbpnt)             ; none left: done
        ld a, h
        or l
        ret z
        push hl
        pop ix
        ld c, (ix+0)                ; BC = length
        ld b, 0
        ld h, (ix+2)
        ld l, (ix+3)
        add hl, bc
        dec hl                      ; HL = last byte of the string
        ld de, (fretop)
        dec de                      ; DE = new last byte
        lddr
        inc de                      ; new address
        ld (fretop), de
        ld (ix+2), d
        ld (ix+3), e
        jp .pass


; Call (WALKFN) with IX at every string descriptor: the temporaries, the
; simple variables and the array elements. Uses IX, ARYPNT.
strwlk:
        ld ix, tempst               ; temporaries
.tmp:   push ix
        pop hl
        ld de, (temppt)
        or a
        sbc hl, de
        jr nc, .vars
        call walkcb
        ld de, STRSIZ
        add ix, de
        jr .tmp
.vars:  ld ix, (vartab)             ; simple variables
.var:   push ix
        pop hl
        ld de, (arytab)
        or a
        sbc hl, de
        jr nc, .arys
        bit 7, (ix+1)
        jr z, .vnext
        inc ix
        inc ix
        call walkcb
        dec ix
        dec ix
.vnext: ld de, 7
        add ix, de
        jr .var
.arys:  ld ix, (arytab)             ; arrays
.ary:   push ix
        pop hl
        ld de, (strend)
        or a
        sbc hl, de
        ret nc
        ld d, (ix+2)                ; HL = end of this array
        ld e, (ix+3)
        push ix
        pop hl
        add hl, de
        ld (arypnt), hl
        bit 7, (ix+1)
        jr z, .anext
        ld e, (ix+4)                ; skip the header
        ld d, 0
        ex de, hl
        add hl, hl
        ld de, 5
        add hl, de
        ex de, hl
        add ix, de
.adsc:  push ix
        pop hl
        ld de, (arypnt)
        or a
        sbc hl, de
        jr nc, .anext
        call walkcb
        ld de, STRSIZ
        add ix, de
        jr .adsc
.anext: ld ix, (arypnt)
        jr .ary
walkcb: ld hl, (walkfn)
        jp (hl)

; Note the descriptor at IX if it is the highest string not yet moved.
gcchk:  ld a, (ix+0)
        or a
        ret z
        ld h, (ix+2)
        ld l, (ix+3)
        ld de, (fretop)
        or a
        sbc hl, de
        add hl, de
        ret nc                      ; already moved (or not in string space)
        ld de, (grbtop)
        or a
        sbc hl, de
        add hl, de
        ret c                       ; below STREND or below the best so far
        ld (grbtop), hl
        ld (grbpnt), ix
        ret

; ---- concatenation -------------------------------------------------------

; Left string in the FAC, TXTPTR at '+'. Concatenate the next operand.
cat:    ld hl, (facmo)
        push hl
        call eval
        call chkstr
        pop hl
        ld (strng1), hl
        ld a, (hl)
        ld hl, (facmo)
        add a, (hl)
        jp c, lserr
        call strini                 ; DSCPNT = right descriptor
        ld hl, (strng1)
        call movins
        ld hl, (dscpnt)
        call fretmp
        call movstr
        ld hl, (strng1)
        call fretmp
        call putnew
        jp lp_tstop

; ---- functions -------------------------------------------------------------

; LEN
fn_len: call lenset
        ld e, b
        jp sngflt
lenset: call frestr
        ld b, a
        xor a
        ld (valtyp), a
        ret

; ASC
fn_asc: call lenset
        ld a, b
        or a
        jp z, fcerr
        ld e, (hl)
        jp sngflt

; CHR$
fn_chr: call conint
        ld a, 1
        push de
        call strspa
        pop de
        ld (hl), e
chrdon: jp putnew

; STR$
fn_str: call chknum
        call fout
        ld hl, fbuffr
        xor a
        ld (charac), a
        ld (endchr), a
        jp strlit

; LEFT$(s$, n): HL = descriptor, B = n.
fn_left:
        push hl
        call chkcls
        pop hl
        ld a, (hl)                  ; n > length: whole string
        cp b
        jr nc, .ok
        ld b, a
.ok:    ld c, 0
substr: ld (dscpnt), hl             ; take B bytes from offset C
        ld a, b
        push bc
        call strspa
        ld hl, (dscpnt)
        call fretmp
        pop bc
        ld e, c
        ld d, 0
        add hl, de
        call movstr
        jp putnew

; RIGHT$(s$, n)
fn_right:
        push hl
        call chkcls
        pop hl
        ld a, (hl)
        sub b
        jr nc, .ok
        xor a
        ld b, (hl)
.ok:    ld c, a
        jr substr

; MID$(s$, start [, n])
fn_mid: ld a, b
        or a
        jp z, fcerr
        dec b
        push bc
        push hl
        ld e, $FF
        call chrgot
        cp ')'
        jr z, .def
        call chkcom
        call getbyt
.def:   call chkcls
        pop hl
        pop bc
        ld c, b                     ; C = offset, E = count
        ld a, (hl)
        sub c
        jr nc, .in
        xor a                       ; start beyond the end: empty
.in:    cp e
        jr c, .short
        ld a, e
.short: ld b, a
        jr substr

; VAL
fn_val: call lenset
        ld a, b
        or a
        jp z, zerofc
        ld e, b                     ; put a zero after the text
        ld d, 0
        push hl
        add hl, de
        ld a, (hl)
        ld (hl), 0
        ex (sp), hl                 ; stack: end, HL = text
        push af
        ld de, (txtptr)
        push de
        dec hl
        ld (txtptr), hl
        call chrget
        call fin
        pop de
        ld (txtptr), de
        pop af
        pop hl
        ld (hl), a
        ret

; PEEK
fn_peek:
        call getadr
        ld a, d
        inc a
        or e
        jr z, .io                   ; 65280: the joystick buttons
        call dmap
        jr c, .sys
        ld e, (hl)
        cp 2
        jr nz, .none
        call grget                  ; a graphics page
        ld e, a
.none:  call txback
        jp sngflt
.io:
.sys:   FARJP dgpeek                ; the Dragon's I/O and system variables

; Map Dragon address DE to ours in HL, and say in A what is there: 0 memory,
; 1 the text screen (1024-1535), 2 a graphics page (for GRGET and GRPUT).
; Carry set: nothing (the Dragon's direct page and system variables,
; 0-1023). From 1536 a Dragon has the graphics pages PCLEAR reserved, then
; the program and its variables, and at the top any memory CLEAR n,addr set
; aside, which is &H7A00 higher here. 32768 and up is unchanged. An address
; in the program may leave another page mapped: TXBACK puts TXPAGE's back.
dmap:   ld h, d
        ld l, e
        ld a, d
        cp $80
        jr nc, .own
        cp $04
        ret c
        cp $06
        jr nc, .ram
        ld de, SCRADR - $0400       ; the text screen
        add hl, de
        ld a, 1
        or a
        ret
.own:   cp PG_TOP >> 8              ; slot 4: the page of the string VARPTR
        jr nc, .same                ; was last given, if it was in the program
        ld a, (vppg)
        or a
        ret z
        nextreg $54, a
        jr .same
.ram:   ld a, (grtop)
        sub $7A + 1
        cp h
        jr c, .nogr
        ld a, h                     ; a graphics page
        add a, $7A
        ld h, a
        ld a, 2
        or a
        ret
.nogr:  call setasd
        jr c, .asd
        ld de, (vardrg)
        or a
        sbc hl, de
        jr c, .prog
        ld de, WORKSPACE            ; the variables
        add hl, de
.same:  xor a
        ret
.asd:   ld de, $7A00                ; set aside
        add hl, de
        jr .same
.prog:  add hl, de                  ; the program
        ld a, (grtop)
        sub $7A
        ld d, a
        ld e, 1
        or a
        sbc hl, de
        ret c                       ; the zero byte before it
        ld a, (prgfst)
.pg:    nextreg $54, a
        ld de, (PG_END)
        or a
        sbc hl, de
        ld de, PG_TXT
        add hl, de                  ; HL - this page's length
        jr nc, .here
        ld a, (PG_NEXT)
        or a
        jr nz, .pg
        scf                         ; the zeros after it
        ret
.here:  ld de, (PG_END)
        add hl, de
        jr .same
txback: ld a, (txpage)
        nextreg $54, a
        ret

; Carry set if Dragon address HL is in memory CLEAR n,addr set aside.
; Preserves HL.
setasd: ld de, (memsiz)
        ld a, d
        cp $FA
        ret nc                      ; none is (no carry)
        ld a, e                     ; MEMSIZ - (HL + $7A00)
        sub l
        ld a, d
        sbc a, h
        ret c
        cp $7A
        ret

; POKE addr, byte, with Dragon addresses (see DMAP). Writes to the Dragon's
; I/O area ($FF00 up) and system variables (below 1024) are ignored: they
; set up hardware, or interpreter state, that does not exist here.
st_poke:
        call evladr
        push de
        call chkcom
        call getbyt
        pop hl
        ld a, h
        inc a
        ret z                       ; I/O
        ex de, hl                   ; DE = the address, L = the byte
        push hl
        call dmap
        pop de
        jr c, .sys
        or a
        jr nz, .scr
        ld (hl), e
        jr txback
.scr:   dec a
        jr nz, .gr
        ld (hl), e
        jp render_hl                ; the text screen: redraw the cell
.gr:    ld a, e
        call grput
        FARJP gdirty                ; a graphics page on show: redraw it
.sys:   FARJP dgpoke                ; the Dragon's system variables

; INSTR([start,] search$, target$)
fn_instr:
        call chkopn
        call frmevl
        ld e, 1
        ld a, (valtyp)
        or a
        jr nz, .str
        call conint
        ld a, e
        or a
        jp z, fcerr
        push de
        call chkcom
        call frmevl
        call chkstr
        jr .s2
.str:   push de
.s2:    ld hl, (facmo)
        push hl
        call chkcom
        call frmevl
        call chkstr
        call chkcls
        call frefac                 ; target: B = length, HL = text
        ld (strng2), hl
        ld a, b
        ld (dsctmp), a
        pop hl
        call fretmp                 ; search: B = length, HL = text
        pop de                      ; E = start
        ld a, e
        ld (count), a
        ld c, b
        dec a
        ld e, a
        ld d, 0
        cp c
        jr nc, .none                ; start beyond the end
        add hl, de                  ; HL = first place to try
        ld a, c
        sub e
        ld c, a                     ; C = characters left
        ld a, (dsctmp)
        or a
        jr z, .found                ; empty target: found at start
.try:   ld a, (dsctmp)
        ld b, a
        ld a, c
        cp b
        jr c, .none
        push hl
        ld de, (strng2)
.cmp:   ld a, (de)
        cp (hl)
        jr nz, .miss
        inc hl
        inc de
        djnz .cmp
        pop hl
        jr .found
.miss:  pop hl
        inc hl
        dec c
        ld a, (count)
        inc a
        ld (count), a
        jr .try
.none:  xor a
        ld (count), a
.found: ld a, (count)
        ld e, a
        jp sngflt

; STRING$(n, char or string)
fn_string:
        call chkopn
        call getbyt
        push de
        call chkcom
        call frmevl
        call chkcls
        ld a, (valtyp)
        or a
        jr z, .num
        call frefac
        ld a, b
        or a
        jp z, fcerr
        ld e, (hl)
        jr .have
.num:   call conint
.have:  pop bc                      ; C = count
        ld a, c
        push de
        call strspa
        pop de
        ld b, c
        ld a, b
        or a
        jr z, .done
.fill:  ld (hl), e
        inc hl
        djnz .fill
.done:  jp putnew

; HEX$
fn_hex: call getadr
        ld hl, fbuffr
        ld c, 0                     ; nonzero once a digit is out
        ld a, d
        call .byte
        ld a, e
        call .byte
        ld a, c
        or a
        jr nz, .end
        ld (hl), '0'
        inc hl
.end:   ld (hl), 0
        ld hl, fbuffr
        xor a
        ld (charac), a
        ld (endchr), a
        jp strlit
.byte:  push af
        rrca
        rrca
        rrca
        rrca
        call .dig
        pop af
.dig:   and $0F
        jr nz, .out
        inc c
        dec c
        ret z
.out:   ld c, 1
        add a, '0'
        cp '9' + 1
        jr c, .put
        add a, 7
.put:   ld (hl), a
        inc hl
        ret

; INKEY$
fn_inkey:
        ld a, (inkchr)
        or a
        jr nz, .got
        call polcat
        jr nz, .got
        xor a
.got:   push af
        xor a
        ld (inkchr), a
        pop af
        or a
        jr z, .empty
        push af
        ld a, 1
        call strspa
        pop af
        ld (hl), a
        jp putnew
.empty: xor a
        call strspa
        jp putnew

; MEM: free bytes between the arrays and the stack.
fn_mem: ld hl, 0
        add hl, sp
        ld de, (strend)
        or a
        sbc hl, de
        ex de, hl
        jp givuns

; TIMER
fn_timer:
        di
        ld de, (ticker)
        ei
; FAC = unsigned 16-bit DE.
givuns: xor a
        ld (valtyp), a
        ld a, d
        ld (facho), a
        ld a, e
        ld (facmoh), a
        ld b, $90
        xor a
        sub 1                       ; carry set: positive
        jp floatc

; VARPTR(var)
fn_varptr:
        call chkopn
        call ptrget
        call chkcls
        ld a, (valtyp)
        or a
        ld a, (elpg)
        jr z, .arr
        push hl                     ; a string: see DMAP
        call dscget
        pop hl
.arr:   or a
        jr z, .num
        ld (vppg), a
.num:   ex de, hl
; The Dragon's address for DE, the way DMAP goes, if it has one: below 32768
; and below any memory set aside at the top. Otherwise our own address.
dragad: ld hl, -WORKSPACE
        add hl, de
        jr nc, .own
        push de
        ld de, (vardrg)
        add hl, de
        jr c, .far
        bit 7, h
        jr nz, .far
        call setasd
        jr c, .far
        pop de
        ex de, hl
        jp givuns
.far:   pop de
.own:   jp givuns

; VARDRG = where the variables would start on a Dragon: after the graphics
; pages and the program (32768 if that is past the end of its memory).
setvrd: call prglen
        ld a, (grtop)
        sub $7A
        ld d, a
        ld e, 1
        add hl, de
        jr c, .far
        bit 7, h
        jr z, .st
.far:   ld hl, $8000
.st:    ld (vardrg), hl
        ret

; POS(n)
fn_pos: call chknum
        ld a, (devpos)
        ld e, a
        jp sngflt

; MID$(var$, start [, n]) = string$: overwrite part of a string variable.
lhmid:  call chrget
        call chkopn
        call ptrget
        call chkstr
        push hl                     ; the variable
        call chkcom
        call getbyt
        ld a, e
        or a
        jp z, fcerr
        dec a
        push af                     ; start offset
        ld e, $FF
        call chrgot
        cp ')'
        jr z, .def
        call chkcom
        call getbyt
.def:   push de                     ; count
        call chkcls
        SYNCHK TK_EQUAL
        call frmevl
        call chkstr
        pop bc                      ; C = count
        pop af
        ld b, a                     ; B = start offset
        pop hl                      ; the variable's descriptor
        push bc
        push hl
        call dscget                 ; text in the program? Copy it first
        call dscprg
        pop hl
        jr c, .inspc
        push hl
        ld a, (hl)
        call strini
        pop hl
        push hl
        call movins
        call strcmt
        pop de
        push de
        ld hl, dsctmp
        ld bc, STRSIZ
        ldir
        pop hl
.inspc: push hl
        call frefac                 ; B = source length, HL = source text
        ex de, hl                   ; DE = source
        pop hl
        ld a, b
        pop bc                      ; B = start, C = count
        cp c
        jr nc, .c1
        ld c, a                     ; no more than the source
.c1:    ld a, (hl)                  ; the variable's length
        sub b
        jp c, fcerr                 ; start beyond the end
        jp z, fcerr
        cp c
        jr nc, .c2
        ld c, a                     ; no more than the rest of the variable
.c2:    push bc
        call dscget                 ; HL = variable text, in page A
        ld (strpg), a
        pop bc
        ld a, c
        ld c, b
        ld b, 0
        add hl, bc
        or a
        ret z
        ld c, a
        ex de, hl
        ld a, (strpg)
        or a
        jr z, .cpy
        push de                     ; the source may be in slot 4 too
        push bc
        ld de, strbuf
        ldir
        pop bc
        pop de
        ld hl, strbuf
        nextreg $54, a
        ldir
        jp txback
.cpy:   ldir
        ret
