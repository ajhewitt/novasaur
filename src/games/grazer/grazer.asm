; TITLE: 'GRAZER'
;
; A maze chase for the Novasaur. Eat every seed, keep away from the four
; beetles. A pepper scares them for a while: then you can stomp on them.
;
; Mode 4: 320x240, 8 colors, square pixels, 75 Hz. One byte is two pixels:
; bits 4-6 left, bits 0-2 right (1 red, 2 green, 4 blue). Bits 3 and 7 must
; stay 0, they pick a dither pattern for the byte two columns on.
;
; The world moves every other frame, 2 pixels at a time. Sprites are code
; made by a small compiler (see the second half): each step writes only the
; bytes that differ. Text needs the glyph opcode at DD50 (ROMs since January
; 2024). Sound uses VOICE, NOTE and GATE at DD40. They work since ROM v2, with
; an older one the game is silent.
;
; Start with SPACE. Arrow keys or WASD move, P pauses, Ctrl-Alt-Del leaves.
;
        .PROJECT grazer.com
;
GLYPH   EQU     50DDH   ;A = ROW B OF CHARACTER C
MOVVB   EQU     70DDH   ;VIDEO [HL] = B
MOVVA   EQU     77DDH   ;VIDEO [HL] = A
RAND    EQU     1ADDH   ;BC = NEXT RANDOM NUMBER
VOICE0  EQU     40DDH   ;WAVE A, ATTACK B, DECAY C, SUSTAIN D, RELEASE E
VOICE1  EQU     41DDH
VOICE2  EQU     42DDH
OFF0    EQU     44DDH   ;GATE OFF: RELEASE
OFF1    EQU     45DDH
OFF2    EQU     46DDH
NOTE1   EQU     49DDH   ;MIDI NOTE A
NOTE2   EQU     4ADDH
ON0     EQU     4CDDH   ;GATE ON
ON1     EQU     4DDDH
ON2     EQU     4EDDH
;
KSCAN   EQU     0AH     ;IN: RAW SCAN CODE, 0 = NONE.  OUT: VOICES
VSTART  EQU     30H
FRAME   EQU     3BH             ;-5 TO -1, ONE UP EVERY FRAME
;
MCOL    EQU     30      ;MAZE ON SCREEN: FIRST COLUMN (BYTES), FIRST ROW
MROW    EQU     12
;
; WORK MEMORY ABOVE THE PROGRAM
;
MAP     EQU     0A000H  ;27 ROWS OF 32 BYTES: ITEMS LEFT
EP      EQU     0A4H    ;PAGE OF THE PLAYER, BEETLES IN THE NEXT FOUR
DIGS    EQU     0A900H  ;DIGITS AS PIXELS, 32 BYTES EACH
TCOPY   EQU     0AC00H  ;WALL TILES IN THIS LEVEL'S COLORS
VEC     EQU     0B000H  ;DIRECTION TABLES, SEE VECD
PAIR    EQU     0B100H  ;TEXT COLORS: 2 GLYPH BITS -> BYTE
;
; ONE MOVING THING, FIELDS IN ITS PAGE
;
FX      EQU     0       ;SCREEN COLUMN, ROW
FY      EQU     1
FDIR    EQU     2       ;0 RIGHT, 1 DOWN, 2 LEFT, 3 UP
FPH     EQU     3       ;STEP 0-3 BETWEEN TILES
FTX     EQU     4       ;TILE (THE LAST ONE REACHED)
FTY     EQU     5
FCOL    EQU     6       ;BODY COLOR: BOTH, RIGHT, LEFT PIXEL
FTAB    EQU     9       ;PAGE OF ITS SPRITE TABLE
FACC    EQU     10      ;SPEED: STEPS WHEN A SUM WITH FSPD OVERFLOWS
FSPD    EQU     11
FST     EQU     12      ;0 ROAMING, 1 IN THE NEST, 2 LEAVING IT
FTMR    EQU     13
FIDX    EQU     14      ;WHICH BEETLE, 0-3
FPTX    EQU     15      ;TILE BEFORE
FPTY    EQU     16
FSCR    EQU     17      ;SCARED
FREV    EQU     18      ;TURN BACK AT THE NEXT TILE
FNORM   EQU     19      ;USUAL COLOR
FWP     EQU     20      ;NEXT CORNER ON PATROL
FOFF    EQU     21      ;BEETLES: SHARE OF THE REST STEPS
;
        ORG     100H
        LXI     H, (LAST-1)&0FF00H|4;PAGES, VIDEO MODE 4
        CALL    3CH             ;MOVE TO THE KERNEL BANK, RUN AGAIN
        XRA     A
        OUT     KSCAN           ;SOUND OFF WHILE DRAWING
        DCR     A
        OUT     VSTART
        LXI     H, 0            ;CLEAR THE WHOLE LINE, BORDERS TOO
        LXI     B, 15
CLS1:   DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DCR     C
        JNZ     CLS1
        MVI     C, 15
        MOV     L, B
        INR     H
        MOV     A, H
        CPI     240
        JNZ     CLS1
;
        LXI     H, 0B200H       ;CLEAR VARIABLES
CLV:    MVI     M, 0
        INR     L
        JNZ     CLV
        MVI     A, HISS         ;ALL THREE QUIET, WHOEVER USED THEM BEFORE
        LXI     B, 0F00H
        LXI     D, 15
        DW      VOICE0
        DW      VOICE1
        DW      VOICE2
        LXI     D, VECD         ;TABLES THAT WANT A PAGE OF THEIR OWN
        LXI     H, VEC
        MVI     C, 59
        CALL    COPY
        LXI     D, EXITS
        LXI     H, VEC+128
        MVI     C, 81
        CALL    COPY
        LXI     H, 1234H
        SHLD    SEED
        CALL    MKDIGS
        CALL    PANELS
        CALL    INITEN
        MVI     A, 1
        STA     LEVEL
        CALL    SETSPD
        CALL    THEME
        CALL    WALLS
        CALL    FILLMZ
;
; ---------------------------------------------------------------------
; TITLE: THE BEETLES WANDER UNTIL SPACE IS PRESSED
; ---------------------------------------------------------------------
;
TITLE:  XRA     A
        OUT     KSCAN
        MVI     A, 1
        STA     DEMO
        STA     SCAT
        LXI     D, MSTART
        CALL    MSG
        CALL    PLACEB
        XRA     A
        STA     SPACE
TITL1:  CALL    TICK
        CALL    KEYS
        CALL    BEETLS
        LXI     H, SEED         ;STIR THE RANDOM NUMBERS
        INR     M
        LDA     SPACE
        ORA     A
        JZ      TITL1
;
; NEW GAME
;
        XRA     A
        STA     DEMO
        STA     SCORE
        STA     SCORE+1
        STA     SCORE+2
        STA     EXTRA
        MVI     A, 6
        STA     SDIRTY
        MVI     A, 3
        STA     LIVES
        LDA     LEVEL
        MOV     B, A
        MVI     A, 1
        STA     LEVEL
        CMP     B
        JZ      NEWLV           ;WALLS ALREADY IN THE RIGHT COLORS
        CALL    THEME
        CALL    WALLS
;
; NEW LEVEL
;
NEWLV:  CALL    HIDE
        CALL    FILLMZ
        CALL    SHOWLV
        CALL    SETSPD
;
; START, OR GO ON AFTER LOSING A LIFE
;
READY:  MVI     A, 3
        STA     FLAG            ;NO FOOTSTEPS YET
        CALL    SHOWLF
        CALL    PLACEP
        CALL    PLACEB
        LXI     D, MREADY
        CALL    MSG
        MVI     A, 2
        OUT     KSCAN
        LXI     H, TUNE
        CALL    PLAYFX
        MVI     B, 75
        CALL    WAIT
        LXI     D, MNONE
        CALL    MSG
        LXI     H, 190          ;SPREAD OUT FOR 5 SECONDS FIRST
        SHLD    MTIM
        MVI     A, 1
        STA     SCAT
        XRA     A
        STA     FLAG
        STA     FRIGHT
        STA     PAUSED
