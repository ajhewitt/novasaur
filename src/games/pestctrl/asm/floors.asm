; ---------------------------------------------------------------------
; FLOORS. THE SERVER KEEPS A RECORD OF 1920 BYTES FOR EACH OF THEM, 15 ROWS OF 128. THE ONE WE
; ARE ON STANDS AT FLOORD:
;       000     MAP, 23 X 23 BYTES: 1 = FREE, WALLS SEE BELOW
;       211     PART OF THE FLOOR A CELL BELONGS TO, ONE BIT FOR EACH OF 8
;       422     PARTS THAT CAN BE SEEN FROM A CELL
;       640     WHO LIVES THERE: X, Y, KIND, REGION (32 AT MOST)
;       6C0     WHAT LIES ABOUT: X, Y, KIND (11)
;       700     DOORS: X, Y, REGIONS ON BOTH SIDES (16 BITS). THE FIRST ONE IS THE ELEVATOR'S (16)
;       740     THREE TEXTURES, THREE RAMPS, 5 COLORS OF THE CEILING, 5 OF THE FLOOR (THE LAST
;               ONE AT THE EDGE OF THE VIEW), SPEEDS OF BOTH BEATS, HOW MANY MAY BE ABOUT AT ONCE,
;               HOW MANY LIVE THERE
;       760     ITS NAME
; REGIONS ARE THE PARTS BETWEEN THE DOORS. WHO LIVES BEHIND A DOOR SLEEPS UNTIL IT IS OPENED
; ---------------------------------------------------------------------
;
; ONE STEP OF GOING TO FLOOR NEXTF. ZERO AS LONG AS THERE IS MORE TO DO
;
LOAD:   LDA     LSTEP
        ADD     A
        ADI     LTAB&0FFH
        MOV     L, A
        MVI     A, LTAB/256
        ACI     0
        MOV     H, A
        MOV     E, M
        INX     H
        MOV     D, M
        LXI     H, LOAD1
        PUSH    H
        XCHG
        PCHL
LOAD1:  RZ                      ;THE SAME STEP AGAIN
        LXI     H, LSTEP
        INR     M
        MOV     A, M
        SUI     LSTEPS
        JZ      LOAD2
        XRA     A
        RET
LOAD2:  INR     A               ;THAT WAS ALL
        RET
LTAB:   DW      LEAVE, FETCHF, MAPR, THINGS, TEXU1, TEXU2, TEXU3, PAINT, PLAIN
LSTEPS  EQU     9
;
; FIRST: NOTHING IS LEFT OF THE OLD FLOOR. (HE NEVER COMES BACK)
;
LEAVE:  XRA     A
        STA     ALIVE
        MVI     L, NALL-1
LEAV1:  MVI     H, KIND
        MVI     M, 0
        MVI     H, ROOM
        MVI     M, 0
        MVI     H, VY
        MVI     M, 0
        DCR     L
        JP      LEAV1
DONE1:  ORI     1
        RET
;
; C BYTES [HL] -> [DE]
;
COPYB:  MOV     A, M
        STAX    D
        INX     H
        INX     D
        DCR     C
        JNZ     COPYB
        RET
;
; THE RECORD OF THE NEW ONE
;
FETCHF: LDA     NEXTF           ;THE LAST FLOOR: THE QUEEN'S PICTURES FOR THE SPITTER'S, AND BACK
        SUI     4
        SUI     1
        SBB     A
        CALL    QSWAP
        JZ      FETC3
        XRA     A               ;(THE SAME STEP AGAIN)
        RET
FETC3:  LDA     NEXTF
        MOV     D, A
        MVI     E, 15
        DW      MUL             ;1920 = 15 * 128
        MOV     A, L
        RRC
        MOV     L, A
        ANI     7FH
        ADI     FLOORS/256
        MOV     D, A
        MOV     A, L
        ANI     80H
        MOV     E, A
        LXI     H, FLOORD
        MVI     B, 15
        CALL    GET
        LDA     NEXTF
        STA     FLOOR
        LXI     H, 3            ;AWAKE: IN FRONT OF THE ELEVATOR
        SHLD    AWAKE
        XRA     A
        STA     KEY
        STA     TOLD
        STA     LROW
        LXI     H, LOOKS+16
        MOV     A, M
        STA     SPEEDB
        INX     H
        MOV     A, M
        STA     SPEEDS
        INX     H
        INX     H
        MOV     A, M
        STA     LEFTN
        JMP     DONE1
;
; WHOSE PICTURES ARE IN THE SERVER'S BANK 40? A = 0: THE SPITTER'S, 0FFH: THE QUEEN'S. A QUARTER
; OF THEM EACH TIME, ZERO: DONE
;
QSWAP:  LXI     H, QHERE
        CMP     M
        RZ
        PUSH    PSW
        LDA     QPART
        ADI     40H
        MOV     D, A
        ADI     40H
        MOV     H, A
        LXI     B, 8C5H
        CALL    ASK
        POP     B
        LXI     H, QPART
        MOV     A, M
        ADI     8
        ANI     31
        MOV     M, A
        RNZ
        MOV     A, B
        STA     QHERE
        XRA     A
        RET
;
; SOME ROWS OF THE MAP, FOUR MIRRORED COPIES FOR THE FOUR DIRECTIONS
;
MAPR:   MVI     A, 4
MAPR1:  STA     COUNT
        LDA     LROW
        CPI     23
        JNC     DONE1
        MOV     B, A
        MOV     E, A
        MVI     D, 23
        DW      MUL
        LXI     D, FLOORD
        DAD     D
        XCHG
        MVI     C, 0
MAPR2:  LDAX    D
        INX     D
        PUSH    D
        CALL    SETC
        POP     D
        INR     C
        MOV     A, C
        CPI     23
        JNZ     MAPR2
        LXI     H, LROW
        INR     M
        LDA     COUNT
        DCR     A
        JNZ     MAPR1
        RET                     ;(ZERO)
