; ===========================================================================
; SOUND, PLAY and AUDIO on the Next's AY chip (channel A).
; The Dragon makes its notes in software through a 6-bit D/A and times them
; from the 50 Hz field interrupt; here the AY makes the tone and the frame
; interrupt does the timing, so PLAY and SOUND last as long as on a Dragon.
; ===========================================================================

AY_REG          EQU $FFFD
AY_DAT          EQU $BFFD

; AY register A = E.
; The frame interrupt uses the second chip (MUPLAY), so not in the middle.
ay_out: push bc
        ld bc, AY_REG
        di
        out (c), a
        ld b, AY_DAT >> 8
        out (c), e
        ei
        pop bc
        ret

; Channel A tone period = HL, volume = D (0-15), tone on.
snd_tone:
        ld a, 0
        ld e, l
        call ay_out
        ld a, 1
        ld e, h
        call ay_out
        ld a, 7
        ld e, $3E                   ; tone A only, no noise
        call ay_out
        ld a, 8
        ld e, d
        jr ay_out

; Set up the sound hardware whatever NextZXOS left: take the AY chips out
; of reset (NextREG $06 PSG mode 3 holds them), turn TurboSound on (NextREG
; $08 bit 1) and select AY 1 with both left and right outputs on. Then all
; three tone channels and the noise are off and the volumes are 0.
snd_init:
        di
        ld bc, $243B
        ld a, $06
        out (c), a
        inc b
        in a, (c)
        ld e, a
        and 3
        cp 3
        ld a, e
        jr nz, .r6
        and $FC
        or 1                        ; AY mode
        out (c), a
.r6:    dec b
        ld a, $08
        out (c), a
        inc b
        in a, (c)
        or $02                      ; TurboSound on
        out (c), a
        ei
        ld bc, AY_REG
        ld a, $FE                   ; AY 2, left and right on
        out (c), a
        call .quiet
        ld a, 8
        call ay_out
        ld bc, AY_REG
        ld a, $FF                   ; AY 1 the same
        out (c), a
        call .quiet
; Silence channel A (also called by READY, so an error or BREAK in the
; middle of a note leaves no tone hanging).
snd_off:
        ld a, 8
        ld e, 0
        jr ay_out
snd_init.quiet:
        ld a, 7
        ld e, $3F                   ; no tones, no noise
        call ay_out
        ld a, 9
        ld e, 0
        call ay_out
        ld a, 10
        jr ay_out

; Wait for B frames.
snd_wait:
        ei
.lp:    call waitfr
        djnz .lp
        ret

; SOUND frequency, duration. Both 1-255. The Dragon's pitch is set by a
; delay loop: one cycle takes 4*(5*(256-f)+27) CPU cycles at 0.894886 MHz.
; The AY period is 1.75 MHz/16 over that frequency, about 0.4889 times
; x = 5*(256-f)+27, which is x/2 - 3x/256. The duration is 4*d frames.
st_sound:
        call gnzbyt
        push de
        call chkcom
        call gnzbyt
        pop bc                      ; C = frequency, E = duration
        push de
        ld a, c
        cpl                         ; 255-f
        inc a                       ; 256-f (f is not 0)
        ld l, a
        ld h, 0
        jr nz, .nz
        inc h                       ; f=0 cannot happen, but keep HL=256
.nz:    ld d, h
        ld e, l
        add hl, hl
        add hl, hl
        add hl, de                  ; 5*(256-f)
        ld de, 27
        add hl, de                  ; x
        ld d, h
        ld e, l
        add hl, hl
        add hl, de                  ; 3x
        ld l, h
        ld h, 0                     ; 3x/256
        ex de, hl
        srl h
        rr l                        ; x/2
        or a
        sbc hl, de
        ld d, 15                    ; full swing, like PLAY V31
        call snd_tone
        pop de
        ld a, e
.dur:   ld b, 4
        call snd_wait
        dec a
        jr nz, .dur
        jp snd_off

gcnzby: call chkcom
; E = a byte expression, 1-255.
gnzbyt: call getbyt
        ld a, e
        or a
        ret nz
        jp fcerr

; AUDIO ON|OFF and MOTOR ON|OFF: there is no cassette, so they only check
; the syntax.
st_audio:
st_motor:
        cp TK_OFF
        jr z, .ok
        cp TK_ON
        jp nz, snerr
.ok:    jp chrget

