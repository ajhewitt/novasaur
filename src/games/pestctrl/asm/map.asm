; ---------------------------------------------------------------------
; AUTOMAP AND CLOCK, IN BOTH PICTURES
; ---------------------------------------------------------------------
;
WHERE:  LDA     XC
        MOV     C, A
        LDA     YC
        MOV     B, A
        LHLD    DOTAT           ;L = X, H = Y
        MOV     A, L
        CMP     C
        JNZ     WHERE1
        MOV     A, H
        CMP     B
        RZ
WHERE1: MVI     A, 1
        STA     NEWCEL
        PUSH    B
        MOV     B, H
        MOV     C, L
        MVI     A, 0A4H
        CALL    DOT             ;OFF
        POP     B
        MOV     H, B
        MOV     L, C
        SHLD    DOTAT
        LXI     H, SIGHTS
        CALL    PART8
        STA     SIGHT+1
        CALL    SMELL           ;HIS SCENT STAYS HERE
        LDA     NOW
        INR     A
        JNZ     WHERE2
        INR     A
WHERE2: STA     NOW
        MOV     M, A
        PUSH    B               ;WHAT CAN BE SEEN FROM HERE
        DCR     B
        CALL    ROW3
        INR     B
        CALL    ROW3
        INR     B
        CALL    ROW3
        POP     B
        MVI     A, 0FFH         ;AND THE PLAYER
;
; CELL C, B OF THE AUTOMAP IN COLOR A
;
DOT:    MOV     D, A
        MOV     A, C
        ADD     A
        ADI     MAPX
        MOV     L, A
        MOV     A, B
        ADI     MAPY
        MOV     H, A
        DW      VIDD
        INR     L
        DW      VIDD
        ADI     80
        MOV     H, A
        DW      VIDD
        DCR     L
        DW      VIDD
        RET
ROW3:   DCR     C
        CALL    SHOWC
        INR     C
        CALL    SHOWC
        INR     C
        CALL    SHOWC
        DCR     C
        RET
SHOWC:  MOV     A, B            ;SEEN[B*32+C]
        RRC
        RRC
        RRC
        MOV     H, A
        ANI     0E0H
        ADD     C
        MOV     L, A
        MOV     A, H
        ANI     3
        ADI     SEEN
        MOV     H, A
        MOV     A, M
        ORA     A
        RNZ
        INR     M
        MOV     A, B
        ADI     WORLD
        MOV     H, A
        MOV     A, C
        ADI     128
        MOV     L, A
        MOV     A, M
        MVI     D, 0C2H         ;THE ELEVATOR
        CPI     LIFTV
        JZ      SHOWC1
        MVI     D, 6FH          ;DOORS
        CPI     DOORV
        JNC     SHOWC1
        ORA     A
        MVI     D, 0BH
        JM      SHOWC1
        MVI     D, 0A4H
SHOWC1: MOV     A, D
        JMP     DOT
;
