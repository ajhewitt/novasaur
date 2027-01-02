# Extended opcodes

The 8080 has no documented use for the codes DD, ED and FD. The firmware takes them as prefixes: the byte that follows selects a page of the ROM (`EXT` in `build/alu_hex.rb`). With DD that page starts at once. ED and FD go through a jump page first, which has two or three cycles to prepare the work.

An 8080 assembler does not know these instructions, so a program writes them as words. The low byte comes first:

```
VFILL   EQU     55EDH           ;ED 55
        ...
        DW      VFILL
```

(`FILL` is a directive in ASM80, so the instruction is called VFILL here. In the firmware its page is `fill.nsa`.)

A place in video memory is H = row, L = column, one byte per pixel in the 256-color modes. "Memory" without "video" is the 64k of the context that runs the instruction. None of these instructions reaches the program memory of another context.

On a ROM without them these codes do nothing, so a program can ask first:

```
HWSTAT  EQU     51DDH
        XRA     A
        DW      HWSTAT          ;A stays 0 on an older ROM
        ANI     3FH             ;platform and firmware ID
        JZ      OLDROM
        CPI     10H
        JNC     OTHER           ;not the CP/M Novasaur
```

## Hardware status

| Code | Name | Result | Time |
|---|---|---|---|
| DD 51 | HWSTAT | A = hardware status | 14 µs |

| Bit | |
|---|---|
| 7 | A keyboard was found |
| 6 | The keyboard was tested, always 1 after a start |
| 5, 4 | Platform. 0: CP/M Novasaur, 1: Unix Novasaur, 2: User Novasaur, 3: reserved |
| 3 to 0 | Firmware ID. It follows the tagged major releases: 0 is v1, 1 is v2. Every platform has its own 16 |

The byte is set on a cold start (`src/sys/kbd_start.nsa`) and stays as it is until the next one. Platform and firmware ID are `$PLATFORM` and `$FIRMWARE` in `src/inc/zpage.nsa`.

## Arithmetic

| Code | Name | Result | Time |
|---|---|---|---|
| FD 52 | MUL | HL = D × E | 53 µs |
| FD 53 | MULS | HL = D × E, signed | 53 µs |
| DD 54 | SIN | A = sine of A. 256 is a full turn, the result is −128 to 127 | 14 µs |

All other registers and the flags stay as they are. The times on this page were measured in video mode 8 with one context running. `MOV A,B` takes 14 µs there.

## Blocks in video memory

HL is the top left corner, B the number of rows, C the number of columns.

| Code | Name | What it does | Registers afterwards |
|---|---|---|---|
| ED 55 | VFILL | Fills the block with the color in A | L = L + C, C = 0 |
| ED 56 | BLIT | Copies the block from memory at DE | H = H + B, DE = DE + B × C, B = 0 |
| ED 57 | SPRITE | Like BLIT, but bytes that are zero are left out | the same |
| ED 58 | GRAB | Copies the block to memory at DE | the same |

- The bytes of one row in memory must not cross a page (xxFF to xx00).
- SPRITE takes 128 columns at most. With more it draws nothing.
- Columns F0 to FF belong to the system: key and serial buffers, the context sequence, the zero pages of all contexts. If the block touches them, the instruction does nothing at all and all registers stay as they were. Only the kernel may go there.
- They work in small steps. The HAL gets its cycles in between, so a large block does not disturb the picture, the sound or the keyboard.

| Rows × columns | VFILL | BLIT, GRAB | SPRITE |
|---|---|---|---|
| 8 × 8 | 0.45 ms | 0.67 ms | 0.65 ms |
| 16 × 16 | 1.3 ms | 2.1 ms | 2.2 ms |
| 32 × 32 | | 7.5 ms | 8.3 ms |
| 1 × 128 | | 0.91 ms | 1.0 ms |
| 1 × 160 | 4.2 ms | 1.1 ms | |
| 56 × 1 | 0.24 ms | | |
| 56 × 160 | 34 ms | | |

VFILL goes down the columns, eight rows per step. A tall, narrow block is quick, a flat, wide one is slow: for one long row BLIT is faster.

```
        LXI     H,10*256+30     ;row 10, column 30
        LXI     B,20*256+40     ;20 rows, 40 columns
        MVI     A,0C7H          ;color
        DW      VFILL
```

## Scaled sprites

| Code | Name | What it does | Time |
|---|---|---|---|
| DD 59 | VSPR | Draws a picture of 32 × 32 pixels in one of 52 sizes | 0.5 ms (C0), 6 ms (D0), 16 ms (E0), 25 ms (F3). Out of the view 46 µs |

