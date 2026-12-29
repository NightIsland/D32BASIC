# D32BASIC User Guide

<!-- Generated from the D32BASIC User Guide doc; the release PDF is exported from the same doc. -->

D32BASIC is the Dragon 32's Extended Color BASIC, rewritten for the ZX Spectrum Next. Dragon BASIC programs type in, run and print exactly as on a Dragon, and they save to the SD card. This guide is for version 2.0. It covers the whole language, the DragonDOS commands, the Next extensions and the settings, and lists every place where the Next version behaves differently.

## Getting started

Copy `D32BASIC.NEX` to the SD card and start it from the NextZXOS Browser. `COPEDIT.BAS`, the Copper editor that comes with it, goes in the same folder (see The Copper editor under Next extensions). The screen turns green, the banner appears, then `OK` and a blinking cursor. You are now in **direct mode**: a line typed without a number runs as soon as you press ENTER.

To leave, type `BYE` and press ENTER. The Next resets to NextZXOS. Anything not saved is lost.

### The screen

The text screen is the Dragon's: 32 columns by 16 rows, upper-case green characters on dark green. `ZXWIDTH 40` or `ZXWIDTH 80` gives a wider one (see Next extensions). Lower case shows as inverse video, just as on a Dragon. `SCREEN 0,1` swaps green for the orange colour set. Positions for `PRINT @` run from 0 (top left) to 511 (bottom right).

### The keyboard

The Next keyboard is mapped so that the symbol printed on each key does what it says. The Dragon's special keys sit here:

| Dragon key | On the Next |
| --- | --- |
| Symbols | SYMBOL SHIFT with the key that shows the symbol, as on a Spectrum. The KS2/KS3 extra keys also give `; " , .` |
| ENTER | ENTER |
| BREAK | BREAK key, or CAPS SHIFT+SPACE |
| CLEAR (clears the screen) | CAPS SHIFT+1, or the EDIT key |
| Left arrow (deletes the last character typed) | DELETE key, CAPS SHIFT+5, or the left cursor key |
| Right, up and down arrows | CAPS SHIFT+8, 7 and 6, or the cursor keys |
| SHIFT+0 (lower case on or off) | CAPS SHIFT+0, CAPS LOCK or INV VIDEO |

The up arrow is the Dragon's power operator and shows as `^`: type it with SYMBOL SHIFT+H or the up cursor key. A backslash is SYMBOL SHIFT+D, and `[` `]` are SYMBOL SHIFT+Y and U. The Dragon's SHIFT+@ (pause a listing or a running program until another key is pressed) is CAPS SHIFT+2, the key with @ on it. GRAPH opens the settings (see Settings below).

## Typing and editing programs

A line that starts with a number, from 0 to 63999, is stored in the program instead of being run. Typing a line with a number that already exists replaces that line, and typing just the number deletes it. Lines are kept in number order whatever order you type them in. Keywords can be typed with or without spaces (`FORI=1TO10` works), and `LIST` shows them as typed.

Useful commands while writing a program:

- `LIST`, `LIST 100`, `LIST 100-200`, `LIST -200`, `LIST 100-` show the program or part of it. BREAK stops a long listing.
- `RUN` starts at the first line, `RUN 100` at line 100. `RUN` clears all variables first.
- `NEW` deletes the program and variables.
- `DEL 100-200` deletes a range of lines (same forms as `LIST`).
- `RENUM`, `RENUM new`, `RENUM new,from,step` renumber the program and fix every `GOTO`, `GOSUB`, `THEN` and `ELSE` target. The default is 10 in steps of 10.
- `TRON` prints each line number in square brackets as it runs; `TROFF` turns that off.
- BREAK stops a running program with `BREAK IN line`. `CONT` carries on from there, as long as the program has not been changed.

### EDIT

`EDIT 100` shows line 100's number and waits for subcommands, exactly as on a Dragon. Nothing changes on screen until you move through the line. Most subcommands take an optional count `n` typed before them.

| Keys | What it does |
| --- | --- |
| `n` SPACE | Move right n characters, showing them |
| `n` left arrow | Move left n characters |
| `n`D | Delete n characters |
| `n`C | Change the next n characters to what you type |
| I | Insert what you type here, until ENTER or escape |
| X | Go to the end of the line and insert there |
| H | Delete the rest of the line and insert there |
| `n`K`c` | Delete up to the n-th next character c |
| `n`S`c` | Move to the n-th next character c |
| L | Show the rest of the line and start again at the beginning |
| A | Throw away the changes and start again |
| E or ENTER | Show the rest of the line and keep the changes |
| Q | Stop editing and keep the old line |

While inserting, ENTER keeps the line and `_` (SYMBOL SHIFT+0) stops inserting, standing in for the Dragon's SHIFT+up arrow escape. DELETE removes the last character inserted.

## The language

The maths and number formatting are bit-for-bit the Dragon's, so every program prints the same digits it would on a real machine.

### Numbers

All numbers are floating point, held in 5 bytes, with about 9 significant digits and a range of roughly ±1.7E38. Results smaller than about 2.9E-39 become 0; larger ones give `?OV ERROR`. Numbers can be typed as `12`, `-3.5`, `1.5E6` or `2E-3`, or in hex and octal as `&HFF` and `&O17`.

### Strings

Strings are up to 255 characters, written in double quotes. They live in string space, which is 200 bytes at start-up. `CLEAR 1000` makes room for more, and `CLEAR 100000` is fine too (see Memory under Quirks); running out gives `?OS ERROR`.

### Variables

A variable name starts with a letter and can go on with letters and digits, but only the first two characters count: `SCORE` and `SC` are the same variable. A name may not contain a keyword (`TOTAL` holds `TO`). A `$` on the end makes a string variable. Numeric variables start as 0 and strings as empty.

### Arrays

`DIM A(20)` makes an array with elements 0 to 20. `DIM B$(5,5)` makes a two-dimensional string array; any number of dimensions is allowed. An array used without `DIM` gets elements 0 to 10 in each dimension. Re-dimensioning an array gives `?DD ERROR`.

### Operators

From highest to lowest priority:

1. `^` power
2. `-` and `+` in front of a number
3. `*` and `/`
4. `+` and `-` (`+` also joins strings)
5. `=`, `<>`, `<`, `>`, `<=`, `>=` (on numbers or strings)
6. `NOT`
7. `AND`
8. `OR`

A comparison gives -1 for true and 0 for false. `AND`, `OR` and `NOT` work bit by bit on 16-bit whole numbers, so they serve both as logic and as bit masks. Brackets change the order as usual.

### Program lines

Several statements can share a line, separated by `:`. A line may be up to 250 characters long. `'` is short for `REM`.

## Statements

Every Dragon 32 statement is here. Square brackets mark optional parts. Graphics, sound and file statements are covered in more detail in their own sections below.

| Statement | What it does |
| --- | --- |
| `AUDIO ON` / `AUDIO OFF` | Accepted and ignored (there is no cassette sound to route). |
| `CIRCLE (x,y),r[,c[,hw[,start,end]]]` | Draws a circle, ellipse or arc. See Graphics. |
| `CLEAR [strings[,top]]` | Clears all variables, sets the string space (default 200 bytes) and optionally the top of memory. |
| `CLOAD "name"` / `CSAVE "name"[,A]` | The same as `LOAD` and `SAVE`, so old cassette programs work. `CLOADM` and `CSAVEM` give `?SN ERROR`. |
| `CLOSE [#-1]` | Closes the data file. See Files. |
| `CLS [c]` | Clears the text screen to green, or to colour c (0-8) using block graphics. `CLS 9` and above print MICROSOFT, as on a Dragon. |
| `COLOR [fg][,bg]` | Sets the graphics foreground and background colours. |
| `CONT` | Carries on after BREAK or `STOP`. |
| `DATA item,item,...` | Holds numbers and strings for `READ`. |
| `DEF FN name(x)=expression` | Defines a one-line function, used as `FN name(value)`. Only in a program line. |
| `DEF USRn=address` | Accepted and ignored. See Quirks. |
| `DEL from-to` | Deletes program lines. |
| `DIM name(size[,size...])` | Makes arrays. |
| `DIR` | Lists the files in the current SD card folder. See Files. |
| `DRAW "commands"` | Draws with the turtle-style graphics language. See Graphics. |
| `EDIT line` | Edits a program line. See EDIT above. |
| `END` | Ends the program. |
| `FOR v=a TO b [STEP s]` ... `NEXT [v[,v...]]` | A counted loop. |
| `GET (x1,y1)-(x2,y2),array[,G]` | Copies part of the graphics screen into an array. |
| `GOSUB line` / `RETURN` | Calls a subroutine and comes back. |
| `GOTO line` | Jumps to a line. |
| `IF condition THEN action [ELSE action]` | Runs one branch. An action is statements or a line number. `IF ... GOTO line` also works. |
| `INPUT ["prompt";]var[,var...]` | Reads values typed at the keyboard. `INPUT #-1,...` reads the data file. |
| `KILL "name.ext"` | Deletes a file. |
| `[LET] var=expression` | Assignment. `LET` is optional. |
| `LINE (x1,y1)-(x2,y2),PSET[,B[F]]` | Draws a line, box (`B`) or filled box (`BF`). `PRESET` in place of `PSET` draws in the background colour. |
| `LINE INPUT ["prompt";]var$` | Reads a whole line, commas and quotes included. Also `LINE INPUT #-1,var$`. |
| `LIST [range]` | Lists the program. |
| `LLIST [range]` | Accepted; the output is thrown away (there is no printer). |
| `LOAD "name"[,R]` | Loads a program; `,R` runs it. See Files. |
| `MERGE "name"[,R]` | Adds a program's lines to the one in memory. |
| `MID$(var$,start[,n])=string` | Overwrites part of a string variable. |
| `MOTOR ON` / `MOTOR OFF` | Accepted and ignored. |
| `NEW` | Deletes the program and variables. |
| `ON n GOTO line,line,...` | Jumps to the n-th line in the list. `ON n GOSUB` calls it. |
| `OPEN "O",#-1,"name"` | Opens the data file for writing, or `"I"` for reading. See Files. |
| `PAINT (x,y)[,c[,border]]` | Fills an area. See Graphics. |
| `PCLEAR n` | Reserves n graphics pages (1-8, default 4). |
| `PCLS [c]` | Clears the graphics screen. |
| `PCOPY a TO b` | Copies graphics page a to page b. |
| `PLAY a$[,b$[,c$]]` | Plays music, in up to three voices. See Sound. |
| `PMODE [mode][,page]` | Chooses the graphics resolution and first page. |
| `POKE address,byte` | Writes to memory. See Quirks before using it. |
| `PRESET (x,y)` / `PSET (x,y)[,c]` | Clears or sets one graphics point. |
| `PRINT [@pos,] items` | Prints. `;` joins items, `,` moves to the next 16-column zone, `TAB(n)` moves to column n. `PRINT #-1,` writes to the data file. |
| `PRINT USING "format";items` | Formatted printing with `#`, `.`, `,`, `+`, `-`, `$$`, `**`, `^^^^`, `!`, `%  %` and `&`, as on a Dragon. |
| `PUT (x1,y1)-(x2,y2),array[,action]` | Draws an array saved by `GET`, with `PSET`, `PRESET`, `AND`, `OR` or `NOT`. |
| `READ var[,var...]` / `RESTORE` | Reads the next `DATA` items; `RESTORE` starts again from the first. |
| `REM text` or `' text` | A comment. |
| `RENAME "old" TO "new"` | Renames a file. |
| `RENUM [new[,from[,step]]]` | Renumbers the program. |
| `RESET (x,y)` / `SET (x,y,c)` | Clears or sets a block-graphics point on the text screen (64x32). |
| `RUN [line]` / `RUN "name"[,R]` | Runs the program, or loads and runs a file. |
| `SAVE "name"[,A]` | Saves the program; `,A` as plain text. |
| `SCREEN s[,c]` | Shows the text screen (s=0) or graphics (s=1), with colour set c (0 or 1). |
| `SOUND pitch,length` | Plays a tone. See Sound. |
| `STOP` | Stops with `BREAK IN line`; `CONT` carries on. |
| `TRON` / `TROFF` | Line tracing on and off. |

