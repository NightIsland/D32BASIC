; Tokenising (CRUNCH). This is in PG_COMP: call it with FAR. A text file being
; loaded goes through here line by line, so the reserved words are found by
; their first characters, with the tables in crunch_gen.inc.

; CRUNCH the text at TXTPTR into BUF-1 (a quote expands to two bytes, so
; the result starts one byte early). Returns BC = length + 4 (with the link
; and line number) and TXTPTR = BUF-2, ready to execute it.
crunch:
        ld hl, (txtptr)
        ld de, BUF - 1
.nxtscr:
        xor a
        ld (invnam), a
        ld (indata), a
.loop:  ld a, (hl)
        inc hl
        or a
        jr z, .stuff
        ld c, a
        ld a, (invnam)              ; inside a variable name?
        or a
        ld a, c
        jr z, .notvar
        call isletc
        jr nc, .stuff
        cp '0'
        jr c, .endvar
        cp '9' + 1
        jr c, .stuff
.endvar:
        xor a
        ld (invnam), a
        ld a, c
.notvar:
        cp ' '
        jr z, .stuff
        ld (trmchr), a
        cp '"'
        jr z, .qstrng
        ld c, a
        ld a, (indata)
        or a
        ld a, c
        jr z, .nindat
.stuff: ld (de), a
        inc de
        or a
        jr z, .done
        cp ':'
        jr z, .nxtscr
        jr .loop
.done:  xor a                       ; two more zeros: a zero link
        ld (de), a
        inc de
        ld (de), a
        inc de
        ex de, hl
        ld de, BUF - 3
        or a
        sbc hl, de
        ld b, h
        ld c, l
        ld hl, BUF - 2
        ld (txtptr), hl
        ret
.nindat:
        cp '?'
        jr nz, .nq
        ld a, TK_PRINT
        jr .stuff
.nq:    cp "'"
        jr nz, .nsq
        ld a, ':'
        ld (de), a
        inc de
        ld a, TK_SNGQ
        ld (de), a
        inc de
.skprem:
        xor a                       ; copy to the end of the line
        ld (trmchr), a
.strlop:
        ld a, (hl)
        inc hl
        or a
        jr z, .stuff
        ld c, a
        ld a, (trmchr)
        cp c
        ld a, c
        jr z, .stuff
.qstrng:
        ld (de), a
        inc de
        jr .strlop
.nsq:   cp '0'                      ; digits, colon and semicolon stay
        jr c, .mustcr
        cp ';' + 1
        jr c, .stuff
.mustcr:
        dec hl
        push de
        push hl
        ld b, h                     ; BC = the start of the word
        ld c, l
        sub KW_FIRST
        cp KW_LAST - KW_FIRST + 1
        jr nc, .notfnd
        ld hl, kwidx                ; the words that start with this
        add hl, a
        add hl, a
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
.nxtres:
        ld a, (hl)                  ; the token; $FF: no more words
        inc a
        jr z, .notfnd
        inc hl
        ld e, (hl)                  ; DE = the word
        inc hl
        ld d, (hl)
        inc hl
        push hl
        ld h, b
        ld l, c
.reslop:
        ld a, (de)
        inc de
        sub (hl)
        inc hl
        jr z, .reslop
        cp $80                      ; its last character has bit 7 set
        jr z, .found
        pop hl
        jr .nxtres
.notfnd:
        pop hl
        pop de
        ld a, (hl)
        inc hl
        ld (de), a
        inc de
        call isletc                 ; a letter starts a variable name
        jp c, .loop
        ld a, $FF
        ld (invnam), a
        jp .loop
.found: pop de                      ; HL = the text after the word
        dec de
        dec de
        dec de
        ld a, (de)
        ld c, a
        cp TK_CD
        jr nz, .found2
        call cdword                 ; CD is only sometimes a keyword
        jr nz, .notfnd
        ld c, TK_CD
.found2:
        pop af                      ; drop the start pointer
        pop de
        bit 7, c                    ; a function's has bit 7 clear here
        jr nz, .normal
        ld a, $FF
        ld (de), a
        inc de
        ld a, c
        or $80
        ld (de), a
        inc de
        jp .loop
.normal:
        ld a, c
        cp TK_ELSE                  ; ELSE is stored as ':' ELSE
        jr nz, .notelse
        ld a, ':'
        ld (de), a
        inc de
        ld a, c
        ld (de), a
        inc de
        jp .loop
.notelse:
        ld (de), a
        inc de
        cp TK_DATA
        jr nz, .nodata
        ld (indata), a
.nodata:
        cp TK_REM
        jp z, .skprem
        jp .loop

; CD is a keyword only where it cannot be a variable: at the start of a
; statement, followed by a quote, the end of the statement, or a space and
; then anything but '=' or '('. HL = the text after "CD"; the stack holds
; (under the return address) the start of the word and the BUF pointer.
; Z if CD is the keyword here. Keeps BC and HL.
cdword: push hl
        ld a, (hl)
        cp '"'
        jr z, .start
        or a
        jr z, .start
        cp ':'
        jr z, .start
        cp ' '
        jr nz, .no
.sp:    inc hl
        ld a, (hl)
        cp ' '
        jr z, .sp
        cp '='
        jr z, .no
        cp '('
        jr z, .no
.start: ld hl, 6                        ; the BUF pointer
        add hl, sp
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
.back:  dec hl                          ; what came before, skipping spaces
        push hl
        ld de, BUF - 1
        or a
        sbc hl, de
        pop hl
        jr c, .yes                      ; the start of the line
        ld a, (hl)
        cp ' '
        jr z, .back
        cp ':'
        jr z, .yes
        cp TK_THEN
        jr z, .yes
        cp TK_ELSE
        jr z, .yes
.no:    pop hl
        or 1
        ret
.yes:   pop hl
        xor a
        ret

        INCLUDE "crunch_gen.inc"
