; ---------------------------------------------------------------------
; BITING, SPITTING, VENOM ON ITS WAY, THINGS ON THE FLOOR
; ---------------------------------------------------------------------
;
ACT:    MVI     L, NBUG-1
ACT1:   MVI     H, VY
        MOV     A, M
        ORA     A
        JZ      ACT5
        LDA     BEATB
        MOV     B, A
        MOV     A, L
        CPI     4
        JC      ACT2
        LDA     BEATS
        MOV     B, A
ACT2:   MOV     A, L
        RRC
        RRC
        RRC
        ADD     B
        JP      ACT5            ;NOT IN THE MIDDLE OF THE BEAT YET
        MVI     M, 0
        MOV     A, L
        STA     THIS
        CPI     4
        PUSH    PSW
        CC      BITE
        POP     PSW
        CNC     SPITS
        LDA     THIS
        MOV     L, A
ACT5:   DCR     L
        JP      ACT1
        RET
;
; ALL THAT SPIT. THE QUEEN SENDS THREE BALLS, 27 DEGREES APART, AND HER ARMS REACH THE NEXT CELL
;
SPITS:  LHLD    XF
        SHLD    TARGX
        LHLD    YF
        SHLD    TARGY
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        CPI     4
        JNZ     SPIT
        CALL    BITE
        LDA     THIS
        MOV     L, A
        CALL    SPIT
        MVI     A, 1            ;(ONE SOUND IS ENOUGH)
        STA     MUTE
        LDA     THIS            ;FROM HER TO HIM, TURNED BY 90 DEGREES, HALF OF IT
        MOV     L, A
        MVI     H, YCELL
        MOV     D, M
        MVI     E, 80H
        LHLD    YF
        CALL    HALFD
        PUSH    H
        LDA     THIS
        MOV     L, A
        MVI     H, XCELL
        MOV     D, M
        MVI     E, 80H
        LHLD    XF
        CALL    HALFD
        POP     D               ;DE = HALF OF Y, HL = HALF OF X
        PUSH    H
        PUSH    D
        CALL    SPITQ
        POP     H
        CALL    NEG
        XCHG
        POP     H
        CALL    NEG
        CALL    SPITQ
        XRA     A
        STA     MUTE
        RET
SPITQ:  PUSH    D               ;TO X - DE, Y + HL
        XCHG
        LHLD    YF
        DAD     D
        SHLD    TARGY
        POP     H
        CALL    NEG
        XCHG
        LHLD    XF
        DAD     D
        SHLD    TARGX
        LDA     THIS
        MOV     L, A
        JMP     SPIT
HALFD:  MOV     A, L            ;(HL - DE) / 2, WITH ITS SIGN
        SUB     E
        MOV     L, A
        MOV     A, H
        SBB     D
        MOV     H, A
        RLC
        MOV     A, H
        RAR
        MOV     H, A
        MOV     A, L
        RAR
        MOV     L, A
        RET
;
; BEETLE L BITES IF THE PLAYER IS STILL NEXT TO IT
;
BITE:   MVI     H, XCELL
        LDA     XC
        SUB     M
        INR     A
        CPI     3
        RNC
        MOV     B, A
        INR     H
        LDA     YC
        SUB     M
        INR     A
        CPI     3
        RNC
        DCR     A
        JZ      BITE1
        DCR     B
        RNZ                     ;ACROSS A CORNER
BITE1:  LXI     H, FXBITE
        CALL    PLAY
        MVI     A, 8
        MVI     C, 7            ;RED
;
; THE PLAYER LOSES A, THE PICTURE FLASHES IN COLOR C
;
HURT:   MOV     B, A
        LDA     DEAD
        LXI     H, WON
        ORA     M
        RNZ
        MOV     A, C
        STA     FCOL
        MVI     A, 3
        STA     FLASH
        DCR     A
        STA     HUDN
        LXI     H, HEALTH
        MOV     A, M
        SUB     B
        MOV     M, A
        JZ      HURT1
        RNC
HURT1:  MVI     M, 0
        MVI     A, 1
        STA     DEAD
        MVI     A, 150
        STA     PAUSE
        LXI     H, DEATHS
        INR     M
        LXI     H, FXDEATH
        CALL    PLAY
        XRA     A
        CALL    SONGA           ;THE SLOW SONG
        CALL    CUT
        LXI     D, TDIED
        JMP     SAY
