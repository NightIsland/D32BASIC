; Next extension: ZXSAMPLE, recorded sound through the Next's DACs while the
; program runs.
;
;   ZXSAMPLE n,"name"          sound n (0-31) from a .WAV file
;   ZXSAMPLE n[,[r][,t]]       play it, at r samples a second (0 or left out:
;                              as recorded), t times (0: for ever)
;   ZXSAMPLE OFF               stop
;
; The file can have 8 or 16 bits a sample, one channel or two (the left one is
; used), up to 65,535 samples a second. Over 24,000 only every second or
; third sample is kept. Sounds are kept, a byte a sample, in pages from the
; pool the program uses, until NEW. rt_sndint.asm plays them and says how a page
; is laid out.

SMPS            EQU 32              ; sounds
SM_MAX          EQU 24000           ; samples a second, most and least
SM_MIN          EQU 500
CTCHZ           EQU 28000000 / 16   ; the CTC's clock

st_zxsample:
        jp z, snerr
        cp TK_OFF
        jr nz, .num
        call smpoff
        jp chrget
.num:   call getbyt
        ld a, e
        cp SMPS
        jp nc, fcerr
        ld (smn), a
        ld a, 1
        ld (smtms), a
        ld hl, 0
        ld (smhz), hl
        call chrgot
        jr z, .play
        call chkcom
        cp ','
        jr z, .times
        call frmevl
        ld a, (valtyp)
        or a
        jp nz, smload
        call getadr
        ld (smhz), de
        call chrgot
        jr z, .play
.times: call chkcom
        call getbyt
        jp nz, snerr
        ld a, e
        ld (smtms), a

.play:  call smpoff
        call smbad
        ld a, (smn)
        ld hl, smptab
        add hl, a
        ld a, (hl)
        or a
        jp z, fcerr                 ; no such sound
        ld (smfst), a
        call smpage
        ld de, (SM_RATE)
        nextreg $51, CORE_PAGE + 1
        ld hl, (smhz)
        ld a, h
        or l
        jr z, .rate
        ld de, SM_MIN
        sbc hl, de
        jp c, fcerr
        ld de, SM_MAX - SM_MIN + 1
        sbc hl, de
        jp nc, fcerr
        ld de, (smhz)
.rate:  ld a, (smtms)
        ld (smtim), a
        xor a
        ld (smfin), a
        push de
        call smfill                 ; (A = 0) the first two halves
        ld a, $80
        call smfill
        pop de
; The CTC divides its clock by 16 and then by 1 to 256, or by 256 and then.
        ld a, CTCHZ >> 16
        ld bc, CTCHZ & $FFFF
        call smdiv
        ld e, $87                   ; interrupts, a timer, by 16, start
        ld a, h
        or a
        jr z, .go
        dec a
        or l
        jr z, .go                   ; (256 is written as 0)
        ld de, (smhz2)
        ld a, (CTCHZ / 16) >> 16
        ld bc, (CTCHZ / 16) & $FFFF
        call smdiv
        ld e, $A7                   ; by 256
.go:    ld d, l
        jp smpgo

; HL = ABC / DE, to the nearest. The result must be under 65536 and DE under 32768.
smdiv:  ld (smhz2), de
        ld h, d                     ; add half of DE
        ld l, e
        srl h
        rr l
        add hl, bc
        ld b, h
        ld c, l
        adc a, 0
        ld h, 0
        ld l, a
        ld a, 16
.lp:    sla c
        rl b
        adc hl, hl
        sbc hl, de
        jr nc, .one
        add hl, de
        jr .bit
.one:   inc c
.bit:   dec a
        jr nz, .lp
        ld h, b
        ld l, c
        ret

