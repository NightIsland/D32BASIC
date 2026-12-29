; System variables, buffers and the text screen, all in slot 2 (from $4000).
; The names follow the Dragon's own where there is an equivalent, so the
; ROM documentation can be read alongside this code. Multi-byte values that
; BASIC programs can see (line numbers, links, floats, string descriptors)
; are big-endian, as on the 6809. Pointers private to the interpreter are
; little-endian Z80 words.

; ---- constants -----------------------------------------------------------
PG_MAX          EQU 224 - 68        ; pages in the pool at most (bas_prog.asm)
PGU_PROG        EQU 1               ; PGUSED: holds program text,
PGU_STR         EQU 2               ; strings,
PGU_ARY         EQU 3               ; the values of an array (bas_bank.asm)
PGU_SCR         EQU 4               ; a PMODE 5 to 7 screen, 3 or 4 (ext_blit.asm)
PGU_SMP         EQU 6               ; a sampled sound (ext_zxsample.asm)
PGU_CMP         EQU 5               ; converted lines and their table (bas_comp.asm)
ARY_PG          EQU 1638            ; values in a page
BUFLEN          EQU 250             ; line input buffer size
NUMLEV          EQU 29              ; stack levels REASON keeps free
NUMTMP          EQU 8               ; string temporaries
STRSIZ          EQU 5               ; bytes per string descriptor
STRSPC          EQU 200             ; default string space
FBUFLN          EQU 16              ; number output buffer

; A PLAY voice record. Its first VR_SWP bytes are copied to and from
; PSTLEN..DOTFLG while that voice's string is read.
VR_LEN          EQU 0               ; pstlen
VR_PTR          EQU 1               ; pstptr
VR_PG           EQU 3               ; pstpg
VR_VOL          EQU 4               ; volume, octave, lnote, dotflg
VR_SWP          EQU 8
VR_CNT          EQU 8               ; the note's count, 255 or more
VR_DEC          EQU 10              ; taken off the count each frame
VR_ST           EQU 12              ; 0 finished, 1 read on, 2 sounding
VR_XSP          EQU 13              ; X nesting depth
VR_XST          EQU 14              ; X stack: length, pointer, page per level
KDMAX           EQU 12              ; keys KDLIST finds at once
MSMID           EQU 126             ; the mouse joystick's centre: 126 / 4 = 31
XMAX            EQU 8               ; X levels per voice
VRSIZ           EQU VR_XST + 4 * XMAX

        MMU 2 3, 10, $4000          ; bank 5 at $4000-$7FFF

; ---- text screen: 32x16 cells laid out like Dragon video RAM -------------
SCRADR:         ds 512
SCREND          EQU SCRADR + 512

; ---- hardware / runtime state --------------------------------------------
curadr:         dw 0                ; cursor address in SCRADR
l2_scroll:      db 0                ; Layer 2 Y offset (multiple of 12)
l2cur:          db 0                ; Layer 2 picture written to: bank 9 or 19
s3page:         dw PG_GRAPH         ; the code page in slot 3 (low byte; rt_page.asm)
faradr:         dw 0                ; FAR: the routine being called
cblcnt:         db 0                ; cursor blink counter
allock:         db 0                ; alpha lock: nonzero = upper case
ticker:         dw 0                ; 50 Hz tick counter (TIMER)
frames:         db 0                ; frame counter for blink
kb_state:       ds 8                ; last matrix state, one byte per half-row
kb_buf:         ds 16               ; key ring buffer
kb_head:        db 0
kb_tail:        db 0
kb_last:        db 0                ; key held, for auto-repeat
kb_rpt:         db 0                ; repeat countdown
kb_ext:         ds 2                ; NextREG $B0/$B1 last seen
ms_x:           db 0                ; the mouse (MSSCAN): its x counter last seen,
ms_jx:          dw 0, 255           ; x as a joystick's (0-255 and MSDZ), its limit,
ms_px:          dw 0, 0             ; x in points and its limit
ms_y:           db 0                ; the same for y
ms_jy:          dw 0, 255
ms_py:          dw 0, 0
ms_xr:          db 0                ; eighths of a step left over, x and y
ms_yr:          db 0
msjoy:          db 0                ; SETUP: the mouse is a joystick too: 1 the
                                    ; right one, 2 the left one