; ---- PLAY ---------------------------------------------------------------------------
; PLAY string[,string[,string]]
; One string plays on AY channel A, as on a Dragon. A second and third
; string (a Dragon gives ?SN ERROR) play at the same time on channels B and
; C. Every voice counts its notes down on the same frame interrupt, so
; voices whose notes add up to the same length stay in step. Each voice
; keeps its own O, V and L (voice 1's are the Dragon's); T is shared.
st_play:
        ld ix, plydsc
        ld b, 0
.arg:   push bc
        push ix
        call frmevl
        call chkstr
        pop ix
        pop bc
        ld hl, (facmo)
        ld (ix+0), l
        ld (ix+1), h
        inc ix
        inc ix
        inc b
        call chrgot
        cp ','
        jr nz, .args
        ld a, b
        cp 3
        jp z, snerr
        push bc
        call chrget
        pop bc
        jr .arg
.args:  ld a, b
        ld (plynv), a
; Every string is evaluated before any is freed, so their text stays put:
; free them newest first, and nothing makes new strings while PLAY runs.
.free:  ld d, b                     ; voice B's record and descriptor
        ld e, VRSIZ
        mul d, e
        ld ix, plyvr - VRSIZ
        add ix, de
        ld hl, plydsc - 2
        ld e, b
        ld d, 0
        add hl, de
        add hl, de
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        push bc
        push ix
        call fretmp                 ; B = length
        pop ix
        ld hl, (strad)              ; where it is
        ld a, (strpg)
        ld (ix+VR_PG), a
        ld (ix+VR_LEN), b
        ld (ix+VR_PTR), l
        ld (ix+VR_PTR+1), h
        ld (ix+VR_ST), 1
        ld (ix+VR_XSP), 0
        pop bc
        djnz .free
        ld a, (plynv)               ; the unused voices are finished
        ld b, a
        ld a, 3
        sub b
        jr z, .on
        ld b, a
        ld ix, plyvr + 2 * VRSIZ
        ld de, -VRSIZ
.unu:   ld (ix+VR_ST), 0
        add ix, de
        djnz .unu
.on:    ld hl, volume               ; voice 1's settings are the Dragon's
        ld de, plyvr + VR_VOL
        ld bc, 4
        ldir
        ld a, (plynv)               ; tones on for the voices used
        ld hl, plymix - 1
        ld e, a
        ld d, 0
        add hl, de
        ld e, (hl)
        ld a, 7
        call ay_out
        ld e, 0                     ; B and C silent until they play
        ld a, 9
        call ay_out
        ld a, 10
        call ay_out
        ld a, 1
        ld (plyact), a
; Read each voice on to its next note, wait a frame, count the notes down.
.loop:  ld ix, plyvr
        ld c, 0                     ; voice number
        ld b, 0                     ; voices sounding
.rd:    ld a, (plynv)
        cp c
        jr z, .rdend
        ld a, (ix+VR_ST)
        dec a
        jr nz, .rd2
        push bc
        ld a, c
        ld (plyvn), a
        call plynxt
        pop bc
        ld ix, (plyvp)
.rd2:   ld a, (ix+VR_ST)
        cp 2
        jr nz, .rd3
        inc b
.rd3:   ld de, VRSIZ
        add ix, de
        inc c
        jr .rd
.rdend: ld a, b
        or a
        jr z, plydon
        ld b, 1
        call snd_wait
        ld ix, plyvr
        ld a, (plynv)
        ld b, a
.cnt:   ld a, (ix+VR_ST)
        cp 2
        jr nz, .cnt2
        ld l, (ix+VR_CNT)
        ld h, (ix+VR_CNT+1)
        ld e, (ix+VR_DEC)
        ld d, (ix+VR_DEC+1)
        or a
        sbc hl, de
        jr c, .over
        jr z, .over
        ld (ix+VR_CNT), l
        ld (ix+VR_CNT+1), h
        jr .cnt2
.over:  ld (ix+VR_ST), 1
.cnt2:  ld de, VRSIZ
        add ix, de
        djnz .cnt
        jr .loop

; The end of PLAY: voice 1's settings back to the Dragon's, all silent.
plydon: ld hl, plyvr + VR_VOL
        ld de, volume
        ld bc, 4
        ldir
plyquiet:
        xor a
        ld (plyact), a
        ld e, a
        ld a, 9
        call ay_out
        ld a, 10
        call ay_out
        jp snd_off

