; ---------------------------------------------------------------------
; TABLES TO THEIR PLACES
; ---------------------------------------------------------------------
;
TABLES: LXI     H, MOVES
TAB1:   MOV     A, M            ;ROWS
        ORA     A
        JZ      TAB3
        STA     COUNT
        INX     H
        MOV     A, M            ;BYTES PER ROW
        STA     COUNT+1
        INX     H
        MOV     E, M            ;FROM
        INX     H
        MOV     D, M
        INX     H
        MOV     C, M            ;TO
        INX     H
        MOV     B, M
        INX     H
        PUSH    H
TAB2:   PUSH    B
        LXI     H, SCR
        LDA     COUNT+1
        MOV     C, A
        MVI     B, 1
        DW      BLIT
        XTHL                    ;HL = TO
        XCHG
        XTHL                    ;DE = TO, FROM ON THE STACK
        PUSH    D
        LXI     H, SCR
        LDA     COUNT+1
        MOV     C, A
        MVI     B, 1
        DW      GRAB
        POP     B
        POP     D
        INR     B               ;NEXT PAGE
        LXI     H, COUNT
        DCR     M
        JNZ     TAB2
        POP     H
        JMP     TAB1
;
TAB3:   CALL    BARUP           ;7
        LDA     WHOIS           ;FROM NOW ON: NOBODY, THE SERVER, US, NOBODY ...
        STA     SERVER
        ORI     0F0H
        MVI     H, 1
        DW      MVCTX
        MVI     A, 0F1H
        INR     H
        DW      MVCTX
        MVI     C, 0C6H         ;HE UNPACKS THE PICTURES
        CALL    ASK
        CALL    BARUP           ;8
        LXI     H, UMAP         ;PAGES WITH TEXTURE COLUMNS, ALL FROM THE BASIC ONE
TAB4:   MOV     A, M
        ORA     A
        JZ      TAB6
        MOV     D, A
        MVI     E, 0
        INX     H
        MOV     A, M            ;FIRST COLUMN, + 15 IF MIRRORED
        INX     H
        PUSH    H
        MOV     B, A
        LXI     H, UBASE
TAB5:   MOV     A, M
        XRA     B
        STAX    D
        INR     E
        INR     L
        JNZ     TAB5
        POP     H
        JMP     TAB4
TAB6:   LXI     H, SHIFTD       ;THE MOVING DOOR, NOTHING BELOW IT
        LXI     D, DOORM-1
        MVI     A, 5FH
        MVI     C, 0
        CALL    LISTS
        LXI     H, SHIFTL       ;THE ELEVATOR, ITS LIGHTS COME IN AGAIN
        LXI     D, LIFTM-1
        MVI     A, 6FH
        MVI     C, 1
        CALL    LISTS
        XRA     A
        MVI     H, SHIFTL/256
        CALL    SLIDET
        LXI     D, DOORM-1      ;AND ALL DOORS THAT STAND STILL
        LXI     H, PGL
        MVI     B, 49
TAB7:   MOV     A, M
        INX     H
        PUSH    H
        MOV     H, A
        MVI     L, 2FH
        MVI     C, 16
        DW      DMA
        POP     H
        DCR     B
        JNZ     TAB7
        RET
;
; LISTS OF WHAT TO COPY INTO THE COLOR PAGES: 8 STEPS, 49 PIECES OF 16 BYTES. HL -> LISTS (A PAGE
; FOR EACH STEP), DE = PICTURE - 1, A = COLUMN - 1, C = 0: BLACK COMES IN FROM BELOW
;
LISTS:  STA     LISTC+1
        XCHG
        SHLD    LISTM+1
        XCHG
        MOV     A, C
        STA     LISTB+1
        LXI     B, TSH
LIST1:  PUSH    H
        LXI     D, PGL
        MVI     L, 0
LIST2:  LDAX    B
        INX     B
        PUSH    B
        MOV     C, A
        ORA     A
        JP      LIST3
LISTB:  MVI     A, 0
        ORA     A
        JNZ     LIST3
        LXI     B, DARK-1
        JMP     LIST4
LIST3:  MOV     A, C
        ANI     7FH
        PUSH    H
        MOV     L, A
        MVI     H, 0
        DAD     H
        DAD     H
        DAD     H
        DAD     H
LISTM:  LXI     B, 0
        DAD     B
        MOV     B, H
        MOV     C, L
        POP     H
LIST4:  MOV     M, C
        INX     H
        MOV     M, B
        INX     H
LISTC:  MVI     M, 0
        INX     H
        LDAX    D
        INX     D
        MOV     M, A
        INX     H
        POP     B
        MOV     A, L
        CPI     196
        JNZ     LIST2
        POP     H
        INR     H
        MOV     A, H
        ANI     7
        JNZ     LIST1
        RET
;
