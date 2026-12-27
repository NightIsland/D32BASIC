; Next extension: reading the keyboard, joysticks and mouse while a program
; runs, and the few places a Dragon program PEEKs to do the same.
;
;   ZXKEY(a$)       -1 while any of the keys in a$ is held down, else 0
;   JOYSTK(0)-(3)   the joysticks, as on a Dragon
;   JOYSTK(4), (5)  the mouse, x and y, in points of the current PMODE
;   JOYSTK(6)       its buttons: 1 left, 2 right, 4 middle, added together
;   JOYSTK(7), (8)  the fire buttons of the right and the left joystick: 1
;                   the first, 2 the second
;
; MSSCAN (rt_keyboard.asm) follows the mouse. With MOUSE AS JOYSTICK set
; (rt_setup.asm) it also stands in for one of the joysticks, and its right
; button puts that in the centre.

; At power-on: both joystick ports Kempston (port 1 at $1F, port 2 at $37),
; keeping the video timing and scandoubler bits of register 5; the mouse in
; the middle.
inpini: ld bc, $243B
        ld a, 5
        out (c), a
        inc b
        in a, (c)
        and $05
        or $42
        out (c), a
        ld bc, $FBDF                ; where its counters are now
        in a, (c)
        ld (ms_x), a
        ld b, $FF
        in a, (c)
        cpl
        ld (ms_y), a
        ld hl, 128                  ; (SET_INIT centres the joystick)
        ld (ms_px), hl
        ld l, 96
        ld (ms_py), hl
; The mouse's limits for the current PMODE. If it is past them it comes back
; to the edge.
mslim:  FAR glims                   ; HL = the last x, A = the last y
        ld e, a
        ld d, 0
        push de
        ex de, hl
        ld hl, ms_px
        call .lim
        pop de
        ld hl, ms_py
.lim:   di
        ld c, (hl)
        inc hl
        ld b, (hl)
        inc hl
        ld (hl), e
        inc hl
        ld (hl), d
        push hl
        ld h, d
        ld l, e
        or a
        sbc hl, bc
        pop hl
        jr nc, .in
        dec hl
        dec hl
        ld (hl), d
        dec hl
        ld (hl), e
.in:    ei
        ret

; ---- JOYSTK -------------------------------------------------------------------------
; The Dragon's joysticks are analogue (0-63 each way). The Next's are
; digital, so each axis reads 0, 31 (centred) or 63. JOYSTK(0) and (1) are
; the right joystick (Next port 1), (2) and (3) the left (port 2); as on the
; Dragon, only JOYSTK(0) reads the sticks and the others give the values it
; read. The mouse and the buttons are always read there and then.
fn_joystk:
        call conint
        ld a, e
        cp 9
        jp nc, fcerr
        cp 4
        jr nc, .next
        or a
        push de
        call z, joyin
        pop de
        ld d, 0
        ld hl, potval
        add hl, de
        ld e, (hl)
        jp sngflt
.next:  sub 6
        jr z, .btn
        jr nc, .fire
        ld hl, ms_px
        inc a                       ; (4: -2, 5: -1)
        jr nz, .pos
        ld hl, ms_py
.pos:   di
        ld e, (hl)
        inc hl
        ld d, (hl)
        ei
        jp givabf
.btn:   call msbtn
        jr .num
.fire:  call joyfir
.num:   ld e, a
        jp sngflt

; A = the mouse's buttons: 1 left, 2 right, 4 middle. Uses BC.
msbtn:  ld bc, $FADF
        in a, (c)
        cpl
        and 7                       ; (bit 0 is the right one, bit 1 the left)
        ld b, a
        and 4
        rr b
        jr nc, .l
        or 2
.l:     rr b
        ret nc
        or 1
        ret

; A = the fire buttons of joystick A (1 right, 2 left): 1 first, 2 second.
; Uses BC, D.
joyfir: ld d, a
        dec a
        in a, ($1F)
        jr z, .got
        in a, ($37)
