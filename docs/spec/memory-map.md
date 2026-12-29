# Memory map on the Next

How D32BASIC uses the Next's memory, screen and hardware.

## Principles

* The interpreter runs as a .NEX with the CPU at 28 MHz and does not use the
  Spectrum ROM: it has its own keyboard scan, screen output and IM 1 frame
  interrupt handler (at `$0038` in our own RAM). That lets the test harness
  run it in jnext with no SD card image, and makes it immune to which ROM
  NextZXOS left paged in.
* File access goes through `RST $08` esxDOS calls, which NextZXOS provides on
  real hardware and jnext's esxDOS stand-in provides in tests. A small
  trampoline in slot 2 pages the ROM back in for each call.
* The variables, strings and stack are in one flat 24K block, so the pointers
  to them (VARTAB, ARYTAB, STREND, FRETOP, MEMSIZ and so on) are plain 16-bit
  addresses, just as on the Dragon. The program has 8K pages of its own, and
  a pointer into it is an address and a page.

## Z80 address space (8K MMU slots)

| Slots | Addresses | Contents |
|---|---|---|
| 0-1 | `$0000-$3FFF` | Interpreter core (RAM pages 16-17 over the ROM area): the interrupt handler at `$0038`, the interpreter loop, tokeniser, expressions, maths, strings, `PRINT`/`INPUT`, `EDIT`, `RENUM`. |
| 2 | `$4000-$5FFF` | Bank 5's lower half: system variables, the 512-byte text screen buffer and line buffer, then the code that must always be mapped: page switching, the way into esxDOS and its buffers, the screen and keyboard drivers. |
| 3 | `$6000-$7FFF` | One of the code pages (see below). |
| 4 | `$8000-$9FFF` | One of the pages the program is in (see below). |
| 5-7 | `$A000-$FFEF` | BASIC workspace: variables, arrays, free space, the stack and string space at the top. |

### The program's pages

The program is in a chain of 8K pages taken from a pool, pages 68 up to the
last there is (`PGINIT` finds out at start-up): 28 pages, 224K, on a Next with
1 MB of memory, and 156 pages, 1,248K, with 2 MB or more. Pages 48-67 are
the PMODE 6 and 7 screens. `bas_prog.asm` has it all.

* A page starts with the number of the next one and the address where its
  text ends. From `$8008` it holds lines just as a Dragon does. A line never
  crosses into the next page, so links are plain addresses within the page.
* `TXPAGE` is the page in slot 4. It goes with `TXTPTR`, so `GOSUB` and `FOR`
  entries on the stack, `CONT`, `READ` and `DEF FN` keep a page as well as an
  address, and a string constant's descriptor has its page in byte 4.
* A string constant used from another page is copied to one of two buffers in
  slot 2 first (`STRMAP`).
* Typing a line moves at most the 8K it is in. If the page is full, the lines
  after it go to a new one. A page left empty goes back to the pool.
* `GOTO` steps over a whole page by looking at the next page's first line
  number.

### Strings and arrays in pages

They use the same pool, and slot 4 as well (`bas_bank.asm`):

* **Number arrays** go in pages when they would leave the workspace less than
  8K free. The header stays in the workspace, with bit 7 of the number of
  dimensions set and a list of pages after the sizes; each page holds 1,638
  values. `PTRGET` returns the value's address in slot 4 and its page in
  `ELPG`, and `FORPG` goes with `FORPNT`.
* **String space** is a chain of pages after `CLEAR n` with n of 8192 or more.
  A string is put together in `STRBUF` in slot 2 and stored when it is
  complete. Garbage collection takes one pass: each descriptor writes its
  address at the head of its string, then the live strings move down and
  their descriptors follow. (With a smaller n, string space and its garbage
  collection work as on a Dragon.)
* Descriptors and simple variables are always in the workspace.
* `PEEK` and `POKE` of an address in slot 4 reach the page of the variable
  last given to `VARPTR`.

### Graphics pages

The eight possible 1.5K graphics pages are always there, in Next pages 46-47,
in the Dragon's own format. The code names their bytes by the addresses
`$8000-$AFFF` and reaches one by paging its 8K into slot 1 for a moment
(`GRGET`, `GRPUT` in `rt_flip.asm`).

* `PCLEAR` only sets where they end, for `PMODE`'s checks and for `PEEK` and
  `POKE`. The program no longer moves, and `MEM` is the same for every `PCLEAR`.
