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
4. **Next extensions** *(first phases done: version 1.2, checked on a KS3 Next)*, in small phases, each using only values a Dragon
   refuses so no Dragon program changes: `PMODE 5` (256x192 in 256 colours,
   *done*), `ZXLOAD`/`ZXSAVE` for screen pictures (*done*), `PLAY` with three
   voices (*done*), a mouse through `JOYSTK` (*done*), `ZXPALETTE` (*done*), `PMODE 6` and `7` (320x256
   and 640x256, *done*), hardware sprites (`ZXSPRITE`, *done*), and `ZXWIDTH 40`/`80` (*done*). New
   keywords start with `ZX`. Next in order: room for their code (an overlay
   page, now code pages, *done*), `ZXPALETTE` (*done*), `ZXSPRITE` (*done*), then
   three-voice `PLAY` (*done*). After that, BASIC's memory in the Next's
   banks: PMODE 0-4 pages (*done*), programs (*done*), strings and
   arrays (*done*); then `PMODE 6` and `7` (*done*); then the DMA, tiles and the Copper:
   `ZXCOPY`, `ZXTILE`, `ZXMAP`, `ZXSCROLL`, `ZXCOPPER` and `ZXREG` (*done*); then fire buttons and held keys (`ZXKEY`), the mouse,
   `ZXPRINT` and `ZXWIDTH` (*done*); then a Copper editor that runs on the
   Next, `programs/COPEDIT.BAS` (*done*). See [next-extensions.md](next-extensions.md).
5. **Speed** *(done)*: quicker numbers and variables, then lines converted the first
   time they run (`bas_comp.asm`). A compiler for programs that run without D32BASIC was
   considered and dropped.
