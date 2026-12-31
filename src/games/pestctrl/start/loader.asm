; ---------------------------------------------------------------------
; SAFE START AND PICTURE SERVER FOR PROGRAMS SENT AS RAW BYTES (XFER /R)
;
; THE FILE:  1296 ZEROS, WHICH ARE NOPS
;            FIRST PART, RUNS AT ANY ADDRESS (BELOW)
;            THIS PART, RUNS AT RUN
;            THE PACKED PROGRAM: SAMPLES, THEN CODE AND TABLES (PROGP PAGES)
;            THE PACKED PICTURES, FLOORS AND MORE SOUNDS (PICSP PAGES)
;            128 ZEROS
;
; BYTES MISSING AT THE START ONLY SHORTEN THE NOPS. THE FIRST PART FINDS OUT WHERE
; IT IS AND MOVES THIS PART TO RUN:
;
;       WRITES 80H: MOV A,M / STAX D / INX H / INX D / DCX B / MOV A,B / ORA C /
;                   JNZ 80H / JMP RUN
;              90H: POP H / PCHL
;       CALL    90H             ;HL = HERE, THE ADDRESS OF THE NEXT LINE
;       SHLD    LOADED
;       LXI     B, (START OF THIS PART) - HERE
;       DAD     B
;       LXI     B, (LENGTH OF THIS PART)
;       LXI     D, RUN
;       JMP     80H
;
; THIS PART CHECKS ITSELF, EVERYTHING THAT IS PACKED AND THE VERSION OF THE FIRMWARE. THEN IT
; SENDS TO THE KERNEL BANK, RECORD BY RECORD AS CALL 3CH DOES:
;       DE00    UNPACK.ASM
;       200H    UNPACK.ASM ONCE MORE
;       100H    FIRST.ASM. AFTER THIS ONE THE KERNEL BANK STARTS ANEW
;
; THIS CONTEXT KEEPS ITS MEMORY AND WAITS FOR AN ANSWER THAT NEVER COMES FROM THE KERNEL, BUT
; FROM THE PROGRAM THAT RUNS THERE NOW: FROM THEN ON THIS IS ITS SERVER, IN THE SAME WAY AS
; DISK.ASM SERVES THE KERNEL. NOTHING EVER CROSSES A BANK: REQUESTS COME AS REGISTERS (IPCSND),
; ANSWERS GO BACK THE SAME WAY (CMDSND), PICTURES GO TO VIDEO MEMORY, WHICH IS SHARED
;
; SET FROM OUTSIDE: RUN, HERE (ADDRESS IN A WHOLE FILE), TOBODY (PACKED PROGRAM - HERE), PROGP,
; PICSP, MODE, NEEDS (FIRMWARE ID), WANTED (SUM OF ALL THAT IS PACKED), PARTSUM (SUM OF THIS PART
; FROM PART TO PARTEND), MNAME (THE NAME), STUB (UNPACK.ASM, ASSEMBLED), FIRST (FIRST.ASM,
; ASSEMBLED), TOP, SPARE, UPAGES (PLACES AND SIZE OF UNPACK.ASM), PICSTO (WHERE THE PACKED
; PICTURES HAVE TO STAND BEFORE THEY ARE UNPACKED TO ADDRESS 0), HIGHP (PACKED BYTES OF THE LONG
; EFFECTS, WHICH COME FIRST, AND WHAT FILLS UP THE LAST PAGE)
; ---------------------------------------------------------------------
BDOS    EQU     5
HWSTAT  EQU     51DDH           ;A = KEYBOARD, PLATFORM, FIRMWARE ID
RECSEND EQU     0AEDH           ;128 BYTES [DE] -> SHARED MEMORY
CMDSND  EQU     05DDH           ;MESSAGE TO THE KERNEL
DMA     EQU     12DDH           ;C BYTES [DE+1] -> [HL+1]
BLIT    EQU     56EDH           ;VIDEO [HL] = MEMORY [DE], B ROWS, C COLUMNS
VSPR    EQU     59DDH           ;PICTURE [DE], A = SIZE, HL = COLUMN OF ITS MIDDLE, B = 0: ROWS 0-55
LOADED  EQU     92H             ;THE FIRST PART LEAVES ITS ADDRESS HERE
STACK   EQU     0EC00H          ;BELOW BDOS, OVER THE CCP
SPLACE  EQU     0F000H          ;ONE PAGE FOR EXCHANGING THINGS (BDOS IS NOT NEEDED ANY MORE)
HIGH    EQU     0F100H          ;AND THE REST FOR THE LONG EFFECTS
;
        ORG     RUN
        LXI     SP, STACK
        LXI     H, PART         ;FIRST THIS PART ITSELF
        LXI     B, PARTEND-PART
        LXI     D, 0
