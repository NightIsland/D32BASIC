; Next extension: ZXPLAY, music and effects while the program runs, on the
; Next's second AY chip.
;
;   ZXPLAY [a$][,[b$][,c$]]    start playing these strings on voices 1 to 3
;   ZXPLAY OFF                 stop
;   ZXBUSY(n)                  -1 while voice n (1-3), or the sampled sound
;                              (n = 0), is playing, else 0
;
; The strings are PLAY's (rt_sound.asm reads them), and two more commands:
;
;   Sn    n = 1-31: notes are noise, 1 the highest; 0: tones again
;   R     play this voice's string again from the start, for ever
;
; Rests can be dotted here: P4. is as long as a note in L4.
;
; They are read at once, in the order PLAY would, into a list of notes for each
; voice. MUPLAY, called by the frame interrupt, plays the lists. A voice whose
; string is left out carries on with what it was playing.

MUNOTES         EQU 250             ; notes a voice can have
MUEVSZ          EQU 5               ; a note: frames (2 bytes, 0 at the end);
                                    ; period, with the volume in the top 4
                                    ; bits (2); noise, 0 for a tone (1)
MUBFSZ          EQU MUNOTES * MUEVSZ + 2
MUISR           EQU $4000           ; MUPLAY is run in slot 1, this much lower

MV_ON           EQU 0               ; a voice as MUPLAY has it: playing?
MV_CNT          EQU 1               ; frames to its next note
MV_PTR          EQU 3               ; that note (in slot 1)
MV_BEG          EQU 5               ; where R goes back to, or 0
MVSIZ           EQU 7

st_zxplay:
        jp z, snerr
        cp TK_OFF
        jr nz, .play
        call musoff
        jp chrget
.play:  ld hl, 0
        ld (plydsc), hl
        ld (plydsc + 2), hl
        ld (plydsc + 4), hl
        ld b, 0                     ; evaluate the strings
.arg:   call chrgot
        jp z, snerr
        cp ','
        jr z, .next
        push bc
        call frmevl
        call chkstr
        pop bc
        ld hl, plydsc
        ld a, b
        add a, a
        add hl, a
        ld de, (facmo)
        ld (hl), e
        inc hl
        ld (hl), d
        call chrgot
        jr z, .args
        cp ','
        jp nz, snerr
.next:  inc b
        ld a, b
        cp 3
        jp z, snerr
        call chrget
        jr .arg
; Free them, newest first (as PLAY does), and get the voices ready. What a
; voice is playing stops moving on, so its list can be used again.
.args:  ld hl, 0
        ld (mudbt), hl
        ld (mudbt + 2), hl
        ld (mudbt + 4), hl
        ld b, 3
.free:  ld ix, muvr - VRSIZ
        ld d, b
        ld e, VRSIZ
        mul d, e
        add ix, de
        ld (ix+VR_ST), 0
        ld (ix+VR_XSP), 0
        ld hl, plydsc - 2
        ld a, b
        add a, a
        add hl, a
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        or h
        jr z, .none
        push bc
        push ix
        call fretmp                 ; B = length
        pop ix
        ld hl, (strad)
        ld a, (strpg)
        ld (ix+VR_PG), a
        ld (ix+VR_LEN), b
        ld (ix+VR_PTR), l
        ld (ix+VR_PTR+1), h
        ld (ix+VR_ST), 1
        pop bc
        ld a, b
        dec a
        call muvox
        ld (hl), 0
        ld hl, munum
        add hl, a
        ld (hl), 0
        ld hl, muloop
        add hl, a
        ld (hl), 0
.none:  djnz .free
        ld hl, volume               ; PLAY's settings are left alone
        ld de, musav
        ld bc, 5
        ldir
        ld a, (mutmp)
        ld (tempo), a
        ld a, 1
        ld (muact), a
; Read each voice on to its next note, and move on to the first to end.
.loop:  ld ix, muvr
        ld c, 0
.rd:    ld a, (ix+VR_ST)
        dec a
        jr nz, .rd2
        push bc
        ld a, c
        ld (plyvn), a
        call plynxt
        pop bc
        ld ix, (plyvp)