* `PEEK`, `POKE` and `VARPTR` use a Dragon's addresses (`DMAP` in
  `bas_string.asm`): from 1536 the graphics pages `PCLEAR` reserved, then the
  program and variables, as if they still followed on, then at the top any
  memory `CLEAR n,addr` set aside.
* Drawing commands write the Dragon bytes. Every byte that changes on the
  page being shown is also drawn into Layer 2 straight away, and `SCREEN`
  redraws the whole display, so the picture on the Next always matches the
  bytes in memory.

### Other pages

| Page | Use |
|---|---|
| 16-17 | Interpreter core (slots 0-1). |
| 18-23 (banks 9-11) | Layer 2, 256x192: the text screen and PMODE 0-4. Written through the Layer 2 write window (port `$123B`), never mapped over the workspace. |
| 38-43 (banks 19-21) | A second copy of that picture. Writes go to the copy NextREG `$13` names, which is the one on show; `SCREEN`, or the text coming back, draws the whole new picture into the other copy and then shows it, so the change is instant, as on a Dragon (`rt_flip.asm`). |
| 24-29 (banks 12-14) | PMODE 5 screen 1: a whole 256x192 Layer 2 picture, one byte a point. |
| 32-37 (banks 16-18) | PMODE 5 screen 2. |
| 45 (bank 22) | Tables of the Next extensions, mapped into slot 1 only between calls to the core: what each of the 128 sprites was last given (`$2000`), what every colour is set to (`$2400`), what the Copper set for line 0 (`$2700`), each tile's block of colours (`$2800`), the Copper's changes (`$2900`) and the program made from them (`$3800`). |
| 6, 7, 30, 31, 44 | Code pages (slot 3). |
| 11 | The tile layer, which the hardware reads from bank 5 only: the map, 40x32 cells of two bytes, then 176 tiles of 32 bytes (`ext_tile.asm`). With `ZXWIDTH` 40 or 80 it holds the wide text while that shows: a map of 32 rows of two-byte cells, then the letters (`ext_width.asm`). |
| 4 | Whichever of those two isn't showing. `TLSWAP` exchanges pages 4 and 11 when the other one is needed; `TILEPG` is the page the tiles are in. |
| 46-47 (bank 23) | The PMODE 0-4 graphics pages. |
| 48-57 (banks 24-28) | PMODE 6 and 7 screen 1: 320x256 with a byte a point, or 640x256 with two points a byte. |
| 58-67 (banks 29-33) | PMODE 6 and 7 screen 2. |
| 68-95, or 68-223 with 2 MB | The program, big arrays and string space, and `ZXSAMPLE`'s sounds. PMODE 5 to 7 screens 3 and 4 take their pages from the top of these when first used, on an even page as Layer 2 needs, and `NEW` gives them back. |
| 3 | Test builds only: the keystrokes typed by the harness (`AUTOTYPE.TXT`), read a byte at a time through slot 0. |

### Remembered lines and variables

The last 256 bytes of the core (`$3F00`) remember where 32 lines (`LINMEM`,
used by `GOTO`, `GOSUB`, `THEN` and `RUN`) and 64 simple variables (`VARMEM`, used by `PTRGET`)
were last found. An entry is a hint: the line number or the name it leads to is
checked before it is used, and a wrong or empty one means the usual search from
the start. `INSLN` and `PRGNEW` empty `LINMEM`, and `STKINI` (so `RUN`, `CLEAR`
and any change to the program) empties both.
`$3E70` has the same for 32 arrays (`ARYMEM`): the name, and how far the array is from
`ARYTAB`, as all of them move together when a simple variable is made.

### Converted lines

The first time a line runs, `CPLINE` or `CLINKN` (`bas_comp.asm`) makes machine code
of it, which runs from then on. The program itself is not touched.

* The code goes in pages of the pool, use `PGU_CMP`, taken from the top down, and so
  does a table of the lines there are (`CLT`). It is about twice as long as the lines.
* It runs in slot 4, where the program is otherwise, and `TXPAGE` names its page
  meanwhile, so a core routine that maps something else there puts the code
  back. Every page of it starts with the same routines (`bas_comprt.asm`),
  so they can change the page while they run.
