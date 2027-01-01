; ---------------------------------------------------------------------
; SOUND
; ---------------------------------------------------------------------
;
; UNPACK.ASM HAS FILLED ROWS A6-AF, C2-C5 AND F6-FF OF VIDEO MEMORY WITH EFFECTS, C6-F5 WITH
; INSTRUMENTS, 240 BYTES = 100 MS IN EACH. THE FIRMWARE PLAYS A ROW BY ITSELF, COLUMN 0 TO
; 239, THEN THE NEXT ONE. ROWS A0-A5 ARE FOR THE LONGER EFFECTS, WHICH ARE NOT HEARD SO OFTEN:
; THE SERVER KEEPS THEM AND SENDS THEM WHEN THEY ARE NEEDED
;
; THE MUSIC IS PUT TOGETHER WHILE IT PLAYS. ROWS B4-BE ARE A RING, BF-C1 ARE THE FIRST
; THREE AGAIN: THAT LEAVES 300 MS TO GO BACK TO THE START. COMP WRITES THE NEXT CELL (A SIXTEENTH)
; INTO THE RING, SOUND CALLS IT WHENEVER LESS THAN 8 ROWS ARE READY.
;
; A NOTE IS A CHAIN OF SEGMENTS. FIVE TABLES DESCRIBE THEM: BYTES, COLUMN, ROW, HOW OFTEN,
; WHICH ONE COMES NEXT. A DRUM TAKES THE FIRST PART OF ITS CELL FOR ITSELF. PATTERNS ARE 16
; CELLS (0: GOES ON, ELSE A SEGMENT), A BAR IS ONE PATTERN OF NOTES AND ONE OF DRUMS. ALL
; THIS STANDS BESIDE THE PICTURES, IN COLUMNS 200-239 OF THE ROWS FROM 0 ON. (THE MONITOR
; GETS ONLY COLUMNS 0-198, NOTHING ELSE MAY STAND THERE THAT IS NOT BLACK.) THE TABLES OF
; THE SEGMENTS ARE COPIED INTO THE UNUSED PARTS OF PAGES F0-F4, THE FIVE ROWS OF SAMPLES
; THAT ARE HEARD MOST INTO UNUSED PAGES. FROM THERE THEY NEED ONLY ONE COPY
;
; AN EFFECT TAKES THE PLACE OF THE MUSIC, WHICH THEN GOES ON AS IF IT HAD BEEN PLAYING ALL
; THE TIME
;
; EFFECT [HL]: IMPORTANCE, PAGE (0: IT IS ALWAYS THERE), FIRST ROW, LAST ROW, FRAMES
;
PLAY:   LDA     PRIO            ;0: NO EFFECT NOW
        MOV     B, A
        MOV     A, M
        CMP     B
        RC                      ;SOMETHING MORE IMPORTANT IS TO BE HEARD
        STA     PRIO
        INX     H
        MOV     A, M
        INX     H
        PUSH    H
        PUSH    B
        LXI     D, FXTAG        ;WHICH ONE IS IN ROWS A0-A5?
        XCHG
        ORA     A
        JZ      PLAY1
        CMP     M
        JZ      PLAY1
        MOV     M, A
        XCHG
        MOV     D, A            ;GET THIS ONE
        MVI     E, 0
        MOV     C, M
        INX     H
        MOV     A, M
        SUB     C
        INR     A
        MOV     B, A
        MOV     H, C
        MOV     L, E
        MVI     C, 0C3H
        CALL    ASK
PLAY1:  POP     B
        MOV     A, B
        ORA     A
        PUSH    PSW
        CZ      KEEP            ;REMEMBER WHERE THE MUSIC IS
        POP     PSW
        CNZ     SILENT
        POP     H
        MOV     D, M
        INX     H
        MOV     E, M
        INX     H
        MOV     A, M
        STA     SLEFT
        MVI     A, 1            ;(COLUMN 0 COULD START WITH A SAMPLE FROM COLUMN 255)
