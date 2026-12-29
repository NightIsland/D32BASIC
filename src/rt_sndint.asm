; Sound that plays while the program runs: what the interrupts do.
;
; Background notes (ZXPLAY, ext_zxplay.asm) are changed by the frame interrupt,
; which goes to MUPLAY in PG_SOUND for it.
;
; A sampled sound (ZXSAMPLE, ext_zxsample.asm) needs an interrupt for every
; sample, 500 to 24,000 a second, from the CTC's channel 0. They would be
; lost or mixed up with the frame interrupt in mode 1, so while a sound plays
; the Next is in its "hardware mode 2" (NextREG $C0): each interrupt has its own
; address (IM2TAB in main.asm), and one that comes while interrupts are off,
; or the DMA has the bus, waits for its turn. At any other time it's mode 1, as
; ever. The CTC's comes before the frame interrupt, and can interrupt it.
;
; SMPISR sends the DACs a byte from the 256 in SMPBUF. When it has finished
; with one half it fills it again from the sound's pages, with interrupts on.
; Each page of a sound (PGU_SMP) starts with a header, and is seen in slot 1:

SM_NEXT         EQU $2000           ; the next page, 0 after the last
SM_LEN          EQU $2001           ; bytes in this one, at least 1
SM_RATE         EQU $2003           ; samples a second (in the first page)
SM_DATA         EQU $2008
SM_END          EQU $4000

; This has to stay in slot 0: slot 1 is what it reads through. And it must write
; only to slot 2, because while Layer 2 is drawn on through its write window,
; writes to slots 0 and 1 go there. (ISR shuts the window for the rest.)

CTC0            EQU $183B

smpisr: push af
        push hl
        ld hl, (smptr)
        ld a, (hl)
        nextreg $2D, a              ; DACs A and D: both sides
        inc l
        ld a, l
        ld (smptr), a
        and $7F
        jr z, .half
        pop hl
        pop af
        ei
        reti
.half:  ld a, l                     ; fill the other half
        ld hl, .fill
        push hl
        ei
        reti                        ; (the interrupt is over: let more in)
.fill:  push bc
        push de
        xor $80
        call smfill
        pop de
        pop bc
        pop hl
        pop af
        ret

; Fill the half of SMPBUF that starts at A (0 or $80), and stop once the last
; of the sound has been heard. What is in slot 1, and any NextREG selected, are
; as they were afterwards. Uses AF, BC, DE, HL.
smfill: ld e, a
        ld d, SMPBUF >> 8
        ld a, (smfin)
        or a
        jr z, .copy
        dec a
        ld (smfin), a
        jp z, smpoff
        ld b, 128
        jr .quiet
.copy:  di
        ld bc, $243B
        in a, (c)
        ld h, a
        ld a, $51
        out (c), a
        inc b
        in a, (c)
        dec b
        out (c), h
        ei
        push af
        ld b, 128                   ; still to do
.part:  ld hl, (smrun)              ; C = as many as there are here
        ld c, b
        ld a, h
        or a
        jr nz, .n
        ld a, l
        cp b
        jr nc, .n
        ld c, a
.n:     push bc
        ld b, 0
        or a
        sbc hl, bc
        ld (smrun), hl
        ld a, (smpg)
        nextreg $51, a
        ld hl, (smadr)
        ldir
        ld (smadr), hl
        pop bc
        ld a, b
        sub c
        ld b, a
        ld hl, (smrun)
        ld a, h
        or l
        jr nz, .done
        ld a, (SM_NEXT)             ; the next page,
        or a
        jr nz, .page
        ld a, (smtim)               ; or the start again,
        or a
        jr z, .again
        dec a
        jr z, .end
        ld (smtim), a
.again: ld a, (smfst)
.page:  call smpage
        ld a, b
        or a
        jr nz, .part
        jr .done
.end:   ld a, 2                     ; or that was all
        ld (smfin), a
        call .quiet
.done:  pop af
        nextreg $51, a
        ret
; B silent samples (0: none).
.quiet: ld a, b
        or a
        ret z
        ld a, $80
.q:     ld (de), a
        inc e
        djnz .q
        ret

; Read on from the start of page A, which stays in slot 1. Uses AF, HL.
smpage: ld (smpg), a
        nextreg $51, a
        ld hl, (SM_LEN)
        ld (smrun), hl
        ld hl, SM_DATA
        ld (smadr), hl
        ret

; Start the interrupts: E = the CTC's control word, D = its time constant.
smpgo:  di
        ld hl, SMPBUF
        ld (smptr), hl
        ld a, 1
        ld (smpon), a
        ld bc, $243B
        ld a, $08                   ; turn the DACs on
        out (c), a
        inc b
        in a, (c)
        and $7F                     ; (see BOOT)
        or $08
        out (c), a
        ld bc, CTC0
        out (c), e
        out (c), d
        call smpres
        ei
        ret

