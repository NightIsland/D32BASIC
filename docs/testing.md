# Testing

## How it works

A test case is a text file in `tests/cases/`. Each line is typed at the
keyboard and followed by ENTER, exactly as a person would type it. A case can
type a program and `RUN` it, or type direct commands.

The same keystrokes go to two machines:

1. **The oracle**: the real Dragon BASIC ROM, run by `tools/oracle/dragon_oracle`,
   a small headless 6809 machine. It feeds keys through the ROM's keyboard
   routine and records every character the ROM sends to the screen. Its output
   for each case is committed as `tests/expected/NAME.txt`.
2. **D32BASIC**: the TESTMODE build of the `.NEX` (`build/d32basic-test.nex`),
   run headless in jnext with no SD card image. It reads the keystrokes from
   `AUTOTYPE.TXT`, served by jnext's esxDOS stand-in, writes every character it
   prints to debug port `$10EF`, and when the input is used up and it is back at
   the prompt, writes its exit code to port `$11EF`, which ends the run.
   A backquote in the keystrokes presses GRAPH, so a case can open the
   settings screen and give it keys (`tests/next/settings.bas`).

The case passes when the two outputs are identical.

## Running

    make test                # all cases
    python3 tests/run.py 05  # cases whose names start with 05
    make plumbing            # harness self-check

`make test-unconverted` runs everything with a build that never converts a line
(`bas_comp.asm`), so the interpreter alone does all the work. The results must
be the same.

`make test-303` runs everything again with jnext's `--experimental-core-30303`,
which has core 3.03's two-dimensional DMA; without it jnext is a 3.02 core
and tests the older DMA's code. Do both after changing anything in
`ext_blit.asm` or `rt_dma.asm`. `JNEXT_ARGS` passes any options to jnext.
jnext shows a colour the Copper changes part-way along a line from the start
of a line, so check those on a real Next.

`make cardwait` checks that `ZXPLAY` keeps time while files are read. jnext's card
takes no time, so it uses builds that wait 1, 10 or 50 ms in every esxDOS call, and
times each note by jnext's clock (`tests/cardwait.py`). A build made that way can run
the other cases too: `D32_NEX=build/d32basic-wait4.nex python3 tests/run.py`.

`JNEXT` points at the jnext binary if it is not on `PATH`.

## Tools

* **sjasmplus**: `git clone https://github.com/z00m128/sjasmplus && make`.
* **jnext**: an SDL-only build is enough, and needs SDL3, zlib, libpng and
  libcurl development files:

      git clone https://github.com/jorgegv/jnext && cd jnext
      cmake -B build-sdl -DCMAKE_BUILD_TYPE=Release -DENABLE_QT_UI=OFF \
            -DENABLE_DEBUGGER=OFF -DENABLE_TESTS=OFF -DJNEXT_WERROR=OFF
      cmake --build build-sdl -j

* **lwasm** (LWTools), only needed to build the oracle ROM.

## Regenerating expected output

Only needed when you add or change a case. The preferred oracle is a genuine
Dragon 32 ROM image (16K):

    make rom D32ROM=/path/to/d32.rom            # copies it to build/oracle/d32.rom
    make expected                               # rewrites tests/expected/

Without one, build the ROM from the Dragon BASIC source listing (the
DragonBasic repository) instead:

    make rom DRAGONBASIC=/path/to/DragonBasic

`build_rom.py` assembles the 32-mode ROM from the source with lwasm. The
source is Dragon 64 BASIC, so the result is byte-identical to the Dragon 64's
first ROM (checked against a real dump), which differs from the Dragon 32 ROM
in 26 small places, mostly Dragon 64 extras and fixes. All starter cases give
the same output on both. Either way, the ROM is a local file used only for
testing. It is git-ignored and must never be committed. You can also point
`D32_ROM` at any ROM image without copying it.

For the DragonDOS commands, the oracle can also run with the 8K DragonDOS
cartridge ROM mapped at `$C000`:

    build/oracle/dragon_oracle build/oracle/d32.rom case.bas --cart ddos10.rom

It has no disk controller, so anything that needs a disk fails (`DIR`,
`FREE(1)`), but the commands that don't, such as `ERROR GOTO`, `ERR`, `ERL`,
`SWAP`, `HIMEM` and `BEEP`, behave as on a real Dragon with DragonDOS. Like
the BASIC ROM, the DragonDOS ROM stays a local file and is never committed.

The cases in `tests/dos/` are run this way: `run.py --expected` uses the
DragonDOS ROM in `D32_DOS` (default `build/oracle/ddos10.rom`) for them and
stores their output in `tests/expected/` with the others. DragonDOS always
starts a new line before an error message, where the Dragon ROM (and
D32BASIC) starts one only if the cursor isn't at the start of a line, so
`run.py` drops that extra blank line from DragonDOS's output.

The oracle stops once the input is used up and BASIC has polled the
keyboard 300 times without a key; `WAIT` polls for BREAK, so a case
shouldn't end with a `WAIT`.

## Picture tests

The Dragon ROM can't check pictures, and the Next extensions have no Dragon
to compare with, so the cases in `tests/pictures/` also check what is on the
screen. Whenever graphics leave the screen (a program ends and prints `OK`,
or `PRINT` brings the text back), the TESTMODE build writes to `SHOT_PORT`
(`$12EF`) and waits for the frame to end; the harness has jnext save a
screenshot then. The last one must match `tests/pictures/NAME.png` pixel for
pixel, and the printed output must match `NAME.txt`.

    python3 tests/run.py --bless p5draw   # store a new picture and output

A next or picture case can have a `NAME.jds` beside it, which is added to
jnext's script: `zxkey.jds` presses keys and joystick buttons, `zxmouse.jds` and `zxmspeed.jds`
answer the mouse ports, and `width40.jds` takes a picture of text (`@SHOT@`
is the file). They wait for `#` and a digit in what the case prints.

A next case with a `NAME.dac` beside it, which names a `.WAV` file in `tests/next/files`,
also checks that every sample of that file reaches the DAC, in order
(`zxsample.bas`).

Look at the picture before committing it. When a picture test fails, the
picture it got is saved in `build/pictures/` to compare.

## Writing cases

* Type only characters a Dragon keyboard has: upper case, digits and the usual
  punctuation. There is no `|`, `{`, `}`, `~` or lower case.
* Keep each case to one area of the language so a failure points somewhere.
* Avoid anything that depends on timing (`TIMER`, `INKEY$` loops) or on
  machine addresses (`PEEK`/`POKE`/`VARPTR` values) or the exact value of
  `MEM`, which are not meant to match.
* Look at the generated expected output before committing it: it is what a
  real Dragon does, quirks included, and our code has to reproduce it.
