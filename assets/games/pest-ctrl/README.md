# The box of Pest Ctrl

![The box on a table, with a bitten key in front of it and a beetle on top](box-on-table.jpg)

A box for [Pest Ctrl](../../../src/games/pestctrl/README.md) in the style of 1993. Front and back are 8 × 9.5 inches, the spine is 1.5 inches wide.

![Back, spine and front](box-flat.jpg)

## Change it and print it

`box.html` is the box. Open it in a browser to see it. All of its words are text, and `box.css` has sizes and colors. This makes pictures of it:

```
node assets/games/pest-ctrl/build.js        # writes to build/output/pest-ctrl
```

| File | |
|---|---|
| `front.png`, `spine.png`, `back.png` | The panels, 300 dpi |
| `flat.jpg` | All three side by side |
| `print.pdf` | The sheet for the printer: 18.5 × 10.5 inches, 600 dpi, with 1/8 inch of bleed and crop marks for the edges and the two folds |

It needs Node 18 or later and Chrome or Chromium (on Fedora: `sudo dnf install chromium`), and nothing else.

The sheet wraps around three sides of a box. For a complete carton with flaps, ask the printer for a template and put the three panels into it.

## Use its parts for something else

| In `images` | |
|---|---|
| `logo-wide.png`, `logo-tall.png` | The lettering, on a transparent background |
| `biter.png`, `spitter.png`, `floater.png`, `queen.png` | The pests, on a transparent background |
| `cover.jpg` | The painting without any words, 2475 × 2730 pixels |
| `screen-….png` | The title and the five floors, every pixel of the game 6 × 6 pixels large. For other programs, `emulator/shot.js` saves the screen |
| `solid-state-machines.png` | The logo of the company for a dark background |
| `ribbon.svg`, `barcode.svg` | The checkered flag, and PEST CTRL in Code 39 |

| Color | |
|---|---|
| `#0c0610` | Background |
| `#fff6e0` | Words |
| `#ffc21a` | Headlines, frames |
| `#efe3c4` | Paper, with `#2a1410` for words and `#9c1a0a` for headlines on it |
| `#f7b90f`, `#140a08` | Hazard stripes |

Headlines are in Saira Extra Condensed, everything else is in Saira Condensed. Both are free ([license](fonts/OFL.txt)).
