; TITLE: 'PEST CTRL'
;
; A first person shooter for the Novasaur: five floors with an elevator, doors, three guns, four
; kinds of beetles. The green ones run at you and bite, the violet ones keep away and spit venom,
; the red ones float and send balls of fire. The first floor belongs to the green ones, the violet
; ones join in on the second and the red ones on the third. The queen waits on the last floor. The
; elevator goes only up, and only with the key that lies somewhere on each floor. You start with
; nothing but your fists, the first gun lies at the end of the room straight ahead. Whenever the gun
; you have chosen is empty you box: one blow each time you press the key, and only what stands right
; in front of you.
;
; Arrow keys or WASD walk and turn, Q and E step sideways, CTRL (or the right Shift key) fires,
; 1 2 3 take a gun, SPACE (or ENTER) opens and shuts doors and starts the elevator: walk in, the
; display is on the back wall. M turns the music on and off, Ctrl-Alt-Del leaves. 1 to 5 on the
; title start on that floor with all guns.
;
; The walls are drawn by VIEW, everything that moves by VSPR (DD59). VEYE and VMAP say where the walls
; and the beetles are. VIEW, VEYE and VMAP are the 3D library that comes with the ROM, in the space for
; user instructions (DDC1 to DDDE). This program runs in the kernel bank. The pictures,
; floors, textures and long sound effects stay in the bank of the loader (start/loader.asm), which
; draws and copies on request. All requests and answers go through the message passing of the
; firmware (IPCSND, CMDSND, IPCRCV, YIELD), nothing else crosses a bank.
;
; It draws one picture and four things first and adds up all pixels. The panel says
; WALLS BAD or BEETLE BAD if VIEW or VSPR gave anything else than calculated.
;
; pestctrl.com is this program packed to about half its size, behind start/loader.asm, which
; checks the file, and start/unpack.asm, which also puts the samples and the songs into video
; memory. This program alone would find something else there.
;
        .PROJECT pestctrl.com
