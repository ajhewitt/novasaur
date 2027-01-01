; ---------------------------------------------------------------------
; THE GUNS: 1 NAIL GUN, 2 MACHINE GUN, 3 PLASMA GUN. 0: HIS FIST
; ---------------------------------------------------------------------
;
; KEYS 1 TO 3
;
GUNKEY: LDA     PRESSD
        ANI     0EH
        RRC                     ;1, 2, 4
        LXI     H, HASW
        ANA     M
        RZ                      ;NONE, OR HE DOES NOT HAVE IT YET
        MVI     C, 0
GUNK1:  INR     C
        ORA     A
        RAR
        ORA     A
        JNZ     GUNK1
        MOV     A, C
        LXI     H, WEAPON
        CMP     M
        RZ
        MOV     M, A
        LXI     H, FXEMPTY
        CALL    PLAY
;
; HE TAKES ANOTHER GUN: IT COMES UP FROM BELOW
;
NEWGUN: CALL    HANDS
        MOV     M, A
        ADD     A               ;ITS PICTURES: 2 PAGES EACH
        ADI     GUNS/256-2
        STA     GUNPG
        LXI     H, 0            ;(AND PUNCH)
        SHLD    BLOW
        MVI     A, 20
        STA     RELOAD
        MVI     A, 28
        STA     GUNUP
        MVI     A, 8            ;THE SYMBOLS OF THE GUNS, ONE IN EACH PICTURE
        STA     HUDG
        MVI     A, 2
        STA     HUDN+1
        RET
;
; A = WHAT HE CAN USE NOW, [HL] = WHAT HIS HANDS HOLD: THE GUN HE HAS CHOSEN, OR 0, HIS FIST, IF HE HAS
; NOT FOUND THAT GUN YET OR HAS NOTHING TO LOAD IT WITH. IT STAYS CHOSEN
;
HANDS:  LDA     WEAPON
        CPI     3
        JNZ     HANDS1
        INR     A               ;ITS BIT: 1, 2, 4
HANDS1: LXI     H, HASW
        ANA     M
        JZ      HANDS2
        CALL    AMMO
        MOV     A, M
        ORA     A
        JZ      HANDS2
        LDA     WEAPON
HANDS2: LXI     H, HAND
        RET
;
; BEFORE THE PICTURE: IS THERE A SHOT?
;
PULL:   LXI     H, PUNCH        ;THE NEXT PICTURE OF A BLOW
        MOV     A, M
        ORA     A
        JZ      PULL8
        DCR     M
PULL8:  CALL    HANDS           ;THE LAST NAIL IS GONE, OR HE HAS FOUND SOME
        CMP     M
        CNZ     NEWGUN
        LXI     H, RELOAD
        LDA     TICKS
        MOV     B, A
        MOV     A, M
        SUB     B
        JNC     PULL1
        XRA     A
PULL1:  MOV     M, A
        MOV     B, A
        XRA     A
        STA     FIRE
        LDA     DEAD
        MOV     C, A
        LDA     RIDE
        ORA     C
        RNZ
        LXI     D, BLOW         ;ONE BLOW EACH TIME THE KEY GOES DOWN, THE NEXT ONE MAY WAIT FOR THE LAST
        LDA     PRESSD
        ANI     16
        JZ      PULL6
        STAX    D
PULL6:  MOV     A, B
        ORA     A
        RNZ
        LDA     HAND
        ORA     A
        JNZ     PULL7
        LDAX    D
        ORA     A
        RZ
        XRA     A
        STAX    D
        INR     A
        STA     FIRE
        MVI     M, 24
        MVI     A, 3
        STA     PUNCH
        RET
PULL7:  LDA     HELD
        ANI     64
        RZ
        LDA     HAND
        CPI     2
        MVI     M, 21           ;3 1/2 NAILS PER SECOND
        LXI     D, NAILS
        JC      PULL3
        MVI     M, 6            ;OR AS MANY AS THERE ARE PICTURES
        JZ      PULL3
        MVI     M, 0            ;PLASMA: ONLY IF A BALL CAN FLY, THREE AT ONCE
        LXI     D, KIND*256+NPLA
