; ---------------------------------------------------------------------
; WALK AND TURN
; ---------------------------------------------------------------------
;
MOVE:   LDA     DEAD
        ORA     A
        RNZ
        LDA     GOING
        ANI     3CH
        STA     WALKED
        LDA     GOING
        ANI     3FH
        JZ      MOVE7
        LDA     TICKS
        MOV     B, A
        ADD     A
        ADD     A
        ADD     B
        MOV     C, A            ;5 PER FRAME
        MVI     B, 0
        CPI     51
        JNC     MOVE9
        ADD     A               ;WALK 10/256 CELL PER FRAME
        JMP     MOVE1
MOVE9:  INR     B               ;MORE THAN 10 FRAMES SINCE THE LAST PICTURE: TWO STEPS OF HALF THE
        CPI     76              ;LENGTH, SO THAT HE IS AS FAST AS EVER. (UP TO 15 FRAMES: HE MUST NOT
        JC      MOVE1           ;PASS A WHOLE CELL UNSEEN)
        MVI     A, 75
MOVE1:  STA     SPEED
        MOV     A, B
        STA     TWICE
        MOV     A, C
        RRC
        RRC
        ANI     3FH
        MOV     C, A            ;TURN 5/4 PER FRAME
        LXI     H, TURNT        ;BUT SLOWLY AT FIRST, SO ONE CAN AIM
        LDA     GOING
        ANI     3
        JZ      MOVE5
        MOV     A, M
        CPI     14
        JNC     MOVE6
        LDA     TICKS
        ADD     M
        MOV     M, A
        MOV     A, C
        RRC
        RRC
        ANI     0FH
        INR     A
        MOV     C, A
        JMP     MOVE6
MOVE5:  MOV     M, A
MOVE6:  LDA     GOING
        MOV     B, A
        LXI     H, ANG
        ANI     1
        JZ      MOVE2
        MOV     A, M
        ADD     C
        MOV     M, A
MOVE2:  MOV     A, B
        ANI     2
        JZ      MOVE3
        MOV     A, M
        SUB     C
        MOV     M, A
MOVE3:  LDA     TWICE
        ORA     A
        CNZ     MOVE8
MOVE8:  LXI     H, WALKS
MOVE4:  MOV     A, M
        ORA     A
        RZ
        INX     H
        MOV     B, A
        LDA     GOING
        ANA     B
        MOV     C, M
        INX     H
        JZ      MOVE4
        PUSH    H
        LDA     ANG
        ADD     C
        CALL    STEP
        POP     H
        JMP     MOVE4
MOVE7:  STA     TURNT
        RET
WALKS:  DB      4,0, 8,128, 16,64, 32,192, 0
;
; ONE STEP IN DIRECTION A: X AND Y EACH IF THERE IS ROOM
;
STEP:   PUSH    PSW
        ADI     64
        CALL    PACE
        LXI     H, XF
        LXI     B, YF
        CALL    SLIDE
        POP     PSW
        CALL    PACE
        LXI     H, YF
        LXI     B, XF
;
; MOVE COORDINATE [HL] BY A, UNLESS ONE OF THE TWO FRONT CORNERS OF THE
; PLAYER WOULD BE IN A WALL. BC -> THE OTHER COORDINATE
;
SLIDE:  ORA     A
        RZ
        MOV     E, A
        MOV     A, L
        STA     AXIS            ;XF: 0, YF: 2
        MOV     A, E
        RAL
        SBB     A
        MOV     D, A            ;DE = STEP
        PUSH    H
        MOV     A, M
        INX     H
        MOV     H, M
        MOV     L, A
        DAD     D               ;NEW PLACE
        LDA     DUEL
        ORA     A
        CNZ     TOOFAR
        JC      SLIDE4
        PUSH    H
        MOV     A, D
        ORA     A
        LXI     D, R
        JZ      SLIDE1
        LXI     D, -R
SLIDE1: DAD     D
        MOV     E, H            ;E = CELL IN FRONT
        LDAX    B
        MOV     L, A
        INX     B
        LDAX    B
        MOV     H, A
        PUSH    H
        LXI     B, R
        DAD     B
        CALL    CELL
        POP     H
        JM      SLIDE2
        LXI     B, -R
        DAD     B
        CALL    CELL
        JM      SLIDE2
        POP     D               ;ROOM
        POP     H
        MOV     A, E
        ORA     A
        JNZ     SLIDE3
        INR     E               ;NEVER RIGHT ON A LINE
SLIDE3: MOV     M, E
        INX     H
        MOV     M, D
        RET
SLIDE2: POP     D               ;NO WAY THROUGH
SLIDE4: POP     H
        RET
;
; CARRY: THE STEP DE TO HL (ON THIS AXIS) WOULD TAKE HIM TOWARDS THE QUEEN, CLOSER THAN ONE AND A HALF
; CELLS. KEEPS BC, DE, HL
;
TOOFAR: PUSH    H
        PUSH    D
        XCHG
        LHLD    QX
        LDA     AXIS
        ORA     A
        JZ      TOOF1
        LHLD    QY
TOOF1:  MOV     A, L            ;HL = WHERE SHE IS FROM THERE
        SUB     E
        MOV     L, A
        MOV     A, H
        SBB     D
        MOV     H, A
        POP     D
        PUSH    D
        XRA     D
        JM      TOOF3           ;HE GOES AWAY FROM HER (NO CARRY)
        CALL    TOOF4
        JNC     TOOF3
        LDAX    B               ;THE OTHER AXIS
        MOV     E, A
        INX     B
        LDAX    B
        MOV     D, A
        DCX     B
        LHLD    QY
        LDA     AXIS
        ORA     A
        JZ      TOOF2
        LHLD    QX
TOOF2:  MOV     A, L
        SUB     E
        MOV     L, A
        MOV     A, H
        SBB     D
        MOV     H, A
        CALL    TOOF4
TOOF3:  POP     D
        POP     H
        RET
TOOF4:  LXI     D, 384          ;CARRY: HL IS BETWEEN -1 1/2 AND +1 1/2 CELLS
        DAD     D
        MOV     A, H
        CPI     3
        RET
;
; MAP AT FRONT CELL E, OTHER CELL H. SIGN = WALL
;
CELL:   LDA     AXIS
        ORA     A
        MOV     A, E
        JZ      CELL1
        MOV     A, H            ;E IS THE ROW
        MOV     H, E
CELL1:  ADI     128
        MOV     L, A
        MOV     A, H
        ADI     WORLD
        MOV     H, A
        MOV     A, M
        DCR     A
        RZ
        ORI     80H             ;A WALL OR A BEETLE
        RET
;
; A = SIN A * SPEED
;
PACE:   DW      SINE
        MOV     D, A
        LDA     SPEED
        MOV     E, A
        DW      MULS
        DAD     H
        MOV     A, H
        RET
;
