# Novasaur emulator

The whole machine in one web page: keyboard, picture, sound, serial port and the RAM disk. It works on the level of the TTL logic. Every native instruction runs with its real number of cycles, and the 8080, the HAL, the kernel and CP/M are what they are on the board: the contents of the ROM.

## The page

```
./make_rom                  # writes build/output/rom.hex, then looks for the programmer
node emulator/build.js      # writes build/output/emulator.html
```

You need Ruby for the first step and Node 18 or later for the second. It doesn't matter if `make_rom` stops at the end because there is no programmer: the image is complete by then.

`emulator.html` is a single file with the ROM and the programs from `programs.js` in it. Open it in a browser, or put it on any web server. It needs nothing from the server. The only thing it asks from elsewhere is its two typefaces from Google Fonts, and without them it uses those of the system.

To show it inside another page, for example in a Custom HTML block of WordPress:

```html
<iframe src="/emulator/" title="Novasaur emulator" allow="autoplay; fullscreen" allowfullscreen
        style="width:100%; height:920px; border:0"></iframe>
```

`allow="autoplay"` lets the sound start with the first key. WordPress does not accept HTML files as media, so the file has to go to the server by SFTP or with the file manager of the host, here as `emulator/index.html`.

What it can do:

- **Programs.** Load or drop a `.com` or Intel `.hex` file. It goes to drive A: and starts. Drive A: is kept in the browser.
- **Your own firmware.** Load or drop a `rom.hex`, and the machine restarts with it.
- **Debugger.** Step through the 8080 code of any of the seven processors, with breakpoints and memory. From the console of the browser, `nova` is the machine.
- **Serial port.** Processor 2 has its own CP/M session there.

## Tests

```
node emulator/test/run.js               # everything, about a minute
node emulator/test/run.js blocks        # only the tests with this word in their name
```

They start the ROM from `make_rom` without a browser and check that it boots, that the drives, BASIC and the serial port work, that XTEST passes, that the block instructions draw what a model says and stay out of the system's columns, that scaled sprites do no harm whatever their tables say, that a program cannot start the inner steps of long instructions or reach the messages of other contexts, and that every hex file in `lib` is what its source in `src` gives. The games bring their own tests: a robot plays them, and the screen is compared with what it should show.

`node emulator/shot.js program.com picture.png` runs a program and saves the screen.

## Files

| File | |
|---|---|
| `novasaur.js` | The machine: registers, ALU, memory, GPU, keyboard and serial line. It also reads and writes files on the RAM disk |
| `page.html` | The page, with places for the other files. `build.js` fills them in |
| `programs.js` | The programs on the page. Each one is taken from `lib` if it is there |
| `ps2.js`, `disasm.js` | Key codes, and the 8080 disassembler with the extended opcodes |
| `rom.js` | Reads a ROM image |
| `test/` | `machine.js` starts, types and reads the screen. `blocks.js` and `sprites.js` are the tests of the block instructions and of the scaled sprites |

## What it leaves out

The analog side: the picture has no VGA signal, so it says nothing about timing margins of the chips or about what a monitor does with the signal. A program that runs here still has to prove itself on the board.