;
; ---------------------------------------------------------------------
; MAIN LOOP, 37 TIMES A SECOND
; ---------------------------------------------------------------------
;
PLAY:   CALL    TICK
        CALL    KEYS
        LDA     PAUSED
        ORA     A
        JNZ     PLAY
        CALL    PLAYER
        CALL    POLL
        CALL    BEETLS
        CALL    POLL
        CALL    TOUCH
        CALL    TIMERS
        CALL    DIGIT1
        LDA     FLAG
        ORA     A
        JZ      PLAY
        CPI     1
        JZ      DIED
;
; LEVEL CLEARED
;
        LXI     H, TUNEUP
        CALL    PLAYFX
        LXI     D, MCLEAR
        CALL    MSG
        MVI     B, 75
        CALL    WAIT
        CALL    HIDE
        LXI     H, LEVEL
        INR     M
        XRA     A
        OUT     KSCAN
        CALL    THEME
        CALL    WALLS
        JMP     NEWLV
;
; CAUGHT
;
DIED:   LXI     H, TUNEDN
        CALL    PLAYFX
        MVI     B, 8
        CALL    WAIT
        MVI     C, 5
DIED1:  PUSH    B
        MVI     H, EP
        CALL    ERASE
        MVI     B, 4
        CALL    WAIT
        MVI     H, EP
        CALL    WHOLE
        MVI     B, 4
        CALL    WAIT
        POP     B
        DCR     C
        JNZ     DIED1
        CALL    HIDE
        LXI     H, LIVES
        DCR     M
        JNZ     READY
;
        LXI     H, SCORE        ;GAME OVER: NEW HIGH SCORE?
        LXI     D, HISCO
        MVI     C, 3
HI1:    LDAX    D
        CMP     M
        JC      HI2
        JNZ     HI3
        INX     H
        INX     D
        DCR     C
        JNZ     HI1
        JMP     HI3
HI2:    LHLD    SCORE
        SHLD    HISCO
        LDA     SCORE+2
        STA     HISCO+2
        CALL    SHOWHI
HI3:    LXI     D, MOVER
        CALL    MSG
        CALL    SHOWLF
        MVI     B, 110
        CALL    WAIT
        CALL    FILLMZ
        JMP     TITLE
;
; WAIT B TICKS
;
WAIT:   PUSH    B
        CALL    TICK
        CALL    KEYS
        CALL    DIGIT1
        POP     B
        DCR     B
        JNZ     WAIT
        RET
;
; WAIT UNTIL TWO FRAMES HAVE PASSED SINCE THE LAST TICK. TIME LOST TO A
; LONG TICK IS CAUGHT UP. SPARE TIME REPAIRS SPRITES THAT CROSSED.
;
TICK:   MVI     A, 1
        STA     HEALOK
TICK1:  CALL    POLL
        JZ      TICK3
TICK2:  LDA     FCOUNT
        SUI     2
        JC      TICK1
        CPI     3
        JC      TICK4
        MVI     A, 2            ;TOO FAR BEHIND: FORGET IT
TICK4:  STA     FCOUNT
        RET
TICK3:  LDA     FCOUNT          ;TIME LEFT? REDRAW ONE SPRITE
        ORA     A
        JNZ     TICK2
        LXI     H, HEALOK
        ORA     M
        JZ      TICK1
        MVI     M, 0
        LXI     H, HEALN
        MOV     A, M
        INR     A
        CPI     5
        JC      HEAL1
        XRA     A
HEAL1:  MOV     M, A
        ADI     EP
        MOV     H, A
        MVI     L, FX
        MOV     A, M
        ORA     A
        JZ      TICK1           ;NOT ON SCREEN
        CALL    WHOLE
        JMP     TICK1
;
; COUNT THE FRAMES, Z = NO NEW ONE. EVERY FIVE THE SOUND GOES ON, JUST BEFORE
; THE ENVELOPE OF VOICE 1 DOES. THAT LEAVES ONE FRAME, SO CALL IT OFTEN.
;
POLL:   LXI     H, LASTF
        IN      FRAME
        ADI     3               ;0 = THE ENVELOPE OF VOICE 1 IS NEXT
        JC      POLL1
        ADI     5
POLL1:  MOV     B, A
        SUB     M
        RZ
        MOV     M, B
        INX     H               ;FCOUNT
        JNC     POLL2
        ADI     5               ;STARTED OVER
        ADD     M
        MOV     M, A
        CALL    SOUND
        ORI     1
        RET
POLL2:  ADD     M
        MOV     M, A
        RET
;
; ---------------------------------------------------------------------
; KEYBOARD: [E0] [F0] CODE, F0 = RELEASED
; ---------------------------------------------------------------------
;
KEYS:   IN      KSCAN
        ORA     A
        RZ
        CPI     0E0H
        JZ      KEYS
        LXI     H, KUP
        CPI     0F0H
        JZ      KEY2
        MOV     B, A
        MOV     A, M
        MVI     M, 0
        ORA     A
        JNZ     KEYS            ;ONLY PRESSES MATTER
        MOV     A, B
        LXI     H, KEYTAB
KEY1:   INR     M
        DCR     M
        JZ      KEYS            ;END OF TABLE
        CMP     M
        INX     H
        MOV     C, M
        INX     H
        JNZ     KEY1
        MOV     A, C
        CPI     4
        JNC     KEY3
        STA     WANT
        JMP     KEYS
KEY2:   MVI     M, 1
        JMP     KEYS
KEY3:   JNZ     KEY4
        STA     SPACE
        JMP     KEYS
KEY4:   LXI     H, PAUSED       ;P
        MOV     A, M
        XRI     1
        MOV     M, A
        JMP     KEYS
KEYTAB: DB      74H,0, 72H,1, 6BH,2, 75H,3      ;ARROWS
        DB      23H,0, 1BH,1, 1CH,2, 1DH,3      ;D S A W
        DB      29H,4, 4DH,5, 0                 ;SPACE, P
;
; ---------------------------------------------------------------------
; MOVING THINGS. H = PAGE OF THE THING, KEPT BY ALL OF THESE
; ---------------------------------------------------------------------
;
; RUN SPRITE ROUTINE E OF ITS TABLE
;
DRAW:   PUSH    H
        LXI     B, DRAWX
        PUSH    B
        MVI     L, FTAB
        MOV     D, M
        LDAX    D
        MOV     C, A
        INR     E
        LDAX    D
        MOV     B, A
        PUSH    B               ;'RETURN' TO THE ROUTINE, THEN TO DRAWX
        MVI     L, FCOL
        MOV     C, M
        INR     L
        MOV     D, M
        INR     L
        MOV     E, M
        MVI     L, FX
        MOV     A, M
        INR     L
        MOV     H, M
        MOV     L, A
        MVI     B, 0
        RET
DRAWX:  POP     H
        RET
;
; WHOLE SPRITE
;
WHOLE:  MVI     L, FDIR
        MOV     A, M
        ADD     A
        ADD     A
        INR     L
        ADD     M
        ADD     A
        ADI     96
        MOV     E, A
        JMP     DRAW
;
; ONE STEP. RETURNS A = NEW PHASE, Z WHEN A TILE IS REACHED
;
STEP:   MVI     L, FDIR
        MOV     A, M
        ADD     A
        ADD     A
        INR     L
        ADD     M
        ADD     A
        MOV     E, A
        CALL    DRAW
        MVI     L, FDIR
        MOV     E, M
        MVI     D, VEC>>8
        LDAX    D
        MVI     L, FX
        ADD     M
        MOV     M, A
        MOV     A, E
        ADI     4
        MOV     E, A
        LDAX    D
        INR     L
        ADD     M
        MOV     M, A
        MVI     L, FPH
        MOV     A, M
        INR     A
        ANI     3
        MOV     M, A
        RET
;
; NOW ON THE NEXT TILE
;
ARRIVE: MVI     L, FDIR
        MOV     A, M
        ADI     8
        MOV     E, A
        MVI     D, VEC>>8
        MVI     L, FTX
        MOV     B, M
        LDAX    D
        ADD     B
        MOV     M, A
        INR     L
        MOV     C, M
        MOV     A, E
        ADI     4
        MOV     E, A
        LDAX    D
        ADD     C
        MOV     M, A
        MVI     L, FPTX
        MOV     M, B
        INR     L
        MOV     M, C
        RET
