; The way into esxDOS, and every buffer and name it reads or writes. The ROM
; is over slots 0 and 1 during a call, and slot 3 goes back to bank 5's own
; page (which has the tiles in it, see ext_tile.asm), so everything esxDOS is given must be in slot 2.

DBUFSZ          EQU 512

; Call esxDOS function L. A, BC, DE, IX are passed through; on return
; carry set means an error, with the esxDOS code in A.
dos_call:
        push af
        ld a, l
        ld (.op), a
        di
        ld a, (smpon)                   ; the ROM can't have a sampled sound's
        or a                            ; interrupts
        call nz, smpsus
        pop af
        nextreg $50, $FF                ; ROM in, so RST $08 reaches esxDOS
        nextreg $51, $FF
        nextreg $53, PG_TILES           ; memory as NextZXOS left it
        rst $08
.op:    db 0
        nextreg $50, CORE_PAGE
        nextreg $51, CORE_PAGE + 1
        push af
    IFDEF CARDWAIT
        call cdwait
    ENDIF
        ld a, (muson)                   ; ZXPLAY's notes go on
        or a
        call nz, mucat
        ld a, (smpon)
        or a
        call nz, smpres
        ld a, (s3page)                  ; the code page that was there
        nextreg $53, a
        pop af
        ei
        ret

dosbuf: ds DBUFSZ
dosdot: db ".", 0                       ; DIR: this folder, every name
cfgnam: db "D32BASIC.CFG", 0
ext_dat: db ".DAT", 0                    ; (an extension, for GETNAM)