**Not available.** `EXEC`, `SKIPF` and `DLOAD` give `?SN ERROR`. The DragonDOS commands are described under DragonDOS commands, below; only its drive and sector commands (`DRIVE`, `DSKINIT`, `BACKUP`, `BOOT`, `SREAD`, `SWRITE`) give `?SN ERROR`.

**Next commands.** `ZXLOAD`, `ZXSAVE`, `ZXPALETTE`, `ZXSPRITE`, `ZXCOPY`, `ZXTILE`, `ZXSCROLL`, `ZXCOPPER`, `ZXPRINT`, `ZXWIDTH`, `ZXPLAY`, `ZXSAMPLE`, `ZXREG`, `ZXERROR` and the functions `ZXHIT`, `ZXMAP`, `ZXKEY`, `ZXBUSY`, `ZXREG`, `ZXERROR` and `ZXVER` are D32BASIC's own. They are described under Next extensions, below.

## Functions

All the Dragon 32's functions are here and give the Dragon's results to the last digit. Angles are in radians.

| Function | Gives |
| --- | --- |
| `ABS(x)` | x without its sign |
| `ASC(s$)` | The character code of the first character of s$ |
| `ATN(x)`, `COS(x)`, `SIN(x)`, `TAN(x)` | Trigonometry |
| `CHR$(n)` | The character with code n (0-255) |
| `EOF(-1)` | -1 at the end of the data file being read, else 0 |
| `EXP(x)`, `LOG(x)` | e to the power x; natural logarithm |
| `FIX(x)` | x with its fraction cut off (towards zero) |
| `HEX$(n)` | n (0-65535) as hexadecimal text |
| `INKEY$` | The key being pressed, or "" if none. It does not wait. |
| `INSTR([start,]s$,t$)` | Where t$ first appears in s$, or 0 |
| `INT(x)` | The largest whole number not above x |
| `JOYSTK(n)` | Joystick position (0-63). See Quirks. 4 to 8 are the mouse and the fire buttons: see Next extensions. |
| `LEFT$(s$,n)`, `RIGHT$(s$,n)`, `MID$(s$,start[,n])` | Parts of a string |
| `LEN(s$)` | The length of s$ |
| `MEM` | Free memory for variables, in bytes |
| `PEEK(address)` | The byte at an address. See Quirks. |
| `POINT(x,y)` | The block-graphics colour at x,y on the text screen (64x32): 0 for an empty block, -1 if the cell holds a character |
| `POS(0)` | The cursor's column (0-31, or up to 79 after `ZXWIDTH`) |
| `PPOINT(x,y)` | The colour of a point on the graphics screen |
| `RND(n)` | A random whole number from 1 to n; `RND(0)` a fraction between 0 and 1; a negative n restarts the sequence |
| `SGN(x)` | -1, 0 or 1 by the sign of x |
| `SQR(x)` | Square root |
| `STR$(x)` | x as text, as `PRINT` shows it |
| `STRING$(n,c)` | n copies of a character (a code or a string) |
| `TIMER` | A count that goes up 50 times a second, from 0 to 65535. `TIMER=n` sets it. |
| `USR(x)` | Always `?FC ERROR`: Dragon machine code cannot run here |
| `VAL(s$)` | The number written in s$ |
| `VARPTR(var)` | The address of a variable |

The DragonDOS functions `ERL`, `ERR`, `FRE$`, `FREE`, `HIMEM`, `LOC` and `LOF` are described under DragonDOS commands, below.

`ZXHIT(s)`, which says which sprite touches sprite s, `ZXMAP(x,y)`, the tile in a cell, `ZXKEY(a$)`, whether a key is held down, and `ZXREG(r)`, a Next register, are described under Next extensions, below.

## Graphics

The five Dragon PMODEs work as on a Dragon and draw the same pixels. Coordinates are always 0-255 across and 0-191 down, whatever the mode; lower-resolution modes simply use bigger pixels.

| PMODE | Pixels | Colours | Pages used |
| --- | --- | --- | --- |
| 0 | 128x96 | 2 | 1 |
| 1 | 128x96 | 4 | 2 |
| 2 | 128x192 | 2 | 2 |
| 3 | 128x192 | 4 | 4 |
| 4 | 256x192 | 2 | 4 |

A typical start is `PMODE 4,1:PCLS:SCREEN 1,1`. Drawing happens on the PMODE page whether or not it is shown, so a picture can be drawn on a hidden page and shown with `SCREEN 1`. Printing anything to the screen, or an error, switches back to the text screen.

### Colours

| Number | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Colour | black | green | yellow | blue | red | buff | cyan | magenta | orange |

The 4-colour modes show green, yellow, blue and red with colour set 0 (`SCREEN 1,0`), or buff, cyan, magenta and orange with colour set 1. The 2-colour modes show black and green, or black and buff. As on a Dragon, a colour from the other set is drawn as the colour in the same position in this set: in colour set 0, colour 5 (buff) draws as green.

### Drawing statements

- `PSET(x,y,c)` and `PRESET(x,y)` set and clear points. `PPOINT(x,y)` reads one back.
- `LINE(x1,y1)-(x2,y2),PSET` draws a line; add `,B` for a box or `,BF` for a filled box. `LINE -(x2,y2),PSET` carries on from the last point.
- `CIRCLE(x,y),r,c,hw,start,end` draws a circle of radius r. `hw` is the height-to-width ratio (1 is a circle, 0.5 a flat ellipse). `start` and `end` run from 0 to 1 around the circle, clockwise from 3 o'clock, to draw an arc.
- `PAINT(x,y),c,border` fills outwards from x,y with colour c until it meets colour `border`.
- `PCLS c` fills the page with colour c; `COLOR fg,bg` sets the defaults.
- `PCOPY 1 TO 3` copies a page.
- `GET(x1,y1)-(x2,y2),A,G` saves a rectangle into a `DIM`med array, and `PUT(x1,y1)-(x2,y2),A,PSET` draws it back. The action can be `PSET`, `PRESET`, `AND`, `OR` or `NOT`.

### DRAW

`DRAW` takes a string of commands. Numbers after a command are optional and default to 1.

| Command | Meaning |
| --- | --- |
| `U` `D` `L` `R` n | Move up, down, left or right n points |
| `E` `F` `G` `H` n | Move diagonally: up-right, down-right, down-left, up-left |
| `M`x,y | Move to x,y; with `+` or `-` signs, move by that much |
| `B` | Before a move: move without drawing |
| `N` | Before a move: draw, then return to the start point |
| `A`n | Angle: rotate later moves by n x 90 degrees (0-3) |
| `C`n | Colour n |
| `S`n | Scale: n quarters, so `S4` is normal size and `S8` double |
| `X`var$; | Run the commands in a string variable |

A number can also be given as `=var;` to use a variable, as in `DRAW "R=L;"`.

## Sound

