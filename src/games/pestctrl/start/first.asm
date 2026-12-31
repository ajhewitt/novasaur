; ---------------------------------------------------------------------
; THE LAST RECORD THAT SAFESTART.ASM SENDS. RUNS AT 100H IN THE KERNEL BANK, BEFORE
; UNPACK.ASM: THAT ONE CHECKS EVERYTHING ELSE, THIS ONE CHECKS IT. THERE ARE TWO COPIES OF
; IT, THE FIRST THING AND THE LAST THING THAT WAS SENT. ARE THEY THE SAME? IF NOT, THE ONE
; WITH THE RIGHT SUM IS USED, AND THE TITLE SAYS "START CODE REPAIRED". IF BOTH ARE WRONG THE
; SCREEN TURNS RED.
;
; SET FROM OUTSIDE: TOP, SPARE, UPAGES (PLACE AND SIZE OF UNPACK.ASM), USUM (ITS SUM)
; ---------------------------------------------------------------------
VFILL   EQU     55EDH           ;VIDEO [HL], B ROWS, C COLUMNS = A
        ORG     100H
        LXI     H, TOP
        LXI     D, SPARE
SAME:   LDAX    D
        CMP     M
        JNZ     DIFF
        INR     E
        INR     L
        JNZ     SAME
        INR     D
        INR     H
        MOV     A, H
        CPI     TOP/256+UPAGES
        JNZ     SAME
        XRA     A               ;BOTH ARE FINE
        JMP     TOP
DIFF:   LXI     H, TOP
        CALL    GOOD
        JZ      USE
        LXI     H, SPARE
        CALL    GOOD
        JNZ     RED
        LXI     D, TOP
COPY:   MOV     A, M
        STAX    D
        INX     H
        INR     E
        JNZ     COPY
        INR     D
        MOV     A, D
        CPI     TOP/256+UPAGES
        JNZ     COPY
USE:    MVI     A, 1
        JMP     TOP
GOOD:   PUSH    H               ;SUM OF THE COPY AT HL
        MVI     B, UPAGES
        XRA     A
GOOD1:  ADD     M
        RLC
        INR     L
        JNZ     GOOD1
        INR     H
        DCR     B
        JNZ     GOOD1
        POP     H
        CPI     USUM
        RET
RED:    MVI     A, 7
        LXI     H, 5
        LXI     B, 160*256+160
        DW      VFILL
RED1:   JMP     RED1