;
HWSTAT  EQU     51DDH           ;A = KEYBOARD, PLATFORM, FIRMWARE ID
MVCTX   EQU     04DDH           ;SEQUENCE OF CONTEXTS: PLACE H = A, START OVER
YIELD   EQU     06EDH           ;UNTIL IT IS OUR TURN AGAIN
IPCSND  EQU     08DDH           ;REGISTERS -> CONTEXT A
IPCRCV  EQU     09DDH           ;ANSWER OF CONTEXT A -> REGISTERS
VEYE    EQU     0C1DDH          ;SET UP PART A OF THE VIEW, B = ITS COLUMNS. HL -> PLACE OF THE PLAYER
VMAP    EQU     0C3DDH          ;POINT DE, BC OF THE MAP: A = SIZE, HL = COLUMN
VIEW    EQU     0C2DDH          ;3D VIEW, B COLUMNS
SINE    EQU     54DDH           ;A = SIN A
MUL     EQU     52FDH           ;HL = D*E
MULS    EQU     53FDH           ;SAME, SIGNED
VFILL   EQU     55EDH           ;VIDEO [HL], B ROWS, C COLUMNS = A
BLIT    EQU     56EDH           ;VIDEO [HL] = MEMORY [DE]
DMA     EQU     12DDH           ;C BYTES [DE+1] -> [HL+1], C = 0: 256
GRAB    EQU     58EDH           ;MEMORY [DE] = VIDEO [HL]
GLYPH   EQU     50DDH           ;A = ROW B OF CHARACTER C
SPRITE  EQU     57EDH           ;VIDEO [HL] = MEMORY [DE], 0 IS TRANSPARENT
RAND    EQU     1ADDH           ;BC = NEXT RANDOM NUMBER
VIDD    EQU     72DDH           ;VIDEO [HL] = D
VIDE    EQU     73DDH           ;VIDEO [HL] = E
KSCAN   EQU     0AH             ;RAW SCAN CODE, 0 = NONE
PCMEND  EQU     0CH             ;SAMPLES: LAST ROW TO PLAY
PCMROW  EQU     0DH             ;AND THE ROW THAT PLAYS
PCMCOL  EQU     88H             ;CELLS OF THE KERNEL: THE COLUMN IT PLAYED LAST,
AUDIOM  EQU     0CEH            ;AUDIO MODE, 0 = NONE, 7 = 4800 SAMPLES OF 4 BITS PER SECOND
AUDIO   EQU     0FFH            ;AND THE SOUND OUTPUT
VSTART  EQU     30H
CLOCK   EQU     3AH             ;0-128 WITHIN A FRAME
FRAME   EQU     3BH
TIME0   EQU     3CH
;
; MEMORY THE INSTRUCTION READS (PAGES)
;
WORLD   EQU     80H             ;80-BF: COLORS, MAP, SIZE TABLES
UTAB    EQU     0C0H            ;C0-CF: PLACE ON THE WALL -> TEXTURE COLUMN
;                               ;D0: LOG OF HEIGHT -> SIZE
;                               ;D1-D6: POINT -> SCREEN
;                               ;D7-E2: RAYS FOR EVERY DIRECTION
; OURS
STACK   EQU     0F800H
BOX     EQU     0E600H          ;0A5H, LAST STEP OF THE START, ITS COMPLEMENT
WHOIS   EQU     0E603H          ;CONTEXT OF THE LOADER, WHICH KEEPS THE PICTURES AND DRAWS THEM
R       EQU     72              ;HALF WIDTH OF THE PLAYER, 1/256 CELL
BANK    EQU     60H             ;IN THE SERVER'S MEMORY: 60-7F THE BITER, 40-5F THE SPITTER OR THE QUEEN,
;                               ;20-3F VENOM AND THINGS, 0-1F THE FLOATER
FLOORS  EQU     0A000H          ;THERE, TOO: RECORDS OF THE FLOORS, 1920 BYTES EACH
TEXTU   EQU     0C600H          ;AND TEXTURES, 128 BYTES EACH
;
; IN OUR OWN MEMORY
;
SHIFTL  EQU     4800H           ;48-4F: LISTS OF WHAT TO COPY WHILE THE ELEVATOR MOVES
FLOORD  EQU     5000H           ;50-57: THE RECORD OF THIS FLOOR
ROOMS   EQU     FLOORD+211H
SIGHTS  EQU     FLOORD+422H
MLIST   EQU     FLOORD+640H
ILIST   EQU     FLOORD+6C0H
DLIST   EQU     FLOORD+700H
LOOKS   EQU     FLOORD+740H
SHIFTD  EQU     5800H           ;58-5F: THE SAME FOR A DOOR
PTAB    EQU     6700H           ;PLACES OF ALL BEETLES, FOR THE BALLS OF PLASMA
SEEN    EQU     60H             ;60-62: CELLS ON THE AUTOMAP
SCENT   EQU     64H             ;64-66: WHEN THE PLAYER WAS IN EACH CELL
TEXP    EQU     68H             ;68-6A: TEXTURES OF THE THREE WALLS
LUTP    EQU     6BH             ;6B-6F: SUM OF STEPS -> COLOR, FOR FIVE SLOTS
TEXS    EQU     0E8H            ;E8-EA: SUMS OF 2 AND OF 4 ROWS OF THE TEXTURES
;
; MAP VALUES: PAGE WITH THE TEXTURE COLUMNS OF A WALL. (1: FREE, 2: A BEETLE)
;
DOORV   EQU     0CCH            ;A DOOR
MOVV    EQU     0CEH            ;A DOOR THAT MOVES
LIFTV   EQU     0E4H            ;THE ELEVATOR
CABIN   EQU     (WORLD+11)*256+129 ;ITS TWO CELLS IN THE MAP
;
; EVERYTHING THAT MOVES OR LIES ABOUT HAS A NUMBER: 0-3 BITERS, 4-7 ALL OTHER BEETLES, 8-11 WHAT
; THEY SHOOT, 12-14 HIS PLASMA, 15-16 SPLASHES, 17-20 THE DEAD, 21-31 THINGS TO PICK UP. ONE PAGE
; FOR EACH PROPERTY
;
REACH   EQU     214             ;SIZE OF A BEETLE ONE CELL AND A HALF AWAY: AS FAR AS HIS FIST REACHES
QLIFE   EQU     248             ;THE QUEEN. HER BAR HAS A COLUMN FOR 4 OF THESE
NBUG    EQU     8
NVEN    EQU     8               ;FIRST SHOT
NPLA    EQU     12
NSPL    EQU     15
NDEAD   EQU     17
NTHG    EQU     21
NALL    EQU     32
XCELL   EQU     70H            ;ITS CELL
YCELL   EQU     71H
WAYS    EQU     72H            ;WALKS 0 RIGHT, 1 DOWN, 2 LEFT, 3 UP, +4: STANDS, 8: LIES AT XFR, YFR
COLL    EQU     73H            ;COLUMN ON THE SCREEN
COLH    EQU     74H
LIST    EQU     75H            ;THOSE IN SIGHT: SIZE, NUMBER
WHO     EQU     77H             ;BEETLE: ITS NUMBER IN THE LIST OF THIS FLOOR
KIND    EQU     78H             ;0 NOTHING, 1 BITER, 2 SPITTER, 3 FLOATER, 4 THE QUEEN, 5-8 THE SAME DEAD,
;                               ;9 VENOM, 10 FIRE, 11 PLASMA, 12 SPLASH, 13 BLAST, 14 NAILS, 15 FIRST AID,
;                               ;16 CELLS, 17 MACHINE GUN, 18 PLASMA GUN, 19 THE KEY, 20 HIS FIRST GUN
XFR     EQU     79H            ;PLACE IN THE CELL
YFR     EQU     7AH
LIFE    EQU     7BH            ;HITS IT STILL TAKES, OR TICKS LEFT
VX      EQU     7CH            ;VENOM: SPEED. SPITTER: BEATS UNTIL IT MAY SPIT AGAIN
VY      EQU     7DH            ;BEETLE: 1 = BITES OR SPITS IN THE MIDDLE OF THIS BEAT
ROOM    EQU     7EH            ;PART OF THE HALL IT IS IN, ONE BIT FOR EACH OF 8. 0: NOT THERE AT ALL
WORDS   EQU     0F8H            ;F8-FF: MESSAGE (COLUMNS 16-127), BEHIND IT THE DIGITS
ROWBUF  EQU     0F600H          ;ONE ROW OF THE PICTURE, ONE CELL OF THE MUSIC
NOTES   EQU     0F010H          ;PATTERN OF NOTES, PATTERN OF DRUMS, 16 EACH
SEGT    EQU     0F0H            ;F0-F4, COLUMNS 64-183: THE SEGMENTS OF THE NOTES
UBASE   EQU     0F600H          ;(ONLY WHILE THE TABLES ARE MADE)
SCR     EQU     0B300H          ;SCRATCH ROW OF VIDEO MEMORY
DEPTH   EQU     0B205H          ;SIZE OF THE WALL IN EACH COLUMN
MAPX    EQU     112             ;AUTOMAP ON SCREEN
MAPY    EQU     57
;
        ORG     100H
        XRA     A
        DW      HWSTAT          ;STAYS 0 ON FIRMWARE WITHOUT IT
        ANI     7FH             ;BIT 6 IS ALWAYS 1, 5 AND 4 ARE THE PLATFORM: 0 IS THE CP/M NOVASAUR
        CPI     41H
        JC      OLD
        CPI     50H
        JNC     OLD
        LXI     H, (LAST-1)&0FF00H|8 ;PAGES, VIDEO MODE 8
        CALL    3CH             ;MOVE TO THE KERNEL BANK, RUN AGAIN
        LXI     SP, STACK
        IN      VSTART          ;UNPACK.ASM SHOWS THE TITLE ALREADY
        CPI     79
        JZ      START1
        XRA     A
        LXI     H, 80*256
        LXI     B, 80*256+200
        DW      VFILL
        MVI     B, 80
        LXI     D, TKEYS
        CALL    TITLE
        LXI     D, TWAIT
        CALL    TITLE
        MVI     A, 79           ;ROWS 80-159 ON SCREEN
        OUT     VSTART
