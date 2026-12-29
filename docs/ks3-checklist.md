# Checks on a real Next

Everything below passes in jnext, but jnext's esxDOS stand-in, AY and
keyboard are not the real thing. These are the checks that need a real Next
(a KS3, or any Next with NextZXOS). Copy `D32BASIC.NEX` to the SD card and
start it from the Browser.

## Start-up and screen

1. The green 32x16 screen appears with the banner and `OK`, and the cursor
   blinks.
2. Typing works, including every SYMBOL SHIFT symbol (`* - = + < > " ;`
   and so on). The DELETE key and CAPS SHIFT+5 delete; CAPS SHIFT+0 toggles
   lower case (shown inverse, as on a Dragon). `BREAK` (or CAPS SHIFT+SPACE)
   stops a running program (`10 GOTO 10`, `RUN`, then BREAK). CAPS SHIFT+2
   pauses a listing or a running program until another key is pressed.
3. `BYE` returns to NextZXOS.
3a. `SCREEN 0,1` turns the text orange; `SCREEN 0,0` back to green.

## SD card files (the riskiest part)

The esxDOS calls run with interrupts off and the ROM paged in for each call.

4. `10 PRINT "HI"`, `SAVE "TEST"`, `NEW`, `LOAD "TEST"`, `LIST`.
5. `SAVE "TESTA",A` then `LOAD "TESTA"` (the ASCII form).
6. `DIR` lists the current folder. Long file names: check what `DIR` shows
   for a file with a long name (it reads entries in esxDOS's short-name mode).
7. `RENAME "TEST" TO "TEST2"`, `KILL "TEST2"`, then `DIR`.
8. `LOAD "NOPE"` gives `?NE ERROR` and the machine carries on.
9. Data files: `10 OPEN "O",#-1,"D":PRINT #-1,"ONE":CLOSE`,
   `20 OPEN "I",#-1,"D":LINE INPUT #-1,A$:PRINT A$:CLOSE`, `RUN` prints ONE.
10. A Dragon DOS `.BAS` file from a real Dragon or XRoar loads and runs.

## Graphics

11. `PMODE 4,1:PCLS:SCREEN 1,1:CIRCLE(128,96),80:PAINT(128,96),1,1`
    then a key loop, e.g. `10 PMODE 3,1:PCLS:SCREEN 1,0:FOR I=1 TO 8:CIRCLE(128,96),I*10,I:NEXT:GOTO 20` with `20 GOTO 20`.
    Check the colours and that nothing flickers or tears.

## Sound

12. `SOUND 89,20` plays middle C for about 1.6 seconds.
13. `PLAY "T4L8CDEFGABO+C"` plays a scale; `PLAY "V31C V5C"` gets quieter.

## Settings

15. GRAPH opens the settings screen; BREAK leaves it. Try it at `OK` and
    while `10 PRINT I:I=I+1:GOTO 10` runs: the program's screen comes back
    and it carries on.
16. Set a files folder that exists (1), save with ENTER, `SAVE "X"`, and
    check the file is in that folder. Start D32BASIC again: the setting is
    still there (`D32BASIC.CFG` beside the `.NEX`).
17. Set UNSUPPORTED COMMANDS to IGNORE (2): `DRIVE 1:PRINT "HI"` prints HI.
18. Set the CPU speed (3) to 3.5 MHz: a `FOR` loop runs slower, but
    `SOUND 89,20` still lasts 1.6 seconds.

## Joysticks

19. With a joystick in port 1:
    `10 PRINT JOYSTK(0);JOYSTK(1):GOTO 10`, `RUN`: values 0, 31 or 63 as
    it moves. Note this sets both joystick ports to Kempston mode.

## DragonDOS extras

20. `AUTO`, type `PRINT 1`, ENTER, `PRINT 2`, ENTER, then ENTER on the
    empty `120`: AUTO stops and `LIST` shows lines 100 and 110.
21. `BEEP 3` gives three short beeps; `WAIT 2000` pauses about 2 seconds.
22. `10 ERROR GOTO 100:PRINT 1/0` and `100 PRINT ERR;ERL`, `RUN`: prints
    20 and 10.
23. `MKDIR "D32TEST"`, `CD "D32TEST"`, `CD` shows the folder, `CD ".."`.
    Then `CD "D:"` (if you have a second drive) and `CD` shows D:.
24. Random files: `FWRITE "R";"ONE,";2`, `FREAD "R";A$,B`, `PRINT A$;B`
    shows ONE 2; `PRINT LOF "R"` shows 7; `COPY "R.DAT" TO "S.DAT"`;
    `DIR` shows both.
25. `10 PRINT "FIRST":A=5:CHAIN "SECOND"`, with SECOND.BAS saved as
    `10 PRINT "SECOND";A`: prints FIRST, then SECOND 5.
26. `PRINT FREE` shows the free space on the card (in bytes).

## PMODE 5 (256 colours)

For each of these, type the lines then `RUN`; line 90 keeps the picture on
screen until you press BREAK.

27. `10 PMODE 5:PCLS:SCREEN 1:FOR C=0 TO 255:COLOR C:LINE(C,0)-(C,191),PSET:NEXT`
    and `90 GOTO 90`: 256 stripes, black, then the eight Dragon colours,
    then the Next's colours. BREAK brings the text screen back as normal.
28. `10 PMODE 5:PCLS 2:CIRCLE(128,96),80,3:PAINT(128,96),4,3:SCREEN 1` and
    `90 GOTO 90`: a red disc with a blue ring on yellow.
29. Smooth animation on two screens: type
    `10 PMODE 5,1:SCREEN 1:S=1:X=0`,
    `20 S=3-S:PMODE 5,S:PCLS`,
    `30 CIRCLE(X,96),20,X AND 255:X=X+4:IF X>255 THEN X=0` and
    `40 SCREEN 1:GOTO 20`, then `RUN`. A circle moves steadily left to right
    across a black screen, changing colour, with no flicker, no tearing (a
    break across the circle) and no blank frames. BREAK to stop.
30. `10 PMODE 5,2:PCLS 3:PCOPY 2 TO 1:PMODE 5,1:SCREEN 1:FOR I=1 TO 3000:NEXT`,
    `20 PMODE 4,1:PCLS:LINE(0,0)-(255,191),PSET:SCREEN 1` and `90 GOTO 90`:
    the whole screen is blue for a moment, then a normal PMODE 4 page with
    a green line. After BREAK the text screen looks right.
31. Instant screen changes: `10 PMODE 3,1:PCLS:SCREEN 1,0:CIRCLE(128,96),60,4`,
    `20 FOR I=1 TO 2000:NEXT:PMODE 4,1:PCLS:LINE(0,0)-(255,191),PSET:SCREEN 1`,
    `30 FOR I=1 TO 2000:NEXT:PRINT "BACK"`, `RUN`: text, the circle, the
    line and the text again each appear at once, with no wipe down the
    screen. Then press GRAPH while line 10's circle shows (add
    `15 GOTO 15` to hold it): the settings screen, and BREAK brings the
    circle back.