;
; TURN TO DIRECTION A, ON A TILE
;
TURN:   MVI     L, FDIR
        MOV     B, A
        MOV     A, M
        CMP     B
        RZ
        MOV     M, B
        ADD     A
        ADD     A
        ADD     B
        ADD     A
        ADI     32
        MOV     E, A
        JMP     DRAW
;
; JUNCTION? CARRY SET IF NOT, ELSE A = EXITS, B,C = JUNCTION COL, ROW
;
NODE:   MVI     D, VEC>>8
        MVI     L, FTX
        MOV     A, M
        ADI     32
        MOV     E, A
        LDAX    D
        MOV     B, A
        ORA     A
        JM      NODE1
        INR     L
        MOV     A, M
        ADI     32
        MOV     E, A
        LDAX    D
        MOV     C, A
        ORA     A
        JM      NODE1
        ADD     A
        ADD     A
        ADD     A
        ADD     C
        ADD     B
        ADI     128
        MOV     E, A
        LDAX    D
        ORA     A
        RET
NODE1:  STC
        RET
;
; LEAVING THE MAZE THROUGH THE SIDE: COME IN ON THE OTHER
;
TUNNEL: MVI     L, FDIR
        MOV     A, M
        CPI     2
        JZ      TUN1
        ORA     A
        RNZ
        MVI     L, FTX
        MOV     A, M
        CPI     26
        RNZ
        MVI     B, 0
        JMP     TUN2
TUN1:   MVI     L, FTX
        MOV     A, M
        ORA     A
        RNZ
        MVI     B, 26
TUN2:   PUSH    B
        CALL    ERASE
        MVI     L, FTX
        CALL    SIDES
        POP     B
        MVI     L, FTX
        MOV     M, B
        MOV     A, B
        ADD     A
        ADD     A
        ADI     MCOL-2
        MVI     L, FX
        MOV     M, A
        JMP     WHOLE
;
; BLANK ITS 16X14 PIXELS
;
ERASE:  PUSH    H
        MVI     L, FX
        MOV     A, M
        ORA     A
        JZ      DRAWX
        INR     L
        MOV     H, M
        MOV     L, A
        LXI     B, 14
ERA1:   PUSH    H
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        INR     L
        DW      MOVVB
        POP     H
        INR     H
        DCR     C
        JNZ     ERA1
        POP     H
        RET
;
; TAKE OFF THE SCREEN AND PUT BACK WHAT WAS UNDER IT
;
REMOVE: MVI     L, FX
        MOV     A, M
        ORA     A
        RZ
        CALL    ERASE
        MVI     L, FPTX
        CALL    SIDES
        MVI     L, FTX
        CALL    SIDES
        CALL    ARRIVE          ;AND THE TILE AHEAD
        MVI     L, FTX
;
; REDRAW THE ITEMS ON TILE [HL] AND LEFT AND RIGHT OF IT
;
SIDES:  PUSH    H
        MOV     D, M
        INR     L
        MOV     E, M
        INR     D
        PUSH    D
        CALL    UNDER1
        POP     D
        DCR     D
        PUSH    D
        CALL    UNDER1
        POP     D
        DCR     D
        CALL    UNDER1
        POP     H
        RET
;
; ON THE NEXT TILE NOW, AND CLEAR OF WHAT LIES BEHIND THE OLD ONE. (AFTER
; TURNING BACK THAT IS NOT WHERE WE CAME FROM.) AT A JUNCTION OUR EDGES
; HAVE ALSO BRUSHED THE ITEMS TO THE LEFT AND RIGHT.
;
MOVED:  MVI     L, FDIR
        MOV     A, M
        XRI     2
        ADI     8
        MOV     C, A
        MVI     B, VEC>>8
        MVI     L, FTX
        LDAX    B
        ADD     M
        MOV     D, A
        MOV     A, C
        ADI     4
        MOV     C, A
        INR     L
        LDAX    B
        ADD     M
        MOV     E, A
        CALL    UNDER1
        CALL    NODE            ;ONLY JUNCTIONS HAVE ANYTHING BESIDE THEM
        JC      ARRIVE
        MVI     L, FPTX
        CALL    UNDER
        MVI     L, FTX
        MOV     D, M
        INR     L
        MOV     E, M
        MVI     L, FDIR
        MOV     A, M
        ORA     A
        JZ      MOVED1          ;NOT ON THE SIDE WE ARE GOING TO
        INR     D
        PUSH    D
        CALL    UNDER1
        POP     D
        DCR     D
        MVI     L, FDIR
        MOV     A, M
        CPI     2
        JZ      ARRIVE
MOVED1: DCR     D
        CALL    UNDER1
        JMP     ARRIVE
;
UNDER:  MOV     D, M
        INR     L
        MOV     E, M
UNDER1: MOV     A, D            ;NOTHING OUTSIDE
        CPI     27
        RNC
        PUSH    H
        CALL    ITEM
        MOV     A, M
        ORA     A
        CNZ     DRAWIT
        POP     H
        RET
;
; TAKE EVERYTHING OFF THE SCREEN
;
HIDE:   MVI     H, EP
HIDE1:  CALL    REMOVE
        MVI     L, FX
        MVI     M, 0
        INR     H
        MOV     A, H
        CPI     EP+5
        JNZ     HIDE1
        RET
;
; PUT ON TILE D,E FACING C, AND DRAW
;
PLACE:  MVI     L, FTX
        MOV     M, D
        INR     L
        MOV     M, E
        MVI     L, FPTX
        MOV     M, D
        INR     L
        MOV     M, E
        MVI     L, FDIR
        MOV     M, C
        INR     L
        MVI     M, 0
        MOV     A, D
        ADD     A
        ADD     A
        ADI     MCOL-2
        MVI     L, FX
        MOV     M, A
        MOV     A, E
        ADD     A
        ADD     A
        ADD     A
        ADI     MROW-3
        INR     L
        MOV     M, A
        JMP     WHOLE
;
; BODY COLOR A
;
COLOR: MVI     L, FCOL+1
        MOV     M, A
        RLC
        RLC
        RLC
        RLC
        INR     L
        MOV     M, A
        DCR     L
        ORA     M
        DCR     L
        MOV     M, A
        RET
;
; ---------------------------------------------------------------------
; THE PLAYER
; ---------------------------------------------------------------------
;
PLAYER: MVI     H, EP
        MVI     L, FACC         ;5 STEPS IN 6 TICKS
        MOV     A, M
        ADI     215
        MOV     M, A
        RNC
        MVI     L, FPH
        MOV     A, M
        ORA     A
        JZ      PL0
        CPI     2
        JNZ     PLGO
        MVI     L, FDIR         ;HALF WAY: MAY TURN BACK
        MOV     B, M
        LDA     WANT
        CMP     B
        JZ      PLGO
        XRA     B
        CPI     2
        JZ      PLHALF
        CALL    NODE            ;OR WAS THIS TURN MEANT FOR THE JUNCTION
        JC      PLGO            ;WE JUST LEFT? GO BACK AND TAKE IT
        MOV     C, A
        LDA     WANT
        ADI     16
        MOV     E, A
        LDAX    D
        ANA     C
        JZ      PLGO
PLHALF: CALL    ARRIVE          ;AS IF WE CAME FROM THE NEXT TILE
        MVI     L, FDIR
        MOV     A, M
        XRI     2
        MOV     C, A
        MVI     L, FDIR
        MOV     A, M
        MOV     M, C
        ADD     A
        ADI     64
        MOV     E, A
        CALL    DRAW
        JMP     PLGO
;
PL0:    CALL    NODE
        JC      PL2
        MOV     C, A
        LDA     WANT
        ADI     16
        MOV     E, A
        LDAX    D
        ANA     C
        LDA     WANT
        JNZ     PL3             ;WAY IS OPEN: TAKE IT
        MVI     L, FDIR
        MOV     A, M
        ADI     16
        MOV     E, A
        LDAX    D
        ANA     C
        RZ                      ;WALL AHEAD: STAND STILL
        JMP     PL4
PL2:    MVI     L, FDIR         ;BETWEEN JUNCTIONS: ON OR BACK
        MOV     A, M
        XRI     2
        MOV     B, A
        LDA     WANT
        CMP     B
        JNZ     PL4
PL3:    CALL    TURN
PL4:    CALL    TUNNEL
PLGO:   CALL    STEP
        RNZ
        CALL    MOVED
