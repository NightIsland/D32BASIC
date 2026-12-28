; The frame tick, and the DMA.
;
; The DMA moves a byte in 4 clocks (2 to fill, with the zxnDDMA) where LDIR
; takes 21, but it stops the CPU until it has finished. A frame interrupt
; that comes and goes meanwhile would be lost, and TIMER, PLAY and the
; keyboard with it. The Next remembers that it happened (NextREG $C8), so
; DMAGO looks afterwards and does the interrupt's work itself. So that there
; is never more than one to make up, nothing moves more than 8K at a time.
;
; This has to stay in slot 0: slots 1 and 4 are what it copies between.

DMA_PORT        EQU $6B             ; (Next style; $0B is the Z80 DMA)

; What the frame interrupt does. Uses AF, BC, DE, HL.
frtick: ld hl, (ticker)
        inc hl
        ld (ticker), hl
        ld hl, frames
        inc (hl)
        ld a, (muson)
        or a
        call nz, musfr              ; the background sound's next notes
        jp kb_scan

; Send the DMA the B bytes of commands at HL, which end by starting it.
; Uses AF, BC, DE, HL.
dmago:  di
        nextreg $C8, 1              ; forget earlier frame interrupts
        ld c, DMA_PORT
        otir
        ld a, (smpon)               ; in interrupt mode 2 the interrupts wait
        or a
        jr nz, .im2
        ld bc, $243B
        ld a, $C8
        out (c), a
        inc b
        in a, (c)
        rra
        call c, frtick              ; (its pulse is over by now)
.im2:
        ei
        ret

; Copy BC bytes from HL to DE, as LDIR would.
cpyrun: ld a, b
        or a
        jr nz, .dma
        ld a, c
        cp 64                       ; not worth setting up the DMA for less
        jr nc, .dma
        ldir
        ret
.dma:   ld a, (smpon)               ; a sampled sound can't wait for long
        or a
        jr z, .all
        ld a, b
        or a
        jr z, .all
        push bc
        ld bc, 256
        call .all
        pop bc
        dec b
        ld a, b
        or c
        ret z
        jr cpyrun
.all:   ld (.src), hl
        ld (.len), bc
        ld (.dst), de
        push hl
        push de
        push bc
        ld hl, .prg
        ld b, .end - .prg
        call dmago
        pop bc
        pop de
        pop hl
        add hl, bc
        ex de, hl
        add hl, bc
        ex de, hl
        ld bc, 0
        ret
.prg:   db $83, $C3                 ; stop, reset
        db $7D                      ; WR0: from port A to port B
.src:   dw 0
.len:   dw 0
        db $54, $02                 ; WR1: memory, up, 2 clocks
        db $50, $02                 ; WR2: the same
        db $AD                      ; WR4: all in one go
.dst:   dw 0
        db $82, $CF, $87            ; stop at the end; load; go
.end:

; Fill BC bytes from HL with A.
filrun: ld (.val), a
.more:  ld a, (smpon)               ; (as in CPYRUN)
        or a
        jr z, .all
        ld a, b
        or a
        jr z, .all
        push bc
        push hl
        ld bc, 256
        call .all
        pop hl
        pop bc
        inc h
        dec b
        ld a, b
        or c
        ret z
        jr .more
.all:   ld (.dst), hl
        ld (.len), bc
        ld hl, .prg
        ld b, .end - .prg
        jp dmago
.val:   db 0
.prg:   db $83, $C3
        db $7D
        dw .val
.len:   dw 0
        db $64, $02                 ; WR1: memory, always the same byte
        db $50, $02
        db $AD
.dst:   dw 0
        db $82, $CF, $87
.end:

; From the frame interrupt: if there is a new Copper program (CPBUILD,
; ext_copper.asm), start it. It comes from SPR_PAGE through slot 1, whatever
; was there. The picture has just ended, and this is done before the next.
COPBUF          EQU $3800
copisr: ld a, (copdty)
        or a
        ret z
        ld (cptook), a
        xor a
        ld (copdty), a
        nextreg $62, a              ; stop it, and write from the start
        nextreg $61, a
        ld hl, COPBUF
        ld (.src), hl
        ld bc, $243B                ; (interrupted code never has a register
        ld a, $51                   ; selected: see KB_SCAN)
        out (c), a
        inc b
        in a, (c)
        push af
        nextreg $51, SPR_PAGE
        dec b
        ld a, $63
        out (c), a
        ld de, (coplen)
.lp:    ld a, d                     ; 256 bytes at a time, for a sampled sound
        or a
        ld bc, 256
        jr nz, .n
        ld b, d
        ld c, e
        or e
        jr z, .done
.n:     ld (.len), bc
        ex de, hl
        or a
        sbc hl, bc
        ex de, hl
        ld hl, .prg
        ld bc, (.end - .prg) << 8 | DMA_PORT
        otir
        ld hl, .src + 1
        inc (hl)
        jr .lp
.done:  pop af
        nextreg $51, a
        nextreg $62, $C0            ; from the start in every frame
        ret
.prg:   db $83, $C3
        db $7D
.src:   dw COPBUF
.len:   dw 0
        db $14                      ; WR1: memory, up
        db $28                      ; WR2: a port
        db $AD
        dw $253B
        db $82, $CF, $87
.end:

prbfrm: db $5A                      ; for DDINIT to copy
        ASSERT $ <= $2000