;
; CELL C, B OF THE MAP = A, IN ALL FOUR COPIES. KEEPS BC
;
SETC:   MOV     D, A
        MOV     E, A
        CPI     DOORV
        JNC     SETC1           ;LOOKS THE SAME FROM BOTH SIDES
        CPI     80H
        JC      SETC1
        INR     E               ;MIRRORED TEXTURE
        INR     E
SETC1:  CALL    AT
        MOV     M, D
        MOV     A, L
        XRI     3FH
        MOV     L, A
        MOV     M, E
        MOV     A, H
        XRI     3FH
        MOV     H, A
        MOV     M, D
        MOV     A, L
        XRI     3FH
        MOV     L, A
        MOV     M, E
        RET
;
; WHAT LIES ABOUT, AN EMPTY AUTOMAP
;
THINGS: LXI     H, ILIST
        MVI     A, NTHG
THIN1:  STA     THIS
        MOV     A, M
        ORA     A
        JZ      THIN2
        MOV     C, M
        INX     H
        MOV     B, M
        INX     H
        MOV     A, M
        INX     H
        PUSH    H
        PUSH    PSW
        CALL    ROOMOF
        MOV     D, A
        LDA     THIS
        MOV     L, A
        MVI     H, ROOM
        MOV     M, D
        MVI     H, XCELL
        MOV     M, C
        INR     H
        MOV     M, B
        INR     H
        MVI     M, 8
        MVI     H, XFR
        MVI     M, 80H
        INR     H
        MVI     M, 80H
        POP     PSW
        MVI     H, KIND
        MOV     M, A
        POP     H
        LDA     THIS
        INR     A
        JMP     THIN1
THIN2:  LXI     H, SEEN*256     ;NOTHING SEEN, NO SCENT ANYWHERE
        CALL    ZERO3
        LXI     H, SCENT*256
        CALL    ZERO3
        XRA     A
        STA     SPI
        LXI     H, 57*256+MAPX-2
        LXI     B, 23*256+52
        DW      VFILL
        XRA     A
        LXI     H, 137*256+MAPX-2
        LXI     B, 23*256+52
        DW      VFILL
        MVI     A, 2
        STA     HUDW
        CALL    HERE1           ;WHERE HE STANDS
        JMP     DONE1
HERE1:  LDA     XC
        MOV     C, A
        LDA     YC
        MOV     B, A
        MOV     H, B
        MOV     L, C
        SHLD    DOTAT
        JMP     WHERE1
ZERO3:  XRA     A               ;THREE PAGES [HL] = 0
        MOV     M, A
        MOV     D, H
        MOV     E, L
        DCX     D
        MVI     B, 3
        MVI     C, 0FFH
ZERO4:  DW      DMA
        DCR     B
        JNZ     ZERO4           ;(C IS 0 NOW: 256)
        RET
;
; TEXTURES: 128 BYTES, TWO STEPS IN EACH -> A PAGE
;
TEXU1:  LXI     H, LOOKS
        MVI     D, TEXP
        JMP     TEXTN
TEXU2:  LXI     H, LOOKS+1
        MVI     D, TEXP+1
        JMP     TEXTN
TEXU3:  CALL    PAINT0
        LXI     H, LOOKS+2
        MVI     D, TEXP+2
TEXTN:  MOV     A, M
        PUSH    D
        RRC
        MOV     D, A
        ANI     80H
        MOV     E, A
        MOV     A, D
        ANI     7FH
        ADI     TEXTU/256
        MOV     D, A
        LXI     H, ROWBUF
        MVI     B, 1
        CALL    GET
        POP     D
        MVI     E, 0
        LXI     H, ROWBUF
TEXN1:  MOV     A, M
        RRC
        RRC
        RRC
        RRC
        ANI     15
        STAX    D
        INR     E
        MOV     A, M
        ANI     15
        STAX    D
        INR     L
        INR     E
        JNZ     TEXN1
        MOV     H, D            ;SUMS OF TWO ROWS EACH, 8 * 16 BYTES
        MVI     L, 0
        MOV     A, D
        ADI     TEXS-TEXP
        MOV     D, A
TEXN2:  MOV     A, M
        MOV     B, A
        MOV     A, L
        ADI     16
        MOV     L, A
        MOV     A, M
        ADD     B
        STAX    D
        INR     E
        MOV     A, L
        SUI     15
        MOV     L, A
        ANI     15
        JNZ     TEXN2
        MVI     A, 16
        ADD     L
        MOV     L, A
        JNZ     TEXN2
        MOV     H, D            ;AND OF FOUR, 4 * 16 BYTES BEHIND THEM
TEXN3:  MOV     A, M
        MOV     B, A
        MOV     A, L
        ADI     16
        MOV     L, A
        MOV     A, M
        ADD     B
        STAX    D
        INR     E
        MOV     A, L
        SUI     15
        MOV     L, A
        ANI     15
        JNZ     TEXN3
        MVI     A, 16
        ADD     L
        MOV     L, A
        JP      TEXN3
        JMP     DONE1
;
; COLOR PAGES. EACH SHOWS ONE PART OF THE HEIGHT OF A WALL (G ROWS OF THE TEXTURE) IN ONE SHADE.
; PGROUP: SHADE, G, PAGE OF THE TEXTURES (OR SUMS), HOW MANY, THEN FOR EACH PAGE ITS NUMBER AND
; WHERE IT BEGINS IN THE TEXTURE
;
PAINT0: LXI     H, PGROUP       ;START WITH THE FIRST GROUP
        SHLD    GENP
        XRA     A
        STA     GENN
        RET
PAINT:  MVI     A, 12           ;SO MANY PAGES FOR ONE PICTURE
        STA     COUNT
        LXI     H, 0
        DAD     SP
        SHLD    SLIDS
