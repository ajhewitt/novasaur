# Pest Ctrl

A first-person shooter in 160 × 80 pixels and 256 colors. There are 120 beetles on five floors, and an elevator that only goes up. You start with your fists. Each floor hides a key: find it, take it to the elevator, face the back wall and ride. The queen waits on floor 5.

![Title and the five floors](pestctrl.png)

It comes in [a box](../../../assets/games/pest-ctrl/README.md).

`lib/pestctrl.com` runs from CP/M: `A>PESTCTRL`. It needs the ROM of the CP/M Novasaur from v2 on, as `make_rom` builds it, and says so if it finds another one (`HWSTAT` in the [extended opcodes](../../../docs/extended-opcodes.md)). Loading takes 34 seconds. The file checks itself, and tells you if it was damaged on the way to the board.

| Key | |
|---|---|
| Arrows, or W A S D | Walk and turn |
| Q, E | Step sideways |
| Ctrl, right Shift | Fire, punch |
| Space, Enter | Open doors, start the elevator |
| 1, 2, 3 | Bug blaster, machine gun, plasma gun |
| M | Music off and on |
| 1 to 5 on the title | Start on that floor with all guns, to try things out |

A gun without ammo turns into a fist. A blow counts as much as one shot of the bug blaster, but only up close. After a defeat you start the floor again with the guns you had when you arrived.

## Build

```
node src/games/pestctrl/build.js                 # writes lib/pestctrl.com
node src/games/pestctrl/build.js pestctrl.asm    # the program for the kernel bank as one source file
```

It needs Node 18 or later and nothing else. `emulator/test/run.js` loads the file, waits for the game's own test, and lets a robot play on three floors. Every picture is compared with one that is calculated from the state of the game.

## Files

| File | |
|---|---|
| `asm/` | The game. `program.js` joins the parts in this order: main map move … tables, see `PARTS` |
| `start/loader.asm` | The first thing that runs: checks the file, starts the game in the kernel bank, then stays in its own context as the server for pictures, floors and sounds |
| `start/first.asm`, `start/unpack.asm` | Get the packed program from the server and unpack it, behind the page with the keys |
| `floors.js` | The five floors as text: walls, doors, who and what is where, how many attack at once, speeds. Easy to change. `node floors.js` checks them: every place can be reached, every door has walls beside it |
| `walls.js` | Textures as text, colors, tables for the walls |
| `pictures.js` | Picture banks for VSPR, and a model of the instruction |
| `view/` | Tables for VIEW, VEYE and VMAP, and models of them |
| `sound/` | Songs as text (`songs.js`), instruments (`bank.js`), effects (`fx.js`). `build.js` puts them into rows and tables. `node sound/tracker.js folder` saves the songs as WAV files, `node sound/fx.js folder` the effects |
| `art/` | Python scripts that draw the pictures, with cairocffi, numpy, Pillow and scipy. `spitter.py` writes `first.json`, then `new.py` adds the rest and writes `pictures.json`, which the build uses. The fist was made from a photo that is not here, so `new.py` keeps the one in `pictures.json` |
| `pack.js`, `file.js` | The packer, and the builder of the `.com` file |
| `cache/` | Which places of a floor can see each other. That takes two minutes to calculate, so `floors.js` keeps it. A changed floor gets a new file by itself |

## How the two contexts work together

No instruction crosses the banks, so the game and its server talk like the system does: with messages. The game runs in the kernel bank (context 1), the server in the context that ran the loader under CP/M. The game fills registers, sends them with IPCSND and yields. The server does the work in its own memory or in video memory and answers with CMDSND. The request is in C:

| C | |
|---|---|
| C0 | Are you there? HL comes back as the place of the packed program |
| C1 | B rows of 128 bytes from [DE] to video [HL] |
| C2 | Picture [DE] into rows 0 to 55 (VSPR). B is its size, HL the column of its middle |
| C3 | B rows of 240 bytes to video [HL], one page each from DE on: long effects |
| C4 | Like C2 for the left half of a picture. The right half is its mirror image |
| C5 | Exchange B pages from D and from H on: the queen for the spitter |
| C6 | Unpack pictures, floors, textures and long effects |
| CA, CC | Like C2 and C4, into rows 80 to 135 |

The sequence of contexts is: nobody, server, game, nobody and so on. A context runs until it yields, so there is no traffic when nobody asks. One request takes about 1 ms on top of the work itself.

## Memory

| Server | | Game | |
|---|---|---|---|
| 0000 | Floater | 0100 | Code |
| 2000 | Small things | 4800 | Lists for the elevator and the moving door |
| 4000 | Spitter | 5000 | This floor |
| 6000 | Biter | 6000 | Automap, scent, textures, color tables |
| 8000 | Queen | 7000 | Everything that moves, a page for each property |
| A000 | The five floors | 8000 | Map, colors and tables for VIEW, VEYE and VMAP |
| C600 | Textures | E600 | Step of the last start |
| CB00 | Long effects | E800 | Sums of the texture rows |
| DC00 | Server code | F000 | Patterns of the music, digits, message |
| F100 | More long effects | | |

Video memory beside the two pictures: A0 to A5 the long effect that was needed last, A6 to AF, C2 to C5 and F6 to FF effects, C6 to F5 instruments, B0 to B3 the 3D view, B4 to C1 a ring with the music. Rows 0 to 108 have songs and notes in columns 200 to 239.

## Guns and fists

`WEAPON` is the gun he has chosen, `HAND` the one he can use right now: `HANDS` in `asm/guns.asm` gives 0, the fist, if he doesn't own the chosen gun or has no ammo for it. The choice stays, so the gun is back as soon as he finds ammo. A blow hits what is drawn at least `REACH` high (`asm/main.asm`), that is one and a half cells away or less. `FISTD` in `asm/front.asm` swings the picture of the fist to the middle and back. `STOCK` in `asm/floors.asm` says what he has when he starts a floor again.