## Pictures (ZXLOAD, ZXSAVE)

32. `10 PMODE 5,2:PCLS 9:CIRCLE(128,96),80,224:PAINT(128,96),28,224`,
    `20 ZXSAVE "DISC",2:PMODE 5,1:PCLS:SCREEN 1:ZXLOAD "DISC",2`,
    `30 FOR I=1 TO 2000:NEXT:PMODE 5,2:SCREEN 1`, `90 GOTO 90`, `RUN`: a
    black screen, then a green disc with a red edge on dark blue-green.
    `DISC.SL2` is on the card in the files folder.
33. Copy any 256x192 `.SL2` picture to the files folder (for example one
    saved by a Next paint program) and `ZXLOAD` it into a screen and show
    it: it looks as it should, apart from colours 1 to 8 (see the docs).

## Settings from the overlay page

The settings screen now runs from its own page of memory, so check it
still works everywhere:

34. Checks 15 to 18 again on this build. For 15, also press GRAPH while
    `10 PMODE 5,1:SCREEN 1:CIRCLE(128,96),RND(90),RND(255):GOTO 10` runs,
    and while a `PLAY "T2O2CDEFGAB"` is playing: the settings screen comes
    up, BREAK brings back the picture, and both carry on.
35. Put a `D32BASIC.CFG` beside the `.NEX` that says `SPEED=7` (or keep
    the one from 16), start D32BASIC, and press GRAPH: the screen shows the
    saved settings. Then `ZXLOAD` and `ZXSAVE` (32) still work, since
    they use the same file calls.

## Colours (ZXPALETTE)

36. `10 PMODE 5,1:PCLS:SCREEN 1:FOR C=1 TO 15:COLOR C:LINE(C*16,0)-(C*16+15,191),PSET,BF:NEXT`,
    `20 FOR I=1 TO 2000:NEXT:ZXPALETTE 1,7,0,0:ZXPALETTE 2,7,7,7`,
    `30 FOR I=1 TO 2000:NEXT:ZXPALETTE`, `90 GOTO 90`, `RUN`: stripes, then
    the first turns red and the second white straight away, with no flicker
    elsewhere, then both go back to green and yellow.
37. The colour-cycling example in `docs/next-extensions.md` (ZXPALETTE
    section): rings of colour that shift smoothly. After BREAK the text is
    still green.
38. Load an `.SL2` picture made for the Next (check 33) after
    `FOR C=1 TO 8:ZXPALETTE C,C:NEXT`: now even its dark colours are right.

## Sprites (ZXSPRITE, ZXHIT)

