; Next extension: ZXLOAD and ZXSAVE, pictures in and out of the PMODE 5
; screens.
;
;   ZXLOAD "name"[,screen]      ZXSAVE "name"[,screen]
;
; The file is a Next .SL2 picture (the extension added when the name has
; none): 49,152 bytes, one byte a point, rows top to bottom, colours as in
; PMODE 5. The screen is 1 or 2, by default the one being drawn on. It
; need not be on show, so a program can load a picture out of sight and
; then show it with SCREEN 1. LOAD and SAVE are untouched.
;
; The file goes through DOSBUF 512 bytes at a time: esxDOS pages the ROM
; over slots 0 and 1, so a screen page is only in slot 1 between calls.

P5SIZE          EQU 49152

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
        ld hl, (rfstat + 9)         ; the length's top 16 bits
        ld a, h
        or l
        jp nz, fmerr
        ld hl, (rfstat + 7)
        ld de, P5SIZE
        or a
        sbc hl, de
        jp nz, fmerr
        pop bc
        ld b, 96                    ; 512 bytes at a time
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
        ld b, 96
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