PULL4:  LDAX    D
        ORA     A
        JZ      PULL5
        INR     E
        MOV     A, E
        CPI     NSPL
        JNZ     PULL4
        RET                     ;(THE NEXT ONE AS SOON AS ONE OF THEM HAS BURST)
PULL5:  MVI     M, 24
        LXI     D, PLASMA
PULL3:  LDAX    D
        ORA     A
        JZ      PULL2
        DCR     A
        STAX    D
        MVI     A, 2
        STA     HUDN+1
        DCR     A
        STA     FIRE
        RET
PULL2:  MVI     M, 21
        LXI     H, FXEMPTY
        JMP     PLAY
;
; BEHIND THE WALLS OF THE PICTURE (ROW B2 HAS THEIR SIZES): WHOM DOES IT HIT?
;
SHOOT:  LDA     FIRE
        ORA     A
        RZ
        LDA     HAND
        LXI     H, FXSWING
        ORA     A
        JZ      SHOO0
        CPI     2
        LXI     H, FXSHOT
        JC      SHOO0
        LXI     H, FXMGUN
        JNZ     LAUNCH
SHOO0:  CALL    PLAY
        LXI     H, 0B255H       ;THE WALL IN THE MIDDLE
        LXI     D, ROWBUF
        LXI     B, 101H
        DW      GRAB
        LDA     HAND            ;HIS FIST REACHES ONE CELL AND A HALF
        ORA     A
        JNZ     SHOO5
        LXI     H, ROWBUF
        MVI     A, REACH
        CMP     M
        JC      SHOO5
        MOV     M, A
SHOO5:
        LHLD    LAST1           ;FROM THE NEAREST ONE ON
        MVI     H, LIST
SHOO1:  MOV     A, L
        CPI     2
        RC
        MOV     C, M
        LDA     ROWBUF
        MOV     B, A
        MOV     A, C
        CMP     B
        RC                      ;THIS ONE AND ALL OTHERS ARE BEHIND THE WALL
        INR     L
        MOV     E, M
        DCR     L
        MVI     D, KIND
        LDAX    D
        DCR     A
        CPI     4
        JNC     SHOO3           ;NOT A LIVING BEETLE
        MVI     D, COLH
        LDAX    D
        ORA     A
        JNZ     SHOO3
        DCR     D
        LDAX    D
        SUI     85
        JNC     SHOO2
        CMA
        INR     A
SHOO2:  MOV     B, A            ;B = COLUMNS BESIDE THE MIDDLE
        PUSH    H
        MOV     A, C            ;HOW WIDE IS A PICTURE OF THIS SIZE?
        ADI     (WIDTHS-192)&0FFH
        MOV     L, A
        MVI     A, (WIDTHS-192)/256
        ACI     0
        MOV     H, A
        MOV     A, M
        MOV     C, A
        MVI     D, KIND
        LDAX    D
        CPI     4
        MOV     A, C
        JZ      SHOO4           ;THE QUEEN IS TWICE AS WIDE
        RRC
        ANI     7FH
SHOO4:  POP     H
        RRC
        ANI     7FH
        ADI     2
        CMP     B
        JNC     HIT
SHOO3:  DCR     L
        DCR     L
        JMP     SHOO1
;
; BEETLE E IS HIT BY A NAIL OR HIS FIST
;
HIT:    MOV     A, E
        STA     THIS
        MOV     L, A
        CALL    PLACE
        CALL    SPLASH
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        SUI     4               ;THE QUEEN'S SHELL TAKES HALF OF IT
        MVI     A, 1
        JZ      HARM
        INR     A               ;ALL OTHERS LOSE 2, FROM BOTH GUNS
;
; BEETLE THIS LOSES A
;
HARM:   MOV     B, A
        LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        ORA     A
        RZ
        CPI     4
        JZ      HARM1
        MVI     H, VY           ;IT FORGETS WHAT IT WANTED TO DO. (NOT SO THE QUEEN)
        MVI     M, 0
HARM1:  MVI     H, LIFE
        MOV     A, M
        SUB     B
        MOV     M, A
        JZ      DIES
        JC      DIES
        LXI     H, FXHIT
        JMP     PLAY