39. `10 PMODE 5,2:PCLS:COLOR 252:CIRCLE(8,8),7:PAINT(8,8),252,252`,
    `20 PSET(5,6,0):PSET(10,6,0):ZXSPRITE 0,(0,0),GET`,
    `30 PMODE 4,1:PCLS:SCREEN 1,1:LINE(0,0)-(255,191),PSET`,
    `40 FOR X=-16 TO 255:ZXSPRITE 0,(X,88):NEXT:GOTO 40`, `RUN`: a yellow face
    with two eyes glides smoothly across, over the line, without marking it,
    and goes off each edge cleanly. BREAK: it disappears.
40. Add `35 ZXSPRITE 1,(60,40),0,8:ZXSPRITE 2,(160,40),0,17:ZXSPRITE 3,(100,140),0,6`
    and `RUN`: a double-size face, a four-times face mirrored, and a face
    turned and upside down, all still while the first one moves.
41. Change lines 30 and 40 to `30 CLS:ZXSPRITE 1,(120,40)` and
    `40 FOR X=-16 TO 255:ZXSPRITE 0,(X,40):PRINT@0,ZXHIT(0);:NEXT:GOTO 40`
    and `RUN`: the faces move over the text screen, and the number in the
    corner is 1 while the moving face crosses the still one, -1 otherwise.
42. Press GRAPH while the faces move: the settings screen shows with no
    sprites on it; BREAK brings the program and its sprites back.
    Then `ZXPALETTE 252,7,0,0`: every face turns red at once.

## Three-voice PLAY

43. `PLAY "T3O3L4CEGO+C","O2L2CG","O2L1C"`: a rising arpeggio over a bass
    of two half notes and a held low C; all three end together.
44. `10 A$="L8CDEFGABO+CO-":B$="L4O1CGCG":C$="L2O3EG"`,
    `20 PLAY "T4XA$;XA$;XA$;XA$;","XB$;XB$;XB$;XB$;","XC$;XC$;XC$;XC$;":GOTO 20`,
    `RUN`: the three parts stay locked together on every repeat (let it run
    a minute). BREAK: all three go silent at once.
45. `PLAY "V31CCCC","V5EEEE","V15GGGG"`: the C is loudest and the E is
    quietest. Then `PLAY "CDE"` plays on one voice as before, and
    `SOUND 89,10` still sounds.
46. Press GRAPH during check 44: the settings screen comes up (the notes
    sounding then may hold, as with one voice); BREAK there and the tune
    carries on, still in step.

## Graphics outside BASIC's memory

47. `PRINT MEM` just after start-up: about 24160. `PCLEAR 8`, `PRINT MEM`: the
    same.
48. `10 PCLEAR 8:FOR P=1 TO 5 STEP 4:PMODE 4,P:PCLS:CIRCLE(128,96),P*15:NEXT`,
    `20 FOR P=1 TO 5 STEP 4:PMODE 4,P:SCREEN 1,1:FOR T=1 TO 2000:NEXT T,P:GOTO 20`,
    `RUN`: a small and a big circle take turns, with no flicker or stray dots.
49. `10 PMODE 3,1:PCLS:SCREEN 1,0:CIRCLE(128,96),60,4:PAINT(128,96),3,4`,
    `20 DRAW "BM20,20C2R40D40L40U40":DIM A(200):GET(20,20)-(60,60),A,G`,
    `30 PUT(180,120)-(220,160),A,PSET:GOTO 30`, `RUN`: a filled circle and a
    square, with part of another over the circle's edge.
50. Press GRAPH during check 49, then BREAK: the settings screen comes and
    goes, and the picture returns as it was. BREAK, `SAVE "T"`, `NEW`,
    `LOAD "T"`, `RUN`: the same again.
51. `PLAY "CDEFG"`, `SOUND 100,5`, `DIR`: as before.

## Programs in banked memory

52. Type this, then `RUN`. It writes a program of about 80K to the card,
    which takes a little while:
    `10 CLEAR 1000:OPEN "O",#-1,"BIG.BAS":F$=STRING$(200,"X")`,
    `20 PRINT #-1,"10 FOR I=1 TO 5:GOSUB 4000:NEXT:PRINT MEM:END"`,
    `30 FOR L=20 TO 3990 STEP 10:PRINT #-1,MID$(STR$(L),2);" REM";F$:NEXT`,
    `40 PRINT #-1,"4000 PRINT I:RETURN":CLOSE #-1`.
53. `LOAD "BIG"`, `RUN`: 1 to 5, each at once, then about 23540.
    `LIST 3990-` shows the last lines straight away.
54. `SAVE "BIG2"`, `NEW`, `LOAD "BIG2"`, `RUN`: the same again.
55. `2000 PRINT "MIDDLE"`, then `RUN 2000`: MIDDLE, 0, and `?RG ERROR IN 4000`.
    `EDIT 2000` and `DEL 20-1990` work as usual.
