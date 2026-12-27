; The command-string reader DRAW and PLAY share.

; A = the next character of the string, spaces skipped; ?FC ERROR if none.
fetchr: ld a, (pstlen)
        or a
        jp z, fcerr
        dec a
        ld (pstlen), a
        push hl
        ld a, (pstpg)               ; it may be in another page
        or a
        jr z, .in
        nextreg $54, a
.in:    ld hl, (pstptr)
        ld l, (hl)
        ld a, (txpage)
        nextreg $54, a
        ld a, l
        ld hl, (pstptr)
        inc hl
        ld (pstptr), hl
        pop hl
        cp ' '
        jr z, fetchr
        ret

; Step back over the character FETCHR returned.
fetbak: push hl
        ld hl, pstlen
        inc (hl)
        ld hl, (pstptr)
        dec hl
        ld (pstptr), hl
        pop hl
        ret

; B = a command's value, B its current one: +, -, > (double), < (halve),
; =var; or a number.
plyarg: call fetchr
        cp '+'
        jr z, pa_inc
        cp '-'
        jr z, pa_dec
        cp '>'
        jr z, pa_dbl
        cp '<'
        jr z, pa_hlf
; A = the first character of a value: =var; or digits. B = the value.
plyval: cp '='
        jr z, varget
        call isdigc
        jp c, fcerr
        ld b, 0
.nlp:   sub '0'
        ld c, a
        ld a, b
        cp 26
        jp nc, fcerr
        add a, a
        ld b, a
        add a, a
        add a, a
        add a, b
        add a, c
        jp c, fcerr
        ld b, a
        ld a, (pstlen)
        or a
        ret z
        call fetchr
        call isdigc
        jr nc, .nlp
        jp fetbak
pa_inc:   inc b
        ret nz
        jp fcerr
pa_dec:   ld a, b
        or a
        jp z, fcerr
        dec b
        ret
pa_hlf:   ld a, b
        or a
        jp z, fcerr
        srl b
        ret
pa_dbl:   bit 7, b
        jp nz, fcerr
        sla b
        ret
varget: call varsub
        call conint
        ld b, e
        ret

; The variable named in the string up to ';', into the FAC.
varsub: ld hl, (pstptr)
        push hl
        call fetchr
        call isletc
        jp c, fcerr
.lp:    call fetchr
        cp ';'
        jr nz, .lp
        pop hl
        ld de, (txtptr)
        push de
        ld (txtptr), hl
        ld a, (txpage)
        push af
        ld a, (pstpg)
        or a
        call nz, txmap
        call isvar
        pop af
        call txmap
        pop hl
        ld (txtptr), hl
        ret

