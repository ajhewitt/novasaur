; TRACKER: PLAYS MIDI FILES ON THE FOUR VOICES OF THE NOVASAUR
;
;       TRACKER SONG            READS SONG.MID
;       TRACKER                 PLAYS THE SONG THAT COMES WITH IT
;
; SPACE PAUSES, ESC LEAVES.
;
; VIDEO MODE 36: 160 X 240 IN 256 COLORS AT 75 HZ. THE ENVELOPE OF VOICE 3
; ONLY MOVES AT 75 HZ. THE NOTES FALL ONTO THE KEYS OF A PIANO, ONE ROW PER
; FRAME, OR PER TWO FRAMES IF THERE ARE VERY MANY OF THEM (SLOW).
; VSTART DOES THAT, THE WHOLE PICTURE MOVES WITH IT. WHAT STANDS STILL
; IS DRAWN AGAIN: THE FIRST ROW OF THE KEYS, AND THE FIRST ONE BELOW THE BLACK
; KEYS. ALL OTHERS ARE RIGHT ALREADY. IN THE 16 ROWS THAT ARE NOT ON SCREEN THE
; NEXT ROWS OF THE SONG ARE DRAWN.
;
; THREE PARTS SHARE THE TIME OF A FRAME:
;       TICK    ONCE PER FRAME: KEYS, VSTART, AND THE NOTES THAT ARE DUE
;       DRAW    DRAWS THE NEXT ROW, 192 FRAMES BEFORE IT SOUNDS
;       PARSE   READS THE MIDI FILE, AS FAR AHEAD AS THERE IS ROOM
; THE HAL LOADS VSTART WHEN A FRAME BEGINS. SO TICK SETS IT FOR THE NEXT FRAME,
; AND THEN HAS TO DRAW THE FIRST ROW OF THE KEYS BEFORE THE BEAM GETS THERE, 10 MS
; LATER. WHAT TAKES LONG LOOKS FOR A NEW FRAME IN BETWEEN (POLL).
; PARSE WRITES EVENTS OF 4 BYTES INTO A RING: TIME (FRAMES, LOW BYTE), CODE,
; NOTE, LEVEL+INSTRUMENT. DRAW AND STEP READ THEM, EACH WITH ITS OWN POINTER.
;
; TABLES AND THE COPIES OF THE VOICE CODE COME FROM TABLES.JS.
;
VFILL   EQU     55EDH   ;FILL B ROWS, C COLUMNS AT HL WITH A
BLIT    EQU     56EDH   ;COPY B ROWS, C COLUMNS FROM DE TO HL
MUL     EQU     52FDH   ;HL = D * E
REBOOT  EQU     03EDH   ;RESTART IN VIDEO MODE A
CPROM   EQU     01EDH   ;COPY C+1 PAGES OF ROM PAGE E TO PAGE D
IPCSND  EQU     08DDH   ;ANSWER TO PROCESSOR A, WHICH WAITS: ITS BC, DE, HL
GLYPH   EQU     50DDH   ;A = ROW B OF CHARACTER C. 16-31: THE LARGE FONT
MOVVA   EQU     77DDH   ;MOV VIDEO [HL], A
HWSTAT  EQU     51DDH   ;A = HARDWARE STATUS, BITS 0-3: FIRMWARE. STAYS 0 BEFORE V2
VOICE0  EQU     40DDH   ;WAVE A, ATTACK B, DECAY C, SUSTAIN D, RELEASE E
OFF0    EQU     44DDH   ;GATE OFF
;
KSCAN   EQU     0AH     ;IN: KEYS, OUT: AUDIO MODE
RXEN    EQU     0BH     ;SERIAL INPUT ON
WAVE0   EQU     0EH     ;LEVEL, WAVE
VIDL    EQU     28H     ;CONSOLE: FIRST COLUMN,
VIDR    EQU     29H     ;THE ONE AFTER THE LAST,
VIDH    EQU     2AH     ;ROWS ON SCREEN
CONH    EQU     2BH     ;CONSOLE: ROWS LEFT, NEGATIVE
CONY    EQU     2DH     ;CONSOLE: ROW OF VIDEO MEMORY
CONF    EQU     2FH     ;CONSOLE: FONT AND COLOR
VSTART  EQU     30H     ;ROW OF VIDEO MEMORY ABOVE THE FIRST ONE ON SCREEN
VMODE   EQU     31H
FRAME   EQU     3BH     ;-5 TO -1
;
BDOS    EQU     5
FCB     EQU     5CH
;
MODE    EQU     36
TEXT    EQU     62      ;80 X 37, THE ONE AFTER POWER ON
COL     EQU     5       ;FIRST COLUMN ON SCREEN
ROWS    EQU     192     ;ROWS ABOVE THE KEYS = FRAMES FROM THE TOP TO THE KEYS
KEYUP   EQU     32      ;ROWS WITH BLACK KEYS
KEYLOW  EQU     16      ;ROWS BELOW THEM
CHORD   EQU     3       ;NOTES OF A CHANNEL THAT MAKE A CHORD
HOLDOF  EQU     12      ;FRAMES BEFORE A NOTE THAT WAITS GETS A FREE VOICE
LEAD    EQU     14      ;ROWS DRAWN AHEAD AT MOST
;
NOPEV   EQU     40H     ;NOTHING, KEEPS THE TIMES LESS THAN 256 FRAMES APART
ENDEV   EQU     41H
GUARD   EQU     31*8    ;LAST PLACE OF THE TABLE OF TRACKS
HISS    EQU     14
;
; ---------------------------------------------------------------------
; CP/M: READ THE FILE INTO MEMORY, THEN MOVE TO THE KERNEL WITH IT
; ---------------------------------------------------------------------
;
        ORG     100H
        LDA     MOVED
        ORA     A
        JNZ     KERNEL
        LXI     D, HELLO
        CALL    PRINT
        XRA     A               ;VFILL AND BLIT CAME WITH V2, THE SOUND INSTRUCTIONS
        DW      HWSTAT          ;ONLY WORK SINCE THEN
        ANI     0FH
        LXI     D, OLDROM
        JZ      PRINT
        LDA     FCB+1
        CPI     ' '
        JZ      GO              ;NO NAME: OUR OWN SONG
        LXI     H, FCB+9
        MOV     A, M
        CPI     ' '
        JNZ     OPEN
        MVI     M, 'M'
        INX     H
        MVI     M, 'I'
        INX     H
        MVI     M, 'D'
OPEN:   XRA     A
        STA     FCB+32
        LXI     D, FCB
        MVI     C, 15
        CALL    BDOS
        LXI     D, NOFILE
        INR     A
        JZ      PRINT
        LXI     H, SONG
READ:   PUSH    H
        XCHG
        MVI     C, 26           ;WHERE THE NEXT RECORD GOES
        CALL    BDOS
        LXI     D, FCB
        MVI     C, 20
        CALL    BDOS
        POP     H
        ORA     A
        JNZ     READ1           ;END OF FILE
        LXI     D, 128
        DAD     D
        MOV     A, H
        CPI     0DEH
        JNC     READ0
        ANI     3
        ORA     L
        JNZ     READ
        PUSH    H               ;A DOT FOR EVERY KILOBYTE, ABOUT 3 PER SECOND
        MVI     E, '.'
        MVI     C, 2
        CALL    BDOS
        POP     H
        JMP     READ
READ0:  LXI     D, TOOBIG
        JMP     PRINT
READ1:  SHLD    SONGE
        LXI     H, FCB+1        ;THE NAME, FOR SONGS WITHOUT A TITLE
        LXI     D, NAME
        MVI     B, 8
READ2:  MOV     A, M
        STAX    D
        INX     H
        INX     D
        DCR     B
        JNZ     READ2
GO:     LXI     H, SONG         ;DOES IT BEGIN LIKE ONE?
        LXI     D, MTHD
        MVI     B, 8
GO1:    LDAX    D
        CMP     M
        JNZ     GO3
        INX     D
        INX     H
        DCR     B
        JNZ     GO1
        JMP     GO2
GO3:    LXI     D, NOMIDI
        JMP     PRINT
GO2:    MVI     A, 1
        STA     MOVED
        LHLD    SONGE
        MVI     L, MODE         ;H = LAST PAGE
        CALL    3CH             ;MOVE THERE AND BEGIN AGAIN
        JMP     0               ;AND BACK, SEE LEAVE. CP/M LOADS THE CCP AGAIN
PRINT:  MVI     C, 9
        JMP     BDOS
;
MOVED:  DB      0
SONGE:  DW      SONGEN
NAME:   DB      '        ', 0
MTHD:   DB      'M', 'T', 'h', 'd', 0, 0, 0, 6
HELLO:  DB      'TRACKER', 13, 10, '$'
OLDROM: DB      'This needs v2 of the ROM', 13, 10, '$'
NOFILE: DB      'No file', 13, 10, '$'
TOOBIG: DB      13, 10, 'The file is too big', 13, 10, '$'
NOMIDI: DB      13, 10, 'Not a MIDI file', 13, 10, '$'
;
; ---------------------------------------------------------------------
; THE KERNEL PART
; ---------------------------------------------------------------------
;
KERNEL: LXI     SP, 0E500H
        IN      VMODE           ;ESC STARTS US ONCE MORE, IN A TEXT MODE
        CPI     MODE
        JNZ     BACK
        OUT     KSCAN           ;SOUND OFF
        LDA     SONGE+1         ;THE RING TAKES 8K BEHIND THE SONG, OR WHAT IS LEFT
        INR     A
        STA     FBASE
        ADI     32
        CPI     0E3H
        JC      INIT1
        MVI     A, 0E3H
INIT1:  STA     FEND
;
AGAIN:  LXI     SP, 0E500H
        LXI     H, CLEARB       ;CLEAR THE VARIABLES
        LXI     B, CLEARN
