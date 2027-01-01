# The box of Pest Ctrl

![The box on a table, with a bitten key in front of it and a beetle on top](box-on-table.jpg)

A box for [Pest Ctrl](../../../src/games/pestctrl/README.md) in the style of 1993. Front and back are 8 × 9.5 inches, the spine is 1.5 inches wide.

![Back, spine and front](box-flat.jpg)

## Change it and print it

`box.html` is the box. Open it in a browser to see it. All of its words are text, and `box.css` has sizes and colors. This makes pictures of it:

```
node assets/games/pest-ctrl/build.js        # writes to build/output/pest-ctrl
```

These are the three panels, and PDFs for printing. [`common`](../../common/README.md#boxes) has the list, and what it needs. Words, ribbon, stripes, labels and barcode are vectors and stay sharp at every size. The painting, the lettering and the pests are pictures. They come from `images`, with 250 dpi or more, and [can be made twice as fine](#make-new-pictures).

`box-flat.jpg` and `box-on-table.jpg` in this folder are for uploading, for example to Hackaday.

## Use its parts for something else

| In `images` | |
|---|---|
| `logo-wide.png`, `logo-tall.png` | The lettering, on a transparent background |
| `biter.png`, `spitter.png`, `floater.png`, `queen.png` | The pests, on a transparent background |
| `cover.jpg` | The painting without any words, 2475 × 2730 pixels |
| `screen-….png` | The title and the five floors, every pixel of the game 6 × 6 pixels large. Each floor shows the best gun he can have when he gets there. They come from `screens.js` |
| `ribbon.svg`, `stripes.svg`, `barcode.svg` | The checkered flag, the hazard stripes, and PEST CTRL in Code 39 |

| Color | |
|---|---|
| `#0c0610` | Background |
| `#fff6e0` | Words |
| `#ffc21a` | Headlines, frames |
| `#efe3c4` | Paper, with `#2a1410` for words and `#9c1a0a` for headlines on it |
| `#f7b90f`, `#140a08` | Hazard stripes |

Headlines are in Saira Extra Condensed, everything else is in Saira Condensed. Both are free ([license](fonts/OFL.txt)).

## Make new pictures

The pictures of the game come out of the running game. `screens.js` puts him and a few beetles where they look good, and lets them fight. Places, guns and beetles are in a list at its top:

```
node assets/games/pest-ctrl/screens.js             # all six, in half a minute
node assets/games/pest-ctrl/screens.js store 12    # 12 pictures of one floor in a row, to choose from
```

It needs the ROM from `make_rom`. For other programs, `emulator/shot.js` saves the screen.

The cover, the lettering, the portraits and the table are 3D scenes in Python. [`common`](../../common/README.md#scenes) says what has to be installed for them. A new view takes a few lines, [`banner.py`](scene/banner.py) is an example: the queen and two biters for the top of a page or a slide.

They run in `assets/games/pest-ctrl/scene`:

| Command | Writes | On two cores |
|---|---|---|
| `python3 cover.py 500 8 && python3 paint.py 500 552` | A small `cover.jpg` to try something | Half a minute |
| `python3 cover.py && python3 paint.py` | `cover.jpg` | 18 minutes |
| `python3 logo.py`, `python3 logo.py tall` | `logo-wide.png`, `logo-tall.png` | 1 minute and half a minute |
| `python3 portraits.py` | The four pests | 3 minutes |
| `python3 table.py` | `table.jpg`. It needs `front.png` and `spine.png` from `build.js` | 5 minutes |
| `python3 banner.py` | `banner.png` | 2 minutes |

They write to `build/output/pest-ctrl`, too. A picture gets onto the box when you copy it to `images`.

For a print that people look at from near, the painting and the lettering can be twice as fine. Those pictures are not in git, because they are 13 MB. Make them like this, copy them over the ones in `images`, and then run `build.js`:

```
python3 logo.py 2 && python3 logo.py tall 2                  # 7 minutes
python3 cover.py 3960 12 && python3 paint.py 4950 5460       # an hour
```

| File | |
|---|---|
| `kit.py` | Where the folders are. The modelling kit itself is in `common` |
| `materials.py` | Shells, eyes, wings, metal, wax |
| `beetles.py`, `queen.py`, `insects.py` | The pests, and the parts that all of them share |
| `exterminator.py` | The man with the plasma gun. Every joint can be placed |
| `hall.py`, `debris.py` | The nest and the elevator, and what flies through the air |
| `cover.py` | Puts all of them on the cover and renders it |
| `paint.py`, `effects.py`, `brush.c` | Haze, fire, plasma, brush strokes and sparks |
