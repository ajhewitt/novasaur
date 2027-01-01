# What all of them share

| File | |
|---|---|
| `box.js` | Makes pictures and print files out of the page of a box |
| `modelkit.py` | The modelling kit for 3D scenes: shapes, materials, lamps, camera |
| `carton.py` | A finished box for a scene, with its printed panels on it |
| `requirements.txt` | What the scenes need |
| `solid-state-machines.png` | The logo of the company for a dark background |
| `solid-state-machines-on-light.png` | The same for a light background |

## Boxes

A box is a web page, `box.html`, with three sections side by side: `back`, `spine` and `front`. An inch is 96 pixels. Each box has a `build.js` that calls `box.js`, and that writes these files to `build/output` and the name of the folder:

| File | |
|---|---|
| `front.png`, `spine.png`, `back.png` | The panels, 300 dpi |
| `flat.jpg`, `flat.pdf` | All three side by side. The PDF has the real size, 17.5 × 9.5 inches |
| `print.pdf` | The same on a sheet of 18.5 × 10.5 inches, with 1/8 inch of bleed and crop marks for the edges and the two folds |

Both PDFs are made for printing. Words and shapes are vectors and stay sharp at every size. Paintings, lettering and portraits are pictures, and so are soft shadows and glows.

The print sheet wraps around three sides of a box. For a complete carton with flaps, ask the printer for a template and put the three panels into it.

It needs Node 18 or later and Chrome or Chromium (on Fedora: `sudo dnf install chromium`), and nothing else.

## Scenes

Covers, lettering and portraits are 3D scenes. There are no Blender files: the scripts in the folders `scene` build every shape and every material, and Blender renders them as a Python module. So a new view takes a few lines.

Blender as a module wants a certain version of Python. On Fedora:

```
sudo dnf install python3.13 gcc
python3.13 -m venv ~/scene && source ~/scene/bin/activate
pip install -r assets/common/requirements.txt
```

The scripts run in their own folder and write to `build/output`, too. A picture gets onto the box when you copy it to `images`.