INIT2:  MVI     M, 0
        INX     H
        DCX     B
        MOV     A, B
        ORA     C
        JNZ     INIT2
        MVI     A, 2            ;NOTHING MOVES YET
        STA     PAUSED
        MVI     A, 80H          ;ALL VOICES ARE FREE
        STA     VARS+4
        STA     VARS+8
        STA     VARS+12
        CALL    SCREEN
        CALL    OPENMI          ;FIND THE TRACKS
        CALL    TITLE
        LDA     FBASE
        MOV     H, A
        MVI     L, 0
        SHLD    WPTR
        SHLD    DPTR
        SHLD    PPTR
        LXI     H, ROWS         ;WHAT IS ON SCREEN NOW IS TIME 0 TO 191
        SHLD    DT
        MOV     A, L
        STA     DR
        LXI     H, ROWS+8       ;THE SONG BEGINS A LITTLE LATER. LASTE IS 0: THE FIRST EVENT
        SHLD    PT              ;MUST NOT BE MORE THAN 240 FRAMES AWAY, EITHER
        MVI     A, HISS         ;ALL QUIET
        LXI     B, 0F00H
        LXI     D, 15
        DW      VOICE0
        DW      VOICE0+100H
        DW      VOICE0+200H
        DW      VOICE0+300H
;
; READ 8 SECONDS OF THE SONG, OR WHAT CAN BE DONE IN 1.5. IF THAT TAKES MORE
; THAN A QUARTER OF THE TIME THEY PLAY, THE PICTURE HAS TO MOVE SLOWER
;
AHEAD:  CALL    POLL            ;BUT THE KEYS WORK
        LXI     H, WAITF
        IN      FRAME
        CMP     M
        JZ      AHEAD1
        MOV     M, A
        LXI     H, KUP          ;THE KEYBOARD MAY HAVE SENT AN F0 WHEN WE MOVED HERE, AND
        MOV     A, M            ;ITS CODE GOT LOST. IT MUST NOT EAT THE NEXT KEY
        ORA     A
        JZ      AHEAD0
        DCR     M
AHEAD0: LXI     H, WAITN
        INR     M
        MOV     A, M
        CPI     112
        JNC     AHEAD2
AHEAD1: CALL    PARSE
        LHLD    PT
        LXI     D, 0-ROWS-608
        DAD     D
        JNC     AHEAD
AHEAD2: LHLD    PT              ;FRAMES READ / 4 - FRAMES IT TOOK
        LXI     D, 0-ROWS-8
        DAD     D
        MOV     A, H
        RRC
        RRC
        ANI     0C0H
        MOV     B, A
        MOV     A, L
        RRC
        RRC
        ANI     3FH
        ORA     B
        LXI     H, WAITN
        SUB     M
        JNC     AHEAD3
        MVI     A, 1            ;THE ROWS ON SCREEN ARE 384 FRAMES NOW: TIME
        STA     SLOW            ;BEGINS EARLIER
        LXI     H, 0-ROWS
        SHLD    T
AHEAD3: MVI     A, 3            ;VOICE 0 TO 3
        OUT     KSCAN
;
; ---------------------------------------------------------------------
; MAIN LOOP
; ---------------------------------------------------------------------
;
; WHAT IS LEFT OF THE FRAME: NEXT ROWS, KEYS THAT CHANGE THEIR COLOR, AND THEN
; THE MIDI FILE
;
MAIN:   LXI     H, LASTF
        IN      FRAME
        CMP     M
        CNZ     TICK
SPARE:  LDA     DR
        LXI     H, TR
        SUB     M
        CPI     ROWS+LEAD
        JC      DRAW
SPARE1: LDA     KQR
        LXI     H, KQW
        CMP     M
        JNZ     KEYCOL
        CALL    PARSE
        JMP     MAIN
;
; IN BETWEEN: HAS A NEW FRAME BEGUN? ONLY A CHANGES
;
POLL:   PUSH    H
        LXI     H, LASTF
        IN      FRAME
        CMP     M
        JZ      POLL1
        PUSH    D
        PUSH    B
        CALL    TICK
        POP     B
        POP     D
POLL1:  POP     H
        RET
;
; A NEW FRAME. HL: LASTF, A: FRAME
;
TICK:   MOV     B, A
        SUB     M
        MOV     M, B
        DCR     A
        JNZ     TICK4
TICK1:  LDA     PAUSED
        ORA     A
        JNZ     TICKP
        LDA     DR              ;IS THE ROW THAT COMES INTO VIEW READY?
        LXI     H, TR
        SUB     M
        CPI     ROWS+1
        JC      LATE            ;NO: THE SONG HAS TO WAIT
        CALL    STEP
TICK2:  IN      KSCAN
        ORA     A
        RZ
        JMP     KEYS
LATE:   LXI     H, STALLS
        INR     M
        JMP     TICK2
;
TICKP:  ANI     2               ;THE SONG BEGINS WHEN ENOUGH ROWS ARE READY,
        JZ      TICK2
        LDA     DR
        CPI     ROWS+LEAD
        JC      TICK2
        LXI     H, PAUSED       ;UNLESS SOMEONE HIT SPACE ALREADY
        MOV     A, M
        ANI     1
        MOV     M, A
        CALL    SETVS
        JMP     TICK2
;
TICK4:  JP      TICK5           ;THE COUNTER STARTED OVER
        ADI     5
        JZ      TICK1
TICK5:  STA     FRAMES          ;SO MANY FRAMES WERE MISSED
TICK6:  CALL    TICK1
        LXI     H, FRAMES
        DCR     M
        JNZ     TICK6
        JMP     TICK1
;
; ---------------------------------------------------------------------
; STEP: THE NEXT FRAME. TIME t IS IN ROW -t OF VIDEO MEMORY, OR -t/2
; ---------------------------------------------------------------------
;
STEP:   LHLD    T
        INX     H
        SHLD    T
        LDA     SLOW
        ANA     L
        JNZ     STEPV           ;IT WILL MOVE WITH THE NEXT FRAME
        LXI     H, TR
        INR     M
        XRA     A               ;FIRST ROW OF THE KEYS = -(TR-1)
        SUB     M
        INR     A
        STA     KROW
        MOV     H, A
        MVI     L, COL
        LXI     D, KUPPER+COL
        LXI     B, 1<<8|160
        DW      BLIT
        MOV     A, H
        ADI     KEYUP-1
        MOV     H, A
        LXI     D, KLOWER+COL
        LXI     B, 1<<8|160
        DW      BLIT
        LDA     SLOW
        ORA     A
        JNZ     STEP1           ;THE PICTURE STAYS FOR TWO FRAMES
STEPV:  LDA     KROW
        ADI     255-ROWS-1      ;FOR THE NEXT FRAME
        OUT     VSTART
STEP1:  LXI     H, CUT          ;A DRUM CHANGES ITS WAVE, OR IT ENDS
        MOV     A, M
        ORA     A
        JZ      PLAY
        DCR     M
        JNZ     PLAY
        INX     H
        MOV     A, M
        CPI     80H
        MVI     A, HISS
        JZ      STEP2
        IN      WAVE0
        ANI     0F0H
        ORA     M
STEP2:  OUT     WAVE0
;
; THE EVENTS OF THIS FRAME. WHAT DOES NOT FIT INTO IT IS LEFT FOR THE NEXT ONE
;
PLAY:   LDA     T+1
        ORA     A
        RM                      ;BEFORE THE START
        JMP     PLAY0
PLAYN:  LXI     H, LASTF
        IN      FRAME
        CMP     M
        RNZ
PLAY0:  LHLD    PPTR
        LDA     WPTR
        CMP     L
        JNZ     PLAY1
        LDA     WPTR+1
        CMP     H
        RZ
PLAY1:  LDA     T               ;THE NEXT ONE IS NEVER MORE THAN 240 FRAMES AWAY
        SUB     M
        CPI     16
        RNC
        INR     L
        MOV     D, M            ;CODE
        INR     L
        MOV     B, M            ;NOTE
        INR     L
        MOV     C, M            ;LEVEL, INSTRUMENT
        INX     H
        LDA     FEND
        CMP     H
        JNZ     PLAY2
        LDA     FBASE
        MOV     H, A
PLAY2:  SHLD    PPTR
        MOV     A, D
        ADD     A
        JC      PLAYON
        JZ      PLAYN
        CPI     2
        JZ      STOP1
        CPI     4
        JZ      STOP2
        CPI     6
        JZ      STOP3
        CPI     ENDEV<<1
        JNZ     PLAYN
        JMP     AGAIN
PLAYON: JZ      DRUM
        CPI     2
        JZ      NOTE1
        CPI     4
        JZ      NOTE2
        CPI     6
        JZ      NOTE3
        JMP     PLAYN
;
; VSTART FOR THE NEXT FRAME, WHEN THE PICTURE STOPS OR BEGINS TO MOVE
;
SETVS:  LDA     PAUSED
        ORA     A
        JNZ     SETVS1
        LDA     SLOW
        ORA     A
        JZ      STEPV1
        LDA     T
        RRC
        JC      STEPV1
SETVS1: LDA     KROW
        ADI     255-ROWS
        OUT     VSTART
        RET
STEPV1: LDA     KROW
        ADI     255-ROWS-1
        OUT     VSTART
        RET
;
; DRUMS ON VOICE 0: NOISE, OR WAVE 0 AT THE FREQUENCY OF THE PICTURE
;
DRUM:   MOV     A, B
        ADD     A
        ADD     A
        ADD     A
        ADI     DRUMS&0FFH
        MOV     L, A
        MVI     H, DRUMS>>8
        MOV     B, M            ;WAVE
        INR     L
        MOV     E, M            ;RELEASE
        INR     L
        MOV     D, M            ;AFTER SO MANY FRAMES
        INR     L
        MOV     A, M            ;IT HAS THIS WAVE, OR IT ENDS (80H)
        PUSH    H
        MOV     H, A
        MOV     L, D
        SHLD    CUT
        POP     H
        INR     L
        MOV     A, C
        ANI     0F0H
        ADI     30H             ;NOISE IS SOFTER THAN A NOTE OF THE SAME LEVEL
        JNC     DRUM1
        MVI     A, 0F0H