START1: MVI     A, 0C3H         ;RST 2-7 ALL LEAD TO 38H
        STA     38H
        LXI     H, LOST
        SHLD    39H
        XRA     A
        LXI     H, 0
        LXI     B, 80*256+200
        DW      VFILL
        LXI     H, DEPTH-5      ;0 BESIDE THE VIEW: VSPR STAYS INSIDE. (IF A WALL HIDES THE FIRST COLUMN
        LXI     B, 1*256+5      ;IT WOULD USE THE ONE BEFORE IT)
        DW      VFILL
        CALL    BARUP           ;6 (UNPACK.ASM HAS DRAWN FIVE)
        CALL    TABLES
        CALL    BARUP           ;9
        CALL    DIGITS
        CALL    GAME            ;THE FIRST FLOOR
        XRA     A
        STA     NEXTF
        STA     LSTEP
        CALL    FRESHM
        IN      FRAME
        ADI     2
        STA     FLIPF
START2: CALL    LOAD
        JZ      START2
        CALL    BARUP           ;10
        LXI     H, SCENE        ;DOES THE BOARD DRAW AS IT SHOULD?
        LXI     D, XF
        MVI     C, 5
        CALL    COPYB
        CALL    EYE
        CALL    SHOW
        CALL    TEST
        JZ      START3
        CALL    EYE
        CALL    SHOW            ;NO. ARE THE WALLS ALONE RIGHT?
        LXI     D, WALLSUM
        CALL    TOTAL
        LXI     D, TBUGS
        JZ      START4
        LXI     D, TWALLS