SELF:   MOV     A, M            ;SUM IN DE, TURNED BY ONE BIT AFTER EVERY BYTE
        INX     H
        ADD     E
        MOV     E, A
        MVI     A, 0
        ADC     D
        MOV     D, A
        ADD     A
        MOV     A, E
        RAL
        MOV     E, A
        MOV     A, D
        RAL
        MOV     D, A
        DCX     B
        MOV     A, B
        ORA     C
        JNZ     SELF
        MOV     A, M            ;THE SUM IT SHOULD HAVE STANDS BEHIND IT
        INX     H
        CMP     E
        JNZ     DAMAGE
        MOV     A, M
        CMP     D
        JZ      PART
DAMAGE: LXI     D, MDAM
        MVI     C, 9
        CALL    BDOS
        JMP     0
MDAM:   DB      'This copy was damaged on the way. Please send it again.', 13, 10, '$'
;
PART:   LXI     D, MNAME
        CALL    PRINT
        LHLD    LOADED          ;HOW MANY BYTES ARE MISSING?
        XCHG
        LXI     H, HERE
        MOV     A, L
        SUB     E
        MOV     L, A
        MOV     A, H
        SBB     D
        MOV     H, A
        PUSH    D
        LXI     D, MLOST
        JP      MISS
        XRA     A               ;NEGATIVE: BYTES IN FRONT OF THE FILE
        SUB     L
        MOV     L, A
        MVI     A, 0
        SBB     H
        MOV     H, A
        LXI     D, MMORE
MISS:   MOV     A, H
        ORA     L
        JZ      WHOLE
        PUSH    D
        CALL    DEC
        POP     D
        CALL    PRINT
WHOLE:  POP     D
        LXI     H, TOBODY
        DAD     D
        SHLD    BODY
        MVI     B, PROGP+PICSP  ;THE SUMS OF ALL PAGES, TURNED BY ONE BIT AFTER EACH
        LXI     D, 0
        XCHG
        SHLD    SUM
        XCHG
CHECK:  XRA     A
        MVI     C, 32
CHECK1: ADD     M
        INX     H
        ADD     M
        INX     H
        ADD     M
        INX     H
        ADD     M
        INX     H
        ADD     M
        INX     H
        ADD     M
        INX     H
        ADD     M
        INX     H
        ADD     M
        INX     H
        DCR     C
        JNZ     CHECK1
        XCHG
        LHLD    SUM
        ADD     L
        MOV     L, A
        JNC     CHECK2
        INR     H
CHECK2: DAD     H               ;WHERE A PAGE IS COUNTS TOO
        JNC     CHECK3
        INX     H
CHECK3: SHLD    SUM
        XCHG
        DCR     B
        JNZ     CHECK
        LHLD    SUM
        LXI     D, WANTED
        MOV     A, L
        CMP     E
        JNZ     DAMAGE
        MOV     A, H
        CMP     D
        JNZ     DAMAGE
        XRA     A               ;STAYS 0 ON FIRMWARE WITHOUT IT
        DW      HWSTAT
        ANI     7FH             ;WITH OR WITHOUT A KEYBOARD. BIT 6 IS ALWAYS 1
        LXI     D, MOLD
        CPI     40H+NEEDS
        JC      STOP
        LXI     D, MOTHER
        CPI     50H             ;BITS 5 AND 4 ARE THE PLATFORM, 0 IS THE CP/M NOVASAUR
        JNC     STOP
        LXI     D, MGOOD
        CALL    PRINT
        LHLD    BODY            ;THE PACKED PROGRAM DOWN TO THE START OF A PAGE, BLIT NEEDS THAT
        MOV     D, H
        MOV     E, L
        DCX     D
        MVI     L, 0
        SHLD    PROG
        DCX     H
        MVI     B, PROGP
