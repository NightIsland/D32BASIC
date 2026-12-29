# D32BASIC

Dragon 32 BASIC for the ZX Spectrum Next.

D32BASIC is a native Z80N reimplementation of the Dragon 32's Microsoft
Extended Color BASIC, delivered as a `.NEX` program, in the same spirit as the
Next's BBC BASIC: type Dragon BASIC programs, run them, and save and load them
on the SD card. It aims to run Dragon BASIC *programs* (not Dragon machine-code
software), with the authentic 32x16 green screen, PMODE graphics, `PLAY` and
`SOUND`, and it adds the Next's own hardware: 256-colour screens, sprites, tiles,
scrolling, the Copper, the DMA and the mouse.

**Status:** version 2.1, checked on a real Next (KS3).

## What it does

**All of Dragon BASIC.** You can type, edit, run, save and load Dragon BASIC
programs: the whole core language, PMODE graphics (`PSET`, `LINE`, `CIRCLE`,
`PAINT`, `DRAW`, `GET`/`PUT`, `PCOPY` and the rest, byte-identical to a Dragon),
the text-screen block graphics, `PLAY` and `SOUND` on the AY chip, `EDIT`,
`LINE INPUT`, `JOYSTK`, and SD card files (`SAVE`, `LOAD`, `MERGE`, `DIR`,
`KILL`, `RENAME`, and data files through `OPEN`/`PRINT #-1`/`INPUT #-1`).
The GRAPH key opens a settings screen for the files folder (on any drive), the
CPU speed, the mouse and whether unsupported commands are skipped.

**The DragonDOS extras** (since 1.1): `ERROR GOTO`, `ERR`, `ERL`, `SWAP`,
`AUTO`, `BEEP`, `WAIT`, `CHAIN`, `COPY`, `FREE`, `HIMEM`, `FRE$`,
random-access files (`CREATE`, `FREAD`, `FWRITE`, `FLREAD`, `LOF`, `LOC`)
and two folder commands of our own, `CD` and `MKDIR`; see
[docs/dragondos.md](docs/dragondos.md).

**The Next's hardware** (since 1.2, with much more in 2.0 and 2.1). Each extension uses
something a Dragon refuses, so Dragon programs are not affected; see
[docs/next-extensions.md](docs/next-extensions.md).

| | |
|---|---|
| Screens | `PMODE 5` (256x192, 256 colours), `PMODE 6` (320x256, 256 colours) and `PMODE 7` (640x256, 16 colours), with four screens each; `ZXPALETTE`; `ZXLOAD` and `ZXSAVE` for pictures |
| Moving things | 128 hardware sprites (`ZXSPRITE`, `ZXHIT`), `ZXCOPY` with the DMA, tiles (`ZXTILE`, `ZXMAP`), `ZXSCROLL`, and the Copper (`ZXCOPPER`) |
| Text | `ZXPRINT` on graphics screens, and `ZXWIDTH` for 40 or 80 columns |
| Controls | the mouse and fire buttons (`JOYSTK`), held keys (`ZXKEY`), and the mouse as a Dragon joystick |
| Sound | `PLAY A$,B$,C$` in three voices, music and effects in the background (`ZXPLAY`) and recorded sound from `.WAV` files (`ZXSAMPLE`) |
| Memory | programs, arrays and strings in the Next's extra memory: about 220K with 1 MB, or 1,200K with 2 MB |
| Speed | each line is converted the first time it runs, so programs that calculate run two to six times faster than in 1.2, and whole-number sums quicker again in 2.1 |

It comes with a Copper editor written in D32BASIC, and a short example of background
and recorded sound: see [programs](programs/README.md).

## Using it

Download `D32BASIC.NEX` from the
[latest release](https://github.com/NightIsland/D32BASIC/releases/latest), copy
it to your SD card and run it from the NextZXOS browser. Put `COPEDIT.BAS`, the
Copper editor, in the same folder if you want it. `BYE` returns to NextZXOS. The
[user guide](docs/user-guide.md) covers every command.

## Building

You need [sjasmplus](https://github.com/z00m128/sjasmplus) on your `PATH`.

    make                 # build/d32basic.nex

## Testing

Every feature is checked against a real Dragon BASIC ROM. Each test case in
`tests/cases/` is typed into both the real ROM (run headless by a small 6809
emulator, `tools/oracle/`) and our `.NEX` (run headless in
[jnext](https://github.com/jorgegv/jnext)), and the printed output must match
exactly. The expected outputs from the real ROM are committed in
`tests/expected/`, so running the tests only needs jnext.

    make test            # run all cases (needs jnext; JNEXT=/path/to/jnext)
    make plumbing        # check the harness itself

See [docs/testing.md](docs/testing.md) for how to set up the tools and how to
regenerate expected output.

## Documentation

* [docs/user-guide.md](docs/user-guide.md): the user guide, covering every command (also attached to each release as a PDF)
* [docs/architecture.md](docs/architecture.md): design decisions
* [docs/spec/tokens.md](docs/spec/tokens.md): the token table (byte compatible with the Dragon)
* [docs/spec/float.md](docs/spec/float.md): the floating point format and maths
* [docs/spec/memory-map.md](docs/spec/memory-map.md): how the Next's memory, screen and hardware are used
* [docs/dragondos.md](docs/dragondos.md): the DragonDOS commands, and how they differ
* [docs/next-extensions.md](docs/next-extensions.md): the Next extensions, such as `PMODE 5`
* [docs/testing.md](docs/testing.md): the test harness
* [docs/ROADMAP.md](docs/ROADMAP.md): what was built in which version
* [docs/ks3-checklist.md](docs/ks3-checklist.md): checks to run on a real Next

## Licence

GPL v3, see [LICENSE](LICENSE).

D32BASIC contains no Microsoft or Dragon Data code. The original Dragon BASIC
source listing (published for reference and archival purposes only) is used
as a specification of behaviour, and to build a local test oracle that is
never distributed.
