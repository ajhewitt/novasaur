; ---------------------------------------------------------------------
; WHAT IS IN FRONT OF EVERYTHING: GUN, MESSAGE, FLASH, NUMBERS
; ---------------------------------------------------------------------
;
FRONT:  LDA     BUF
        ORA     A
        JZ      FRON1
        MVI     A, 80
FRON1:  STA     TOP
        LDA     FLOOR
        CPI     4
        CZ      BOSS
        LDA     DEAD
        ORA     A
        JNZ     FRON5
        LXI     H, STRIDE       ;IT SWINGS WHILE WE WALK
        LDA     WALKED
        ORA     A
        JZ      FRON2
        LDA     TICKS
        ADD     M
        MOV     M, A
FRON2:  MOV     A, M
        RRC
        RRC
        RRC
        ANI     7
        ADI     SWING&0FFH
        MOV     L, A
        MVI     A, SWING/256
        ACI     0
        MOV     H, A
        MOV     A, M
        ANI     3
        MOV     C, A            ;ROWS DOWN
        MOV     A, M
        RRC
        RRC
        RRC
        RRC
        ANI     0FH
        ADI     67
        MOV     L, A            ;COLUMN
        LDA     FIRE
        ORA     A
        JZ      FRON3
        INR     C               ;KICKS BACK
FRON3:  LDA     GUNUP           ;COMES UP FROM BELOW
        ORA     A
        JZ      FRON9
        MOV     B, A
        LDA     TICKS
        CMA
        INR     A
        ADD     B
        JC      FRON10
        XRA     A
FRON10: STA     GUNUP
        MOV     A, B
        RRC
        RRC
        ANI     7
        ADD     C
        CPI     10              ;(ONE ROW OF IT IS ALWAYS IN THE PICTURE)
        JC      FRON12
        MVI     A, 9
FRON12: MOV     C, A
FRON9:  LDA     HAND
        ORA     A
        JZ      FISTD
        LDA     TOP
        ADI     39
        ADD     C
        MOV     H, A
        PUSH    B
        PUSH    H
        MVI     A, 11           ;BARREL
        ADD     L
        MOV     L, A
        LDA     GUNPG
        MOV     D, A
        INR     D
        MVI     E, 0
        LXI     B, 7*256+9
        DW      SPRITE
        POP     H
        POP     B
        PUSH    H
        MVI     A, 7
        ADD     H
        MOV     H, A
        MVI     A, 5
        ADD     L
        MOV     L, A
        MVI     A, 10           ;THE REST, AS FAR AS IT IS ABOVE THE PANEL
        SUB     C
        MOV     B, A
        MVI     C, 25
        LDA     GUNPG
        MOV     D, A
        MVI     E, 0
        DW      SPRITE
        POP     H
        LDA     FIRE
        ORA     A
        JZ      FRON4
        MOV     A, H
        SUI     5
        MOV     H, A
        MVI     A, 8
        ADD     L
        MOV     L, A
        LDA     GUNPG
        MOV     D, A
        INR     D
        MVI     E, 40H
        LXI     B, 10*256+16
        DW      SPRITE
FRON4:
        LDA     TOP             ;WHERE IT AIMS
        ADI     28
        MOV     H, A
        MVI     D, 0FFH
        MVI     L, 82
        DW      VIDD
        MVI     L, 88
        DW      VIDD
        SUI     2
        MOV     H, A
        MVI     L, 85
        DW      VIDD
        ADI     4
        MOV     H, A
        DW      VIDD
FRON5:  LDA     WORDT           ;MESSAGE
        ORA     A
        JZ      FRON8
        MOV     B, A
        LXI     H, TICKS
        SUB     M
        JNC     FRON6
        XRA     A
FRON6:  STA     WORDT
        LDA     TOP
        ADI     10
        MOV     H, A
        MVI     L, 29
        LXI     D, WORDS*256+16
FRON7:  PUSH    H
        PUSH    D
        LXI     B, 1*256+112
        DW      SPRITE
        POP     D
        POP     H
        INR     H
        INR     D
        JNZ     FRON7
FRON8:  LXI     H, FLASH
        MOV     A, M
        ORA     A
        JZ      HUD
        DCR     M
        LDA     TOP             ;FRAME IN THE COLOR OF THE PAIN. BOTH SIDES AND THE CORNERS ONLY: THE
        MOV     H, A            ;FILL GOES DOWN COLUMN BY COLUMN, ALL ACROSS WOULD TAKE TEN TIMES AS LONG
        MVI     L, 5
        LXI     B, 56*256+4
        CALL    FRAME1
        MVI     L, 161
        CALL    FRAME1
        LXI     B, 2*256+20
        MVI     L, 141
        CALL    FRAME1
        MVI     L, 9
        CALL    FRAME1
        MOV     A, H
        ADI     54
        MOV     H, A
        CALL    FRAME1
        MVI     L, 141
        CALL    FRAME1