;
; PLAY ROWS D TO E FROM COLUMN A ON. THE COLUMN COMES FIRST: IF THE ROW THAT PLAYS NOW WERE
; JUST OVER, THE FIRMWARE WOULD GO ON TO ROW D+1. IT COMES A SECOND TIME BECAUSE THE FIRST
; ONE IS LOST IF NOTHING PLAYS
;
ROWS:   DCR     A
        MVI     H, PCMCOL
        CALL    KERN
        MOV     L, A
        MOV     A, E
        OUT     PCMEND
        MOV     A, D
        OUT     PCMROW
        MOV     A, L
        MVI     H, PCMCOL
        CALL    KERN
        LXI     H, LOUD
        MOV     A, M
        ORA     A
        RNZ                     ;(THE MODE AGAIN WOULD DISTURB THE STEPS OF THE PLAYER)
        MVI     A, 7
        MOV     M, A
        MVI     H, AUDIOM
;
; A -> CELL H OF THE KERNEL (ONLY THE FILL INSTRUCTION GETS THERE)
;
KERN:   MVI     L, 0FFH
        LXI     B, 101H
        DW      VFILL
        RET
;
KEEP:   LXI     H, LASTS
        CALL    SINCE
        LXI     H, RING*256
        SHLD    MPOS
        LDA     TUNE
        DCR     A
        RNZ                     ;NO MUSIC NOW
KEEP1:  IN      PCMROW
        PUSH    PSW
        LXI     H, PCMCOL*256+255
        LXI     D, MPOS
        LXI     B, 101H
        DW      GRAB            ;THE COLUMN, FFH AT THE END OF A ROW
        POP     B
        IN      PCMROW
        CMP     B
        JNZ     KEEP1           ;A NEW ROW IN BETWEEN
        LDA     CLK             ;4 STEPS FOR EACH COLUMN: WHERE WAS IT WHEN THE FRAME BEGAN?
        RRC
        RRC
        ANI     3FH
        MOV     C, A
        LXI     H, MPOS
        MOV     A, M
        INR     A
        SUB     C
        JNC     KEEP2
        ADI     240
        DCR     B
KEEP2:  MOV     M, A
        INX     H
        MOV     M, B
        RET
;
; NOTHING PLAYS, THE OUTPUT RESTS IN THE MIDDLE. (OUT 0AH WOULD PULL IT DOWN, A CLICK)
;
QUIET:  XRA     A
        STA     LOUD
        MVI     H, AUDIOM
        CALL    KERN
        MVI     H, AUDIO
        JMP     KERN
;
; THE MUSIC FROM THE NEXT CELL ON, AT THE START OF THE RING
;
TUNEON: MVI     A, 1
        STA     TUNE
        LXI     H, RING*256
        SHLD    WAT
TUNE1:  CALL    COMP
        LDA     WAT+1
        CPI     RING+RLEN-3
        JC      TUNE1
        LXI     D, RING*256+RING+RLEN+RCOPY-1
        MVI     A, 1
        JMP     ROWS
;
; TWICE PER PICTURE: IS THE EFFECT OVER, IS THE END OF THE RING REACHED, IS ENOUGH READY?
;
SOUND:  LDA     PRIO
        ORA     A
        JZ      MUSIC
        CALL    SILENT
        LDA     SLEFT
        SUB     C
        STA     SLEFT
        JZ      SOUND1
        JNC     SOUND4
SOUND1: XRA     A
        STA     PRIO
        LDA     TUNE
        ORA     A
        JZ      QUIET
        DCR     A
        JNZ     TUNEON          ;(M WAS PRESSED IN THE MEANTIME)
        LHLD    MPOS
        LDA     CLK
        RRC
        RRC
        ANI     3FH
        ADI     4               ;THIS TAKES 2 MS
        ADD     L
        JC      SOUND2
        CPI     240
        JC      SOUND3