DRUM1:  ORA     M
        MVI     H, SCALE>>8     ;LEVEL OF THIS DRUM
        MOV     L, A
        MOV     A, M
        ADD     A
        ADD     A
        ADD     A
        ADD     A
        MOV     C, A
        MOV     A, B
        MVI     D, 0
        DW      VOICE0
        DW      OFF0
        ORA     C
        OUT     WAVE0
        JMP     PLAYN
;
; A KEY GETS COLOR A, 0 = ITS OWN. NOTE B
;
KEYQ:   MOV     C, A
        LXI     H, KQW
        MOV     A, M
        ADI     2
        ANI     1FH
        MOV     E, M
        MOV     M, A
        MVI     D, 0
        LXI     H, KQ
        DAD     D
        MOV     M, B
        INX     H
        MOV     M, C
        JMP     PLAYN
;
;VOICES
;
; ---------------------------------------------------------------------
; KEYCOL: DRAW ONE KEY IN ITS NEW COLOR
; ---------------------------------------------------------------------
;
KEYCOL: LXI     H, KQR
        MOV     E, M
        MOV     A, E
        ADI     2
        ANI     1FH
        MOV     M, A
        MVI     D, 0
        LXI     H, KQ
        DAD     D
        MOV     E, M            ;NOTE
        INX     H
        MOV     B, M            ;COLOR
        MVI     D, NX>>8
        LDAX    D
        MOV     L, A            ;COLUMN
        MOV     A, E
        ADI     128
        MOV     E, A
        LDAX    D               ;KIND OF KEY: 0 BLACK, 2 OR 3 WIDTH OF THE UPPER PART
        ORA     A
        JZ      KEYBLK
        MOV     C, A
        MOV     A, B
        ORA     A
        JNZ     KEYC1
        MVI     A, 0FFH
KEYC1:  MOV     B, A
        MOV     E, L
        MVI     H, KUPPER>>8    ;THE ROWS THAT ARE COPIED
        MOV     D, C
KEYC2:  MOV     M, B
        INR     L
        DCR     D
        JNZ     KEYC2
        MOV     L, E
        MVI     H, KLOWER>>8
        MOV     M, B
        INR     L
        MOV     M, B
        INR     L
        MOV     M, B
        MOV     L, E
        LDA     KROW            ;AND THOSE ON SCREEN
        MOV     H, A
        MOV     A, B
        MVI     B, KEYUP
        DW      VFILL
        MOV     L, E
        MOV     E, A
        MOV     A, H
        ADI     KEYUP
        MOV     H, A
        MOV     A, E
        LXI     B, KEYLOW<<8|3
        DW      VFILL
        JMP     MAIN
KEYBLK: MOV     A, B
        MOV     C, B
        ORA     A
        JNZ     KEYB1
        LXI     B, BLACK1<<8|BLACK2
KEYB1:  MVI     H, KUPPER>>8
        MOV     M, B
        INR     L
        MOV     M, C
        DCR     L
        MOV     E, C
        LDA     KROW
        MOV     H, A
        MOV     A, B
        LXI     B, KEYUP<<8|1
        DW      VFILL
        MOV     A, E
        MVI     C, 1
        DW      VFILL
        JMP     MAIN
;
; ---------------------------------------------------------------------
; DRAW: THE ROW OF TIME DT. NOTES END BEFORE IT, NEW ONES BEGIN AFTER IT, SO
; THERE IS ALWAYS A GAP
; ---------------------------------------------------------------------
;
DRAW:   LHLD    DT
        XCHG
        LHLD    PT              ;ALL FRAMES OF THIS ROW HAVE TO BE KNOWN
        MOV     A, H
        SUB     D
        CPI     2
        JNC     DRAWK           ;MORE THAN 256 FRAMES AHEAD
        LDA     SLOW
        CMA
        ADD     L
        MOV     L, A
        JC      DRAW0
        DCR     H
DRAW0:  MOV     A, L            ;PT - 1 - SLOW - DT
        SUB     E
        MOV     A, H
        SBB     D
        JM      SPARE1          ;NOT KNOWN YET
DRAWK:  LHLD    DPTR
DRAW1:  LDA     WPTR
        CMP     L
        JNZ     DRAW2
        LDA     WPTR+1
        CMP     H
        JZ      DRAW5
DRAW2:  MOV     A, E
        CMP     M
        JNZ     DRAW5
        INR     L
        MOV     D, M            ;CODE
        INR     L
        MOV     C, M            ;NOTE
        INR     L
        INX     H
        LDA     FEND
        CMP     H
        JNZ     DRAW3
        LDA     FBASE
        MOV     H, A
DRAW3:  MOV     A, D
        ORA     A
        JM      DRAWON
        CPI     NOPEV
        JNC     DRAW1
        PUSH    H               ;A NOTE ENDS: THE LANE COMES BACK
        MVI     H, NX>>8
        MOV     L, C
        MOV     L, M
        MVI     H, LANES>>8
        MOV     B, M
        INR     L
        MOV     C, M
        MVI     H, ROW0>>8
        MOV     M, C
        DCR     L
        MOV     M, B
        LXI     B, LINE1<<8|LINE2
        INR     H
        MOV     M, B
        INR     L
        MOV     M, B
        INR     H
        MOV     M, C
        DCR     L
        MOV     M, C
        POP     H
        JMP     DRAWN
DRAWON: ANI     7FH
        JZ      DRAWDR
        PUSH    H               ;A NEW NOTE: REMEMBER IT
        LXI     H, NEWN
        MOV     B, M
        INR     M
        MOV     A, B
        CPI     8
        JNC     DRAW4
        ADD     B
        ADI     (NEWN+1)&0FFH
        MOV     L, A
        MOV     M, C
        INR     L
        MOV     M, D
DRAW4:  POP     H
        JMP     DRAWN
DRAWDR: PUSH    H               ;A DRUM: A LINE ACROSS THE SCREEN
        MVI     H, DRLINE>>8
        MOV     A, C
        ADI     DRLINE&0FFH
        MOV     L, A
        MOV     B, M
        LXI     H, LINE
        MOV     A, M
        ORA     B
        MOV     M, A
        POP     H
        JMP     DRAWN
;
DRAWN:  CALL    POLL
        JMP     DRAW1
DRAW5:  LDA     SLOW            ;TWO FRAMES IN ONE ROW?
        ORA     A
        JZ      DRAW9
        ANA     E
        JNZ     DRAW9
        INR     E
        JMP     DRAW1
DRAW9:  SHLD    DPTR
        MVI     D, ROW0>>8
        LXI     H, LINE
        MOV     A, M
        ORA     A
        JZ      DRAW6
        MVI     M, 0            ;A DRUM: 1, 2, OR BOTH
        INR     D
        DCR     A
        JZ      DRAW6
        INR     D
DRAW6:  LXI     H, DR
        XRA     A
        SUB     M
        INR     M
        MOV     H, A
        MVI     L, COL
        MOV     E, L
        LXI     B, 1<<8|160
        DW      BLIT
        LXI     H, NEWN
        MOV     A, M
        ORA     A
        JZ      DRAW8
        CALL    POLL
        MOV     A, M
        MVI     M, 0
        CPI     8
        JC      DRAW7
        MVI     A, 8
DRAW7:  INX     H
        MOV     E, M            ;NOTE
        INX     H
        PUSH    H
        PUSH    PSW
        MOV     A, M            ;CODE: COLOR
        ADD     A
        ADI     COLORS&0FFH
        MOV     L, A
        MVI     H, COLORS>>8
        MOV     B, M
        INX     H
        MOV     C, M
        MVI     D, NX>>8
        LDAX    D
        MOV     L, A
        MVI     H, ROW0>>8
        MOV     M, B
        INR     L
        MOV     M, C
        INR     H
        MOV     M, C
        DCR     L
        MOV     M, B
        INR     H
        MOV     M, B
        INR     L
        MOV     M, C
        POP     PSW
        POP     H
        DCR     A
        JNZ     DRAW7
DRAW8:  LHLD    DT
        LDA     SLOW
        INR     A
        ADD     L
        MOV     L, A
        JNC     DRAW10
        INR     H
DRAW10: SHLD    DT
        JMP     MAIN
;
; ---------------------------------------------------------------------
; PARSE: READ THE MIDI FILE UNTIL THE NEXT FRAME BEGINS. THE TRACKS ARE SORTED
; BY THE TIME OF THEIR NEXT EVENT
; A TRACK: TIME (TICKS, 16 BITS), 16384 TICKS MORE, RUNNING STATUS, POINTER
; ---------------------------------------------------------------------
;
PARSE:  LHLD    WPTR            ;IS THERE A PAGE OF ROOM?
        LDA     FEND
        INR     H
        CMP     H
        JNZ     PARSE1
        LDA     FBASE
        MOV     H, A
PARSE1: LDA     PPTR+1
        CMP     H
        RZ
        LDA     LASTF           ;NOT THE PORT: A FRAME MAY HAVE BEGUN JUST NOW
        STA     PFRAME
PARSE2: LDA     ORDER
        MOV     L, A
        MVI     H, TRACKS>>8
        LDA     NOW
        SUB     M
        INR     L
        LDA     NOW+1
        SBB     M
        JP      EVENT