;
; HOW MUCH THE QUEEN STILL STANDS: A BAR AT THE TOP, IF SHE IS ABOUT
;
BOSS:   LXI     H, KIND*256+4
BOSS1:  MOV     A, M
        CPI     4
        JZ      BOSS2
        INR     L
        MOV     A, L
        CPI     NBUG
        JNZ     BOSS1
        RET
BOSS2:  MVI     H, LIFE         ;ONE COLUMN FOR 4 POINTS
        MOV     A, M
        ADI     3
        RRC
        RRC
        ANI     3FH
        MOV     C, A
        LDA     TOP
        INR     A
        MOV     H, A
        MVI     L, 85-QLIFE/8
        PUSH    H
        PUSH    B
        MVI     A, 4FH          ;WHAT IS LEFT IS BRIGHT
        MVI     B, 2
        DW      VFILL
        POP     B               ;(IT LEAVES NOTHING OF B AND C)
        POP     H
        MOV     A, L
        ADD     C
        MOV     L, A
        MVI     A, QLIFE/4
        SUB     C
        RZ
        MOV     C, A            ;THE REST IS DARK
        MVI     B, 2
        MVI     A, 2
        DW      VFILL
        RET
;
; NUMBERS IN THE PANEL, IN BOTH PICTURES ONE AFTER THE OTHER
;
HUD:    LXI     H, HUDW         ;A NEW GUN OR FLOOR: SYMBOLS, TOO, THEN ALL NUMBERS AGAIN
        MOV     A, M
        ORA     A
        CNZ     SYMBOL
        LXI     H, HUDG
        MOV     A, M
        ORA     A
        CNZ     GUNSYM
        LXI     H, HUDN
        MOV     A, M
        ORA     A
        JZ      HUD1
        DCR     M
        LDA     TOP
        ADI     60
        MOV     H, A
        MVI     L, 17
        LDA     HEALTH
        CALL    NUMBER
HUD1:   LXI     H, HUDN+1
        MOV     A, M
        ORA     A
        JZ      HUD2
        DCR     M
        CALL    AMMO
        MOV     B, M
        LDA     TOP
        ADI     70
        MOV     H, A
        MVI     L, 17
        MOV     A, B
        CALL    NUMBER
HUD2:   LXI     H, HUDN+2
        MOV     A, M
        ORA     A
        RZ
        DCR     M
        LDA     TOP
        ADI     70
        MOV     H, A
        MVI     L, 61
        LDA     LEFTN
;
; A AT HL, THREE PLACES
;
NUMBER: LXI     B, 0A64H        ;B = 10: BLANK
        MVI     D, 0FFH
NUMB1:  INR     D
        SUB     C
        JNC     NUMB1
        ADD     C
        MOV     E, A
        MOV     A, D
        ORA     A
        JNZ     NUMB2
        MOV     A, B
NUMB2:  CALL    DIGIT           ;HUNDREDS
        MOV     A, E
        MVI     E, 0FFH
NUMB3:  INR     E
        SUI     10
        JNC     NUMB3
        ADI     10
        MOV     B, A
        MOV     A, D
        ORA     E
        MOV     A, E
        JNZ     NUMB4
        MVI     A, 10
NUMB4:  CALL    DIGIT           ;TENS
        MOV     A, B
;
; DIGIT A AT HL. HL -> NEXT PLACE, KEEPS BC, DE
;
DIGIT:  PUSH    B
        PUSH    D
        PUSH    H
        MOV     C, A
        ANI     1
        RRC
        RRC
        ORI     80H
        MOV     E, A
        MOV     A, C
        RRC
        ANI     7
        ADI     WORDS
        MOV     D, A
        LXI     B, 808H
        DW      BLIT
        POP     H
        POP     D
        POP     B
        MOV     A, L
        ADI     8
        MOV     L, A
        RET
AMMO:   LXI     H, PLASMA       ;WHAT THIS GUN SHOOTS
        LDA     WEAPON
        CPI     3
        RZ
        LXI     H, NAILS
        RET
;
; HEART, FLOOR, KEY, GUNS, KIND OF AMMUNITION, BEETLES
;
SYMBOL: DCR     M
        LXI     H, HUDN
        MVI     A, 1
        MOV     M, A
        INX     H
        MOV     M, A
        INX     H
        MOV     M, A
        LDA     TOP
        ADI     60
        MOV     H, A
        MVI     L, 8
        LXI     D, TSYM1
        CALL    TEXT
        LDA     NEXTF
        ADI     '1'
        MOV     C, A
        CALL    PUTC
        MVI     L, 69           ;THE KEY, IF HE HAS IT
        MVI     A, 3FH
        STA     INK+1
        LDA     KEY
        ORA     A
        MVI     C, ' '
        JZ      SYMB4
        MVI     C, 0CH