;
; EAT WHAT IS HERE
;
        MVI     L, FTX
        MOV     D, M
        INR     L
        MOV     E, M
        CALL    ITEM
        MOV     A, M
        ORA     A
        RZ
        MVI     M, 0
        CPI     2
        JC      SEEDE
        PUSH    PSW             ;BIGGER THAN OUR MIDDLE: WIPE IT
        XRA     A
        CALL    DRAWIT
        MVI     H, EP
        CALL    WHOLE
        POP     PSW
        JNZ     EGGE
        CALL    SCARE
        LXI     D, 0050H
        CALL    ADDSC
        LXI     H, SPEP
        CALL    PLAYFX
        JMP     COUNT
EGGE:   XRA     A
        STA     EGGT
        LXI     D, 0500H
        CALL    ADDSC
        LXI     H, SEGG
        JMP     PLAYFX
SEEDE:  LXI     D, 0010H
        CALL    ADDSC
        MVI     A, 2            ;KEEPS THE MUNCHING GOING FOR TWO STEPS
        STA     MUNCH
COUNT:  LHLD    LEFT
        DCX     H
        SHLD    LEFT
        MOV     A, H
        ORA     L
        JZ      CLEAR
        MOV     A, H            ;AN EGG AT 190 AND AT 90 LEFT
        ORA     A
        RNZ
        MOV     A, L
        CPI     190
        JZ      LAYEGG
        CPI     90
        RNZ
LAYEGG: MVI     A, 255
        STA     EGGT
        MVI     A, 3
        STA     MAP+16*32+13
        LXI     D, 13<<8|16
        JMP     DRAWIT
CLEAR:  MVI     A, 2
        STA     FLAG
        RET
;
; ---------------------------------------------------------------------
; THE BEETLES
; ---------------------------------------------------------------------
;
; A BEETLE RESTS WHEN ITS SUM DOES NOT OVERFLOW. THE SUMS ARE A QUARTER
; TURN APART, SO THE RESTS, AND THE WORK, SPREAD EVENLY OVER THE TICKS.
;
BEETLS: LXI     H, CLOCKN
        LDA     SPEED
        ADD     M
        MOV     M, A
        INX     H               ;CLOCKS, FOR SCARED ONES
        MVI     A, 115
        ADD     M
        MOV     M, A
        MVI     H, EP+1
        CALL    BEETLE
        CALL    POLL
        MVI     H, EP+2
        CALL    BEETLE
        CALL    POLL
        MVI     H, EP+3
        CALL    BEETLE
        CALL    POLL
        MVI     H, EP+4
;
BEETLE: MVI     L, FST
        MOV     A, M
        CPI     1
        JZ      BWAIT
        MVI     L, FSCR
        MOV     A, M
        ORA     A
        LDA     CLOCKN
        JZ      BEET1
        LDA     CLOCKS
BEET1:  MVI     L, FOFF
        ADD     M
        MVI     L, FSPD
        ADD     M
        RNC
        MVI     L, FPH
        MOV     A, M
        ORA     A
        CZ      CHOOSE
        CALL    STEP
        JZ      MOVED
        RET
;
BWAIT:  MVI     L, FTMR
        DCR     M
        RNZ
        DCR     L
        MVI     M, 2            ;TIME TO LEAVE
        RET
;
; WHERE NEXT?
;
CHOOSE: CALL    NODE
        JC      BACK
        STA     MASK
        MVI     L, FST
        MOV     A, M
        CPI     2
        JZ      LEAVE
CHOOS1: MVI     L, FREV
        MOV     A, M
        ORA     A
        JNZ     BACK1
        MVI     L, FDIR         ;NOT BACK THE WAY WE CAME
        MOV     A, M
        XRI     2
        ADI     16
        MOV     E, A
        MVI     D, VEC>>8
        LDAX    D
        CMA
        MOV     B, A
        LDA     MASK
        ANA     B
        STA     MASK
        MVI     L, FSCR
        MOV     A, M
        ORA     A
        JNZ     STRAY
        CALL    TARGET
;
; TAKE THE EXIT THAT GETS CLOSEST TO B,C. FOR THE SQUARED DISTANCE ONLY
; THE SIGNED DIFFERENCE ALONG EACH EXIT COUNTS, SO NO MULTIPLYING.
;
        MVI     L, FTX
        MOV     A, M
        SUB     B
        ADI     128
        MOV     D, A            ;D: COST OF RIGHT, -D: LEFT
        INR     L
        MOV     A, M
        SUB     C
        ADI     128
        MOV     E, A            ;E: COST OF DOWN, -E: UP
        PUSH    H
        LDA     MASK
        MOV     H, A
        LXI     B, 0FF00H       ;B = BEST SO FAR, C = ITS DIRECTION
        ANI     8
        JZ      CH1
        MOV     A, E
        CMA
        INR     A
        CMP     B
        JNC     CH1
        MOV     B, A
        MVI     C, 3
CH1:    MOV     A, H
        ANI     4
        JZ      CH2
        MOV     A, D
        CMA
        INR     A
        CMP     B
        JNC     CH2
        MOV     B, A
        MVI     C, 2
CH2:    MOV     A, H
        ANI     2
        JZ      CH3
        MOV     A, E
        CMP     B
        JNC     CH3
        MOV     B, A
        MVI     C, 1
CH3:    MOV     A, H
        ANI     1
        JZ      CH4
        MOV     A, D
        CMP     B
        JNC     CH4
        MVI     C, 0
CH4:    POP     H
        MOV     A, C
        JMP     TURN
;
; SCARED: ANY WAY WILL DO
;
STRAY:  PUSH    H
        CALL    RND
        POP     H
        ANI     3
        MOV     C, A
STRAY1: MOV     A, C
        ADI     16
        MOV     E, A
        MVI     D, VEC>>8
        LDAX    D
        MOV     B, A
        LDA     MASK
        ANA     B
        MOV     A, C
        JNZ     TURN
        INR     A
        ANI     3
        MOV     C, A
        JMP     STRAY1
;
; BETWEEN JUNCTIONS THERE IS ONLY ON, OR BACK WHEN TOLD TO
;
BACK:   CALL    TUNNEL
        MVI     L, FREV
        MOV     A, M
        ORA     A
        RZ
        MVI     L, FTX          ;NOT IN THE DOORWAYS
        MOV     A, M
        CPI     2
        RC
        CPI     25
        RNC
        MVI     L, FST
        MOV     A, M
        ORA     A
        RNZ
BACK1:  MVI     L, FREV
        MVI     M, 0
        MVI     L, FDIR
        MOV     A, M
        XRI     2
        JMP     TURN
;
; OUT OF THE NEST: TO THE MIDDLE, THEN UP
;
LEAVE:  MOV     A, C
        CPI     3
        JZ      LEAVE1
        MOV     A, B
        CPI     4
        MVI     A, 0
        JC      TURN
        MVI     A, 3
        JZ      TURN
        DCR     A
        JMP     TURN
LEAVE1: MVI     L, FST
        MVI     M, 0
        MVI     L, FREV
        MVI     M, 0
        JMP     CHOOS1
;
; EACH HAS ITS OWN IDEA. RETURNS THE TILE TO AIM FOR IN B,C
;
TARGET: MVI     L, FIDX
        MOV     A, M
        MOV     E, A
        LDA     SCAT
        ORA     A
        MOV     A, E
        JNZ     CORNER          ;SPREADING OUT: EACH TO ITS CORNER
        CPI     1
        JC      TPLAYR          ;HUNTER: STRAIGHT AT THE PLAYER
        JZ      TAHEAD          ;SNEAK: WHERE THE PLAYER IS GOING
        CPI     3
        JZ      TDRIFT
;                               PATROL: ROUND THE CORNERS, CHASE IF NEAR
        MVI     L, FTX
        LDA     EP<<8|FTX
        SUB     M
        ADI     6
        CPI     13
        JNC     TPAT1
        INR     L
        LDA     EP<<8|FTY
        SUB     M
        ADI     6
        CPI     13
        JC      TPLAYR
