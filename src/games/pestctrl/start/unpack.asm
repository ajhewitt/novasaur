; ---------------------------------------------------------------------
; RUNS IN THE KERNEL BANK AT DE00, SENT THERE BY LOADER.ASM, CHECKED BY FIRST.ASM: SHOWS
; THE PAGE WITH THE KEYS (VIDEO MODE 8), LOOKS FOR THE CONTEXT IN WHICH THE LOADER WAITS AS A SERVER, ASKS
; IT FOR THE PACKED PROGRAM, PUTS SAMPLES AND SONGS INTO VIDEO MEMORY, UNPACKS THE PROGRAM TO
; 100H, CHECKS IT AND STARTS IT
;
; EVERY STEP ADDS A BLOCK TO THE BAR IN THE LAST LINE:
;       1       THE PAGE IS THERE
;       2       THE PACKED PROGRAM HAS ARRIVED UNCHANGED
;       3       SAMPLES AND SONGS ARE IN THEIR PLACES
;       4       THE PROGRAM IS UNPACKED
;       5       EVERY PAGE OF IT HAS THE RIGHT SUM. THE PROGRAM ADDS THE REST
; INSTEAD OF LOADING THE PAGE CAN SAY:
;       NO ANSWER       THE LOADER IS NOT THERE
;       COPY PP NN      NN PAGES OF THE PACKED PROGRAM ARE WRONG, PP IS THE FIRST (HEX). IT ASKS
;                       FOR THEM AGAIN
;       PAGE PP NN      THE SAME FOR THE PROGRAM. IT IS UNPACKED AGAIN
;       LOST PPPP SSSS  THE PROGRAM LOST ITS WAY AND MET AN RST BEFORE PPPP. SSSS WAS THE NEXT
;                       WORD ON THE STACK
; AND IN PLACE OF THE LAST TWO KEYS:
;       START CODE REPAIRED     ONE OF THE TWO COPIES OF THIS PROGRAM WAS DAMAGED
;       LAST START: STEP N      THE START BEFORE THIS ONE STOPPED AFTER STEP N. THE NUMBER
;                       IS KEPT AT E600, THE KERNEL DOES NOT CLEAR THAT PLACE
;
; SET FROM OUTSIDE: TOP (WHERE THIS PROGRAM STANDS), PAGES (OF THE PROGRAM), PACKED (PAGES OF
; EVERYTHING PACKED), SNDP (PAGES OF THE PACKED SAMPLES, THEY COME FIRST), RES AND SAMPLE (FIRST ROWS OF
; SAMPLES BEFORE AND BEHIND THE RING), SIDE (FIRST COLUMN OF THE SONG TABLES), SROWS (THEIR ROWS), SIDEP (THEIR
; FIRST PAGE), FRONT (THE LINES OF THE TITLE), SUMS (OF ALL PAGES OF THE PROGRAM), PSUMS (OF THE
; PACKED PAGES), ROWS (WHICH PAGE OF SAMPLES GOES INTO WHICH ROW), SIGN (FOUR LETTERS AT THE END
; OF THE LAST RECORD, WHICH STILL STANDS IN THE SHARED MEMORY OF THE LOADER'S CONTEXT)
; ---------------------------------------------------------------------
VFILL   EQU     55EDH           ;VIDEO [HL], B ROWS, C COLUMNS = A
GLYPH   EQU     50DDH           ;A = ROW B OF CHARACTER C
VIDD    EQU     72DDH           ;VIDEO [HL] = D
BLIT    EQU     56EDH           ;VIDEO [HL] = MEMORY [DE], B ROWS, C COLUMNS
GRAB    EQU     58EDH           ;MEMORY [DE] = VIDEO [HL]
DMA     EQU     12DDH           ;C BYTES [DE+1] -> [HL+1]
MVCTX   EQU     04DDH           ;SEQUENCE OF CONTEXTS: PLACE H = A, START OVER
YIELD   EQU     06EDH           ;UNTIL IT IS OUR TURN AGAIN
IPCSND  EQU     08DDH           ;REGISTERS -> CONTEXT A
IPCRCV  EQU     09DDH           ;ANSWER OF CONTEXT A -> REGISTERS
SHMRD   EQU     18DDH           ;E = BYTE D OF THE SHARED MEMORY OF CONTEXT A
VSTART  EQU     30H
STACK   EQU     0F000H
BOX     EQU     0E600H          ;0A5H, LAST STEP, ITS COMPLEMENT
SERVER  EQU     0E603H          ;CONTEXT OF THE LOADER
HALVES  EQU     0F1H            ;PAGE WITH EVERY BYTE OF TWO SAMPLES AT HALF THE LEVEL
;
        ORG     TOP
        LXI     SP, STACK
        STA     FIXED
        MVI     A, 0C3H         ;RST 2-7 ALL LEAD TO 38H
        STA     38H
        LXI     H, LOST
        SHLD    39H
        XRA     A
        LXI     H, 80*256
        LXI     B, 80*256+200
        DW      VFILL
        MVI     A, 79           ;ROWS 80-159 ON SCREEN
        OUT     VSTART
        LXI     D, FRONT
        CALL    LINES
        CALL    OLDBOX
        CALL    STEP            ;1
;
; WHO HAS SENT US? HIS LAST RECORD IS STILL IN HIS SHARED MEMORY
;
        MVI     B, 3
FIND1:  LXI     H, SIGN
        MVI     D, 124
FIND2:  MOV     A, B
        DW      SHMRD
        MOV     A, E
        CMP     M
        JNZ     FIND3
        INX     H
        INR     D
        JP      FIND2
        MOV     A, B            ;ALL FOUR LETTERS
        STA     SERVER
        ORI     0F0H            ;FROM NOW ON: NOBODY, THE SERVER, US, NOBODY ...
        MVI     H, 1
        DW      MVCTX
        MVI     A, 0F1H
        INR     H
        DW      MVCTX
        JMP     THERE
FIND3:  DCR     B
        JNZ     FIND1
SILENT: LXI     D, TNOONE
        CALL    LINES
        JMP     STOP1
;
THERE:  MVI     C, 0C0H
        CALL    ASK
        SHLD    BODY
MORE:   LHLD    BODY            ;THE PACKED PROGRAM, 8K AT ONCE, THROUGH VIDEO MEMORY
        LXI     D, TOP-PACKED*256
        MVI     A, PACKED
MORE1:  STA     TOGO
        CPI     32
        JC      MORE2
        MVI     A, 32
MORE2:  ADD     A
        MOV     B, A
        PUSH    D
        PUSH    B
        XCHG
        LXI     H, 0A000H
        MVI     C, 0C1H
        CALL    ASK             ;DE COMES BACK BEHIND THE BYTES HE READ
        POP     B
        XTHL                    ;HL = WHERE IT GOES
        XCHG
        XTHL                    ;KEEP HIS PLACE
        LXI     H, 0A000H
        MVI     C, 128
        DW      GRAB
        POP     H
        LDA     TOGO
        SUI     32
        JC      MORE3
        JNZ     MORE1
;
MORE3:  XRA     A
        STA     COUNT
        MVI     B, PACKED
        LXI     H, TOP-PACKED*256
        LXI     D, PSUMS
        CALL    CHECK
        JZ      GOOD
        LXI     D, TCOPY
        CALL    WRONG
        JMP     MORE
GOOD:   CALL    STEP            ;2
;
        LXI     D, TOP-PACKED*256-1 ;THE SAMPLES GO TO 100H FIRST
        LXI     H, 0FFH
        CALL    UNPACK
        LXI     H, HALVES*256
HALF1:  MOV     A, L            ;THE SAMPLES ARE POWERS OF 2: HALF THE LEVEL IS THE CODE
        CALL    HALF            ;NEXT TO IT, TOWARDS 0
        MOV     B, A
        MOV     A, L
        CALL    SWAP
        CALL    HALF
        CALL    SWAP
        ORA     B
        MOV     M, A
        INR     L
        JNZ     HALF1
        LXI     D, ROWS         ;EFFECTS: UP TO AF
        LXI     H, RES*256
ROWS1:  LDAX    D               ;PAGE - 1 (A ROW OF BLIT MUST STAY IN ONE PAGE)
        INX     D
        PUSH    D
        PUSH    H
        INR     A
        JNZ     ROWS3
        LDA     PAGE            ;0FFH: THE LAST PAGE AGAIN, AT HALF THE LEVEL
        MOV     H, A
        MVI     L, 0
        MVI     D, HALVES
ROWS2:  MOV     E, M
        LDAX    D
        MOV     M, A
        INR     L
        JNZ     ROWS2
        MOV     A, H
ROWS3:  STA     PAGE
        MOV     D, A
        MVI     E, 0
        POP     H
        PUSH    H
        LXI     B, 1*256+240
        DW      BLIT
        POP     H
        POP     D
        INR     H
        MOV     A, H
        CPI     0B0H            ;B0-B3 BELONG TO THE 3D VIEW, THEN COMES THE RING. SAMPLE: BEHIND IT
        JNZ     ROWS4
        MVI     H, SAMPLE
ROWS4:  MOV     A, H
        ORA     A
        JNZ     ROWS1
        LXI     H, SIDE         ;THE SONGS STAND BESIDE THE PICTURES
        LXI     D, SIDEP*256
SONG1:  PUSH    D
        PUSH    H
        LXI     B, 1*256+40
        DW      BLIT
        POP     H
        POP     D
        MOV     A, E
        ADI     40
        MOV     E, A
        CPI     240
        JNZ     SONG2
        MVI     E, 0
        INR     D
SONG2:  INR     H
        MOV     A, H
        CPI     SROWS
        JNZ     SONG1
        CALL    STEP            ;3
;
AGAIN:  LXI     D, TOP-PACKED*256+SNDP*256-1
        LXI     H, 0FFH
        CALL    UNPACK
        CALL    STEP            ;4
        MVI     B, PAGES
        LXI     H, 100H
        LXI     D, SUMS
        CALL    CHECK
        PUSH    PSW
        CZ      STEP            ;5
        POP     PSW
        JZ      100H
        LXI     D, TPAGE
        CALL    WRONG
        LXI     H, BAR          ;ONE STEP BACK
        MOV     A, M
        SUI     8
        MOV     M, A
        LXI     H, BOX+1
        DCR     M
        INX     H
        INR     M
        XRA     A
        STA     COUNT
        JMP     AGAIN
STOP1:  JMP     STOP1
;
; REQUEST C TO THE SERVER, WITH B, D, E, H, L. HIS ANSWER COMES IN THE SAME REGISTERS
;
ASK:    CALL    TURN
ASK1:   LDA     SERVER
        DW      IPCSND
        ORA     A
        JNZ     ASK2
        PUSH    H               ;HE DOES NOT LISTEN (YET)
        LXI     H, TRIES
        DCR     M
        POP     H
        JZ      SILENT
        CALL    TURN
        DW      YIELD
        JMP     ASK
ASK2:   DW      YIELD
        LDA     SERVER
        DW      IPCRCV
        ORA     A
        RZ
        CALL    TURN            ;HE NEEDS MORE TIME
        JMP     ASK2
TURN:   PUSH    H
        XRA     A
        MOV     H, A
        DW      MVCTX
        POP     H
        RET
TRIES:  DB      200
BODY:   DW      0
TOGO:   DB      0
;
; LOWER SAMPLE OF A AT HALF THE LEVEL
;
HALF:   ANI     15
        RZ
        CPI     8
        JC      HALF2
        INR     A
        ANI     15
        RET
HALF2:  DCR     A
        RET
SWAP:   RRC
        RRC
        RRC
        RRC
        RET
PAGE:   DB      0
;
; DE -> PACKED BYTES - 1, HL -> WHERE THEY GO - 1
;       0               END
;       1-3F            THAT MANY BYTES FOLLOW
;       40-7F, D (2)    COPY OF 2-65 BYTES THAT CAME D+1 BYTES BEFORE
;       80-FF, D (1)    COPY OF 2-129 BYTES
;
UNPACK: INX     D
        LDAX    D
        ORA     A
        JM      UNP3
        RZ
        CPI     40H
        JNC     UNP1
        MOV     C, A
        DW      DMA
        JMP     UNPACK
UNP1:   SUI     3EH
        MOV     C, A
        INX     D
        LDAX    D
        MOV     B, A
        INX     D
        LDAX    D
UNP2:   PUSH    D               ;DE = HL - (A, B) - 1
        CMA
        MOV     D, A
        MOV     A, B
        CMA
        MOV     E, A
        XCHG
        DAD     D
        XCHG
        DW      DMA
        POP     D
        JMP     UNPACK
UNP3:   SUI     7EH
        MOV     C, A
        INX     D
        LDAX    D
        MOV     B, A
        XRA     A
        JMP     UNP2
;
; TEXT [DE] WITH THE FIRST WRONG PAGE AND HOW MANY
;
WRONG:  PUSH    D
        LXI     H, 7
        DAD     D
        LDA     FIRST
        CALL    HEX
        INX     H
        LDA     COUNT
        CALL    HEX
        POP     D
        JMP     LINES
;
; A -> TWO DIGITS [HL]
;
HEX:    PUSH    PSW
        CALL    SWAP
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
; ONE MORE BLOCK. THE NUMBER OF THE STEP IS ALSO KEPT FOR THE NEXT START
;
STEP:   LXI     H, BOX+1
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
BAR:    DW      154*256+72
;
; DID THE LAST START STOP SOMEWHERE? WAS THIS PROGRAM DAMAGED?
;
OLDBOX: LXI     H, BOX
        MOV     A, M
        MVI     M, 0A5H
        INX     H
        MOV     B, M
        MVI     M, 0
        INX     H
        MOV     C, M
        MVI     M, 0FFH
        CPI     0A5H
        JNZ     OLDB1
        MOV     A, B
        XRA     C
        INR     A
        JNZ     OLDB1           ;SOMETHING ELSE STANDS THERE
        ORA     B
        JZ      OLDB1
        LXI     H, TLASTN
        CALL    HEX1
        LXI     D, TLAST
        CALL    LINES
OLDB1:  LDA     FIXED
        ORA     A
        RZ
        LXI     D, TFIXED
        JMP     LINES
FIXED:  DB      0
;
; THE PROGRAM HAS LOST ITS WAY
;
LOST:   POP     B
        POP     D
        LXI     SP, STACK
        LXI     H, TLOST+9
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
        CALL    LINES
        JMP     STOP1
;
; ARE B PAGES [HL] RIGHT? DE -> THEIR SUMS. ZERO IF THEY ARE
;
CHECK:  SHLD    FROM
        LXI     H, 0
        SHLD    FIRST
        DAD     SP
        SHLD    OLDSP
        LHLD    FROM
        SPHL
        XCHG
CHECK1: MVI     C, 16
        XRA     A
CHECK2: POP     D
        ADD     D
        ADD     E
        POP     D
        ADD     D
        ADD     E
        POP     D
        ADD     D
        ADD     E
        POP     D
        ADD     D
        ADD     E
        POP     D
        ADD     D
        ADD     E
        POP     D
        ADD     D
        ADD     E
        POP     D
        ADD     D
        ADD     E
        POP     D
        ADD     D
        ADD     E
        DCR     C
        JNZ     CHECK2
        CMP     M
        INX     H
        JZ      CHECK4
        XCHG
        LXI     H, COUNT
        INR     M
        MOV     A, M
        CPI     1
        JNZ     CHECK3
        LXI     H, 0
        DAD     SP
        DCR     H
        MOV     A, H
        STA     FIRST
CHECK3: XCHG
CHECK4: DCR     B
        JNZ     CHECK1
        LHLD    OLDSP
        SPHL
        LDA     COUNT
        ORA     A
        RET
FIRST:  DB      0
COUNT:  DB      0
FROM:   DW      0
OLDSP:  DW      0
;
; LINES: ROW - 80, COLUMN, TEXT, 0, ... 0FFH. IN THE TEXT 1: COLOR, 5: LARGE LETTERS FROM HERE ON,
; 6: A BOX: COLOR, ROWS, COLUMNS. NO LETTER IS EVER WRITTEN OUTSIDE THE PICTURE, THE KERNEL KEEPS
; ITS OWN DATA THERE
;
LINES:  LDAX    D
        INX     D
        CPI     0FFH
        RZ
        ADI     80
        MOV     H, A
        LDAX    D
        INX     D
        MOV     L, A
        LXI     B, 101H
SIZE:   MOV     A, C
        STA     DOTS+1
        STA     DOTS+2
CHAR:   LDAX    D
        INX     D
        ORA     A
        JZ      LINES
        LXI     B, 202H
        CPI     5
        JZ      SIZE
        CPI     1
        JZ      COLOR
        CPI     6
        JZ      BOXED
        MOV     C, A
        MOV     A, L
        CPI     158
        RNC
        MOV     A, H
        SUI     80
        CPI     73
        RNC
        PUSH    D
        LDA     DOTS+1          ;(LARGE LETTERS CLEAR NOTHING)
        CPI     1
        JNZ     CLEAR
        PUSH    B
        PUSH    H
        XRA     A
        LXI     B, 808H
        DW      VFILL
        POP     H
        POP     B
CLEAR:  MVI     B, 0
        LDA     INK
        MOV     D, A
        LDA     DOTS+1
        MOV     E, A
        PUSH    H
ROW:    PUSH    H
        DW      GLYPH
        DCR     E
        JZ      SMALL
        ORA     A
DOT:    PUSH    PSW
        JP      DOT1
        PUSH    B
        PUSH    H
        MOV     A, D
        PUSH    D
DOTS:   LXI     B, 101H
        DW      VFILL
        POP     D
        POP     H
        POP     B
DOT1:   INR     L
        INR     L
        POP     PSW
        ADD     A
        JNZ     DOT
        JMP     ROW1
SMALL:  ORA     A
SMAL1:  JP      SMAL2
        DW      VIDD
SMAL2:  INR     L
        ADD     A
        JNZ     SMAL1
ROW1:   POP     H
        INR     E
        MOV     A, E
        ADD     H
        MOV     H, A
        INR     B
        MOV     A, B
        CPI     7
        JNZ     ROW
        POP     H
        LDA     DOTS+1
        ADD     A
        ADD     A
        ADD     A
        ADD     L
        MOV     L, A
        POP     D
        JMP     CHAR
COLOR: LDAX    D
        INX     D
        STA     INK
        JMP     CHAR
BOXED:  LDAX    D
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
        JMP     CHAR
INK:    DB      0FFH
TPAGE:  DB      72, 5, 'PAGE 00 00  ', 0, 0FFH
TCOPY:  DB      72, 5, 'COPY 00 00  ', 0, 0FFH
TLOST:  DB      72, 5, 1, 5FH, 'LOST 0000 0000', 0, 0FFH
TFIXED: DB      50, 5, 'START CODE REPAIRED ', 0, 0FFH
TLAST:  DB      59, 5, 'LAST START: STEP '
TLASTN: DB      '0  ', 0, 0FFH
TNOONE: DB      72, 5, 'NO ANSWER   ', 0, 0FFH
