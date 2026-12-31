; TITLE: 'XTEST'
;
; DEC 31, 2026
;
; CHECKS THE INSTRUCTIONS DD51-ED58, SEE DOCS/EXTENDED-OPCODES.MD
; RUN IT FROM CP/M: A>XTEST. THE BLOCK INSTRUCTIONS WORK ON A SMALL PART OF THE
; SCREEN, WHICH IS PUT BACK AT ONCE
;
        .PROJECT        xtest.com
;
HWSTAT  EQU     51DDH   ;A = KEYBOARD, PLATFORM, FIRMWARE ID
MUL     EQU     52FDH   ;HL = D*E
MULS    EQU     53FDH   ;HL = D*E, SIGNED
SIN     EQU     54DDH   ;A = SINE OF A
VFILL   EQU     55EDH   ;A COLOR, HL TOP LEFT, B ROWS, C COLUMNS
BLIT    EQU     56EDH   ;[DE] -> VIDEO HL, B ROWS, C COLUMNS
SPRITE  EQU     57EDH   ;THE SAME, ZERO IS TRANSPARENT
GRAB    EQU     58EDH   ;VIDEO HL -> [DE]
MOVMA   EQU     77DDH   ;VIDEO [HL] = A
;
BDOS    EQU     5
ROWS    EQU     13
COLS    EQU     32      ;DIVIDES 256, SO NO ROW CROSSES A PAGE
SIZE    EQU     ROWS*COLS
SPOT    EQU     8060H   ;LINE, COLUMN: RIGHT OF ALL TEXT THIS PROGRAM PRINTS
;
; WORK MEMORY
;
PATT    EQU     2000H   ;THE PATTERN
BUF2    EQU     2200H   ;WHAT WAS READ BACK
WISH    EQU     2400H   ;WHAT IT SHOULD BE
KEEP    EQU     2600H   ;WHAT WAS ON THE SCREEN
STACK   EQU     2900H
;
        .ORG    100H
;
        LXI     SP,STACK
START:  LXI     D,MHEAD
        CALL    PRINT
        LXI     D,MSTAT
        CALL    PRINT
        XRA     A               ;UNUSED OPCODES LEAVE A ALONE
        DW      HWSTAT
        MOV     B,A
        ANI     40H             ;ALWAYS 1
        MOV     A,B
        JNZ     HAVE
        LXI     D,MNONE
        CALL    PRINT
        JMP     0
HAVE:   PUSH    PSW
        CALL    HEX2
        POP     PSW
        PUSH    PSW
        ANI     30H
        LXI     D,MCPM
        JZ      PLAT
        LXI     D,MUNIX
        CPI     10H
        JZ      PLAT
        LXI     D,MUSER
        CPI     20H
        JZ      PLAT
        LXI     D,MRSVD
PLAT:   CALL    PRINT
        LXI     D,MFIRM
        CALL    PRINT
        POP     PSW
        CALL    HEX1
;
; PRODUCTS AGAINST REPEATED ADDITION. D = 0,15,30..255 AND EVERY E
; REACHES EVERY PAIR OF DIGITS THE INSTRUCTION LOOKS UP
;
        LXI     D,MMUL
        CALL    PRINT
        MVI     D,0
MU1:    LXI     H,0
        SHLD    WANT
        MVI     E,0
MU2:    DW      MUL
        XCHG                    ;DE = PRODUCT, HL = D,E
        SHLD    ARGS
        LHLD    WANT
        MOV     A,L
        CMP     E
        JNZ     BADMU
        MOV     A,H
        CMP     D
        JNZ     BADMU
        LDA     ARGS+1
        MOV     E,A
        MVI     D,0
        DAD     D               ;WANT + D
        SHLD    WANT
        LHLD    ARGS
        XCHG
        INR     E
        JNZ     MU2
        CALL    DOT
        MOV     A,D
        ADI     15
        MOV     D,A
        JNC     MU1
        CALL    OK
        JMP     TMS
BADMU:  XCHG
        SHLD    GOT
        CALL    BAD
;
; THE SAME WITH SIGNS
;
TMS:    LXI     D,MMULS
        CALL    PRINT
        MVI     D,0
MS1:    LXI     H,0
        SHLD    WANT
        MVI     E,0             ;0..127, THEN -128..-1
MS2:    DW      MULS
        XCHG
        SHLD    ARGS
        LHLD    WANT
        MOV     A,L
        CMP     E
        JNZ     BADMS
        MOV     A,H
        CMP     D
        JNZ     BADMS
        LDA     ARGS+1
        MOV     E,A
        RLC
        SBB     A
        MOV     D,A             ;DE = D, SIGN EXTENDED
        DAD     D
        SHLD    WANT
        LHLD    ARGS
        INR     L
        MOV     A,L
        CPI     80H
        JNZ     MS3
        XCHG                    ;128*D BECOMES -128*D
        LHLD    WANT
        MOV     A,L
        CMA
        MOV     L,A
        MOV     A,H
        CMA
        MOV     H,A
        INX     H
        SHLD    WANT
        XCHG