.got:   swapnib
        and 3
        ld c, a
        ld a, (msjoy)
        cp d
        ld a, c
        ret nz
        push af                     ; the mouse's too
        call msbtn                  ; (its right button centres it)
        and 1
        ld c, a
        pop af
        or c
        ret

; Read both joysticks into POTVAL.
joyin:  ld hl, potval
        in a, ($1F)                 ; Kempston 1
        ld e, 1
        call .one
        in a, ($37)                 ; Kempston 2
        ld e, 2
.one:   ld c, a
        ld a, (msjoy)
        cp e
        ld de, $1F1F                ; centred, or where the mouse is
        jr nz, .stk
        push hl
        ld hl, (ms_jx)
        call mspos
        ld e, a
        ld hl, (ms_jy)
        call mspos
        ld d, a
        pop hl
.stk:   ld a, e                     ; left / right bits
        call .axis
        ld a, d                     ; up / down bits, the other way round
        bit 3, c
        jr nz, .low
        bit 2, c
        jr nz, .high
        jr .st
.axis:  bit 1, c
        jr nz, .low
        bit 0, c
        jr z, .st
.high:  ld a, 63
        jr .st
.low:   xor a
.st:    ld (hl), a
        inc hl
        ret

; A = the joystick value (0-63) for mouse position HL. In the middle there are
; MSDZ extra places that all read as the centre, so the mouse has to go
; further to leave it, but no value is lost. Uses B.
mspos:  ld a, h
        or a
        jr nz, .past
        ld a, l
        cp MSMID
        jr c, .got
.past:  ld a, (msdz)
        ld b, a
        ld a, l
        sub b
        jr nc, .nb
        dec h
.nb:    bit 7, h
        jr nz, .mid
        cp MSMID
        jr nc, .got
.mid:   ld a, MSMID
.got:   srl a
        srl a
        ret

; ---- keys held down -----------------------------------------------------------------
; KDLST = the Dragon codes of the keys that are down now (as INKEY$ would
; give them, letters upper case), then 0. Uses AF, BC, DE, HL.
kdlist: ld de, kdlst
        ld hl, kb_state
        ld bc, $0800                ; B = rows, C = the key's number
.row:   push bc
        ld b, 5
        call .bits
        pop bc
        ld a, c
        add a, 5
        ld c, a
        djnz .row
        ld hl, kb_ext
        ld b, 8                     ; (C = 40)
        call .bits
        ld b, 8
        call .bits
        xor a
        ld (de), a
        ret
.bits:  ld a, (hl)
        inc hl
        push hl
.bit:   rrca
        push af
        call c, .key
        pop af
        inc c
        djnz .bit
        pop hl
        ret
.key:   ld hl, kb_xtab
        ld a, c
        sub 40
        jr nc, .look
        ld hl, kb_caps              ; the table the shift keys choose
        ld a, $FE
        in a, ($FE)
        rrca
        jr nc, .tab
        ld hl, kb_sym
        ld a, $7F
        in a, ($FE)
        bit 1, a
        jr z, .tab
        ld hl, kb_plain
.tab:   ld a, c
.look:  add hl, a
        ld a, (hl)
        or a
        ret z
        ret m                       ; (GRAPH, and the lower case key)
        ld (de), a
        ld a, e
        cp (kdlst + KDMAX) & $FF
        ret z                       ; that's plenty
        inc de
        ret

; ZXKEY(a$)
fn_zxkey:
        call parchk
        call lenset                 ; HL = the text, B its length
        ld a, b
        or a
        jp z, fcerr
        push hl
        push bc
        call kdlist
        pop bc
        pop hl
.ch:    ld a, (hl)
        cp 'a'
        jr c, .uc
        cp 'z' + 1
        jr nc, .uc
        and $DF
.uc:    ld c, a
        ld de, kdlst
.k:     ld a, (de)
        inc de
        or a
        jr z, .nx
        cp c
        jr nz, .k
        ld de, -1                   ; down
        jp givabf
