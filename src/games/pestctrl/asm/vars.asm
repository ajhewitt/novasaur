OLD:    LXI     D, OLDT         ;STILL UNDER CP/M: SAY WHY
        MVI     C, 9
        CALL    5
        RET
OLDT:   DB      'PEST CTRL needs the ROM of the CP/M Novasaur, v2.$'
; THE PAGE WITH THE KEYS (UNPACK.ASM SHOWS IT WHILE IT WORKS). LINES: ROW, COLUMN, TEXT, 0. IN THE
; TEXT 1: COLOR, 5: LARGE LETTERS FROM HERE ON, 6: A BOX: COLOR, ROWS, COLUMNS
TKEYS:  DB      1, 87, 6, 0A4H, 18, 72, 0       ;THE NAME: CTRL IS A KEY
        DB      1, 88, 6, 0FFH, 16, 70, 0
        DB      2, 91, 5, 1, 0, 'CTRL', 0
        DB      2, 15, 5, 1, 3FH, 'PEST', 0
        DB      23, 5, 1, 3FH, 'ARROWS', 1, 0A4H, '..........', 1, 0FFH, 'MOVE', 0
        DB      32, 5, 1, 3FH, 'Q E', 1, 0A4H, '.........', 1, 0FFH, 'SIDESTEP', 0
        DB      41, 5, 1, 3FH, 'CTRL', 1, 0A4H, '............', 1, 0FFH, 'FIRE', 0
        DB      50, 5, 1, 3FH, 'SPACE', 1, 0A4H, '..........', 1, 0FFH, 'DOORS', 0
        DB      59, 5, 1, 3FH, '123', 1, 0FFH, ' GUNS    ', 1, 3FH, 'M', 1, 0FFH, ' MUSIC', 0, 0FFH
TWAIT:  DB      72, 5, 1, 0A4H, 'LOADING', 0, 0FFH
TSPACE: DB      72, 37, 1, 3FH, 'SPACE', 1, 0FFH, ' STARTS', 0, 0FFH
; THE PAGE WITH THE FOUR OF THEM
TNAME:  DB      54, 87, 6, 0A4H, 17, 72, 0
        DB      54, 88, 6, 0FFH, 16, 70, 0
        DB      55, 91, 5, 1, 0, 'CTRL', 0
        DB      55, 15, 5, 1, 3FH, 'PEST', 0
        DB      72, 37, 1, 3FH, 'SPACE', 1, 0FFH, ' STARTS', 0, 0FFH
; PLAYER: X AND Y, FRACTION AND CELL
        DS      (100H-($&0FFH))&0FFH