PAIN1:  LHLD    SLIDS
        SPHL
        LHLD    GENP
        LDA     GENN
        ORA     A
        JNZ     PAIN2
        MOV     A, M            ;A NEW GROUP
        CPI     0FFH
        JZ      DONE1
        STA     SHADE
        INX     H
        MOV     A, M
        STA     ROWSG
        INX     H
        MOV     A, M
        STA     GPAGE
        INX     H
        MOV     A, M
        STA     GENN
        INX     H
        SHLD    GENP
        CALL    LUTS
        LHLD    GENP
PAIN2:  MOV     A, M            ;ONE PAGE
        STA     PCOL+2
        INX     H
        MOV     A, M
        STA     GROW
        INX     H
        SHLD    GENP
        LXI     H, GENN
        DCR     M
        LXI     H, JOBS
PAIN3:  MOV     A, M            ;THE FIVE SLOTS OF THE THREE WALLS
        INR     A
        JZ      PAIN4
        DCR     A
        STA     PCOL+1
        INX     H
        LDA     GPAGE
        ADD     M
        MOV     D, A
        LDA     GROW
        MOV     E, A
        INX     H
        INX     H
        MOV     B, M
        INX     H
        SHLD    JOBP
        XCHG
        SPHL                    ;TWO STEPS AT ONCE (NOTHING ELSE USES THE STACK MEANWHILE)
PCOL:   LXI     H, 0
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        POP     D
        MOV     C, E
        LDAX    B
        MOV     M, A
        INR     L
        MOV     C, D
        LDAX    B
        MOV     M, A
        INR     L
        LHLD    JOBP
        JMP     PAIN3
PAIN4:  LXI     H, COUNT
        DCR     M
        JNZ     PAIN1
        LHLD    SLIDS
        SPHL
        XRA     A
        RET
JOBS:   DB      0,0,0,LUTP, 40H,0,1,LUTP+1, 10H,1,0,LUTP+2, 50H,1,1,LUTP+3, 20H,2,0,LUTP+4, 0FFH ;COLUMN, WALL, DARKER, TABLE
;
; SUM OF G STEPS -> COLOR, FOR EACH SLOT
;
LUTS:   LDA     ROWSG           ;SUMS FROM 0 TO 7 * G
        MOV     B, A
        ADD     A
        ADD     A
        ADD     A
        SUB     B
        INR     A
        STA     LUTE+1
        LXI     H, JOBS
LUTS1:  MOV     A, M
        INR     A
        RZ
        INX     H
        MOV     A, M            ;ITS RAMP
        INX     H
        PUSH    H
        ADI     (LOOKS+3)&0FFH
        MOV     L, A
        MVI     H, LOOKS/256
        MOV     A, M
        ADD     A
        ADD     A
        ADD     A
        ADI     RAMPS&0FFH
        STA     LUTR+1
        MVI     A, RAMPS/256
        ACI     0
        STA     LUTR+2
        POP     H
        LDA     SHADE
        ADD     M
        INX     H
        MOV     D, M
        MVI     E, 0
        INX     H
        MOV     B, A            ;B = - SHADE, THEN THE STEP OF THE RAMP
        XRA     A
        SUB     B
        MOV     B, A
        LDA     ROWSG           ;ROUNDED: IT STARTS IN THE MIDDLE
        ORA     A
        RAR
        MOV     C, A
        PUSH    H
LUTS2:  MOV     A, B            ;1 IS THE DARKEST
        DCR     A
        JP      LUTS3
        XRA     A
LUTS3:  INR     A
LUTR:   LXI     H, 0
        ADD     L
        MOV     L, A
        MOV     A, H
        ACI     0
        MOV     H, A
        MOV     A, M
        STAX    D
        INR     E
        INR     C
        LDA     ROWSG
        CMP     C
        JNZ     LUTS4
        MVI     C, 0
        INR     B
LUTS4:  MOV     A, E
LUTE:   CPI     0
        JNZ     LUTS2
        POP     H
        JMP     LUTS1
;
; PAGES IN ONE COLOR FOR CEILING AND FLOOR, AND WHAT THE VIEW INSTRUCTION NEEDS FOR THE EDGES
;
PLAIN:  LXI     H, LOOKS+6
        LXI     D, PPAGES
        MVI     B, 10
PLAI1:  LDAX    D
        INX     D
        PUSH    D
        MOV     D, A
        MOV     A, M
        INX     H
        PUSH    H
        MOV     H, D
        MVI     L, 0
        MOV     M, A
        DCR     D
        MVI     E, 0FFH
        MVI     C, 127
        DW      DMA
        POP     H
        POP     D
        DCR     B
        JNZ     PLAI1
        LDA     LOOKS+10
        STA     EDGES
        LDA     LOOKS+15
        STA     EDGES+1
        JMP     DONE1
;
; B ROWS OF 128 BYTES OF THE SERVER'S MEMORY [DE] -> OURS [HL], THROUGH THE PICTURE THAT IS NOT
; ON SCREEN
;
GET:    PUSH    H
        PUSH    B
        CALL    OFFSCR
        POP     B
        PUSH    B
        PUSH    H
        MVI     C, 0C1H
        CALL    ASK
        POP     H
        POP     B
        POP     D
        MVI     C, 128
        DW      GRAB
        RET
OFFSCR: IN      FRAME           ;HL -> ITS FIRST ROW. IS THE LAST PICTURE ON SCREEN YET?
        LXI     H, FLIPF
        CMP     M
        JZ      OFFSCR
        LDA     BUF
        ORA     A
        LXI     H, 5
        RZ
        MVI     H, 80
        RET
