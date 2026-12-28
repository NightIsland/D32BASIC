; ===========================================================================
; Settings: the settings screen (the GRAPH key) and D32BASIC.CFG.
;
; D32BASIC.CFG lives in the folder D32BASIC.NEX was started from. It is plain
; text, one setting a line, so it can be edited on a PC too:
;
;   FOLDER=D:/DRAGON/       the folder for programs and data files, on any drive
;                           (empty: the start-up folder)
;   UNSUPPORTED=ERROR       or IGNORE: skip unsupported statements
;   SPEED=28                CPU speed in MHz: 3.5, 7, 14 or 28
;   MOUSE=NO                or RIGHT or LEFT: the mouse is that joystick too
;   MOUSESPEED=5            1 (slow) to 9 (fast)
;   DEADZONE=NO             or SMALL or LARGE: the centre of the mouse's joystick
;
; The folder is made the esxDOS current folder, so every file command
; (SAVE, LOAD, DIR, OPEN ...) uses it with no change of its own.
; ===========================================================================

M_GETSETDRV     EQU $89
F_GETCWD        EQU $A8
F_CHDIR         EQU $A9

; At start-up: remember the start-up folder, read the settings, apply them.
set_init:
        xor a
        ld (setign), a
        ld (msjoy), a
        ld (msdead), a
        ld (setfld), a
        ld (startdir), a
        ld a, 3
        ld (setspd), a
        ld a, 5
        ld (msspd), a
        ld a, '*'
        ld ix, startdir
        ld l, F_GETCWD
        call dos_call
        jr nc, .cfg
        xor a                           ; not known: stay where we are
        ld (startdir), a
.cfg:   xor a                           ; and the start-up drive
        ld l, M_GETSETDRV
        call dos_call
        jr nc, .drv
        ld a, 2 << 3                    ; not known: C:
.drv:   ld (startdrv), a
        call cfgread
        call msset
        jp setapply

; Read D32BASIC.CFG from the current (start-up) folder, if it is there.
cfgread:
        ld a, '*'
        ld ix, cfgnam
        ld b, FA_READ
        ld l, F_OPEN
        call dos_call
        ret c                           ; no file: the defaults
        push af
        ld ix, cfgbuf
        ld bc, 255
        ld l, F_READ
        call dos_call
        jr nc, .got
        ld bc, 0
.got:   pop af
        push bc
        ld l, F_CLOSE
        call dos_call
        pop bc
        ld hl, cfgbuf                   ; end the text, and each line, with 0
        add hl, bc
        ld (hl), 0
        ld hl, cfgbuf
.term:  ld a, (hl)
        or a
        jr z, .parse
        cp 13
        jr z, .z
        cp 10
        jr nz, .nx
.z:     ld (hl), 0
.nx:    inc hl
        jr .term
.parse: ld hl, cfgbuf
        add hl, bc
        ex de, hl                       ; DE = the end of the text
        ld hl, cfgbuf
.line:  push de
        or a
        push hl
        sbc hl, de
        pop hl
        jr nc, .endp
        call setkey
.skip:  ld a, (hl)                      ; on to the next line
        inc hl
        or a
        jr nz, .skip
        pop de
        jr .line
.endp:  pop de
        ret

; One line at HL: act on it if it is a setting. Preserves HL.
setkey: push hl
        ld de, k_folder
        call kmatch
        jr nz, .ign
        ld de, setfld
        ld b, 63
.cp:    ld a, (hl)
        or a
        jr z, .cpe
        ld (de), a
        inc hl
        inc de
        djnz .cp
.cpe:   xor a
        ld (de), a
        jp .done
.ign:   pop hl
        push hl
        ld de, k_unsup
        call kmatch
        jr nz, .spd
        ld a, (hl)
        and $DF
        cp 'I'
        ld a, 0
        jr nz, .setig
        inc a
.setig: ld (setign), a
        jr .done
.spd:   pop hl
        push hl
        ld de, k_speed
        call kmatch
        jr nz, .mou
        ld a, (hl)
        ld b, 3
        cp '2'                          ; 28
        jr z, .sets
        dec b
        cp '1'                          ; 14
        jr z, .sets
        dec b
        cp '7'
        jr z, .sets
        dec b
        cp '3'                          ; 3.5
        jr nz, .done
.sets:  ld a, b
        ld (setspd), a
        jr .done
.mou:   pop hl
        push hl
        ld de, k_mouse
        call kmatch
        jr nz, .msp
        ld a, (hl)
        and $DF
        ld b, 1
        cp 'R'
        jr z, .setm
        inc b
        cp 'L'
        jr z, .setm
        ld b, 0
