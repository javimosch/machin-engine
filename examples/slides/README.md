# slides: a talk from one text file

Edit `deck.txt`, check it, make one web page. Built from the same parts as [starter/](../../starter/README.md), with no game in it.

    ./build.sh                       # -> ./slides, about 2 s (machin and a C compiler)
    ./slides check                   # {"ok":true,"slides":5}   or the line that is wrong, exit 85
    ./slides shot 3 -o a.png         # look at slide 3
    ./build.sh web                   # -> web/index.html: the talk in one page of about 100 KB (needs zig). Open it from the disk or send it
    ./build.sh app                   # -> slides-app.exe: the talk in a Windows window; copy deck.txt with it (needs zig)
    ./build.sh linux-app             # -> slides-app: the same window on Linux
    ./test.sh                        # the last line ends with "0 failed"

## The text file

| Line | What |
| --- | --- |
| `# TITLE` | begins a slide. The first one is the cover |
| `- text` | a bullet |
| `box X Z HALF-WIDTH HALF-DEPTH HEIGHT COLOUR` | a box in the 3D scene of this slide: whole numbers in cm, colour `RRGGBB`. The camera goes round and keeps all boxes in view |
| any other text | a plain line |
| an empty line | nothing |

A slide with boxes keeps its right half for them: about 24 letters a line are left for text, otherwise 46. Lines wrap by themselves; `./slides check` says when a
slide is too full. The font has capitals only (small letters become capitals), digits and `. : / % - + ( ) = < > , ! ? ' " & # $ _ ; * @`; it has no accents.
There are no picture files: a picture is made of boxes.

## Showing it
Next: right, space, enter, page down, a click or tap, a swipe to the left. Back: left, page up, a tap on the left quarter, a swipe to the right. `F` is full screen.
`index.html#3` opens slide 3. In the Windows window: the same keys, left button next, right button back.

## Changing how it looks
`slides.src`: the colours are `PAPER`, `INK` and `ACCENT` at the top, the layout is `slide_draw`, the scene `scene_draw`.