;
; ---------------------------------------------------------------------
; DOORS
; ---------------------------------------------------------------------
;
; ONE DOOR CAN MOVE AT A TIME. ITS CELL HAS A TEXTURE OF ITS OWN THEN, WHICH SLIDES UP OR DOWN IN 8
; STEPS. DPH = 0 (SHUT) TO 48 (OPEN), ONE PER FRAME
;
DOORS:  LDA     DMOV
        INR     A
        JNZ     DOOR4
        LDA     PRESSD          ;SPACE: WHAT IS IN FRONT OF HIM?
        ANI     1
        RZ
        LDA     DEAD
        ORA     A
        RNZ
        LDA     XC
        MOV     C, A
        LDA     YC
        MOV     B, A
        LDA     ANG
        ADI     32
        RLC
        RLC
        ANI     3
        CALL    ONE
        CALL    FINDD
        RC                      ;NO DOOR
        MOV     D, A
        CALL    AT
        MOV     A, M
        CPI     DOORV
        JZ      DOPEN
        DCR     A
        RNZ                     ;SOMEBODY STANDS IN IT
;
; DOOR D IN CELL C, B: SHUT IT
;
DSHUT:  MVI     A, 0FFH
        STA     DDIR
        MVI     A, 48
        JMP     DOOR1
;
; OPEN IT. WHO LIVES BEHIND IT WAKES UP
;
DOPEN:  PUSH    B
        MOV     A, D
        ADD     A
        ADD     A
        ADI     2
        MOV     L, A
        MVI     H, DLIST/256
        MOV     C, M
        INX     H
        MOV     B, M
        LXI     H, AWAKE
        MOV     A, M
        ORA     C
        MOV     M, A
        INX     H
        MOV     A, M
        ORA     B
        MOV     M, A
        POP     B
        MVI     A, 16           ;(LOOK FOR THEM AT ONCE)
        STA     DOORN
        MVI     A, 1
        STA     DDIR
        XRA     A
DOOR1:  STA     DPH
        MOV     A, D
        STA     DMOV
        MOV     H, B
        MOV     L, C
        SHLD    DCELL
        MVI     A, 0FFH
        STA     DSTEP
        CALL    DTEX            ;FIRST THE TEXTURE, THEN THE CELL
        LHLD    DCELL
        MOV     B, H
        MOV     C, L
        MVI     A, MOVV
        CALL    SETC
        LXI     H, LASTT        ;(IT STARTS TO MOVE FROM HERE ON)
        CALL    SINCE
        LXI     H, FXDOOR
        JMP     PLAY
;
DOOR4:  LDA     TICKS           ;IT MOVES
        MOV     B, A
        LDA     DDIR
        ORA     A
        LDA     DPH
        JM      DOOR5
        ADD     B
        STA     DPH
        CPI     48
        JC      DTEX
        MVI     A, 1            ;OPEN
        JMP     DOOR6
DOOR5:  SUB     B
        STA     DPH
        JZ      DOOR7
        JNC     DTEX
DOOR7:  MVI     A, DOORV        ;SHUT
DOOR6:  LHLD    DCELL
        MOV     B, H
        MOV     C, L
        CALL    SETC
        MVI     A, 0FFH
        STA     DMOV
        RET
;
; NUMBER A OF THE DOOR IN CELL C, B. CARRY: NONE
;
FINDD:  LXI     H, DLIST
FIND1:  MOV     A, M
        ORA     A
        STC
        RZ
        CMP     C
        INX     H
        JNZ     FIND2
        MOV     A, M
        CMP     B
        JZ      FIND3
FIND2:  INX     H
        INX     H
        INX     H
        JMP     FIND1
FIND3:  MOV     A, L            ;(NO CARRY)
        RRC
        RRC
        ANI     3FH
        RET
;
; THE TEXTURE OF THE MOVING DOOR
;
DTEX:   LDA     DPH             ;STEP = DPH / 6
        MVI     C, 0FFH
DTEX1:  INR     C
        SUI     6
        JNC     DTEX1
        MOV     A, C
        ANI     8
        MOV     A, C
        JZ      DTEX2
        MVI     A, 7
DTEX2:  LXI     H, DSTEP
        CMP     M
        RZ
        MOV     M, A
        MVI     H, SHIFTD/256
;
; 49 PIECES OF 16 BYTES INTO THE COLOR PAGES. EACH STEP HAS A LIST OF 196 BYTES IN A PAGE OF ITS
; OWN (H + A): FROM - 1, TO - 1. (NOTHING ELSE USES THE STACK MEANWHILE)
;
SLIDET: ADD     H
        MOV     H, A
        MVI     L, 0
        SHLD    SLIDP
        LXI     H, 0
        DAD     SP
        SHLD    SLIDS
        LHLD    SLIDP
        SPHL
        MVI     B, 49
SLID1:  POP     D
        POP     H
        MVI     C, 16
        DW      DMA
        DCR     B
        JNZ     SLID1
        LHLD    SLIDS
        SPHL
        RET
;
; ---------------------------------------------------------------------
; THE ELEVATOR: CELLS 1, 11 AND 2, 11 ON EVERY FLOOR. ITS DOOR IS NUMBER 0, AT 3, 11
; ---------------------------------------------------------------------
;
; IT GOES ONLY UP, AND ONLY WITH THE KEY OF THIS FLOOR. THE DISPLAY IS ON THE BACK WALL, SPACE
; STARTS IT
;
LIFT:   LDA     HELD
        STA     GOING
        LDA     RIDE
        ORA     A
        JNZ     RIDING
        LDA     DEAD
        ORA     A
        RNZ
        LDA     YC
        CPI     11
        JNZ     LIFT5
        LDA     XC
        CPI     3
        JNC     LIFT5
        LDA     ANG             ;DOES HE LOOK AT THE BACK WALL?
        SUI     80
        CPI     96
        JNC     LIFT5
        LXI     H, BUTTON
        MOV     A, M
        ORA     A
        MVI     M, 1
        CZ      SAYKEY          ;HE HAS JUST TURNED TO IT
        LDA     WORDT
        CPI     30
        JNC     LIFT1
        MVI     A, 30           ;IT STAYS ON THE DISPLAY
        STA     WORDT