SOUND2: SUI     240
        INR     H
SOUND3: MOV     D, H
        MVI     E, RING+RLEN+RCOPY-1
        JMP     ROWS
SOUND4: LDA     TUNE
        DCR     A
        RNZ
        LHLD    MPOS
        JMP     AHEAD
;
MUSIC:  LDA     TUNE
        ORA     A
        RZ
        IN      PCMROW
        MOV     H, A
        CPI     RING+RLEN
        JC      AHEAD
        LXI     H, PCMCOL*256+255
        LXI     D, ROWBUF
        LXI     B, 101H
        DW      GRAB
        LDA     ROWBUF          ;NOT WHEN THE ROW IS JUST OVER
        CPI     220
        IN      PCMROW
        MOV     H, A
        JNC     AHEAD
        SUI     RLEN
        MOV     H, A
        OUT     PCMROW
;
; ROW H PLAYS. LESS THAN 8 ROWS READY: ONE MORE CELL. LESS THAN 6: TWO, BECAUSE THE PICTURES
; COME SLOWLY NOW
;
AHEAD:  LDA     WAT+1
        SUB     H
        JNC     AHEA2
AHEA1:  ADI     RLEN
        JNC     AHEA1
AHEA2:  CPI     RLEN-3
        RNC
        CPI     RLEN-5
        CC      COMP
;
; THE NEXT CELL OF THE MUSIC. (AFTER GRAB AND BLIT DE STANDS BEHIND THE BYTES IN MEMORY, H IS
; THE NEXT ROW, B IS 0)
;
COMP:   LDA     CELLS           ;LEFT IN THIS BAR
        ORA     A
        CZ      NEXTB
        DCR     A
        STA     CELLS
        LHLD    NOTEP
        MOV     B, M            ;A NEW NOTE? (0: THE OLD ONE GOES ON)
        INR     L
        SHLD    NOTEP
        MOV     A, L
        ADI     15
        MOV     L, A
        MOV     C, M            ;A DRUM?
        MOV     A, B
        ORA     A
        CNZ     NOTE
        LDA     HEAD+1          ;BYTES IN A CELL
        MOV     B, A
        MOV     A, C
        ORA     A
        JZ      TAKE
        MOV     L, A
        MOV     E, A
        MVI     H, SEGT
        MOV     A, M
        CMP     B
        JC      COMP1
        MOV     A, B            ;(THE DRUM IS LONGER)
COMP1:  MOV     C, A
        LDA     TIMES
        DCR     A
        CZ      BELOW
        MOV     L, E
        MVI     H, SEGT+1
        MOV     E, M
        INR     H
        MOV     H, M
        MOV     L, E
        MOV     A, B
        SUB     C
        PUSH    PSW
        CALL    PIECE
        POP     PSW
        RZ
        MOV     B, A
;
; B BYTES OF THE NOTE
;
TAKE:   LDA     LEFT            ;OF THIS SEGMENT
        SUB     B
        JC      TAKE1
        STA     LEFT
        MOV     C, B
        LHLD    NBYTE
        MOV     A, L
        ADD     C
        STA     NBYTE
        JMP     PIECE
TAKE1:  ADD     B               ;NOT ENOUGH: ALL OF IT
        JZ      TAKE2
        MOV     C, A
        MOV     A, B
        SUB     C
        PUSH    PSW
        LHLD    NBYTE
        CALL    PIECE
        POP     B
TAKE2:  LXI     H, TIMES        ;THEN ONCE MORE, OR THE NEXT ONE
        DCR     M
        LDA     SEG
        JZ      TAKE3
        CALL    AGAIN
        JMP     TAKE
TAKE3:  MOV     L, A
        MVI     H, SEGT+4
        MOV     A, M
        CALL    NOTE
        JMP     TAKE
