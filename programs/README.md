# Programs

Programs written in D32BASIC. Copy them to your files folder on the SD card.

## COPEDIT.BAS: the Copper editor

`LOAD "COPEDIT"`, then `RUN`. It makes Copper effects (fading skies, bars, waves,
scrolling splits) over your own picture, and saves them as a `.ZXC` file for
`ZXCOPPER "name"` or as BASIC lines to `MERGE`. H shows the keys; the
[user guide](../docs/user-guide.md#the-copper-editor) has the rest, and
[next-extensions](../docs/next-extensions.md#zxc-files) the file format.

It writes `COPEDIT.TMP` in the files folder while it runs, and deletes it when
you quit with Q.

`COPEDIT.BAS` is plain text, so it can be read and changed on any computer. The
subroutines each have a `REM` in front:

| Lines | |
|---|---|
| 200-270 | the keys |
| 700-1010 | the panel, drawn with tiles |
| 1090-1530 | moving about, changing values, the line that explains them |
| 2000-2150 | showing the effects: write a `.ZXC` file and load it |
| 2300-2986 | working out each effect's changes |
| 3000-3760 | add, delete, copy, new, the panel's place, the full-screen view |
| 3900-4600 | input, and setting up |
| 5000-5740 | saving, loading, BASIC lines, pictures |
| 6000-6530 | picking a colour, help, quit |
| 7000-7040 | errors |
| 9000-9160 | the kinds of effect, their values, normal colours, and the presets |

## SOUNDS.BAS: background and recorded sound

A short example of `ZXPLAY` and `ZXSAMPLE`: a march and its hiss go round while the
program counts, keys 1 to 3 make effects over them, 4 stops and starts the march, and SPACE says
hello. Copy `HELLO.WAV` with it. The speech was made with
[eSpeak NG](https://github.com/espeak-ng/espeak-ng).