;
        LXI     H, NOWF         ;NOTHING MORE IN THIS FRAME
        LDA     TPF
        ADD     M
        MOV     M, A
        INX     H
        LDA     TPF+1
        ADC     M
        MOV     M, A
        INX     H
        LDA     TPF+2
        ADC     M
        MOV     M, A
        ADI     7FH
        STA     TRACKS+GUARD+1
        LDA     ORDER
        CPI     GUARD
        JZ      PEND            ;ALL TRACKS HAVE ENDED
NEXTFR: LHLD    PT
        INX     H
        SHLD    PT
        LDA     RTIME
        CMP     L
        CZ      RESUME
        LDA     LASTE
        MOV     B, A
        MOV     A, L
        SUB     B
        CPI     240
        MVI     B, NOPEV
        CNC     EMIT
MORE:   LXI     H, PFRAME
        IN      FRAME
        CMP     M
        JZ      PARSE2
        RET
;
; EVENT B, NOTE C, LEVEL+INSTRUMENT D
;
EMIT:   LHLD    WPTR
        LDA     PT
        STA     LASTE
        MOV     M, A
        INR     L
        MOV     M, B
        INR     L
        MOV     M, C
        INR     L
        MOV     M, D
        INX     H
        SHLD    WPTR
        MOV     A, L
        ORA     A
        RNZ
        LDA     FEND            ;A NEW PAGE
        CMP     H
        RNZ
        LDA     FBASE
        STA     WPTR+1
        RET
;
PEND:   LXI     H, TAIL         ;THE LAST NOTES FALL DOWN AND FADE
        INR     M
        MOV     A, M
        CPI     220
        JNZ     NEXTFR
        MVI     B, ENDEV
        CALL    EMIT
        JMP     NEXTFR
;
EVENT:  INR     L
        MOV     A, M
        ORA     A
        JNZ     WAITON
        INR     L
        INR     L
        MOV     E, M
        INR     L
        MOV     D, M
        DCR     L
        DCR     L
        XCHG                    ;HL: DATA, DE: RUNNING STATUS
EVENT1: MOV     A, M
        ORA     A
        JP      EVRUN           ;NO STATUS: THE SAME AS BEFORE
        INX     H
        CPI     0F0H
        JNC     META
        STAX    D
        JMP     EV1
EVRUN:  LDAX    D
EV1:    MOV     B, A
        ANI     0FH
        MOV     C, A            ;CHANNEL
        MOV     A, B
        ANI     0F0H
        CPI     90H
        JZ      NOTEON
        CPI     80H
        JZ      NOTEOF
        CPI     0B0H
        JZ      CONTRL
        CPI     0C0H
        JZ      PROGRM
        INX     H
        CPI     0D0H
        JZ      NEXT
        INX     H
;
; HL: DATA AFTER THE EVENT. WHEN IS THE NEXT ONE?
;
NEXT:   MOV     A, M
        INX     H
        ORA     A
        JM      NEXTL           ;MORE THAN 7 BITS
        JNZ     NEXT0
        LDA     PFRAME          ;AT THE SAME TIME: NO NEED TO LOOK AT THE OTHERS,
        MOV     C, A            ;AS LONG AS THIS FRAME LASTS
        IN      FRAME
        SUB     C
        MVI     A, 0
        JNZ     NEXT0
        LDA     ORDER
        ADI     3
        MOV     E, A
        MVI     D, TRACKS>>8
        JMP     EVENT1
NEXT0:  MOV     C, A
        MVI     B, 0
NEXT1:  XCHG
        LDA     ORDER
        MOV     L, A
        MVI     H, TRACKS>>8
        MOV     A, M
        ADD     C
        MOV     M, A
        MOV     C, A
        INR     L
        MOV     A, M
        ADC     B
        MOV     M, A
        MOV     B, A
        INR     L
        INR     L
        INR     L
        MOV     M, E
        INR     L
        MOV     M, D
        LXI     H, MORE
        PUSH    H
;
; THE FIRST TRACK HAS TIME BC NOW. MOVE IT BEHIND THOSE THAT COME EARLIER. THE
; LAST ONE IN THE LIST IS THE GUARD: ITS TIME NEVER COMES
;
SORT:   LXI     H, ORDER+1
SORT0:  MVI     D, TRACKS>>8
        MOV     E, M
        LDAX    D
        SUB     C
        INR     E
        LDAX    D
        SBB     B
        RP                      ;STILL THE FIRST
        DCR     E
        DCX     H
        MOV     A, M
        STA     COUNT
SORT1:  MOV     M, E            ;THE OTHER ONE MOVES UP
        INX     H
        INX     H
        MOV     E, M
        LDAX    D
        SUB     C
        INR     E
        LDAX    D
        SBB     B
        JP      SORT2
        DCR     E
        DCX     H
        MOV     M, E
        INX     H
        INX     H
        MOV     E, M
        LDAX    D
        SUB     C
        INR     E
        LDAX    D
        SBB     B
        JP      SORT2
        DCR     E
        DCX     H
        JMP     SORT1
SORT2:  DCX     H
        LDA     COUNT
        MOV     M, A
        RET
;
NEXTL:  ANI     7FH             ;14 BITS, WHAT GOES BEYOND THAT COUNTS 16384S
        MOV     B, A
        MVI     D, 0
NEXTL1: MOV     A, M
        INX     H
        ORA     A
        JP      NEXTL2
        ANI     7FH
        MOV     D, B
        MOV     B, A
        JMP     NEXTL1
NEXTL2: MOV     C, A            ;BC = B * 128 + C
        MOV     A, B
        RRC
        MOV     B, A
        ANI     80H
        ORA     C
        MOV     C, A
        MOV     A, B
        ANI     7FH
        MOV     B, A
        LDA     ORDER
        ADI     2
        PUSH    H
        MOV     L, A
        MVI     H, TRACKS>>8
        MOV     M, D
        POP     H
        JMP     NEXT1
;
WAITON: DCR     M               ;16384 TICKS MORE
        DCR     L
        MOV     A, M
        ADI     40H
        MOV     M, A
        MOV     B, A
        DCR     L
        MOV     C, M
        CALL    SORT
        JMP     MORE
;
; TEMPO, END OF TRACK, EVERYTHING ELSE IS LEFT OUT
;
META:   CPI     0FFH
        MVI     B, 0
        JNZ     META1           ;SYSTEM EXCLUSIVE: ONLY A LENGTH
        MOV     B, M
        INX     H
META1:  CALL    VARLEN          ;DE = LENGTH
        MOV     A, B
        CPI     51H
        JZ      TEMPO
        CPI     2FH
        JZ      TRKEND
        DAD     D
        JMP     NEXT
;
TRKEND: LXI     H, ORDER
TRKEN1: INX     H
        MOV     A, M
        DCX     H
        MOV     M, A
        INX     H
        CPI     GUARD
        JNZ     TRKEN1
        JMP     MORE
;
VARLEN: LXI     D, 0
VARLE1: MOV     A, E            ;DE = DE * 128
        RRC
        MOV     C, A
        ANI     7FH
        MOV     D, A
        MOV     A, C
        ANI     80H
        MOV     E, A
        MOV     A, M
        ANI     7FH
        ORA     E
        MOV     E, A
        MOV     A, M
        INX     H
        ORA     A
        JM      VARLE1
        RET
;
; TICKS PER FRAME * 256 = DIVISION * 13343 US / (US PER QUARTER / 256)
;
TEMPO:  MOV     B, M
        INX     H
        MOV     C, M
        INX     H
        INX     H
        PUSH    H
        CALL    SETTPF
        POP     H
        JMP     NEXT
;
SETTPF: XRA     A
        STA     TPF+2
        LHLD    PPQF+2          ;THE UPPER HALF FIRST
        MOV     A, L
        SUB     C
        MOV     A, H
        SBB     B
        JC      SETTP1
        XCHG
        LXI     H, 0
        CALL    DIV
        MOV     A, E
        STA     TPF+2
SETTP1: XCHG
        LHLD    PPQF
        XCHG
        CALL    DIV
        XCHG
        SHLD    TPF
        RET
;
DIV:    CALL    POLL            ;DE = HL:DE / BC, HL = REST. 3 MS FOR 8 BITS
        CALL    DIV8
        CALL    POLL
DIV8:   MVI     A, 8
DIV1:   STA     COUNT
        XCHG
        DAD     H
        XCHG
        MOV     A, L
        RAL
        MOV     L, A
        MOV     A, H
        RAL
        MOV     H, A
        JC      DIV2
        MOV     A, L
        SUB     C
        MOV     A, H
        SBB     B
        JC      DIV3
DIV2:   MOV     A, L
        SUB     C
        MOV     L, A
        MOV     A, H
        SBB     B
        MOV     H, A
        INX     D
DIV3:   LDA     COUNT
        DCR     A
        JNZ     DIV1
        RET
;
; CHANNEL C: VOLUME, EXPRESSION, PEDAL
;
CONTRL: MOV     B, M
        INX     H
        MOV     E, M
        INX     H
        PUSH    H
        CALL    CHANNL
        MOV     A, B
        CPI     64
        JZ      PEDAL
        CPI     7
        JZ      VOLUME
        CPI     11
        JZ      EXPRES
        CPI     120
        JZ      ALLOFF
        CPI     123
        JZ      ALLOFF
CONTR1: POP     H
        JMP     NEXT
;
CHANNL: MOV     A, C            ;HL: CHANNEL C
        ADD     A
        ADD     A
        ADI     CHANS&0FFH
        MOV     L, A
        MVI     H, CHANS>>8
        RET
;
VOLUME: INR     L
        MOV     A, M
        ANI     0FH
        MOV     D, A
        MOV     A, E
        ADD     A
        ANI     0F0H
        JMP     VOLUM1
EXPRES: INR     L
        MOV     A, M
        ANI     0F0H
        MOV     D, A
        MOV     A, E
        RRC
        RRC
        RRC
        ANI     0FH