56. `RENUM`, `LIST -50`: numbered in tens, and `RUN` still counts to 5.
57. Load one of your own programs, one that draws or plays if you can: it
    runs as it did in version 1.2.

## Strings and arrays in banked memory

58. `NEW`, `10 DIM A(20000):FOR I=0 TO 20000 STEP 1000:A(I)=I:NEXT`,
    `20 FOR I=0 TO 20000 STEP 1000:PRINT A(I);:NEXT:PRINT MEM`, `RUN`: 0 to
    20000 in thousands, then about 24000.
59. `NEW`, `10 CLEAR 60000:DIM A$(2000)`,
    `20 FOR I=0 TO 2000:A$(I)=STR$(I)+" DRAGON":NEXT`,
    `30 PRINT A$(0);A$(1000);A$(2000);FRE$`, `RUN`: the three strings and the
    space left. The pause before the last number is well under a second.
60. `NEW`, `10 DIM A(9830):PMODE 5:PCLS:SCREEN 1`,
    `20 FOR R=5 TO 90 STEP 5:CIRCLE(128,96),R,R:NEXT`,
    `30 GET(0,0)-(255,191),A:PCLS:FOR T=1 TO 9000:NEXT`,
    `40 PUT(0,0)-(255,191),A,PSET`, `50 GOTO 50`, `RUN`: the rings vanish for
    a moment and come back exactly the same.

## PMODE 6 and 7

61. `10 PMODE 6,1:PCLS:SCREEN 1:FOR R=10 TO 120 STEP 10:CIRCLE(160,128),R,R*2:NEXT`,
    `20 LINE(0,0)-(319,255),PSET,B:GOTO 20`, `RUN`: round rings, and a box right
    round the edge of the display, where the border usually is. (A display
    may hide the last few lines.) BREAK: the text comes back as usual.
62. The same with `PMODE 7,1`, `CIRCLE(320,128),R,R/10` and `(639,255)`: the
    same picture with finer dots across; the rings are still round.
63. `10 PMODE 7:PCLS:SCREEN 1:FOR C=0 TO 15:COLOR C:LINE(C*40,0)-(C*40+39,255),PSET,BF:NEXT`,
    `20 GOTO 20`, `RUN`: black, the Dragon's eight colours, then white, light
    grey, dark grey, brown, dark green, dark blue and pink.
64. `10 PMODE 6,1:SCREEN 1:S=1:X=20`,
    `20 S=3-S:PMODE 6,S:PCLS:CIRCLE(X,128),20,X AND 255:X=X+4:IF X>300 THEN X=20`,
    `30 SCREEN 1:GOTO 20`, `RUN`: a ring slides across with no flicker or
    tearing. Then the same in PMODE 7, which has only 16 colours: change
    line 10 to `PMODE 7,1`, and line 20 to
    `20 S=3-S:PMODE 7,S:PCLS:CIRCLE(X,128),20,9:X=X+4:IF X>600 THEN X=20`.
65. `10 PMODE 6,2:PCLS:CIRCLE(8,8),7,252:PAINT(8,8),252,252:ZXSPRITE 0,(0,0),GET`,
    `20 PCLS 3:SCREEN 1:FOR X=-16 TO 320:ZXSPRITE 0,(X,0):ZXSPRITE 1,(X,240),0:FOR T=1 TO 20:NEXT T,X:GOTO 20`,
    `RUN`: two yellow balls cross the whole width at the very top and bottom.
66. `10 PMODE 6:PCLS 9:PMODE 5:PCLS 28:PMODE 4:PCLS`,
    `20 FOR M=4 TO 6:PMODE M:SCREEN 1,1:FOR T=1 TO 1000:NEXT T,M:GOTO 20`, `RUN`:
    black, green, dark blue-green in turn, each filling its own size, with no
    flash or jump between them.
67. During check 65, press GRAPH, then BREAK: the settings screen looks as
    usual and the picture and balls come back.
68. `10 PMODE 6,1:PCLS 9:CIRCLE(160,128),100,255:ZXSAVE "WIDE":ZXLOAD "WIDE",2`,
    `20 PMODE 6,2:SCREEN 1:GOTO 20`, `RUN`: the white ring on dark blue-green.

## DMA, tiles and the Copper

69. `10 PMODE 6,1:T=TIMER:FOR I=1 TO 100:PCLS:NEXT:PRINT TIMER-T`,
    `20 T=TIMER:FOR I=1 TO 100:PCOPY 1 TO 2:NEXT:PRINT TIMER-T`, `RUN`: about 33
    and 78 with core 3.03, about 135 and 160 with an older one.
70. `10 PMODE 6:T=TIMER`, `20 PCLS:IF TIMER-T<3000 THEN 20`, `30 BEEP`,
    `RUN`: the beep comes after 60 seconds by a watch.