LIFT1:  LDA     PRESSD
        ANI     1
        RZ
        LDA     KEY
        ORA     A
        JZ      LIFT3
        LDA     CABIN           ;NOT WITH A BEETLE IN HERE
        LXI     H, CABIN+1
        ORA     M
        ANI     2
        JNZ     LIFT2
        MVI     A, 1
        STA     RIDE
        JMP     RIDING
LIFT2:  LXI     D, TCROWD
        CALL    SAY
LIFT3:  LXI     H, FXEMPTY
        JMP     PLAY
LIFT5:  XRA     A
        STA     BUTTON
        RET
;
; UNDER WAY. RIDE = 1: THE DOOR SHUTS, 2: IT MOVES, 3: THE DOOR OPENS
;
RIDING: DCR     A
        JNZ     RIDI3
        XRA     A
        STA     GOING
        LDA     DMOV
        INR     A
        RNZ
        LXI     B, 11*256+3
        CALL    AT
        MOV     A, M
        CPI     DOORV
        JZ      RIDI1
        CPI     2
        CZ      CRUSH           ;NOTHING STOPS THIS DOOR
        LXI     B, 11*256+3
        MVI     D, 0
        JMP     DSHUT
RIDI1:  MVI     A, 2
        STA     RIDE
        LDA     FLOOR
        INR     A
        STA     NEXTF
        XRA     A
        STA     LSTEP
        STA     LSCR
        DCR     A               ;UP: THE LIGHTS COME DOWN
        STA     RDIR
        LXI     H, FXLIFT
        CALL    PLAY
        LDA     NEXTF           ;TO THE LAST FLOOR: ANOTHER SONG
        CPI     4
        RNZ
        JMP     NEWSF
RIDI3:  DCR     A
        JNZ     RIDI8
        STA     GOING           ;(ZERO)
        LXI     H, LSCR         ;THE LIGHTS OF THE SHAFT GO BY
        LDA     RDIR
        ADD     M
        ANI     7
        MOV     M, A
        MVI     H, SHIFTL/256
        CALL    SLIDET
        LXI     H, ANG          ;HE TURNS TO THE DOOR
        MOV     A, M
        ORA     A
        JZ      RIDI6
        LDA     TICKS
        MOV     B, A
        RRC
        ANI     7FH
        ADD     B
        RRC
        ANI     7FH
        MOV     B, A            ;3/4 PER FRAME
        MOV     A, M
        ORA     A
        JM      RIDI4
        SUB     B
        JNC     RIDI5
        XRA     A
        JMP     RIDI5
RIDI4:  ADD     B
        JNC     RIDI5
        XRA     A
RIDI5:  MOV     M, A
RIDI6:  LDA     LSTEP
        CPI     LSTEPS
        JNZ     RIDI7
        LDA     ANG
        ORA     A
        RNZ
;
; ARRIVED
;
ARRIVD: XRA     A
        MVI     H, SHIFTL/256
        CALL    SLIDET
        MVI     A, 3
        STA     RIDE
        LXI     H, FXDING
        CALL    PLAY
        CALL    STOCK
        CALL    SAYFLR
        MVI     A, 1            ;AND THEN WHAT HE HAS TO DO
        STA     HINT
        LXI     B, 11*256+3
        MVI     D, 0
        CALL    DOPEN
        JMP     SOUND
RIDI7:  CALL    LOAD            ;THIS TAKES A WHILE, THE MUSIC MUST NOT WAIT LONGER THAN 200 MS
        JMP     SOUND
RIDI8:  LDA     DMOV            ;UNTIL THE DOOR IS OPEN
        INR     A
        MVI     A, 0
        STA     GOING
        RNZ
        STA     RIDE
        RET
;
; THE DOOR OF THE ELEVATOR KILLS WHOEVER STANDS IN IT
;
CRUSH:  MVI     L, NBUG-1
CRUS1:  MVI     H, KIND
        MOV     A, M
        ORA     A
        JZ      CRUS3
        MVI     H, XCELL
        MOV     C, M
        INR     H
        MOV     B, M
        INR     H
        MOV     A, M
        CALL    CRUS4
        JZ      CRUS2
        CPI     4
        JNC     CRUS3
        CALL    ONE
        CALL    CRUS4
        JNZ     CRUS3
CRUS2:  MOV     A, L
        STA     THIS
        CALL    PLACE
        JMP     HIT3
CRUS3:  DCR     L
        JP      CRUS1
        LXI     B, 11*256+3
        CALL    AT
        MVI     M, 1
        RET
CRUS4:  PUSH    PSW             ;IS CELL C, B THE DOOR?
        MOV     A, C
        CPI     3
        JNZ     CRUS5
        MOV     A, B
        CPI     11
CRUS5:  JZ      CRUS6
        POP     PSW
        INR     H               ;(NOT ZERO)
        DCR     H
        RET
CRUS6:  POP     PSW
        PUSH    B
        MOV     B, A
        XRA     A
        MOV     A, B
        POP     B
        RET
;
; WHAT THE DISPLAY SAYS
;
SAYKEY: LXI     D, TUP
        LDA     KEY
        ORA     A
        JNZ     SAY
        LXI     D, TQUEEN
        LDA     FLOOR
        CPI     4
        JZ      SAY
        LXI     D, TFIND
        JMP     SAY
SAYFLR: LXI     H, LOOKS+20H    ;ITS NAME
        LXI     D, TFLOOR+2
        MVI     C, 13
        CALL    COPYB
        LXI     D, TFLOOR
        JMP     SAY
