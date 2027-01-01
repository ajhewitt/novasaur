; ---------------------------------------------------------------------
; STATUS PANEL
; ---------------------------------------------------------------------
;
; EMPTY BOARD AT HL. HL -> SECOND ROW
;
BOARD:  PUSH    H
        MVI     A, 0A4H         ;BRIGHT LINE, THEN THE BOARD
        LXI     B, 1*256+160
        DW      VFILL
        POP     H
        INR     H
        PUSH    H
        MVI     A, 49H
        LXI     B, 23*256+160
        DW      VFILL
        POP     H
        RET
;
PANEL:  LXI     H, 56*256+5
        CALL    PANEL1
        LXI     H, 136*256+5
PANEL1: CALL    BOARD
        PUSH    H
        MVI     L, MAPX-2
        XRA     A
        LXI     B, 23*256+52
        DW      VFILL
        POP     H
        RET
;
; TEXT [DE] AT HL
;
TEXT:   LDAX    D
        INX     D
        ORA     A
        RZ
        CPI     1               ;1: COLOR
        JZ      TEXT1
        CPI     5               ;5: LARGE LETTERS, 6: A BOX
        JZ      LARGE
        CPI     6
        JZ      TEXT2
        MOV     C, A
        CALL    PUTC
        JMP     TEXT
TEXT1:  LDAX    D
        INX     D
        STA     INK+1
        JMP     TEXT
TEXT2:  LDAX    D
        INX     D
        PUSH    PSW
        LDAX    D
        INX     D
        MOV     B, A
        LDAX    D
        INX     D
        MOV     C, A
        POP     PSW
        PUSH    D
        PUSH    H
        DW      VFILL
        POP     H
        POP     D
        JMP     TEXT
;
; LARGE LETTERS, TWICE AS WIDE AND HIGH. THEY DO NOT CLEAR WHAT IS BEHIND THEM
;
LARGE:  LDAX    D
        INX     D
        ORA     A
        RZ
        CPI     1
        JNZ     LARG1
        LDAX    D
        INX     D
        STA     INK+1
        JMP     LARGE
LARG1:  PUSH    D
        MOV     C, A
        MVI     B, 0
        PUSH    H
LARG2:  PUSH    H
        DW      GLYPH
        ORA     A
LARG3:  JP      LARG4
        PUSH    PSW
        PUSH    B
        PUSH    H
        LDA     INK+1
        LXI     B, 202H
        DW      VFILL
        POP     H
        POP     B
        POP     PSW
LARG4:  INR     L
        INR     L
        ADD     A
        JNZ     LARG3
        POP     H
        INR     H
        INR     H
        INR     B
        MOV     A, B
        CPI     7
        JNZ     LARG2
        POP     H
        MOV     A, L
        ADI     16
        MOV     L, A
        POP     D
        JMP     LARGE
;
; ONE MORE BLOCK FOR THE BAR BELOW THE TITLE
;
BARUP:  LXI     H, BOX+1        ;THE NUMBER OF THE STEP, AS IN UNPACK.ASM
        INR     M
        INX     H
        DCR     M
        LHLD    BAR
        MVI     A, 3FH
        LXI     B, 306H
        DW      VFILL
        LXI     H, BAR
        MOV     A, M
        ADI     8
        MOV     M, A
        RET
BAR:    DW      154*256+112
;
; LINES [DE] ON BLACK, FOR THE PICTURE FROM ROW B ON: ROW, COLUMN, TEXT, ... 0FFH
;
TITLE:  XRA     A
        STA     INK
TITL1:  LDAX    D
        INX     D
        CPI     0FFH
        JZ      TITL2
        ADD     B
        MOV     H, A
        LDAX    D
        INX     D
        MOV     L, A
        PUSH    B
        CALL    TEXT
        POP     B
        JMP     TITL1
TITL2:  MVI     A, 49H
        STA     INK
        RET
;
; CHARACTER C AT HL IN COLORS INK. HL -> NEXT PLACE
;
PUTC:   PUSH    D
        PUSH    B
        PUSH    H
        LDA     INK
        LXI     B, 808H
        DW      VFILL
        POP     H
        POP     B
        LDA     INK+1
        MOV     D, A
        MVI     B, 0
PUTC1:  PUSH    H
        DW      GLYPH
        ORA     A
PUTC2:  JP      PUTC3
        DW      VIDD
PUTC3:  INR     L
        ADD     A
        JNZ     PUTC2
        POP     H
        INR     H
        INR     B
        MOV     A, B
        CPI     8
        JNZ     PUTC1
        MOV     A, H
        SUI     8
        MOV     H, A
        MOV     A, L
        ADI     8
        MOV     L, A
        POP     D
        RET
;