DIES:   CALL    PLACE
;
; BEETLE THIS DIES AT DE, BC
;
HIT3:   PUSH    D
        PUSH    B
        LDA     THIS
        MOV     L, A
        MVI     H, WAYS         ;ITS CELLS ARE FREE
        MOV     D, M
        DCR     H
        MOV     B, M
        DCR     H
        MOV     C, M
        CALL    AT
        MVI     M, 1
        MOV     A, D
        CPI     4
        JNC     HIT4
        CALL    ONE
        CALL    AT
        MVI     M, 1
HIT4:   LDA     THIS
        MOV     L, A
        MVI     H, KIND
        MOV     A, M
        ADI     4
        STA     SPKIND
        CALL    NOMORE
        LXI     H, NEXTD        ;ITS BODY IS A THING OF ITS OWN: 17 TO 20 IN TURN
        MOV     A, M
        INR     A
        CPI     NTHG
        JNZ     HIT5
        MVI     A, NDEAD
HIT5:   MOV     M, A
        MOV     L, A
        MVI     H, KIND
        LDA     SPKIND
        MOV     M, A
        POP     B
        POP     D
        INR     H
        MOV     M, E
        INR     H
        MOV     M, C
        MVI     H, XCELL
        MOV     M, D
        INR     H
        MOV     M, B
        INR     H
        MVI     M, 8
        PUSH    H
        MOV     C, D
        CALL    ROOMOF
        POP     H
        MVI     H, ROOM
        MOV     M, A
        MOV     B, L            ;AND IT TAKES THE BEETLE'S PLACE IN THIS PICTURE
        LDA     THIS
        MOV     C, A
        MVI     H, COLL
        MOV     L, C
        MOV     A, M
        MOV     L, B
        MOV     M, A
        INR     H
        MOV     L, C
        MOV     A, M
        MOV     L, B
        MOV     M, A
        LXI     H, LIST*256+3
HIT6:   LDA     LAST1
        CMP     L
        JC      HIT7
HIT8:   MOV     A, M
        CMP     C
        JNZ     HIT9
        MOV     M, B
HIT9:   INR     L
        INR     L
        JMP     HIT6
HIT7:   INR     A               ;(THE LAST ONE STANDS BEHIND ITS SIZE)
        CMP     L
        JZ      HIT8
        LXI     H, ALIVE
        DCR     M
        LXI     H, LEFTN
        DCR     M
        LHLD    KILLS
        INX     H
        SHLD    KILLS
        MVI     A, 2
        STA     HUDN+2
        LXI     H, FXKILL
        LDA     SPKIND
        CPI     8
        JNZ     PLAY
        MVI     A, 1            ;THE QUEEN!
        STA     WON
        MVI     A, 6
        STA     SONGX
        LXI     H, FXFALL
        CALL    PLAY
        JMP     NEWS
;
; A BALL OF PLASMA, STRAIGHT AHEAD
;
LAUNCH: LXI     H, KIND*256+NPLA-1
LAUN3:  INR     L
        MOV     A, L
        CPI     NSPL
        RZ                      ;(NEVER: PULL HAS SEEN A FREE PLACE)
        MOV     A, M
        ORA     A
        JNZ     LAUN3
        MVI     M, 11
        MVI     H, ROOM
        MVI     M, 0FFH
        MVI     H, WAYS
        MVI     M, 8
        LDA     XF
        MVI     H, XFR
        MOV     M, A
        INR     H
        LDA     YF
        MOV     M, A
        MVI     H, XCELL
        LDA     XC
        MOV     M, A
        INR     H
        LDA     YC
        MOV     M, A
        PUSH    H
        LDA     ANG
        MVI     H, VY
        CALL    LAUN2
        LDA     ANG
        ADI     64
        MVI     H, VX
        CALL    LAUN2
        POP     H
        LXI     H, FXPLAS
        JMP     PLAY
LAUN2:  PUSH    H               ;[HL] = 3/4 SIN A
        DW      SINE
        MOV     H, A
        RLC
        MOV     A, H
        RAR
        MOV     H, A
        RLC
        MOV     A, H
        RAR
        ADD     H
        POP     H
        MOV     M, A
        RET
;