.setm:  ld a, b
        ld (msjoy), a
        jr .done
.msp:   pop hl
        push hl
        ld de, k_mspd
        call kmatch
        jr nz, .dead
        ld a, (hl)
        sub '1'
        cp 9
        jr nc, .done
        inc a
        ld (msspd), a
        jr .done
.dead:  pop hl
        push hl
        ld de, k_dead
        call kmatch
        jr nz, .done
        ld a, (hl)
        and $DF
        ld b, 1
        cp 'S'
        jr z, .setd
        inc b
        cp 'L'
        jr z, .setd
        ld b, 0
.setd:  ld a, b
        ld (msdead), a
.done:  pop hl
        ret

; Does the text at HL start with the key at DE (either case)? Z if so,
; with HL just past it.
kmatch: ld a, (de)
        or a
        ret z
        ld c, a
        ld a, (hl)
        cp 'a'
        jr c, .uc
        cp 'z' + 1
        jr nc, .uc
        and $DF
.uc:    cp c
        ret nz
        inc hl
        inc de
        jr kmatch

; Use the mouse's speed and dead zone, and put its joystick in the centre.
msset:  ld a, (msspd)
        ld hl, .facs - 1
        add hl, a
        ld a, (hl)
        ld (msfac), a
        ld a, (msdead)
        ld hl, .zones
        add hl, a
        ld a, (hl)
        ld hl, 255
        di
        ld (msdz), a
        add hl, a
        ld (ms_jx + 2), hl
        ld (ms_jy + 2), hl
        call mscent
        ei
        ret
.facs:  db 2, 3, 4, 6, 8, 12, 16, 24, 32    ; eighths: a quarter to four times
.zones: db 0, 24, 64

; Apply the settings: CPU speed, unsupported statements (read where they
; are met) and the folder. Carry set if the folder could not be entered.
setapply:
        ld a, (setspd)
        nextreg $07, a
        call fdrive
        ret c                           ; no such drive
        ld ix, setfld
        ld a, (ix)
        or a
        jr nz, .cd
        ld ix, startdir
        ld a, (ix)
        or a
        ret z                           ; start-up folder not known
.cd:    ld a, '*'
        ld l, F_CHDIR
        jp dos_call

; Make the files folder's drive the current one: the drive it names
; ("D:/GAMES"), or the start-up drive. F_CHDIR to another drive changes that
; drive's folder but not which drive is current, and every file command uses
; the current drive. Carry set if there is no such drive.
fdrive: ld hl, (setfld)                 ; L = the first character, H = the second
        ld a, l
        or a
        jr z, sethome
        ld a, h
        cp ':'
        jr nz, sethome
        ld a, l
        and $DF
        sub 'A'
        cp 16                           ; drives A to P
        ccf
        ret c
        add a, a                        ; the letter goes in bits 7-3
        add a, a
        add a, a
        jr setdrv
sethome:
        ld a, (startdrv)
setdrv: or 1                            ; bit 0: set, not get
        ld l, M_GETSETDRV
        jp dos_call

; Write D32BASIC.CFG in the start-up folder. Carry set on an error.
cfgwrite:
        call sethome                    ; an error leaves the drive as it is
        ld a, (startdir)
        or a
        jr z, .here
        ld a, '*'
        ld ix, startdir
        ld l, F_CHDIR
        call dos_call
        ret c
.here:  ld de, cfgbuf                   ; build the text
        ld hl, k_folder
        call setcpy
        ld hl, setfld
        call setcpy
        call setnl
        ld hl, k_unsup
        call setcpy
        call unsnam
        call setcpy
        call setnl
        ld hl, k_speed
        call setcpy
        call spdnam
        call setcpy
        call setnl
        ld hl, k_mouse
        call setcpy
        call mounam
        call setcpy
        call setnl
        ld hl, k_mspd
        call setcpy
        ld a, (msspd)
        add a, '0'
        ld (de), a
        inc de
        call setnl
        ld hl, k_dead
        call setcpy
        call deanam
        call setcpy
        call setnl
        push de
        ld a, '*'
        ld ix, cfgnam
        ld b, FA_WRITE | FA_CREATE_AL
        ld l, F_OPEN
        call dos_call
        pop de
        jr c, .back
        push af
        ex de, hl                       ; the length
        ld de, cfgbuf
        or a
        sbc hl, de
        ld b, h
        ld c, l
        ld ix, cfgbuf
        ld l, F_WRITE
        call dos_call
        pop bc                          ; B = the handle
        push af                         ; the write's carry
        ld a, b
        ld l, F_CLOSE
        call dos_call
        pop af
