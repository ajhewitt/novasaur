; ---------------------------------------------------------------------
; ONE PICTURE AND FOUR THINGS MUST COME OUT EXACTLY AS CALCULATED ON THE PC.
; IF THEY DO NOT, THE PANEL SAYS SO. (ALL INTO ROWS 0-55, WHICH ARE NOT ON SCREEN)
; ---------------------------------------------------------------------
;
TEST:   LXI     H, SAMPLES
TEST2:  MOV     A, M
        ORA     A
        JZ      TEST3
        INX     H
        MOV     C, M
        INX     H
        MOV     E, M
        INX     H
        MOV     D, M
        INX     H
        PUSH    H
        MOV     L, C
        MVI     H, 0
        CALL    PICT
        POP     H
        JMP     TEST2
TEST3:  LXI     D, BUGSUM
        JMP     TOTAL
REPORT: PUSH    D
        LXI     H, 70*256+8
        CALL    TEXT
        POP     D
        LXI     H, 150*256+8
        JMP     TEXT
;
; AN RST. THIS PROGRAM HAS NONE, SO IT HAS LOST ITS WAY: SAY WHERE, AND THE NEXT WORD ON THE
; STACK, AND STOP
;
LOST:   POP     B
        POP     D
        LXI     SP, STACK
        LXI     H, TLOSTN
        MOV     A, B
        CALL    HEX
        MOV     A, C
        CALL    HEX
        INX     H
        MOV     A, D
        CALL    HEX
        MOV     A, E
        CALL    HEX
        LXI     D, TLOST
        CALL    REPORT
LOST1:  JMP     LOST1
HEX:    PUSH    PSW
        RRC
        RRC
        RRC
        RRC
        CALL    HEX1
        POP     PSW
HEX1:   ANI     15
        ADI     90H
        DAA
        ACI     40H
        DAA
        MOV     M, A
        INX     H
        RET
;
; SUM OF ALL PIXELS, ADDED UP AFTER EVERY ROW. ZERO IF IT IS DE
;
TOTAL:  PUSH    D
        LXI     H, 0
        SHLD    SUM
        LXI     H, 5
        XRA     A
TOT1:   PUSH    H
        PUSH    PSW
        LXI     D, ROWBUF
        LXI     B, 1*256+160
        DW      GRAB
        POP     PSW
        LXI     H, ROWBUF
        MVI     C, 40
TOT2:   ADD     M
        INR     L
        ADD     M
        INR     L
        ADD     M
        INR     L
        ADD     M
        INR     L
        DCR     C
        JNZ     TOT2
        LHLD    SUM
        MOV     C, A
        ADD     L
        MOV     L, A
        JNC     TOT3
        INR     H
TOT3:   DAD     H
        JNC     TOT4
        INX     H
TOT4:   SHLD    SUM
        MOV     B, C
        POP     H
        INR     H
        MOV     A, H
        CPI     56
        MOV     A, B
        JNZ     TOT1
        POP     D
        LHLD    SUM
        MOV     A, L
        CMP     E
        RNZ
        MOV     A, H
        CMP     D
        RET
;