;
; SPITTER L: ONE MORE VENOM FROM THE MIDDLE OF ITS CELL TOWARDS THE PLAYER. A FLOATER SENDS A BALL
; OF FIRE, TWICE AS FAST
;
SPIT:   MVI     H, KIND
        MOV     A, M
        CPI     2
        MVI     C, 9
        MVI     A, 108
        JZ      SPIT0
        MVI     C, 10
        MVI     A, 80
SPIT0:  STA     SPEEDV
        LXI     H, KIND*256+NVEN
SPIT1:  MOV     A, M
        ORA     A
        JZ      SPIT2
        INR     L
        MOV     A, L
        CPI     NPLA
        JNZ     SPIT1
        RET                     ;ENOUGH OF IT IN THE AIR
SPIT2:  MOV     M, C
        MOV     A, L
        STA     SLOT
        LDA     THIS
        MOV     L, A
        MVI     H, XCELL
        MOV     D, M
        INR     H
        MOV     B, M
        LDA     SLOT
        MOV     L, A
        MOV     M, B
        DCR     H
        MOV     M, D
        MVI     H, WAYS
        MVI     M, 8
        MVI     H, ROOM         ;(VENOM IS ALWAYS LOOKED AT)
        MVI     M, 0FFH
        MVI     A, 80H
        MVI     H, XFR
        MOV     M, A
        INR     H
        MOV     M, A
        MOV     E, A
        LHLD    TARGX
        CALL    AIM
        MOV     C, A            ;C = DISTANCE IN X, SIGN IN SIGNX
        MOV     A, D
        STA     SIGNX
        MOV     D, B
        MVI     E, 80H
        LHLD    TARGY
        CALL    AIM
        MOV     B, A            ;B = IN Y
        MOV     A, D
        STA     SIGNY
        MOV     A, B            ;WHOLE DISTANCE = LARGER + 3/8 SMALLER
        CMP     C
        MOV     D, B
        MOV     E, C
        JNC     SPIT3
        MOV     D, C
        MOV     E, B
SPIT3:  MOV     A, E
        RRC
        RRC
        ANI     3FH
        MOV     E, A
        RRC
        ANI     7FH
        ADD     E
        ADD     D
        STA     PORT+1          ;(THE DISTANCE)
        PUSH    B
        MOV     A, C
        CALL    SHARE
        MOV     E, A
        LDA     SIGNX
        CALL    SIGNED
        LDA     SLOT
        MOV     L, A
        MVI     H, VX
        MOV     M, E
        POP     B
        MOV     A, B
        CALL    SHARE
        MOV     E, A
        LDA     SIGNY
        CALL    SIGNED
        LDA     SLOT
        MOV     L, A
        MVI     H, VY
        MOV     M, E
        LDA     MUTE
        ORA     A
        RNZ
        MVI     H, KIND
        MOV     A, M
        CPI     9
        LXI     H, FXSPIT
        JZ      PLAY
        LXI     H, FXFIRE
        JMP     PLAY
;
; HL - DE IN 1/16 CELL: A = SIZE, D = SIGN
;
AIM:    MOV     A, L
        SUB     E
        MOV     L, A
        MOV     A, H
        SBB     D
        MOV     H, A
        MVI     D, 0
        ORA     A
        JP      AIM1
        CALL    NEG
        MVI     D, 0FFH
AIM1:   DAD     H
        DAD     H
        DAD     H
        DAD     H
        MOV     A, H
        RET
;
; A = SPEEDV * A / DISTANCE: 108 IS 108/8 OF 1/256 CELL PER TICK, 4 CELLS PER SECOND
;
SHARE:  MOV     D, A
        LDA     SPEEDV
        MOV     E, A
        DW      MUL             ;A = A * SPEED / DISTANCE, LESS THAN 256
        MVI     B, 8
PORT:   MVI     C, 0
SHARE1: DAD     H
        MOV     A, H
        JC      SHARE2
        CMP     C
        JC      SHARE3
SHARE2: SUB     C
        MOV     H, A
        INR     L
SHARE3: DCR     B
        JNZ     SHARE1
        MOV     A, L
        RET
SIGNED: ORA     A
        RZ
        XRA     A
        SUB     E
        MOV     E, A
        RET
;
; VENOM AND FIRE FLY, SPLASHES FADE, THINGS GET PICKED UP
;
FLY:    LDA     TICKS
        CPI     12
        JC      FLY0
        MVI     A, 12
FLY0:   STA     FTICKS
        LXI     H, KIND*256+NPLA