MS3:    XCHG
        MOV     A,E
        ORA     A
        JNZ     MS2
        CALL    DOT
        MOV     A,D
        ADI     15
        MOV     D,A
        JNC     MS1
        CALL    OK
        JMP     TSIN
BADMS:  XCHG
        SHLD    GOT
        CALL    BAD
;
; SINE: 0, +127 AT A QUARTER TURN, SECOND HALF MIRRORS THE FIRST
;
TSIN:   LXI     D,MSIN
        CALL    PRINT
        LXI     H,0
        SHLD    ARGS
        SHLD    WANT
        XRA     A
        DW      SIN
        CALL    SAVEA
        ORA     A
        JNZ     BADSI
        MVI     A,64
        STA     ARGS
        MVI     A,127
        STA     WANT
        MVI     A,64
        DW      SIN
        CALL    SAVEA
        CPI     127
        JNZ     BADSI
        MVI     C,1
SI1:    MOV     A,C
        STA     ARGS
        DW      SIN
        MOV     B,A
        CMA
        STA     WANT
        MOV     A,C
        ADI     80H
        DW      SIN
        CALL    SAVEA
        ADD     B               ;ROUNDS DOWN ON BOTH SIDES: -1 OR 0
        JZ      SI2
        INR     A
        JNZ     BADSI
SI2:    INR     C
        MOV     A,C
        CPI     128
        JNZ     SI1
        CALL    OK
        JMP     TGRA
BADSI:  CALL    BAD
;
; GRAB: DRAW A PATTERN WITH MOVMA, READ IT BACK
;
TGRA:   LXI     D,MGRAB
        CALL    PRINT
        LXI     H,PATT          ;PATTERN WITH ZEROS IN IT
        LXI     B,SIZE
        MVI     D,1
PT1:    MOV     A,D
        RLC
        RLC
        ADD     D
        INR     A
        MOV     D,A
        ANI     3
        JZ      PT2
        MOV     A,D
PT2:    MOV     M,A
        INX     H
        DCX     B
        MOV     A,B
        ORA     C
        JNZ     PT1
        CALL    SAVE
        LXI     H,SPOT
        LXI     D,PATT
        MVI     B,ROWS
GR1:    MVI     C,COLS
        PUSH    H
GR2:    LDAX    D
        DW      MOVMA
        INX     D
        INX     H
        DCR     C
        JNZ     GR2
        POP     H
        INR     H
        DCR     B
        JNZ     GR1
        CALL    COPYP
        CALL    CHECK
;
; VFILL: A BOX INSIDE A BOX, SO AN OVERRUN SHOWS
;
        LXI     D,MFILL
        CALL    PRINT
        LXI     H,WISH
        MVI     B,ROWS
FI1:    MVI     C,COLS
FI2:    MVI     D,22H
        MOV     A,B
        CPI     ROWS
        JZ      FI3
        CPI     1
        JZ      FI3
        MOV     A,C
        CPI     COLS
        JZ      FI3
        CPI     1
        JNZ     FI4
FI3:    MVI     D,11H
FI4:    MOV     M,D
        INX     H
        DCR     C
        JNZ     FI2
        DCR     B
        JNZ     FI1
        CALL    SAVE
        LXI     H,SPOT
        MVI     A,11H
        LXI     B,ROWS*256+COLS
        DW      VFILL
        LXI     H,SPOT
        INR     H
        INX     H
        MVI     A,22H
        LXI     B,(ROWS-2)*256+COLS-2
        DW      VFILL
        CALL    CHECK
;
; BLIT THE PATTERN
;
        LXI     D,MBLIT
        CALL    PRINT
        CALL    COPYP
        CALL    SAVE
        CALL    DRAW
        DW      BLIT
        CALL    CHECK
;
; SPRITE OVER 77H: ZEROS HAVE TO SHOW THE 77H
;
        LXI     D,MSPR
        CALL    PRINT
        LXI     H,WISH
        LXI     B,SIZE
SP1:    MOV     A,M
        ORA     A
        JNZ     SP2
        MVI     M,77H
SP2:    INX     H
        DCX     B
        MOV     A,B
        ORA     C
        JNZ     SP1
        CALL    SAVE
        LXI     H,SPOT
        LXI     B,ROWS*256+COLS
        MVI     A,77H
        DW      VFILL
        CALL    DRAW
        DW      SPRITE
        CALL    CHECK
;
; COLUMNS F0-FF BELONG TO THE SYSTEM: A BLOCK THAT GOES THERE IS REFUSED
; AND LEAVES THE REGISTERS AS THEY ARE
;
        LXI     D,MSYS
        CALL    PRINT
        LXI     H,0B0FFH        ;ONLY READS, SO IT DOES NO HARM ON AN OLDER ROM
        LXI     D,BUF2
        LXI     B,101H
        DW      GRAB
        MOV     A,B
        ORA     A               ;B IS 0 AFTER A BLOCK THAT WAS DONE
        JZ      SY0
        DW      58DDH           ;ITS SECOND HALF ALONE MUST NOT DO IT EITHER
        MOV     A,B
        ORA     A