; READY: silence every channel. If an error stopped PLAY while it read
; voice 2 or 3, the settings in use are that voice's, so put voice 1's back.
snd_stop:
        ld a, (plyact)
        or a
        jp z, plyquiet
        ld a, (plyvn)
        or a
        jr nz, plydon
        jr plyquiet

; Mixer settings: tone on for A; A and B; A, B and C.
plymix: db $3E, $3C, $38

; Read voice PLYVN (record IX) on until a note or rest starts, or its
; string ends.
plynxt: ld (plyvp), ix
        push ix
        pop hl
        ld de, pstlen
        ld bc, VR_SWP
        ldir
        call plyscn
        ld de, (plyvp)
        ld hl, pstlen
        ld bc, VR_SWP
        ldir
        ret

plyscn: ld a, (pstlen)
        or a
        jr z, plyend
        call fetchr
        cp ';'
        jr z, plyscn
        cp "'"
        jr z, plyscn
        cp 'X'
        jr z, pxcutr
        call plydoh
        ld ix, (plyvp)
        ld a, (ix+VR_ST)
        cp 2
        ret z
        jr plyscn

; The string has run out: back out of an X, or the voice is finished.
plyend: ld ix, (plyvp)
        ld a, (ix+VR_XSP)
        or a
        jr z, .fin
        dec a
        ld (ix+VR_XSP), a
        call plyxat
        ld a, (hl)
        ld (pstlen), a
        inc hl
        ld e, (hl)
        inc hl
        ld d, (hl)
        inc hl
        ld (pstptr), de
        ld a, (hl)
        ld (pstpg), a
        jr plyscn
.fin:   ld (ix+VR_ST), 0
        ld a, (muact)
        or a
        ret nz                      ; (ZXPLAY)
        ld a, (plyvn)
        add a, 8
        ld e, 0
        jp ay_out

; HL = the X stack entry A of the voice at IX.
plyxat: add a, a
        add a, a
        add a, VR_XST
        ld e, a
        ld d, 0
        push ix
        pop hl
        add hl, de
        ret

; X var; : play the string in var, then carry on with this one.
pxcutr: call varsub
        call frestr                 ; B = length
        ld ix, (plyvp)
        ld a, (ix+VR_XSP)
        cp XMAX
        jp nc, omerr
        inc (ix+VR_XSP)
        call plyxat
        ld a, (pstlen)
        ld (hl), a
        inc hl
        ld de, (pstptr)
        ld (hl), e
        inc hl
        ld (hl), d
        inc hl
        ld a, (pstpg)
        ld (hl), a
        ld hl, (strad)
        ld (pstptr), hl
        ld a, (strpg)
        ld (pstpg), a
        ld a, b
        ld (pstlen), a
        jp plyscn

; One PLAY command, its letter in A.
plydoh: call mucmd                  ; ZXPLAY has some of its own
        ret z
        cp 'O'
        jr nz, .v
        ld a, (octave)
        inc a
        ld b, a
        call plyarg
        dec b
        ld a, b
        cp 5
        jp nc, fcerr
        ld (octave), a
        ret
.v:     cp 'V'
        jr nz, .l
        ld a, (volume)
        ld b, a
        call plyarg
        ld a, b
        cp 32
        jp nc, fcerr
        ld (volume), a
        ret
.l:     cp 'L'
        jr nz, .t
        ld a, (lnote)
        ld b, a
        call plyarg
        ld a, b
        or a
        jp z, fcerr
        ld (lnote), a
.dots:  xor a
        ld (dotflg), a
.dot:   ld a, (pstlen)              ; count the dots after it
        or a
        ret z
        call fetchr
        cp '.'
        jp nz, fetbak
        ld hl, dotflg
        inc (hl)
        jr .dot
.t:     cp 'T'
        jr nz, .p
        ld a, (tempo)
        ld b, a
        call plyarg
        ld a, b
        or a
        jp z, fcerr
        ld (tempo), a
        ret
.p:     cp 'P'
        jr nz, .n
        call fetchr
        call plyval
        ld a, b
        or a
        jp z, fcerr
        ld a, (dotflg)              ; a rest: silent, undotted, length B
        push af
        push bc
        xor a
        ld (dotflg), a
        ld a, (muact)               ; (or with dots of its own in ZXPLAY)
        or a
        call nz, .dots
        pop bc
        ld d, 0
        call plyhold
        pop af
        ld (dotflg), a
        ret
.n:     cp 'N'
        jr nz, .imp
        call fetchr
