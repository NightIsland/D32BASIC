# Roadmap

1. **Foundations** *(done)*: repo, toolchain, `.NEX` build, the oracle
   and test harness, and specs for tokens, floating point and the memory map.
2. **Core language** *(done)*: line editor, tokeniser and `LIST`; expressions,
   variables, strings and arrays (with garbage collection); control flow;
   `PRINT`/`INPUT`; maths and string functions; the 32x16 text screen and
   keyboard. Also `PRINT USING`, `DEF FN`, `RENUM` and `DEL`.
3. **Finish the MVP** *(done: version 1.0, checked on a KS3 Next)*: SD file
   commands (`SAVE`, `LOAD`, `MERGE`, `DIR`, `KILL`, `RENAME`) and data files
   (`OPEN`, `CLOSE`, `PRINT #`, `INPUT #`, `EOF`); PMODE graphics (`PCLS`,
   `PSET`, `LINE`, `CIRCLE`, `PAINT`, `DRAW`, `GET`/`PUT`, `PCOPY`); `PLAY`
   and `SOUND` on the AY chip; the text-screen block graphics (`SET`,
   `RESET`, `POINT`), `EDIT`, `LINE INPUT`, `JOYSTK`; checks on a real Next;
   a release `.NEX`; the settings screen on the GRAPH key.
3b. **DragonDOS extras** *(done: version 1.1, checked on a KS3 Next)*: the DragonDOS BASIC
   commands that make sense on an SD card: `ERROR GOTO`, `ERR`, `ERL`,
   `SWAP`, `AUTO`, `BEEP`, `WAIT`, `CHAIN`, `COPY`, `FREE`, `HIMEM`, `FRE$`,
   random-access files (`CREATE`, `FREAD`, `FWRITE`, `FLREAD`, `LOF`,
   `LOC`), with `PROTECT` and `VERIFY` accepted; plus `CD` and `MKDIR`. Those
   that need no disk are checked against the real DragonDOS 1.0 ROM. See
   [dragondos.md](dragondos.md).
4. **First Next extensions** *(done: version 1.2, checked on a KS3 Next)*, each
   using only values a Dragon refuses, so no Dragon program changes. New keywords
   start with `ZX`. `PMODE 5` (256x192 in 256 colours), `ZXLOAD`/`ZXSAVE` for
   pictures, `ZXPALETTE`, hardware sprites (`ZXSPRITE`, `ZXHIT`) and `PLAY` with
   three voices. See [next-extensions.md](next-extensions.md).
5. **A development platform for the Next** *(done: version 2.0, checked on a KS3
   Next)*:
   * **Memory:** the PMODE 0-4 pages, programs, arrays and strings in the Next's
     banks, and D32BASIC's own code in switched pages.
   * **Graphics:** `PMODE 6` and `7` (320x256 and 640x256); four screens in PMODE 5
     to 7; the DMA (`ZXCOPY`), tiles (`ZXTILE`, `ZXMAP`), `ZXSCROLL`, the Copper
     (`ZXCOPPER`) and `ZXREG`.
   * **Controls and text:** the mouse and fire buttons through `JOYSTK`, held keys
     (`ZXKEY`), `ZXPRINT` and `ZXWIDTH 40`/`80`.
   * **Tools:** a Copper editor that runs on the Next, `programs/COPEDIT.BAS`.
   * **Speed:** quicker numbers and variables, and lines converted the first time
     they run (`bas_comp.asm`). A compiler for programs that run without D32BASIC
     was considered and dropped.

6. **Sound for games** *(done: version 2.1, checked on a KS3 Next)*: `ZXPLAY`, music and effects while
   the program runs, on the second AY chip, and `ZXSAMPLE`, recorded sound from `.WAV`
   files. Programs saved as text load about 17 times as fast as in 2.0.
7. **What the first games asked for** *(done: version 2.1, checked on a KS3 Next)*: the `ZX` statements
   games use most are converted with their lines and run about four times as fast,
   `ZXCOPPER` changes its list in place, and arrays are found quicker. Blocks of
   colours for sprites, strings for `ZXTILE` boxes and `ZXPALETTE`, `ZXCOPY` from beyond the
   edges, voices of `ZXPLAY` that stay in step, `ZXERROR` and `ZXVER`.

Ideas for later, none of them decided: sprites that move by themselves or in groups,
and loading the Next's sprite and tile files.
