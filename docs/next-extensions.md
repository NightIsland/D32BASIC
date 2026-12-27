# Next extensions

D32BASIC adds Next hardware features to Dragon BASIC in small phases. Each
one only gives a meaning to something a Dragon refuses, such as `PMODE 5`,
which is `?FC ERROR` on a Dragon. So every Dragon program behaves exactly as
before, and a program that uses an extension stops with an error on a real
Dragon instead of doing something else.

Dragon keywords keep their Dragon meaning: `LOAD` only ever loads a
program. Where an extension needs a keyword of its own, its name starts with
`ZX`, such as `ZXLOAD` or `ZXSPRITE`, so Next-only lines stand out in a
listing. No Dragon or DragonDOS keyword starts with ZX.

| Phase | Extension | Status |
|---|---|---|
| 4a | `PMODE 5`: 256x192 in 256 colours, with two screens | done |
| 4b | `PLAY A$,B$,C$`: three voices | done |
| 4c | A mouse through `JOYSTK(4)` to `JOYSTK(6)` | planned |
| 4d | `ZXPALETTE`: choose the colours of PMODE 5 | done |
| 4e | `PMODE 6` and `7`: 320x256 in 256 colours and 640x256 in 16 | done |
| 4f | Hardware sprites: `ZXSPRITE` and `ZXHIT` | done |
| 4g | `ZXWIDTH 40` and `ZXWIDTH 80` | planned |
| 4a+ | `ZXLOAD` and `ZXSAVE`: Next picture files (`.SL2`) in and out of a PMODE 5, 6 or 7 screen | done |

## PMODE 5: 256 colours

`PMODE 5` is a 256x192 screen where every point can be any of 256 colours.
The coordinates are the same as in every other PMODE, x 0 to 255 and y 0 to
191, but here each one is a single point, so nothing is scaled.

    10 PMODE 5,1:PCLS:SCREEN 1
    20 FOR C=0 TO 255:COLOR C:LINE(C,0)-(C,191),PSET:NEXT
    30 GOTO 30

### Colours

| Colour | |
|---|---|
| 0 | black |
| 1 to 8 | the Dragon's colours, as in `COLOR`: green, yellow, blue, red, buff, cyan, magenta, orange |
| 9 to 255 | the Next's standard colours: the number in binary is RRRGGGBB, three bits of red, three of green and two of blue |

