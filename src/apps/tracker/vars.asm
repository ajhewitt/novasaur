;
; ---------------------------------------------------------------------
; VARIABLES, ALL OF THEM 0 AT THE START OF A SONG
; ---------------------------------------------------------------------
;
CLEARB:
VARS:   DS      16              ;VOICE 1 TO 3 AT 4, 8, 12: NOTE, CHANNEL, START. LEVELS AT 1, 2, 3
T:      DS      2               ;FRAMES SINCE THE START = WHAT SOUNDS NOW
DT:     DS      2               ;THE NEXT FRAME TO DRAW
TR:     DS      1               ;BOTH AS ROWS: THE SAME, OR HALF IF SLOW
DR:     DS      1
SLOW:   DS      1
PT:     DS      2               ;WHERE THE PARSER IS
LASTE:  DS      1               ;TIME OF THE LAST EVENT
WPTR:   DS      2               ;THE RING: NEXT EVENT TO WRITE,
DPTR:   DS      2               ;TO DRAW,
PPTR:   DS      2               ;TO PLAY
NOWF:   DS      1               ;TICKS OF THE SONG, FRACTION FIRST
NOW:    DS      2
TPF:    DS      3               ;TICKS PER FRAME * 256
PPQF:   DS      4
COUNT:  DS      1
NTRK:   DS      1
OPTR:   DS      2
TAIL:   DS      1
PARAM:  DS      1
CHANP:  DS      2
LASTF:  DS      1               ;FRAME OF THE LAST TICK
FRAMES: DS      1               ;FRAMES SINCE THEN
PFRAME: DS      1               ;FRAME IN WHICH THE PARSER BEGAN
WAITF:  DS      1               ;THE SAME FOR THE TIME BEFORE THE START
WAITN:  DS      1
KROW:   DS      1               ;FIRST ROW OF THE KEYS
CUT:    DS      2               ;FRAMES UNTIL A DRUM CHANGES, AND WHAT IT CHANGES TO
LINE:   DS      1
KQR:    DS      1
KQW:    DS      1
REL1:   DS      1
REL2:   DS      1
REL3:   DS      1
PAUSED: DS      1               ;1: BY THE SPACE BAR, 2: BEFORE THE START
KUP:    DS      1
STALLS: DS      1               ;HOW OFTEN THE SONG HAD TO WAIT
DRLAST: DS      1               ;THE LAST DRUM,
DRUNT:  DS      2               ;UNTIL WHEN ONES THAT MATTER LESS ARE LEFT OUT,
DRAT:   DS      2               ;WHEN IT HITS,
DRPTR:  DS      2               ;AND WHERE THAT IS IN THE RING
LOWN:   DS      1               ;A NOTE, AND A VOICE, WHILE WE LOOK FOR ONE
LOWV:   DS      1
NWAIT:  DS      1               ;NOTES THAT WAIT FOR A VOICE
RTIME:  DS      1               ;WHEN A FREE VOICE GOES TO ONE OF THEM
NEWN:   DS      17              ;NEW NOTES OF THIS ROW
KQ:     DS      32              ;KEYS THAT CHANGE THEIR COLOR
CHANS:  DS      64              ;INSTRUMENT, VOLUME+EXPRESSION, THEIR PRODUCT, PEDAL+LAST VOICE
ORDER:  DS      34              ;THE TRACKS, FF AT THE END
        ORG     ($+255)&0FF00H
TRACKS: DS      256
POLY:   DS      16              ;NOTES THAT ARE ON, FOR EACH CHANNEL
RANK:   DS      16              ;WHO GIVES WAY FIRST, AND 8 MORE FOR A CHORD
WAITL:  DS      24              ;NOTES THAT WAIT FOR A VOICE. THEIR CHANNELS, 8 AFTER THAT, LEVEL+INSTRUMENT, 16
CLEARN  EQU     $-CLEARB
FBASE:  DB      0               ;THE RING: FIRST PAGE, AND THE ONE AFTER THE LAST
FEND:   DB      0
        ORG     ($+255)&0FF00H
ROW0:   DS      256             ;THE NEXT ROW, WITHOUT A LINE,
ROW1:   DS      256             ;WITH THE LINE OF THE BASS DRUM,
ROW2:   DS      256             ;OF THE SNARE DRUM
KUPPER: DS      256             ;THE KEYS WITH THEIR COLORS
KLOWER: DS      256
;
; THE SONG. A FILE GOES HERE, TOO
;
SONG:
