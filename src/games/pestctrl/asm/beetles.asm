; ---------------------------------------------------------------------
; THE BEETLES WALK FROM CELL TO CELL. CELLS THAT THEY USE ARE 2 IN THE MAP
; ---------------------------------------------------------------------
;
; EACH KIND KEEPS TIME WITH ITS OWN BEAT, 256 STEPS PER CELL. BEETLE N IS N*32 STEPS
; AHEAD, SO THEY ARRIVE AND CHOOSE WHAT TO DO NEXT ONE AFTER THE OTHER
;
CRAWL:  LXI     H, SPEEDB
        XRA     A
        CALL    CRAWLG
        LXI     H, SPEEDS
        MVI     A, 4
        CALL    CRAWLG
        LDA     BEATB
        STA     PHASEB+1
        LDA     BEATS
        STA     PHASES+1
        RET
CRAWLG: STA     GROUP
        MOV     E, M
        INX     H
        LDA     TICKS
        MOV     D, A
        PUSH    H
        DW      MUL             ;STEPS SINCE THE LAST PICTURE
        MOV     A, L
        POP     H
        MOV     B, M
        ADD     B
        MOV     M, A
        ANI     0E0H
        MOV     C, A
        MOV     A, B
        ANI     0E0H
CRAW1:  CMP     C
        RZ
        ADI     32
        PUSH    B
        PUSH    PSW
        CMA                     ;NUMBER (256 - A) / 32 IS THERE
        INR     A
        RLC
        RLC
        RLC
        MOV     B, A
        LXI     H, GROUP
        XRA     M
        CPI     4
        MOV     A, B
        CC      ARRIVE
        POP     PSW
        POP     B
        JMP     CRAW1
;
; BEETLE A HAS REACHED THE NEXT CELL
;
ARRIVE: STA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        DCR     A
        CPI     4
        RNC                     ;NOT THERE
        STA     SORT            ;0 BITER, 1 SPITTER, 2 FLOATER, 3 THE QUEEN
        MVI     H, VY
        MVI     M, 0
        MVI     H, WAYS
        MOV     D, M
        DCR     H
        MOV     B, M
        DCR     H
        MOV     C, M
        MOV     A, D
        CPI     4
        JNC     ARR1            ;IT STOOD STILL
        CALL    AT              ;THE CELL IT CAME FROM IS FREE AGAIN
        MVI     M, 1
        MOV     A, D
        CALL    ONE
        LDA     THIS
        MOV     L, A
        MVI     H, XCELL
        MOV     M, C
        INR     H
        MOV     M, B
        MOV     A, D
ARR1:   ANI     3
        STA     FACING
        MVI     D, 0            ;WHERE IS THE PLAYER? D, E = WAYS TO HIM
        LDA     XC
        SUB     C
        STA     LOSX+1
        JNC     ARR2
        MVI     D, 2
        CMA
        INR     A
ARR2:   MOV     H, A
        MVI     E, 1
        LDA     YC
        SUB     B
        STA     LOSY+1
        JNC     ARR3
        MVI     E, 3
        CMA
        INR     A
ARR3:   MOV     L, A
        ADD     H
        STA     DIST            ;CELLS IN ALL
        MOV     A, H
        CMP     L
        JNC     ARR4
        MOV     A, D            ;THE LONGER WAY FIRST
        MOV     D, E
        MOV     E, A
        MOV     A, L
ARR4:   MOV     H, A            ;H = LONGER WAY
        MOV     A, D
        STA     TOWARD
        MOV     A, E
        STA     SECOND
        LDA     SORT
        CPI     3
        JZ      QUEEN
        LDA     DUEL
        ORA     A
        JNZ     AWAY
        LDA     DIST            ;FAR AWAY AND OUT OF SIGHT: IT GOES TO SLEEP
        CPI     10
        JC      ARR4A
        PUSH    H
        CALL    ROOMOF
        LXI     H, SIGHT+1
        ANA     M
        POP     H
        JZ      SLEEP
ARR4A:  LDA     SORT
        ORA     A
        JNZ     ARR7
        LDA     DIST            ;A BITER NEXT TO HIM BITES
        CPI     2
        JC      STRIKE
ARR5:   MOV     A, H            ;AFTER HIM: STRAIGHT TO HIM IF IT SEES HIM
        CPI     8
        JNC     ARR6
        CALL    LOS
        JNZ     ARR6
        LDA     TOWARD
        CALL    TRY
        RZ
        LDA     SECOND
        CALL    TRY
        RZ
ARR6:   CALL    SNIFF           ;OR WHERE HE WENT
        JC      ROAM
        CALL    TRY
        RZ
        JMP     ROAM
ARR7:   LDA     THIS            ;A SPITTER
        MOV     L, A
        MOV     A, H
        MVI     H, VX
        MOV     D, M
        DCR     D
        JP      ARR8            ;IT HAS TO WAIT
        MOV     H, A
        CPI     8
        JNC     ARR9            ;TOO FAR
        PUSH    H
        CALL    LOS
        POP     H
        JNZ     ARR9
        PUSH    B
        CALL    RND
        MOV     A, B
        POP     B
        ANI     1
        INR     A
        MOV     D, A
        LDA     THIS
        MOV     L, A
        MVI     H, VX
        MOV     M, D
        JMP     STRIKE
;
; HE IS ALONE WITH THE QUEEN: ALL OTHERS RUN FROM HIM. THEY ARE GONE WHEN THEY ARE FIVE CELLS AWAY, NOT
; IN THE PICTURE, OR IF THERE IS NO WAY OUT. LATER THEY COME BACK FROM THERE
;
AWAY:   LDA     DIST
        CPI     5
        JNC     SLEEP
        LXI     H, LIST*256+3
AWAY1:  LDA     LAST1
        INR     A
        CMP     L
        JC      SLEEP
        LDA     THIS
        CMP     M
        JZ      AWAY2
        INR     L
        INR     L
        JMP     AWAY1
AWAY2:  LDA     TOWARD
        XRI     2
        CALL    TRY
        RZ
        LDA     SECOND
        XRI     2
        CALL    TRY
        RZ
        PUSH    B
        MOV     D, C
        MVI     E, 80H
        MOV     C, E
        CALL    SPLASH
        POP     B
        JMP     SLEEP
;
; THE QUEEN COMES AS CLOSE AS TWO CELLS. EVERY FOURTH BEAT SHE STRIKES, EVERY SECOND ONE WHEN SHE
; IS ALONE WITH HIM. WHEN SHE IS WEAK SHE DOES THAT ANYWAY AND GETS FASTER
;
QUEEN:  PUSH    H
        LXI     H, QTURN
        INR     M
        MOV     D, M
        LDA     THIS
        MOV     L, A
        MVI     H, LIFE
        MOV     A, M
        LXI     H, LOOKS+17
        MOV     E, M            ;HER SPEED
        LXI     H, DUEL
        CPI     100
        MOV     A, M
        JNC     QUEE1
        INR     E
        INR     E
        MVI     A, 1
QUEE1:  ADD     A
        ORA     D
        ANI     3
        CPI     3
        MOV     A, E
        STA     SPEEDS
        JNZ     QUEE2
        CALL    LOS
        JNZ     QUEE2
        POP     H
        JMP     STRIKE
QUEE2:  POP     H
        LDA     DIST
        CPI     2
        JC      STRIKE
        CPI     5
        JNC     ARR5            ;AFTER HIM
        CPI     3
        JNC     ROAM
        LDA     TOWARD          ;SHE NEEDS SOME ROOM FOR HER ARMS
        XRI     2
        CALL    TRY
        RZ
        LDA     SECOND
        XRI     2
        CALL    TRY
        RZ
        JMP     ROAM
;
; STAND STILL, LOOK AT HIM AND BITE OR SPIT IN THE MIDDLE OF THE BEAT
;
STRIKE: LDA     THIS
        MOV     L, A
        MVI     H, VY
        MVI     M, 1
        LDA     TOWARD
        JMP     STAND
ARR8:   MOV     M, D
        MOV     H, A
ARR9:   LDA     DIST
        CPI     4
        JNC     ARR10
        LDA     TOWARD          ;TOO CLOSE: AWAY FROM HIM
        XRI     2
        CALL    TRY
        RZ
        LDA     SECOND
        XRI     2
        CALL    TRY
        RZ
        JMP     ROAM
ARR10:  CPI     8
        JNC     ARR5            ;TOO FAR: AFTER HIM
;
; STRAIGHT ON OR A TURN, BACK IF NOTHING ELSE
;
ROAM:   PUSH    B
        CALL    RND
        MOV     A, B
        POP     B
        ANI     0CH
        ADI     TURNS&0FFH
        MOV     L, A
        MVI     A, TURNS/256
        ACI     0
        MOV     H, A
        MVI     E, 4
ROAM1:  LDA     FACING
        ADD     M
        ANI     3
        INX     H
        PUSH    H
        CALL    TRY
        POP     H
        RZ
        DCR     E
        JNZ     ROAM1
        LDA     FACING