FLY8:   MOV     A, M            ;IS A BALL OF PLASMA ON ITS WAY? THEN WHERE ARE THE BEETLES?
        ORA     A
        CNZ     SPOTS
        INR     L
        MOV     A, L
        CPI     NSPL
        JC      FLY8
        MVI     L, NVEN
FLY1:   MVI     H, KIND
        MOV     A, M
        ORA     A
        JZ      FLY3
        MOV     A, L
        STA     THIS
        CPI     NSPL
        JNC     FLY2
        MVI     H, VX           ;HOW FAR IT GOES IN ONE STEP
        MOV     D, M
        PUSH    H
        CALL    STEPV
        SHLD    SX
        POP     H
        MVI     H, VY
        MOV     D, M
        CALL    STEPV
        SHLD    SY
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        CPI     9
        CNZ     FLYV            ;ALL BUT VENOM ARE TWICE AS FAST,
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        CPI     11
        CZ      FLYV            ;PLASMA THREE TIMES
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        ORA     A
        CNZ     FLYV
        JMP     FLY4
FLY2:   CALL    FADE
FLY4:   LDA     THIS
        MOV     L, A
FLY3:   INR     L
        MOV     A, L
        CPI     NDEAD
        JNZ     FLY1
        LXI     H, NEWCEL       ;THINGS ONLY WHEN HE COMES TO ANOTHER CELL, AND NOW AND THEN
        DCR     M
        RNZ
        MVI     M, 20
        MVI     L, NTHG
FLY6:   MVI     H, KIND
        MOV     A, M
        ORA     A
        JZ      FLY7
        MVI     H, XCELL
        LDA     XC
        CMP     M
        JNZ     FLY7
        INR     H
        LDA     YC
        CMP     M
        JNZ     FLY7
        MOV     A, L
        STA     THIS
        CALL    PICK
        LDA     THIS
        MOV     L, A
FLY7:   INR     L
        MOV     A, L
        CPI     NALL
        JNZ     FLY6
        RET
FADE:   LDA     TICKS
        MOV     B, A
        MVI     H, LIFE
        MOV     A, M
        SUB     B
        MOV     M, A
        RNC
NOMORE: MVI     H, KIND
        MVI     M, 0
        MVI     H, ROOM
        MVI     M, 0
        RET
;
; THING L, IF HE STANDS IN ITS CELL
;
PICK:   LDA     DEAD
        ORA     A
        RNZ
        MVI     H, KIND
        MOV     A, M
        SUI     14
        JNZ     PICK2
        LXI     H, NAILS        ;NAILS
        MVI     B, 25
        JMP     PICK1
PICK2:  DCR     A
        JNZ     PICK5
        LXI     H, HEALTH       ;FIRST AID
        MOV     A, M
        CPI     100
        RZ                      ;NOT NEEDED
        ADI     30
        CPI     101
        JC      PICK3
        MVI     A, 100
PICK3:  MOV     M, A
        JMP     PICK4
PICK5:  DCR     A
        JNZ     PICK6
        LXI     H, PLASMA       ;CELLS
        MVI     B, 10
PICK1:  MOV     A, M
        CPI     99
        RZ
        ADD     B
        CPI     100
        JC      PICK7
        MVI     A, 99
PICK7:  MOV     M, A
PICK4:  LXI     H, FXPICK
PICK8:  CALL    PLAY
        LDA     THIS            ;IT IS GONE
        MOV     L, A
        CALL    NOMORE
        MVI     A, 2
        STA     HUDN
        STA     HUDN+1
        RET
PICK6:  CPI     3               ;1: MACHINE GUN, 2: PLASMA GUN, 3: THE KEY, 4: HIS FIRST GUN
        JZ      PICK11
        ANI     3
        MOV     C, A
        INR     A
        STA     WEAPON
        MOV     A, C
        ADD     A               ;ITS BIT: 1, 2, 4
        JNZ     PICK12
        INR     A
PICK12: LXI     H, HASW
        ORA     M
        MOV     M, A
        DCR     C
        LXI     H, NAILS
        LXI     D, TGUN2
        MVI     A, 40
        JZ      PICK9
        LXI     D, TGUN1
        MVI     A, 50
        JM      PICK9
        LXI     H, PLASMA
        LXI     D, TGUN3
        MVI     A, 20
PICK9:  ADD     M
        CPI     100
        JC      PICK10
        MVI     A, 99