msspd:          db 5                ; SETUP: the mouse's speed, 1 to 9
msfac:          db 8                ; and what that is, in eighths
msdead:         db 0                ; SETUP: the dead zone, 0 to 2
msdz:           db 0                ; and how wide it is, in MS_JX's units
kdlst:          ds KDMAX + 1        ; KDLIST: the keys that are down
kdrol:          ds 9                ; KDROLL: them as a Dragon's PEEK(337) to (345)
inkchr:         db 0                ; key saved by BREAK check for INKEY$
at_ptr:         dw 0                ; TESTMODE: next AUTOTYPE byte
at_end:         dw 0                ; TESTMODE: end of AUTOTYPE data
dbg_on:         db 0                ; TESTMODE: echo screen output once input starts
rc_y:           db 0                ; renderer scratch
rc_x:           db 0
rc_n:           db 0                ; l2span: cells to fill
rc_pat:         ds 12

; ---- interpreter state ---------------------------------------------------
txtptr:         dw 0                ; CHRGET pointer
curlin:         dw 0                ; current line number ($FFFF = direct)
oldlin:         dw 0                ; line for CONT
oldtxt:         dw 0                ; text pointer for CONT
datlin:         dw 0                ; line of current DATA
datptr:         dw 0                ; READ pointer
txpage:         db 0                ; the program page in slot 4 (bas_prog.asm)
prgfst:         db 0                ; the program's first page
datpg:          db 0                ; DATPTR's page
oldpg:          db 0                ; OLDTXT's page
inppg:          db 0                ; READ: the data's page
varpg:          db 0                ; READ: the statement's page
vardrg:         dw 0                ; VARTAB's address on a Dragon (PEEK, VARPTR)
vppg:           db 0                ; the page of the string last given to VARPTR
strad:          dw 0                ; FRETMP: where the text really is,
strpg:          db 0                ; and its page (0: always mapped)
bncsel:         db 0                ; STRMAP: the buffer used last
                db 0                ; (HPNEED reads PGCNT as a high byte)
pgcnt:          db 0                ; pages in the pool
hpfst:          db 0                ; the strings' first page, 0: not in pages
hpcur:          db 0                ; the page new strings go to
hpptr:          dw 0                ; and the place
hpsrc:          db 0                ; HPGC: the page being read,
hpnxt:          db 0                ; the next one,
hpend:          dw 0                ; and where its strings end
elpg:           db 0                ; PTRGET: the value's page (0: always mapped)
forpg:          db 0                ; FORPNT's page
arypl:          dw 0                ; GET/PUT: the array's list of pages, or 0
arylft:         ds 3                ; and the bytes left in it (24 bits)
vartab:         dw 0                ; start of simple variables
arytab:         dw 0                ; start of arrays
strend:         dw 0                ; end of arrays / start of free
fretop:         dw 0                ; bottom of used string space
memsiz:         dw 0                ; top of string space
endmem:         dw 0                ; top of usable RAM
stktop:         dw 0                ; top of the stack (bottom of strings)
frespc:         dw 0                ; new string pointer
temppt:         dw 0                ; next free string temporary
lastpt:         dw 0                ; last used string temporary
tempst:         ds STRSIZ * NUMTMP  ; string temporaries
tempend:
linnum:         dw 0                ; line number from LINGET
lowtr:          dw 0                ; block move scratch
lowds:          dw 0
hightr:         dw 0
highds:         dw 0
lstptr:         dw 0                ; LIST pointer
lstpg:          db 0                ; and its page
varnam:         dw 0                ; variable name being looked up
varpnt:         dw 0                ; pointer to variable value
forpnt:         dw 0                ; pointer to FOR/LET variable
fnpnt:          dw 0                ; DEF FN scratch
tmpptr:         dw 0                ; general scratch pointer
tmpptr2:        dw 0
stktmp:         dw 0
valtyp:         db 0                ; 0 = numeric, $FF = string
dimflg:         db 0                ; nonzero while DIMming
subflg:         db 0                ; nonzero to forbid subscripts
inpflg:         db 0                ; nonzero for READ, zero for INPUT
count:          db 0
trmchr:         db 0
charac:         db 0
endchr:         db 0
invnam:         db 0
indata:         db 0
funflg:         db 0
toknum:         db 0
relflg:         db 0
trcflg:         db 0                ; bit 7: TRON, bit 0: there are converted lines
oprflag:        db 0
devnum:         db 0                ; 0 = screen/keyboard
devpos:         db 0
devwid:         db 0
devlcf:         db 0
devcfw:         db 0
spcio:          db 0
eofflg:         db 0
filein:         db 0                ; nonzero: MAIN reads the open file; 2: it has
                                    ; stored a line of it