.imp:   cp 'A'
        jr c, .num
        cp 'G'+1
        jr nc, .num
        sub 'A'
        ld e, a
        ld d, 0
        ld hl, notetb
        add hl, de
        ld b, (hl)
        ld a, (pstlen)
        or a
        jr z, plyb
        call fetchr
        cp '#'
        jr z, .shp
        cp '+'
        jr nz, .flt
.shp:   inc b
        jr plyb
.flt:   cp '-'
        jr nz, .nsf
        dec b
        jr plyb
.nsf:   call fetbak
        jr plyb
.num:   call plyval
; Play note B (1-12) in the current octave for the current length.
plyb:   dec b
        ld a, b
        cp 12
        jp nc, fcerr
        ld a, (octave)
        add a, 4
        ld c, a                     ; shift: octave 1 is /16
        ld l, b
        ld h, 0
        add hl, hl
        ld de, octtab
        add hl, de
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
.sh:    srl h
        rr l
        dec c
        jr nz, .sh
        jr nc, .rnd
        inc hl                      ; round
.rnd:   ld a, (volume)
        ld e, a
        ld d, 0
        push hl
        ld hl, voltab
        add hl, de
        ld d, (hl)
        pop hl
        ld a, (lnote)
        ld b, a
; Start sounding period HL at volume D for note length B on voice PLYVN.
; The Dragon counts 255 (or 255*(dots+2)/2) down by length*tempo each
; field, and the note ends when the count runs out; PLAY's main loop does
; the counting.
plyhold:
        push bc
        ld a, (muact)
        or a
        jr nz, .zx
        call snd_vtone
        jr .on
.zx:    ld (munote), hl             ; (ZXPLAY)
        ld a, d
        ld (munote + 2), a
.on:    pop bc
        ld a, (tempo)
        ld e, a
        ld d, b
        mul d, e
        push de                     ; the amount to take off each frame
        ld hl, 255
        ld a, (dotflg)
        or a
        jr z, .cnt
        add a, 2
        ld e, a
        ld d, 255
        mul d, e
        srl d
        rr e
        ex de, hl
.cnt:   pop de
        ld ix, (plyvp)
        ld (ix+VR_CNT), l
        ld (ix+VR_CNT+1), h
        ld (ix+VR_DEC), e
        ld (ix+VR_DEC+1), d
        ld (ix+VR_ST), 2
        ld a, (muact)
        or a
        ret z
        jp muemit

; Tone period HL, volume D on the channel of voice PLYVN.
snd_vtone:
        ld a, (plyvn)
        add a, a
        ld c, a
        ld e, l
        call ay_out
        ld a, c
        inc a
        ld e, h
        call ay_out
        ld a, (plyvn)
        add a, 8
        ld e, d
        jp ay_out

; PLAY's V 0-31 sets a linear amplitude on the Dragon; the AY's levels are
; about 3 dB apart, so map by loudness.
voltab: db 0, 5, 7, 8, 9, 10, 10, 11, 11, 11, 12, 12, 12, 12, 13, 13
        db 13, 13, 13, 14, 14, 14, 14, 14, 14, 14, 14, 15, 15, 15, 15, 15

; The notes A-G as 1-12 (C=1).
notetb: db 10, 12, 1, 3, 5, 6, 8

; 1.75 MHz over the frequency of each note of octave 1, C (65.41 Hz) to B.
; The tone period for octave n is this over 2^(n+3).
octtab: dw 26755, 25254, 23836, 22498, 21235, 20043
        dw 18918, 17856, 16854, 15908, 15015, 14172

; ---- DragonDOS's BEEP and WAIT ----------------------------------------
; BEEP [n]: n short beeps (1-255).
st_beep:
        ld e, 1
        jr z, .go
        call gnzbyt
.go:    ld a, e
.lp:    push af
        ld hl, 112                      ; AY period for about 1 kHz
        ld d, 15
        call snd_tone
        ld b, 3
        call snd_wait
        call snd_off
        pop af
        dec a
        ret z
        push af
        ld b, 15
        call snd_wait
        call iscntc
        pop af
        jr .lp

; WAIT n: pause for n milliseconds (0-65535), to the nearest frame.
st_wait:
        ret z                           ; WAIT alone does nothing
        call evladr
        ex de, hl
.lp:    ld de, 10
        or a
        sbc hl, de
        ret c
        push hl
        ld b, 1
        call snd_wait
        call iscntc
        pop hl
        ld de, 10
        or a
        sbc hl, de
        ret c
        jr .lp