PICK10: MOV     M, A
        PUSH    D
        CALL    NEWGUN
        LXI     H, FXWAVE
        CALL    PICK8
        POP     D
        JMP     SAY
PICK11: STA     KEY
        MVI     A, 2            ;THE PANEL SHOWS IT
        STA     HUDW
        LXI     H, FXWAVE
        CALL    PICK8
        LXI     D, TKEY
        JMP     SAY
;
; ONE STEP OF SHOT L
;
FLYV:   LDA     THIS
        MOV     L, A
        MVI     H, XFR
        MOV     E, M
        INR     H
        MOV     C, M
        MVI     H, XCELL
        MOV     D, M            ;DE = X
        INR     H
        MOV     B, M            ;BC = Y
        LHLD    SX
        DAD     D
        XCHG
        LHLD    SY
        DAD     B
        MOV     B, H            ;DE, BC = WHERE IT IS NOW
        MOV     C, L
        PUSH    B
        MOV     C, D
        CALL    AT
        MOV     A, M
        POP     B
        ORA     A
        JM      FLYW            ;A WALL
        LDA     THIS
        MOV     L, A
        MVI     H, XFR
        MOV     M, E
        INR     H
        MOV     M, C
        MVI     H, XCELL
        MOV     M, D
        INR     H
        MOV     M, B
        CPI     NPLA
        JNC     PLASM           ;HIS OWN: WHOM DOES IT HIT?
        LHLD    XF              ;CLOSE TO THE PLAYER?
        CALL    CLOSE
        RNC
        MOV     D, B
        MOV     E, C
        LHLD    YF
        CALL    CLOSE
        RNC
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        PUSH    PSW
        CALL    FLYE
        LXI     H, FXHURT
        CALL    PLAY
        POP     PSW
        CPI     9
        MVI     A, 12
        MVI     C, 38H          ;GREEN
        JZ      HURT
        MVI     A, 20
        MVI     C, 1FH          ;ORANGE
        JMP     HURT
FLYW:   LDA     THIS            ;SPLASH WHERE IT WAS BEFORE
        MOV     L, A
        MVI     H, XCELL
        MOV     D, M
        INR     H
        MOV     B, M
        MVI     H, XFR
        MOV     E, M
        INR     H
        MOV     C, M
        MOV     A, L
        CPI     NPLA
        JNC     BLAST
        CALL    SPLASH
FLYE:   LDA     THIS
        MOV     L, A
        JMP     NOMORE
;
; CARRY IF HL AND DE ARE LESS THAN A THIRD OF A CELL APART
;
CLOSE:  MOV     A, L
        SUB     E
        MOV     L, A
        MOV     A, H
        SBB     D
        MOV     H, A
        LXI     D, 80
        DAD     D
        MOV     A, H
        ORA     A
        RNZ                     ;(NO CARRY)
        MOV     A, L
        CPI     161
        RET
;
; HL = STEP FOR SPEED D
;
STEPV:  LDA     FTICKS
        MOV     E, A
        DW      MULS
        DAD     H               ;* 16 / 256, THEN * 2 WITH ITS SIGN
        DAD     H
        DAD     H
        DAD     H
        MOV     A, H
        ADD     A
        MOV     L, A
        SBB     A
        MOV     H, A
        RET
;
; A SPLASH AT DE, BC (X AND Y)
;
SPLASH: MVI     A, 12
SPLA1:  STA     SPKIND
        LXI     H, NEXTS
        MOV     A, M
        INR     A
        CPI     NDEAD           ;15 AND 16 IN TURN
        JNZ     SPLA2
        MVI     A, NSPL
SPLA2:  MOV     M, A
        MOV     L, A
        MVI     H, ROOM
        MVI     M, 0FFH
        LDA     SPKIND
        MVI     H, KIND
        MOV     M, A
        INR     H
        MOV     M, E
        INR     H
        MOV     M, C
        INR     H
        MVI     M, 15
        MVI     H, XCELL
        MOV     M, D
        INR     H
        MOV     M, B
        INR     H
        MVI     M, 8
        RET
;
; HIS PLASMA AT DE, BC: IS A BEETLE CLOSE TO IT?
;
PLASM:  LXI     H, PTAB
PLAS1:  MOV     A, L
PLASE:  CPI     0               ;THE TABLE ENDS HERE
        RZ
        MOV     A, E            ;X
        SUB     M
        STA     PLAS2+1
        INX     H
        MOV     A, D
        SBB     M
        INX     H
        JNZ     PLAS4