START4: XCHG
        SHLD    BADTXT
;
; TWO PAGES THAT TAKE TURNS: ALL FOUR OF THEM (THE PICTURE FROM ROW 0 ON), THE KEYS (FROM ROW 80 ON)
;
START3: XRA     A
        LXI     H, 5
        LXI     B, 80*256+160
        DW      VFILL
        MVI     A, 0C0H         ;(THE WALLS ARE FAR AWAY)
        LXI     H, DEPTH
        LXI     B, 1*256+160
        DW      VFILL
START5: MVI     A, 1            ;THE QUEEN USES THE PLACE OF THE SPITTER
        CALL    QSWAP
        JNZ     START5
        LXI     H, 85
        LXI     D, (BANK-32)*256
        LXI     B, 0DCC4H       ;(TWO HALVES)
        CALL    ASK
START6: XRA     A
        CALL    QSWAP
        JNZ     START6
        MVI     A, 0D6H
        LXI     H, 26
        LXI     D, BANK*256+80H
        CALL    PICT
        MVI     A, 0D6H
        LXI     H, 143
        LXI     D, (BANK-32)*256+80H
        CALL    PICT
        MVI     A, 0D0H
        LXI     H, 54
        LXI     D, (BANK-96)*256
        CALL    PICT
        MVI     B, 0
        LXI     D, TNAME
        CALL    TITLE
        MVI     A, 255
        OUT     VSTART
        XRA     A
        LXI     H, 80*256+5
        LXI     B, 80*256+160
        DW      VFILL
        MVI     B, 80
        LXI     D, TKEYS
        CALL    TITLE
        LXI     D, TSPACE
        CALL    TITLE
        LHLD    BADTXT          ;WHAT THE FIRST PICTURES HAVE SHOWN
        XCHG
        MOV     A, D
        ORA     A
        CNZ     REPORT
        LXI     H, 0
        SHLD    PAGEF
        MVI     A, 1
        STA     BUF
        CALL    SEGS
        XRA     A
        CALL    SONGA           ;THE SLOW SONG
        CALL    TUNEON
READY:  CALL    KEYS
        CALL    MKEY
        CALL    SOUND
        CALL    PAGES
        LDA     PRESSD          ;(1 TO 5: STRAIGHT TO THAT FLOOR, WITH ALL GUNS)
        ANI     0CEH
        JNZ     CHEAT
        CALL    GOKEY
        JZ      READY
        CALL    GAME
        XRA     A
BEGIN:  STA     NEXTF
        MVI     A, 255
        OUT     VSTART
        CALL    PANEL
        XRA     A
        STA     HELD
        STA     LSTEP
        IN      FRAME           ;NEVER THE SAME GAME AGAIN
        STA     SEED
        IN      TIME0
        STA     SEED+1
        CALL    FRESHM
        LXI     B, 11*256+3
        MVI     A, DOORV
        CALL    SETC
        MVI     A, 128          ;HE STANDS IN THE ELEVATOR, WHICH IS ALREADY MOVING
        STA     ANG
        MVI     A, 1
        STA     RDIR
        INR     A
        STA     RIDE
        LXI     H, FXWAVE
        CALL    PLAY
        CALL    NEWSF
        CALL    TICK