.rd2:   ld de, VRSIZ
        add ix, de
        inc c
        ld a, c
        cp 3
        jr nz, .rd
        ld ix, muvr                 ; HL = the least left of any note
        ld hl, $FFFF
        ld b, 3
.min:   ld a, (ix+VR_ST)
        cp 2
        jr nz, .min2
        ld e, (ix+VR_CNT)
        ld d, (ix+VR_CNT+1)
        or a
        sbc hl, de
        add hl, de
        jr c, .min2
        ex de, hl
.min2:  ld de, VRSIZ
        add ix, de
        djnz .min
        ld a, h
        and l
        inc a
        jr z, .start                ; no notes: that's all
        ex de, hl
        ld ix, muvr
        ld b, 3
.sub:   ld a, (ix+VR_ST)
        cp 2
        jr nz, .sub2
        ld l, (ix+VR_CNT)
        ld h, (ix+VR_CNT+1)
        or a
        sbc hl, de
        ld (ix+VR_CNT), l
        ld (ix+VR_CNT+1), h
        jr nz, .sub2
        ld (ix+VR_ST), 1
.sub2:  push de
        ld de, VRSIZ
        add ix, de
        pop de
        djnz .sub
        jr .loop
; Start them all in the same frame.
.start: ld a, (tempo)
        ld (mutmp), a
        call mubak
        di
        ld a, (muson)
        or a
        call z, muclk
        ld b, 0
.st:    ld hl, plydsc
        ld a, b
        add a, a
        add hl, a
        ld a, (hl)
        inc hl
        or (hl)
        jr z, .st2                  ; left out
        ld a, b
        call mulist
        push hl                     ; the start of its list
        ld hl, munum
        ld a, b
        add hl, a
        ld a, (hl)
        pop hl
        or a
        jr z, .none2
        push hl
        ld d, a
        ld e, MUEVSZ
        mul d, e
        add hl, de
        xor a
        ld (hl), a                  ; its end
        inc hl
        ld (hl), a
        pop de
        ld a, d
        sub MUISR >> 8
        ld d, a                     ; DE = the start, in slot 1
        ld a, b
        call muvox
        ld (hl), 1
        inc hl
        ld (hl), 1
        inc hl
        ld (hl), 0
        inc hl
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        push hl
        ld hl, muloop
        ld a, b
        add hl, a
        ld a, (hl)
        pop hl
        or a
        jr nz, .rep
        ld d, a
        ld e, a
.rep:   ld (hl), e
        inc hl
        ld (hl), d
        jr .st2
.none2: ld a, b
        call muvoff                 ; an empty string: silent
.st2:   inc b
        ld a, b
        cp 3
        jr nz, .st
        ld a, 1                     ; (MUPLAY clears it if none are)
        ld (muson), a
        ei
        ret

; HL = voice A's place in MUV. Preserves the rest.
muvox:  push de
        ld d, a
        ld e, MVSIZ
        mul d, e
        ld hl, muv
        add hl, de
        pop de
        ret

; HL = the start of voice A's list. Uses DE.
mulist: ld hl, mubuf
        ld de, MUBFSZ
        or a
        ret z
.lp:    add hl, de
        dec a
        jr nz, .lp
        ret

; Silence voice A, with interrupts off.
muvoff: push bc
        ld bc, AY_REG
        ld e, $FE                   ; the second chip
        out (c), e
        add a, 8
        out (c), a
        ld b, AY_DAT >> 8
        xor a
        out (c), a
        ld b, AY_REG >> 8
        dec a
        out (c), a                  ; and back to the first
        pop bc
        ret

; Stop every voice. Also for RUN, NEW, errors and BREAK (NXOFF), so if ZXPLAY was
; reading a string, put PLAY's settings back.
musoff: di
        xor a
        ld (muson), a
        ld (muv), a
        ld (muv + MVSIZ), a
        ld (muv + 2 * MVSIZ), a
        call muvoff
        ld a, 1
        call muvoff
        ld a, 2
        call muvoff
        ei
        ld a, (muact)
        or a
        ret z
mubak:  ld hl, musav
        ld de, volume
        ld bc, 5
        ldir
        xor a
        ld (muact), a
        ret