ALIGN:  MVI     C, 0
        DW      DMA
        DCR     B
        JNZ     ALIGN
        LXI     H, 0FF00H+MODE  ;"PROGRAM ENDS AT PAGE FF": THE KERNEL WAITS FOR MORE
        SHLD    UPTO
        LXI     H, TOP
        CALL    SENDU
        LXI     H, SPARE
        CALL    SENDU
        XRA     A               ;THE LAST ONE
        LXI     D, FIRST
        DW      RECSEND
LAST:   LXI     H, MODE         ;"ENDS AT PAGE 0": THE KERNEL BANK STARTS AFTER THIS ONE
        LXI     D, 100H
        LXI     B, 010FH
        DW      CMDSND
;
; ---------------------------------------------------------------------
; THE SERVER. C = REQUEST, B, D, E, H, L BELONG TO IT
; ---------------------------------------------------------------------
;
;       C0      ARE YOU THERE? HL = WHERE THE PACKED PROGRAM STANDS
;       C1      B ROWS OF 128 BYTES [DE] -> VIDEO [HL]
;       C2      PICTURE [DE] INTO ROWS 0-55 (VSPR), B = SIZE, HL = COLUMN OF ITS MIDDLE
;       C3      B ROWS OF 240 BYTES -> VIDEO [HL], DE = FIRST ROW, ONE PAGE EACH
;       C4      LIKE C2, BUT THE LEFT HALF OF SOMETHING. THE RIGHT HALF IS ITS MIRROR IMAGE
;       C5      EXCHANGE B PAGES FROM D AND FROM H ON
;       C6      UNPACK PICTURES, FLOORS AND SOUNDS
;       CA, CC  LIKE C2 AND C4 INTO ROWS 80-135
;
SERVE:  MOV     A, C            ;THE MOST FREQUENT ONES FIRST
        CPI     0C2H
        JZ      UPPER
        CPI     0CAH
        JNZ     SERV1
        MOV     A, B
        DW      VSPR            ;(THE SIZE IN B IS NEVER 0)
DONE:   MVI     C, 1
        DW      CMDSND
        JMP     SERVE
UPPER:  MOV     A, B
        MVI     B, 0
        DW      VSPR
        JMP     DONE
SERV1:  CPI     0CCH
        JZ      PAIR
        SUI     0C0H
        JC      LAST            ;STILL THE KERNEL: IT DID NOT TAKE THE LAST RECORD
        JZ      HELLO
        DCR     A
        JZ      COPY
        SUI     2
        JZ      SNDS
        DCR     A
        JZ      PAIR
        DCR     A
        JZ      SWAP
        DCR     A
        JNZ     DONE
;
; THE PACKED PICTURES GO AS FAR UP AS POSSIBLE (THE LAST PAGE FIRST), THEN THEY ARE UNPACKED
; FROM ADDRESS 0 ON
;
PICS:   LHLD    BODY            ;THE FIRST PART: THE LONG EFFECTS, THEY GO WHERE BDOS WAS
        LXI     D, PROGP*256-1
        DAD     D
        XCHG
        LXI     H, HIGH-1
        CALL    UNPACK
        LHLD    BODY
        LXI     D, (PROGP+PICSP)*256-257
        DAD     D
        XCHG
        LXI     H, PICSTO+PICSP*256-257
        MVI     B, PICSP
PICS1:  MVI     C, 0
        DW      DMA
        DCR     D
        DCR     D
        DCR     H
        DCR     H
        DCR     B
        JNZ     PICS1
        LXI     D, PICSTO+HIGHP-1
        LXI     H, -1
        CALL    UNPACK
        JMP     DONE
;
HELLO:  LHLD    PROG
        JMP     DONE
COPY:   MVI     C, 128
        DW      BLIT
        JMP     DONE
SNDS:   PUSH    B
        MVI     B, 1
        MVI     C, 240
        PUSH    D
        DW      BLIT
        POP     D
        POP     B
        INR     D
        DCR     B
        JNZ     SNDS
        JMP     DONE