LOOP:   CALL    KEYS
        CALL    TICK
        CALL    TIMER
        CALL    MKEY
        CALL    SOUND
        CALL    LIVE            ;DYING, STARTING AGAIN
        CALL    GUNKEY
        CALL    LIFT
        CALL    DOORS
        CALL    MOVE
        CALL    WAKE
        CALL    CRAWL
        CALL    ACT
        CALL    WHERE
        CALL    FLY             ;(AFTER WHERE: HE MISSES NOTHING, EVEN IF HE RUNS)
        CALL    EYE
        CALL    ACTORS
        CALL    PULL
        CALL    SHOW
        CALL    SOUND
        CALL    SHOOT
        CALL    DRAW
        CALL    FRONT
        CALL    FLIP
        JMP     LOOP
CHEAT:  MOV     B, A
        PUSH    B
        CALL    GAME
        MVI     A, 7
        STA     HASW
        MVI     A, 99
        STA     NAILS
        STA     PLASMA
        POP     B
        MVI     C, 4            ;5: BIT 7, 4: BIT 6, 1 TO 3: BITS 1 TO 3
        MOV     A, B
        ADD     A
        JC      CHEA2
        DCR     C
        ADD     A
        JC      CHEA2
        MOV     A, B
        RRC
        ANI     7
        MVI     C, 0FFH
CHEA1:  INR     C
        ORA     A
        RAR
        ORA     A
        JNZ     CHEA1
CHEA2:  MOV     A, C
        JMP     BEGIN
;
; THE PAGES OF THE TITLE: 7 SECONDS FOR THE PICTURE, 3 1/2 FOR THE KEYS
;
PAGES:  CALL    TICK
        LXI     H, PAGEF
        ADD     M
        MOV     M, A
        RNC                     ;256 FRAMES ARE NOT OVER
        INX     H
        INR     M
        MOV     A, M
        CPI     3
        JC      PAGE1
        XRA     A
        MOV     M, A
PAGE1:  CPI     2
        MVI     A, 255
        JNZ     PAGE2
        MVI     A, 79
PAGE2:  OUT     VSTART
        RET
;
; SHOW THE NEW PICTURE FROM THE NEXT FRAME ON
;
FLIP:   LDA     BUF
        ORA     A
        MVI     A, 255
        JZ      FLIP1
        MVI     A, 79
FLIP1:  OUT     VSTART
        IN      FRAME
        STA     FLIPF
        LDA     BUF
        XRI     1
        STA     BUF
        RET
;
; ---------------------------------------------------------------------
; THE PICTURE: ONE OR TWO PARTS, SPLIT WHERE A RAY COMPONENT CHANGES SIGN
; ---------------------------------------------------------------------
;
EYE:    LXI     H, XF           ;PLACE, DIRECTION, WHICH PICTURE, TWO COLORS
        XRA     A
        DW      VEYE            ;THE FIRST PART. (VMAP KNOWS NOW WHERE WE ARE)
        MOV     A, B
        STA     COUNT
        RET
;
SHOW:   IN      FRAME           ;IS THE LAST PICTURE ON SCREEN YET?
        LXI     H, FLIPF
        CMP     M
        JZ      SHOW
        MVI     L, 19H
        LDA     COUNT
        CALL    SHOW1
        MVI     A, 1            ;IS THERE A SECOND PART?
        DW      VEYE
        MOV     A, B
        ORA     A
        RZ
SHOW1:  CPI     129             ;A COLUMNS, AT MOST 128 AT ONCE
        JC      SHOW2
        SUI     128
        MVI     B, 128
        DW      VIEW
SHOW2:  MOV     B, A
        DW      VIEW
        RET
;
; ---------------------------------------------------------------------
; KEYS: ONE BIT PER KEY THAT IS DOWN
; ---------------------------------------------------------------------
;
KEYS:   LXI     H, HELD         ;KEYS THAT WENT DOWN AND UP WITHIN ONE PICTURE COUNT FOR THAT
        LDA     LATER           ;PICTURE, THEY ARE RELEASED NOW
        CMA
        ANA     M
        MOV     M, A
        XRA     A
        STA     LATER
        STA     FRESH
        STA     PRESSD