TPAT1:  MVI     L, FWP
        MOV     A, M
        CALL    CORNER
        MVI     L, FTX
        MOV     A, M
        SUB     B
        ADI     3
        CPI     7
        RNC
        INR     L
        MOV     A, M
        SUB     C
        ADI     3
        CPI     7
        RNC
        MVI     L, FWP
        MOV     A, M
        INR     A
        ANI     3
        MOV     M, A
;
CORNER: ADD     A
        MOV     E, A
        MVI     D, 0
        PUSH    H
        LXI     H, CORN
        DAD     D
        MOV     B, M
        INX     H
        MOV     C, M
        POP     H
        RET
CORN:   DB      25,1, 1,1, 25,25, 1,25
;
TDRIFT: PUSH    H               ;ROVER: ONE TIME IN FOUR NO IDEA AT ALL
        CALL    RND
        POP     H
        MOV     C, A
        ANI     3
        JNZ     TPLAYR
        MOV     A, C
        RRC
        RRC
        ANI     3
        JMP     CORNER
;
TAHEAD: LDA     EP<<8|FDIR      ;FOUR TILES AHEAD
        ADI     8
        MOV     E, A
        MVI     D, VEC>>8
        LDAX    D
        ADD     A
        ADD     A
        MOV     B, A
        LDA     EP<<8|FTX
        ADD     B
        MOV     B, A
        MOV     A, E
        ADI     4
        MOV     E, A
        LDAX    D
        ADD     A
        ADD     A
        MOV     C, A
        LDA     EP<<8|FTY
        ADD     C
        MOV     C, A
        RET
TPLAYR: PUSH    H
        LHLD    EP<<8|FTX
        MOV     B, L
        MOV     C, H
        POP     H
        RET
;
RND:    LHLD    SEED
        MOV     B, H
        MOV     C, L
        DW      RAND
        MOV     H, B
        MOV     L, C
        SHLD    SEED
        MOV     A, B
        XRA     C
        RET
;
; PEPPER: SCARE ALL BEETLES THAT ARE OUT
;
SCARE:  LDA     SCTIME
        STA     FRIGHT
        XRA     A
        STA     CHAIN
        MVI     H, EP+1
SCARE1: MVI     L, FST
        MOV     A, M
        CPI     1
        JZ      SCARE2
        MVI     L, FSCR
        MVI     M, 1
        INR     L
        MVI     M, 1            ;TURN BACK
        MVI     L, FSPD
        MVI     M, 115
        MVI     A, 7
        CALL    COLOR
SCARE2: INR     H
        MOV     A, H
        CPI     EP+5
        JNZ     SCARE1
        RET
;
CALM:   MVI     L, FSCR         ;BACK TO NORMAL
        MVI     M, 0
        LDA     SPEED
        MVI     L, FSPD
        MOV     M, A
        MVI     L, FNORM
        MOV     A, M
        JMP     COLOR
;
; DOES A BEETLE TOUCH THE PLAYER?
;
TOUCH:  LHLD    EP<<8|FX
        XCHG                    ;E,D = COLUMN, ROW
        MVI     H, EP+1
TOU1:   MVI     L, FX
        MOV     A, M
        SUB     E
        ADI     4
        CPI     9
        JNC     TOU2
        INR     L
        MOV     A, M
        SUB     D
        ADI     8
        CPI     17
        JNC     TOU2
        MVI     L, FST
        MOV     A, M
        CPI     1
        JNZ     TOU3
TOU2:   INR     H
        MOV     A, H
        CPI     EP+5
        JNZ     TOU1
        RET
TOU3:   MVI     L, FSCR
        MOV     A, M
        ORA     A
        JNZ     STOMP
        LDA     FLAG            ;THE LAST SEED COUNTS FIRST
        ORA     A
        RNZ
CAUGHT: MVI     A, 1
        STA     FLAG
        RET
;
; STOMPED: 200, 400, 800, 1600, AND HOME TO THE NEST
;
STOMP:  CALL    REMOVE
        CALL    CALM
        MVI     L, FST
        MVI     M, 1
        INR     L
        MVI     M, 150          ;STAYS THERE 4 SECONDS
        MVI     L, FREV
        MVI     M, 0
        LXI     D, 13<<8|13
        MVI     C, 3
        CALL    PLACE
        MVI     H, EP
        CALL    WHOLE
        LXI     H, CHAIN
        MOV     A, M
        INR     M
        ANI     3
        ADD     A
        MOV     E, A
        MVI     D, 0
        LXI     H, BONUS
        DAD     D
        MOV     E, M
        INX     H
        MOV     D, M
        CALL    ADDSC
        LXI     H, SSTOMP
        JMP     PLAYFX
BONUS:  DW      0200H, 0400H, 0800H, 1600H
;
; ---------------------------------------------------------------------
; CLOCKS
; ---------------------------------------------------------------------
;
TIMERS: LXI     H, FRIGHT
        MOV     A, M
        ORA     A
        JZ      TIM3
        DCR     M
        JZ      TIM1
        CPI     60              ;NEARLY OVER: BLINK
        JNC     TIM4
        ANI     7
        JNZ     TIM4
        MOV     A, M
        ANI     8
        MVI     A, 7
        JZ      TIM0
        MVI     A, 2
TIM0:   MOV     B, A
        MVI     H, EP+1
TIM0A:  MVI     L, FSCR
        MOV     A, M
        ORA     A
        MOV     A, B
        CNZ     COLOR
        INR     H
        MOV     A, H
        CPI     EP+5
        JNZ     TIM0A
        JMP     TIM4
TIM1:   MVI     H, EP+1
TIM2:   MVI     L, FSCR
        MOV     A, M
        ORA     A
        CNZ     CALM
        INR     H
        MOV     A, H
        CPI     EP+5
        JNZ     TIM2
        JMP     TIM4
;
TIM3:   LHLD    MTIM            ;SPREAD OUT 5 S, CHASE 20 S
        DCX     H
        SHLD    MTIM
        MOV     A, H
        ORA     L
        JNZ     TIM4
        LXI     H, SCAT
        MOV     A, M
        XRI     1
        MOV     M, A
        LXI     H, 750
        JZ      TIM3A
        LXI     H, 190
TIM3A:  SHLD    MTIM
        MVI     H, EP+1
TIM3B:  MVI     L, FREV
        MVI     M, 1
        INR     H
        MOV     A, H
        CPI     EP+5
        JNZ     TIM3B
;
TIM4:   LXI     H, EGGT
        MOV     A, M
        ORA     A
        RZ
        DCR     M
        RNZ
        XRA     A               ;EGG GOES
        STA     MAP+16*32+13
        LXI     D, 13<<8|16
        JMP     DRAWIT
;
; ---------------------------------------------------------------------
; SOUND. ENVELOPES MOVE 15 TIMES A SECOND, AND THE NOTES GO WITH THEM. WHAT
; PLAYS IS RELEASED IN EVERY STEP, THEN NEW NOTES START. A GATE THAT OPENS
; DURING THE RELEASE LEADS STRAIGHT TO THE SUSTAIN LEVEL, WITHOUT THE ATTACK.
;
; AN EFFECT: WAVE, LEVEL, RELEASE, RELEASE OF THE NOISE
;            NOTE, STEPS (+HIT: WITH NOISE ON VOICE 0) ... 0
; ---------------------------------------------------------------------
;
SAW     EQU     1
SQUARE  EQU     2
HISS    EQU     14              ;NOISE. THE MACHINE TAKES 14 AND 15 IN TURN
HIT     EQU     80H
;
PLAYFX: MVI     A, 0FFH         ;FROM THE START WITH THE NEXT STEP
        STA     STIME
        SHLD    SPTR
        RET
;
SOUND:  DW      OFF0
        DW      OFF1
        DW      OFF2
        LXI     H, STIME
        MOV     A, M
        ORA     A
        JZ      SND1            ;NOTHING TO PLAY
        INR     A
        JZ      SND2            ;A NEW EFFECT
        DCR     M
        JNZ     SND4            ;THE NOTE GOES ON
        LHLD    SPTR
        MOV     A, M
        ORA     A
        JNZ     SND3
SND1:   LDA     MUNCH           ;EATING: TWO NOTES IN TURN
        ORA     A
        JZ      SND4
        LXI     H, MUNCHN
        MOV     A, M
        XRI     1
        MOV     M, A
        LXI     H, SMUN1
        JZ      SND5
        LXI     H, SMUN2