Sound comes from the Next's AY chip, so it is a clean square wave rather than the Dragon's buzzier tone. Pitches and lengths match a Dragon exactly, because they are timed by the same 50 Hz frame count. The program waits while a note plays, as on a Dragon; `ZXPLAY` and `ZXSAMPLE`, under Next extensions, play while it carries on.

### SOUND

`SOUND pitch,length` plays one tone. Both are 1-255. Higher pitch numbers give higher notes: 89 is about middle C and 255 the top. Each unit of length is 4/50 of a second, so `SOUND 89,20` lasts 1.6 seconds.

### PLAY

`PLAY` takes a string of notes and commands. Spaces and `;` between commands are ignored.

| Command | Meaning | Default |
| --- | --- | --- |
| `A` to `G` | Play a note. Add `#` or `+` for sharp, `-` for flat. |  |
| `N`n | Play note n (1-12, C to B) in the current octave. `N` can be left out. |  |
| `O`n | Octave, 1-5 (3 holds middle C) | 3 |
| `L`n | Note length: 1 whole, 2 half, 4 quarter ... up to 255. Dots after it (`L4.`) add half the length each. | 4 |
| `T`n | Tempo, 1-255. Bigger is faster. | 2 |
| `V`n | Volume, 0-31 | 15 |
| `P`n | Pause for a length of n, as for `L` |  |
| `X`var$; | Play the string in a variable, then carry on |  |

`O`, `L`, `T` and `V` can also be followed by `+` or `-` to step up or down by one, `>` to double or `<` to halve the current value, or `=var;` to use a variable. The settings stay from one `PLAY` to the next, so a tune can be split over several statements. `RUN` puts them back to the defaults.

Example: `PLAY "T4L8CDEFGABO+C"` plays a scale of C.

### PLAY with three voices

`PLAY` takes up to three strings, separated by commas. Each one is a voice on its own AY channel, and they play at the same time. With one string, `PLAY` works exactly as on a Dragon; a Dragon gives `?SN ERROR` for a second string.

```
10 PLAY "T3O3L4CEGO+C","O2L2CG","O2L1C"
```

- Every voice understands everything a one-voice `PLAY` string does: notes, `#`, `+`, `-`, `N`, `O`, `V`, `L`, dots, `P`, `X` and `=var;`.
- The voices count their notes on the same 50 Hz clock, so voices whose notes add up to the same length stay exactly in step, however long the tune. `PLAY` ends when the longest voice ends; a voice that finishes early goes quiet.
- `O`, `V` and `L` belong to each voice and are kept until the next `PLAY`. The first voice's are the ordinary one-voice settings, so a plain `PLAY "C"` carries on from the first voice. `RUN` sets every voice back to `O3`, `V15`, `L4`.
- `T` is shared, so the whole tune has one tempo. Set it in the first string: the strings are read in order, so a `T` there counts from the first note of every voice.
- `X` can go 8 deep in each voice (`?OM ERROR` beyond that). An error in any voice stops all three.
- Three voices at full volume are louder than one: use `V` in each string to set the balance.

## Files on the SD card

Programs and data are ordinary files in the current folder of the SD card (normally the folder D32BASIC.NEX was started from). A different folder, on any drive, can be chosen in the settings (press GRAPH).

### Programs

- `SAVE "GAME"` writes `GAME.BAS` in the Dragon DOS format: a 9-byte header and the tokenised program. These files can be copied to a real Dragon's disks or an emulator such as XRoar, and Dragon DOS `.BAS` files load here.
- `SAVE "GAME",A` writes the program as plain text, as `LIST` shows it, with CR LF line ends. Use this to edit a program on a PC.
- `LOAD "GAME"` replaces the program in memory with `GAME.BAS`. It takes either kind of file, and text files with CR, LF or CR LF line ends. In a text file, `^` and `↑` are both the up arrow, curly quotes and long dashes become plain ones, and any other character that isn't ASCII becomes `?`. `LOAD "GAME",R` runs it straight away, and so does `RUN "GAME"`.
- When you type `LOAD`, `RUN "GAME"`, `MERGE` or `CHAIN` at the prompt and the file takes more than a moment, the screen clears and an `F` and the file's name show at the top, and the `F` flashes while the program loads, as when a Dragon loads a tape. They go when it has finished. Programs that load others show nothing. A program saved as text takes about three times as long to load as one saved without `,A`: some two seconds for 1,500 lines.
- `MERGE "PART"` adds the lines of a file to the program in memory. Lines with the same number are replaced.
- `CSAVE` and `CLOAD` do the same as `SAVE` and `LOAD`.

`.BAS` is added when a name has no extension. Names can be up to 49 characters, and a Dragon DOS drive number on the end (`"GAME:1"`) is ignored.

### Files and folders

- `DIR` lists the files in the current folder, with their sizes in bytes (or K above 64K). Names are shown in full and in capitals, which is how you type them: files are found whatever the case of their name. When a name is longer than 20 characters, its size goes on the next line. An underscore in a name shows as the Dragon's left arrow, which you type with SYMBOL SHIFT+0. Folders show as `<DIR>`. Names that start with a dot are left out.
- `KILL "GAME.BAS"` deletes a file. Give the extension: `KILL` adds none.
- `RENAME "OLD.BAS" TO "NEW.BAS"` renames a file. It adds no extension either.

### Data files

A Dragon program writes data to cassette as device `#-1`; here device `#-1` is a file on the SD card. One data file can be open at a time.

```
10 OPEN "O",#-1,"SCORES"
20 PRINT #-1,"ANN":PRINT #-1,120
30 PRINT #-1,"BOB":PRINT #-1,95
40 CLOSE #-1
50 OPEN "I",#-1,"SCORES"
60 IF EOF(-1) THEN 100
70 INPUT #-1,N$,S
80 PRINT N$;S
90 GOTO 60
100 CLOSE #-1
```

- `OPEN "O"` creates the file (or replaces it) and `OPEN "I"` opens it for reading. `.DAT` is added when the name has no extension.
- `PRINT #-1,` writes a line as `PRINT` would, ending in CR LF. Write one item per line, or put a comma between items with PRINT #-1,A$;",";B, so `INPUT #-1` can split them again. Strings with commas in them need quotes around them, or `LINE INPUT #-1`.
- `INPUT #-1,` and `LINE INPUT #-1,` read the next line. `EOF(-1)` is -1 once everything has been read.
- `CLOSE #-1` or `CLOSE` finishes the file. A file left open when the program ends or stops with an error is written out and closed for you.
- Device `#-2`, the printer, accepts `PRINT #-2` and `LLIST` but the output goes nowhere. Device `#0` is the screen and keyboard.

## DragonDOS commands

D32BASIC has the DragonDOS BASIC commands that make sense on an SD card. Those that don't need a disk behave exactly as on a Dragon with DragonDOS 1.0; the file commands follow the DragonDOS manual, using the SD card's files.

### Catching errors

`ERROR GOTO 1000` sends any error in a running program to line 1000 instead of stopping. There, `ERR` is the error's code (twice its number in the table under Error messages, so `?/0` is 20) and `ERL` the line it happened in. `ERROR GOTO 0` turns it off. The handler can carry on with `GOTO`; `RETURN` and `NEXT` won't work, because an error clears the `GOSUB` and `FOR` stack. The picture on show stays, but the sprites and tiles are hidden, scrolling goes back to 0,0, and the Copper and background sound stop. (For file errors, see also ZXERROR, under Next extensions.) The trap stays on, so an error inside the handler goes to it again. Errors typed directly, and `STOP`, are not caught.

```
10 ERROR GOTO 100
20 INPUT "NUMBER";N
30 PRINT 1/N:GOTO 20
100 PRINT "CAN'T DIVIDE BY";N:GOTO 20
```

### Programming helps

- `AUTO` numbers lines as you type them, from 100 in steps of 10; `AUTO 500,5` starts at 500 in steps of 5. Press ENTER straight after a number to stop.
- `SWAP A,B` exchanges two variables, or array elements, of the same type.
- `BEEP` beeps once, `BEEP 5` five times. `WAIT 500` pauses half a second (the time is in milliseconds), to the nearest fiftieth, so `WAIT 20` waits for the next frame.
- `HIMEM` is the top of BASIC's memory (`CLEAR 200,20000` makes it 19999), and `FRE$` the free string space.
- `CHAIN "PART2"` loads and runs another program, keeping all the variables; `CHAIN "PART2",500` starts it at line 500. It needs a program saved normally, not with `,A`.

### Files and folders

- `COPY "GAME.BAS" TO "GAME2.BAS"` copies a file. Give the extensions.
- `FREE` is the free space on the SD card, in bytes.
- `CD "GAMES"` changes the current folder, and `CD "D:"` the drive; `CD` on its own shows where you are. This lasts until you leave D32BASIC; the settings keep their own files folder. `MKDIR "GAMES"` makes a folder. These two are D32BASIC's own: a Dragon doesn't have them.

### Random-access files

These read and write a file at any byte position, without `OPEN`. File names get `.DAT` unless they have an extension.

- `FWRITE "SCORES";N$,",",S` writes numbers and strings as `PRINT` would show them, but with nothing between them, so write `","` to separate items. It adds to the end of the file (making it if need be); `FROM 100` writes at byte 100 instead. `FOR 20` makes the record exactly 20 bytes, padding with spaces.
- `FREAD "SCORES";N$,S` reads items as `INPUT` does: commas, colons and line ends separate them. Each file has a read pointer that starts at 0 and moves past what was read; `FROM` and `FOR` work as for `FWRITE`. `FLREAD "SCORES";L$` reads a whole line, commas included. With FOR, both read just that record (FOR bytes) and move the pointer to its end.
- `CREATE "SCORES",400` makes a file of 400 spaces, ready for records.
- `LOF "SCORES"` is the file's length and `LOC "SCORES"` its read pointer. `EOF("SCORES")` is 1 while there is more to read and 0 at the end.
- `CLOSE` and `RUN` set every read pointer back to 0. Reading past the end gives `?FE ERROR`.

