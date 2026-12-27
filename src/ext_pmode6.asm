; Next extensions: PMODE 6, 320x256 in 256 colours, and PMODE 7, 640x256 in
; 16 colours. Both fill the whole display, border and all.
;
; They work as PMODE 5 does (ext_pmode5.asm), with coordinates of their own:
; x 0-319 or 0-639, y 0-255. Each has two screens of 80K. PMODE 6 and 7
; share the memory, as PMODEs do on a Dragon, so a screen drawn in one mode
; shows the same bytes differently in the other.
;
; The hardware keeps these pictures in columns: the byte for column c, row y
; is at c * 256 + y, and in PMODE 7 it holds two points, the left one in its
; high half. A point address from GENADR is H = the low 8 bits of the byte's
; column, L = y, A bit 0 = the column's top bit, and in PMODE 7 A bit 7 = 1
; for the right-hand point.

P6PAGE1         EQU 48              ; screen 1: banks 24-28 (8K pages 48-57)
P6PAGE2         EQU 58              ; screen 2: banks 29-33 (8K pages 58-67)

; HL, A = the point XSTORE,YSTORE. Preserves BC. (A = the mode.)
p6adr:  ld hl, (xstore)
        cp 7
        ld a, 0
        jr nz, .col
        srl h
        rr l
        rra                         ; the odd points in bit 7
.col:   or h
        ld h, l
        ld e, a
        ld a, (ystore)
        ld l, a
        ld a, e
        ret

; Page in the point HL, A: HL = its byte's address in slot 1. Preserves BC,
; DE.
p6map:  push bc
        rrca                        ; carry = the column's top bit
        ld a, h
        rra
        swapnib                     ; column / 32: which 8K of the screen
        and $0F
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

; The rest of P5GET: A = the colour of the point. [point A, HL] are on the
; stack; the flags say which mode.
p6get:  jr nz, .p7
        pop af
        call p6map
        ld a, (hl)
        call p5unmp
        pop hl
        ret
.p7:    pop af
        push af
        call p6map
        pop af
        rla                         ; carry: the right-hand point
        ld a, (hl)
        jr c, .r
        swapnib
.r:     and $0F
        call p5unmp
        pop hl
        ret

; The rest of P5PACT: set the point. [AF, HL] are on the stack; the flags
; say which mode.
p6pact: jr nz, .p7
        pop hl
        pop af
        push af
        push hl
        call p6map
        jp p5put
.p7:    pop hl
        pop af
        push af
        push hl
        push bc
        push af
        call p6map
        pop af
        rla
        ld bc, $F0 << 8             ; B = the half of the byte to change
        jr nc, .l
        ld b, $0F
.l:     ld a, (actclr)
        ld c, a
        swapnib
        or c
        xor (hl)
        and b
        pop bc
        jp z, p5putx                ; it is that colour already
        xor (hl)
        jp p5puta

; GET or PUT a column in PMODE 7: point HL, A, down P5COLS points, from or to
; the array bytes at DE (one a point). DE = the byte after them.
p7gtpt: push af
        call p6map
        pop af
        rla                         ; carry: the right-hand points
        ld bc, (p5cols)
        ld b, c                     ; (0: 256 of them)
        ld c, $0F                   ; C = the half of the byte to use
        jr c, .r
        ld c, $F0
.r:     ld a, (gtptfl)
        or a
        jr nz, .put
.get:   ld a, (hl)
        and c
        bit 7, c
        jr z, .gr
        swapnib
.gr:    ld (de), a
        inc de
        inc l
        djnz .get
        ret
.put:   push hl
        ld a, (hl)                  ; the screen's point in the low half of
        bit 7, c                    ; P7PNT, for the action
        jr z, .pr
        swapnib
.pr:    and $0F
        ld hl, p7pnt
        ld (hl), a
        ld a, (de)
.op:    nop                         ; (the action, from P5GTPT)
        nop
        and $0F
        pop hl
        bit 7, c
        jr z, .pw
        swapnib
.pw:    xor (hl)
        and c
        xor (hl)
        ld (hl), a
        inc de
        inc l
        djnz .put
        ret
p7pnt:  db 0