;
; ---------------------------------------------------------------------
; A NEW GAME, DYING AND COMING BACK
; ---------------------------------------------------------------------
;
; EVERYTHING FROM THE START, ON FLOOR NEXTF
;
GAME:   LXI     H, 0
        SHLD    KILLS
        SHLD    SECS
        XRA     A
        STA     DEATHS
        STA     NAILS           ;HE HAS NOTHING BUT HIS FISTS. THE FIRST GUN LIES IN THE FIRST ROOM
        STA     PLASMA
        STA     HASW
        STA     WON
        STA     SECT
        CMA
        STA     FLOOR
        MVI     A, 1
        STA     WEAPON
        JMP     NEWGUN
;
; HE STANDS IN THE ELEVATOR, SAFE AND SOUND
;
FRESHM: MVI     A, 100
        STA     HEALTH
        LXI     H, 0B00H+80H
        SHLD    YF
        MVI     H, 1
        SHLD    XF
        XRA     A
        STA     ANG
        STA     DEAD
        STA     FLASH
        STA     PAUSE
        MVI     A, 2
        STA     HUDN
        RET
;
; HE COMES TO A FLOOR: WHAT DOES HE CARRY? IF HE DIES HERE HE STARTS WITH THAT AGAIN. FROM FLOOR 2 ON
; HE HAS THE FIRST GUN, FROM FLOOR 3 ON THE MACHINE GUN, FROM FLOOR 4 ON THE PLASMA GUN, TOO, EVEN IF HE
; HAS MISSED IT
;
STOCK:  LDA     FLOOR
        MOV     B, A            ;(FLOOR 1: NOTHING, FLOOR 2: BIT 0)
        CPI     2
        JC      STOC1
        MVI     B, 3
        JZ      STOC1
        MVI     B, 7
STOC1:  LXI     H, HASW
        MOV     A, M
        ORA     B
        MOV     M, A
        MVI     A, 2            ;THE PANEL SHOWS IT
        STA     HUDW
        LXI     H, NAILS
        LXI     D, STOCKD
        MVI     C, 4
        JMP     COPYB
;
; EVERY PICTURE: IS HE DEAD? IS THE FLOOR CLEAR?
;
LIVE:   LDA     WON
        ORA     A
        JNZ     OVER
        LDA     DEAD
        ORA     A
        JNZ     LIVE1
        LDA     RIDE
        ORA     A
        RNZ
        LXI     H, HINT         ;AFTER THE NAME OF THE FLOOR: WHAT HE HAS TO DO
        MOV     A, M
        ORA     A
        JZ      LIVE4
        LDA     WORDT
        ORA     A
        RNZ
        MOV     M, A
        JMP     SAYKEY
LIVE4:  LDA     LEFTN
        LXI     H, TOLD
        ORA     M
        RNZ                     ;NOT YET, OR HE KNOWS
        INR     M
        LXI     D, TCLEAR
        JMP     SAY
LIVE1:  MVI     A, 150          ;THE MESSAGE STAYS
        STA     WORDT
        LDA     PAUSE
        ORA     A
        JZ      LIVE2
        LXI     H, TICKS
        SUB     M
        STA     PAUSE
        RNC
        XRA     A
        STA     PAUSE
        LDA     HELD            ;(FIRE IS PERHAPS STILL HELD)
        ANI     0BFH
        STA     HELD
        RET
LIVE2:  CALL    GOKEY
        RZ
        CALL    FRESHM          ;THE FLOOR AS IT WAS WHEN HE CAME, AND HE HAS WHAT HE HAD THEN
        LXI     H, STOCKD
        LXI     D, NAILS
        MVI     C, 4
        CALL    COPYB
        CALL    NEWGUN
        LXI     B, 11*256+3
        MVI     A, DOORV
        CALL    SETC
        MVI     A, 0FFH
        STA     DMOV
        LXI     H, NAILS
        MOV     A, M
        CPI     40
        JNC     LIVE3
        LDA     HASW
        ORA     A
        JZ      LIVE3           ;(NOT WITHOUT A GUN)
        MVI     M, 40
LIVE3:  LDA     FLOOR
        STA     NEXTF
        MVI     A, 1
        STA     RDIR
        INR     A
        STA     RIDE
        XRA     A
        STA     LSTEP
        STA     WORDT
        LXI     H, FXLIFT
        CALL    PLAY
        JMP     NEWSF           ;AND ANOTHER SONG
;
; THE QUEEN IS DEAD. ALL THE OTHERS FALL DOWN, TOO, ONE IN EVERY SECOND PICTURE. THEN COMES THE LAST
; PAGE
;
OVER:   LXI     H, WON
        INR     M
        CPI     1
        JZ      OVER4
        RAR
        RC
        LDA     RIDE            ;(NOT IN A MOVING ELEVATOR)
        ORA     A
        RNZ
        MVI     L, NBUG-1
OVER1:  MVI     H, KIND
        MOV     A, M
        ORA     A
        JNZ     OVER2
        DCR     L
        JP      OVER1
        LXI     H, WON          ;NOBODY LEFT
        MOV     A, M
        CPI     40
        JNC     LASTP
        XRA     A
        STA     LEFTN
        MVI     A, 2
        STA     HUDN+2
        RET
OVER2:  MOV     A, L
        STA     THIS
        CALL    PLACE
        JMP     HIT3
OVER4:  LXI     D, TWON
        JMP     SAY
;
; THE LAST PAGE: WHAT HE HAS DONE
;
LASTP:  LXI     SP, STACK
        CALL    BLACK
        PUSH    H
        MVI     A, 0D9H
        LXI     H, 85
        LXI     D, (BANK-32)*256+160
        MOV     B, A
        MVI     C, 0C4H
        CALL    ASKB
        LHLD    KILLS
        LXI     D, TENDK
        CALL    DEC3
        LDA     DEATHS
        MOV     L, A
        MVI     H, 0
        LXI     D, TENDD
        CALL    DEC3
        LHLD    SECS            ;MINUTES
        LXI     B, -60
        LXI     D, -1