SYMB4:  CALL    PUTC
        MVI     C, 1            ;THE GUNS
SYMB1:  PUSH    B
        CALL    GUNSY1
        POP     B
        INR     C
        MOV     A, C
        CPI     4
        JNZ     SYMB1
        LDA     TOP
        ADI     70
        MOV     H, A
        MVI     L, 8
        LXI     D, TSYM2
        LDA     WEAPON
        CPI     3
        JNZ     TEXT
        LXI     D, TSYM3
        JMP     TEXT
;
; HE TAKES ANOTHER GUN: THEIR NUMBERS AND THE KIND OF AMMUNITION, ONE IN EACH PICTURE. (EACH TAKES 5 MS,
; ALL AT ONCE WOULD MAKE HIM STUMBLE IN THE MIDDLE OF A FIGHT)
;
GUNSYM: DCR     M
        MOV     A, M
        RRC
        ANI     3
        INR     A
        MOV     C, A
        CPI     4
        JC      GUNSY1
        LDA     TOP
        ADI     70
        MOV     H, A
        MVI     L, 8
        MVI     C, 13H          ;NAILS
        MVI     A, 0A4H
        STA     INK+1
        LDA     WEAPON
        CPI     3
        JNZ     PUTC
        MVI     C, 0FH          ;CELLS
        MVI     A, 0F0H
        STA     INK+1
        JMP     PUTC
;
; NUMBER OF GUN C, 1 TO 3. THE ONE HE HAS CHOSEN IS YELLOW
;
GUNSY1: LDA     TOP
        ADI     60
        MOV     H, A
        LDA     HASW
        MVI     L, 74
        MOV     B, C
GUNSY2: MOV     D, A
        MVI     A, 8
        ADD     L
        MOV     L, A
        MOV     A, D
        RAR
        DCR     B
        JNZ     GUNSY2
        MVI     A, 40H          ;(HE DOES NOT HAVE IT: HARDLY TO BE SEEN)
        JNC     GUNSY3
        LDA     WEAPON
        CMP     C
        MVI     A, 3FH
        JZ      GUNSY3
        MVI     A, 0A4H
GUNSY3: STA     INK+1
        MOV     A, C
        ADI     '0'
        MOV     C, A
        JMP     PUTC
;
;
; HIS FIST WAITS LOW ON THE RIGHT. A BLOW SWINGS IT TO THE MIDDLE AND BACK. C = ROWS DOWN, L = COLUMN
;
FISTD:  LDA     PUNCH
        ADD     A
        ADI     FISTT&0FFH
        MOV     E, A
        MVI     D, FISTT/256
        LDAX    D
        ADD     L
        MOV     L, A            ;ITS COLUMN
        INX     D
        LDAX    D
        ADD     C
        MOV     C, A            ;AND ITS FIRST ROW
        LDA     TOP
        ADD     C
        MOV     H, A
        MVI     A, 55           ;SO MANY MORE ROWS DOWN TO THE PANEL
        SUB     C
        LXI     D, FISTS        ;A PAGE HAS TEN OF THEM
FIST1:  PUSH    PSW
        PUSH    H
        PUSH    D
        CPI     10
        JC      FIST2
        MVI     A, 9
FIST2:  INR     A
        MOV     B, A
        MVI     C, 25
        DW      SPRITE
        POP     D
        POP     H
        INR     D
        MVI     A, 10
        ADD     H
        MOV     H, A
        POP     PSW
        SUI     10
        JNC     FIST1
        JMP     FRON4
FISTT:  DB      34, 44,  22, 40,  4, 32,  17, 37        ;COLUMN AND ROW: IT WAITS, 1 GOES BACK, 2 HITS, 3 COMES
FRAME1: PUSH    H
        PUSH    B
        LDA     FCOL
        DW      VFILL
        POP     B
        POP     H
        RET
SWING:  DB      20H,20H,31H,32H,20H,20H,11H,12H
;
; THE DIGITS ARE DRAWN ONCE AND THEN COPIED
;
DIGITS: MVI     B, 0
DIGS1:  PUSH    B
        LXI     H, 5            ;INTO THE PICTURE THAT IS NOT ON SCREEN
        MVI     A, 0FFH
        STA     INK+1
        MOV     A, B
        ADI     '0'
        MOV     C, A
        CPI     '9'+1
        JC      DIGS2
        MVI     C, ' '
DIGS2:  CALL    PUTC
        POP     B
        PUSH    B
        MOV     A, B
        ANI     1
        RRC
        RRC
        ORI     80H
        MOV     E, A
        MOV     A, B
        RRC
        ANI     7
        ADI     WORDS
        MOV     D, A
        LXI     H, 5
        LXI     B, 808H
        DW      GRAB
        POP     B
        INR     B
        MOV     A, B
        CPI     11
        JNZ     DIGS1
        RET
;