| Register | |
|---|---|
| A | Size, C0 (small) to F3 (large) |
| B | 0: into rows 0 to 55 of video memory, anything else: into rows 80 to 135. One picture can be shown while the other one is drawn |
| HL | Column of the middle of the picture, signed. Columns 5 to 164 are used, their middle is 85. What lies outside is cut off |
| DE | The picture: D = first page of its bank, E = its first column, 00, 20, 40 ... A0. The last column instead, 1F, 3F ..., mirrors it |

All registers stay as they are. The middle of the picture is always in the middle of the 56 rows, like something that stands on the floor at some distance.

A bank is 32 pages in the program's own memory. It holds six pictures and, for each size, a table that says which row and column of the picture goes where. The header of `src/ext/vspr.nsa` describes every byte, and `bank` in `src/games/pestctrl/pictures.js` makes such a bank out of pictures. Tables with mistakes draw nonsense, but they do no harm: VSPR stays inside of its rows and columns and always comes to an end.

Row B2 of video memory can hide columns. It has a size for every column of the screen, and where that size is larger than A something stands in front. The 3D library puts the sizes of its walls there. Without walls, clear it once:

```
        LXI     H,0B205H        ;nothing in front
        LXI     B,1*256+160
        MVI     A,0C0H
        DW      VFILL
        ...
        LXI     D,4000H         ;first picture of the bank at page 40
        LXI     H,85            ;in the middle
        MVI     B,0             ;rows 0-55
        MVI     A,0E0H          ;size
        DW      VSPR
```

VSPR uses the rows 00 to 0F and 20 to 77 of the zero page, which are not saved in a context switch. So only one program at a time can use it.

## Sound

Voices 1 to 3 play notes, and voice 0 is for noise. Each of them has an envelope.

| Code | Name | What it does | Time |
|---|---|---|---|
| DD 40 to 43 | VOICE | Sets the wave and the envelope of voice 0 to 3 | 46 µs |
| DD 49 to 4B | NOTE | Sets the note of voice 1 to 3, A = MIDI number | 29 µs |
| DD 4C to 4F | GATE on | Voice 0 to 3: attack, then decay to the sustain level | 21 µs |
| DD 44 to 47 | GATE off | Voice 0 to 3: release, back to zero | 21 µs |
| DD 48 | LEVEL | Sets the level of voice 3, A = 0 to 15 | 26 µs |

| Register | For VOICE |
|---|---|
| A | Wave. 0: sine, 1: sawtooth, 2: square, 14: noise |
| B, C | Attack and decay, 0 to 15 |
| D, E | Sustain and release, 0 to 15 |

The level of a voice is 0 to 15, and the envelope moves it 15 times a second. Attack, decay and release are what it adds or takes away each time. So with 15 the whole way is one step, and with 1 it takes a second.

- MIDI numbers go from 0 to 127: 60 is middle C, 69 is A at 440 Hz. Add 128 in the video modes with 60 Hz.
- NOTE picks the version of the sawtooth or square that has no harmonics above half the sample rate (4.8 kHz), so nothing aliases. From note 92 on a square is a sine, a sawtooth from 99 on. The voice stays a sine then, until the next VOICE.
- NOTE also sets the level of a sawtooth or square back to 0, and the envelope brings it up again. A sine or noise only changes its pitch.
- Short notes work best with GATE off, NOTE, GATE on. The next step goes straight to the sustain level then, without attack and decay. Grazer plays all its notes like that.
- The pitch of voice 0 is fixed, it is the frequency of the picture. The code that would be its NOTE is LEVEL, for voice 3: in the video modes with 60 Hz the envelope of voice 3 does not move.

Port 0A sets the audio mode. Only the kernel can write to it, so a program with sound has to run there, like the games. VOICE, NOTE and GATE work in every context.

