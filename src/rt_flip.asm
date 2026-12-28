; Instant SCREEN changes for the text screen and PMODE 0-4.
;
; On a Dragon, SCREEN only tells the video chip which memory to show, so
; the picture changes at once. Here the text screen and PMODE 0-4 are drawn
; into Layer 2, which takes a moment, so there are two Layer 2 pictures:
; banks 9-11 and 19-21. Every write goes to the one NextREG $13 names
; (L2CUR), which is also the one on show (NextREG $12), so a change to the
; screen on show appears at once. A whole redraw (SCREEN, or the text
; coming back) is drawn into the other one, out of sight, which is then
; shown.

L2_BANK2        EQU 19              ; the second picture: banks 19-21

; Point writes at the picture not on show.
l2back: ld a, (l2cur)
        xor L2_BANK ^ L2_BANK2
        ld (l2cur), a
        nextreg $13, a
        ret

; Show the picture writes go to, with Y scroll A.
l2show: push af
        ld a, (l2cur)
        nextreg $12, a
        pop af
        nextreg $17, a
        ret

; Show the text screen. Any output to the screen does this.
samalp: ld a, (dspon)
        or a
        ret z
    IF TESTMODE
        call tshot
    ENDIF
        xor a
        ld (dspon), a
        ld (piacss), a
        call txtcol
        ld a, (p5shwn)              ; draw the text out of sight
        or a
        call z, l2back
        call render_all
        ld a, (p5shwn)              ; then show it
        or a
        call nz, p5off
        FAR laycfg
        ld a, (l2_scroll)
        call l2show
        FARJP sprefr                ; (the size on show may have changed)

; The text colours for the colour set: green or orange.
txtcol: ld hl, COL_DKGREEN << 8 | COL_GREEN
        ld a, (piacss)
        or a
        jr z, .s
        ld hl, COL_DKORANGE << 8 | COL_ORANGE
.s:     ld (txtcl), hl
        ld a, (wwid)
        or a
        ret z
        FARJP wpal

; Back to the text screen's Layer 2 and palette.
p5off:  FAR cpstop
        xor a
        ld (p5shwn), a
        call l2size
        nextreg $43, 0              ; (the caller shows L2CUR)
        ret

; Set the size of picture Layer 2 shows: A = 0 for 256x192, 1 for 320x256
; (PMODE 6), 2 for 640x256 (PMODE 7). The two big ones cover the border as
; well, so sprites may too. A change waits for the frame interrupt, so it
; is never seen part-way down.
l2size: ld hl, l2geo
        cp (hl)
        ret z
        ld (hl), a
        call waitfr
        ld hl, l2sztb
        add a, a
        add a, a
        add hl, a
        ld a, (hl)
        nextreg $70, a
        inc hl
        ld a, (hl)
        nextreg $1C, 1              ; the clip window
        nextreg $18, 0
        nextreg $18, a
        inc hl
        ld a, (hl)
        nextreg $18, 0
        nextreg $18, a
        FARJP laycfg                ; (and where sprites and tiles may show)
; NextREG $70 (size, palette offset), the last x (in twos when wide) and y.
l2sztb: db $00, 255, 191, 0
        db $10, 159, 255, 0
        db $20 | P7OFF, 159, 255, 0

; Page in point HL (H = y, L = x) of the screen being drawn on: HL = its
; address in slot 1. Preserves BC, DE.
p5map:  ld a, h
        rlca
        rlca
        rlca
        and 7                       ; y / 32: which 8K of the screen
        push bc
        ld b, a
        ld a, (p5draw)
        add a, b
        nextreg $51, a
        pop bc
        ld a, h
        and $1F
        or $20
        ld h, a
        ret

; The core back in slot 1.
p5unmp: nextreg $51, CORE_PAGE + 1
        ret

; A = the first 8K page of screen E (1 to 4) of PMODE 6 and 7 in those
; modes, else of PMODE 5. Screens 3 and 4 take their pages from the pool the
; first time they are asked for. Preserves the rest.
p5scr:  ld a, e
        dec a
        cp 4
        jp nc, fcerr
        push af
        call p5first
        or a
        jr z, .new
        inc sp                      ; (drop the number, keep A)
        inc sp
        ret
.new:   pop af
        FARJP scralc
; The same for screen A (0 to 3), but 0 if it has no pages yet.
p5first:
        push hl
        call p5tabe
        ld a, (hl)
        pop hl
        ret
; HL = screen A's entry in P5TAB.
p5tabe: ld hl, p5tab
        add hl, a
        ld a, (scmode)
        cp 6
        ret c
        ld a, 4
        add hl, a
        ret

; NextREG $43 while nothing is writing a palette: the palette on show,
; which is also the one the Copper writes. PMODE 5 and 6 show Layer 2's
; second palette, everything else its first.
p5shw:  ld a, (p5shwn)
        or a
        ret z
        ld a, (dspmode)
        cp 7
        ld a, $10
        ret z
        ld a, $54
        ret

; ---- the PMODE 0-4 graphics pages (bas_graph.asm) ----------------------------------
; Page in graphics byte HL ($8000-$AFFF): HL = its address in slot 1.
; Preserves BC, DE.
grmap:  ld a, h
        and $20                     ; $8000 or $A000: which 8K
        ld a, GR_PAGE
        jr z, .p
        inc a
.p:     nextreg $51, a
        ld a, h
        and $1F
        or $20
        ld h, a
        ret

; A = graphics byte HL. Preserves the rest but the flags.
grget:  push hl
        call grmap
        ld a, (hl)
        jr grunmp
; Graphics byte HL = A. Preserves all but the flags.
grput:  push hl
        push af
        call grmap
        pop af
        ld (hl), a
grunmp: nextreg $51, CORE_PAGE + 1
        pop hl
        ret

; Fill B blocks of 256 bytes from HL (L = 0) with A.
grfill: ld c, a
.blk:   push hl
        push bc
        call grmap
        ld (hl), c
        ld d, h
        ld e, 1
        ld bc, 255
        ldir
        pop bc
        pop hl
        inc h
        djnz .blk
        jr p5unmp