STAND:  ORI     4
        PUSH    PSW
        CALL    ROOMOF
        MOV     B, A
        LDA     THIS
        MOV     L, A
        MVI     H, ROOM
        MOV     M, B
        POP     PSW
        MVI     H, WAYS
        MOV     M, A
        RET
TURNS:  DB      3,0,1,2, 1,0,3,2, 0,1,3,2, 0,3,1,2
;
; GO THAT WAY (A) IF THE CELL IS FREE AND THE PLAYER IS NOT IN IT. Z: DONE. KEEPS BC, E
;
TRY:    PUSH    B
        CALL    ONE
        LDA     SORT            ;THE QUEEN KEEPS HER DISTANCE
        CPI     3
        JNZ     TRY0
        CALL    NEAR
        CPI     3
        JNC     TRY0
        MOV     L, A
        LDA     DIST
        CMP     L
        JZ      TRY0
        JNC     TRY2
TRY0:   LDA     XC
        CMP     C
        JNZ     TRY1
        LDA     YC
        CMP     B
        JNZ     TRY1
TRY2:   ORI     1
        POP     B
        RET
TRY1:   CALL    AT
        MOV     A, M
        DCR     A
        POP     B
        RNZ
        MVI     M, 2
        LDA     THIS
        MOV     L, A
        MVI     H, WAYS
        LDA     DIR
        MOV     M, A
        CALL    ROOMOF
        STA     HERE
        LDA     DIR
        CALL    ONE
        CALL    ROOMOF
        LXI     H, HERE
        ORA     M
        MOV     B, A
        LDA     THIS
        MOV     L, A
        MVI     H, ROOM
        MOV     M, B
        XRA     A
        RET
;
; THE WAY TO THE NEIGHBOR CELL THE PLAYER LEFT LAST. CARRY: NONE. KEEPS BC
;
SNIFF:  LXI     D, 0FF78H       ;NONE YET, OLDER THAN 120 CELLS DOES NOT COUNT
        XRA     A
SNIF1:  PUSH    PSW
        PUSH    B
        CALL    ONE
        CALL    AT
        MOV     A, M
        DCR     A
        JNZ     SNIF2
        CALL    SMELL
        MOV     A, M
        ORA     A
        JZ      SNIF2
        MOV     L, A
        LDA     NOW
        SUB     L
        CMP     E
        JNC     SNIF2
        MOV     E, A
        LDA     DIR
        MOV     D, A
SNIF2:  POP     B
        POP     PSW
        INR     A
        CPI     4
        JNZ     SNIF1
        MOV     A, D
        ADI     1
        MOV     A, D
        RET
;
; A = PART OF THE HALL CELL C, B BELONGS TO. KEEPS BC
;
ROOMOF: LXI     H, ROOMS
PART8:  PUSH    H
        MVI     D, 23
        MOV     E, B
        DW      MUL
        MOV     E, C
        MVI     D, 0
        DAD     D
        POP     D
        DAD     D
        MOV     A, M
        RET
;
; HL -> SCENT OF CELL C, B
;
SMELL:  MOV     A, B
        RRC
        RRC
        RRC
        MOV     H, A
        ANI     0E0H
        ADD     C
        MOV     L, A
        MOV     A, H
        ANI     3
        ADI     SCENT
        MOV     H, A
        RET
;
; NOTHING BETWEEN CELL C, B AND THE PLAYER? Z: CLEAR. 7 CELLS AT MOST, KEEPS BC
; 15 STEPS, PLACES IN 1/16 CELL, 88H IS THE MIDDLE OF ITS OWN CELL
;
LOS:    CALL    ROOMOF
        LXI     H, SIGHT+1
        ANA     M
        JNZ     LOS0
        INR     A
        RET
LOS0:   MOV     A, C
        ADI     128-8
        STA     LOSC+1
        MOV     A, B
        ADI     WORLD-8
        STA     LOSB+1
        PUSH    B
        LXI     D, 8888H
        MVI     B, 15
LOS1:   MOV     A, D
LOSX:   ADI     0
        MOV     D, A
        RRC
        RRC
        RRC
        RRC
        ANI     0FH
LOSC:   ADI     0
        MOV     L, A
        MOV     A, E
LOSY:   ADI     0
        MOV     E, A
        RRC
        RRC
        RRC
        RRC
        ANI     0FH
LOSB:   ADI     0
        MOV     H, A
        MOV     A, M
        ORA     A
        JM      LOS2            ;A WALL
        DCR     B
        JNZ     LOS1
LOS2:   POP     B
        RET
;