* It calls the core's own arithmetic. A statement that isn't converted is
  handed to `GONE3` with the program in slot 4 (`CPSTMT` in `basic.asm`), and the
  code goes on if the statement ended where it should. If not, `NEWSTT` carries on,
  and enters converted code again at the next line it comes to.
* A jump, and the way on to the next line, is first a call to `RT_LINKN` or `RT_LINKT`. That
  finds the line, converts it if need be, and puts a jump in place of the call.
* Simple variables are made when a line that names them is converted. They don't
  move until `CLEAR`, so the code has their addresses.
* `GOSUB` and `FOR` entries on the stack are the interpreter's own. A converted `GOSUB`
  has `CPRETS` as the return address under the entry. A `FOR` entry has three more
  bytes than a Dragon's, the start of the loop's code, with page 0 if there is none.
* Bit 0 of `TRCFLG` says that there is code. `CPDROP` frees it all: any change to the
  program does, and `CLEARC` (so `RUN` too). When an array or a screen finds too few pages,
  `CPYIELD` does it in the middle of a run, after mending the stack.
* When no page is left, or little stack, lines are interpreted as they stand.
* `ZXSPRITE`, `ZXTILE`, `ZXSCROLL`, `ZXCOPY` and `ZXMAP` with numbers are converted too: the
  code works out each number and pushes it, and `RT_ZX` puts them in `ZXARG` and calls the
  routine (`ZXSPR`, `ZXTIL`, `ZXSCR`, `ZXCPY`, `ZXMAP`) with a byte that says which there are.
* `$3E40-$3E6F` holds what the core and the code share.

### Code pages

Slot 3 holds one of five 8K pages of code: `PG_GRAPH` (page 30: graphics and
sprites), `PG_EXT` (page 31: copying, tiles, the Copper, palettes), `PG_COMP` (page 7: `CRUNCH`,
converting lines, and its variables), `PG_FILES` (page 44: SD files, sampled sounds and the
settings screen) or `PG_SOUND` (page 6: `SOUND`, `PLAY` and `ZXPLAY`, with its lists of notes, and `PRINT USING`). `rt_page.asm` switches between them. Code in a page may use
its own page and anything that is always mapped (slots 0-2). Everyone else
calls it with `FAR` or `FARJP`, and the statement and function tables lead to
it by themselves. The page that was there before is put back afterwards, so a
statement in one page can evaluate an expression that uses the other.
`tools/page_check.py` checks the listing on every build, and the build fails
if code uses another page's code or data directly. During an esxDOS call slot
3 goes back to bank 5's own page 11, so names and buffers for esxDOS stay in slot 2.

Dragon programs often reserve memory for machine code with `CLEAR n,addr`.
An `addr` from 1536 to 32767 is a Dragon address, `$7A00` lower than ours, and
as much is set aside at the top as on a Dragon. An `addr` below 1536 only sets
the string space. Writes with `POKE` to the Dragon's I/O area (`$FF00` up) are
ignored.

## Display

* **Text screen:** 32x16 characters, the Dragon layout, kept in a 512-byte
  buffer laid out like Dragon video RAM (same character codes, including
  inverse video and the semigraphics blocks), so `PRINT@`, scrolling and
  `PEEK`/`POKE` of the screen behave the same. The renderer draws each
  character as an 8x12 glyph into the 256x192 Layer 2 bitmap, in green and
  dark green, or orange with `SCREEN 0,1`.
* **PMODE graphics:** PMODE 0-4 resolutions and colour sets, drawn into the
  same Layer 2 bitmap (lower resolutions are pixel-doubled). `SCREEN 1`
  shows the graphics page, `SCREEN 0` the text.
* **PMODE 5 (Next extension):** 256x192 in 256 colours. Each of its
  screens is a whole Layer 2 picture in its own banks, so `SCREEN 1` just
  points NextREG `$12` at it and drawing on the screen on show appears at
  once. The drawing code reaches a point by paging its 8K into slot 1
  (`$2000-$3FFF`) for a moment; that code is never in slot 1 and the
  frame interrupt never touches it, so interrupts stay on. Colours come from
  Layer 2's second palette (0 black, 1-8 the Dragon's colours, 9-255 the
  standard RRRGGGBB colours), which only PMODE 5 shows. The global
  transparency colour (NextREG `$14`) is `$A9`, which neither Layer 2
  palette holds: `ZXPALETTE` gives a colour asked for in it one more step of
  green. While tiles are shown behind the picture it is `$00`, black. See [next-extensions.md](../next-extensions.md).