Fixed-length records make a simple database:

```
10 CREATE "PEOPLE",200
20 FOR I=0 TO 9:READ N$:FWRITE "PEOPLE",FROM I*20,FOR 20;N$:NEXT
30 INPUT "RECORD (0-9)";R
40 FLREAD "PEOPLE",FROM R*20,FOR 20;N$:PRINT N$:GOTO 30
50 DATA ANN,BOB,CAT,DAN,EVE,FAY,GUS,HAL,IVY,JOE
```

## Next extensions

D32BASIC adds Next features by giving a meaning to things a Dragon refuses, so every Dragon program behaves as before, and a program that uses an extension stops with an error on a real Dragon instead of doing something else. Where an extension needs a keyword of its own, its name starts with `ZX`, so Next-only lines stand out in a listing. No Dragon or DragonDOS keyword starts with ZX.

| Extension | What it gives |
| --- | --- |
| `PMODE 5` | A 256x192 screen in 256 colours, with four screens for smooth animation |
| `PMODE 6`, `PMODE 7` | The whole display with no border: 320x256 in 256 colours, or 640x256 in 16 |
| `ZXLOAD`, `ZXSAVE` | Next pictures in and out of a PMODE 5, 6 or 7 screen |
| `ZXPALETTE` | Any of the Next's 512 colours for each PMODE 5, 6 or 7 colour |
| `ZXSPRITE`, `ZXHIT` | 128 hardware sprites over any screen, and collisions |
| `ZXCOPY` | Copy any part of a PMODE 5, 6 or 7 screen, with the Next's DMA |
| `ZXTILE`, `ZXMAP` | A map of 40x32 tiles over or behind the picture |
| `ZXSCROLL` | Smooth scrolling of the picture or the tiles |
| `ZXCOPPER` | Colours and scrolling that change part-way down the screen |
| `ZXPRINT` | Text anywhere on a PMODE 0 to 7 screen |
| `ZXWIDTH` | A text screen of 40 or 80 columns |
| `ZXKEY`, `JOYSTK(4)` to `(8)` | Keys held down, the mouse and the fire buttons |
| `ZXPLAY` | Music and effects in the background, on a second sound chip |
| `ZXSAMPLE`, `ZXBUSY` | Speech and other recorded sounds, from `.WAV` files |
| `ZXREG` | Set or read the Next's registers |
| `ZXERROR`, `ZXVER` | File errors that don't stop the program; the version of D32BASIC |
| `PLAY a$,b$,c$` | Three voices at once (see PLAY with three voices, under Sound) |

### Fire buttons, held keys and the mouse

| Function | Gives |
| --- | --- |
| `ZXKEY(a$)` | -1 while any of the keys in a$ is held down, else 0 |
| `JOYSTK(4)`, `JOYSTK(5)` | The mouse's position, x and y |
| `JOYSTK(6)` | The mouse's buttons: 1 left, 2 right, 4 middle, added together |
| `JOYSTK(7)`, `JOYSTK(8)` | The fire buttons of the right and the left joystick: 1 the first, 2 the second, added together |

`INKEY$` gives a key once and then waits before it repeats. `ZXKEY` says whether a key is down at that moment, and several can be down at once, so a program can move something for as long as you hold a key. Capitals and small letters are the same to it. The arrow keys are `CHR$(8)` left, `CHR$(9)` right, `CHR$(10)` down and `CHR$(94)` up, and ENTER is `CHR$(13)`. `ZXKEY("Z"+CHR$(8))` is true for either key. It doesn't take the key away from `INKEY$`.

```
10 PMODE 5,1:PCLS:SCREEN 1:X=128:Y=96
20 X=X+ZXKEY(CHR$(8))-ZXKEY(CHR$(9)):Y=Y+ZXKEY(CHR$(94))-ZXKEY(CHR$(10))
30 IF X<0 THEN X=0 ELSE IF X>255 THEN X=255
40 IF Y<0 THEN Y=0 ELSE IF Y>191 THEN Y=191
50 PSET(X,Y,2-6*ZXKEY(" ")):GOTO 20
```

The mouse's position is in points of the current PMODE: 0 to 255 and 0 to 191 in PMODE 0 to 5, up to 319 and 255 in PMODE 6, and up to 639 and 255 in PMODE 7. It stops at the edges and starts in the middle. This draws with the left button and clears with the right one:

```
10 PMODE 6,1:PCLS:SCREEN 1
20 X=JOYSTK(4):Y=JOYSTK(5):B=JOYSTK(6)
30 IF B=1 THEN LINE(U,V)-(X,Y),PSET ELSE IF B=2 THEN PCLS
40 U=X:V=Y:GOTO 20
```

**The mouse as a joystick.** The Next's joysticks are digital, but a Dragon's could point anywhere from 0 to 63 each way, and some programs need that. Choose MOUSE AS JOYSTICK in the settings (press GRAPH), and the mouse becomes the right or the left joystick: `JOYSTK(0)` and `(1)`, or `(2)` and `(3)`, then give every value from 0 to 63, and the left mouse button is the fire button. The right mouse button puts the joystick back in the centre (31), as the mouse has no springs to do it. If it is hard to stay there, choose a MOUSE DEAD ZONE in the settings: the mouse then has to move a little further to leave the centre, and every value can still be reached. MOUSE SPEED sets how far the mouse has to go. Dragon programs need no changes. A real joystick in that port still works: while it is pushed, it counts instead of the mouse.

**Dragon programs** read these with `PEEK`, and the usual ones work:

- `PEEK(65280)` for the fire buttons: 254 for the right joystick's, 253 for the left's, 255 for neither. As on a Dragon, keys held down show up in it as well.
- `PEEK(135)`, the last key pressed.
- `PEEK(337)`, 255 when no key is down, and `PEEK(338)` to `PEEK(345)`, one for each column of the Dragon's keyboard. For example `PEEK(343)=223` is the left arrow, `PEEK(344)=223` the right, `PEEK(341)=223` up, `PEEK(342)=223` down and `PEEK(345)=223` the space bar.
- `POKE 337,255` (or 338 to 345) makes a key that is held down count again for `INKEY$`.

### PMODE 5: 256 colours

The new graphics mode is `PMODE 5`: a 256x192 screen where every point can be any of 256 colours. A Dragon gives `?FC ERROR` for it.

```
10 PMODE 5,1:PCLS:SCREEN 1
20 FOR C=0 TO 255:COLOR C:LINE(C,0)-(C,191),PSET:NEXT
30 GOTO 30
```

The coordinates are the same as in every PMODE (x 0 to 255, y 0 to 191), but each one is a single point.

### Colours in PMODE 5

| Colour |  |
| --- | --- |
| 0 | Black |
| 1 to 8 | The Dragon's colours, as in `COLOR`: green, yellow, blue, red, buff, cyan, magenta, orange |
| 9 to 255 | The Next's colours: the number in binary is RRRGGGBB (three bits of red, three of green, two of blue). For example 224 is red, 28 green, 255 white and 146 grey. |

`PMODE 5` sets buff (5) on black (0). `COLOR`, `PCLS`, `PSET`, `PRESET`, `CIRCLE`, `PAINT` and `DRAW`'s `C` take 0 to 255, and `PPOINT` gives 0 to 255. The colour set in `SCREEN 1,1` makes no difference.

### Two screens

Most programs need two PMODE 5 screens (there are four: see ZXCOPY). `PMODE 5,1` or `PMODE 5,2` chooses the one to draw on, and `SCREEN 1` shows it. Drawing on the screen on show appears at once, so a program can draw the next picture on the other screen and then show it. `SCREEN 1` waits for the next frame when it switches screens, so the picture never changes part-way down:

```
10 PMODE 5,1:SCREEN 1:S=1:X=0
20 S=3-S:PMODE 5,S:PCLS
30 CIRCLE(X,96),20,X AND 255:X=X+4:IF X>255 THEN X=0
40 SCREEN 1:GOTO 20
```

`PCOPY 1 TO 2` copies a whole PMODE 5 screen; in PMODE 5, `PCOPY` only knows the PMODE 5 screens. The screens are kept outside BASIC's own memory, so `PCLEAR` and `MEM` don't change, and `PEEK` and `POKE` don't reach them. They keep their pictures when you change PMODE and come back.

### GET and PUT in PMODE 5

`GET` and `PUT` use one array byte for each point, so a 40x40 area (1,600 points) needs `DIM A(319)`. An array that is too small gives `?FC ERROR`. `PUT`'s `PSET` copies the colours, `PRESET` copies them inverted (255 minus the colour), `AND` and `OR` combine them with the screen's, and `NOT` inverts the screen.

### PMODE 6 and 7: the whole display

| Mode | Points | Colours | Coordinates |
| --- | --- | --- | --- |
| `PMODE 6` | 320x256 | 256, the same as PMODE 5's | x 0 to 319, y 0 to 255 |
| `PMODE 7` | 640x256 | 16 | x 0 to 639, y 0 to 255 |

Both fill the display, with no border, and work as PMODE 5 does, with four screens each:

```
10 PMODE 6,1:PCLS:SCREEN 1
20 FOR R=10 TO 120 STEP 10:CIRCLE(160,128),R,R*2:NEXT
30 LINE(0,0)-(319,255),PSET,B
40 GOTO 40
```