insnum:         dw 0                ; INSLN: the last line put in, or $FFFF,
insad:          dw 0                ; its address
inspg:          db 0                ; and page
ldrun:          db 0                ; nonzero: RUN once the load ends
ldmark:         db 0                ; the marker while a program loads (LDOPEN),
ldmtim:         db 0                ; and FRAMES when it last changed
dosfh:          db 0                ; esxDOS handle of the open file, $FF = none
fmode:          db 0                ; data file: 0 closed, 1 input, 2 output
dbufp:          dw 0                ; next byte in DOSBUF
dbufn:          dw 0                ; bytes left in DOSBUF (reading)
fname:          ds 64               ; file name for esxDOS, zero-terminated
fname2:         ds 64               ; RENAME's new name
setfld:         ds 64               ; SETUP: the files folder ("" = start-up)
setign:         db 0                ; SETUP: 1 = skip unsupported statements
setspd:         db 3                ; SETUP: NextREG 7 CPU speed (3 = 28 MHz)
startdir:       ds 128              ; the start-up folder (F_GETCWD)
brkflg:         db 0                ; bit 7: print BREAK
ifcnt:          db 0                ; IFs skipped looking for ELSE
errnum:         db 0                ; error code being reported
errcod:         db 0                ; ERR
errlin:         dw 0                ; ERL
traplin:        dw 0                ; ERROR GOTO line (0 = off)
autofl:         db 0                ; AUTO on
autonx:         dw 0                ; AUTO: next line number
autoinc:        dw 0                ; AUTO: step
walkfn:         dw 0                ; STRWLK: the routine for each string
chnlin:         dw 0                ; CHAIN: the line to start at
chnneed:        dw 0                ; CHAIN: bytes of strings to copy
cpdst:          db 0                ; COPY: the new file's handle
txtbeg:         dw 0                ; start of the current statement
txtbpg:         db 0                ; its page
ldbad:          db 0                ; nonzero: a program is half loaded
linst:          dw 0                ; LOAD, RENUM: the line being changed
opmask:         db 0                ; FRMEVL: relations seen (> 1, = 2, < 4)
opptr:          dw 0                ; FRMEVL: operator that ended an operand
domask:         db 0                ; relations being tested
relstr:         db 0                ; nonzero: comparing strings
evalflg:        db 0                ; nonzero: PTRGET called from EVAL
curtol:         dw 0                ; array size / offset accumulator
arypnt:         dw 0                ; array being built or scanned
indice:         dw 0                ; current array index
integr2:        dw 0                ; AND/OR left operand
dsctmp:         ds 5                ; descriptor being built
dscpnt:         dw 0                ; descriptor being worked on
strng1:         dw 0
strng2:         dw 0
grbpnt:         dw 0                ; garbage collection: best descriptor
grbtop:         dw 0                ; garbage collection: its address
garbfl:         db 0                ; nonzero once collected for this request
inpptr:         dw 0                ; INPUT/READ data pointer
vartxt:         dw 0                ; INPUT/READ variable list pointer
usdptr:         dw 0                ; PRINT USING: format string descriptor
usflg:          db 0                ; PRINT USING: a value was printed
pumask:         db 0                ; PRINT USING: field flags
fldwid:         db 0                ; PRINT USING: field width / leading digits
dpwid:          db 0                ; PRINT USING: point and fraction digits
usscnt:         db 0                ; PRINT USING: format characters left
tempx1:         dw 0
fdecpt:         dw 0                ; PRINT USING: where the point went
comcnt:         db 0                ; PRINT USING: digits to the next comma
puptr:          dw 0                ; PRINT USING: output pointer
rennew:         dw 0                ; RENUM: first new number
reninc:         dw 0                ; RENUM: step
renfst:         dw 0                ; RENUM: first old line to renumber
rfirst:         dw 0                ; RENUM: its number ($FFFF: none)
rencur:         dw 0                ; RENUM: line being scanned
renst:          dw 0                ; RENUM: reference text start
renend:         dw 0                ; RENUM: reference text end
rbuf:           ds 6                ; RENUM: new reference text