; Stop the sampled sound. Preserves all but AF.
smpoff: ld a, (smpon)
        or a
        ret z
        di
        xor a
        ld (smpon), a
        call smpsus
        push bc
        ld bc, CTC0
        ld a, $03                   ; stop the counter
        out (c), a
        pop bc
        nextreg $2D, $80            ; the middle: silence
        ei
        ret

; For DOS_CALL, with interrupts off: back to mode 1, as NextZXOS expects,
; and on again.
smpsus: nextreg $C5, 0
        nextreg $C0, 0
        im 1
        ret
smpres: xor a
        ld i, a
        im 2
        nextreg $C0, im2tab & $E0 | 1
        nextreg $C5, 1
        ret
        ASSERT im2tab < $100 && (im2tab & $1F) = 0

; Interrupts are off while esxDOS works, for a millisecond or for many frames,
; and the frame interrupts meanwhile are lost. So that ZXPLAY's notes keep time,
; the CTC's channels 1 to 3 are a clock while they play: 1 ticks about 16 times
; a frame, 2 counts that, and 3 counts 2. After a call DOS_CALL goes to MUCAT, which
; gives the notes any frame that is overdue. The first frame interrupt afterwards
; puts right what is left, so nothing adds up. TIMER doesn't count these frames,
; as ever.

MUTICK          EQU 16              ; ticks a frame
MUTC50          EQU 135             ; a tick, in 256 / 28 MHz, at 50 Hz
MUTC60          EQU 114             ; and 60: between the VGA and HDMI rates

; Start the clock, with interrupts off. Uses AF, BC, DE, HL.
muclk:  ld bc, $243B
        ld a, $05
        out (c), a
        inc b
        in a, (c)
        ld e, MUTC50
        and 4
        jr z, .hz
        ld e, MUTC60
.hz:    ld bc, CTC0 + $300
        ld hl, $4700                ; counters, from 256 down (read as 0)
        out (c), h
        out (c), l
        dec b
        out (c), h
        out (c), l
        dec b
        ld h, $27                   ; a timer
        out (c), h
        out (c), e
        ld h, l
        ld (mutim), hl
        ret

; HL = the time in ticks, with interrupts off. Uses AF, BC.
munow:  ld bc, CTC0 + $300
.again: in a, (c)
        ld h, a
        dec b
        in a, (c)
        ld l, a
        inc b
        in a, (c)
        cp h
        jr nz, .again               ; it changed meanwhile
        neg
        ld h, a
        ld a, l
        neg
        ld l, a
        ret

; From DOS_CALL, with interrupts still off, when notes are playing. A frame
; only just due is left: its interrupt may be about to come. Uses AF.
mucat:  push bc
        push de
        push hl
        ld a, 1
        ld (mulate), a
        ld bc, L2_PORT              ; the picture may be over slots 0 and 1
        in a, (c)                   ; for writing, as in ISR
        push af
        and $FE
        out (c), a
.lp:    call munow
        ld de, (mutim)
        or a
        sbc hl, de
        ld a, h
        or a
        jr nz, .due
        ld a, l
        cp MUTICK + 2
        jr c, .done
.due:   ld hl, MUTICK
        add hl, de
        ld (mutim), hl
        call murun
        jr .lp
.done:  pop af
        ld bc, L2_PORT
        out (c), a
        pop hl
        pop de
        pop bc
        ret

    IFDEF CARDWAIT
; For testing: jnext's card takes no time, so this makes every call last
; CARDWAIT quarter milliseconds more.
cdwait: push bc
        ld bc, CARDWAIT
.q:     push bc
        ld bc, 7000 / 26
.lp:    dec bc
        ld a, b
        or c
        jr nz, .lp
        pop bc
        dec bc
        ld a, b
        or c
        jr nz, .q
        pop bc
        ret
    ENDIF

; From the frame interrupt: the background sound's next frame. After esxDOS was
; called it may be none, or more than one (the nearest number).
musfr:  call munow
        ld de, (mutim)
        ld (mutim), hl
        ld a, (mulate)
        or a
        jr z, murun
        xor a
        ld (mulate), a
        sbc hl, de
        ld de, MUTICK / 2
        add hl, de
        ld b, 4                     ; / MUTICK
.div:   srl h
        rr l
        djnz .div
        ld a, l
        or a
        ret z
        ld b, a
.lp:    push bc
        call murun
        pop bc
        djnz .lp
        ret
        ASSERT MUTICK = 16

; One frame of it, with its page in slot 1.
murun:  ld bc, $243B
        ld a, $51
        out (c), a
        inc b
        in a, (c)
        push af
        nextreg $51, PG_SOUND
        call muplay
        pop af
        nextreg $51, a
        ret

; Wait for the next frame: HALT alone also ends at a sample's interrupt.
; Preserves all.
waitfr: push af
        push hl
        ld hl, frames
        ld a, (hl)
.lp:    halt
        cp (hl)
        jr z, .lp
        pop hl
        pop af
        ret
        ASSERT $ <= $2000