VOLUM1: ORA     D
        MOV     M, A
        INR     L
        MOV     E, A            ;PRODUCT OF BOTH, 0 TO 15
        MVI     D, SCALE>>8
        LDAX    D
        ADD     A
        ADD     A
        ADD     A
        ADD     A
        MOV     M, A
        JMP     CONTR1
;
PEDAL:  INR     L
        INR     L
        INR     L
        MOV     A, M
        ANI     0FH
        MOV     D, A
        MOV     A, E
        ANI     40H
        ORA     D
        MOV     M, A
        ANI     40H
        JNZ     CONTR1
        MVI     L, 2            ;RELEASED: SO ARE THE NOTES IT HELD
PEDAL1: INR     L
        INR     L
        INR     L
        INR     L
        MOV     A, L
        CPI     18
        JNC     CONTR1
        MVI     H, VARS>>8
        MOV     A, M
        ORA     A
        JP      PEDAL1
        DCR     L
        MOV     A, M
        INR     L
        CMP     C
        JNZ     PEDAL1
        PUSH    H
        DCR     L
        DCR     L
        CALL    FREE
        CALL    FREED
        POP     H
        JMP     PEDAL1
;
ALLOFF: XRA     A
        STA     NWAIT
        MOV     L, C
        MVI     H, POLY>>8
        MOV     A, M
        MVI     M, 0
        CPI     CHORD
        JC      ALLOF0
        MOV     A, C
        ADI     RANK&0FFH
        MOV     L, A
        MOV     A, M
        SUI     8
        MOV     M, A
ALLOF0: MVI     L, 1
ALLOF1: INR     L
        INR     L
        INR     L
        INR     L
        MOV     A, L
        CPI     17
        JNC     CONTR1
        MVI     H, VARS>>8
        MOV     A, M
        CMP     C
        JNZ     ALLOF1
        PUSH    H
        DCR     L
        MOV     A, M
        ORA     A
        CP      FREE
        POP     H
        JMP     ALLOF1
;
PROGRM: MOV     E, M
        INX     H
        PUSH    H
        CALL    CHANNL
        MVI     D, PROGS>>8
        LDAX    D
        MOV     M, A
        ADI     RANKS&0FFH      ;WHO GIVES WAY FIRST
        MOV     L, A
        MVI     H, RANKS>>8
        MOV     E, M
        MVI     H, RANK>>8
        MOV     L, C
        MOV     A, M
        CPI     CHORD
        MOV     A, E
        JC      PROGR1
        ADI     8
PROGR1: MOV     E, A
        MOV     A, C
        ADI     RANK&0FFH
        MOV     L, A
        MOV     M, E
        POP     H
        JMP     NEXT
;
; A VOICE: NOTE (+80H = FREE), CHANNEL, WHEN IT STARTED, UPPER HALF FIRST (+80H = ONLY
; THE PEDAL HOLDS IT)
; HL: VOICE THAT ENDS. ITS EVENT, AND TO THE END OF THE LINE
;
FREE:   PUSH    B
        MOV     A, M
        MOV     C, A
        ORI     80H
        MOV     M, A
        INR     L
        INR     L
        MVI     M, 0
        MOV     A, L
        RRC
        RRC
        ANI     3
        MOV     B, A
        CALL    EMIT
        POP     B
        RET
;
; NOTE OFF, CHANNEL C
;
NOTEOF: MOV     B, M
        INX     H
        INX     H
NOTEO1: MOV     A, C
        CPI     9
        JZ      NEXT            ;DRUMS END BY THEMSELVES
        PUSH    H
        MOV     L, C            ;ONE NOTE LESS ON THIS CHANNEL
        MVI     H, POLY>>8
        MOV     A, M
        ORA     A
        JZ      NOTEO0
        DCR     M
        CPI     CHORD
        JNZ     NOTEO0
        MOV     A, C            ;NO CHORD ANY MORE
        ADI     RANK&0FFH
        MOV     L, A
        MOV     A, M
        SUI     8
        MOV     M, A
NOTEO0: LDA     NWAIT
        ORA     A
        CNZ     UNWAIT
        LXI     H, VARS+4
        MVI     D, 3
        MVI     E, 0            ;DOES ANYONE PLAY THIS NOTE?
NOTEO2: MOV     A, M
        CMP     B
        JNZ     NOTEO3
        INR     E
        INR     L
        MOV     A, M
        DCR     L
        CMP     C
        JZ      NOTEO4
NOTEO3: INR     L
        INR     L
        INR     L
        INR     L
        DCR     D
        JNZ     NOTEO2
        MOV     A, E
        ORA     A
        JNZ     NOTEO5
        MOV     C, B            ;IT HAD NO VOICE
        MVI     B, 4
        CALL    EMIT
NOTEO5: POP     H
        JMP     NEXT
NOTEO4: XCHG                    ;DE: VOICE
        CALL    CHANNL
        INR     L
        INR     L
        INR     L
        MOV     A, M            ;PEDAL DOWN?
        XCHG
        ANI     40H
        JNZ     NOTEO6
        CALL    FREE
        CALL    FREED
        POP     H
        JMP     NEXT
NOTEO6: INR     L
        INR     L
        MOV     A, M
        ORI     80H
        MOV     M, A
        POP     H
        JMP     NEXT
;
; NOTE ON, CHANNEL C
;
NOTEON: MOV     B, M
        INX     H
        MOV     A, M
        INX     H
        ORA     A
        JZ      NOTEO1          ;VELOCITY 0 = OFF
        PUSH    H
        RRC
        RRC
        RRC
        ANI     0FH
        MOV     D, A
        CALL    CHANNL
        MOV     E, M            ;INSTRUMENT
        INR     L
        INR     L
        MOV     A, M            ;VOLUME * EXPRESSION
        ORA     D
        INR     L
        MOV     D, M            ;PEDAL, VOICE OF THE LAST NOTE
        SHLD    CHANP
        MOV     L, A
        MVI     H, LEVELS>>8
        MOV     A, M
        ORA     E
        STA     PARAM
        MOV     A, C
        CPI     9
        JZ      DRUMON
        MOV     A, E
        CPI     15
        JZ      NOTEX           ;SOUND EFFECTS: NO
        MOV     L, C            ;ONE NOTE MORE ON THIS CHANNEL
        MVI     H, POLY>>8
        INR     M
        MOV     A, M
        CPI     CHORD
        JNZ     NOTEO7
        MOV     A, C            ;CHORDS GIVE WAY BEFORE ALL OTHERS
        ADI     RANK&0FFH
        MOV     L, A
        MOV     A, M
        ADI     8
        MOV     M, A
NOTEO7: MOV     A, D
        ANI     0FH
        MOV     L, A
        LXI     D, VARS+4       ;DOES THIS NOTE SOUND ALREADY?
        LDAX    D
        CMP     B
        JZ      UNISON
        MVI     E, 8
        LDAX    D
        CMP     B
        JZ      UNISON
        MVI     E, 12
        LDAX    D
        CMP     B
        JZ      UNISON
        MOV     E, L            ;A MELODY STAYS ON ITS VOICE WHILE THAT ONE IS FREE
        LDAX    D
        ORA     A
        JP      REGIST
        ANI     7FH
        SUB     B
        JP      NEAR
        CMA
        INR     A
NEAR:   CPI     10
        JC      TAKE
REGIST: MVI     E, 12
        MOV     A, B            ;OTHERWISE VOICE 2 IS FOR THE BASS, 1 FOR HIGH NOTES,
        CPI     64              ;3 FOR WHAT IS IN BETWEEN
        JNC     HIGH
        CPI     52
        JC      LOW
        LDA     VARS+12
        ORA     A
        JM      TAKE
        LDA     VARS+4
        ORA     A
        JM      TAKE4
        LDA     VARS+8
        ORA     A
        JM      TAKE8
        JMP     BUSY
HIGH:   LDA     VARS+4
        ORA     A
        JM      TAKE4
        LDA     VARS+12
        ORA     A
        JM      TAKE
        LDA     VARS+8
        ORA     A
        JM      TAKE8
        JMP     BUSY
LOW:    LDA     VARS+8
        ORA     A
        JM      TAKE8
        LDA     VARS+12
        ORA     A
        JM      TAKE
        LDA     VARS+4
        ORA     A
        JM      TAKE4
;
BUSY:   CALL    POLL            ;THIS TAKES A WHILE
        MVI     E, 4            ;ONE THAT ONLY THE PEDAL HOLDS?
        LDA     VARS+6
        ORA     A
        JM      TAKE1
        MVI     E, 12
        LDA     VARS+14
        ORA     A
        JM      TAKE1
        MVI     E, 8
        LDA     VARS+10
        ORA     A
        JM      TAKE1
;
; WHICH VOICE PLAYS WHAT MATTERS LEAST? IF THERE ARE SEVERAL, THE LOWEST NOTE
;
        MVI     H, RANK>>8
        LDA     VARS+5
        ADI     RANK&0FFH
        MOV     L, A
        MOV     D, M            ;1
        LDA     VARS+9
        ADI     RANK&0FFH
        MOV     L, A
        MOV     E, M            ;2
        LDA     VARS+13
        ADI     RANK&0FFH
        MOV     L, A
        MOV     A, M            ;3
        CMP     D
        JNZ     BUSY1
        CMP     E
        JNZ     BUSY1
        MOV     D, A            ;ALL THREE THE SAME
        MOV     A, C
        ADI     RANK&0FFH
        MOV     L, A
        MOV     A, M
        CMP     D
        JZ      MIDDLE
        JNC     SHOWN
        CALL    LOW12
        LDA     VARS+12
        CMP     L
        JC      BUSY5
        JMP     BUSY6