;
; IF IT IS NOT A LOOP THE NOTE GOES ON BELOW A DRUM OF C BYTES
;
BELOW:  LXI     H, NBYTE
        MOV     A, M
        ADD     C
        MOV     M, A
        LXI     H, LEFT
        MOV     A, M
        SUB     C
        MOV     M, A
        RNC
        MVI     M, 0
        RET
;
; C BYTES -> THE RING, FROM COLUMN L OF A PAGE OF MEMORY (H >= 80H) OR OF ROW H+80H
;
PIECE:  XCHG
        MOV     A, D
        ORA     A
        JM      PIEC1
        XCHG
        ORI     80H
        MOV     H, A
        LXI     D, ROWBUF
        MVI     B, 1
        DW      GRAB
        MVI     E, 0
PIEC1:  LHLD    WAT
        MVI     A, 240
        SUB     L               ;THAT MANY FIT INTO THIS ROW
        CMP     C
        JC      PIEC5
PIEC2:  MOV     A, H
        CPI     RING+RCOPY
        JC      PIEC4
PIEC3:  MVI     B, 1
        DW      BLIT
        MOV     A, L
        ADD     C
        STA     WAT
        CPI     240
        RNZ
        MVI     L, 0            ;THE ROW IS FULL
        MOV     A, H
        CPI     RING+RLEN
        JNZ     PIEC6
        MVI     H, RING
PIEC6:  SHLD    WAT
        RET
PIEC4:  PUSH    D               ;THE FIRST ROWS ALSO STAND BEHIND THE LAST ONE
        PUSH    H
        ADI     RLEN
        MOV     H, A
        MVI     B, 1
        DW      BLIT
        POP     H
        POP     D
        JMP     PIEC3
PIEC5:  MOV     B, A            ;ONE PART INTO THIS ROW, ONE INTO THE NEXT
        MOV     A, C
        SUB     B
        PUSH    PSW
        MOV     C, B
        CALL    PIEC2
        POP     PSW
        MOV     C, A
        LHLD    WAT
        JMP     PIEC2
;
; THE NOTE THAT STARTS WITH SEGMENT A
;
NOTE:   STA     SEG
        MOV     L, A
        MVI     H, SEGT+3
        MOV     A, M
        STA     TIMES
        MOV     A, L
AGAIN:  MOV     L, A
        MVI     H, SEGT
        MOV     A, M
        STA     LEFT
        INR     H
        MOV     A, M
        INR     H
        MOV     H, M
        MOV     L, A
        SHLD    NBYTE
        RET
;
; THE NEXT BAR. A = ITS CELLS
;
NEXTB:  LXI     D, BARE         ;A PATTERN OF NOTES, ONE OF DRUMS
        CALL    TWO
        LDA     BARE
        LXI     D, NOTES
        CALL    PATT
        LDA     BARE+1
        CALL    PATT
        LXI     H, NOTES
        SHLD    NOTEP
        LDA     HEAD
        RET
;
; PATTERN A -> [DE]
;
PATT:   ORA     A
        RAR
        MVI     L, SIDE
        JNC     PATT1
        MVI     L, SIDE+16
PATT1:  ADI     PATROW
        MOV     H, A
        LXI     B, 110H
        DW      GRAB
        RET
;
; THE TABLES OF THE SEGMENTS -> PAGES F0-F4, FIVE ROWS OF SAMPLES -> THE PAGES IN HOMES
;
SEGS:   LXI     H, SIDE
        LXI     D, SEGT*256+64
SEGS1:  LXI     B, 3*256+40
        DW      GRAB
        MVI     E, 64
        INR     D
        MOV     A, D
        CPI     SEGT+5
        JNZ     SEGS1
        LXI     D, HOMES        ;AND THE FIRST ROWS OF SAMPLES
        LXI     H, SAMPLE*256