PMODE 7's colours are 0 black, 1 to 8 the Dragon's, 9 white, 10 light grey, 11 dark grey, 12 brown, 13 dark green, 14 dark blue, 15 pink. A colour over 15 is `?FC ERROR`.

Circles are round in both modes. PMODE 7's points are half as wide as they are high, so `CIRCLE` counts its radius in rows and goes twice as many points across. `DRAW` takes numbers up to 1023 in these modes, so `BM600,128` works.

PMODE 6 and 7 share the same screens in memory, so after changing from one to the other use `PCLS`. PMODE 5's screens are separate. `GET` and `PUT` use one array byte for each point, as in PMODE 5; in PMODE 7 `PRESET` and `NOT` give 15 minus the colour.

### Pictures: ZXLOAD and ZXSAVE

`ZXLOAD "name"[,screen]` loads a Next `.SL2` picture into PMODE 5 screen 1 to 4, and `ZXSAVE "name"[,screen]` saves one. Without a screen number they use the screen being drawn on. `.SL2` is added when the name has no extension. The screen doesn't have to be on show, so a program can load a picture out of sight and then show it:

```
10 PMODE 5,1:SCREEN 1:PRINT "LOADING"
20 ZXLOAD "TITLE",2
30 PMODE 5,2:SCREEN 1
```

An `.SL2` file is 49,152 bytes, one byte a point, colours as in PMODE 5. A file of any other length gives `?FM ERROR` and loads nothing. A picture made for the Next's standard colours shows colours 1 to 8 as the Dragon's colours, unless you first give them their standard colours with `FOR C=1 TO 8:ZXPALETTE C,C:NEXT`. `LOAD` and `SAVE` stay as on a Dragon: they only load and save programs.

In PMODE 6 or 7 they use that mode's screens, and the file is 81,920 bytes: each column from top to bottom, columns left to right, in PMODE 7 with two points a byte. Give the `PMODE` before `ZXLOAD`.

### Colours: ZXPALETTE

`ZXPALETTE` changes what each of the 256 PMODE 5 colours looks like. The Next makes 512 colours from 8 levels each of red, green and blue.

| Command | Effect |
| --- | --- |
| `ZXPALETTE c,r,g,b` | colour c is red r, green g, blue b (each 0 to 7) |
| `ZXPALETTE c,n` | colour c is the Next's standard colour n |
| `ZXPALETTE c,a$` | colours c, c+1 and so on from the characters of a$ |
| `ZXPALETTE c` | colour c as at the start |
| `ZXPALETTE` | every colour as at the start |

A change shows at once on everything already drawn in that colour, so fades and colour cycling are quick:

```
10 PMODE 5,1:PCLS:SCREEN 1
20 FOR R=7 TO 1 STEP -1:CIRCLE(128,96),R*12,R:PAINT(128,96),R,R:NEXT
30 FOR S=0 TO 6:FOR C=1 TO 7:ZXPALETTE C,(C+S) AND 7,0,7-((C+S) AND 7):NEXT
40 FOR I=1 TO 50:NEXT:NEXT:GOTO 30
```

With a string, each character's code is a standard colour n, so one statement can change many colours: with `A$=CHR$(224)+CHR$(28)+CHR$(3)`, `ZXPALETTE 10,A$` makes colours 10, 11 and 12 red, green and blue.

PMODE 6 has the same colours as PMODE 5. In PMODE 7, `ZXPALETTE` changes that mode's own 16 colours instead (c is 0 to 15). The text screen and PMODE 0 to 4 keep the Dragon's colours. The colours stay changed after `PMODE`, `PCLS` and `RUN`, until `ZXPALETTE` alone puts them back. Anything out of range is `?FC ERROR`.

### Sprites: ZXSPRITE and ZXHIT

The Next draws up to 128 sprites (0 to 127), each 16x16 points, over the text screen and every PMODE. Moving one never disturbs the picture under it. Positions are always in brackets, as in `PSET`.

| Command | Effect |
| --- | --- |
| `ZXSPRITE p,(x,y),GET` | picture p (0 to 63) from the 16x16 points at x,y on the PMODE 5, 6 or 7 screen being drawn on |
| `ZXSPRITE s,(x,y)[,p[,f[,b]]]` | show or move sprite s, with picture p, flags f and colours moved on by b blocks |
| `ZXSPRITE s,p[,f[,b]]` | change its picture (and flags and colours) without moving it |
| `ZXSPRITE s OFF` | hide sprite s |
| `ZXSPRITE OFF` | hide every sprite |
| `ZXHIT(s)` | the lowest sprite whose box overlaps sprite s's, or -1 |

Draw sprites with the usual graphics commands (or `ZXLOAD` a sprite sheet) on a PMODE 5 screen you aren't showing, then grab them. Colour 0 is see-through, and sprites use the PMODE 5 colours, including any `ZXPALETTE` changes. A sprite keeps its picture and flags until changed; one never given a picture shows picture s (sprite 70 shows picture 6). Flags add together: 1 mirror left to right, 2 mirror top to bottom, 4 turn a quarter clockwise, 8 twice the size, 16 four times. Where sprites overlap, the one with the higher number is in front. Positions run from -32 to 479, so sprites can slide off the edges. They are the coordinates of the picture on show, so in PMODE 6 and 7 sprites can go anywhere on the display. In PMODE 7 x can be -64 to 959, a sprite covers 32 points across, and `GET` takes every other point of an area 32 across.

b (0 to 15) moves the sprite's colours on by b blocks of 16: with b=2, colour 5 of the picture shows as colour 37. So one picture can make sprites of several colours, and a hit can flash with one statement. It too is kept until changed.

```
10 PMODE 5,2:PCLS:COLOR 252:CIRCLE(8,8),7:PAINT(8,8),252,252
20 PSET(5,6,0):PSET(10,6,0):ZXSPRITE 0,(0,0),GET
30 PMODE 4,1:PCLS:SCREEN 1,1:LINE(0,0)-(255,191),PSET
40 FOR X=-16 TO 255 STEP 2:ZXSPRITE 0,(X,88):NEXT:GOTO 40
```

`ZXHIT` compares the sprites' whole boxes, so see-through corners count. `ZXHIT(-1)` asks the hardware instead: -1 if the visible points of any two sprites have touched since it was last asked, else 0. `RUN`, `NEW`, errors and BREAK hide every sprite, and the settings screen hides them while it is open.

### ZXCOPY and four screens