KEYS1:  IN      KSCAN
        ORA     A
        RZ
        CPI     0E0H
        JZ      KEYS1
        LXI     H, KUP
        CPI     0F0H
        JZ      KEY2
        MOV     B, A
        MOV     C, M            ;1 = RELEASED
        MVI     M, 0
        LXI     H, KEYTB2       ;KEYS THAT COUNT ONCE, WHEN THEY GO DOWN
KEY6:   MOV     A, M
        ORA     A
        JZ      KEY9
        INX     H
        CMP     B
        MOV     D, M
        INX     H
        JNZ     KEY6
        LXI     H, HELD2
        MOV     A, C
        ORA     A
        JZ      KEY7
        MOV     A, D
        CMA
        ANA     M
        MOV     M, A
        JMP     KEY9
KEY7:   MOV     A, M
        ANA     D
        JNZ     KEY9            ;(IT ONLY REPEATS)
        MOV     A, M
        ORA     D
        MOV     M, A
        LXI     H, PRESSD
        MOV     A, M
        ORA     D
        MOV     M, A
KEY9:   LXI     H, KEYTAB
KEY1:   MOV     A, M
        ORA     A
        JZ      KEYS1
        INX     H
        CMP     B
        MOV     A, M
        INX     H
        JNZ     KEY1
        MOV     B, A
        LXI     H, HELD
        DCR     C
        JZ      KEY3
        ORA     M
        MOV     M, A
        LXI     H, FRESH
        MOV     A, M
        ORA     B
        MOV     M, A
        LXI     H, LATER
        MOV     A, B
        JMP     KEY5
KEY3:   LDA     FRESH
        ANA     B
        MOV     A, B
        JZ      KEY5
        LXI     H, LATER
        ORA     M
        MOV     M, A
        JMP     KEYS1
KEY5:   CMA
        ANA     M
        MOV     M, A
        JMP     KEYS1
KEY2:   MVI     M, 1
        JMP     KEYS1
; NZ: HE WANTS TO GO ON (SPACE, ENTER OR FIRE)
;
GOKEY:  LDA     PRESSD
        ANI     1
        RNZ
        LDA     HELD
        ANI     64
        RET
KEYTAB: DB      74H,1, 6BH,2, 75H,4, 72H,8              ;ARROWS
        DB      23H,1, 1CH,2, 1DH,4, 1BH,8              ;D A W S
        DB      24H,16, 15H,32                          ;E Q
        DB      14H,64, 59H,64, 3AH,128, 0              ;CTRL, RIGHT SHIFT, M
KEYTB2: DB      29H,1, 5AH,1, 16H,2, 1EH,4, 26H,8       ;SPACE OR ENTER, 1 2 3
        DB      25H,64, 2EH,128, 14H,16, 59H,16, 0      ;4 5, FIRE (FOR HIS FIST)
;
; FRAMES SINCE THE LAST PICTURE -> TICKS
;
TICK:   LXI     H, LASTT
        CALL    SINCE
        CPI     21              ;(LONGER THAN THAT TAKES ONLY WHAT IS NOT PART OF THE GAME)
        JC      TICK1
        MVI     A, 20
TICK1:  STA     TICKS
        RET
;
; HOW LONG DOES HE PLAY? 75 FRAMES ARE A SECOND
;
TIMER:  LDA     WON
        ORA     A
        RNZ
        LXI     H, SECT
        LDA     TICKS
        ADD     M
        MOV     M, A
        SUI     75
        RC
        MOV     M, A
        LHLD    SECS
        INX     H
        SHLD    SECS
        RET
;
; A = FRAMES SINCE THE LAST CALL WITH THE SAME HL, UP TO 61. KEEPS DE
;
SINCE:  IN      TIME0
        MOV     B, A
        IN      FRAME
        MOV     C, A
        IN      CLOCK
        ORA     A
        JZ      SINCE           ;(THE OTHER TWO ARE A LITTLE LATE)
        STA     CLK
        IN      FRAME           ;A NEW FRAME IN BETWEEN?
        CMP     C
        JNZ     SINCE
        IN      TIME0
        CMP     B
        JNZ     SINCE
        MOV     A, B
        ADD     A
        ADD     A
        ADD     B
        ADD     C
        MOV     B, M
        MOV     M, A
        SUB     B
        CPI     62
        RC
        SUI     62              ;TIME0 STARTED OVER, 450 FRAMES BACK
        CPI     62
        RC
        MVI     A, 4
        RET
;