LASTP1: INX     D
        DAD     B
        JC      LASTP1
        MOV     A, L
        ADI     60
        MOV     L, A
        MVI     H, 0
        PUSH    D
        LXI     D, TENDT+3      ;SECONDS
        CALL    DEC3
        POP     H
        LXI     D, TENDT
        CALL    DEC3
        MVI     A, ':'          ;(IN FRONT OF TWO DIGITS)
        STA     TENDT+3
        LDA     TENDT+4
        CPI     ' '
        JNZ     LASTP2
        MVI     A, '0'
        STA     TENDT+4
LASTP2: POP     H
        MOV     B, H
        LXI     D, TEND
        CALL    TITLE
        CALL    FLIP
        MVI     A, 150
        STA     PAUSE
LASTP3: CALL    KEYS
        CALL    TICK
        CALL    MKEY
        CALL    SOUND
        LXI     H, PAUSE
        LDA     TICKS
        MOV     B, A
        MOV     A, M
        SUB     B
        JNC     LASTP4
        XRA     A
LASTP4: MOV     M, A
        JNZ     LASTP3
        CALL    GOKEY
        JZ      LASTP3
LASTP5: IN      FRAME
        LXI     H, FLIPF
        CMP     M
        JZ      LASTP5
        XRA     A               ;AS AFTER THE START
        STA     BUF
        MVI     A, 80H
        STA     SONGX
        JMP     START3
;
; HL AS THREE DIGITS -> [DE], BLANKS FOR ZEROS AT THE START
;
DEC3:   LXI     B, -100
        CALL    DEC4
        LXI     B, -10
        CALL    DEC4
        MOV     A, L
        ADI     '0'
        STAX    D
        DCX     D
        LDAX    D
        MOV     B, A
        DCX     D
        LDAX    D
        CPI     '0'
        RNZ
        MVI     A, ' '
        STAX    D
        INX     D
        MOV     A, B
        CPI     '0'
        RNZ
        MVI     A, ' '
        STAX    D
        RET
DEC4:   MVI     A, '0'-1
DEC5:   INR     A
        DAD     B
        JC      DEC5
        STAX    D
        INX     D
        MOV     A, L
        SUB     C
        MOV     L, A
        MOV     A, H
        SBB     B
        MOV     H, A
        RET
;
; THE PICTURE THAT IS NOT ON SCREEN: BLACK, WALLS FAR AWAY. HL -> ITS FIRST ROW
;
BLACK:  CALL    OFFSCR
        PUSH    H
        XRA     A
        LXI     B, 56*256+160
        DW      VFILL
        MVI     A, 0C0H
        LXI     H, DEPTH
        LXI     B, 1*256+160
        DW      VFILL
        POP     H
        RET
;
; ---------------------------------------------------------------------
; WHO COMES. SOME CELLS OF THE LIST ARE LOOKED AT FOR EVERY PICTURE
; ---------------------------------------------------------------------
;
WAKE:   CALL    ALONE
        LDA     WON
        LXI     H, DUEL
        ORA     M
        RNZ
        LDA     RIDE
        CPI     2
        RZ
        LDA     LOOKS+18
        LXI     H, ALIVE
        CMP     M
        RZ                      ;ENOUGH OF THEM ABOUT
        LXI     H, DOORN
        MOV     A, M
        MVI     M, 2
WAKE1:  STA     COUNT
        LDA     SPI
        MOV     L, A
        INR     A
        ANI     31
        STA     SPI
        MOV     A, L
        ADD     A
        ADD     A
        ADI     MLIST&0FFH
        MOV     L, A
        MVI     H, MLIST/256
        MOV     C, M
        INR     L
        MOV     B, M
        INR     L
        MOV     A, M            ;ITS KIND, + 80H: IT IS ALREADY HERE OR DEAD
        ORA     A
        JZ      WAKE8           ;THE LIST ENDS HERE
        JM      WAKE9
        MOV     D, A
        INR     L
        MOV     E, M            ;ITS REGION
        MOV     A, E
        CPI     8
        LXI     H, AWAKE
        JC      WAKE2
        INX     H
        SUI     8
WAKE2:  MOV     E, M
WAKE3:  DCR     A
        JM      WAKE4
        MOV     H, A
        MOV     A, E
        RRC
        MOV     E, A
        MOV     A, H
        JMP     WAKE3
WAKE4:  MOV     A, E
        RAR
        JNC     WAKE9           ;STILL ASLEEP
        PUSH    D
        CALL    ROOMOF
        LXI     H, SIGHT+1
        ANA     M
        POP     D
        JZ      WAKE9           ;HE CANNOT GET INTO SIGHT FROM HERE
        CALL    AT
        MOV     A, M
        DCR     A
        JNZ     WAKE9           ;SOMEBODY STANDS THERE
        CALL    NEAR
        CPI     5
        JNC     WAKE5
        CALL    LOSP            ;NOT BEFORE HIS EYES
        JZ      WAKE9
WAKE5:  MOV     A, D            ;A FREE PLACE FOR IT: 0-3 BITERS, 4-7 ALL OTHERS
        DCR     A
        MVI     L, 0
        JZ      WAKE6
        MVI     L, 4
WAKE6:  MVI     H, KIND
        MOV     A, M
        ORA     A
        JZ      COMES
        INR     L
        MOV     A, L
        ANI     3
        JNZ     WAKE6
        JMP     WAKE9
WAKE8:  XRA     A
        STA     SPI
WAKE9:  LDA     COUNT
        DCR     A
        JNZ     WAKE1
        RET