71. `10 PMODE 5,4:PCLS:CIRCLE(20,20),18,252:PAINT(20,20),252,252:CIRCLE(20,20),8,0`,
    `20 PMODE 5,3:PCLS 3:FOR I=0 TO 11:LINE(I*22,I*16)-(I*22+20,I*16+14),PSET,BF:NEXT`,
    `30 S=1:SCREEN 1:FOR X=-40 TO 255 STEP 2:S=3-S:PMODE 5,S:PCOPY 3 TO S`,
    `40 ZXCOPY 4,(0,0)-(40,40) TO (X,70),0:SCREEN 1:NEXT:GOTO 30`, `RUN`: a yellow ball
    crosses in front of the steps smoothly, with no box round it and no
    stray dots. Try it with 6 in place of each `PMODE 5` too.
72. `PRINT ZXREG(1);ZXREG(14)`: your core's version, 51 for 3.03, then the
    last part of it.
73. `10 PMODE 5,2:PCLS:COLOR 2:LINE(0,0)-(7,7),PSET,B:LINE(0,0)-(7,7),PSET:COLOR 28:LINE(8,0)-(15,7),PSET,BF:LINE(8,0)-(15,7),PRESET`,
    `20 ZXTILE 1,(0,0),GET:ZXTILE 2,(8,0),GET:ZXTILE 0,(20,20),GET`,
    `30 PMODE 5,1:PCLS 3:CIRCLE(128,96),60,0:PAINT(128,96),0,0:SCREEN 1:ZXTILE (0,0)-(39,31),0`,
    `40 FOR Y=0 TO 31:ZXTILE (RND(40)-1,Y)-(RND(40)-1,Y),RND(2):NEXT`,
    `50 FOR L=0 TO 2:ZXTILE ON,L:FOR X=0 TO 319:ZXSCROLL (X,X),1:FOR T=1 TO 10:NEXT T,X,L:GOTO 50`,
    `RUN`: yellow and green rows of tiles slide diagonally, first only inside the
    black circle, then in front of the blue as well.
74. `10 FOR M=4 TO 7:PMODE M,1:PCLS:SCREEN 1,1:CIRCLE(128,96),50:LINE(0,0)-(255,191),PSET`,
    `20 FOR X=0 TO 640:ZXSCROLL (X,X/2):FOR T=1 TO 10:NEXT T,X,M:GOTO 10`, `RUN`:
    the picture slides smoothly in each mode, coming back at the other edge.
75. `10 PMODE 5,1:PCLS 0:SCREEN 1:CIRCLE(128,96),60:PAINT(128,96),28,5`,
    `20 FOR Y=0 TO 191:ZXCOPPER Y,ZXPALETTE 0,Y/28,0,(209-Y)/28:NEXT`, `30 GOTO 30`,
    `RUN`: about 14 bands from blue to red, not flickering, behind a green ball, and a black
    border. Press GRAPH, then BREAK: the settings screen looks as usual and the fade comes
    back. BREAK: the text looks as usual.
76. `10 PMODE 6,1:PCLS 3:SCREEN 1:FOR I=0 TO 319 STEP 20:LINE(I,0)-(I+9,255),PSET,BF:NEXT`,
    `20 X=X+1:FOR I=0 TO 3:ZXCOPPER I*64,ZXSCROLL (X*(I+1),0):NEXT:FOR T=1 TO 20:NEXT:GOTO 20`,
    `RUN`: four bands of stripes slide at four speeds, with clean, still edges
    between the bands.
77. `10 PMODE 5,1:PCLS 9:SCREEN 1`,
    `20 FOR Y=20 TO 120:ZXCOPPER (160,Y),ZXPALETTE 9:ZXCOPPER (64,Y),ZXPALETTE 9,7,0,0:NEXT`,
    `30 GOTO 30`, `RUN`: a red block grows down the screen a quarter of the way
    across, with straight sides and no flashes. (No emulator shows this one properly.)
78. After 73 or 75, BREAK, then `PRINT ZXMAP(0,0)`, then checks 65 and 66
    again: sprites and the older modes look as before.

## Controls, mouse and wider text

79. `10 PMODE 5,1:PCLS:SCREEN 1:X=128:Y=96`,
    `20 X=X+ZXKEY(CHR$(8))-ZXKEY(CHR$(9)):Y=Y+ZXKEY(CHR$(94))-ZXKEY(CHR$(10))`,
    `30 IF X<0 THEN X=0 ELSE IF X>255 THEN X=255`,
    `40 IF Y<0 THEN Y=0 ELSE IF Y>191 THEN Y=191`,
    `50 PSET(X,Y,2-6*ZXKEY(" ")):GOTO 20`, `RUN`: the cursor keys draw for as
    long as they are held, two at once go diagonally, and SPACE held as well
    draws in orange.
80. `10 PRINT@0,PEEK(337);PEEK(341);PEEK(342);PEEK(343);PEEK(344);PEEK(345):GOTO 10`,
    `RUN`: all 255, and up, down, left, right and SPACE each turn their own
    number (and the first) to 223. If you have a real Dragon handy, it should
    say the same.