BUSY1:  CMP     D
        JC      BUSY2
        JZ      BUSY3
        CMP     E
        JC      BUSY8           ;2 IS THE HIGHEST
        MOV     H, A
        JNZ     BUSY5           ;3 IS
        LDA     VARS+8          ;2 AND 3
        MOV     L, A
        LDA     VARS+12
        CMP     L
        JC      BUSY5
        JMP     BUSY8
BUSY2:  MOV     A, D            ;1 IS HIGHER THAN 3
        CMP     E
        JC      BUSY8
        JNZ     BUSY7
        CALL    LOW12           ;1 AND 2
        MOV     H, D
        JMP     BUSY6
BUSY3:  CMP     E               ;1 AND 3
        JC      BUSY8
        LDA     VARS+4
        MOV     L, A
        LDA     VARS+12
        CMP     L
        JNC     BUSY7
BUSY5:  MVI     A, 12
        JMP     BUSY9
BUSY7:  MVI     A, 4
        JMP     BUSY9
BUSY8:  MVI     A, 8
        JMP     BUSY9
BUSY6:  LDA     LOWV
BUSY9:  STA     LOWV            ;THIS ONE. NOW WE
        ADI     1
        MOV     L, A
        MVI     H, VARS>>8
        MOV     A, M
        ADI     RANK&0FFH
        MOV     L, A
        MVI     H, RANK>>8
        MOV     D, M
        MOV     A, C
        ADI     RANK&0FFH
        MOV     L, A
        MOV     A, M
        CMP     D
        JC      BUSYA           ;THE NEW NOTE MATTERS MORE
        JNZ     SHOWN           ;IT MATTERS LESS THAN ALL OF THEM
        LDA     LOWV            ;THE SAME: THE LOWER ONE GOES, UNLESS IT JUST BEGAN
        MOV     L, A            ;AND THE NEW ONE IS EVEN LOWER
        MVI     H, VARS>>8
        MOV     A, M
        CMP     B
        JC      BUSYA
        CALL    LOWEST
        CALL    JUSTNO
        JC      SHOWN
BUSYA:  CALL    LOWEST
        JMP     TAKE1
LOW12:  MVI     A, 4            ;THE LOWER NOTE OF VOICE 1 AND 2: L. ITS VOICE: LOWV
        STA     LOWV
        LDA     VARS+4
        MOV     L, A
        LDA     VARS+8
        CMP     L
        RNC
        MOV     L, A
        MVI     A, 8
        STA     LOWV
        RET
LOWEST: LDA     LOWV
        MOV     E, A
        MVI     D, VARS>>8
        RET
;
; NO VOICE FOR THIS ONE. IT IS ONLY SHOWN, AND IT WAITS
;
SHOWN:  LDA     PARAM
        MOV     D, A
        CALL    WAIT
        MOV     C, B
        MVI     B, 84H
        CALL    EMIT
        JMP     NOTEX
;
; ALL THREE ARE THE SAME, AS IN A PIECE FOR PIANO: THE LOWEST AND THE HIGHEST NOTE
; STAY, THE MIDDLE ONE GOES. BUT NOT IF IT JUST BEGAN AND THE NEW ONE IS IN BETWEEN
; AS WELL
;
MIDDLE: LDA     VARS+4
        LXI     H, 4<<8|8       ;H = LOWER, L = HIGHER OF 1 AND 2
        LXI     D, VARS+8
        XCHG
        CMP     M
        XCHG
        JC      STEAL1
        LXI     H, 8<<8|4
STEAL1: MVI     D, VARS>>8
        MVI     E, 12
        LDAX    D               ;NOTE OF 3
        PUSH    B
        MOV     B, A
        MOV     E, H
        LDAX    D               ;THE LOWER ONE
        CMP     B
        JC      STEAL2
        MOV     E, H            ;3 IS THE LOWEST: THE LOWER ONE IS THE MIDDLE
        MVI     H, 12
        JMP     STEAL4
STEAL2: MOV     E, L
        LDAX    D               ;THE HIGHER ONE
        CMP     B
        JC      STEAL3
        MVI     E, 12           ;3 IS IN THE MIDDLE
        JMP     STEAL4
STEAL3: MOV     E, L            ;3 IS THE HIGHEST
        MVI     L, 12
STEAL4: POP     B               ;E = MIDDLE, H = LOWEST, L = HIGHEST
        PUSH    D
        MOV     E, H
        LDAX    D
        CMP     B
        JNC     STEAL5          ;BELOW THE LOWEST
        MOV     E, L
        LDAX    D
        CMP     B
        JC      STEAL5          ;ABOVE THE HIGHEST
        POP     D
        PUSH    D
        INR     E
        INR     E
        INR     E
        LDAX    D
        MOV     L, A
        LDA     PT
        SUB     L
        CPI     3
        JNC     STEAL5
        POP     D
        JMP     SHOWN
STEAL5: POP     D
        JMP     TAKE1
;
; THE NOTE SOUNDS ALREADY, ON VOICE DE, AND ONE VOICE IS ENOUGH FOR IT. IF ANOTHER
; CHANNEL PLAYS IT, THE ONE THAT MATTERS MORE GETS IT
;
UNISON: INR     E
        LDAX    D
        DCR     E
        CMP     C
        JZ      UNISO2
        PUSH    D
        CALL    RANKOF
        MOV     D, A
        MOV     A, C
        PUSH    D
        CALL    RANKOF
        POP     D
        CMP     D
        POP     D
        JC      TAKE1
        JZ      UNISO1
        LDA     PARAM
        MOV     D, A
        CALL    WAIT
        JMP     NOTEX
UNISO1: CALL    JUSTNO
        JC      NOTEX
        JMP     TAKE1
UNISO2: CALL    JUSTNO          ;THE SAME CHANNEL: IT BEGINS AGAIN
        JC      NOTEX
        JMP     TAKE2
;
JUSTNO: MOV     A, E            ;CARRY: VOICE DE BEGAN LESS THAN 3 FRAMES AGO
        ADI     3
        MOV     L, A
        MOV     H, D
        LDA     PT
        SUB     M
        CPI     3
        RET
;
TAKE1:  CALL    PARK
TAKE2:  CALL    POLL
        MOV     A, E            ;DID THAT NOTE BEGIN IN THIS VERY FRAME?
        ADI     3
        MOV     L, A
        MOV     H, D
        LDA     PT
        CMP     M
        JNZ     TAKE3
        DCR     L
        LDA     PT+1
        CMP     M
        JNZ     TAKE3
        PUSH    D               ;THEN ITS EVENT BECOMES OURS
        MOV     A, E
        RRC
        RRC
        ORI     80H
        LHLD    WPTR
        MOV     D, A
        MVI     E, 8
TAKE5:  MOV     A, L
        ORA     A
        JZ      TAKE6           ;IT IS ON ANOTHER PAGE, OR MANY EVENTS AGO: THE LONG WAY
        DCR     L
        DCR     L
        DCR     L
        MOV     A, M
        CMP     D
        JZ      TAKE7
        DCR     L
        DCR     E
        JNZ     TAKE5
TAKE6:  POP     D
TAKE3:  XCHG                    ;IT STILL PLAYS SOMETHING ELSE
        PUSH    H
        CALL    FREE
        POP     D
        JMP     TAKE
TAKE7:  INR     L
        POP     D
        MOV     A, M            ;THE OTHER NOTE
        PUSH    PSW
        MOV     M, B
        INR     L
        LDA     PARAM
        MOV     M, A
        CALL    SETVOI
        POP     PSW
        MOV     C, A            ;IS ONLY SHOWN
        MVI     B, 84H
        CALL    EMIT
        JMP     NOTEX
TAKE4:  MVI     E, 4
        JMP     TAKE
TAKE8:  MVI     E, 8
TAKE:   CALL    SETVOI
        CALL    EMIT
NOTEX:  POP     H
        JMP     NEXT
;
; VOICE DE GETS NOTE B, CHANNEL C, LEVEL+INSTRUMENT PARAM. RETURNS ITS EVENT
;
SETVOI: LHLD    CHANP
        MOV     A, M
        ANI     40H
        ORA     E
        MOV     M, A
        XCHG
        MOV     M, B
        INR     L
        MOV     M, C
        INR     L
        LDA     PT+1
        ANI     7FH
        MOV     M, A
        INR     L
        LDA     PT
        MOV     M, A
        MOV     A, L
        RRC
        RRC
        ANI     3
        MOV     L, A
        ORI     80H
        MOV     C, B
        MOV     B, A
        LDA     PARAM
        MOV     M, A
        MOV     D, A
        RET
;
; HOW SOON DOES CHANNEL A GIVE WAY?
;
RANKOF: ADI     RANK&0FFH
        MOV     L, A
        MVI     H, RANK>>8
        MOV     A, M
        RET
;
; THE NOTE OF VOICE DE LOSES IT. WHAT ONLY THE PEDAL HOLDS DOES NOT COME BACK
;
PARK:   PUSH    B
        PUSH    D
        XCHG
        MOV     B, M
        INR     L
        MOV     C, M
        INR     L
        MOV     A, M
        ORA     A
        JM      PARK1
        MOV     A, L
        RRC
        RRC
        ANI     3
        MOV     L, A
        MOV     D, M
        CALL    WAIT
PARK1:  POP     D
        POP     B
        RET
;
; NOTE B OF CHANNEL C WAITS FOR A VOICE, LEVEL+INSTRUMENT D. UNLESS IT WOULD HAVE
; FADED BY THEN
;
WAIT:   LDA     SLOW            ;THERE ARE SO MANY NOTES THAT THERE IS NO TIME FOR THIS
        ORA     A
        RNZ
        MOV     A, D
        ANI     0FH
        ADD     A
        ADD     A
        ADI     INSTR&0FFH
        MOV     L, A
        MVI     H, INSTR>>8
        MOV     A, M
        CPI     8
        RC
        LDA     NWAIT
        ORA     A
        CNZ     UNWAIT          ;NEVER TWICE
        LXI     H, NWAIT
        MOV     A, M
        CPI     8
        RNC
        INR     M
        ADI     WAITL&0FFH
        MOV     L, A
        MVI     H, WAITL>>8
        MOV     M, B
        ADI     8
        MOV     L, A
        MOV     M, C
        ADI     8
        MOV     L, A
        MOV     M, D
        RET
