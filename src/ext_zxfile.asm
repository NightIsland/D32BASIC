; Next extension: ZXLOAD and ZXSAVE, pictures in and out of the PMODE 5, 6
; and 7 screens.
;
;   ZXLOAD "name"[,screen]      ZXSAVE "name"[,screen]
;
; The file is a Next .SL2 picture (the extension added when the name has
; none): 49,152 bytes, one byte a point, rows top to bottom, colours as in
; PMODE 5. In PMODE 6 and 7 it is 81,920 bytes, as the hardware keeps them:
; column by column, each top to bottom, with two points a byte in PMODE 7
; (the left one in the high half). The screen is 1 or 2 of the mode (PMODE 5
; in the Dragon's modes), by default the one being drawn on. It
; need not be on show, so a program can load a picture out of sight and
; then show it with SCREEN 1. LOAD and SAVE are untouched.
;
; The file goes through DOSBUF 512 bytes at a time: esxDOS pages the ROM
; over slots 0 and 1, so a screen page is only in slot 1 between calls.

P5CHKS          EQU 49152 / DBUFSZ  ; a picture's length in DOSBUFs
P6CHKS          EQU 81920 / DBUFSZ

st_zxload:
        xor a
        jr zxfile
st_zxsave:
        ld a, 1
zxfile: push af
        ld de, ext_sl2
        call getnam
        call chrgot                 ; ",screen": its first 8K page in C
        ld a, (p5draw)
        ld c, a
        jr z, .scr
        call chkcom
        call getbyt
        call p5scr
        ld c, a
        call chrgot
        jp nz, snerr
.scr:   pop af
        push bc
        or a
        jr nz, .save
        ld b, FA_READ               ; ZXLOAD: the file must be one picture
        call dopen
        ld a, (dosfh)
        ld ix, rfstat
        ld l, F_FSTAT
        call dos_call
        jp c, doserr
        ld a, (rfstat + 7)          ; the length: 512 * the chunks
        or a
        jp nz, fmerr
        ld a, (rfstat + 10)
        or a
        jp nz, fmerr
        pop bc
        call zxchks
        ld l, b
        ld h, 0
        add hl, hl
        ld de, (rfstat + 8)
        sbc hl, de
        jp nz, fmerr
        ld hl, $2000                ; where in the page
.ld:    push bc
        push hl
        ld a, (dosfh)
        ld ix, dosbuf
        ld bc, DBUFSZ
        ld l, F_READ
        call dos_call
        jp c, doserr
        pop de                      ; DE = where in the page
        pop bc
        push bc
        ld a, c
        nextreg $51, a
        ld hl, dosbuf
        ld bc, DBUFSZ
        ldir
        call p5unmp
        ex de, hl
        pop bc
        call zxnext
        djnz .ld
        jp dclose
.save:  ld b, FA_WRITE | FA_CREATE_AL
        call dopen
        pop bc
        call zxchks
        ld hl, $2000
.sv:    push bc
        ld a, c
        nextreg $51, a
        ld de, dosbuf
        ld bc, DBUFSZ
        ldir
        call p5unmp
        push hl
        ld a, (dosfh)
        ld ix, dosbuf
        ld bc, DBUFSZ
        ld l, F_WRITE
        call dos_call
        jp c, doserr
        pop hl
        pop bc
        call zxnext
        djnz .sv
        jp dclose

; B = the 512-byte chunks in a picture for this mode.
zxchks: ld a, (scmode)
        cp 6
        ld b, P5CHKS
        ret c
        ld b, P6CHKS
        ret

; HL just past a 512-byte chunk of page C: at the end of the page, go on
; to the start of the next one. Preserves B.
zxnext: ld a, h
        cp $40
        ret nz
        ld h, $20
        inc c
        ret

ext_sl2:
        db ".SL2", 0

; ZXCOPPER "name" (ext_copper.asm), the name in the FAC: the Copper's changes
; from a .ZXC file, in place of what was set. The file is
;
;   16 bytes    "ZXC1,m,nnn    ", CR, LF: m is the PMODE it is for, 5 to 7,
;               and nnn the number of changes
;   8 each      the changes, as in COPTAB: y; x / 8; kind; colour or register;
;               and its value. A later one takes the place of an earlier one
;               for the same thing at the same place.
;   the rest    not looked at: the Copper editor's notes, as text
;
; ?FC ERROR if it is for another mode, ?FM ERROR if anything is wrong with it.
cpload: ld de, ext_zxc
        call getnmf
        call chrgot
        jp nz, snerr
        call .open
        FAR cpfnew
.lp:    ld a, b
        or c
        jr z, .done
        push bc
        ld hl, CPNEW
        ld b, 8
.byte:  call dgetm
        ld (hl), a
        inc hl
        djnz .byte
        FAR cpfadd
        pop bc
        jp c, fmerr                 ; (an error takes away every change)
        dec bc
        jr .lp
.done:  call dclose
        FARJP cpfend

; Open the file and read its first 16 bytes: BC = the number of changes.
.open:  ld b, FA_READ
        call dopen
        ld hl, .sig
        ld b, .sigend - .sig
.s:     call dgetm
        cp (hl)
        jp nz, fmerr
        inc hl
        djnz .s
        call .digit                 ; the mode
        ld b, a
        ld a, (scmode)
        cp 5
        jr nc, .mode
        ld a, 5                     ; (PMODE 5 in the Dragon's modes)
.mode:  cp b
        jp nz, fcerr
        call dgetm
        cp ','
        jp nz, fmerr
        ld hl, 0
        ld b, 3
.num:   add hl, hl                  ; HL = HL * 10 + the digit
        ld d, h
        ld e, l
        add hl, hl
        add hl, hl
        add hl, de
        call .digit
        add hl, a
        djnz .num
        ld b, 6
.skip:  call dgetm
        djnz .skip
        ld b, h
        ld c, l
        ld de, COPMAX + 1
        or a
        sbc hl, de
        ret c
        jp fmerr
.digit: call dgetm
        sub '0'
        cp 10
        ret c
        jp fmerr
.sig:   db "ZXC1,"
.sigend:

ext_zxc:
        db ".ZXC", 0