PMODE 5, 6 and 7 have four screens each. `PMODE 5,3` and `PMODE 5,4` (and the same in 6 and 7, which share theirs) work as 1 and 2 do: draw on them, show them, `PCOPY` to and from them, `ZXLOAD` into them. Screens 3 and 4 take their memory, 48K or 80K each, from the same place as programs and big arrays the first time they are used (`?OM ERROR` if there's no room), start black, and give it back at `NEW`.

```
ZXCOPY [s,](x1,y1)-(x2,y2) TO [d,](x,y)[,c]
```

`ZXCOPY` copies the box x1,y1 to x2,y2 of screen s, so that its top left corner is at x,y on screen d. Without s or d it is the screen being drawn on. With c, points of colour c are left out, so what was there shows through. Any of the numbers can be negative or beyond the far edges: only what is on both screens is copied, so a box can hang over the edge of either. The two boxes can overlap.

Together they make animation simple. Here screen 3 is the background and screen 4 has the pictures:

```
10 PMODE 5,4:PCLS:CIRCLE(20,20),18,252:PAINT(20,20),252,252
20 PMODE 5,3:PCLS 3:FOR I=0 TO 11:LINE(I*22,I*16)-(I*22+20,I*16+14),PSET,BF:NEXT
30 S=1:SCREEN 1:FOR X=-40 TO 255 STEP 2:S=3-S:PMODE 5,S:PCOPY 3 TO S
40 ZXCOPY 4,(0,0)-(40,40) TO (X,70),0:SCREEN 1:NEXT:GOTO 30
```

In PMODE 7 two points share a byte, so `ZXCOPY` rounds x1 and x down to even numbers and x2 up to an odd one, and leaves out a pair of points only when both are colour c. In PMODE 0 to 4 `ZXCOPY` is `?FC ERROR`.

`ZXCOPY`, `PCOPY`, `PCLS`, `LINE`'s filled boxes, `GET` and `PUT` use the Next's DMA. With core 3.03 or later they use its new two-dimensional DMA (zxnDDMA), found by itself at start-up. In an emulator, 80K PMODE 6 screens take:

| Command | Core 3.03 | Before |
| --- | --- | --- |
| `PCLS` | 7 ms | 27 ms |
| `PCOPY` | 13 ms (16 ms on a KS3) | 32 ms |

### Tiles: ZXTILE and ZXMAP

```
ZXTILE t,(x,y),GET                  tile t from the screen being drawn on
ZXTILE (x,y),t[,f[,b]]              put tile t in cell x,y
ZXTILE (x1,y1)-(x2,y2),t[,f[,b]]    fill a box of cells
ZXTILE (x,y),a$[,f[,b]]             a row of tiles, one for each character
ZXTILE (x1,y1)-(x2,y2),a$[,f[,b]]   the same, filling a box row by row
ZXTILE ON[,n]                       show the tiles
ZXTILE OFF                          hide them
ZXMAP(x,y)                          the tile in cell x,y
```

The Next can draw a map of tiles, 40 cells across and 32 down, over or behind the picture of a PMODE 5, 6 or 7 screen. A cell is 8x8 points and holds one of 176 tiles (0 to 175). Changing a cell is one quick command, however big the scene, and never disturbs the picture.

`ZXTILE t,(x,y),GET` takes the 8x8 points with their top left corner at x,y as tile t, so draw or `ZXLOAD` your tiles on a screen you aren't showing. In PMODE 7 it takes 16 points across, using every other one. A tile has up to 15 colours from one block of 16: colours 0 to 15, 16 to 31 and so on. The first point that isn't see-through says which block, and the first colour of the block (0, 16, 32...) is see-through. Tiles use PMODE 5's colours, in every mode, and follow `ZXPALETTE`.

Cell 0,0 is at the top left of the picture. In PMODE 5 the 32x24 cells from there show; the rest are off the edges until the tiles are scrolled. The flags f are as for sprites: 1 mirrors left to right, 2 top to bottom, and 4 turns a quarter clockwise. b (0 to 15) draws the tile in another block of colours. Without them, a tile shows just as it was grabbed.

With a string, each character is a tile: character code = tile number. Grab tiles with the numbers of the characters you want to type, and a map can be written in `DATA` lines:

```
10 PMODE 5,2:PCLS:COLOR 6:LINE(0,0)-(7,7),PSET,BF:COLOR 4:LINE(0,0)-(7,7),PSET,B
20 ZXTILE ASC("#"),(0,0),GET:ZXTILE ASC("."),(20,20),GET
30 PMODE 5,1:PCLS 3:SCREEN 1:ZXTILE (0,0)-(39,31),ASC(".")
40 FOR Y=0 TO 3:READ A$:ZXTILE (10,Y+8),A$:NEXT:ZXTILE ON
50 GOTO 50
60 DATA "########","#......#","#......#","###..###"
```

A row that is too long stops at the edge of the map. With a box, the characters fill it from the top left, a row at a time, until either runs out. A box one cell wide is a column: `ZXTILE (5,0)-(5,7),A$`. f and b are for all of them.

`ZXTILE ON,n` says where the tiles go, in front of or behind the picture and the sprites:

| n | Where the tiles go |
| --- | --- |
| 0 | behind the picture, which is see-through where it is colour 0 |
| 1 or left out | in front of the picture, behind the sprites |
| 2 | in front of everything |

`RUN`, `NEW`, an error and BREAK hide the tiles, but keep the map and the tile pictures, so clear the map at the start of a program as line 30 does.

### ZXSCROLL

```
ZXSCROLL (x,y)          the picture
ZXSCROLL (x,y),1        the tiles
```

`ZXSCROLL` puts the point x,y of the picture (or of the tile map) at the top left corner. What goes off one edge comes back at the other. Any whole numbers will do, negative ones too. The picture itself doesn't change: drawing commands and sprites use the same coordinates as before. The picture's scrolling works in every PMODE, and `RUN`, `NEW`, an error and BREAK put it back to 0,0.

It changes only the registers it needs, so what `ZXREG` has set stays, such as a clip window that hides the edges where new tiles are drawn: `ZXREG 28,8:ZXREG 27,8:ZXREG 27,151:ZXREG 27,0:ZXREG 27,255` hides the first and last 16 points across of the tiles in PMODE 6. Set it after `ZXTILE ON`, `PMODE` and `SCREEN`, which put the ordinary one back.

```
10 PMODE 5,1:PCLS:SCREEN 1:CIRCLE(128,96),50
20 FOR X=0 TO 255:ZXSCROLL (X,0):FOR T=1 TO 20:NEXT T,X:GOTO 20
```

### ZXCOPPER: changes part-way down the screen

```
ZXCOPPER y,ZXPALETTE c,...          from line y down, another colour
ZXCOPPER y,ZXSCROLL (x,y)[,1]       from line y down, other scrolling
ZXCOPPER y,ZXREG r,v                from line y down, a Next register
ZXCOPPER (x,y),...                  the same, starting part-way along line y
ZXCOPPER y OFF                      take away what was set for line y
ZXCOPPER OFF                        take away everything
ZXCOPPER "name"                     all the changes in a .ZXC file
```

The Copper is a part of the Next that follows the picture as it is drawn and changes things on the way. You say what to change and where, once, and it happens on every frame by itself while the program does something else. A sky that goes from blue to red in 14 steps (red and blue have eight levels each, and change on different lines), using one colour:

```
10 PMODE 5,1:PCLS 0:SCREEN 1:CIRCLE(128,96),60:PAINT(128,96),28,5
20 FOR Y=0 TO 191:ZXCOPPER Y,ZXPALETTE 0,Y/28,0,(209-Y)/28:NEXT
30 GOTO 30
```

- y is a line of the picture, 0 to 191 in PMODE 5 and 0 to 255 in 6 and 7. `ZXPALETTE` there needs a colour, and can be any of `c`, `c,n` or `c,r,g,b`.
- A change lasts to the bottom of the picture or the next change of the same thing. Each frame starts again with the ordinary colours and scrolling.
- `ZXPALETTE` here changes the picture's colours only. Sprites and tiles keep theirs all the way down.
- Setting the same thing at the same place again replaces it, so a program can move a split by using the same y with a new `ZXSCROLL`.
- Giving something that is set already a new value is much quicker than setting it the first time, so set everything up before the program's main loop.
- `ZXCOPPER (x,y)` is right to within a point or two along the line, and works in steps of 8 points across (16 in PMODE 7). In PMODE 6 x under 32, and in PMODE 7 under 64, count as the start of the line.
- There is room for at least 230 colour changes, or more of the other kinds; after that it is `?OM ERROR`.
- Each `ZXCOPPER` takes effect from the next frame, so while a program is still setting several, the screen shows the ones it has done so far. To colour part of a line, set the change back first and then the start, or set everything before `SCREEN 1`.
- `ZXCOPPER "name"` loads the changes from a `.ZXC` file, made by the Copper editor, in place of whatever was set, and the whole effect appears at once. Set the file's `PMODE` first, or it is `?FC ERROR`. More `ZXCOPPER` statements can add to it or change it.
- Colours belong to the mode the program was in when it set them: PMODE 5 and 6, or 7.
- It runs while a PMODE 5, 6 or 7 screen is on show. `RUN`, `NEW`, an error and BREAK take everything away. While it runs, `ZXPALETTE` on its own waits for the end of the frame.

### The Copper editor

`COPEDIT.BAS` is a D32BASIC program for making Copper effects on the Next itself. It comes with D32BASIC. Put it in your files folder, then `LOAD "COPEDIT"` and `RUN`. Choose the PMODE your program uses, press A to add an effect, and it shows at once.

| Key | What it does |
| --- | --- |
| Up, down | Choose an effect in the list |
| ENTER | Go to its values. The arrows then move among them, and the bottom line says what each one is |
| 0 to 9, or ENTER | Change the highlighted value. Type a number and press ENTER, and only then does it count. Or press the up and down arrows to see each step at once. DELETE rubs out |
| EDIT (CAPS SHIFT+1) | Cancel: a number, a name or a menu. From the values, go back to the list |
| - and + | One less or more, without ENTER. < and > are ten |
| A, D, C, N | Add an effect, delete it, copy it, clear them all |
| V | View the effect alone, full screen, without the picture. A scroll, wave or reflection is shown over numbered lines. Any key goes back |
| B | Load your own `.SL2` picture behind |
| K | Pick the effect's colour from the picture, with the arrows or the mouse |
| P, SPACE | Move the panel to the top or bottom, or hide and show it |
| S, L | Save as a `.ZXC` file, and load one to change it |
| W | Write the effect as BASIC lines, to `MERGE` into a program |
| H, Q | Help, and quit |

| Effect | What it is |
| --- | --- |
| Fade | A colour goes from one red, green and blue to another from its FIRST line to its LAST, and below that it is normal again. BANDS is 0 for as smooth as possible, or the number of flat bands |
| Bars | Shaded bars of a colour. HIGH is the height of one and GAP the lines between, in the normal colour |
| Scroll | From a line down, the picture is moved X points left and Y lines up, or right and down if they are negative (type - and the number). TILES 1 scrolls the tiles instead, which doesn't show in the editor, as its panel is made of tiles |
| Wave | The lines sway from side to side: SIZE points each way, LONG lines from one wave to the next, a change every STEP lines |
| Colour, Register | One change, at a line or part-way along it |
| Reflect | The lines show what is above the first of them, upside down. SCALE 10 is life size and 20 half the height; SIZE and LONG add a ripple |

COL is the number of the colour that changes, everywhere it is used in the picture between those lines. In the editor's own picture 0 is the sky, 1 the hill, 2 the sun and 6 the thin lines, so other numbers show nothing until you load your own picture. RED, GREEN and BLUE go from 0 to 7.

A then 8 gives presets, each made of the effects above, to change as you like:

| Preset | What it makes |
| --- | --- |
| Rainbow, Sunset | Skies of five fades, smooth or in flat bands |
| Status bar | The top stays still and the rest is scrolled |
| Rasters | Four shaded bars |
| Parallax | Three bands scrolled by different amounts |
| Water | A wave, with a tint that gets darker |
| Mirror | A reflection with a ripple, and a darker sky in it |
| Sprites behind | Sprites pass behind the picture in the lower half, where it isn't see-through. It doesn't show in the editor |

A saved effect stands still. To move a scroll, your program sets it again: `ZXCOPPER 90,ZXSCROLL (X,0)` replaces the one at line 90.

ROOM is about how much of the Copper's memory the effects take. Where effects set the same thing on the same line only the last counts, but ROOM counts them all, so it can pass 100 when they still fit. If they don't, the editor says TOO MUCH FOR THE COPPER. In a program, load the effect with `ZXCOPPER "SKY"`, or `MERGE "SKYFX"` once and use `GOSUB 9000` where you want it. The editor uses colour 241 for its panel, so that colour may look different in your picture there.

### Text on graphics screens: ZXPRINT

```
ZXPRINT (x,y),expression[,c[,b]]
```

This prints a string or a number on the PMODE 0 to 7 screen being drawn on, with its top left corner at the point x,y. c is its colour (`COLOR`'s foreground without it), and b a colour for the background. Without b the picture shows through between the letters.

```
10 PMODE 6,1:PCLS 3:SCREEN 1:SC=0
20 ZXPRINT (100,20),"Hello, Dragon!",255
30 SC=SC+1:ZXPRINT (100,40),"SCORE"+STR$(SC),252,3:GOTO 30
```

- A letter is 8 points across and 8 down, so a line holds 32 letters in PMODE 4 and 5, 40 in PMODE 6 and 80 in PMODE 7. In the modes with bigger points the letters are bigger too: 16 of the usual coordinates across in PMODE 0 to 3, and 16 down in PMODE 0 and 1.
- Small letters are real ones, and `CHR$(128)` to `CHR$(255)` are the text screen's blocks, all in colour c.
- A number is printed as `STR$` gives it, with a space or a minus sign first.
- x and y can be anywhere, even off the screen. What doesn't fit is left out, and nothing moves to the next line.
- With b, new text covers the old, so a score needs no clearing first. If it can get shorter, add a space at the end.

### Wider text: ZXWIDTH

```
ZXWIDTH 40          24 rows of 40 characters
ZXWIDTH 80          24 rows of 80 characters
ZXWIDTH 32          back to the Dragon's 16 rows of 32
```

`ZXWIDTH` clears the screen and gives you a wider one, for typing and listing as well as for programs. Small letters show as small letters on it. The width stays through `RUN`, `NEW` and errors until the next `ZXWIDTH`; D32BASIC always starts with 32.

- `PRINT @` runs from 0 to 959 with 40 columns (row times 40, plus the column), and from 0 to 1919 with 80. Commas go to every 16th column, `TAB` and `POS` work across the whole width.
- `CLS` and its colours, `CHR$(128)` to `CHR$(255)`, `SCREEN 0,1`'s orange and the cursor work as usual. Printing is faster than on the 32-column screen.
- Sprites show over the text. Tiles, `ZXSCROLL` and `ZXCOPPER` don't change it: `ZXTILE ON` shows its tiles again when a graphics screen comes back.
- `SET`, `RESET`, `POINT` and `PEEK` or `POKE` from 1024 belong to the 32-column screen, which can't be seen meanwhile.
- `ZXWIDTH` itself is for programs written for D32BASIC. Dragon programs that lay out their screen expect 32 columns.

### Background sound: ZXPLAY

```
ZXPLAY [a$][,[b$][,c$]]     play these strings while the program carries on
ZXPLAY OFF                  stop
ZXBUSY(n)                   -1 while voice n (1 to 3) is playing, else 0
```

`ZXPLAY` takes the same strings as `PLAY`, but doesn't wait: the program goes straight on, and the frame interrupt changes the notes. It has the Next's second AY chip to itself, so `PLAY` and `SOUND` still work, at the same time.

These are for `ZXPLAY` strings only (`PLAY` gives `?FC ERROR`):

| Command | Meaning |
| --- | --- |
| `R` | Repeat: play this voice's string again from its start, for ever. Anything after it is ignored |
| `S`n | Sound: 1 to 31 make the notes noise, from a hiss (1) to a rumble (31); 0 makes them tones again |
| `P`n`.` | A dotted rest: `P4.` is as long as a note in `L4.` |

Here a march goes round for ever, and each key fires a shot over it:

```
10 ZXPLAY "T4L8O1CP8CP8E-P8CP8R"
20 IF INKEY$="" THEN 20
30 ZXPLAY ,,"T8S3L16V31CV25CS12V18CV8C"
40 GOTO 20
```

- A voice whose string is left out carries on, as voices 1 and 2 do in line 30. An empty string `""` silences its voice, and a new string replaces what the voice was playing at once.
- Voices started together stay in step at any tempo, whatever the lengths of their notes. A note starts with a frame, 50 a second, and lasts at least one. Where `PLAY` makes every note a whole number of frames, `ZXPLAY` takes what that adds off the next one, so a tune can be a little shorter than in `PLAY`. Each voice repeats on its own, so give their strings the same length if they should go round together.
- `O`, `V`, `L`, `T` and `S` are kept from one `ZXPLAY` to the next, apart from `PLAY`'s own. `RUN` sets them back to `O3`, `V15`, `L4`, `T2` and `S0`.
- The chip has one noise maker, so voices that make noise together have the pitch of the last one to start a note.
- The strings are read when `ZXPLAY` runs, so mistakes are reported there, and changing a variable used by `X` or `=` later makes no difference.
- The music keeps time while files are read or written, though a note may start a moment late.
- A voice can have 250 notes and rests, counting those in `X` strings: `?OM ERROR` for more. For a longer tune, start the next part when `ZXBUSY(1)` is 0.

### Recorded sound: ZXSAMPLE

```
ZXSAMPLE n,"name"           sound n (0 to 31) from a .WAV file
ZXSAMPLE n[,[r][,t]]        play sound n, at rate r, t times
ZXSAMPLE OFF                stop
ZXBUSY(0)                   -1 while a sound is playing, else 0
```

Speech, or any recorded sound, while the program carries on:

```
10 ZXSAMPLE 1,"HELLO"
20 ZXSAMPLE 1
30 IF ZXBUSY(0) THEN 30
40 ZXSAMPLE 1,16000,3
```

- **Files** are ordinary uncompressed (PCM) `.WAV` files, 8 or 16 bits, mono or stereo (the left side is used), from 500 to 65,535 samples a second. Anything else is `?FM ERROR`. `.WAV` is added when the name has no extension. Inside, a sound is 8 bits mono, at 24,000 a second at most, so 8 bits, mono, 8,000 to 11,025 a second is a good choice: it loads fastest and is clear enough for speech.
- **Memory:** a second at 8,000 takes 8K, from the same place as programs and big arrays (`?OM ERROR` if there's no room). Sounds stay through `RUN` and `LOAD`, until `NEW` or another file is loaded as the same number.
- **r** is the rate to play at, 500 to 24,000 samples a second. Faster is higher, so one recording can make several sounds. 0, or leaving it out, is as recorded.
- **t** is how many times, 1 to 255, with no gap between. 0 repeats for ever: `ZXSAMPLE 2,,0`.
- One sound plays at a time; a new one takes over at once. It is mixed with whatever `PLAY`, `SOUND` and `ZXPLAY` are playing.
- At 8,000 samples a second it takes about a sixteenth of the program's speed at 28 MHz, and nearly half at 3.5 MHz.
- A sound pauses while a file is being read or written, so load everything first. Opening the settings (GRAPH) stops it.

`ZXPLAY` and `ZXSAMPLE` stop at `RUN`, `NEW`, an error or BREAK. When a program just ends, they play on.

### ZXREG: the Next's registers

```
ZXREG r,v               set register r to v (0 to 255 each)
ZXREG(r)                read register r
```

`ZXREG` is for what the other commands don't cover. The registers are listed in the Next's [NextREG documentation](https://gitlab.com/thesmog358/tbblue/-/blob/master/docs/extra-hw/io-port-system/registers.txt). `PRINT ZXREG(1)` gives the core's version, 51 for 3.03. `ZXREG(31)` is the line of the display being drawn at that moment (its low 8 bits), which shows how much of a frame a piece of program takes. Registers that would stop D32BASIC working can be read but give `?FC ERROR` when set: reset, machine type, the memory map and interrupts (2 to 4, 16, 32, 34, 35, 80 to 87, 140, 142, 143, 184 to 187 and 192 to 223). In `ZXCOPPER`, r is up to 127. Nothing puts a register back when the program ends, so do that yourself, or start D32BASIC again.

### File errors that don't stop the program: ZXERROR, and ZXVER

```
ZXERROR ON              a file error only abandons its statement
ZXERROR OFF             it stops the program again, as after RUN
ZXERROR(0)              the last file error's code, or 0
ZXVER                   the version of D32BASIC
```

Without it, a missing or protected file stops the program, or with `ERROR GOTO` sends it to another line, and an error always hides the sprites and tiles, stops the sound and forgets every `GOSUB` and `FOR`. After `ZXERROR ON` a file error leaves all that alone. The statement it happened in does nothing more, and the program goes on with the next one:

```
10 ZXERROR ON:FREAD "SCORES",FROM 0,FOR 5;A$
20 E=ZXERROR(0):IF E=160 THEN A$="00000" ELSE IF E THEN PRINT "CARD ERROR";E
```

`ZXERROR(0)` gives the code `ERR` would (160 is `?NE ERROR`, no such file) and then goes back to 0, so ask once and keep the answer. An `IF` whose condition has the error counts as false. To see whether a file is there, `X=LOF(F$):IF ZXERROR(0)=0 THEN` ...

It is only for file errors, which are `?NE`, `?DF`, `?FS`, `?PT`, `?FE` and `?TF`, and `?IO`, which any other trouble with the SD card gives. Mistakes in a program still stop it, or go to `ERROR GOTO`'s line, as before. So does a file error in a line typed directly, or one that comes after `LOAD` has started to replace the program.

`ZXVER` is 2.1 in this version. In 2.0 and earlier the word is only a variable called `ZX`, so `IF ZXVER<2.1 THEN PRINT "NEEDS D32BASIC 2.1":END` works in all of them.

## Settings

Press GRAPH at any time, even while a program is running, to open the settings screen. Leave it with BREAK, or with ENTER to save the settings for next time. A running program's screen is put back and the program carries on.

| Key | Setting | Choices |
| --- | --- | --- |
| 1 | Files folder | Any folder, for example `C:/DRAGON/`. `SAVE`, `LOAD`, `MERGE`, `DIR`, `KILL`, `RENAME` and data files all use it. Leave it empty for the folder D32BASIC.NEX started from. A folder that does not exist is refused. |
| 2 | Unsupported commands | ERROR (the default) gives `?SN ERROR`. IGNORE skips the statement and carries on, so a program that uses `DRIVE` or `EXEC` in passing still runs. Unsupported functions still give `?FC ERROR`. |
| 3 | CPU speed | 28 (the default), 14, 7 or 3.5 MHz. Slower speeds suit programs that time themselves with `FOR` loops. `PLAY`, `SOUND` and `TIMER` keep Dragon time at any speed. |
| 4 | Mouse as joystick | NO (the default), RIGHT or LEFT: the mouse stands in for that joystick, with every value from 0 to 63. See Fire buttons, held keys and the mouse. |
| 5 | Mouse speed | 1 (a quarter of the usual speed) to 9 (four times), and 5 to start with. It counts for `JOYSTK(4)` and `(5)` as well as for the mouse as a joystick. |
| 6 | Mouse dead zone | NO (the default), SMALL or LARGE: how far the mouse has to move before it leaves the joystick's centre. |

The settings are saved in `D32BASIC.CFG`, a small text file beside D32BASIC.NEX, and read each time D32BASIC starts. It can be edited on a PC:

```
FOLDER=C:/DRAGON/
UNSUPPORTED=ERROR
SPEED=28
MOUSE=NO
MOUSESPEED=5
DEADZONE=NO
```

## Error messages

Errors show as a two-letter code, such as `?SN ERROR IN 120`, exactly as on a Dragon. The program stops; `CONT` will not carry on after an error.

| Code | Meaning |
| --- | --- |
| NF | `NEXT` without a matching `FOR` |
| SN | Syntax error, or a command that is not available |
| RG | `RETURN` without `GOSUB` |
| OD | `READ` ran out of `DATA` |
| FC | A value out of range for a function or statement (also `USR`) |
| OV | A number too big |
| OM | Out of memory |
| UL | `GOTO`, `GOSUB` or `RUN` to a line that does not exist |
| BS | An array subscript out of range |
| DD | An array dimensioned twice |
| /0 | Division by zero |
| ID | A statement that only works in a program (`DEF FN`, `INPUT`) typed directly |
| TM | A string where a number was needed, or the other way round |
| OS | Out of string space: use `CLEAR` to make more |
| LS | A string longer than 255 characters |
| ST | A string expression too complicated |
| CN | `CONT` when the program cannot carry on |
| UF | `FN` with a function that was never defined |
| FD | Bad data in a file, such as text read into a number |
| AO | `OPEN` when a data file is already open |
| DN | A device number other than 0, -1 or -2 |
| IO | An SD card error not covered below |
| FM | Wrong file mode, such as `INPUT #-1` from a file opened with "O" |
| NO | Reading or writing a data file that is not open |
| IE | `INPUT #-1` past the end of the file |
| DS | A line with no line number in a text file being loaded |
| NE | File or folder not found |
| FE | The file or folder already exists (COPY, CREATE, MKDIR, `RENAME`) |
| DF | The SD card is full |
| FS | A bad file name |
| PT | The file is read-only or access was denied |
| FE | FREAD or FLREAD past the end of a file (ERR 154; the FE above is ERR 158) |
| TF | Too many random-access files in use (more than 10) |

## Quirks and differences from a Dragon

D32BASIC runs Dragon BASIC programs, not Dragon machine code, and it runs on different hardware. Everything a BASIC program can see behaves as on a Dragon except for the points below.

### Speed

Programs run much faster than on a Dragon, because the Next's CPU runs at 28 MHz. Delay loops such as `FOR I=1 TO 500:NEXT` are over sooner, so games that time themselves that way may be too fast. Lower the CPU speed in the settings (press GRAPH) for those. `TIMER`, `PLAY` and `SOUND` keep the Dragon's timing, so programs that use them for timing run at the right speed.

The first time a line runs, D32BASIC converts it to a form it can run faster, and uses that from then on, so loops and subroutines gain most. You don't have to do anything, and `LIST`, `EDIT` and `SAVE` see the program just as you typed it. Sums, comparisons, arrays of numbers, `IF`, `GOTO`, `GOSUB`, `ON`, `FOR` and `NEXT` gain; `PRINT`, strings and graphics hardly change. Sums are quickest with whole numbers and simple fractions such as .5, and dividing by 2, 4, 8 and so on is much quicker than dividing by other numbers. Changing the program, `RUN` and `CLEAR` start the converting again. The converted lines use the Next's spare memory, about twice the size of the lines themselves, and give it back if an array, a string or a screen needs it. With `TRON`, no line is converted.

### Memory, PEEK and POKE

- `PEEK` and `POKE` take Dragon addresses. 1024-1535 is the text screen, so `POKE 1024+P,C` puts a character on the screen just as on a Dragon. From 1536 up are the graphics pages `PCLEAR` reserved and then the program, at the same addresses as on a Dragon 32, and a `POKE` to a graphics page on show appears at once.
- 0-1023, the Dragon's system variables, is not there: `PEEK` gives 0 and `POKE` does nothing, except for 135 and 337-345, which tell which keys are down (see Fire buttons, held keys and the mouse). Programs that read them (for example `PEEK(25)` for the start of the program) will not work.
- 32768 and up is the Next's own memory, where the variables, strings and part of the program actually are. `VARPTR` gives the same address as on a Dragon 32, and variables are laid out byte for byte as on a Dragon, so `PEEK(VARPTR(A))` works. The one difference: addresses stored inside memory (a string's address in its variable, the links between program lines) are the Next's own, which are higher. They still work with PEEK, because 32768 and up is left as it is. In a program longer than 8K, use `VARPTR` on a string just before you PEEK or POKE its text, as only part of the program is there at a time.
- `POKE` to 65280 (&HFF00) and above is ignored, so the usual hardware pokes (`POKE 65495,0` for double speed, the SAM and PIA registers) are harmless and do nothing. `PEEK(65280)` gives the fire buttons, as on a Dragon.
- The program has memory of its own: about 220K on a Next with 1 MB, and about 1,200K with 2 MB or more. `MEM` shows the room left for variables, arrays and strings, about 24K at the start. It doesn't change with the size of the program or with `PCLEAR`.
- A number array that would leave less than 8K of that room goes to other memory by itself, and works the same. One array can have up to 65,535 elements. `MEM` doesn't count that memory.
- `CLEAR n` with n of 8192 or more puts the strings in other memory too, so they take nothing from `MEM`. n can be as large as the Next's memory allows; `?OM ERROR` means it is too much. Short strings take a little more room than their length there. Each string variable or array element still takes a few bytes of `MEM`, so about 4,500 strings is the most.
- Programs, arrays and strings share the same 220K or 1,200K.
- A program over 64K saves and loads like any other, but it is too big for a real Dragon.
- `CLEAR n,address` takes a Dragon address too, so CLEAR 200,&H7000 reserves the same room as on a Dragon. An address below 1536 only sets the string space and leaves the top of memory where it is, instead of giving `?OM ERROR`.

### Machine code

- `USR` always gives `?FC ERROR`, and `EXEC` gives `?SN ERROR`. `DEF USR` is accepted so that programs that set it up still get going.
- `CLOADM` and `CSAVEM` give `?SN ERROR`.

### Cassette, printer and disk

- There is no cassette. `CSAVE`/`CLOAD` and device `#-1` use files on the SD card instead, and `AUDIO` and `MOTOR` do nothing.
- There is no printer: `LLIST` and `PRINT #-2` output is thrown away.
- DragonDOS's drive and sector commands (`DRIVE`, `DSKINIT`, `BACKUP`, `BOOT`, `SREAD`, `SWRITE`) are not available: an SD card has no drives or sectors to work on. `PROTECT` and `VERIFY` are accepted and do nothing.
- Programs and data files live in the files folder chosen in the settings (GRAPH), or the folder D32BASIC was started from.

### Sound

- Sound comes from the AY chip (one channel, or one per voice for PLAY with several strings), so it is a pure square wave and sounds cleaner than a Dragon. Pitch and timing match exactly.
- `PLAY`'s 32 volume levels are mapped onto the AY's 16 by loudness, so some neighbouring volumes sound the same.

### Keyboard and joysticks

- Keys follow the Next's keycaps rather than the Dragon's layout. See The keyboard above.
- SHIFT+@ (pause) is CAPS SHIFT+2.
- The Next's joysticks are digital, so `JOYSTK` gives only 0, 31 or 63 for each direction. A mouse can stand in for one, with every value from 0 to 63 (see Settings). `JOYSTK(0)` and `JOYSTK(1)` read Next port 1, `JOYSTK(2)` and `JOYSTK(3)` port 2. D32BASIC switches both ports to Kempston mode at start-up.

### Display

- The display is drawn on the Next's Layer 2, so colours are the Next's closest matches to the Dragon's.
- Tricks that program the Dragon's video chip directly (via `POKE` to the SAM or the PIA) do nothing, because those `POKE`s are ignored.

### Extras

- `BYE`, typed as a direct command, resets the Next to NextZXOS.
- `TIMER=n` and `DEF USR` are accepted, as on a Dragon.