SND5:   SHLD    SPTR
SND2:   LHLD    SPTR
        LXI     B, 0F00H
        MOV     A, M
        INX     H
        MOV     D, M
        INX     H
        MOV     E, M
        INX     H
        DW      VOICE1
        MOV     A, M
        STA     SHISS
        INX     H
        MOV     A, M
SND3:   DW      NOTE1
        DW      ON1
        INX     H
        MOV     A, M
        INX     H
        SHLD    SPTR
        MOV     B, A
        ANI     7FH
        STA     STIME
        XRA     B
        JZ      SND4
        LXI     H, SHISS
        MOV     E, M
        LXI     B, 0F00H
        MVI     D, 15
        MVI     A, HISS
        DW      VOICE0
        DW      ON0
;
SND4:   LXI     H, MUNCH
        MOV     A, M
        ORA     A
        JZ      SND6
        DCR     M
SND6:   LXI     H, FLAG         ;FOOTSTEPS, FASTER AS SEEDS RUN OUT
        LDA     PAUSED
        ORA     M
        RNZ
        LXI     H, BEAT
        DCR     M
        RP
        LDA     FRIGHT
        ORA     A
        MVI     A, 1
        JNZ     SND7
        LHLD    LEFT
        MOV     D, H
        MOV     E, L
        DAD     H
        DAD     D
        DAD     H
        MOV     A, H
        ADI     2
SND7:   LXI     H, BEAT
        MOV     M, A
        INX     H               ;BEATN
        INR     M
        MVI     A, SQUARE
        LXI     B, 0F00H
        LXI     D, 10<<8|5
        DW      VOICE2
        LDA     FRIGHT
        ORA     A
        MOV     A, M            ;TWO NOTES IN TURN
        LXI     B, NA2<<8|NE2
        JZ      SND8
        LXI     B, NE4<<8|ND4   ;HIGHER WHILE THE BEETLES ARE SCARED
SND8:   RAR
        MOV     A, B
        JC      SND9
        MOV     A, C
SND9:   DW      NOTE2
        DW      ON2
        RET
;
SMUN1:  DB      SQUARE, 12, 6, 0
        DB      NE5, 2
        DB      0
SMUN2:  DB      SQUARE, 12, 6, 0
        DB      NA5, 2
        DB      0
SPEP:   DB      SAW, 15, 3, 0
        DB      NC4, 1
        DB      NE4, 1
        DB      NG4, 1
        DB      NC5, 1
        DB      NE5, 1
        DB      NG5, 3
        DB      0
SEGG:   DB      SQUARE, 15, 3, 0
        DB      NC5, 1
        DB      NF5, 1
        DB      NA5, 1
        DB      NC6, 4
        DB      0
SSTOMP: DB      SAW, 15, 3, 3
        DB      NC6, 1+HIT
        DB      NG5, 1
        DB      NC5, 1
        DB      NG4, 1
        DB      NC4, 1
        DB      NG3, 3
        DB      0
TUNE:   DB      SQUARE, 15, 2, 0        ;A LITTLE MARCH
        DB      ND4, 2
        DB      NA4, 1
        DB      NA4, 1
        DB      NB4, 2
        DB      NFS4, 2
        DB      NG4, 1
        DB      NE4, 1
        DB      NCS4, 2
        DB      ND4, 4
        DB      0
TUNEUP: DB      SQUARE, 15, 2, 0
        DB      ND4, 2
        DB      NFS4, 2
        DB      NA4, 2
        DB      ND5, 4
        DB      NB4, 2
        DB      ND5, 8
        DB      0
TUNEDN: DB      SAW, 15, 2, 2
        DB      NB4, 2
        DB      NAS4, 2
        DB      NA4, 2
        DB      NGS4, 2
        DB      NF4, 2
        DB      NCS4, 2
        DB      NG3, 6+HIT
        DB      0
;
; ---------------------------------------------------------------------
; THE MAZE
; ---------------------------------------------------------------------
;
; HL = MAP ENTRY OF TILE D,E
;
ITEM:   MOV     A, E
        RRC
        RRC
        RRC
        MOV     L, A
        ANI     1FH
        ADI     MAP>>8
        MOV     H, A
        MOV     A, L
        ANI     0E0H
        ORA     D
        MOV     L, A
        RET
;
; HL = SCREEN ADDRESS OF TILE D,E
;
TILEAD: MOV     L, A
        MOV     A, E
        ADD     A
        ADD     A
        ADD     A
        ADI     MROW
        MOV     H, A
        MOV     A, D
        ADD     A
        ADD     A
        ADI     MCOL
        MOV     D, L            ;KEEP A
        MOV     L, A
        MOV     A, D
        RET
;
; DRAW ITEM A (0 NONE, 1 SEED, 2 PEPPER, 3 EGG) ON TILE D,E
;
DRAWIT: CALL    TILEAD
        LXI     D, PEGG
        CPI     3
        JZ      BLIT
        LXI     D, PPEP
        CPI     2
        JZ      BLIT
        LXI     D, TILES        ;THE FIRST TILE IS EMPTY
        ORA     A
        JZ      BLIT
        INR     L
        INR     H
        INR     H
        INR     H
        MVI     A, 3
        DW      MOVVA
        INR     H
        DW      MOVVA
        INR     L
        MVI     A, 30H
        DW      MOVVA
        DCR     H
        DW      MOVVA
        RET
;
; 4 BYTES X 8 ROWS FROM DE
;
BLIT:   MVI     C, 8
BLIT1:  LDAX    D
        DW      MOVVA
        INX     D
        INR     L
        LDAX    D
        DW      MOVVA
        INX     D
        INR     L
        LDAX    D
        DW      MOVVA
        INX     D
        INR     L
        LDAX    D
        DW      MOVVA
        INX     D
        INR     H
        DCR     L
        DCR     L
        DCR     L
        DCR     C
        JNZ     BLIT1
        RET
;
; WALL TILES IN THE COLORS OF THIS LEVEL
;
THEME:  LDA     LEVEL
        DCR     A
        ANI     3
        ADD     A
        MOV     E, A
        MVI     D, 0
        LXI     H, THEMES
        DAD     D
        MOV     D, M            ;INSTEAD OF RED
        INX     H
        MOV     E, M            ;INSTEAD OF YELLOW
        XCHG
        SHLD    TCOL            ;L = YELLOW, H = RED
        LXI     D, TILES
        LXI     H, TCOPY
THM1:   LDAX    D
        RRC
        RRC
        RRC
        RRC
        CALL    THM3
        RLC
        RLC
        RLC
        RLC
        MOV     B, A
        LDAX    D
        CALL    THM3
        ORA     B
        MOV     M, A
        INX     D
        INX     H
        MOV     A, H
        CPI     (TCOPY>>8)+4
        JNZ     THM1
        RET
THM3:   ANI     7
        CPI     1
        JZ      THM4
        CPI     3
        RNZ
        LDA     TCOL
        RET
THM4:   LDA     TCOL+1
        RET
THEMES: DB      1,3, 5,7, 4,6, 2,3
;
; DRAW ALL WALLS, TOP TO BOTTOM
;
WALLS:  LXI     H, TMAP
        LXI     D, 0            ;TILE D,E
WAL1:   MOV     A, M
        ORA     A
        JZ      WAL2
        PUSH    H
        PUSH    D
        PUSH    PSW
        CALL    TILEAD
        POP     PSW
        RRC
        RRC
        RRC
        MOV     C, A
        ANI     1FH
        ADI     TCOPY>>8
        MOV     D, A
        MOV     A, C
        ANI     0E0H
        MOV     E, A
        CALL    BLIT
        POP     D
        POP     H
WAL2:   INX     H
        INR     D
        MOV     A, D
        CPI     27
        JNZ     WAL1
        MVI     D, 0
        INR     E
        MOV     A, E
        CPI     27
        JNZ     WAL1
        RET
;
; ALL SEEDS AND PEPPERS BACK
;
FILLMZ: LXI     H, ITEMS
        LXI     D, 0
        LXI     B, 0
        PUSH    B               ;COUNT ON THE STACK
FIL1:   PUSH    H
        MOV     C, M
        PUSH    D
        CALL    ITEM
        MOV     M, C
        POP     D
        MOV     A, C
        ORA     A
        JZ      FIL2
        PUSH    D
        CALL    DRAWIT
        POP     D
        POP     H
        XTHL
        INX     H
        XTHL
        PUSH    H