;
; ONE AGAINST ONE: WHEN HE IS LESS THAN SIX CELLS FROM THE QUEEN ALL OTHERS STAND DOWN, UNTIL HE IS
; NINE CELLS AWAY AGAIN
;
ALONE:  LXI     H, KIND*256+4
ALON1:  MOV     A, M
        CPI     4
        JZ      ALON2
        INR     L
        MOV     A, L
        CPI     NBUG
        JNZ     ALON1
        XRA     A               ;SHE IS NOT ABOUT
        STA     DUEL
        RET
ALON2:  PUSH    H
        CALL    PLACE           ;WHERE EXACTLY: HE DOES NOT GET CLOSER THAN ONE AND A HALF CELLS
        XCHG
        SHLD    QX
        MOV     H, B
        MOV     L, C
        SHLD    QY
        POP     H
        MVI     H, XCELL
        MOV     C, M
        INR     H
        MOV     B, M
        CALL    NEAR
        LXI     H, DUEL
        CPI     6
        JNC     ALON3
        MVI     M, 1
        RET
ALON3:  CPI     9
        RC
        MVI     M, 0
        RET
;
; NUMBER L OF THE LIST BEFORE SPI, KIND D, CELL C, B
;
COMES:  LDA     SPI
        DCR     A
        ANI     31
        MVI     H, WHO
        MOV     M, A
        PUSH    H
        ADD     A
        ADD     A
        ADI     (MLIST+2)&0FFH
        MOV     L, A
        MVI     H, MLIST/256
        MOV     A, M
        ORI     80H
        MOV     M, A
        LXI     H, ALIVE
        INR     M
        CALL    AT
        MVI     M, 2            ;ITS CELL IS IN USE
        PUSH    D
        CALL    ROOMOF
        POP     D
        POP     H
        MVI     H, ROOM
        MOV     M, A
        MVI     A, 1            ;(NO MORE FOR THIS PICTURE)
        STA     COUNT
        MVI     H, XCELL
        MOV     M, C
        INR     H
        MOV     M, B
        INR     H
        MVI     M, 4            ;IT STANDS STILL
        MVI     H, VX
        MVI     M, 1
        INR     H
        MVI     M, 0
        MVI     H, KIND
        MOV     M, D
        MOV     A, D
        ADI     (HITS-1)&0FFH
        MOV     E, A
        MVI     A, (HITS-1)/256
        ACI     0
        MOV     D, A
        LDAX    D
        MVI     H, LIFE
        MOV     M, A
        CPI     QLIFE
        RNZ
        MVI     A, 5            ;THE QUEEN HAS A SONG OF HER OWN
        STA     SONGX
        LXI     H, FXROAR
        CALL    PLAY
        JMP     NEWS
;
; NOBODY ABOUT WHO COULD SEE HIM? BACK TO SLEEP WHERE IT IS NOW. THIS = ITS NUMBER, CELL C, B
;
SLEEP:  CALL    AT
        MVI     M, 1
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     D, M
        MVI     M, 0
        MVI     H, ROOM
        MVI     M, 0
        MVI     H, WHO
        MOV     A, M
        ADD     A
        ADD     A
        ADI     MLIST&0FFH
        MOV     L, A
        MVI     H, MLIST/256
        MOV     M, C
        INR     L
        MOV     M, B
        INR     L
        MOV     M, D
        LXI     H, ALIVE
        DCR     M
        RET
;
; A = CELLS FROM C, B TO THE PLAYER. KEEPS BC, DE
;
NEAR:   LDA     XC
        SUB     C
        JNC     NEAR1
        CMA
        INR     A
NEAR1:  MOV     H, A
        LDA     YC
        SUB     B
        JNC     NEAR2
        CMA
        INR     A
NEAR2:  ADD     H
        RET
;
; CAN HE SEE CELL C, B? ZERO: YES. KEEPS BC, D
;
LOSP:   LDA     XC
        SUB     C
        STA     LOSX+1
        LDA     YC
        SUB     B
        STA     LOSY+1
        PUSH    D
        CALL    LOS
        POP     D
        RET
;
; MESSAGE [DE] FOR SOME TIME. IT IS DRAWN INTO THE PICTURE THAT IS NOT ON SCREEN
; AND KEPT IN MEMORY, SO THAT IT CAN GO OVER EVERY PICTURE
;
SAY:    PUSH    D
SAYW:   IN      FRAME           ;IS THE LAST PICTURE ON SCREEN YET?
        LXI     H, FLIPF
        CMP     M
        JZ      SAYW
        LDA     BUF
        ORA     A
        MVI     H, 0
        JZ      SAY1
        MVI     H, 80
SAY1:   MVI     L, 5
        PUSH    H
        XRA     A
        STA     INK
        LXI     B, 8*256+112
        DW      VFILL
        POP     H
        POP     D
        PUSH    H
        CALL    TEXT
        POP     H
        LXI     D, WORDS*256+16
SAY2:   PUSH    H
        PUSH    D
        LXI     B, 1*256+112
        DW      GRAB
        POP     D
        POP     H
        INR     H
        INR     D
        JNZ     SAY2            ;(UP TO PAGE FF)
        MVI     A, 49H
        STA     INK
        MVI     A, 150
        STA     WORDT
        RET
;
; HL -> MAP OF CELL C, B
;
AT:     MOV     A, B
        ADI     WORLD
        MOV     H, A
        MOV     A, C
        ADI     128
        MOV     L, A
        RET
;
; ONE CELL IN DIRECTION A (0 RIGHT, 1 DOWN, 2 LEFT, 3 UP)
;
ONE:    STA     DIR
        DCR     A
        JM      ONER
        JZ      ONED
        DCR     A
        JZ      ONEL
        DCR     B
        RET
ONER:   INR     C
        RET
ONED:   INR     B
        RET
ONEL:   DCR     C
        RET
RND:    PUSH    H               ;BC = RANDOM
        LHLD    SEED
        MOV     B, H
        MOV     C, L
        DW      RAND
        MOV     H, B
        MOV     L, C
        SHLD    SEED
        POP     H
        RET