;
; NOTE B OF CHANNEL C WAITS NO LONGER. A = NWAIT, NOT 0. KEEPS D
;
UNWAIT: MOV     E, A
        LXI     H, WAITL
        MOV     A, B
UNWAI1: CMP     M
        JZ      UNWAI3
UNWAI2: INR     L
        DCR     E
        JNZ     UNWAI1
        RET
UNWAI3: MOV     A, L
        ADI     8
        MOV     L, A
        MOV     A, M
        CMP     C
        MOV     A, L
        JZ      UNWAI4
        SUI     8
        MOV     L, A
        MOV     A, B
        JMP     UNWAI2
UNWAI4: SUI     8
        MOV     L, A
;
; ENTRY HL LEAVES THE LIST: THE LAST ONE MOVES TO ITS PLACE
;
UNWAI5: PUSH    D
        LDA     NWAIT
        DCR     A
        STA     NWAIT
        ADI     WAITL&0FFH
        MOV     E, A
        MOV     D, H
        LDAX    D
        MOV     M, A
        MOV     A, L
        ADI     8
        MOV     L, A
        MOV     A, E
        ADI     8
        MOV     E, A
        LDAX    D
        MOV     M, A
        MOV     A, L
        ADI     8
        MOV     L, A
        MOV     A, E
        ADI     8
        MOV     E, A
        LDAX    D
        MOV     M, A
        POP     D
        RET
;
; A VOICE IS FREE. IF THAT LASTS FOR SOME FRAMES, ONE OF THE NOTES THAT WAIT GETS IT
;
FREED:  LDA     NWAIT
        ORA     A
        RZ
        LDA     PT
        ADI     HOLDOF
        STA     RTIME
        RET
;
RESUME: LDA     NWAIT
        ORA     A
        CNZ     RESUM0
        LHLD    PT
        RET
RESUM0: CALL    POLL
        LDA     NWAIT
        MOV     C, A
        MVI     E, 4
        LDA     VARS+4
        ORA     A
        JM      RESUM1
        MVI     E, 12
        LDA     VARS+12
        ORA     A
        JM      RESUM1
        MVI     E, 8
        LDA     VARS+8
        ORA     A
        RP
RESUM1: MOV     A, E
        STA     LOWV
        MVI     B, 255          ;THE ONE THAT MATTERS MOST, OR THE HIGHEST
        LXI     H, WAITL
RESUM2: PUSH    H
        MOV     A, L
        ADI     8
        MOV     L, A
        MOV     A, M
        CALL    RANKOF
        POP     H
        CMP     B
        JC      RESUM3
        JNZ     RESUM4
        LDA     LOWN
        CMP     M
        JNC     RESUM4
        MOV     A, B
RESUM3: MOV     B, A
        MOV     A, M
        STA     LOWN
        MOV     A, L
        STA     COUNT
RESUM4: INR     L
        DCR     C
        JNZ     RESUM2
        LDA     COUNT
        MOV     L, A
        MOV     B, M
        ADI     8
        MOV     L, A
        MOV     C, M
        ADI     8
        MOV     L, A
        MOV     D, M
        SUI     16
        MOV     L, A
        CALL    UNWAI5
        PUSH    B
        PUSH    D
        MOV     C, B            ;IT IS GRAY NO LONGER
        MVI     B, 4
        CALL    EMIT
        POP     D
        POP     B
        LDA     LOWV
        MOV     L, A
        MVI     H, VARS>>8
        MOV     M, B
        INR     L
        MOV     M, C
        INR     L
        LDA     PT+1
        ANI     7FH
        MOV     M, A
        INR     L
        LDA     PT
        MOV     M, A
        INR     A
        STA     RTIME           ;AND THE NEXT ONE, IF THERE IS ANOTHER FREE VOICE
        MOV     A, L
        RRC
        RRC
        ANI     3
        MOV     L, A
        MOV     M, D
        ORI     80H
        MOV     C, B
        MOV     B, A
        MOV     A, D            ;AS LOUD AS IF IT HAD GONE ON ALL THE TIME
        ANI     0FH
        MOV     E, A
        ADD     A
        ADD     A
        ADI     INSTR&0FFH
        MOV     L, A
        MVI     H, INSTR>>8
        MOV     A, D
        ANI     0F0H
        ORA     M
        MOV     L, A
        MVI     H, SCALE>>8
        MOV     A, M
        ADD     A
        ADD     A
        ADD     A
        ADD     A
        ORA     E
        MOV     D, A
        JMP     EMIT
;
; THERE IS ONE VOICE FOR THE DRUMS. A HIGHER NUMBER MATTERS MORE
;
DRUMON: MOV     A, B
        ADI     128
        MOV     L, A
        MVI     H, PROGS>>8
        MOV     A, M
        ORA     A
        JZ      NOTEX
        MOV     C, A
        LHLD    DRUNT           ;DOES THE LAST ONE NEED SOME MORE TIME?
        XCHG
        LHLD    PT
        MOV     A, L
        SUB     E
        MOV     A, H
        SBB     D
        JNC     DRUMO1
        LDA     DRLAST
        DCR     A
        CMP     C
        JNC     NOTEX           ;YES, AND IT MATTERS MORE
DRUMO1: MOV     A, C
        STA     DRLAST
        ADD     A
        ADD     A
        ADD     A
        ADI     (DRUMS+5)&0FFH
        MOV     L, A
        MVI     H, DRUMS>>8
        MOV     E, M
        MVI     D, 0
        LHLD    PT
        DAD     D
        SHLD    DRUNT
        LHLD    DRAT
        XCHG
        LHLD    PT
        MOV     A, L
        CMP     E
        JNZ     DRUMO2
        MOV     A, H
        CMP     D
        JNZ     DRUMO2
        LHLD    DRPTR           ;AT THE SAME TIME AS THE LAST ONE: IN ITS PLACE
        INR     L
        INR     L
        MOV     M, C
        INR     L
        LDA     PARAM
        MOV     M, A
        JMP     NOTEX
DRUMO2: SHLD    DRAT
        LHLD    WPTR
        SHLD    DRPTR
        MVI     B, 80H
        LDA     PARAM
        MOV     D, A
        CALL    EMIT
        JMP     NOTEX
;
; ---------------------------------------------------------------------
; FIND THE TRACKS OF THE FILE
; ---------------------------------------------------------------------
;
OPENMI: LXI     H, SONG+12      ;DIVISION
        MOV     D, M
        INX     H
        MOV     E, M
        PUSH    D               ;* 13343 = 341FH
        MVI     D, 1FH
        DW      MUL
        SHLD    PPQF
        POP     D
        PUSH    D
        MOV     E, D
        MVI     D, 34H
        DW      MUL
        SHLD    PPQF+2
        POP     D
        PUSH    D
        MVI     D, 34H
        DW      MUL
        CALL    ADDMID
        POP     D
        MOV     E, D
        MVI     D, 1FH
        DW      MUL
        CALL    ADDMID
        LXI     B, 500000/256   ;120 QUARTERS PER MINUTE
        CALL    SETTPF
        LXI     H, CHANS        ;ALL CHANNELS: PIANO, VOLUME 100
        MVI     C, 16
OPEN1:  MVI     M, 0
        INX     H
        MVI     M, 0CFH
        INX     H
        MVI     M, 0C0H
        INX     H
        MVI     M, 0
        INX     H
        DCR     C
        JNZ     OPEN1
        LDA     RANKS
        LXI     H, RANK
        MVI     C, 16
OPEN0:  MOV     M, A
        INX     H
        DCR     C
        JNZ     OPEN0
        LXI     H, ORDER
        SHLD    OPTR
        LXI     H, SONG+14
OPEN2:  LDA     SONGE           ;END OF THE FILE?
        SUB     L
        LDA     SONGE+1
        SBB     H
        JC      OPEN6
        MOV     A, M
        CPI     'M'
        JNZ     OPEN6
        INX     H
        MOV     A, M
        CPI     'T'
        JNZ     OPEN6
        LXI     D, 5
        DAD     D
        MOV     D, M            ;LENGTH, 16 BITS ARE ENOUGH
        INX     H
        MOV     E, M
        INX     H
        PUSH    H
        PUSH    D
        LDA     NTRK
        CPI     31
        JNC     OPEN5
        ADD     A
        ADD     A
        ADD     A
        LHLD    OPTR            ;ITS PLACE IN THE TABLE
        MOV     M, A
        LXI     H, NTRK
        INR     M
        POP     D
        POP     H
        PUSH    H
        PUSH    D
        CALL    FIRST
        LHLD    OPTR
        INX     H
        SHLD    OPTR
OPEN5:  POP     D
        POP     H
        DAD     D
        JMP     OPEN2
OPEN6:  LHLD    OPTR
        MVI     M, GUARD
        MVI     A, 7FH
        STA     TRACKS+GUARD+1
;
; SORT THEM, FROM THE END TO THE FRONT
;
        LDA     NTRK
        SUI     2
        RM
        MOV     C, A
OPEN7:  PUSH    B
        MVI     B, 0
        LXI     H, ORDER
        DAD     B
        MOV     E, M
        INX     H
        MVI     D, TRACKS>>8
        LDAX    D
        MOV     C, A
        INR     E
        LDAX    D
        MOV     B, A
        CALL    SORT0
        POP     B
        DCR     C
        JP      OPEN7
        RET