| Audio mode | |
|---|---|
| 0 | Off |
| 1, 2, 3 | Voice 0 and one, two or three of the others |
| 4 to 7 | [Samples](#samples) |

```
VOICE1  EQU     41DDH
NOTE1   EQU     49DDH
ON1     EQU     4DDDH
        ...
        MVI     A,2             ;voices 0, 1 and 2
        OUT     0AH
        MVI     A,2             ;square
        LXI     B,0F02H         ;attack 15, decay 2
        LXI     D,0804H         ;sustain 8, release 4
        DW      VOICE1
        MVI     A,69            ;A, 440 Hz
        DW      NOTE1
        DW      ON1
```

## Noise

Voice 0 is for percussion and explosions. It has an envelope but no pitch, and its wave has to be 14. An explosion is VOICE with A = 14, attack 15, decay 3, sustain 1 and release 15, then GATE on, and GATE off half a second later. With sustain 0 nothing happens, because GATE on starts a voice only if its level is below the sustain level. The other voices can play wave 14 and 15 at any pitch.

Voice 0 starts the noise again in every frame, which would be heard as a buzz. So wave 15 is wave 14 upside down, and the sign of the other voices picks one of them for each sample. Something has to play for that: a bass, the rumble of an explosion, or a noise that is too quiet to hear, like voice 1 with wave 14, sustain 4, release 15 and note 28. GATE off and then on takes it straight to that level. GATE on alone would go up to the full level first.

## Samples

Audio modes 4 to 7 play a recording from video memory. A page is columns 00 to EF of one row, 240 bytes. Up to 128 rows can play in one go, which leaves the other half of the memory for the picture.

| Mode | Sample | Rate | One row lasts | 128 rows |
|---|---|---|---|---|
| 4 | 8 bits, linear | 9600 per second | 25 ms | 3.2 s |
| 5 | 4 bits, logarithmic, two in a byte | 9600 per second | 50 ms | 6.4 s |
| 6 | 8 bits, linear | 4800 per second | 50 ms | 6.4 s |
| 7 | 4 bits, logarithmic, two in a byte | 4800 per second | 100 ms | 12.8 s |

With half the rate the sound ends at 2.4 kHz, somewhat as if it came from under water.

The 4-bit samples are [companded](https://en.wikipedia.org/wiki/Companding): three bits for the logarithm, one for the sign. A sample becomes the next level away from zero, so 32 to 63 are all stored as 6 and play as 63. The lower half of a byte plays first.

| Stored | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | A | B | C | D | E | F |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Plays | 0 | 1 | 3 | 7 | 15 | 31 | 63 | 127 | −128 | −64 | −32 | −16 | −8 | −4 | −2 | −1 |

To start, write the mode to port 0A, then the last row to port 0C, then the first row to port 0D. Port 0D counts up while it plays. When it is past the last row the player stops, and it goes on as soon as port 0C is set to a later row. (In the 640 × 480 modes with 60 Hz the rates are 9% higher.)

## The user space: 3D library

Pages 60 to 7F of the ROM and the codes DD C0 to DD FF belong to the user. Out of the box they hold a library that draws a first-person view of a map. It is also the example for [instructions of your own](#your-own-instructions): all its pages are in `src/user`, all its names in `src/inc/user.nsa`.

| Code | Name | What it does |
|---|---|---|
| DD C1 | VEYE | Sets up the view. HL points to 8 bytes: place, direction, which of the two pictures, colors |
| DD C2 | VIEW | Draws the next B columns: ceiling, textured walls, floor. For the kernel only, because its parameters say where in video memory it draws |
| DD C3 | VMAP | Where in this view is a point of the map, and how large is a wall at that distance? |

The map has 32 × 32 cells. The view is 160 × 56 pixels in columns 5 to 164, in rows 0 to 55 or 80 to 135 of video memory, the same place where VSPR draws. One picture goes like this:

1. VEYE with A = 0 returns the number of columns of the first part in B, and L for VIEW.
2. VIEW. It draws up to 128 columns, for more set B and L again.
3. VEYE with A = 1. If B is not 0 now, the view has a second part: VIEW once more.
4. VMAP for everything that stands on the map. A = 0 means that it is not in the view.
5. VSPR for what is left, the most distant first. It is cut off at nearer walls.

All walls together take about 50 ms. VEYE, VMAP and VSPR work in every context, so a program without walls can use them, too.

The library needs tables in the program's own memory: the map, wall colors for every size, rays for every direction, logarithms. The headers of `view.nsa`, `veye.nsa` and `vmap.nsa` in `src/user` describe every table and every register, and `src/games/pestctrl/view` builds them. Like VSPR it uses the rows 00 to 7F of the zero page.

The library belongs to the CP/M Novasaur. HWSTAT says platform 0 and firmware 1 or later where it can be used.

## All codes

"Kernel" means that only context 1 can use it.

| Code | Name | | What it does |
|---|---|---|---|
| ED 01 | COPYROM | | Copy ROM to memory |
| DD 02 | CLRLN | inner | Clear a line, started by the console |
| FD 02 | BOOTCPU | | Start a context from the beginning: the kernel names it in A, every other context starts itself again |
| DD 03 | CTXSW | inner | Context switch |
| ED 03 | REBOOT | kernel | Restart in the video mode A |
| DD 04 | MVCTX | kernel | A into entry H of the context sequence, sequence starts again |
| DD 05 | CMDSND | | Send a command to the kernel and wait for the answer |
| ED 06 | YIELD | | In the kernel: wait for the next context switch. In the others: wait for a signal |
| DD 07 | SIGNAL | kernel | Wake up context A |
| DD 08 | IPCSND | kernel | Send registers to context A |
| DD 09 | IPCRCV | kernel | Get registers of context A |
| ED 0A | RECSEND | | Record to shared memory |
| ED 0B | RECXFER | kernel | Move a record from one context's shared memory to another's |
| ED 0C | RECRECV | | Record from shared memory |
| DD 10, 11 | SERSEND, SERRECV | kernel | Serial port from and to the shared memory of context A |
| ED 10 | BCDA | | BC = A as BCD |
| ED 11, 12 | SECS, MINS | | C = seconds, minutes of the uptime as BCD |
| ED 13 | DAYHR | | B = days, C = hours as BCD |
| DD 12 | DMA | | Copy C bytes from DE + 1 to HL + 1 |
| DD 14 to 16 | DSKSEND, DSKRECV, DSKCHK | | Disk records with check bytes |
| DD 17 | CHKSUM | | Checksum of A bytes in one page |
| DD 18, 19 | SHMRD, SHMWR | | E = byte D of the shared memory, and back. The kernel names the context in A, all others get their own |
| DD 1A | RAND | | BC = next random number |
| DD 1C | SAA | | Sexagesimal adjust, like DAA for minutes and seconds |
| DD 40 to 4F | VOICE, GATE, LEVEL, NOTE | | Sound, see above |
| DD 50 | GLYPH | | A = row B of character C in the font |
| DD 51 to ED 58 | | | See above |
| DD 59 | VSPR | | Scaled sprite, see above |
| DD 70 to 77 | MOV video,r | | Video memory [HL] = B, C, D, E, H, L, –, A |
| DD 78 to 7F | MOV r,video | | The other way. Both leave columns F0 to FF alone |
| DD C1 to C3 | | | 3D library, see above |
| DD C0, C4 to FF | | | The rest of the user space. C4 to DE are inner steps of the 3D library |

Inner steps are parts of a long instruction. The codes 0D, 20 to 3F and C4 to DE are inner steps of the instructions on this page, and so are 0B, 52, 53 and 55 to 58 after DD. A program cannot start them, they do nothing (`STEPS` and `USER_STEPS` in `build/alu_hex.rb`). All other codes are free for later parts of the standard set.

## Your own instructions

The user space is yours: 32 pages (60 to 7F) and 64 codes (DD C0 to DD FF). The 3D library leaves the pages 7A to 7F and the codes C0 and DF to FF. If you want all of it, take the library out. Pest Ctrl will not run then, everything else will.

1. Empty `src/user`.
2. Empty `src/inc/user.nsa`. It has the names of the library's pages, codes and variables.
3. In `build/alu_hex.rb` set the codes C1 to DE of `EXT` back to `0x90,1` and `USER_STEPS` to `[]`.
4. In `src/inc/zpage.nsa` set `$PLATFORM` to 2. That makes it a User Novasaur, HWSTAT tells every program, and `$FIRMWARE` counts your own versions.

The tables `$LOGP`, `$LOGN` and `$SIGN9` (FNC 13 to 15) are only used by the library, too.

To add an instruction:

1. Write the page as `src/user/name.nsa`. It may take 43, 86 or 129 machine cycles and adds 1, 2 or 3 to VMS. Every way through the page has to take exactly that long. `src/ext/sin.nsa` is a short example. Its work is done after 12 cycles, so it fetches the next instruction in the time that is left. Pages without that time end with `$FETCH`, like `gate.nsa`.
2. Give it a number in `src/inc/user.nsa`: `$NAME_PG 0x60`.
3. Put the page and its 1, 2 or 3 into `EXT` in `build/alu_hex.rb`, at the place of its code.
4. If it takes several steps, give each one a code and list those in `USER_STEPS`. Then a program can only start it from the beginning.

What sits where in the ROM:

| ROM pages | |
|---|---|
| 00 to 1F | Dispatch, system |
| 20 to 2F | Operating system and utilities, 2A to 2F are free |
| 30 to 33 | Sound, 33 is free |
| 34 to 3F | Graphics, 3D to 3F are free |
| 40 to 4F | Free |
| 50 to 5F | Scaled sprites |
| 60 to 7F | User space |
| 80 to 8F | Start. 88 to 8F are for the user, too |
| 90 to DF | 8080 instructions |
| E0 to F9 | Hardware (HAL) |

## Test

`XTEST` (`src/os/xtest.asm`, `lib/xtest.com`) runs under CP/M and checks DD51 to ED58 on the real board. It also shows the platform and the firmware ID, and whether columns F0 to FF are protected.
