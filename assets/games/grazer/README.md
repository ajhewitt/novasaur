# The box of Grazer

![The box on a table, a green toy dinosaur and two beetles around it](box-on-table.jpg)

A box for [Grazer](../../../src/games/grazer/README.md) in the style of 1983. Front and back are 8 × 9.5 inches, the spine is 1.5 inches wide.

![Back, spine and front](box-flat.jpg)

## Change it and print it

`box.html` is the box. Open it in a browser to see it. All of its words are text, and `box.css` has sizes and colors. This makes pictures of it:

```
node assets/games/grazer/build.js        # writes to build/output/grazer
```

These are the three panels, and PDFs for printing. [`common`](../../common/README.md#boxes) has the list, and what it needs.

`box-flat.jpg` and `box-on-table.jpg` in this folder are for uploading, for example to Hackaday.

## Use its parts for something else

| In `images` | |
|---|---|
| `logo-wide.png`, `logo-tall.png` | The lettering, on a transparent background |
| `grazer.png`, `hunter.png`, `sneak.png`, `patrol.png`, `rover.png` | The dinosaur and the beetles, on a transparent background |
| `seed.png`, `chili.png`, `egg.png` | What he eats, on a transparent background |
| `cover.jpg` | The chase without any words, 2040 × 2162 pixels |
| `screen-….png` | Three moments of the game, every pixel 3 × 3 pixels large. They come from `screens.js` |
| `built-for-8080.svg` | The chip on the front: Built for 8080 Emulation |
| `barcode.svg` | GRAZER in Code 39 |

| Color | |
|---|---|
| `#77702b`, `#dca42a`, `#bb6428`, `#f6e2c0` | The rings around everything, from the logo of Solid State Machines |
| `#53301c` | Words, with `#a8401a` for headlines |
| `#34195f` | The floor of the maze, with `#ffc93c` for headlines on it |

Everything is in Fredoka. It is free ([license](fonts/OFL.txt)).

## Make new pictures

The pictures of the game come out of the running game. In `screens.js` a robot plays it. A list at its top says which game and which second:

```
node assets/games/grazer/screens.js            # all three, in half a minute
node assets/games/grazer/screens.js 4 egg      # a whole game with a picture every second, to choose from
```

It needs the ROM from `make_rom`.

The cover, the lettering, the portraits and the table are 3D scenes in Python. [`common`](../../common/README.md#scenes) says what has to be installed for them. They run in `assets/games/grazer/scene`:

| Command | Writes | On two cores |
|---|---|---|
| `python3 cover.py 500 8 && python3 paint.py` | A small `cover.jpg` to try something | Half a minute |
| `python3 cover.py && python3 paint.py` | `cover.jpg` | 3 minutes |
| `python3 logo.py`, `python3 logo.py tall` | `logo-wide.png`, `logo-tall.png` | Half a minute |
| `python3 portraits.py` | Everybody alone | 6 minutes |
| `python3 table.py` | `table.jpg`. It needs `front.png` and `spine.png` from `build.js` | 4 minutes |

They write to `build/output/grazer`, too. A picture gets onto the box when you copy it to `images`.

The maze on the cover is a drawing at the top of `maze.py`, and the list in `cover.py` says who is where. So a new chase takes a few lines.

For a print that people look at from near, cover and lettering can be twice as fine. Those pictures are not in git, because they are large. Make them like this, copy them over the ones in `images`, and then run `build.js`:

```
python3 logo.py 3600 && python3 logo.py tall 760             # 3 minutes
python3 cover.py 4080 && python3 paint.py                    # 9 minutes
```

| File | |
|---|---|
| `kit.py` | Where the folders are. The modelling kit itself is in `common` |
| `clay.py` | Smooth bodies: balls, bones and tubes that melt into each other |
| `figures.py` | The dinosaur, the beetles, seed, chili and egg |
| `maze.py` | The maze |
| `cover.py`, `paint.py` | The chase, and the night around it |
