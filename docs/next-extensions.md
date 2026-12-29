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

| Phase | Extension | Since |
|---|---|---|
| 4a | `PMODE 5`: 256x192 in 256 colours, with four screens (two in 1.2) | 1.2 |
| 4b | `PLAY A$,B$,C$`: three voices | 1.2 |
| 4c | A mouse through `JOYSTK(4)` to `JOYSTK(6)`, fire buttons through `JOYSTK(7)` and `(8)`, and held keys: `ZXKEY` | 2.0 |
| 4d | `ZXPALETTE`: choose the colours of PMODE 5 | 1.2 |
| 4e | `PMODE 6` and `7`: 320x256 in 256 colours and 640x256 in 16 | 2.0 |
| 4f | Hardware sprites: `ZXSPRITE` and `ZXHIT` | 1.2 |
| 4g | `ZXWIDTH 40` and `ZXWIDTH 80` | 2.0 |
| 4h | Text on graphics screens: `ZXPRINT` | 2.0 |
| 5a | `ZXCOPY` and screens 3 and 4, using the DMA | 2.0 |
| 5b | Tiles and scrolling: `ZXTILE`, `ZXMAP` and `ZXSCROLL` | 2.0 |
| 5c | The Copper and the Next's registers: `ZXCOPPER` and `ZXREG` | 2.0 |
| 5d | `ZXCOPPER "name"`, and a Copper editor written in D32BASIC | 2.0 |
| 5e | `ZXPLAY`: music and effects while the program runs | not released yet |
| 5f | `ZXSAMPLE`: recorded sound from `.WAV` files | not released yet |
| 5g | `ZXERROR` and `ZXVER`; blocks of colours for sprites, strings for `ZXTILE` boxes and `ZXPALETTE`, and `ZXCOPY` from beyond the edges | not released yet |
| 4a+ | `ZXLOAD` and `ZXSAVE`: Next picture files (`.SL2`) in and out of a PMODE 5, 6 or 7 screen (PMODE 5 only in 1.2) | 1.2 |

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

### Two screens, or four

Most programs need two PMODE 5 screens, 1 and 2. `PMODE 5,1` or `PMODE 5,2` chooses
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