XF:     DB      0
XC:     DB      0
YF:     DB      0
YC:     DB      0
ANG:    DB      0
BUF:    DB      0
EDGES:  DB      0, 0            ;COLORS OF CEILING AND FLOOR AT THE EDGES
COUNT:  DB      0, 0
FLIPF:  DB      0
LASTT:  DB      0
TICKS:  DB      0
SPEED:  DB      0
HELD:   DB      0
FRESH:  DB      0               ;WENT DOWN SINCE THE LAST PICTURE
LATER:  DB      0               ;AND UP AGAIN
KUP:    DB      0
PAGEF:  DB      0, 0            ;TITLE: FRAMES, WHICH PAGE
BADTXT: DW      0               ;TITLE: WHAT IS WRONG WITH THE PICTURES, OR 0
AXIS:   DB      0
THIS:   DB      0
LAST1:  DW      0
TURNT:  DB      0
HERE:   DB      0
SPEEDB: DB      0               ;STEPS PER TICK AND WHERE THE BEAT IS: BITERS
BEATB:  DB      0
SPEEDS: DB      0               ;AND SPITTERS
BEATS:  DB      0
HEALTH: DB      0
ALIVE:  DB      0
DEAD:   DB      0
PAUSE:  DB      0
HUDN:   DB      0, 0, 0         ;NUMBERS TO BE DRAWN: HEALTH, AMMUNITION, BEETLES LEFT
WORDT:  DB      0
FLASH:  DB      0
FCOL:   DB      0
GROUP:  DB      0
SORT:   DB      0
FACING: DB      0
DIST:   DB      0
TOWARD: DB      0
SECOND: DB      0
NOW:    DB      0
SLOT:   DB      0
SIGNX:  DB      0
SIGNY:  DB      0
FTICKS: DB      0
NEXTS:  DB      15
NEXTD:  DB      17
RELOAD: DB      0
FIRE:   DB      0
WALKED: DB      0
TWICE:  DB      0
STRIDE: DB      0
TOP:    DB      0
PRIO:   DB      0               ;IMPORTANCE OF THE EFFECT THAT PLAYS
SLEFT:  DB      0               ;FRAMES LEFT OF IT
LASTS:  DB      0
CLK:    DB      0               ;CLOCK AT THAT TIME
MPOS:   DW      0               ;WHERE THE MUSIC WOULD BE: COLUMN, ROW
TUNE:   DB      0               ;0 OFF, 1 ON, 2 ON AFTER THIS EFFECT
LOUD:   DB      0               ;0: THE AUDIO MODE IS OFF
WAT:    DW      0               ;WHERE THE NEXT CELL GOES: COLUMN, ROW
SONGN:  DB      0               ;SONG
SONGX:  DB      80H             ;THE ONE THAT COMES AGAIN AND AGAIN, 80H: NONE
FXTAG:  DB      0               ;THE EFFECT THAT IS IN ROWS A0-A5
SONGP:  DW      0               ;ITS NEXT BAR
HEAD:   DB      0, 0            ;CELLS IN A BAR, BYTES IN A CELL
BARE:   DB      0, 0            ;PATTERNS OF THIS BAR
CELLS:  DB      0               ;CELLS LEFT IN IT
NOTEP:  DW      0
SEG:    DB      0               ;THE SEGMENT THAT SOUNDS
LEFT:   DB      0               ;BYTES LEFT OF IT
TIMES:  DB      0               ;HOW OFTEN IT COMES YET
NBYTE:  DW      0               ;ITS NEXT BYTE: COLUMN, ROW
MWAS:   DB      0
BASE:   DB      0
SUM:    DW      0
DIR:    DB      0
DOTAT:  DW      0
INK:    DB      49H, 0A4H       ;PAPER, INK
SEED:   DW      0
SERVER: DB      0
HELD2:  DB      0               ;KEYS THAT COUNT ONCE: DOWN NOW,
PRESSD: DB      0               ;WENT DOWN SINCE THE LAST PICTURE. SPACE OR ENTER, 1, 2, 3, FIRE, -, 4, 5
GOING:  DB      0               ;KEYS THAT MOVE HIM
NAILS:  DB      0               ;THESE FOUR ARE WHAT HE CARRIES,
PLASMA: DB      0               ;CELLS
WEAPON: DB      1               ;THE GUN HE HAS CHOSEN: 1 TO 3
HASW:   DB      0               ;BIT 0 TO 2: HE HAS IT
HAND:   DB      0               ;IN HIS HANDS: THAT GUN, OR 0, HIS FIST
BLOW:   DB      0               ;NOT 0: HE STRIKES AS SOON AS HE CAN
PUNCH:  DB      0               ;WHERE HIS FIST IS: 3, 2, 1, ONE STEP IN EACH PICTURE, 0 AT REST
STOCKD: DB      0, 0, 1, 0      ;AND WHAT HE HAD WHEN HE CAME TO THIS FLOOR
GUNPG:  DB      0               ;PAGE OF ITS PICTURES
GUNUP:  DB      0               ;HOW FAR IT IS STILL BELOW * 4
HUDW:   DB      0
HUDG:   DB      0
SPEEDV: DB      0
SPKIND: DB      0
APL:    DB      0
TARGX:  DW      0               ;WHERE THE NEXT SHOT GOES
TARGY:  DW      0
MUTE:   DB      0
QTURN:  DB      0               ;WHAT THE QUEEN DOES NEXT
QHERE:  DB      0               ;0FFH: HER PICTURES ARE IN THE SERVER'S BANK 40 NOW
QPART:  DB      0
DUEL:   DB      0               ;1: HE IS CLOSE TO THE QUEEN, ALL OTHERS STAND DOWN
QX:     DW      0               ;WHERE SHE IS THEN
QY:     DW      0
SX:     DW      0               ;ONE STEP OF A SHOT
SY:     DW      0
SPOTP:  DW      0
WON:    DB      0
SECT:   DB      0               ;TIME: 1/75 S, SECONDS
SECS:   DW      0
APY:    DW      0
KILLS:  DW      0
DEATHS: DB      0
FLOOR:  DB      0FFH            ;WHERE WE ARE, 0 TO 4
NEXTF:  DB      0               ;WHERE WE GO
KEY:    DB      0               ;NOT 0: HE HAS THE KEY OF THIS FLOOR
HINT:   DB      0               ;1: TELL HIM WHAT TO DO HERE
BUTTON: DB      0               ;1: HE LOOKS AT THE DISPLAY OF THE ELEVATOR
RIDE:   DB      0               ;1 THE DOOR SHUTS, 2 IT MOVES, 3 THE DOOR OPENS
RDIR:   DB      0
LSTEP:  DB      0
LROW:   DB      0
LSCR:   DB      0
TOLD:   DB      0
SPI:    DB      0
DOORN:  DB      2               ;HOW MANY OF THE LIST THIS TIME
NEWCEL: DB      0               ;HE HAS COME TO ANOTHER CELL
DMOV:   DB      0FFH            ;THE DOOR THAT MOVES
DDIR:   DB      0
DPH:    DB      0
DSTEP:  DB      0
DCELL:  DW      0
SLIDP:  DW      0
SLIDS:  DW      0
GENP:   DW      0               ;TEXTURES: NEXT PAGE TO PAINT
GENN:   DB      0
SHADE:  DB      0
ROWSG:  DB      0
GPAGE:  DB      0
GROW:   DB      0
JOBP:   DW      0
AWAKE:  DW      0               ;REGIONS THAT ARE AWAKE
LEFTN:  DB      0               ;HOW MANY BEETLES ARE LEFT
HITS:   DB      4, 6, 10, QLIFE ;WHAT EACH KIND STANDS (A NAIL IS 2, FOR THE QUEEN 1)
DBANKS: DB      BANK, BANK-32, 0, BANK-32
; TEXTS
TFLOOR: DB      1, 37H, '              ', 0
TCLEAR: DB      1, 37H, '  ALL CLEAR', 0
TFIND:  DB      1, 5FH, ' FIND THE KEY', 0
TUP:    DB      1, 3FH, 'SPACE GOES UP', 0
TKEY:   DB      1, 3FH, 'THE KEY! GO UP', 0
TQUEEN: DB      1, 5FH, 'KILL THE QUEEN', 0
TCROWD: DB      1, 5FH, 'BEETLE INSIDE!', 0
TGUN1:  DB      1, 37H, ' BUG BLASTER', 0
TGUN2:  DB      1, 37H, ' MACHINE GUN', 0
TGUN3:  DB      1, 37H, '  PLASMA GUN', 0
TSYM1:  DB      1, 5FH, 3, '    ', 1, 0C2H, 12H, 1, 0A4H, 0
TSYM2:  DB      1, 0A4H, 13H, '    ', 1, 39H, 2, 0
TSYM3:  DB      1, 0F0H, 0FH, '    ', 1, 39H, 2, 0
TWON:   DB      1, 3FH, 'QUEEN IS DEAD!', 0
TEND:   DB      1, 13, 1, 3FH, 'THE MENACE IS OVER', 0
        DB      12, 37, 1, 0FFH, 'KILLED   '
TENDK:  DB      '000', 0
        DB      21, 37, 'DEATHS   '
TENDD:  DB      '000', 0
        DB      30, 37, 'TIME  '
TENDT:  DB      '000000', 0, 0FFH
TDIED:  DB      1, 5FH, ' YOU ARE DEAD', 0
TWALLS: DB      1, 3FH, 'WALLS BAD ', 0
TBUGS:  DB      1, 3FH, 'BEETLE BAD', 0
TLOST:  DB      1, 5FH, 'LOST '
TLOSTN: DB      '0000 0000', 0
;
; TABLES (GENERATED)
;