SY0:    LXI     D,MPROT
        JNZ     SY1
        LXI     D,MOPEN
SY1:    CALL    PRINT
        LDA     FAILS
        ORA     A
        LXI     D,MGOOD
        JZ      FIN
        LXI     D,MPOOR
FIN:    CALL    PRINT
        JMP     0
;
; WISH = THE PATTERN
;
COPYP:  LXI     H,PATT
        LXI     D,WISH
        LXI     B,SIZE
CP1:    MOV     A,M
        STAX    D
        INX     H
        INX     D
        DCX     B
        MOV     A,B
        ORA     C
        JNZ     CP1
        RET
;
; KEEP WHAT IS ON THE SCREEN
;
SAVE:   LXI     H,SPOT
        LXI     D,KEEP
        LXI     B,ROWS*256+COLS
        DW      GRAB
        RET
;
; REGISTERS TO DRAW THE PATTERN
;
DRAW:   LXI     H,SPOT
        LXI     D,PATT
        LXI     B,ROWS*256+COLS
        RET
;
; READ THE BOX BACK, PUT BACK THE SCREEN, COMPARE WITH WISH
;
CHECK:  LXI     H,SPOT
        LXI     D,BUF2
        LXI     B,ROWS*256+COLS
        DW      GRAB
        LXI     H,SPOT          ;THE SCREEN AS IT WAS
        LXI     D,KEEP
        LXI     B,ROWS*256+COLS
        DW      BLIT
        LXI     H,0
        SHLD    ARGS
        SHLD    GOT
        SHLD    WANT
        LXI     H,WISH
        LXI     D,BUF2
CH1:    LDAX    D
        CMP     M
        JNZ     CHBAD
        INX     D
        INX     H
        PUSH    H
        LHLD    ARGS
        INX     H
        SHLD    ARGS
        MOV     A,H
        CPI     SIZE/256
        JNZ     CH2
        MOV     A,L
        CPI     SIZE-(SIZE/256*256)
CH2:    POP     H
        JNZ     CH1
OK:     LXI     D,MOK
        JMP     PRINT
CHBAD:  STA     GOT
        MOV     A,M
        STA     WANT
BAD:    LXI     H,FAILS
        INR     M
        LXI     D,MBAD
        CALL    PRINT
        LHLD    ARGS
        CALL    HEX4
        LXI     D,MGOT
        CALL    PRINT
        LHLD    GOT
        CALL    HEX4
        LXI     D,MWANT
        CALL    PRINT
        LHLD    WANT
HEX4:   PUSH    H
        MOV     A,H
        CALL    HEX2
        POP     H
        MOV     A,L
HEX2:   PUSH    PSW
        RRC
        RRC
        RRC
        RRC
        CALL    HEX1
        POP     PSW
HEX1:   ANI     0FH
        ADI     90H
        DAA
        ACI     40H
        DAA
        MOV     E,A
        MVI     C,2
        JMP     BDOS
SAVEA:  STA     GOT
        RET
DOT:    PUSH    D
        MVI     E,'.'
        MVI     C,2
        CALL    BDOS
        POP     D
        RET
PRINT:  MVI     C,9
        JMP     BDOS
;
MHEAD:  DB      13,10,'XTEST: the instructions DD51-ED58$'
MSTAT:  DB      13,10,'HWSTAT $'
MNONE:  DB      'not there. This ROM is older than v2.',13,10,'$'
MCPM:   DB      ', CP/M$'
MUNIX:  DB      ', Unix$'
MUSER:  DB      ', User$'
MRSVD:  DB      ', reserved$'
MFIRM:  DB      ', firmware ID $'
MMUL:   DB      13,10,'MUL    $'
MMULS:  DB      13,10,'MULS   $'
MSIN:   DB      13,10,'SIN    $'
MGRAB:  DB      13,10,'GRAB   $'
MFILL:  DB      13,10,'VFILL  $'
MBLIT:  DB      13,10,'BLIT   $'
MSPR:   DB      13,10,'SPRITE $'
MSYS:   DB      13,10,'F0-FF  $'
MPROT:  DB      ' protected$'
MOPEN:  DB      ' open. This ROM lacks the guard$'
MOK:    DB      ' ok$'
MBAD:   DB      ' FAILED at $'
MGOT:   DB      ', got $'
MWANT:  DB      ', want $'
MGOOD:  DB      13,10,'All passed.',13,10,'$'
MPOOR:  DB      13,10,'Something failed, see above.',13,10,'$'
FAILS:  DB      0
WANT:   DW      0
ARGS:   DW      0
GOT:    DW      0
;
        END