81. `10 PRINT@0,JOYSTK(4);JOYSTK(5);JOYSTK(6);"   ":GOTO 10`, `RUN`: the mouse
    moves the first number 0 to 255, rising to the right, and the second 0 to
    191, rising downward. They stop at the ends and come back at once. The
    third is 1, 2 and 4 for the left, right and middle buttons.
82. `10 PMODE 6,1:PCLS:SCREEN 1`, `20 X=JOYSTK(4):Y=JOYSTK(5):B=JOYSTK(6)`,
    `30 IF B=1 THEN LINE(U,V)-(X,Y),PSET ELSE IF B=2 THEN PCLS`,
    `40 U=X:V=Y:GOTO 20`, `RUN`: draw with the left button, clear with the right.
    Does the mouse feel too fast or too slow?
83. GRAPH, 4 (RIGHT), ENTER. `10 PRINT@0,JOYSTK(0);JOYSTK(1);PEEK(65280);"   ":GOTO 10`,
    `RUN`: the mouse gives 0 to 63 each way, and its left button turns 255 to
    254. Start D32BASIC again: the setting is still RIGHT.
84. A Dragon game or drawing program that uses the right joystick, with the
    mouse. (LEFT is there for programs that use the left one.) Then set it
    back to NO.
85. If you have a joystick: `10 PRINT@0,JOYSTK(0);JOYSTK(1);JOYSTK(7);JOYSTK(8);PEEK(65280);"  ":GOTO 10`,
    `RUN`: fire on port 1 gives 1 in the third number and 254 at the end; on
    port 2, 1 in the fourth and 253 (on a Dragon 254 is the right joystick too).
86. `10 FOR M=0 TO 7:PMODE M,1:PCLS:SCREEN 1,1:ZXPRINT (10,20),"Hello, Dragon!":ZXPRINT (10,60),M,1,0`,
    `20 FOR I=1 TO 8000:NEXT I,M`, `RUN`: the text shows in every mode, large in
    the first ones and narrow in PMODE 7.
87. `10 PMODE 6,1:PCLS 3:SCREEN 1`, `20 SC=SC+1:ZXPRINT (100,40),"SCORE"+STR$(SC),252,3:GOTO 20`,
    `RUN`: the score counts up without flicker or left-over dots.
88. `ZXWIDTH 80`, then `LIST` a program and type a few lines, with capitals and
    small letters (CAPS LOCK). 80 columns, readable, with a black border above
    and below, no lines cut off at any side, and the cursor blinking. DELETE at
    the start of the second row of a long line goes back to the first.
89. `ZXWIDTH 40`, then `10 FOR I=128 TO 255:PRINT CHR$(I);:NEXT:PRINT 1,2,3`, `RUN`:
    blocks in the Dragon's eight colours. `CLS 3`, then `CLS`. `SCREEN 0,1`
    turns it orange until `SCREEN 0,0`.
90. In 80 columns, press GRAPH, then BREAK: the settings look as usual and the
    text comes back as it was.
91. In 80 columns, checks 73 and 75, with BREAK after each: the picture shows
    as before and the wide text comes back whole, with no flash of rubbish.
92. `SAVE`, `LOAD` and `DIR` in 80 columns. `ZXWIDTH 32`: the usual screen is back.
93. MOUSE AS JOYSTICK on RIGHT, `10 PRINT@0,JOYSTK(0);JOYSTK(1);JOYSTK(7);"  ":GOTO 10`,
    `RUN`: the right mouse button gives 31 and 31, and the third number stays 0.
94. With that running, press GRAPH and change 5, MOUSE SPEED: 1 is very slow, 9
    very fast. Which number feels right for most programs?
95. The same with 6, MOUSE DEAD ZONE: after the right button, small movements
    leave the numbers at 31 with SMALL, and bigger ones with LARGE. All of 0 to 63
    can still be reached. ENTER, then start D32BASIC again: the settings are kept.

Speed:

96. `10 T=TIMER:K=0`, `20 K=K+1:IF K<5000 THEN 20`, `30 PRINT TIMER-T`, `RUN`: about
    165 (it was about 335 before).
97. `10 T=TIMER:FOR I=1 TO 200:A=SIN(I)*LOG(I):NEXT:PRINT TIMER-T;A`, `RUN`, on this
    build and on the one before: the same number at the end, in less time.
98. A few programs you know well, some with many `GOTO`s and `GOSUB`s: they behave as
    before. `EDIT`, `RENUM` or delete lines between runs. `FOR` delay loops are
    about an eighth shorter.

Copper editor:

99. Copy `COPEDIT.BAS` to the files folder, `LOAD "COPEDIT"`, `RUN`, then 6: a
    picture with a sun, and a dark panel below it with clear white letters.