; ---- floating point accumulators -----------------------------------------
facexp:         db 0                ; FAC: exponent, 4 mantissa bytes, sign
facho:          db 0
facmoh:         db 0
facmo:          db 0
faclo:          db 0
facsgn:         db 0
sgnflg:         db 0
facov:          db 0                ; FAC overflow (rounding) byte
argexp:         db 0                ; ARG, same layout
argho:          db 0
argmoh:         db 0
argmo:          db 0
arglo:          db 0
argsgn:         db 0
arisgn:         db 0                ; sign of FAC*ARG
resho:          db 0                ; multiply/divide result
resmoh:         db 0
resmo:          db 0
reslo:          db 0
resov:          db 0                ; FDIV stores a fifth byte here
bits:           db 0                ; fill byte for shifts
deccnt:         db 0
dptflg:         db 0
tenexp:         db 0
expsgn:         db 0
integr:         db 0
degree:         db 0                ; polynomial evaluation
polypt:         dw 0
tansgn:         db 0
sinqd:          db 0
fbufpt:         dw 0
tempf1:         ds 5
tempf2:         ds 5
tempf3:         ds 5
rndx:           ds 5                ; RND seed (packed float)
rndtmp:         ds 4

; ---- graphics (Dragon names) ----------------------------------------------
scrbas:         db 0                ; page of graphics page 1
scbase:         dw 0                ; start of the current PMODE page
sctop:          dw 0                ; end of it
grtop:          db 0                ; page after the last PCLEARed one
scwid:          db 0                ; bytes a row: 16 or 32
scmode:         db 0                ; PMODE 0-7
forclr:         db 0                ; foreground colour (0-3)
bakclr:         db 0                ; background colour
actclr:         db 0                ; colour being drawn
actcle:         db 0                ; it, repeated through a byte
setflg:         db 0                ; 1 PSET, 0 PRESET
sccss:          db 0                ; colour set chosen: 0 or 8
piacss:         db 0                ; colour set on show
xstore:         dw 0                ; coordinates, little-endian
ystore:         dw 0
x2stor:         dw 0
y2stor:         dw 0
lsavex:         dw 0                ; end of the last LINE
lsavey:         dw 0
pntchf:         db 0                ; PAINT: something changed
dspon:          db 0                ; nonzero: graphics on show
dspbase:        dw 0                ; the page on show, from SCREEN
dsptop:         dw 0
dspmode:        db 0
txtcl:          dw 0                ; text colours: light, dark
grpat:          ds 16               ; renderer: one byte's pixels
ln_ydec:        db 0                ; LINE: steps and counts
ln_xdec:        db 0
ln_major:       db 0
ln_minor:       db 0
ln_dy:          dw 0
ln_cnt:         dw 0
ln_maj:         dw 0
ln_min:         dw 0
ln_acc:         dw 0
xmax:           dw 0                ; the last point in this mode
ymax:           dw 0
pntclr:         db 0                ; PAINT: border colour byte
pdirct:         db 0                ; PAINT: scan direction
pcount:         dw 0
pcnt2:          dw 0
pntstk:         dw 0
pnttmp:         dw 0
scdir:          db 0
sccnt:          dw 0
cntrx:          dw 0                ; CIRCLE
cntry:          dw 0
radius:         dw 0                ; (RADIUS and ASPECT together)
aspect:         dw 0
cstrfl:         db 0
cendps:         dw 0
cqpos:          dw 0
gtptfl:         db 0                ; GET/PUT
ggrpfl:         db 0
aryidx:         dw 0
aryfin:         dw 0
putac0:         db 0
putac1:         db 0
drwfl1:         db 0                ; DRAW: N and B
drwfl2:         db 0
drwang:         db 0
drwscl:         db 0
pstlen:         db 0                ; DRAW/PLAY string being read
pstptr:         dw 0
pstpg:          db 0                ; its page (0: always mapped)
volume:         db 0                ; PLAY: V 0-31 (this block, from
octave:         db 0                ; O, less one    pstlen, is one voice's
lnote:          db 0                ; L              state: see rt_sound.asm)
dotflg:         db 0                ; dots after L
tempo:          db 0                ; T (shared by all three voices)
plynv:          db 0                ; PLAY: voices in this PLAY (1-3)
plyvn:          db 0                ; the voice being read (0-2)
plyvp:          dw 0                ; its record
plyact:         db 0                ; nonzero while a PLAY runs
plydsc:         ds 6                ; the string descriptors, while evaluating
plyvr:          ds 3 * VRSIZ        ; the voice records
potval:         ds 4                ; JOYSTK values (right x, y, left x, y)
edtlen:         db 0                ; EDIT: the line length
edtlst:         db 0                ; EDIT: list the line first