PAIR:   MOV     A, C            ;C4: ROWS 0-55, CC: ROWS 80-135
        ANI     8
        STA     HALF1+1
        PUSH    H
        PUSH    D
        MOV     A, D            ;HOW WIDE IS A HALF OF THIS SIZE?
        ADI     26
        MOV     H, A
        MOV     L, B
        MOV     A, M
        RRC
        ANI     7FH
        POP     D
        POP     H
        MOV     C, A
        PUSH    B
        PUSH    D
        PUSH    H
        MOV     A, L            ;THE LEFT ONE: THAT MUCH TO THE LEFT
        SUB     C
        MOV     L, A
        JNC     PAIR1
        DCR     H
PAIR1:  CALL    HALF
        POP     H
        POP     D
        POP     B
        MOV     A, L
        ADD     C
        MOV     L, A
        JNC     PAIR2
        INR     H
PAIR2:  MOV     A, E            ;THE RIGHT ONE: ITS LAST COLUMN FIRST
        ORI     31
        MOV     E, A
        CALL    HALF
        JMP     DONE
HALF:   MOV     A, B
HALF1:  MVI     B, 0
        DW      VSPR
        RET
;
SWAP:   MOV     A, D            ;PAGE BY PAGE, THROUGH THE PAGE AT SPLACE
        DCR     A
        STA     SWA
        MOV     A, H
        DCR     A
        STA     SWA+1
SWAP1:  LDA     SWA             ;THE FIRST ONE ASIDE
        MOV     D, A
        MVI     E, 0FFH
        LXI     H, SPLACE-1
        MVI     C, 0
        DW      DMA
        LHLD    SWA
        MOV     D, H            ;THE SECOND ONE THERE
        MVI     E, 0FFH
        MOV     H, L
        MOV     L, E
        DW      DMA
        LDA     SWA+1
        MOV     H, A
        MVI     L, 0FFH
        LXI     D, SPLACE-1
        DW      DMA
        LXI     H, SWA
        INR     M
        INX     H
        INR     M
        DCR     B
        JNZ     SWAP1
        JMP     DONE
SWA:    DB      0, 0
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
; ---------------------------------------------------------------------
; ONLY NEEDED BEFORE THE START
; ---------------------------------------------------------------------
;
SENDU:  LXI     D, STUB         ;UNPACK.ASM
        MVI     B, UPAGES*2
;
; B RECORDS [DE] -> KERNEL BANK [HL]
;
SEND:   PUSH    B
        PUSH    H
        XRA     A
        DW      RECSEND
        INX     D
        POP     H
        PUSH    D
        PUSH    H
        XCHG
        LHLD    UPTO
SEND1:  LXI     B, 010FH
        MOV     A, B
        DW      CMDSND
        CMP     B
        JNZ     SEND1
        POP     H
        LXI     D, 80H
        DAD     D
        POP     D
        POP     B
        DCR     B
        JNZ     SEND
        RET
;
STOP:   CALL    PRINT
        JMP     0
PRINT:  PUSH    H
        MVI     C, 9
        CALL    BDOS
        POP     H
        RET
;
; HL AS A DECIMAL NUMBER
;
DEC:    LXI     B, -10
        LXI     D, 0
DEC1:   INX     D
        DAD     B
        JC      DEC1
        DCX     D
        MOV     A, L
        ADI     '0'+10
        PUSH    PSW
        XCHG
        MOV     A, H
        ORA     L
        CNZ     DEC
        POP     PSW
        MOV     E, A
        MVI     C, 2
        CALL    BDOS
        RET
;
MLOST:  DB      ' bytes were missing at the start, no harm done.', 13, 10, '$'
MMORE:  DB      ' bytes too many at the start, no harm done.', 13, 10, '$'
MGOOD:  DB      'file complete, ROM good', 13, 10, '$'
MOLD:   DB      'file complete, but it needs v', '1'+NEEDS, ' of the ROM.', 13, 10, '$'
MOTHER: DB      'file complete, but it needs the ROM of the CP/M Novasaur.', 13, 10, '$'