100. Press A, then 1: a blue to red sky. The arrow keys move among the values, and
    up from the top row goes to the list. Type a new BLUE: nothing changes until
    ENTER. ENTER again, then up and down: the sky follows each step. DELETE rubs
    out, and EDIT puts the old number back. A, then EDIT: nothing is added.
    V: the whole screen fades from blue to red, and any key goes back.
101. A and 4: the hill sways, and the panel stays still. A and 5, then 160 and ENTER at X: the
    colour changes part-way along the line, with a straight edge.
102. B and one of your `.SL2` pictures (320x256 for PMODE 6), then K: the pointer
    moves with the arrows and the mouse, and ENTER or a click takes the colour.
103. S and a name, SKY. W, ENTER twice. Q and Y. Then
     `10 PMODE 6,1:PCLS 0:SCREEN 1:ZXCOPPER "SKY"`, `20 GOTO 20`, `RUN`: the effect
     appears all at once.
104. `NEW`, `10 PMODE 6,1:PCLS 0:SCREEN 1:GOSUB 9000`, `20 GOTO 20`, `MERGE "SKYFX"`,
     `RUN`: the same picture.
105. The editor again, with 5 and with 7, A, 8 and 7 (a reflection): the panel fits the picture and can
     be read. Is it quick enough to use? Which keys feel wrong?
106. `10 PMODE 6,1:PCLS 1:SCREEN 1:ZXCOPPER 0,ZXPALETTE 1,7,0,0:ZXCOPPER 90,ZXPALETTE 1,0,0,7`,
     `20 FOR T=1 TO 9000:NEXT:ZXCOPPER 0 OFF`, `30 GOTO 30`, `RUN`: red above blue, then
     the red goes back to green.

Converted lines (nothing to switch on):

107. `10 T=TIMER:K=0`, `20 K=K+1:IF K<5000 THEN 20`, `30 PRINT TIMER-T`, `RUN`: about
    23 (it was about 165 in the emulator).
108. `RUN` that program, then `DIR`, `SAVE` it, press GRAPH for the settings and come back,
    and `RUN` it again: still about 23. (The converting code is in memory that nothing
    used before, page 7, so this makes sure that NextZXOS leaves it alone.)
109. Programs you know well, long ones too, with files, sound and graphics: they behave as
    before, and errors give the same line. Games timed by `FOR` loops run faster.
110. Press BREAK while a program runs, `PRINT` a variable, then `CONT`: it carries on.
    Change a line and `RUN`: the change is there.

Background and recorded sound. Copy `HELLO.WAV` and `SOUNDS.BAS` (in `programs/`) to the files
folder first:

111. `ZXPLAY "T4L8O2CP8CP8E-P8CP8R"`: a march starts, `OK` comes straight back, and it
    goes on while you type, `LIST` and `DIR`, without
    dragging. `PLAY "O4L4CEG"` plays over it. `ZXPLAY OFF` stops it.
    `10 ZXSAVE "TEST",2`, `20 ZXPLAY "T4L8O3CEGO4CO3GECER"`, `30 ZXLOAD "TEST",2:GOTO 30`, `RUN`: the
    beat stays steady while the picture loads over and over (jnext's card takes no time, so
    only a real one shows this). BREAK stops it. The same with `ZXSAVE` in line 30.
112. `ZXPLAY "T4L8CP8CP8R"`, then `ZXPLAY ,,"T8S3L16V31CV25CS12V18CV8C"` a few times:
    a shot each time, and the beat never misses. Then `ZXPLAY "S31L1V31C"`: a rumble.
113. `ZXSAMPLE 1,"HELLO"`, `ZXSAMPLE 1`: speech, clear and at the right speed.
    `ZXSAMPLE 1,16000` is faster and higher, `ZXSAMPLE 1,,0` repeats until `ZXSAMPLE OFF`.
114. `10 PMODE 6,1:SCREEN 1:ZXSAMPLE 1,,0`, `20 FOR C=1 TO 8:PCLS C:CIRCLE(160,128),C*12,0:NEXT:GOTO 20`,
    `RUN`: the speech stays clear and steady while the screen is redrawn. BREAK stops both.
115. With `ZXSAMPLE 1,,0` playing, `DIR` and `SAVE "TEST"`: the speech breaks up while the
    card is busy, then carries on, and the file is good (`LOAD "TEST"`). GRAPH stops the speech, and
    the settings work as before.
116. `ZXSAMPLE 2,` and a `.WAV` of your own, perhaps 16 bits and 44,100 a second: it loads and plays.
    How long does it take to load?
117. `LOAD "SOUNDS"`, `RUN`: 1 to 4 make effects over the march, and SPACE speaks. Is the balance between
    the music, the effects and the speech right?
118. After `ZXSAMPLE` has been used, `BYE` goes back to NextZXOS as before, and other programs
    sound normal.

The marker while a program loads:

119. `LOAD` a large program: the screen clears, `F` and its name show in the top left corner,
     the `F` flashes, and they go when `OK` comes.
120. `RUN "NAME"`: the same, and nothing of it is left on the screen when the program starts.
121. `LOAD` a program of a few lines: no marker, and the screen stays. `LOAD` or `RUN "NAME"` in a program: none either.
122. `ZXWIDTH 80` and `LOAD` again: the same there.

Loading programs saved as text:

123. `LOAD` one of the large games saved as text: how many seconds does it take now, and in 2.0?
     `LIST` looks right and the game plays as before.
124. `SAVE "TEST",A`, then `NEW`, `LOAD "TEST"` and `RUN`: the same program.
125. `MERGE "TEST"` into another program: the lines go in their places.

What the first games asked for:

126. A game from D32BASICGames you know well: it plays as before. Does anything look smoother?
127. `10 PMODE 5,2:PCLS:COLOR 2:LINE(0,0)-(15,15),PSET,BF:ZXSPRITE 0,(0,0),GET:PMODE 5,1:PCLS:SCREEN 1`,
     `20 FOR X=0 TO 239:FOR S=0 TO 9:ZXSPRITE S,(X,S*18),0,0,S:NEXT S,X:GOTO 20`, `RUN`: ten squares slide
     across, each in its own colour. How many seconds does one crossing take? (jnext: 1.)
128. `10 PMODE 5,1:PCLS 3:SCREEN 1:LINE(0,0)-(255,191),PSET`, `20 FOR X=0 TO 255:ZXCOPPER 60,ZXSCROLL (X,0)`,
     `30 ZXCOPPER 120,ZXSCROLL (-X,0):WAIT 20:NEXT:GOTO 20`, `RUN`: three bands, the lower two sliding opposite ways
     steadily, with no flashes. BREAK leaves the text normal.
129. The same three voices, once `ZXPLAY` and once `PLAY`:
     `A$="T3L4CCCCCCCC":B$="T3L16"`, `FOR I=1 TO 32:B$=B$+"E":NEXT`, `ZXPLAY A$,B$`: the two voices stay together to
     the end (in `PLAY A$,B$` the second falls behind).
130. `ZXPLAY "O3L4.CL4P4.L4.C"`: two notes with a gap as long as each of them.
131. `10 PMODE 6,2:PCLS:COLOR 6:LINE(0,0)-(7,7),PSET,B:ZXTILE 65,(0,0),GET:PMODE 6,1:PCLS 3:SCREEN 1`,
     `20 ZXTILE (0,0)-(39,31),2:ZXTILE (5,2)-(5,12),"AAAAAAAAAAA":ZXTILE (8,2),"AAAAA",0,1:ZXTILE ON`, `30 GOTO 30`, `RUN`: a
     column of cyan squares and a row in a darker colour.
132. `ZXCOPY` from beyond the edge: `10 PMODE 6,1:PCLS:CIRCLE(0,0),40,5:PAINT(0,0),5,5:SCREEN 1`,
     `20 ZXCOPY (-40,-40)-(40,40) TO (100,100)`, `30 GOTO 30`, `RUN`: a quarter of a circle again, at 140,140.
133. `10 ZXERROR ON:LOAD "NOTHERE":PRINT ZXERROR(0);ZXERROR(0)`, `RUN`: 160 and 0. Then the same with the card
     protected, or a full one, if you have one to hand, and `FWRITE "X";"HELLO"` in place of `LOAD`: another code.
134. `PRINT ZXVER`: 2.1.

Quicker sums:

135. `10 T=TIMER`, `20 FOR I=1 TO 5000:K=K+1:Z=K*3:Y=INT(K/8):NEXT`, `30 PRINT TIMER-T;K;Z;Y`, `RUN`: about 76 in jnext (207
     before), then 5000, 15000 and 625.
136. `PRINT 1/3;.1+.2;2^10;SQR(2);-7/2;INT(-3.5);65535+1`: .333333333 .3 1024 1.41421356 -3.5 -4 65536.
     The `^` is the up arrow key, SYMBOL SHIFT+H: type this line, rather than copying it to a text file.
137. `PRINT USING "$$#,###.##";1234.5`, and `PRINT USING "% %";"ABCDE"`: $1,234.50 and ABC. (`PRINT USING` has moved
     to another part of memory.) A program that uses it still works.
138. A game or two from D32BASICGames play as before.

Up arrows in text files:

139. On the PC, save a text file `ARROW.BAS` with `10 PRINT 2^10` and `20 PRINT 2↑10` (paste the arrow). `LOAD "ARROW"`,
     `LIST`, `RUN`: both lines have the up arrow and print 1024.
140. `SAVE "ARROW2",A`, `NEW`, `LOAD "ARROW2"`, `RUN`: the same.
141. The file that lost the rest of line 50: does it load whole now?

Report anything odd with what was typed and what happened.