; RUN: every voice O3, V15, L4, S0, and T2.
mudflt: ld hl, .set
        ld de, muvr + VR_VOL
        call .four
        ld de, muvr + VRSIZ + VR_VOL
        call .four
        ld de, muvr + 2 * VRSIZ + VR_VOL
        call .four
        ld a, 2
        ld (mutmp), a
        ld hl, 0
        ld (munoi), hl
        ld (munoi + 1), hl
        ret
.four:  push hl
        ld bc, 4
        ldir
        pop hl
        ret
.set:   db 15, 2, 4, 0

; From PLYDOH: is command A one of ZXPLAY's own? If so, do it and return Z.
; Preserves A if not. Uses BC.
mucmd:  ld c, a
        ld a, (muact)
        or a
        jr z, .no
        ld a, c
        cp 'S'
        jr z, .s
        cp 'R'
        jr z, .r
.no:    ld a, 1
        or a
        ld a, c
        ret
.s:     call fetchr
        call plyval
        ld a, b
        cp 32
        jp nc, fcerr
        ld hl, munoi
        call .vox
        ld (hl), b
        xor a
        ret
.r:     ld hl, munum                ; at least one note, or it would never end
        call .vox
        ld a, (hl)
        or a
        jp z, fcerr
        ld hl, muloop
        call .vox
        ld (hl), 1
        xor a
        ld (pstlen), a              ; nothing after it counts
        ld ix, (plyvp)
        ld (ix+VR_XSP), a
        ret
.vox:   ld a, (plyvn)
        add hl, a
        ret

; From PLYHOLD: a note, MUNOTE, on voice PLYVN (record IX). It lasts VR_CNT /
; VR_DEC frames, and PLAY makes a whole number of that, going up. Here the
; part of a frame that adds is taken off the voice's next note, so that voices
; with notes of different lengths stay together.
muemit: ld c, (ix+VR_CNT)
        ld b, (ix+VR_CNT+1)
        ld e, (ix+VR_DEC)
        ld d, (ix+VR_DEC+1)
        push ix
        ld ix, 0
        ld hl, 0
        ld a, 32
.div:   add ix, ix                  ; BC, IX = frames, and 65536ths
        rl c
        rl b
        adc hl, hl
        jr c, .sub
        sbc hl, de
        jr nc, .one
        add hl, de
        jr .bit
.sub:   or a
        sbc hl, de
.one:   inc ixl
.bit:   dec a
        jr nz, .div
        ld hl, mudbt
        ld a, (plyvn)
        add a, a
        add hl, a
        push hl
        ld e, (hl)
        inc hl
        ld d, (hl)                  ; DE = what the note before had too much
        push ix
        pop hl
        or a
        sbc hl, de
        jr nc, .nb
        dec bc
.nb:    ex de, hl                   ; BC, DE = what is left
        ld a, b
        and c
        inc a
        jr z, .short
        ld a, b
        or c
        or d
        or e
        jr z, .short
        ld hl, 0
        sbc hl, de                  ; (carry was clear)
        jr z, .even
        inc bc
        jr .even
.short: ld bc, 1                    ; nothing: every note has a frame, though
        ld hl, $FFFF
.even:  ex de, hl
        pop hl
        ld (hl), e
        inc hl
        ld (hl), d
        pop ix
        ld (ix+VR_CNT), c
        ld (ix+VR_CNT+1), b
        push bc
        ld a, (plyvn)
        call mulist
        ex de, hl
        ld hl, munum
        ld a, (plyvn)
        add hl, a
        ld a, (hl)
        cp MUNOTES
        jp nc, omerr
        inc (hl)
        ex de, hl
        ld d, a
        ld e, MUEVSZ
        mul d, e
        add hl, de
        pop bc
        ld (hl), c
        inc hl
        ld (hl), b
        inc hl
        ld de, (munote)             ; (any period at all in a rest)
        ld (hl), e
        inc hl
        ld a, d
        and $0F
        ld d, a
        ld a, (munote + 2)
        swapnib
        or d
        ld (hl), a
        inc hl
        ex de, hl
        ld hl, munoi
        ld a, (plyvn)
        add hl, a
        ld a, (hl)
        ld (de), a
        ret

; ZXBUSY(n)
fn_zxbusy:
        call parchk
        call conint
        ld a, e
        cp 4
        jp nc, fcerr
        ld hl, smpon
        dec a
        jp m, .got
        call muvox
