; ---------------------------------------------------------------------
; WHERE ARE THEY ON THE SCREEN?
; ---------------------------------------------------------------------
;
; (NUMBERS THAT STAY THE SAME FOR THE WHOLE PICTURE GO INTO THE CODE)
;
ACTORS: LDA     ANG
        MOV     B, A
        MVI     A, 32
        SUB     B
        STA     FROM+1
        MOV     A, B            ;QUARTER WE LOOK INTO: 0 RIGHT, 1 DOWN, 2 LEFT, 3 UP
        ADI     32
        RLC
        RLC
        MOV     B, A
        ANI     1
        LXI     H, XC
        JZ      ACTR1
        LXI     H, YC
ACTR1:  ADI     XCELL
        STA     QPAGE+1
        MOV     A, B
        ANI     2
        MOV     A, M
        MVI     B, 0DAH         ;JC: SKIP THOSE BEFORE OUR CELL
        JZ      ACTR2
        INR     A
        MVI     B, 0D2H         ;JNC: SKIP THOSE BEHIND IT
ACTR2:  STA     QCELL+1
        MOV     A, B
        STA     QJUMP
        LXI     H, LIST*256
        SHLD    LAST1
        MVI     M, 0            ;NOTHING IS SMALLER
        MVI     L, NALL-1
QROOM:  MVI     H, ROOM
        MOV     A, M
SIGHT:  ANI     0               ;PARTS OF THE HALL THAT CAN BE SEEN FROM OUR CELL
        JZ      ACTR9
QPAGE:  MVI     H, XCELL
        MOV     A, M
QCELL:  CPI     0
QJUMP:  JC      ACTR9           ;AT OUR BACK
        MOV     A, L
        STA     THIS
        CALL    PLACE
        DW      VMAP            ;A = SIZE, HL = COLUMN
        ORA     A
        JZ      ACTR8           ;NOT IN THE PICTURE
        MOV     C, A
        XCHG
        LDA     THIS            ;COLUMN: DE
        MOV     L, A
        MVI     H, COLL
        MOV     M, E
        INR     H
        MOV     M, D
        LHLD    LAST1           ;ON THE LIST, THE SMALLEST FIRST
ACTI1:  MOV     A, M
        CMP     C
        JC      ACTI2
        MOV     B, A
        INR     L
        MOV     A, M
        INR     L
        MOV     M, B
        INR     L
        MOV     M, A
        MOV     A, L
        SUI     5
        MOV     L, A
        JMP     ACTI1
ACTI2:  INR     L
        INR     L
        MOV     M, C
        INR     L
        LDA     THIS
        MOV     M, A
        LXI     H, LAST1
        INR     M
        INR     M
        JMP     ACTR8
ACTR8:  LDA     THIS
        MOV     L, A
ACTR9:  DCR     L
        JP      QROOM
        RET
;
; DE, BC = PLACE OF NUMBER L, X AND Y
;
PLACE:  MVI     H, XCELL
        MOV     D, M
        INR     H
        MOV     B, M
        INR     H
        MOV     H, M
        MOV     A, L
        RRC
        RRC
        RRC
        ORA     A
        JM      PHASES
PHASEB: ADI     0               ;HOW FAR IT IS ON THE WAY TO THE NEXT CELL
        JMP     PLACE1
PHASES: ADI     0
PLACE1: MVI     E, 80H          ;FROM THE MIDDLE OF ITS CELL
        MOV     C, E
        DCR     H
        JM      WAYR
        JZ      WAYD
        DCR     H
        JZ      WAYL
        DCR     H
        JNZ     PLACE2
        CMA                     ;UP
        ADD     C
        MOV     C, A
        RC
        DCR     B
        RET
WAYL:   CMA
        ADD     E
        MOV     E, A
        RC
        DCR     D
        RET
WAYD:   ADD     C
        MOV     C, A
        RNC
        INR     B
        RET
WAYR:   ADD     E
        MOV     E, A
        RNC
        INR     D
        RET
PLACE2: MOV     A, H
        CPI     5
        RC                      ;IT STANDS IN THE MIDDLE
        MVI     H, XFR
        MOV     E, M
        INR     H
        MOV     C, M
        RET
;
; DRAW THEM, THE FARTHEST FIRST
;
DRAW:   LXI     H, LIST*256+2
DRAW1:  LDA     LAST1
        CMP     L
        RC
        MOV     A, M
        STA     DSIZE+1
        INR     L
        MOV     A, L
        STA     DNEXT+1
        MOV     L, M            ;L = ITS NUMBER
        MVI     H, KIND
        MOV     A, M
        CPI     3
        JNC     DRAW4           ;NEITHER BITER NOR SPITTER
        RAR                     ;CARRY: BITER
        MVI     A, BANK
        JC      DRAW1A
        LDA     QHERE
        ORA     A
        JNZ     DRAW11
        MVI     A, BANK-32
DRAW1A: STA     DBANK+1
        MVI     H, WAYS
        MOV     A, M
        CPI     4
        MVI     C, 16           ;STANDS: ARMS UP
        JNC     DRAW2
        RRC                     ;WALKS: WHICH WAY, SEEN FROM HERE?
        RRC
FROM:   ADI     0
        RLC
        RLC
        ANI     3
        ADD     A
        MOV     C, A
DRAW2:  LDA     BEATB           ;LEGS: FOUR STEPS PER CELL
        MOV     B, A
        MOV     A, L
        CPI     4
        JC      DRAW3
        LDA     BEATS
        MOV     B, A
DRAW3:  MOV     A, L
        RRC
        RRC
        RRC
        ADD     B
        ANI     40H
        RLC
        RLC
        ADD     C
        ADI     VIEWS&0FFH
        MOV     C, A
        MVI     A, VIEWS/256
        ACI     0
        MOV     B, A
        LDAX    B
        MOV     E, A            ;DE = PICTURE
DBANK:  MVI     D, BANK
DRAW5:  MVI     C, 0C2H
DRAW6:  MVI     H, COLL         ;HL = COLUMN OF ITS MIDDLE
        MOV     A, M
        INR     H
        MOV     H, M
        MOV     L, A
DSIZE:  MVI     B, 0
        CALL    ASKB
DNEXT:  LXI     H, LIST*256
        INR     L
        JMP     DRAW1
;
; THE QUEEN LEAVES ROOM FOR THREE PICTURES OF THE SPITTER: FROM THE FRONT, ARMS UP AND DEAD. IT IS
; MIRRORED FOR EVERY OTHER STEP
;
DRAW11: MVI     H, WAYS
        MOV     A, M
        CPI     4
        MVI     D, BANK-32      ;WALKS: IN HER BANK
        JC      DRAW12
        MVI     D, 0            ;STANDS, ARMS UP: IN THAT OF THE FLOATER
DRAW12: MOV     A, L
        RRC
        RRC
        RRC
        MOV     B, A
        LDA     BEATS
        ADD     B
        ANI     40H
        MVI     E, 128
        JZ      DRAW5
        MVI     E, 159
        JMP     DRAW5
DRAW4:  CPI     9
        JNC     DRAW8
        CPI     5
        JNC     DRAW7
        CPI     4               ;THOSE THAT FLY LOOK AT HIM ALL THE TIME. WINGS: 8 BEATS PER CELL
        MVI     D, 0            ;(THE FLOATER HAS THE FIRST BANK)
        MVI     C, 0C2H
        JNZ     DRAW4A
        MVI     D, BANK-32      ;(THE QUEEN THE ONE OF THE SPITTER, AND TWO HALVES)
        MVI     C, 0C4H
DRAW4A: MVI     H, VY           ;ABOUT TO SPIT?
        MOV     A, M
        ORA     A
        MVI     E, 0
        JZ      DRAW4B
        MVI     E, 64
        MOV     A, C            ;(THE QUEEN HOLDS HER WINGS STILL)
        CPI     0C4H
        JZ      DRAW6
DRAW4B: MOV     A, L
        RRC
        RRC
        RRC
        MOV     B, A
        LDA     BEATS
        ADD     B
        ANI     20H
        ADD     E
        MOV     E, A
        JMP     DRAW6
DRAW7:  ADI     (DBANKS-5)&0FFH ;A DEAD ONE
        MOV     C, A
        MVI     A, (DBANKS-5)/256
        ACI     0
        MOV     B, A
        LDAX    B
        MOV     D, A
        MVI     E, 160
        MVI     H, KIND
        MOV     A, M
        CPI     8
        JNZ     DRAW13
        MVI     C, 0C4H
        JMP     DRAW6
DRAW13: CPI     6
        JNZ     DRAW5
        LDA     QHERE
        ORA     A
        JZ      DRAW5
        MVI     E, 96           ;(A SPITTER ON HER FLOOR)
        JMP     DRAW5
DRAW8:  MOV     B, A            ;ANYTHING ELSE: FOUR PICTURES IN TURN
        SUI     9
        ADD     A
        ADD     A
        MOV     C, A
        MOV     A, B
        SUI     12
        CPI     2
        JNC     DRAW9
        MVI     H, LIFE         ;SPLASHES GET SMALLER
        MOV     A, M
        CPI     8
        MVI     A, 0
        JNC     DRAW10
        INR     A
        JMP     DRAW10
DRAW9:  LDA     BEATB
        RLC
        RLC
        RLC
        ANI     3
DRAW10: ADD     C
        ADI     THPIC&0FFH
        MOV     C, A
        MVI     A, THPIC/256
        ACI     0
        MOV     B, A
        LDAX    B
        MOV     E, A
        MVI     D, BANK-64
        MVI     H, KIND
        MOV     A, M
        CPI     13
        JNZ     DRAW5
        MVI     C, 0C4H         ;(THE BLAST IS THE LEFT HALF OF A PICTURE)
        JMP     DRAW6
;
; REQUEST C2 OR C4, INTO THE PICTURE THAT IS BEING DRAWN
;
ASKB:   LDA     BUF
        RLC
        RLC
        RLC
        ORA     C
        MOV     C, A
        JMP     ASK
;
; PICTURE [DE] INTO ROWS 0-55. A = SIZE, HL = COLUMN OF ITS MIDDLE
;
PICT:   MOV     B, A
        MVI     C, 0C2H
;
; REQUEST C TO THE SERVER, WITH B, D, E, H, L. HIS ANSWER COMES IN THE SAME REGISTERS
;
ASK:    CALL    TURN
ASK1:   LDA     SERVER
        DW      IPCSND
        ORA     A
        JZ      ASK3            ;HE DOES NOT LISTEN YET
ASK2:   DW      YIELD
        LDA     SERVER
        DW      IPCRCV
        ORA     A
        RZ
        CALL    TURN            ;HE NEEDS MORE TIME
        JMP     ASK2
ASK3:   DW      YIELD
        JMP     ASK
TURN:   PUSH    H               ;THE SEQUENCE STARTS OVER, HE COMES NEXT
        XRA     A
        MOV     H, A
        DW      MVCTX
        POP     H
        RET
;
; HL = -HL
;
NEG:    XRA     A
        SUB     L
        MOV     L, A
        MVI     A, 0
        SBB     H
        MOV     H, A
        RET
;
