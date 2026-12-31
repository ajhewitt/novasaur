# Extended opcodes

The 8080 has no documented use for the codes DD, ED and FD. The firmware takes them as prefixes: the byte that follows selects a page of the ROM (`EXT` in `build/alu_hex.rb`). With DD that page starts at once. ED and FD go through a jump page first, which has two or three cycles to prepare the work.

An 8080 assembler does not know these instructions, so a program writes them as words. The low byte comes first:

```
VFILL   EQU     55EDH           ;ED 55
        ...
        DW      VFILL
```

(`FILL` is a directive in ASM80, so the instruction is called VFILL here. In the firmware its page is `fill.nsa`.)

A place in video memory is H = row, L = column, one byte per pixel in the 256-color modes. "Memory" without "video" is the 64k of the context that runs the instruction. None of the instructions DD51 to DD6F reaches the program memory of another context.

On a ROM without them these codes do nothing, so a program can ask first:

```
XID     EQU     51DDH
        XRA     A
        DW      XID             ;A = 4, or still 0
        ORA     A
        JZ      OLDROM
```

## Arithmetic

| Code | Name | Result | Time |
|---|---|---|---|
| DD 51 | XID | A = version of this set, now 4 | 22 µs |
| FD 52 | MUL | HL = D × E | 53 µs |
| FD 53 | MULS | HL = D × E, signed | 53 µs |
| DD 54 | SIN | A = sine of A. 256 is a full turn, the result is −128 to 127 | 22 µs |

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
- Columns F0 to FF belong to the system: key and serial buffers, the context sequence, the zero pages of all contexts. If the block touches them, the instruction does nothing at all and all registers stay as they were. Only the kernel may go there.
- They work in small steps. The HAL gets its cycles in between, so a large block does not disturb the picture, the sound or the keyboard.

| Rows × columns | VFILL | BLIT, GRAB | SPRITE |
|---|---|---|---|
| 8 × 8 | 0.45 ms | 0.87 ms | 1.1 ms |
| 16 × 16 | 1.3 ms | 2.5 ms | 3.8 ms |
| 32 × 32 | | 10 ms | 14 ms |
| 1 × 128 | | 1.2 ms | 1.7 ms |
| 1 × 160 | 4.2 ms | | |
| 56 × 1 | 0.24 ms | | |
| 56 × 160 | 34 ms | | |

VFILL goes down the columns, eight rows per step. A tall, narrow block is quick, a flat, wide one is slow: for one long row BLIT is faster.

```
        LXI     H,10*256+30     ;row 10, column 30
        LXI     B,20*256+40     ;20 rows, 40 columns
        MVI     A,0C7H          ;color
        DW      VFILL
```

## 3D view

Four instructions draw a first-person view of a map with 32 × 32 cells: 160 × 56 pixels in columns 5 to 164, either in rows 0 to 55 or in rows 80 to 135 of video memory, so one picture can be shown while the other one is drawn.

| Code | Name | What it does |
|---|---|---|
| DD 5F | VEYE | Sets up the view. HL points to 8 bytes: place, direction, which of the two pictures, colors |
| DD 59 | VIEW | Draws the next B columns: ceiling, textured walls, floor. For the kernel only, because its parameters say where in video memory it draws |
| DD 60 | VMAP | Where in this view is a point of the map, and how large is a wall at that distance? |
| DD 5C | VSPR | Draws a picture of 32 × 32 pixels at that place and size. It is cut off at nearer walls, and mirrored on request |

One picture goes like this:

1. VEYE with A = 0 returns the number of columns of the first part in B, and L for VIEW.
2. VIEW. It draws up to 128 columns, for more set B and L again.
3. VEYE with A = 1. If B is not 0 now, the view has a second part: VIEW once more.
4. VMAP for everything that stands on the map. A = 0 means that it is not in the view.
5. VSPR for what is left, the most distant first.

All walls together take about 50 ms, one VSPR between 0.6 ms (far away) and 11 ms (close).

The instructions need tables in the program's own memory: the map, wall colors for every size, rays for every direction, logarithms. The headers of `view.nsa`, `veye.nsa`, `vmap.nsa` and `vspr.nsa` in `src/ext` describe every table and every register. The four share one set of variables in the zero page (rows 00 to 7F), so only one program at a time can draw a view.

## Samples

Audio modes 4 to 7 play a recording from video memory. A page is columns 00 to EF of one row, 240 bytes.

| Mode | Sample | Rate | One row lasts |
|---|---|---|---|
| 4 | 8 bits, linear | 9600 per second | 25 ms |
| 5 | 4 bits, logarithmic, two in a byte | 9600 per second | 50 ms |
| 6 | 8 bits, linear | 4800 per second | 50 ms |
| 7 | 4 bits, logarithmic, two in a byte | 4800 per second | 100 ms |

To start, write the mode to port 0A, then the last row to port 0C, then the first row to port 0D. Port 0D counts up while it plays. When it is past the last row the player stops, and it goes on as soon as port 0C is set to a later row. (In the 640 × 480 modes with 60 Hz the rates are 11% higher.)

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
| DD 1B | CRC16 | | Adds the byte in A to the checksum in BC |
| DD 1C | SAA | | Sexagesimal adjust, like DAA for minutes and seconds |
| DD 40 to 43 | VOICE | | Wave A and envelope BCDE for voice 0 to 3 |
| DD 44 to 47 | GATE | | Voice 0 to 3 off |
| DD 48 | LEVEL | | Level of voice 3 from the lower half of A, for audio modes without envelope. At the moment it leaves level and wave exchanged in the register |
| DD 49 to 4B | NOTE | | MIDI note A for voice 1 to 3 |
| DD 4C to 4F | GATE | | Voice 0 to 3 on |
| DD 50 | GLYPH | | A = row B of character C in the font |
| DD 51 to 60 | | | See above. DD 5A, 5B, 5D and 5E are inner steps |
| DD 70 to 77 | MOV video,r | | Video memory [HL] = B, C, D, E, H, L, –, A |
| DD 78 to 7F | MOV r,video | | The other way. Both leave columns F0 to FF alone |
| DD 80 to FF | | | Free for the user |

Inner steps are parts of a long instruction. The codes 0D, 20 to 3F, 5A, 5B, 5D, 5E, 61 to 6F and 76 are inner steps of the instructions on this page. A program cannot start them, they do nothing.

## Your own instructions

Pages 60 to 7F and 88 to 8F of the ROM and the codes DD 80 to DD FF are reserved for this.

1. Write the page as `src/ext/name.nsa`. It may take 43, 86 or 129 machine cycles and adds 1, 2 or 3 to VMS. Every way through the page has to take exactly that long. `sin.nsa` is a short example.
2. Give it a number in `src/inc/pages.nsa`: `$NAME_PG 0x60`.
3. Put the page and its 1, 2 or 3 into `EXT` in `build/alu_hex.rb`, at the place of its code.

## Test

`XTEST` (`src/os/xtest.asm`, `lib/xtest.com`) runs under CP/M and checks DD51 to ED58 on the real board. It also tells whether columns F0 to FF are protected.