FIL2:   POP     H
        INX     H
        INR     D
        MOV     A, D
        CPI     27
        JNZ     FIL1
        MVI     D, 0
        INR     E
        MOV     A, E
        CPI     27
        JNZ     FIL1
        POP     H
        SHLD    LEFT
        XRA     A
        STA     EGGT
        STA     MAP+16*32+13
        LXI     D, 13<<8|16     ;KEEP THE NEST'S LOWER DOORSTEP FREE
        CALL    DRAWIT
        LHLD    LEFT
        DCX     H
        SHLD    LEFT
        RET
;
; ---------------------------------------------------------------------
; SETTING UP
; ---------------------------------------------------------------------
;
INITEN: MVI     H, EP
        XRA     A
INI1:   MOV     L, A
INI2:   MVI     M, 0
        INR     L
        MOV     A, L
        CPI     32
        JNZ     INI2
        XRA     A
        INR     H
        MOV     A, H
        CPI     EP+5
        MVI     A, 0
        JNZ     INI1
        MVI     H, EP
        MVI     L, FTAB
        MVI     M, TABP>>8
        MVI     A, 2
        CALL    COLOR
        LXI     D, BCOL
        MVI     B, 0
        INR     H
INI3:   MVI     L, FTAB
        MVI     M, TABB>>8
        MVI     L, FIDX
        MOV     M, B
        MOV     A, B
        RRC
        RRC
        MVI     L, FOFF
        MOV     M, A
        LDAX    D
        MVI     L, FNORM
        MOV     M, A
        PUSH    B
        CALL    COLOR
        POP     B
        INX     D
        INR     H
        INR     B
        MOV     A, B
        CPI     4
        JNZ     INI3
        RET
BCOL:   DB      1, 5, 3, 4      ;RED, MAGENTA, YELLOW, BLUE
;
PLACEP: MVI     H, EP
        LXI     D, 13<<8|22
        MVI     C, 0
        XRA     A
        STA     WANT
        JMP     PLACE
;
; FIRST BEETLE OUTSIDE, THREE IN THE NEST
;
PLACEB: MVI     H, EP+1
        LXI     B, STARTS
PLB1:   LDAX    B
        MOV     D, A
        INX     B
        LDAX    B
        MOV     E, A
        INX     B
        LDAX    B
        MVI     L, FST
        MOV     M, A
        INX     B
        LDAX    B
        INR     L
        MOV     M, A
        INX     B
        PUSH    B
        PUSH    D
        MVI     L, FREV
        MVI     M, 0
        CALL    CALM
        POP     D
        MVI     C, 3
        CALL    PLACE
        POP     B
        INR     H
        MOV     A, H
        CPI     EP+5
        JNZ     PLB1
        RET
STARTS: DB      13,10,0,0, 13,13,1,38, 10,13,1,140, 16,13,1,250
;
; BEETLES GET FASTER, PEPPERS WEAKER
;
SETSPD: LDA     LEVEL
        DCR     A
        CPI     6
        JC      SSP1
        MVI     A, 6
SSP1:   MOV     B, A
        ADD     A
        ADD     A
        ADD     A
        MOV     C, A            ;8 PER LEVEL
        ADI     190
        STA     SPEED
        MOV     A, C
        ADD     C
        ADD     B
        ADD     B
        ADD     B
        ADD     B
        MOV     C, A            ;20 PER LEVEL
        MVI     A, 225
        SUB     C
        STA     SCTIME
        RET
;
; COPY C BYTES FROM DE TO HL
;
COPY:   LDAX    D
        MOV     M, A
        INX     D
        INX     H
        DCR     C
        JNZ     COPY
        RET
;
; DX, DY (SCREEN), DX, DY (TILES), EXIT BIT. +32: TILE -> JUNCTION
;
VECD:   DB      1,0,0FFH,0, 0,2,0,0FEH, 1,0,0FFH,0, 0,1,0,0FFH, 1,2,4,8
        DB      0,0,0,0,0,0,0,0,0,0,0,0
        DB      255,0,255,255,1,255,255,2,255,255,3,255,255,4
        DB      255,255,5,255,255,6,255,255,7,255,255,8,255
;
; ---------------------------------------------------------------------
; TEXT AND SCORE
; ---------------------------------------------------------------------
;
; ADD BCD DE
;
ADDSC:  LXI     H, SCORE+2
        MOV     A, M
        ADD     E
        DAA
        MOV     M, A
        DCX     H
        MOV     A, M
        ADC     D
        DAA
        MOV     M, A
        DCX     H
        MOV     A, M
        ACI     0
        DAA
        MOV     M, A
        MVI     A, 6
        STA     SDIRTY
        LDA     EXTRA           ;ONE MORE LIFE AT 10000
        ORA     A
        RNZ
        MOV     A, M
        ORA     A
        RZ
        STA     EXTRA
        LXI     H, LIVES
        INR     M
        JMP     SHOWLF
;
; REDRAW ONE SCORE DIGIT PER TICK, IF IT CHANGED
;
DIGIT1: LXI     H, SDIRTY
        MOV     A, M
        ORA     A
        RZ
        DCR     M
        DCR     A
        MOV     C, A            ;0 = LEFTMOST
        RAR
        ANI     7
        MOV     E, A
        MVI     D, 0
        LXI     H, SCORE
        DAD     D
        MOV     A, C
        RAR
        MOV     A, M
        JC      DIG1
        RRC
        RRC
        RRC
        RRC
DIG1:   ANI     0FH
        MOV     B, A
        MOV     E, C
        LXI     H, SHOWN
        DAD     D
        CMP     M
        RZ
        MOV     M, A
        MOV     A, C
        ADD     A
        ADD     A
        ADI     5
        MOV     L, A
        MVI     H, 70
        MOV     A, B
;
; DIGIT A AT HL
;
DIGIT:  RRC
        RRC
        RRC
        MOV     C, A
        ANI     1FH
        ADI     DIGS>>8
        MOV     D, A
        MOV     A, C
        ANI     0E0H
        MOV     E, A
        PUSH    H
        CALL    BLIT
        POP     H
        MOV     A, L
        ADI     4
        MOV     L, A
        RET
;
; TWO DIGITS OF A AT HL
;
DIGIT2: PUSH    PSW
        RRC
        RRC
        RRC
        RRC
        ANI     0FH
        CALL    DIGIT
        POP     PSW
        ANI     0FH
        JMP     DIGIT
;
SHOWHI: LXI     H, 98<<8|5
        LDA     HISCO
        CALL    DIGIT2
        LDA     HISCO+1
        CALL    DIGIT2
        LDA     HISCO+2
        JMP     DIGIT2
;
SHOWLV: LDA     LEVEL
        DW      10EDH           ;C = BCD OF A
        MOV     A, C
        LXI     H, 126<<8|5
        JMP     DIGIT2
;
; LIVES AS SMALL DINOSAURS (UP TO 4)
;
SHOWLF: LXI     B, 32
        LXI     H, 156<<8|5
SLF1:   PUSH    H               ;CLEAR
        MVI     A, 24
SLF2:   DW      MOVVB
        INR     L
        DCR     A
        JNZ     SLF2
        POP     H
        INR     H
        DCR     C
        JNZ     SLF1
        LDA     LIVES
        CPI     5
        JC      SLF3
        MVI     A, 4
SLF3:   ORA     A
        RZ
        LXI     H, SLFPOS
SLF4:   PUSH    PSW
        MOV     E, M
        INX     H
        MOV     D, M
        INX     H
        PUSH    H
        PUSH    D
        LXI     D, TABP+96
        LDAX    D
        MOV     C, A
        INX     D
        LDAX    D
        MOV     B, A
        POP     H
        LXI     D, SLF5
        PUSH    D
        PUSH    B
        LXI     B, 0022H
        LXI     D, 0220H
        RET                     ;TO THE SPRITE ROUTINE
SLF5:   POP     H
        POP     PSW
        DCR     A
        JNZ     SLF4
        RET