SEGS2:  LDAX    D
        ORA     A
        RZ
        INX     D
        PUSH    D
        MOV     D, A
        MVI     E, 0
        LXI     B, 1*256+240
        DW      GRAB
        POP     D
        JMP     SEGS2
;
; THE NEXT TWO BYTES OF THE SONG -> [DE]. AT ITS END THE NEXT SONG STARTS
;
TWO:    LHLD    SONGP
        PUSH    D
        PUSH    H
        LXI     B, 102H
        DW      GRAB
        POP     H
        POP     D
        MOV     A, L
        ADI     2
        MOV     L, A
        CPI     240
        JNZ     TWO1
        MVI     L, SIDE
        INR     H
TWO1:   SHLD    SONGP
        LDAX    D
        INR     A
        RNZ
        PUSH    D
        CALL    NSONG
        POP     D
        JMP     TWO
;
; THE NEXT SONG: 1 TO 4 IN TURN, OR SONGX AGAIN AND AGAIN (0: THE SLOW ONE, 5: THE QUEEN, 6: THE
; END)
;
NSONG:  LDA     SONGX
        ORA     A
        JP      SONGA
        LXI     H, SONGN
        INR     M
        MOV     A, M
        CPI     5
        JC      SONGA
        MVI     A, 1
        MOV     M, A
SONGA:  LXI     H, SONGT
        ADD     L
        MOV     L, A
        MOV     H, M
        MVI     L, SIDE
        SHLD    SONGP
        LXI     D, HEAD
        CALL    TWO             ;CELLS IN A BAR, BYTES IN A CELL
        XRA     A
        STA     CELLS
        MVI     A, REST
        JMP     NOTE
;
; ANOTHER SONG STARTS WHEN THE EFFECT THAT HAS JUST BEGUN IS OVER. THE LAST FLOOR HAS NONE OF THE
; FOUR
;
NEWSF:  LDA     NEXTF
        CPI     4
        MVI     A, 0            ;THE SLOW ONE, UNTIL SHE COMES
        JZ      NEWSX
        MVI     A, 80H
NEWSX:  STA     SONGX
NEWS:   CALL    NSONG
CUT:    LDA     SLEFT           ;7.5 FRAMES ARE ONE ROW
        ADI     7
        RRC
        RRC
        RRC
        ANI     31
        LHLD    MPOS
        ADD     H
        SUI     RING
        CPI     RLEN
        JC      CUT1
        SUI     RLEN
CUT1:
        ADI     RING
        MOV     H, A
        SHLD    WAT
        LDA     TUNE
        DCR     A
        RNZ
        CALL    COMP
        JMP     COMP
;
; THE MUSIC DURING AN EFFECT: 32 COLUMNS PER FRAME. C = FRAMES
;
SILENT: LXI     H, LASTS
        CALL    SINCE
        MOV     C, A
        LHLD    MPOS
        INR     A
        MOV     B, A
SILE1:  DCR     B
        JZ      SILE3
        MOV     A, L
        ADI     32
        MOV     L, A
        JC      SILE2
        CPI     240
        JC      SILE1
SILE2:  SUI     240
        MOV     L, A
        INR     H
        JMP     SILE1
SILE3:  MOV     A, H
        CPI     RING+RLEN
        JC      SILE4
        SUI     RLEN
        MOV     H, A
SILE4:  SHLD    MPOS
        RET
;
; M: MUSIC ON OR OFF
;
MKEY:   LDA     HELD
        ANI     80H
        LXI     H, MWAS
        CMP     M
        RZ
        MOV     M, A
        ORA     A
        RZ                      ;THE KEY WENT UP
        LXI     H, TUNE
        MOV     A, M
        ORA     A
        MVI     M, 0
        LDA     PRIO
        JZ      MKEY1
        ORA     A               ;OFF
        RNZ
        JMP     QUIET
MKEY1:  MVI     M, 2            ;ON, BUT AFTER THE EFFECT
        ORA     A
        RNZ
        JMP     TUNEON
;