PLAS2:  MVI     A, 0
        CPI     209
        JNC     PLAS4
        MOV     A, C            ;Y
        SUB     M
        STA     PLAS3+1
        INX     H
        MOV     A, B
        SBB     M
        INX     H
        JNZ     PLAS1
PLAS3:  MVI     A, 0
        CPI     209
        JNC     PLAS1
        JMP     BLAST
PLAS4:  INX     H
        INX     H
        JMP     PLAS1
;
; WHERE ALL BEETLES ARE NOW: X AND Y OF EACH IN PTAB, LESS 104 (0.4 CELLS, AS CLOSE HAS A BALL TO COME)
;
SPOTS:  LXI     H, PTAB
        SHLD    SPOTP
        MVI     L, NBUG-1
SPOT1:  MVI     H, KIND
        MOV     A, M
        ORA     A
        JZ      SPOT2
        PUSH    H
        CALL    PLACE
        LHLD    SPOTP
        MOV     A, E
        SUI     104
        MOV     M, A
        INX     H
        MOV     A, D
        SBI     0
        MOV     M, A
        INX     H
        MOV     A, C
        SUI     104
        MOV     M, A
        INX     H
        MOV     A, B
        SBI     0
        MOV     M, A
        INX     H
        SHLD    SPOTP
        POP     H
SPOT2:  DCR     L
        JP      SPOT1
        LDA     SPOTP
        STA     PLASE+1
        MVI     L, NSPL         ;(FOR FLY: THAT WAS ALL)
        RET
;
; DISTANCE OF BEETLE L FROM DE, BC, 255 IF IT IS NOT THERE OR FAR AWAY. KEEPS BC, DE, L
;
APART:  MVI     H, KIND
        MOV     A, M
        ORA     A
        MVI     A, 255
        RZ
        MVI     H, XCELL        ;MORE THAN TWO CELLS?
        MOV     A, M
        SUB     D
        ADI     2
        CPI     5
        JNC     APAR9
        INR     H
        MOV     A, M
        SUB     B
        ADI     2
        CPI     5
        JNC     APAR9
        PUSH    B
        PUSH    D
        PUSH    H
        CALL    PLACE
        MOV     H, B
        MOV     L, C
        SHLD    APY
        POP     H
        MOV     A, L
        STA     APL
        POP     H               ;X OF THE SHOT
        PUSH    H
        CALL    APAR1
        POP     D
        POP     B
        PUSH    PSW
        PUSH    D
        LHLD    APY
        MOV     D, B
        MOV     E, C
        CALL    APAR1
        POP     D
        MOV     H, A
        POP     PSW
        CMP     H
        JNC     APAR2
        MOV     A, H
APAR2:  MOV     H, A
        LDA     APL
        MOV     L, A
        MOV     A, H
        RET
APAR9:  MVI     A, 255
        RET
APAR1:  MOV     A, L            ;|HL - DE| / 4, 255 AT MOST
        SUB     E
        MOV     L, A
        MOV     A, H
        SBB     D
        MOV     H, A
        ORA     A
        CM      NEG
        MOV     A, H
        CPI     4
        MVI     A, 255
        RNC
        DAD     H
        DAD     H
        DAD     H
        DAD     H
        DAD     H
        DAD     H
        MOV     A, H
        RET
;
; THE BALL BURSTS AT DE, BC. NOBODY WITHIN ONE AND A HALF CELLS SURVIVES THAT, ONLY THE QUEEN
;
BLAST:  PUSH    B
        PUSH    D
        MVI     A, 13
        CALL    SPLA1
        LXI     H, FXBLAST
        CALL    PLAY
        CALL    FLYE
        POP     D
        POP     B
        LDA     THIS
        PUSH    PSW
        MVI     L, NBUG-1
BLAS1:  CALL    APART
        CPI     96
        JNC     BLAS3
        CPI     30
        MVI     A, 10
        JNC     BLAS2
        MVI     A, 14
BLAS2:  PUSH    B
        PUSH    D
        PUSH    H
        MOV     H, A
        MOV     A, L
        STA     THIS
        MOV     A, H
        CALL    HARM
        POP     H
        POP     D
        POP     B
BLAS3:  DCR     L
        JP      BLAS1
        POP     PSW
        STA     THIS
        JMP     SPOTS           ;(SOME OF THEM ARE GONE)
;