SLFPOS: DW      156<<8|6, 156<<8|18, 174<<8|6, 174<<8|18
;
; TEXT COLOR A
;
INK:    LXI     H, PAIR+1
        MOV     M, A
        MOV     B, A
        RLC
        RLC
        RLC
        RLC
        INR     L
        MOV     M, A
        INR     L
        ORA     B
        MOV     M, A
        LXI     H, PAIR
        MVI     M, 0
        RET
;
; ONE CHARACTER C AT HL
;
CHAR:   MVI     B, 0
CHA1:   DW      GLYPH
        PUSH    B
        MVI     D, PAIR>>8
        MVI     C, 4
CHA2:   RLC
        RLC
        MOV     B, A
        ANI     3
        MOV     E, A
        LDAX    D
        DW      MOVVA
        INR     L
        MOV     A, B
        DCR     C
        JNZ     CHA2
        POP     B
        DCR     L
        DCR     L
        DCR     L
        DCR     L
        INR     H
        INR     B
        MOV     A, B
        CPI     8
        JNZ     CHA1
        MOV     A, H
        SUI     8
        MOV     H, A
        MOV     A, L
        ADI     4
        MOV     L, A
        RET
;
; TEXT AT DE: COLOR, ROW, COLUMN, CHARACTERS, 0
;
TEXT:   LDAX    D
        INX     D
        CALL    INK
        LDAX    D
        MOV     H, A
        INX     D
        LDAX    D
        MOV     L, A
        INX     D
TEXT1:  LDAX    D
        INX     D
        ORA     A
        RZ
        PUSH    D
        MOV     C, A
        CALL    CHAR
        POP     D
        JMP     TEXT1
;
; MESSAGE: TWO TEXTS
;
MSG:    CALL    TEXT
        JMP     TEXT
;
; DOUBLE-SIZE LETTER C AT HL, FOR THE NAME
;
BIG:    MVI     B, 0
BIG1:   DW      GLYPH
        PUSH    B
        MOV     C, A
        MOV     A, B            ;YELLOW ON TOP, THEN GREEN
        CPI     3
        MVI     B, 33H
        JC      BIG2
        MVI     B, 22H
BIG2:   MVI     D, 8
BIG3:   MOV     A, C
        RLC
        MOV     C, A
        MVI     A, 0
        JNC     BIG4
        MOV     A, B
BIG4:   DW      MOVVA
        INR     H
        DW      MOVVA
        DCR     H
        INR     L
        DCR     D
        JNZ     BIG3
        MOV     A, L
        SUI     8
        MOV     L, A
        INR     H
        INR     H
        POP     B
        INR     B
        MOV     A, B
        CPI     8
        JNZ     BIG1
        MOV     A, H
        SUI     16
        MOV     H, A
        MOV     A, L
        ADI     8
        MOV     L, A
        RET
;
; DIGITS AS PIXELS IN MEMORY, FOR SPEED
;
MKDIGS: MVI     A, 7
        CALL    INK
        LXI     H, DIGS
        MVI     C, '0'
MKD1:   MVI     B, 0
MKD2:   DW      GLYPH
        PUSH    B
        MVI     D, PAIR>>8
        MVI     C, 4
MKD3:   RLC
        RLC
        MOV     B, A
        ANI     3
        MOV     E, A
        LDAX    D
        MOV     M, A
        INX     H
        MOV     A, B
        DCR     C
        JNZ     MKD3
        POP     B
        INR     B
        MOV     A, B
        CPI     8
        JNZ     MKD2
        INR     C
        MOV     A, C
        CPI     '9'+1
        JNZ     MKD1
        LXI     H, SHOWN        ;NOTHING SHOWN YET
        MVI     C, 6
MKD4:   MVI     M, 0FFH
        INX     H
        DCR     C
        JNZ     MKD4
        MVI     A, 6
        STA     SDIRTY
        RET
;
; EVERYTHING BESIDE THE MAZE
;
PANELS: LXI     H, 12<<8|5
        LXI     D, NAME
PAN1:   LDAX    D
        ORA     A
        JZ      PAN2
        PUSH    D
        MOV     C, A
        CALL    BIG
        POP     D
        INX     D
        MOV     A, L            ;THREE LETTERS TO A LINE
        CPI     29
        JNZ     PAN1
        MVI     L, 5
        MVI     H, 30
        JMP     PAN1
PAN2:   LXI     D, LABELS
PAN3:   LDAX    D
        ORA     A
        JZ      PAN4
        CALL    TEXT
        JMP     PAN3
PAN4:   CALL    SHOWHI
        LXI     D, PCAST        ;THE FOUR BEETLES
        MVI     C, 4
PAN5:   PUSH    B
        LDAX    D
        INX     D
        MOV     H, A            ;ROW
        MVI     L, 148
        LDAX    D
        INX     D
        PUSH    D
        PUSH    H
        MOV     B, A            ;COLOR
        RLC
        RLC
        RLC
        RLC
        MOV     E, A
        ORA     B
        MOV     C, A
        MOV     D, B
        MVI     B, 0
        CALL    PAN6
        POP     H
        POP     D
        POP     B
        DCR     C
        JNZ     PAN5
        LXI     D, PPEP
        LXI     H, 132<<8|139   ;ONE BYTE OF SPACE TO THE MAZE
        CALL    BLIT
        LXI     D, PEGG
        LXI     H, 144<<8|139
        JMP     BLIT
PAN6:   PUSH    H               ;SPRITE FACING LEFT
        LHLD    TABB+96+16
        XTHL
        RET
PCAST:  DB      10,1, 39,5, 68,3, 97,4
NAME:   DB      'GRAZER',0
LABELS: DB      6,58,5,'SCORE',0
        DB      6,86,5,'HIGH',0
        DB      6,114,5,'LEVEL',0
        DB      6,144,5,'LIVES',0
        DB      1,26,140,'HUNTER',0
        DB      5,55,142,'SNEAK',0
        DB      3,84,140,'PATROL',0
        DB      6,113,142,'ROVER',0
        DB      7,132,144,'SCARE',0
        DB      7,144,144,'500',0
        DB      2,206,140,'ARROWS',0
        DB      2,218,140,'P=WAIT',0
        DB      0
MSTART: DB      7,168,140,'PRESS ',0
        DB      7,180,140,'SPACE ',0
MREADY: DB      3,168,140,'GET   ',0
        DB      3,180,140,'READY ',0
MNONE:  DB      3,168,140,'      ',0
        DB      3,180,140,'      ',0
MCLEAR: DB      2,168,140,'ALL   ',0
        DB      2,180,140,'EATEN!',0
MOVER:  DB      1,168,140,'GAME  ',0
        DB      1,180,140,'OVER  ',0
;
; VARIABLES
;
VARS    EQU     0B200H
LASTF   EQU     VARS
FCOUNT  EQU     VARS+1
HEALOK  EQU     VARS+2
HEALN   EQU     VARS+3
KUP     EQU     VARS+4
WANT    EQU     VARS+5
SPACE   EQU     VARS+6
PAUSED  EQU     VARS+7
DEMO    EQU     VARS+8
SCAT    EQU     VARS+9
FLAG    EQU     VARS+10         ;1 CAUGHT, 2 LEVEL CLEARED, 3 NOT STARTED
FRIGHT  EQU     VARS+11
CHAIN   EQU     VARS+12
EGGT    EQU     VARS+13
MUNCH   EQU     VARS+14         ;STEPS TO GO ON MUNCHING
MUNCHN  EQU     VARS+15
STIME   EQU     VARS+16
SPTR    EQU     VARS+17
BEAT    EQU     VARS+19
BEATN   EQU     VARS+20
SEED    EQU     VARS+21
MTIM    EQU     VARS+23
LEFT    EQU     VARS+25
LEVEL   EQU     VARS+27
LIVES   EQU     VARS+28
SPEED   EQU     VARS+29
SCTIME  EQU     VARS+30
SCORE   EQU     VARS+31         ;6 BCD DIGITS, HIGH FIRST
HISCO   EQU     VARS+34
SDIRTY  EQU     VARS+37
SHOWN   EQU     VARS+38
EXTRA   EQU     VARS+44
MASK    EQU     VARS+45
TCOL    EQU     VARS+46
CLOCKN  EQU     VARS+48
CLOCKS  EQU     VARS+49
SHISS   EQU     VARS+50         ;RELEASE OF THE NOISE
