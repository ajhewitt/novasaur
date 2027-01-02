![The front panel of the Novasaur, with its name milled into it](assets/readme/front.jpg)

# A personal computer without a microprocessor

The Novasaur is built from 34 TTL chips of the kind you could buy in 1979. It doesn't even have an ALU: a ROM knows every result in advance. It still runs CP/M and BASIC, shows 256 colors on a VGA monitor, plays music with four voices, and there is a 3D shooter for it.

![Three screens: CP/M with BASIC, the 3D shooter Pest Ctrl, and the maze game Grazer](assets/readme/screens.png)

## Try it in your browser

The [emulator](emulator/README.md) is a web page with the whole machine in it, and it runs the same ROM. It takes Ruby, Node 18 and three commands:

```
git clone https://github.com/ajhewitt/novasaur.git && cd novasaur
./make_rom -n
node emulator/build.js
```

Open `build/output/emulator.html`. The games are in the list of programs, `DIR B:` shows what else is in the ROM, and `B:BASIC` starts BASIC.

## Games and apps

![The boxes of Pest Ctrl and Grazer](assets/readme/games.jpg)

- **[Pest Ctrl](src/games/pestctrl/README.md)**, a 3D shooter: five floors of giant beetles
- **[Grazer](src/games/grazer/README.md)**, a maze game: a small dinosaur, a lot of seeds, and four beetles
- **[Tracker](src/apps/tracker/README.md)**, which plays MIDI files: the notes fall onto the keys of a piano

All of them are 8080 programs for CP/M. The machine has [extra instructions](docs/extended-opcodes.md) for what has to be fast, and your own programs can use them, too.

## How it works

![The data path: GPU and CPU take turns on the same RAM and ROM](assets/readme/datapath.svg)

| GPU | | CPU | |
|---|---|---|---|
| `H` | Horizontal memory index (counter) | `X`, `Y` | Memory index, low and high |
| `V` | Vertical memory index | `A` | Accumulator |
| `S` | Scan line, V-sync | `HL` | ALU operand, high/low nibble |
| `F` | Colors, font select | `PC`, `Pg` | Program counter and page |
| `G` | Glyph, audio sample during H-sync | `C` | Control word, includes ALU `Fn` |
| `B` | Pipeline cache, for GPU and CPU | `Ei`, `Eo`, `I`, `O` | Serial port, keyboard, expansion |

**The ROM does the math.** Two numbers and a function make an address, and the result is what is stored there.

**GPU and CPU take turns.** Each of them gets a memory 16.5 million times a second. The picture never waits, and the CPU never notices.

**The 8080 is a program.** The native code in the ROM reads 8080 instructions and carries them out (0.06 MIPS). So CP/M from 1979 runs here, and there is room for instructions that Intel never had.

**There are seven of them.** One is the kernel, two run CP/M, on the screen and on the serial port, and four are the disk drive. They only talk to each other in messages.

**The rest is software, too.** There is no sound chip, no UART and no keyboard controller. The firmware does their work while the picture is drawn.

## Hardware

![The open case: rows of TTL chips, VGA and a keyboard plugged in, the red light is on](assets/readme/novasaur.jpg)

- **Logic:** 34 TTL chips (74F), 22 for the CPU and 12 for the GPU, and one 70's PAL
- **Memory:** 512k RAM and 256k ROM
- **Clock:** 33 MHz dot clock, 8.25 MHz for GPU and CPU (3.5 MIPS)
- **Text:** 80 × 36 and up to 104 × 60 characters
- **Graphics:** up to 208 × 160 in 256 colors, or 416 × 240 in 8 colors
- **Sound:** four voices with wave table, ADSR envelope, and PCM playback
- **Disk:** 250k in RAM, kept by a battery
- **Ports:** VGA, PS/2 keyboard, RS-232, audio, expansion

The schematics are in `cad/kicad`, and the logic of the GAL is in `cad/cupl`. The ROM of each version is under [Releases](https://github.com/ajhewitt/novasaur/releases), and `make_rom` builds the next one and burns it with [minipro](https://gitlab.com/DavidGriffith/minipro).

## What is where

- `src`: the firmware, CP/M and its tools, and the games
- `build`: the assemblers, one for native code and one for the 8080
- `emulator`: the machine as a web page, which also [tests](emulator/README.md#tests) every change
- `docs`: diagrams for [draw.io](https://www.drawio.com), and the [extra instructions](docs/extended-opcodes.md)
- `cad`: schematics, the GAL, and the panels of the case
- `lib`, `fonts`: programs that go into the ROM, and the character sets
- `test`: Ruby scripts for experiments with the processor and the timing
- [`assets`](assets/README.md): pictures, game boxes and print files

## Read and watch

- [The build log on Hackaday.io](https://hackaday.io/project/164212-novasaur-cpm-ttl-retrocomputer/logs), since 2019
- [Novasaur TTL Retrocomputer](https://www.youtube.com/watch?v=J4ykbJM90S0), the talk at VCF East 2023
- [Booting from the Metal Up](https://www.youtube.com/watch?v=en0spJzeoUU), the talk at VCF East 2025

## License

[GPLv3](LICENSE), copyright 2024 Solid State Machines LLC. The pictures in `assets` are [not under this license](assets/README.md#license). The character sets come from [The Ultimate Oldschool PC Font Pack](http://int10h.org/oldschool-pc-fonts/) by VileR, under [CC BY-SA 4.0](http://creativecommons.org/licenses/by-sa/4.0/).