.back:  push af                         ; back to the files folder
        call setapply
        pop af
        ret

setcpy: ld a, (hl)
        or a
        ret z
        ld (de), a
        inc hl
        inc de
        jr setcpy
setnl:  ld a, 13
        ld (de), a
        inc de
        ld a, 10
        ld (de), a
        inc de
        ret

; HL = the name of the unsupported-statements setting.
unsnam: ld hl, m_error
        ld a, (setign)
        or a
        ret z
        ld hl, m_ignore
        ret
; HL = which joystick the mouse is, as text.
mounam: ld a, (msjoy)
        add a, 4
        jr setnam
; HL = the dead zone, as text.
deanam: ld a, (msdead)
        add a, 7
        jr setnam
; HL = the CPU speed, as text.
spdnam: ld a, (setspd)
setnam: add a, a
        ld l, a
        ld h, 0
        push de
        ld de, spdtab
        add hl, de
        pop de
        ld a, (hl)
        inc hl
        ld h, (hl)
        ld l, a
        ret

k_folder: db "FOLDER=", 0
k_unsup:  db "UNSUPPORTED=", 0
k_speed:  db "SPEED=", 0
k_mouse:  db "MOUSE=", 0
k_mspd:   db "MOUSESPEED=", 0
k_dead:   db "DEADZONE=", 0
m_error:  db "ERROR", 0
m_ignore: db "IGNORE", 0
spdtab:   dw m_s0, m_s1, m_s2, m_s3, m_m0, m_m1, m_m2
          dw m_m0, m_d1, m_d2
m_s0:     db "3.5", 0
m_s1:     db "7", 0
m_s2:     db "14", 0
m_s3:     db "28", 0
m_m0:     db "NO", 0
m_m1:     db "RIGHT", 0
m_m2:     db "LEFT", 0
m_d1:     db "SMALL", 0
m_d2:     db "LARGE", 0

; ---- the settings screen -----------------------------------------------------
; GRAPH opens it at any time (POLCAT sees KEY_SETUP): at the OK prompt,
; while typing, or while a program runs. The text screen, cursor and
; display are saved and put back afterwards, so a program carries on as if
; nothing happened.
setovl:
        ld a, (insetup)
        or a
        ret nz                          ; already open
        inc a
        ld (insetup), a
        push bc
        push de
        push hl
        push ix
        ld hl, SCRADR                   ; save the text screen
        ld de, scrsav
        ld bc, 512
        ldir
        ld hl, (curadr)
        push hl
        ld a, (devpos)
        ld h, a
        ld a, (devnum)
        ld l, a
        push hl
        ld a, (filein)
        ld h, a
        ld a, (inkchr)
        ld l, a
        push hl
        ld a, (dspon)
        ld b, a
        ld a, (piacss)
        ld c, a
        push bc
        ld a, (wwid)
        push af
        xor a
        ld (wwid), a                    ; the 32x16 one
        ld (devnum), a                  ; the screen and keyboard
        ld (filein), a
        call samalp                     ; show the text screen
        call grnchr
        FAR layoff                      ; with no sprites or tiles over it
        call setscr
        pop af
        ld (wwid), a
        pop bc                          ; B = display on, C = colour set
        push bc
        ld hl, scrsav                   ; put the screen back
        ld de, SCRADR
        ld bc, 512
        ldir
        pop bc
        ld a, c
        ld (piacss), a
        xor a
        ld (l2_scroll), a
        nextreg $17, a
        ld a, b
        ld (dspon), a
        or a
        jr z, .txt
        FAR grall
        jr .rest
.txt:   call txtcol
        call render_all
.rest:  FAR laycfg                      ; and those back
        pop hl
        ld a, l
        ld (inkchr), a
        ld a, h
        ld (filein), a
        pop hl
        ld a, l
        ld (devnum), a
        ld a, h
        ld (devpos), a
        pop hl
        ld (curadr), hl
        pop ix
        pop hl
        pop de
        pop bc
        xor a
        ld (insetup), a
        ret

; The screen itself: show the settings, act on keys until ENTER or BREAK.
setscr: call smpoff                      ; (SMPBUF is CFGBUF)
        call grnchr
        ld hl, m_title
        call strout
        ld hl, setfld
        ld a, (hl)
        or a
        jr nz, .f
        ld hl, m_start