.nx:    inc hl
        djnz .ch
        ld e, 0
        jp sngflt

; ---- the Dragon's own way ------------------------------------------------------------
; Programs that INKEY$ was too slow for read the ROM's variables and the
; keyboard hardware instead. These answer as on a Dragon:
;
;   65280       bit 0 low while the right joystick's button is down, bit 1
;               the left's; and bits 0-6 low for the rows of any keys down
;   135         the last key pressed, until INKEY$ takes it
;   337         255, or with bits 0-6 low for the rows of any keys down
;   338-345     the same for each column of the keyboard
;
; and POKEing 337-345 makes the ROM forget which keys are down, so one held
; down counts as a new press. Everything else reads 0.

; PEEK of Dragon address DE, below 1024 or 65280.
dgpeek: ld a, d
        ld c, e
        ld e, 0
        or a
        jr z, .dp
        dec a
        jr z, .p1
        cp $FF - 1
        jr nz, .none                ; $02xx, $03xx
        ld a, 1                     ; 65280
        call joyfir
        and 1
        push af
        ld a, 2
        call joyfir
        and 1
        add a, a
        pop bc
        or b
        push af
        call kdroll
        pop af
        cpl
        ld hl, kdrol
        and (hl)
        ld e, a
.none:  jp sngflt
.dp:    ld a, c
        cp $87
        jr nz, .none
        ld a, (inkchr)
        ld e, a
        jr .none
.p1:    ld a, c
        sub $51
        cp 9
        jr nc, .none
        push af
        call kdroll
        pop af
        ld hl, kdrol
        add hl, a
        ld e, (hl)
        jr .none

; KDROL = the ROM's table of which keys are down: a byte for all of them,
; then one a column. On the Dragon a key's place in the keyboard matrix is
; its bit (row) and byte (column); a 0 bit is a key down.
kdroll: ld hl, kdrol
        ld b, 9
.ff:    ld (hl), $FF
        inc hl
        djnz .ff
        call kdlist
        ld de, kdlst
.key:   ld a, (de)
        inc de
        or a
        ret z
        call dgmat
        jr nc, .key
        ld c, a
        and 7                       ; the column
        ld hl, kdrol + 1
        add hl, a
        ld a, c
        rrca
        rrca
        rrca
        and 7                       ; the row
        ld b, a
        inc b
        ld a, $7F
.sh:    rlca
        djnz .sh
        ld c, a
        and (hl)
        ld (hl), a
        ld hl, kdrol
        ld a, c
        and (hl)
        ld (hl), a
        jr .key

; A = the place in the Dragon's matrix (row * 8 + column) of the key that
; gives code A, shifted or not. Carry clear: none does.
dgmat:  cp ' ' + 1
        jr c, .odd
        cp '0'
        jr c, .low                  ; !"#$%&'()*+ are 1 to ;  ,-./ themselves
        cp 'Z' + 1
        jr nc, .odd
        sub '0'
        scf
        ret
.low:   sub ' '
        scf
        ret
.odd:   ld hl, .tab
        ld bc, .tabn
        cpir
        jr nz, .no
        ld a, $32                   ; the last is $32, and so on down
        sub c
        scf
        ret
.no:    or a
        ret
.tab:   db $5E, 10, 8, 9, ' ', 13, $0C, 3   ; $2B up
.tabn   EQU $ - .tab

; POKE of byte E to Dragon address HL, below 1024.
dgpoke: ld a, h
        or a
        jr z, .dp
        dec a
        ret nz
        ld a, l
        sub $51
        cp 9
        ret nc
        di                          ; the key held is new again: queue it, but
        ld a, (kb_head)             ; no more than one
        ld hl, kb_tail
        cp (hl)
        jr nz, .x
        ld a, (kb_last)
        cp $FF
        jr z, .x
        push af
        call kb_is_down
        pop bc
        ld a, b
        call nz, kb_queue_index
.x:     ei
        ret
.dp:    ld a, l
        cp $87
        ret nz
        ld a, e
        ld (inkchr), a
        ret