* **PMODE 6 and 7 (Next extensions):** 320x256 in 256 colours and 640x256 in
  16, reached a point at a time as in PMODE 5 (`ext_pmode6.asm`). The hardware
  keeps them by columns: the byte for column c, row y is at c * 256 + y.
  `LAYCFG` (`ext_tile.asm`) sets what goes with the size on show: NextREG `$70`,
  Layer 2's clip window, sprites over the border and the order of the layers
  (`$15`), the tile layer and the scrolling. PMODE 6 has PMODE 5's palette; PMODE 7 has entries `$50-$5F`
  of Layer 2's first palette, which the text and PMODE 0-4 don't use.
* **DMA (`rt_dma.asm`, `ext_blit.asm`):** at start-up `DDINIT` copies a byte
  with the zxnDDMA's commands (core 3.03) to see if it is there. With it, a
  rectangle of a screen goes in one command by physical address, at most 32
  lines at a time. Without it, the older DMA copies each line through slots 1
  and 4. The DMA stops the CPU, so `DMAGO` asks NextREG `$C8` afterwards whether
  a frame interrupt was missed and does its work if so: `TIMER` never slips.
* **Copper (`ext_copper.asm`):** `ZXCOPPER` keeps a table of changes in order of
  their place on the screen and `CPBUILD` makes a program from it, which ends
  below the picture by putting back the ordinary colours and scrolling. The
  frame interrupt sends it to the Copper between two frames. NextREG `$64` is
  32, so the Copper's line 0 is the top of the 320x256 display. `CPLOAD`
  (`ext_zxfile.asm`) fills the table from a `.ZXC` file.
* **Wide text (`ext_width.asm`):** `ZXWIDTH` 40 and 80 use the tile hardware's
  text mode, over Layer 2 and under the sprites. The first and last 4 of its
  32 rows are a black border, so that the text is 192 lines high like
  everything else. Colours are pairs in the tiles' second palette. `SCROUT`,
  `CLS`, the cursor, `PRINT @` and `DEVPRM` go there while `WWID` isn't 0; the
  32x16 buffer stays, unseen.
* **Text on graphics (`ext_print.asm`):** `ZXPRINT` sets the points one by one
  as `PSET` does. `GLY8` makes the 8x8 letters for it and for the wide text:
  the 8x12 ones without their blank rows, and lower case from `font8.inc`.

## Other hardware

| Dragon | Next |
|---|---|
| Keyboard matrix (PIA0) | Next keyboard matrix via port `$FE`, read in the frame interrupt. SYMBOL SHIFT gives the symbols printed on the keys. CAPS SHIFT+0 is the Dragon's SHIFT+0 (lower case toggle); CAPS+5/6/7/8 are the arrows (left arrow deletes, as on the Dragon); CAPS+SPACE is BREAK; CAPS+1 is CLEAR; CAPS+2 is SHIFT+@ (pause a listing or program until another key). The KS2/KS3 extra keys (DELETE, BREAK, arrows, `; " , .`, CAPS LOCK, INV VIDEO) are read from NextREGs `$B0`/`$B1` and kept out of the matrix. |
| 50 Hz field sync IRQ (TIMER, PLAY timing, cursor blink) | ULA frame interrupt (IM 1), 50 Hz. |
| `SOUND`, `PLAY` (6-bit DAC) | AY chip 1, tone channel A (a second and third `PLAY` string use channels B and C). Notes are equal-tempered (octave 1 C is 65.4 Hz, as on the Dragon); `V0`-`V31` maps to AY levels by loudness; note lengths are timed by the frame interrupt, so they last exactly as long as on a Dragon. |
| (nothing in the background) | `ZXPLAY`: AY chip 2, its notes changed by the frame interrupt (`ext_zxplay.asm`). `ZXSAMPLE`: the 8-bit DACs, a byte for each interrupt of the CTC's channel 0 (`rt_sndint.asm`). |
| Joysticks (`JOYSTK`) | Next joystick ports, set to Kempston at start-up. They are digital, so each axis reads 0, 31 or 63. `JOYSTK(0)`/`(1)` are port 1, `(2)`/`(3)` port 2. The fire buttons are `JOYSTK(7)`/`(8)`, and bits 0 and 1 of `PEEK(65280)`, low when pressed. |
| (no mouse) | Kempston mouse ports `$FADF`, `$FBDF`, `$FFDF`. The frame interrupt (`MSSCAN`) adds up its movement for `JOYSTK(4)`/`(5)`, and to 0-255, a quarter of which is a joystick's 0-63 with MOUSE AS JOYSTICK set. The dead zone is 24 or 64 extra places in the middle that all read as 31. |
| Keyboard rollover table (337-345) and last key (135) | Made for `PEEK` from the keys that are down (`KDROLL` in `ext_input.asm`), in the Dragon's matrix. |
| Cassette (`CLOAD`, `CSAVE`, `OPEN`/`PRINT #-1`/`INPUT #-1`) and Dragon DOS | Files on the SD card (see below). |
| Printer (`LLIST`, `PRINT #-2`) | None: the output is thrown away. |