;
ADDMID: XCHG                    ;PPQF+1 = PPQF+1 + HL
        LHLD    PPQF+1
        DAD     D
        SHLD    PPQF+1
        RNC
        LXI     H, PPQF+3
        INR     M
        RET
;
FIRST:  PUSH    H               ;TIME OF THE FIRST EVENT OF A TRACK AT HL
        LHLD    OPTR
        MOV     A, M
        POP     H
        PUSH    PSW
        LXI     D, 0
        MVI     B, 0
FIRST1: MOV     A, M
        INX     H
        ORA     A
        JP      FIRST2
        ANI     7FH
        MOV     B, D
        MOV     D, A
        JMP     FIRST1
FIRST2: MOV     E, A            ;B * 16384 + D * 128 + E
        MOV     A, D
        RRC
        MOV     D, A
        ANI     80H
        ORA     E
        MOV     E, A
        MOV     A, D
        ANI     7FH
        MOV     D, A
        POP     PSW
        MOV     C, L            ;BC: DATA
        PUSH    B
        MOV     B, H
        MOV     L, A
        MVI     H, TRACKS>>8
        MOV     M, E
        INR     L
        MOV     M, D
        INR     L
        MOV     D, B
        POP     B
        MOV     M, B
        INR     L
        MVI     M, 0
        INR     L
        MOV     M, C
        INR     L
        MOV     M, D
        RET
;
; ---------------------------------------------------------------------
; THE SCREEN AT TIME 0
; ---------------------------------------------------------------------
;
SCREEN: LXI     H, 0            ;BLACK, BORDERS TOO
        LXI     B, 128<<8|COL
        XRA     A
        CALL    BOTH
        MVI     L, COL+160
        LXI     B, 128<<8|(240-COL-160)
        CALL    BOTH
        LXI     H, LANES+COL    ;THE LANES
SCR1:   MOV     A, M
        MOV     L, L
        PUSH    H
        MVI     H, 0
        LXI     B, 128<<8|1
        CALL    BOTH
        POP     H
        INR     L
        MOV     A, L
        CPI     COL+160
        JNZ     SCR1
        MVI     L, 0            ;ROWS AND KEYS AS THEY ARE WITHOUT NOTES
SCR2:   MVI     H, LANES>>8
        MOV     A, M
        MVI     H, ROW0>>8
        MOV     M, A
        INR     H
        MVI     M, LINE1
        INR     H
        MVI     M, LINE2
        MVI     H, KEYS1>>8
        MOV     A, M
        MVI     H, KUPPER>>8
        MOV     M, A
        MVI     H, KEYS2>>8
        MOV     A, M
        MVI     H, KLOWER>>8
        MOV     M, A
        INR     L
        JNZ     SCR2
        LXI     H, 1<<8|COL     ;FIRST ROW OF THE KEYS
        MVI     A, KEYUP
SCR3:   LXI     D, KUPPER+COL
        LXI     B, 1<<8|160
        DW      BLIT
        DCR     A
        JNZ     SCR3
        MVI     A, KEYLOW
SCR4:   LXI     D, KLOWER+COL
        LXI     B, 1<<8|160
        DW      BLIT
        DCR     A
        JNZ     SCR4
        MVI     A, 1
        STA     KROW
        ADI     255-ROWS
        OUT     VSTART
        RET
;
BOTH:   PUSH    H               ;ALL 256 ROWS
        PUSH    B
        DW      VFILL
        POP     B
        POP     H
        MVI     H, 128
        DW      VFILL
        MVI     H, 0
        RET
;
; THE TITLE FALLS DOWN FIRST: THE NAME OF THE FIRST TRACK, OR THAT OF THE FILE.
; AT MOST THREE LINES OF 20 LETTERS
;
TITLE:  LHLD    TRACKS+4
TITLE1: MOV     A, M
        CPI     0FFH
        JNZ     TITLE3
        INX     H
        MOV     B, M
        INX     H
        CALL    VARLEN
        MOV     A, B
        CPI     3
        JZ      TITLE4
        CPI     2FH
        JZ      TITLE3
        DAD     D
        MOV     A, M
        INX     H
        ORA     A
        JZ      TITLE1
TITLE3: LXI     H, NAME+8       ;WITHOUT THE BLANKS AT ITS END
        MVI     E, 9
TITLE2: DCX     H
        DCR     E
        RZ
        MOV     A, M
        CPI     ' '
        JZ      TITLE2
        LXI     H, NAME
TITLE4: MVI     D, 65+40        ;D = ROW, E = LETTERS LEFT
TITLE5: MOV     A, E            ;WITHOUT BLANKS IN FRONT
        ORA     A
        RZ
        MOV     A, M
        CPI     ' '
        JNZ     TITLE6
        INX     H
        DCR     E
        JMP     TITLE5
TITLE6: MOV     A, E            ;THE REST, OR 20 LETTERS UP TO A BLANK
        CPI     21
        JC      TITLE8
        PUSH    D
        LXI     D, 20
        DAD     D
        POP     D
        MVI     A, 20
TITLE7: MOV     C, A
        MOV     A, M
        DCX     H
        CPI     ' '
        MOV     A, C
        JZ      TITLE9
        DCR     A
        JNZ     TITLE7
        MVI     A, 20           ;ONE LONG WORD
        JMP     TITLE8
TITLE9: PUSH    D               ;BACK TO THE START OF THE LINE
        INX     H
        MOV     D, A
        MOV     A, L
        SUB     D
        MOV     L, A
        MOV     A, H
        SBI     0
        MOV     H, A
        MOV     A, D
        POP     D
TITLE8: MOV     B, A            ;B LETTERS
        MOV     A, E
        SUB     B
        MOV     E, A
        PUSH    D
        MOV     A, B            ;IN THE MIDDLE
        ADD     A
        ADD     A
        MOV     E, A
        MVI     A, COL+80
        SUB     E
        MOV     E, A
TITLEA: PUSH    B
        MOV     C, M
        INX     H
        PUSH    H
        MVI     B, 16
        MOV     H, D
TITLEB: MOV     L, E
        DW      GLYPH
TITLEC: ORA     A
        JZ      TITLEE
        ADD     A
        JNC     TITLED
        PUSH    PSW
        MVI     A, 0FFH
        DW      MOVVA
        POP     PSW
TITLED: INR     L
        JMP     TITLEC
TITLEE: INR     H
        INR     B
        MOV     A, B
        CPI     32
        JNZ     TITLEB
        MOV     A, E
        ADI     8
        MOV     E, A
        POP     H
        POP     B
        DCR     B
        JNZ     TITLEA
        POP     D
        MOV     A, D
        ADI     20
        MOV     D, A
        CPI     65+40+60
        JC      TITLE5
        RET
;
; ---------------------------------------------------------------------
; KEYBOARD: [E0] [F0] CODE, F0 = RELEASED
; ---------------------------------------------------------------------
;
KEYS:   LXI     H, KUP
        CPI     0E0H
        JZ      KEYS1N
        CPI     0F0H
        JZ      KEYS2N
        MOV     B, A
        MOV     A, M
        MVI     M, 0
        ORA     A
        JNZ     KEYS1N
        MOV     A, B
        CPI     76H             ;ESC
        JZ      LEAVE
        CPI     29H             ;SPACE
        JNZ     KEYS1N
        LXI     H, PAUSED
        MOV     A, M
        XRI     1
        MOV     M, A
        PUSH    PSW
        CALL    SETVS
        POP     PSW
        JZ      KEYS1N
        DW      OFF0            ;LET EVERYTHING FADE
        DW      OFF0+100H
        DW      OFF0+200H
        DW      OFF0+300H
        MVI     A, 0A0H
        OUT     WAVE0+4
        OUT     WAVE0+11
        OUT     WAVE0+18
        OUT     WAVE0+25
KEYS1N: IN      KSCAN
        ORA     A
        RZ
        JMP     KEYS
KEYS2N: MVI     M, 3
        JMP     KEYS1N
;
; BACK TO CP/M. ITS MEMORY IS AS IT WAS, AND IT STILL WAITS FOR THE KERNEL TO SAY
; THAT OUR LAST RECORD ARRIVED (CALL 3CH). BUT WE ARE WHERE THE KERNEL WAS
;
LEAVE:  XRA     A
        OUT     KSCAN
        LXI     H, 0            ;NOTHING OF THE PICTURE STAYS
        LXI     B, 128<<8|240
        CALL    BOTH
        MVI     A, TEXT
        DW      REBOOT          ;STARTS AT 100H
;
BACK:   IN      VIDR            ;AN EMPTY SCREEN FOR THE CONSOLE. EVERY CHARACTER HAS ITS
        ADD     A               ;OWN COLOR, IN FRONT OF IT. 0 WOULD BE BLACK ON BLACK
        MOV     E, A
        IN      VIDL
        ADD     A
        MOV     L, A
        MVI     H, 0
BACK1:  PUSH    D
        PUSH    H
        IN      CONF
        LXI     B, 128<<8|1
        CALL    BOTH
        POP     H
        POP     D
        INR     L
        INR     L
        MOV     A, L
        CMP     E
        JC      BACK1
        MVI     A, 255
        OUT     VSTART
        XRA     A
        OUT     CONY
        IN      VIDH
        CMA
        INR     A
        OUT     CONH
        LXI     D, 0F002H       ;THE KERNEL, AS IN BOOT.ASM
        MVI     C, 15
        DW      CPROM
        LXI     B, 0101H        ;THE ANSWER CP/M WAITS FOR. THE ONE ON THE SERIAL
        LXI     D, 0            ;PORT MAY WAIT FOR A KEY: NONE
        MVI     A, 2
        DW      IPCSND
        MVI     A, 3
        DW      IPCSND
        XRA     A
        STA     0E500H          ;NO BREAK
        INR     A
        OUT     RXEN
        JMP     0F000H