; ---- buffers -------------------------------------------------------------
nzlink:         db 1                ; nonzero, so CHEAD sees a link
buflnm:         dw 0                ; line number goes here before BUF
bufmin:         db 0                ; INPUT stores a comma here
BUF:            ds BUFLEN + 2
fbuffr:         ds 40               ; number formatting
strbnc:         ds 2 * 256          ; STRMAP: text from other pages
strbuf:         ds 255              ; a new string on its way to the heap
pgused:         ds PG_MAX           ; the pool of pages: what each is used for

; ---- DragonDOS random-access files (FREAD, FWRITE, ...) --------------------
RFMAX           EQU 10              ; files with a read pointer at once
RFSIZ           EQU 68              ; an entry: the name (64), the pointer (4)
rftab:          ds RFMAX * RFSIZ    ; a name starting with 0: a free entry
rfent:          dw 0                ; the entry in use
rfh:            db 0                ; the esxDOS handle while a file is open
rfopn:          db 0                ; 1 while it is open
rfpos:          ds 4                ; where this FREAD/FWRITE starts
rffrom:         db 0                ; 1 if FROM was given
rffor:          dw 0                ; FOR length (0: none)
rfcnt:          dw 0                ; bytes read or written so far
rfbase:         dw 0                ; RFCNT when the current line began
rbn:            dw 0                ; bytes left in RFBUF
rbp:            dw 0                ; the next byte in RFBUF
rfstat:         ds 11               ; F_FSTAT's result
rfbuf:          ds 256
                db 0                ; (FREAD starts with "nothing read")
rlbuf:          ds BUFLEN + 2       ; FREAD's line (BUF may hold the command)

; ---- Next extensions: PMODE 5, 6 and 7 (ext_pmode5.asm) ------------------
p5page:         db 0                ; the screen drawn on: 0 to 3
p5draw:         db 0                ; its first 8K page
dsp5pg:         db 0                ; the one SCREEN 1 shows, first page
p5shwn:         db 0                ; the one Layer 2 shows now (0: none)
l2geo:          db 0                ; the size on show: 0 256x192, 1 320x256,
                                    ; 2 640x256 (L2SIZE)