## Interrupts

The frame interrupt is normally the only one, in interrupt mode 1. While a
sampled sound plays, the Next is in its hardware interrupt mode 2, with the
table at `$0040`, so that the CTC's interrupt for each sample and the frame's
have their own routines and wait for each other (`rt_sndint.asm`). Each `dos_call`
goes back to mode 1 for as long as the ROM is there.

* The bytes come from `SMPBUF`, the last 256 bytes of slot 2, filled half at a time
  from the sound's pages through slot 1. `D32BASIC.CFG` is read and written in the
  same place, so the settings screen stops a sampled sound.
* An interrupt routine must not write to slots 0 and 1 while Layer 2's write window
  is over them. The frame interrupt shuts it; the sample's writes only to slot 2.
* The DMA stops the CPU, so while a sampled sound plays nothing moves more than
  256 bytes at a time.
* A frame interrupt that comes during a `dos_call` is lost. While `ZXPLAY`'s notes
  play, channels 1 to 3 of the CTC count time, and `mucat` gives the notes the frames
  they missed after each call.
* `HALT` can end at a sample, so code that waits for a frame calls `waitfr`.

## Files on the SD card

`SAVE "NAME"` writes `NAME.BAS` in Dragon DOS format: a 9-byte header (`$55`,
file type `$01`, load address, length, exec address, `$AA`) followed by the
tokenised program, so files can be moved to and from real Dragons and
emulators. `SAVE "NAME",A` writes plain ASCII. Text is read as UTF-8 (`UTF8` in
`rt_dos.asm`: an up arrow, curly quotes and dashes have ASCII ones in their place). `LOAD` accepts either and
rebuilds the line links for our memory layout. `CSAVE`/`CLOAD` do the same, so
old programs that use them still work.

Data files use the cassette's device number: `OPEN "O",#-1,"NAME"` creates
`NAME.DAT` (when the name has no extension), `PRINT #-1` writes lines ending
CR LF, and `OPEN "I"`, `INPUT #-1`, `LINE INPUT #-1` and `EOF(-1)` read them
back (CR, LF or CR LF all end a line). One data file can be open at a time,
as with the one cassette. A file still open when the program stops is
written out and closed.

## Settings

The GRAPH key opens a settings screen at any time, even while a program
runs: the polling routine (`POLCAT`) sees the key, saves the 512-byte text
screen, the cursor and the display state, shows the settings, and puts it
all back afterwards. The settings are kept in `D32BASIC.CFG`, a plain text
file in the folder the `.NEX` was started from (found with `F_GETCWD` at
start-up):

    FOLDER=D:/DRAGON/       programs and data files, on any drive (empty: the start-up folder)
    UNSUPPORTED=ERROR       or IGNORE: skip statements D32BASIC does not have
    SPEED=28                CPU speed in MHz: 3.5, 7, 14 or 28
    MOUSE=NO                or RIGHT or LEFT: the mouse is that joystick too
    MOUSESPEED=5            1 (a quarter) to 9 (four times)
    DEADZONE=NO             or SMALL or LARGE: the centre of the mouse's joystick

The files folder's drive is made the current drive (`M_GETSETDRV`, the
start-up drive when the folder names none) and the folder the current folder
(`F_CHDIR`), so every file command uses it with no change of its own.
`F_CHDIR` alone is not enough for another drive: it changes that drive's
folder, not which drive is current. With `IGNORE`, an
unsupported statement is skipped like `DATA` (to the next `:` or the end of
the line); unsupported functions still give `?FC ERROR`.