.f:     call strout
        ld hl, m_unsup
        call strout
        call unsnam
        call strout
        ld hl, m_speed
        call strout
        call spdnam
        call strout
        ld hl, m_mhz
        call strout
        call mounam
        call strout
        ld hl, m_mspd
        call strout
        ld a, (msspd)
        add a, '0'
        call chrout
        ld hl, m_dead
        call strout
        call deanam
        call strout
        ld hl, m_keys
        call strout
.key:   call setkin
        cp '1'
        jr z, .fold
        cp '2'
        jr z, .unsup
        cp '3'
        jr z, .speed
        cp '4'
        jr z, .mouse
        cp '5'
        jr z, .mspd
        cp '6'
        jr z, .dead
        cp 13
        jr z, .save
        cp 3
        jr nz, .key
        ret
.unsup: ld hl, setign
        ld a, (hl)
        xor 1
        ld (hl), a
        jp setscr
.speed: ld hl, setspd
        dec (hl)
        ld a, (hl)
        and 3
        ld (hl), a
        nextreg $07, a
        jp setscr
.mouse: ld hl, msjoy
        inc (hl)
        ld a, (hl)
        cp 3
        jp nz, setscr
        ld (hl), 0
        jp setscr
.mspd:  ld hl, msspd
        ld a, (hl)
        inc (hl)
        cp 9
        jr nz, .mset
        ld (hl), 1
.mset:  call msset
        jp setscr
.dead:  ld hl, msdead
        ld a, (hl)
        inc (hl)
        cp 2
        jr nz, .mset
        ld (hl), 0
        jr .mset
.save:  call cfgwrite
        ret nc
        ld hl, m_nosave
        jr .msg
.fold:  ld hl, m_ask
        call strout
        ld hl, setfld                   ; keep the old one
        ld de, setold
        ld bc, 64
        ldir
        call setlin                     ; the new one into SETFLD
        jp c, setscr                    ; BREAK: no change
        call setapply
        jp nc, setscr
        ld hl, setold                   ; not there: back to the old one
        ld de, setfld
        ld bc, 64
        ldir
        call setapply
        ld hl, m_nofold
.msg:   call strout
        call setkin
        jp setscr

; A key for the settings screen (waits, cursor blinking).
setkin: call keyinp
        and $7F
        ret

; Read a line of up to 63 characters into SETFLD. Carry set on BREAK.
; (Not INLIN: BUF may hold the line being typed, or running.)
setlin: ld hl, setfld
        ld b, 0
.k:     call setkin
        cp 3
        scf
        ret z
        cp 13
        jr z, .end
        cp 8
        jr nz, .ch
        ld a, b
        or a
        jr z, .k
        dec hl
        dec b
        ld a, 8
        call chrout
        jr .k
.ch:    cp ' '
        jr c, .k
        ld c, a
        ld a, b
        cp 63
        jr nc, .k
        ld a, c
        ld (hl), a
        inc hl
        inc b
        call chrout
        jr .k
.end:   ld (hl), 0
        call crdo
        or a
        ret

m_title:  db "D32BASIC SETTINGS", 13, 13
          db "1 FILES FOLDER:", 13, "  ", 0
m_start:  db "(START-UP FOLDER)", 0
m_unsup:  db 13, 13, "2 UNSUPPORTED COMMANDS: ", 0
m_speed:  db 13, "3 CPU SPEED: ", 0
m_mhz:    db " MHZ", 13, "4 MOUSE AS JOYSTICK: ", 0
m_mspd:   db 13, "5 MOUSE SPEED (1 TO 9): ", 0
m_dead:   db 13, "6 MOUSE DEAD ZONE: ", 0
m_keys:   db 13, 13, "PRESS 1 TO 6 TO CHANGE.", 13
          db "ENTER SAVES THE SETTINGS,", 13
          db "BREAK LEAVES WITHOUT SAVING.", 13, 0
m_ask:    db 13, "NEW FOLDER (EMPTY FOR THE", 13
          db "START-UP FOLDER)?", 13, 0
m_nofold: db 13, "?NE ERROR: NO SUCH FOLDER", 13
          db "PRESS A KEY", 0
m_nosave: db 13, "?IO ERROR: COULD NOT SAVE", 13
          db "D32BASIC.CFG. PRESS A KEY", 0

; Buffers. CFGNAM and CFGBUF are in rt_esxdos.asm, where esxDOS can see them.
scrsav:   ds 512                        ; the text screen under the settings
setold:   ds 64
insetup:  db 0
startdrv: db 2 << 3                     ; the start-up drive, as M_GETSETDRV gives it
