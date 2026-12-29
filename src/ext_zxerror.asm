; Next extension: ZXERROR, file errors that don't stop the program, and ZXVER.
;
;   ZXERROR ON                  a file error only abandons the statement it is
;                               in, and the program goes on with the next one
;   ZXERROR OFF                 it stops the program again, or goes to ERROR
;                               GOTO's line (as after RUN)
;   ZXERROR(0)                  the code of the last file error since it was
;                               last asked, as ERR would give it, or 0
;   ZXVER                       the version of D32BASIC: 2.1 (in 2.0 and before
;                               it is a variable called ZX, so 0)
;
; File errors are DragonDOS's, whose codes start at 128, and ?IO ERROR (42),
; which is what other trouble with the SD card gives. Any other error is a
; mistake in the program, and ZXERROR has nothing to do with it. Nor has it
; with a program that is lost half-way through loading.
;
; An IF whose condition has the error counts as false.

st_zxerror:
        cp TK_OFF
        jr z, .off
        cp TK_ON
        jp nz, snerr
        ld a, 1
        jr .set
.off:   xor a
.set:   ld l, a
        ld h, 0
        ld (zxeon), hl              ; and ZXECOD
        jp chrget

fn_zxerror:
        call parchk
        call conint
        ld a, e
        or a
        jp nz, fcerr
        ld hl, zxecod
        ld e, (hl)
        ld (hl), a
        jp sngflt

fn_zxver:
        ld hl, .ver
        jp movfm
.ver:   db $82, $06, $66, $66, $66  ; 2.1, as VAL gives it

; From ERROR: is ERRNUM a file error for ZXERROR to see to? If not, return
; (preserves E).
zxetry: ld a, (zxeon)
        or a
        ret z
        ld a, e
        cp ERR_NE
        jr nc, .file
        cp ERR_IO
        ret nz
.file:  ld a, (curlin + 1)
        inc a
        ret z                       ; no program is running
        ld a, (ldbad)
        or a
        ret nz                      ; it is half loaded
        call dercod
        ld (zxecod), a
        FAR dtclos                  ; the file it was reading or writing
        xor a
        ld (devnum), a
        ld (subflg), a
        ld hl, tempst
        ld (temppt), hl
        ld hl, (cpsp)
        ld a, h
        or l
        jr z, .conv
        ld sp, hl
        ld hl, (zxest)
        ld (txtptr), hl
        call chrget
        ld hl, newstt
        push hl
        cp TK_IF
        jp nz, st_data              ; on to its end
        call chrget                 ; (it counts the IFs it sees)
        xor a
        ld (ifcnt), a
        jp st_if.skip               ; or past THEN
; In the condition of a converted IF, or an operand the interpreter was asked
; for: it is 0.
.conv:  ld sp, (zxesp)
        call zerofc
        ld (valtyp), a
        jp cpexpr.end