spgeo:          db 0                ; the size the sprites were placed for
p5cols:         dw 0                ; GET/PUT: points a row (a column in
p5rows:         dw 0                ; PMODE 6 and 7), and rows (columns)
p5tab:          db P5PAGE1, P5PAGE2, 0, 0 ; the first page of each PMODE 5 screen,
                db P6PAGE1, P6PAGE2, 0, 0 ; and PMODE 6 and 7 one (0: none yet)

; ---- copying (ext_blit.asm) ------------------------------------------------
ddma:           db 0                ; nonzero: the DMA is a zxnDDMA
prbto:          db 0                ; (for finding out)
blsp:           db 0                ; BLIT: from the screen at this page,
blsl:           dw 0                ; this line of 256 bytes,
blsm:           db 0                ; and this byte of it
bldp:           db 0                ; to here
bldl:           dw 0
bldm:           db 0
bln:            dw 0                ; lines
blm:            dw 0                ; bytes a line, 1-256
blflg:          db 0                ; 4: leave out byte BLKEY; 8: fill with it
blkey:          db 0
blband:         db 0                ; lines at a time
blup:           db 0                ; nonzero: from the last line to the first
blbuf:          db 0                ; nonzero: by way of STRBNC
cprect:         ds 8                ; ZXCOPY: x1, y1, x2, y2
cpdx:           dw 0                ; and where to
cpdy:           dw 0
cplim:          dw 0                ; the first point off the edge

; ---- text on graphics screens (ext_print.asm) -------------------------------
zpx:            dw 0                ; where the letter goes, in the mode's points
zpy:            dw 0
zpym:           db 0                ; the last y there is
zpfg:           db 0                ; its colour, as ACTCLR
zpbg:           db 0                ; and the colour behind it
zpopq:          db 0                ; nonzero: there is one
zppat:          ds 8                ; GLY8: a letter's rows

; ---- wide text (ext_width.asm) ----------------------------------------------
wwid:           db 0                ; ZXWIDTH: 40 or 80, or 0 for the 32x16 screen
wrow:           db 0                ; the cursor on the wide screen
wcol:           db 0
wfok:           db 0                ; nonzero once its letters are drawn
tilepg:         db PG_TILES         ; the page the tiles are in; the wide text is
                                    ; in the other of PG_TILES and PG_TILES2

; ---- tiles, scrolling and the Copper (ext_tile.asm, ext_copper.asm) --------
tilon:          db 0                ; nonzero: the tiles show
tilord:         db 0                ; ZXTILE ON's order
psx:            dw 0                ; the picture's scrolling, x and y
psy:            dw 0
tsx:            dw 0                ; the tiles'
tsy:            dw 0
copn:           dw 0                ; changes in COPTAB
copmod:         db 0                ; the mode the Copper runs for, 0: stopped
copdty:         db 0                ; nonzero: a new program for COPISR
cptook:         db 0                ; nonzero: COPISR has taken the last one made
coplen:         dw 0                ; its length in bytes
cpmode:         db 0                ; CPBUILD: the mode it is for
zxeon:          db 0                ; ZXERROR ON?
zxecod:         db 0                ; and the last file error it saw to
zxest:          dw 0                ; the text before the interpreter's statement
zxesp:          dw 0                ; the stack at CPEXPR
cptp:           dw 0                ; where it does line 0's changes
cplast:         dw 0                ; the last WAIT
cpfull:         db 0                ; 1: it didn't fit

; ---- background and sampled sound (rt_sndint.asm) --------------------------
muson:          db 0                ; nonzero: ZXPLAY's notes are playing
mutim:          dw 0                ; MUNOW's time at the last frame they had
mulate:         db 0                ; nonzero: esxDOS was called since
smpon:          db 0                ; nonzero: a sampled sound is, in interrupt
                                    ; mode 2
smptr:          dw 0                ; the next byte of SMPBUF
smpg:           db 0                ; the page it is at,
smadr:          dw 0                ; and where in slot 1
smrun:          dw 0                ; bytes left in that page
smfst:          db 0                ; its first page
smtim:          db 0                ; times still to play, 0: for ever
smfin:          db 0                ; not 0: all copied; halves of SMPBUF to go

sysvars_end:
        ASSERT sysvars_end <= $5400