.got:   ld a, (hl)
        ld de, 0
        or a
        jr z, .no
        dec de
.no:    jp givabf

; The frame interrupt comes here, through slot 1. Uses AF, BC, DE, HL.
        DISP $ - MUISR
muplay: push ix
        ld bc, AY_REG
        ld a, $FE                   ; the second chip
        out (c), a
        ld ix, muv - MUISR
        ld d, 0                     ; the voice
        ld a, d
        ld (.any), a
.v:     ld a, (ix+MV_ON)
        or a
        jr z, .next
        ld l, (ix+MV_CNT)
        ld h, (ix+MV_CNT+1)
        dec hl
        ld a, h
        or l
        call z, .note
        ld (ix+MV_CNT), l
        ld (ix+MV_CNT+1), h
        ld a, (.any)
        or (ix+MV_ON)
        ld (.any), a
.next:  push de
        ld de, MVSIZ
        add ix, de
        pop de
        inc d
        ld a, d
        cp 3
        jr nz, .v
        ld bc, AY_REG
        ld a, $FF                   ; back to the first
        out (c), a
        ld a, (.any)
        ld (muson), a
        pop ix
        ret
.any:   db 0

; Start voice D's next note: HL = its frames.
.note:  ld l, (ix+MV_PTR)
        ld h, (ix+MV_PTR+1)
        ld a, (hl)
        inc hl
        or (hl)
        jr nz, .play
        ld l, (ix+MV_BEG)           ; the end of the list
        ld h, (ix+MV_BEG+1)
        ld (ix+MV_PTR), l
        ld (ix+MV_PTR+1), h
        ld a, h
        or a
        jr nz, .note
        ld (ix+MV_ON), a            ; (A = 0)
        ld e, a
        ld a, d
        add a, 8
        jr .out
.play:  ld b, (hl)
        dec hl
        ld c, (hl)
        push bc                     ; frames
        inc hl
        inc hl
        ld c, (hl)                  ; period and volume
        inc hl
        ld b, (hl)
        inc hl
        ld a, (hl)                  ; noise
        inc hl
        ld (ix+MV_PTR), l
        ld (ix+MV_PTR+1), h
        ld hl, mumsk - MUISR        ; H = this voice's tone bit in the mixer,
        ld e, a                     ; L its noise bit
        ld a, d
        add a, a
        add hl, a
        ld a, (hl)
        inc hl
        ld l, (hl)
        ld h, a
        ld a, e
        or a
        jr nz, .noise
        ld a, h                     ; a tone: the other way round
        ld h, l
        ld l, a
        jr .mix
.noise: ld a, 6                     ; E = how high
        push bc
        call .out
        pop bc
.mix:   ld a, (mumix - MUISR)       ; a 1 is off: H off, L on
        or h
        or l
        xor l
        ld (mumix - MUISR), a
        ld h, b
        ld l, c                     ; HL = period and volume
        ld e, a
        ld a, 7
        call .out
        ld a, d
        add a, a
        ld e, l
        call .out
        ld a, d
        add a, a
        inc a
        ld l, a
        ld a, h
        and $0F
        ld e, a
        ld a, l
        call .out
        ld a, h
        swapnib
        and $0F
        ld e, a
        ld a, d
        add a, 8
        call .out
        pop hl
        ret
.out:   ld bc, AY_REG
        out (c), a
        ld b, AY_DAT >> 8
        out (c), e
        ret
        ENT

munote: ds 3                        ; PLYHOLD's note: period, volume
muact:  db 0                        ; nonzero: ZXPLAY is reading its strings
musav:  ds 5                        ; PLAY's settings meanwhile
mutmp:  db 2                        ; T
munoi:  ds 3 + 1                    ; S
munum:  ds 3                        ; notes in each list
muloop: ds 3                        ; nonzero: R at its end
mudbt:  ds 6                        ; the part of a frame each voice is ahead
mumsk:  db 1, 8, 2, 16, 4, 32       ; its tone and noise bits for each voice
mumix:  db $3F                      ; the second chip's register 7
muv:    ds 3 * MVSIZ
muvr:   ds 3 * VRSIZ                ; the voices' records, as PLYVR
mubuf:  ds 3 * MUBFSZ