So a program can move from `PMODE 4` to `PMODE 5` and keep its colours, and
`ZXPALETTE` (below) can change any of them. Some
of the standard colours: 28 bright green, 224 red, 227 magenta, 252 yellow,
255 white, 146 grey, 3 blue (the Dragon's blue is 3 as well).

`PMODE 5` sets the colours to 5 (buff) on 0 (black). `COLOR`, `PCLS`,
`PSET`, `PRESET`, `CIRCLE`, `PAINT` and `DRAW`'s `C` take any colour from 0 to
255; 256 or more is `?FC ERROR`. `PPOINT(x,y)` gives the colour of a point,
0 to 255. The colour set in `SCREEN 1,1` makes no difference in this mode.

### Two screens

There are two PMODE 5 screens, 1 and 2. `PMODE 5,1` or `PMODE 5,2` chooses
the one to draw on (`PMODE 5` alone is screen 1, and `PMODE ,2` changes
screen without changing mode). `SCREEN 1` shows the screen being drawn on, as
on a Dragon.

Drawing on the screen on show appears at once. Drawing on the other screen
doesn't, so a program can draw the next picture out of sight and then show
it. When `SCREEN 1` changes from one screen to the other it waits for the
start of the next frame, so the picture never changes part-way down:

    10 PMODE 5,1:SCREEN 1:S=1:X=0
    20 S=3-S:PMODE 5,S:PCLS
    30 CIRCLE(X,96),20,X AND 255:X=X+4:IF X>255 THEN X=0
    40 SCREEN 1:GOTO 20

`PCOPY 1 TO 2` (or `2 TO 1`) copies a whole PMODE 5 screen. In `PMODE 5`,
`PCOPY` only knows screens 1 and 2; to copy the Dragon's graphics pages, go
back to `PMODE 0` to `4` first. `PCLS` clears only the screen being drawn on.

The screens are kept in the Next's own memory, not in the BASIC
workspace, so `PCLEAR`, `MEM` and the room for programs are the same as
always. `PEEK` and `POKE` don't reach the PMODE 5 screens; `PPOINT` does. Both
screens start black, and keep their pictures when you change PMODE and come
back.

### GET and PUT

`GET` and `PUT` work in PMODE 5 with one array byte for each point. The
array needs one element for every five points: a 40x40 area is 1,600 points,
so `DIM A(319)` is enough. An array that is too small gives `?FC ERROR`
before anything is copied.

`PUT`'s action works on the colour numbers:

| Action | Result |
|---|---|
| `PSET` or none | the array's colours |
| `PRESET` | the array's colours inverted (255 minus the colour) |
| `AND`, `OR` | the array's colour ANDed or ORed with the screen's |
| `NOT` | the screen's colours inverted |

`,G` makes no difference to `GET` in this mode.

### Pictures: ZXLOAD and ZXSAVE

    ZXLOAD "name"[,screen]
    ZXSAVE "name"[,screen]

`ZXLOAD` loads a Next `.SL2` picture into PMODE 5 screen 1 or 2, and
`ZXSAVE` saves one. Without a screen number they use the screen being
drawn on. `.SL2` is added when the name has no extension, and the files go
in the same folder as `SAVE`'s.

The screen doesn't have to be on show, so a program can load a picture out
of sight and show it when it is ready:

    10 PMODE 5,1:SCREEN 1:PRINT "LOADING"
    20 ZXLOAD "TITLE",2
    30 PMODE 5,2:SCREEN 1

An `.SL2` file is 49,152 bytes: 192 rows of 256 points, one byte a point,
the colour numbers as in PMODE 5. `ZXLOAD` gives `?FM ERROR` for a file of
any other length, and loads nothing. A picture made for the Next's standard
colours shows colours 1 to 8 as the Dragon's colours instead, so a dark
picture that uses them can look a little different. To show it exactly,
give colours 1 to 8 their standard colours first:

    10 FOR C=1 TO 8:ZXPALETTE C,C:NEXT
    20 PMODE 5,1:ZXLOAD "TITLE":SCREEN 1

`LOAD` and `SAVE` stay as on a Dragon: they only ever load and save
programs.

## PMODE 6 and 7: the whole display

| Mode | Points | Colours | Coordinates |
|---|---|---|---|
| `PMODE 6` | 320x256 | 256 | x 0 to 319, y 0 to 255 |
| `PMODE 7` | 640x256 | 16 | x 0 to 639, y 0 to 255 |

Both fill the display, with no border round them. They work as `PMODE 5`
does, and every graphics command works in them. The differences:

    10 PMODE 6,1:PCLS:SCREEN 1
    20 FOR R=10 TO 120 STEP 10:CIRCLE(160,128),R,R*2:NEXT
    30 LINE(0,0)-(319,255),PSET,B
    40 GOTO 40

* **Coordinates** past the edge stop at the last point, as in every PMODE.
  (y can't be over 255 at all: like a Dragon, `?FC ERROR`.)
* **Circles are round** in both. PMODE 7's points are half as wide as they are
  high, so `CIRCLE` counts its radius in rows and goes twice as many points
  across. `LINE`, `DRAW`, `GET` and `PUT` count points as they are.
* **`DRAW`** takes numbers up to 1023 in these two modes (255 in the others),
  so `BM600,128` works.
* **PMODE 6's colours** are PMODE 5's.
* **PMODE 7's colours** are 0 to 15: 0 black, 1 to 8 the Dragon's, 9 white, 10 light grey, 11 dark grey, 12 brown, 13
  dark green, 14 dark blue, 15 pink. They are its own: `ZXPALETTE` in
  PMODE 7 sets these 16, and leaves PMODE 5 and 6 alone. A colour over 15 is
  `?FC ERROR`.
* **Two screens** each, 1 and 2, used just as in PMODE 5. PMODE 6 and 7 share
  the same memory, as the Dragon's PMODEs do, so changing from one to the
  other shows the same bytes in a different way: use `PCLS`. PMODE 5's
  screens are separate and keep their pictures.
* **`GET` and `PUT`** use one array byte a point here too, stored column by
  column. In PMODE 7 `PRESET` and `NOT` give 15 minus the colour. A whole
  PMODE 6 screen fits in `DIM A(16383)`.

### Pictures

In PMODE 6 or 7, `ZXLOAD` and `ZXSAVE` use that mode's screens. The file is
81,920 bytes, in the order the Next keeps these screens: each column from
top to bottom, columns left to right, and in PMODE 7 two points a byte with
the left one in the high half. `nextraw -columns -no-palette` (with `-4bit` for
PMODE 7) from [zxnext_bmp_tools](https://github.com/stefanbylund/zxnext_bmp_tools)
makes files like that from a `.bmp`; load one with its full name,
`ZXLOAD "PIC.NXI"`. A file of the wrong length for the mode is `?FM ERROR`, so
give the `PMODE` first. In PMODE 0 to 4 they use PMODE 5's screens.

### Sprites

Sprites can go anywhere on these screens. Their coordinates are those of the
picture on show, and when `SCREEN` changes to a mode of another size the
sprites move to the same x,y there. In PMODE 7:

* x runs to 639 (-64 to 959 is allowed), and a sprite is still the same size
  on the display, so it covers 32 points across. `ZXHIT` allows for that.
* `ZXSPRITE p,(x,y),GET` takes an area 32 points across and 16 down, using every
  other point across, so the sprite is the size it was drawn.
* Sprites keep PMODE 5's colours. A picture grabbed in PMODE 7 has the colours
  PMODE 7 starts with, whatever `ZXPALETTE` has changed there.

## ZXPALETTE: choosing the colours

    ZXPALETTE c,r,g,b       colour c is red r, green g, blue b (each 0 to 7)
    ZXPALETTE c,n           colour c is the Next's standard colour n
    ZXPALETTE c             colour c as at the start
    ZXPALETTE               every colour as at the start

`c` and `n` are 0 to 255. The Next makes 512 colours from 8 levels each of
red, green and blue, and any of the 256 PMODE 5 colours can be any of them.
A change shows at once on everything already drawn in that colour, which
makes fades and colour cycling quick:

    10 PMODE 5,1:PCLS:SCREEN 1
    20 FOR R=7 TO 1 STEP -1:CIRCLE(128,96),R*12,R:PAINT(128,96),R,R:NEXT
    30 FOR S=0 TO 6:FOR C=1 TO 7:ZXPALETTE C,(C+S) AND 7,0,7-((C+S) AND 7):NEXT
    40 FOR I=1 TO 50:NEXT:NEXT:GOTO 30

`ZXPALETTE` changes the colours of PMODE 5 and 6, or in PMODE 7 that mode's
own 16 (c is 0 to 15 then): the text screen and PMODE 0 to 4 keep the
Dragon's colours. The colours stay changed after `PMODE`,
`PCLS` and `RUN`, until `ZXPALETTE` alone puts them back. Anything out of
range is `?FC ERROR`.

## Sprites: ZXSPRITE and ZXHIT

    ZXSPRITE p,(x,y),GET        picture p from the PMODE 5 screen
    ZXSPRITE s,(x,y)[,p[,f]]    show or move sprite s
    ZXSPRITE s,p[,f]            change sprite s's picture without moving it
    ZXSPRITE s OFF              hide sprite s
    ZXSPRITE OFF                hide every sprite
    ZXHIT(s)                    which sprite touches sprite s

The Next draws up to 128 sprites (0 to 127), each 16x16 points, over
everything else on the screen. Moving one never disturbs the picture under
it, so there's nothing to redraw. Sprites show over the text screen and
every PMODE, not only PMODE 5. As in `PSET` and `PUT`, a position is always
in brackets.

### Pictures

There are 64 sprite pictures (0 to 63), and any number of sprites can
show the same one. `ZXSPRITE p,(x,y),GET` copies the 16x16 points with their
top left corner at x,y on the PMODE 5 screen being drawn on (or the PMODE 6
or 7 one, in those modes) into picture p.
So you draw your sprites with `LINE`, `CIRCLE`, `PAINT`, `DRAW` and so on, or
`ZXLOAD` a sprite sheet, usually on the screen you aren't showing, and then
grab them. Colour 0 is see-through. Every picture starts empty.

### Showing and moving

`ZXSPRITE s,(x,y)` puts sprite s with its top left corner at x,y, in the
usual coordinates (0 to 255 across, 0 to 191 down). Use it again to move the
sprite. A sprite can go part-way or all the way off the edges (x and y from
-32 to 479); only what is on the picture shows.

The picture p is only needed to change it. A sprite keeps the picture it
was last given, and one that has never been given one shows picture s
(sprite 70 shows picture 6). `ZXSPRITE s,p` changes the picture without
moving the sprite, for example to animate a walk; a hidden sprite stays
hidden until it is given a position.

The flags f are added together, and are also kept until changed:

| Flag | Effect |
|---|---|
| 1 | mirror left to right |
| 2 | mirror top to bottom |
| 4 | turn a quarter clockwise |
| 8 | twice the size |
| 16 | four times the size (8 + 16: eight times) |

`ZXSPRITE s OFF` hides one sprite and `ZXSPRITE OFF` hides them all.
`RUN`, `NEW`, an error and BREAK hide them all too, so a program that stops
doesn't leave sprites over the text, and the settings screen (GRAPH) hides
them while it is open. Their pictures are kept.

    10 PMODE 5,2:PCLS:COLOR 252:CIRCLE(8,8),7:PAINT(8,8),252,252
    20 PSET(5,6,0):PSET(10,6,0):ZXSPRITE 0,(0,0),GET
    30 PMODE 4,1:PCLS:SCREEN 1,1:LINE(0,0)-(255,191),PSET
    40 FOR X=-16 TO 255 STEP 2:ZXSPRITE 0,(X,88):NEXT:GOTO 40

Sprites use the PMODE 5 colours, and `ZXPALETTE` changes them for sprites
too.

### Collisions

`ZXHIT(s)` gives the number of the lowest sprite whose box overlaps sprite
s's box, or -1 if none does (or if sprite s is hidden). The boxes are the
sprites' whole 16x16 squares (or bigger when scaled), so see-through corners
count. That is fast, and close enough for most games:

    50 H=ZXHIT(0):IF H>=0 THEN ZXSPRITE H OFF:SC=SC+1

`ZXHIT(-1)` asks the hardware instead: it is -1 if the visible points of any
two sprites have touched since it was last asked, else 0. The hardware
holds the touch until it is asked, so a program never misses one by
asking late, but it can't say which sprites touched.

## PLAY with three voices

`PLAY` takes up to three strings, separated by commas. Each one is a voice,
on its own AY channel, and they play at the same time:

    10 PLAY "T3O3L4CEGO+C","O2L2CG","O2L1C"

A Dragon gives `?SN ERROR` for a second string. With one string, `PLAY`
works exactly as on a Dragon.

* Every voice understands everything a Dragon `PLAY` string does: notes,
  `#`, `+`, `-`, `N`, `O`, `V`, `L`, dots, `P`, `X var$;` and `=var;`.
* The voices count their notes on the same 50 Hz clock, so voices whose
  notes add up to the same length stay exactly in step, however long the
  tune. `PLAY` ends when the longest voice ends; a voice that finishes
  early goes quiet.
* `O`, `V` and `L` belong to each voice and are kept until the next `PLAY`,
  just as a Dragon keeps them. The first voice's are the Dragon's own, so a
  plain `PLAY "C"` carries on from the first voice. `RUN` sets every voice
  back to `O3`, `V15`, `L4`.
* `T` is shared, so the whole tune has one tempo. Set it in the first
  string: the strings are read in order, so `T` there counts from the first
  note of every voice.
* `X` can go 8 deep in each voice (`?OM ERROR` beyond that).
* An error in any voice stops all three.

Three voices at full volume are louder than one: `V` in each string sets
the balance.