There are screens 3 and 4 as well: see [ZXCOPY](#zxcopy-and-four-screens).

`PCOPY 1 TO 2` (or `2 TO 1`) copies a whole PMODE 5 screen. In `PMODE 5`,
`PCOPY` only knows the PMODE 5 screens, 1 to 4; to copy the Dragon's graphics pages, go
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

`ZXLOAD` loads a Next `.SL2` picture into PMODE 5 screen 1 to 4, and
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
* **Four screens** each, used just as in PMODE 5. PMODE 6 and 7 share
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
    ZXPALETTE c,a$          colours c, c+1 and so on from the characters of a$
    ZXPALETTE c             colour c as at the start
    ZXPALETTE               every colour as at the start

`c` and `n` are 0 to 255. The Next makes 512 colours from 8 levels each of
red, green and blue, and any of the 256 PMODE 5 colours can be any of them.
A change shows at once on everything already drawn in that colour, which
makes fades and colour cycling quick (5,2,2 and 5,2,3 come out as
5,3,2 and 5,3,3, because the Next uses it for see-through):

    10 PMODE 5,1:PCLS:SCREEN 1
    20 FOR R=7 TO 1 STEP -1:CIRCLE(128,96),R*12,R:PAINT(128,96),R,R:NEXT
    30 FOR S=0 TO 6:FOR C=1 TO 7:ZXPALETTE C,(C+S) AND 7,0,7-((C+S) AND 7):NEXT
    40 FOR I=1 TO 50:NEXT:NEXT:GOTO 30

With a string, each character's code is a standard colour n, so one statement can change
many colours: with `A$=CHR$(224)+CHR$(28)+CHR$(3)`,
`ZXPALETTE 10,A$` makes colours 10, 11 and 12 red, green and blue.

`ZXPALETTE` changes the colours of PMODE 5 and 6, or in PMODE 7 that mode's
own 16 (c is 0 to 15 then): the text screen and PMODE 0 to 4 keep the
Dragon's colours. The colours stay changed after `PMODE`,
`PCLS` and `RUN`, until `ZXPALETTE` alone puts them back. Anything out of
range is `?FC ERROR`.

## Sprites: ZXSPRITE and ZXHIT

    ZXSPRITE p,(x,y),GET        picture p from the PMODE 5 screen
    ZXSPRITE s,(x,y)[,p[,f[,b]]]    show or move sprite s
    ZXSPRITE s,p[,f[,b]]        change sprite s's picture without moving it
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

b (0 to 15) moves the sprite's colours on by b blocks of 16: with b=2, colour 5 of the
picture shows as colour 37. So one picture can make sprites of several colours, and a
hit can flash with one statement. It too is kept until changed.

Where sprites overlap, the one with the higher number is in front.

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

## ZXCOPY and four screens

PMODE 5, 6 and 7 have four screens each. `PMODE 5,3` and `PMODE 5,4` (and the
same in 6 and 7, which share theirs) work as 1 and 2 do: draw on them, show
them, `PCOPY` to and from them, `ZXLOAD` into them. Screens 3 and 4 take
their memory, 48K or 80K each, from the same place as programs and big
arrays the first time they are used (`?OM ERROR` if there's no room), start
black, and give it back at `NEW`.

    ZXCOPY [s,](x1,y1)-(x2,y2) TO [d,](x,y)[,c]

`ZXCOPY` copies the box x1,y1 to x2,y2 of screen s, so that its top left
corner is at x,y on screen d. Without s or d it is the screen being drawn
on. With c, points of colour c are left out, so what was there shows through.
Any of the numbers can be negative or beyond the far edges: only what is on
both screens is copied, so a box can hang over the edge of either. The two boxes can overlap.

Together they make animation simple. Here screen 3 is the background and
screen 4 has the pictures:

    10 PMODE 5,4:PCLS:CIRCLE(20,20),18,252:PAINT(20,20),252,252
    20 PMODE 5,3:PCLS 3:FOR I=0 TO 11:LINE(I*22,I*16)-(I*22+20,I*16+14),PSET,BF:NEXT
    30 S=1:SCREEN 1:FOR X=-40 TO 255 STEP 2:S=3-S:PMODE 5,S:PCOPY 3 TO S
    40 ZXCOPY 4,(0,0)-(40,40) TO (X,70),0:SCREEN 1:NEXT:GOTO 30

In PMODE 7 two points share a byte, so `ZXCOPY` rounds x1 and x down to even
numbers and x2 up to an odd one, and leaves out a pair of points only when
both are colour c. In PMODE 0 to 4 `ZXCOPY` is `?FC ERROR`.

`ZXCOPY`, `PCOPY`, `PCLS`, `LINE`'s filled boxes, `GET` and `PUT` use the Next's
DMA. With core 3.03 or later they use its new two-dimensional DMA (zxnDDMA),
found by itself at start-up. In an emulator, 80K PMODE 6 screens take:

| | core 3.03 | before |
|---|---|---|
| `PCLS` | 7 ms | 27 ms |
| `PCOPY` | 13 ms (16 ms on a KS3) | 32 ms |

## Tiles: ZXTILE and ZXMAP

    ZXTILE t,(x,y),GET                  tile t from the screen being drawn on
    ZXTILE (x,y),t[,f[,b]]              put tile t in cell x,y
    ZXTILE (x1,y1)-(x2,y2),t[,f[,b]]    fill a box of cells
    ZXTILE (x,y),a$[,f[,b]]             a row of tiles, one for each character
    ZXTILE (x1,y1)-(x2,y2),a$[,f[,b]]   the same, filling a box row by row
    ZXTILE ON[,n]                       show the tiles
    ZXTILE OFF                          hide them
    ZXMAP(x,y)                          the tile in cell x,y

The Next can draw a map of tiles, 40 cells across and 32 down, over or
behind the picture of a PMODE 5, 6 or 7 screen. A cell is 8x8 points and
holds one of 176 tiles (0 to 175). Changing a cell is one quick command,
however big the scene, and never disturbs the picture.

`ZXTILE t,(x,y),GET` takes the 8x8 points with their top left corner at x,y
as tile t, so draw or `ZXLOAD` your tiles on a screen you aren't showing. In
PMODE 7 it takes 16 points across, using every other one. A tile
has up to 15 colours from one block of 16: colours 0 to 15, 16 to 31 and so
on. The first point that isn't see-through says which block, and
the first colour of the block (0, 16, 32...) is see-through. Tiles use
PMODE 5's colours, in every mode, and follow `ZXPALETTE`.

Cell 0,0 is at the top left of the picture. In PMODE 5 the 32x24 cells from
there show; the rest are off the edges until the tiles are scrolled. The flags f are as for
sprites: 1 mirrors left to right, 2 top to bottom, and 4 turns a quarter
clockwise. b (0 to 15) draws the tile in another block of colours. Without them, a tile
shows just as it was grabbed.

With a string, each character is a tile: character code = tile number. Grab
tiles with the numbers of the characters you want to type, and a map can be
written in `DATA` lines:

    10 PMODE 5,2:PCLS:COLOR 6:LINE(0,0)-(7,7),PSET,BF:COLOR 4:LINE(0,0)-(7,7),PSET,B
    20 ZXTILE ASC("#"),(0,0),GET:ZXTILE ASC("."),(20,20),GET
    30 PMODE 5,1:PCLS 3:SCREEN 1:ZXTILE (0,0)-(39,31),ASC(".")
    40 FOR Y=0 TO 3:READ A$:ZXTILE (10,Y+8),A$:NEXT:ZXTILE ON
    50 GOTO 50
    60 DATA "########","#......#","#......#","###..###"

A row that is too long stops at the edge of the map. With a box, the characters fill it
from the top left, a row at a time, until eitherruns out. A box one cell wide is a
column: `ZXTILE (5,0)-(5,7),A$`. f and b are for all of them.

`ZXTILE ON,n` says where
the tiles go, in front of or behind the picture and the sprites:

| n | |
|---|---|
| 0 | behind the picture, which is see-through where it is colour 0 |
| 1 or left out | in front of the picture, behind the sprites |
| 2 | in front of everything |

`RUN`, `NEW`, an error and BREAK hide the tiles, but keep the map and the tile
pictures, so clear the map at the start of a program as line 30 does.

## ZXSCROLL

    ZXSCROLL (x,y)          the picture
    ZXSCROLL (x,y),1        the tiles

puts the point x,y of the picture (or of the tile map) at the top left corner.
What goes off one edge comes back at the other. Any whole numbers will do,
negative ones too. The picture itself doesn't change: drawing commands and
sprites use the same coordinates as before. The picture's scrolling works in every PMODE,
and `RUN`, `NEW`, an error and BREAK put it back to 0,0.

It changes only the registers it needs, so what `ZXREG` has set stays, such as a clip
window that hides the edges where new tiles are drawn:
`ZXREG 28,8:ZXREG 27,8:ZXREG 27,151:ZXREG 27,0:ZXREG 27,255` hides the first and last 16 points across of the tiles
in PMODE 6. Set it after `ZXTILE ON`, `PMODE` and `SCREEN`, which put the ordinary one
back.

    10 PMODE 5,1:PCLS:SCREEN 1:CIRCLE(128,96),50
    20 FOR X=0 TO 255:ZXSCROLL (X,0):FOR T=1 TO 20:NEXT T,X:GOTO 20

## ZXCOPPER: changes part-way down the screen

    ZXCOPPER y,ZXPALETTE c,...          from line y down, another colour
    ZXCOPPER y,ZXSCROLL (x,y)[,1]       from line y down, other scrolling
    ZXCOPPER y,ZXREG r,v                from line y down, a Next register
    ZXCOPPER (x,y),...                  the same, starting part-way along line y
    ZXCOPPER y OFF                      take away what was set for line y
    ZXCOPPER OFF                        take away everything
    ZXCOPPER "name"                     all the changes in a .ZXC file

The Copper is a part of the Next that follows the picture as it is drawn and
changes things on the way. You say what to change and where, once, and it
happens on every frame by itself while the program does something else. A
sky that goes from blue to red in 14 steps (red and blue have eight levels
each, and change on different lines), using one colour:

    10 PMODE 5,1:PCLS 0:SCREEN 1:CIRCLE(128,96),60:PAINT(128,96),28,5
    20 FOR Y=0 TO 191:ZXCOPPER Y,ZXPALETTE 0,Y/28,0,(209-Y)/28:NEXT
    30 GOTO 30

* y is a line of the picture, 0 to 191 in PMODE 5 and 0 to 255 in 6 and 7.
  `ZXPALETTE` there needs a colour, and can be any of `c`, `c,n` or `c,r,g,b`.
* A change lasts to the bottom of the picture or the next change of the same thing.
  Each frame starts again with the ordinary colours and scrolling.
* `ZXPALETTE` here changes the picture's colours only. Sprites and tiles keep theirs all
  the way down.
* Setting the same thing at the same place again replaces it, so a program
  can move a split by using the same y with a new `ZXSCROLL`.
* Giving something that is set already a new value is much quicker than setting it the
  first time, so set everything up before the program's main loop.
* `ZXCOPPER (x,y)` is right to within a point or two along the line, and works in steps of
  8 points across (16 in PMODE 7). In PMODE 6 x under 32, and in PMODE 7 under
  64, count as the start of the line.
* There is room for at least 230 colour changes, or more of the other kinds;
  after that it is `?OM ERROR`.
* Each `ZXCOPPER` takes effect from the next frame, so while a program is still
  setting several, the screen shows the ones it has done so far. To colour
  part of a line, set the change back first and then the start,
  or set everything before `SCREEN 1`.
* `ZXCOPPER "name"` loads the changes from a `.ZXC` file, made by the
  [Copper editor](#the-copper-editor), in place of whatever was set, and the whole
  effect appears at once. Set the file's `PMODE` first, or it is `?FC ERROR`. More
  `ZXCOPPER` statements can add to it or change it.
* Colours belong to the mode the program was in when it set them: PMODE 5
  and 6, or 7.
* It runs while a PMODE 5, 6 or 7 screen is on show. `RUN`, `NEW`, an error and BREAK take
  everything away. While it runs, `ZXPALETTE` on its own waits for the end of
  the frame.

### The Copper editor

`COPEDIT.BAS` (in [programs](../programs/README.md)) makes these files on the
Next itself. `LOAD "COPEDIT"`, `RUN`, choose fades, bars, waves and splits, watch
them over your own picture, and save. A program then needs only

    10 PMODE 6,1:ZXLOAD "HILLS"
    20 ZXCOPPER "SKY":SCREEN 1
    30 GOTO 30

### .ZXC files

| Bytes | |
|---|---|
| 16 | the text `ZXC1,m,nnn`, four spaces, CR, LF. m is the PMODE, 5 to 7, and nnn the number of changes, 000 to 480 |
| 8 for each change | line; x / 8; kind; colour or register; value, four bytes |
| the rest | ignored: the editor keeps its own notes there, as text |

| Kind | | Value |
|---|---|---|
| 0 | colour, PMODE 5 and 6 | RRRGGGBB, the last bit of blue (0 or 1), 0, 0 |
| 1 | colour, PMODE 7 | the same |
| 2 | the picture's scrolling | x, then y, two bytes each, low byte first |
| 3 | the tiles' scrolling | the same |
| 4 | register | its value, 0, 0, 0 |

They can be in any order. Of two for the same thing at the same place, the last
one counts. Anything the statements would refuse is `?FM ERROR`.

## Fire buttons, held keys and the mouse

| | Gives |
| --- | --- |
| `ZXKEY(a$)` | -1 while any of the keys in a$ is held down, else 0 |
| `JOYSTK(4)`, `JOYSTK(5)` | The mouse's position, x and y |
| `JOYSTK(6)` | The mouse's buttons: 1 left, 2 right, 4 middle, added together |
| `JOYSTK(7)`, `JOYSTK(8)` | The fire buttons of the right and the left joystick: 1 the first, 2 the second, added together |

`INKEY$` gives a key once and then waits before it repeats. `ZXKEY` says
whether a key is down at that moment, and several can be down at once, so a
program can move something for as long as you hold a key. Capitals and small
letters are the same to it. The arrow keys are `CHR$(8)` left, `CHR$(9)` right,
`CHR$(10)` down and `CHR$(94)` up, and ENTER is `CHR$(13)`.
`ZXKEY("Z"+CHR$(8))` is true for either key. It doesn't take the key away from
`INKEY$`.

    10 PMODE 5,1:PCLS:SCREEN 1:X=128:Y=96
    20 X=X+ZXKEY(CHR$(8))-ZXKEY(CHR$(9)):Y=Y+ZXKEY(CHR$(94))-ZXKEY(CHR$(10))
    30 IF X<0 THEN X=0 ELSE IF X>255 THEN X=255
    40 IF Y<0 THEN Y=0 ELSE IF Y>191 THEN Y=191
    50 PSET(X,Y,2-6*ZXKEY(" ")):GOTO 20

The mouse's position is in points of the current PMODE: 0 to 255 and 0 to 191
in PMODE 0 to 5, up to 319 and 255 in PMODE 6, and up to 639 and 255 in PMODE
7. It stops at the edges and starts in the middle. This draws with the left
button and clears with the right one:

    10 PMODE 6,1:PCLS:SCREEN 1
    20 X=JOYSTK(4):Y=JOYSTK(5):B=JOYSTK(6)
    30 IF B=1 THEN LINE(U,V)-(X,Y),PSET ELSE IF B=2 THEN PCLS
    40 U=X:V=Y:GOTO 20

**The mouse as a joystick.** The Next's joysticks are digital, but a Dragon's
could point anywhere from 0 to 63 each way, and some programs need that. Choose
MOUSE AS JOYSTICK in the settings (press GRAPH), and the mouse becomes the
right or the left joystick: `JOYSTK(0)` and `(1)`, or `(2)` and `(3)`, then
give every value from 0 to 63, and the left mouse button is the fire button.
The right mouse button puts the joystick back in the centre (31), as the mouse
has no springs to do it. If it is hard to stay there, choose a MOUSE DEAD ZONE
in the settings: the mouse then has to move a little further to leave the
centre, and every value can still be reached. MOUSE SPEED, 1 to 9, sets how far
the mouse has to go, for `JOYSTK(4)` and `(5)` too: 5 is one point for each step
of the mouse, 1 a quarter of that and 9 four times as much.
Dragon programs need no changes. A real joystick in that port still works:
while it is pushed, it counts instead of the mouse.

**Dragon programs** read these with `PEEK`, and the usual ones work:

* `PEEK(65280)` for the fire buttons: 254 for the right joystick's, 253 for the
  left's, 255 for neither. As on a Dragon, keys held down show up in it as
  well.
* `PEEK(135)`, the last key pressed.
* `PEEK(337)`, 255 when no key is down, and `PEEK(338)` to `PEEK(345)`, one for
  each column of the Dragon's keyboard. For example `PEEK(343)=223` is the left
  arrow, `PEEK(344)=223` the right, `PEEK(341)=223` up, `PEEK(342)=223` down
  and `PEEK(345)=223` the space bar.
* `POKE 337,255` (or 338 to 345) makes a key that is held down count again for
  `INKEY$`.

## Text on graphics screens: ZXPRINT

    ZXPRINT (x,y),expression[,c[,b]]

This prints a string or a number on the PMODE 0 to 7 screen being drawn on,
with its top left corner at the point x,y. c is its colour (`COLOR`'s
foreground without it), and b a colour for the background. Without b the
picture shows through between the letters.

    10 PMODE 6,1:PCLS 3:SCREEN 1:SC=0
    20 ZXPRINT (100,20),"Hello, Dragon!",255
    30 SC=SC+1:ZXPRINT (100,40),"SCORE"+STR$(SC),252,3:GOTO 30

* A letter is 8 points across and 8 down, so a line holds 32 letters in PMODE 4
  and 5, 40 in PMODE 6 and 80 in PMODE 7. In the modes with bigger points the
  letters are bigger too: 16 of the usual coordinates across in PMODE 0 to 3,
  and 16 down in PMODE 0 and 1.
* Small letters are real ones, and `CHR$(128)` to `CHR$(255)` are the text
  screen's blocks, all in colour c.
* A number is printed as `STR$` gives it, with a space or a minus sign first.
* x and y can be anywhere, even off the screen. What doesn't fit is left out,
  and nothing moves to the next line.
* With b, new text covers the old, so a score needs no clearing first. If it
  can get shorter, add a space at the end.

## Wider text: ZXWIDTH

    ZXWIDTH 40          24 rows of 40 characters
    ZXWIDTH 80          24 rows of 80 characters
    ZXWIDTH 32          back to the Dragon's 16 rows of 32

`ZXWIDTH` clears the screen and gives you a wider one, for typing and listing
as well as for programs. Small letters show as small letters on it. The width
stays through `RUN`, `NEW` and errors until the next `ZXWIDTH`; D32BASIC always
starts with 32.

* `PRINT @` runs from 0 to 959 with 40 columns (row times 40, plus the column),
  and from 0 to 1919 with 80. Commas go to every 16th column, `TAB` and `POS`
  work across the whole width.
* `CLS` and its colours, `CHR$(128)` to `CHR$(255)`, `SCREEN 0,1`'s orange and
  the cursor work as usual. Printing is faster than on the 32-column screen.
* Sprites show over the text. Tiles, `ZXSCROLL` and `ZXCOPPER` don't change it:
  `ZXTILE ON` shows its tiles again when a graphics screen comes back.
* `SET`, `RESET`, `POINT` and `PEEK` or `POKE` from 1024 belong to the
  32-column screen, which can't be seen meanwhile.
* `ZXWIDTH` itself is for programs written for D32BASIC. Dragon programs that
  lay out their screen expect 32 columns.

## ZXREG: the Next's registers

    ZXREG r,v               set register r to v (0 to 255 each)
    ZXREG(r)                read register r

For what the other commands don't cover. The registers are listed in the Next's
[NextREG documentation](https://gitlab.com/thesmog358/tbblue/-/blob/master/docs/extra-hw/io-port-system/registers.txt).
`PRINT ZXREG(1)` gives the core's version, 51 for 3.03.
`ZXREG(31)` is the line of the display being drawn at that moment (its low 8 bits),
which shows how much of a frame a piece of program takes.
Registers that would stop D32BASIC
working can be read but give `?FC ERROR` when set: reset, machine type, the
memory map and interrupts (2 to 4, 16, 32, 34, 35, 80 to 87, 140, 142, 143,
184 to 187 and 192 to 223). In `ZXCOPPER`, r is up to 127. Nothing puts a register back when the
program ends, so do that yourself, or start D32BASIC again.

## Background sound: ZXPLAY

    ZXPLAY [a$][,[b$][,c$]]     play these strings while the program carries on
    ZXPLAY OFF                  stop
    ZXBUSY(n)                   -1 while voice n (1 to 3) is playing, else 0

`ZXPLAY` takes the same strings as `PLAY`, but doesn't wait: the program goes
straight on, and the frame interrupt changes the notes.
It has the Next's second AY chip to itself, so `PLAY` and `SOUND` still
work, at the same time.

These are for `ZXPLAY` strings only (`PLAY` gives `?FC ERROR`):

| Command | Meaning |
|---|---|
| `R` | Repeat: play this voice's string again from its start, for ever. Anything after it is ignored |
| `S`n | Sound: 1 to 31 make the notes noise, from a hiss (1) to a rumble (31); 0 makes them tones again |
| `P`n`.` | A dotted rest: `P4.` is as long as a note in `L4.` |

Here a march goes round for ever, and each key fires a shot over it:

    10 ZXPLAY "T4L8O1CP8CP8E-P8CP8R"
    20 IF INKEY$="" THEN 20
    30 ZXPLAY ,,"T8S3L16V31CV25CS12V18CV8C"
    40 GOTO 20

* A voice whose string is left out carries on, as voices 1 and 2 do in line 30.
  An empty string `""` silences its voice, and a new string replaces what the
  voice was playing at once.
* Voices started together stay in step at any tempo, whatever the lengths of their
  notes. A note starts with a frame, 50 a second, and lasts at least one. Where `PLAY`
  makes every note a whole number of frames, `ZXPLAY` takes what that adds off the next
  one, so a tune can be a little shorter than in `PLAY`. Each voice repeats on its own,
  so give their strings the same length if they should go round together.
* `O`, `V`, `L`, `T` and `S` are kept from one `ZXPLAY` to the next, apart from `PLAY`'s
  own. `RUN` sets them back to `O3`, `V15`, `L4`, `T2` and `S0`.
* The chip has one noise maker, so voices that make noise together have the
  pitch of the last one to start a note.
* The strings are read when `ZXPLAY` runs, so mistakes are reported there,
  and changing a variable used by `X` or `=` later makes no difference.
* A voice can have 250 notes and rests, counting those in `X` strings: `?OM ERROR` for more.
  For a longer tune, start the next part when `ZXBUSY(1)` is 0.
* The music keeps time while files are read or written: a note may start a moment late,
  but the tune doesn't stop or fall behind. `TIMER` does stand still while the card is busy.

## Recorded sound: ZXSAMPLE

    ZXSAMPLE n,"name"           sound n (0 to 31) from a .WAV file
    ZXSAMPLE n[,[r][,t]]        play sound n, at rate r, t times
    ZXSAMPLE OFF                stop
    ZXBUSY(0)                   -1 while a sound is playing, else 0

Speech, or any recorded sound, while the program carries on:

    10 ZXSAMPLE 1,"HELLO"
    20 ZXSAMPLE 1
    30 IF ZXBUSY(0) THEN 30
    40 ZXSAMPLE 1,16000,3

* **Files** are ordinary uncompressed (PCM) `.WAV` files, 8 or 16 bits, mono or
  stereo (the left side is used), from 500 to 65,535 samples a second. Anything else is
  `?FM ERROR`. `.WAV` is added when the name has no extension. Inside, a sound is
  8 bits mono, at 24,000 a second at most, so 8 bits, mono, 8,000 to 11,025 a second is
  a good choice: it loads fastest and is clear enough for speech.
* **Memory:** a second at 8,000 takes 8K, from the same place as programs and big
  arrays (`?OM ERROR` if there's no room). Sounds stay through `RUN` and `LOAD`, until
  `NEW` or another file is loaded as the same number.
* **r** is the rate to play at, 500 to 24,000 samples a second. Faster is higher, so one
  recording can make several sounds. 0, or leaving it out, is as recorded.
* **t** is how many times, 1 to 255, with no gap between. 0 repeats for ever: `ZXSAMPLE 2,,0`.
* One sound plays at a time; a new one takes over at once. It is mixed with
  whatever `PLAY`, `SOUND` and `ZXPLAY` are playing.
* At 8,000 samples a second it takes about a sixteenth of the program's speed at 28 MHz,
  and nearly half at 3.5 MHz.
* A sound pauses while a file is being read or written, so load everything
  first. Opening the settings (GRAPH) stops it.

`ZXPLAY` and `ZXSAMPLE` stop at `RUN`, `NEW`, an error or BREAK. When a program just ends,
they play on.

## File errors that don't stop the program: ZXERROR, and ZXVER

    ZXERROR ON              a file error only abandons its statement
    ZXERROR OFF             it stops the program again, as after RUN
    ZXERROR(0)              the last file error's code, or 0
    ZXVER                   the version of D32BASIC

Without it, a missing or protected file stops the program, or with `ERROR GOTO` sends it
to another line, and an error always hides the sprites and tiles, stops the sound and
forgets every `GOSUB` and `FOR`. After `ZXERROR ON` a file error leaves all that alone.
The statement it happened in does nothing more, and the program goes on with the next
one:

    10 ZXERROR ON:FREAD "SCORES",FROM 0,FOR 5;A$
    20 E=ZXERROR(0):IF E=160 THEN A$="00000" ELSE IF E THEN PRINT "CARD ERROR";E

`ZXERROR(0)` gives the code `ERR` would (160 is `?NE ERROR`, no such file) and then goes
back to 0, so ask once and keep the answer. An `IF` whose condition has the error counts
as false. To see whether a file is there, `X=LOF(F$):IF ZXERROR(0)=0 THEN` ...

It is only for file errors, which are `?NE`, `?DF`, `?FS`, `?PT`, `?FE` and `?TF`, and
`?IO`, which any other trouble with the SD card gives. Mistakes in a program still stop
it, or go to `ERROR GOTO`'s line, as before. So does a file error in a line typed
directly, or one that comes after `LOAD` has started to replace the program.

`ZXVER` is 2.1 in this version. In 2.0 and earlier the word is only a variable called
`ZX`, so `IF ZXVER<2.1 THEN PRINT "NEEDS D32BASIC 2.1":END` works in all of them.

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