; ZXSAMPLE n,"name", the name in the FAC.
smload: ld de, ext_wav
        call getnmf
        call chrgot
        jp nz, snerr
        call smpoff
        call smbad
        ld b, FA_READ
        call dopen
        ld hl, .riff
        call .match
        call .long                  ; (the file's length)
        ld hl, .wave
        call .match
        xor a
        ld (smstp), a
; Look at each chunk: "fmt " says what the samples are, "data" is them.
.chunk: ld hl, smid
        ld b, 4
.id:    call dgetm
        ld (hl), a
        inc hl
        djnz .id
        call .long
        ld hl, .fmt
        call .is
        jr z, .form
        ld hl, .dat
        call .is
        jp z, .data
        call .skip
        jr .chunk

.form:  call .word                  ; 1: plain, or $FFFE: a longer header, but
        ld a, h                     ; nearly always for the same thing
        and l
        cp $FE
        jr z, .pcm
        dec hl
        ld a, h
        or l
        jp nz, fmerr
.pcm:   call .word                  ; channels
        ld a, h
        or a
        jp nz, fmerr
        ld a, l
        dec a
        cp 2
        jp nc, fmerr
        ld c, l
        call .word                  ; samples a second
        ld (smhz), hl
        call .word
        ld a, h
        or l
        jp nz, fmerr
        call .word                  ; bytes a second and bytes a sample:
        call .word                  ; the others say as much
        call .word
        call .word                  ; bits
        ld a, h
        or a
        jp nz, fmerr
        ld a, l
        cp 8
        jr z, .b8
        cp 16
        jp nz, fmerr
        sla c
.b8:    sub 8
        ld (sm16), a                ; nonzero: 16 bits
        ld de, (smhz)               ; how many samples to go at a time
        ld hl, SM_MIN - 1
        or a
        sbc hl, de
        jp nc, fmerr
        ld b, 1
        ld hl, SM_MAX
.keep:  or a
        sbc hl, de
        add hl, de
        jr nc, .kept
        inc b
        push de
        ld de, SM_MAX
        add hl, de
        pop de
        jr nc, .keep                ; (72000 is past 65535: enough)
.kept:  ld d, b
        ld e, c
        mul d, e
        ld a, e
        ld (smstp), a               ; bytes, 1 to 12
        ld c, b
        ld b, 0
        ld hl, (smhz)               ; and what the rate is then
        ld de, -1
        or a
.rt:    inc de
        sbc hl, bc
        jr nc, .rt
        ld (smhz), de
        ld hl, (smlen)              ; the rest of the chunk
        ld de, 16
        or a
        sbc hl, de
        ld (smlen), hl
        jp c, fmerr
        call .skip
        jp .chunk

.data:  ld a, (smstp)
        or a
        jp z, fmerr                 ; no "fmt " yet
        ld a, (smn)                 ; it takes the place of an older one
        call smfree
        ld hl, 0                    ; no page yet
        ld (smput), hl
        ld a, (smlen + 3)           ; (a length that was never filled in)
        or a
        jr z, .samp
        ld a, $FF
        ld (smlen + 2), a
.samp:  ld a, (smstp)               ; is there a whole one left?
        ld e, a
        ld d, 0
        ld hl, (smlen)
        or a
        sbc hl, de
        ld (smlen), hl
        jr nc, .have
        ld hl, smlen + 2
        ld a, (hl)
        or a
        jr z, .done
        dec (hl)
.have:  ld b, e
        call dget
        jr c, .done
        ld c, a
        ld a, (sm16)
        or a
        jr z, .rest
        call dget                   ; the high byte is all we need
        jr c, .done
        xor $80                     ; (it is signed)
        ld c, a
        dec b
.rest:  dec b
        jr z, .put
        call dget
        jr nc, .rest
.put:   call .store
        jr .samp
.done:  ld hl, (smput)
        ld a, h
        or a
        jp z, fmerr                 ; nothing in it
        call .count
        xor a
        ld (smldg), a               ; it is complete
        jp dclose

; Add sample C to the sound.
.store: ld hl, (smput)
        ld a, h
        or a
        jr z, .new
        cp SM_END >> 8
        jr nz, .in
        call .count
.new:   push bc
.try:   ld c, PGU_SMP
        call pgalloc
        jr nc, .got
        call cpyield                ; converted lines have some
        jr nz, .try
        call smbad                  ; no room: give back what it had
        jp omerr
.got:   ld b, a
        ld a, (smcur)
        ld c, a
        ld hl, (smput)
        inc h
        dec h
        jr nz, .link
        ld hl, smptab               ; the first page
        ld a, (smn)
        add hl, a
        ld (hl), b
        inc a
        ld (smldg), a
        jr .head
.link:  ld a, c                     ; the one before leads to it
        nextreg $51, a
        ld a, b
        ld (SM_NEXT), a
.head:  ld a, b
        ld (smcur), a
        nextreg $51, a
        xor a
        ld (SM_NEXT), a
        ld hl, (smhz)
        ld (SM_RATE), hl
        ld hl, SM_DATA
        pop bc
.in:    ld a, (smcur)
        nextreg $51, a
        ld (hl), c
        nextreg $51, CORE_PAGE + 1
        inc hl
        ld (smput), hl
        ret
; The page that ends at HL is finished: note how much is in it.
.count: ld de, SM_DATA
        or a
        sbc hl, de
        ld a, (smcur)
        nextreg $51, a
        ld (SM_LEN), hl
        nextreg $51, CORE_PAGE + 1
        ret

; HL = the next two bytes. Preserves BC.
.word:  call dgetm
        ld l, a
        call dgetm
        ld h, a
        ret
; SMLEN = the next four.
.long:  call .word
        ld (smlen), hl
        call .word
        ld (smlen + 2), hl
        ret
; Skip SMLEN bytes, and one more if that is odd.
.skip:  ld hl, (smlen)
        ld a, (smlen + 2)
        ld e, a
        ld a, l
        and 1
        ld c, a
        ld b, 0
        add hl, bc
        jr nc, .sk
        inc e
.sk:    ld a, h
        or l
        or e
        ret z
        call dgetm
        ld a, h
        or l
        dec hl
        jr nz, .sk
        dec e
        jr .sk
; The next four bytes must be those at HL.
.match: ld b, 4
.m:     call dgetm
        cp (hl)
        jp nz, fmerr
        inc hl
        djnz .m
        ret
; Z if the chunk is called what HL says.
.is:    ld de, smid
        ld b, 4
.i:     ld a, (de)
        cp (hl)
        ret nz
        inc hl
        inc de
        djnz .i
        ret
.riff:  db "RIFF"
.wave:  db "WAVE"
.fmt:   db "fmt "
.dat:   db "data"
ext_wav:
        db ".WAV", 0

; If an error stopped a sound being loaded, get rid of what there is of it.
smbad:  ld a, (smldg)
        dec a
        ret m
; Forget sound A and free its pages.
smfree: ld hl, smptab
        add hl, a
        ld a, (hl)
        ld (hl), 0
.lp:    or a
        jr z, .x
        ld c, a
        nextreg $51, a
        ld a, (SM_NEXT)
        ld b, a
        nextreg $51, CORE_PAGE + 1
        ld a, c
        call pgfree
        ld a, b
        jr .lp
.x:     ld (smldg), a
        ret

; NEW: forget them all.
smpfra: ld hl, smptab
        ld b, SMPS
        xor a
        ld (smldg), a
.lp:    ld (hl), a
        inc hl
        djnz .lp
        ld c, PGU_SMP
        jp pgfall

smptab: ds SMPS                     ; the first page of each sound, or 0
smldg:  db 0                        ; the one being loaded, and one, or 0
smn:    db 0                        ; the statement's n,
smhz:   dw 0                        ; r
smtms:  db 0                        ; and t
smhz2:  dw 0
smid:   ds 4                        ; WAV: a chunk's name
smlen:  ds 4                        ; and length
sm16:   db 0                        ; nonzero: 16 bits a sample
smstp:  db 0                        ; bytes from one sample to the next kept
smcur:  db 0                        ; the page being filled
smput:  dw 0                        ; and where
