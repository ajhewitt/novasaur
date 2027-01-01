// The soundtrack of Pest Ctrl. A bar is a row of cells (sixteenths). Notes: E F Gb G A Bb B C D Eb = power chord, small letter =
// the same string muted, 'E = the chord at half the level, E/5 = a melody note above the chord (degree of E minor: 1 E 2 F#
// 3 G 4 A b Bb 5 B 6 C 7 D # D# 8 E'), p.. = soft notes, . goes on, , = silence.
// Drums: K kick, S snare, H hat, O open hat, X crash, T U V toms from high to low, s ghost snare, k soft kick, q short kick
'use strict';
const D = {
  // ---- drum patterns, 16 cells
  rock: 'K . H . S . H . K . H . S . H .',
  rockX: 'X . H . S . H . K . H . S . H .',
  push: 'K . H K S . H K . K H . S . H s',
  pushX: 'X . H K S . H K . K H . S . H s',
  dbl: 'K . q q S . q q K . q q S . q q',
  dblX: 'X . q q S . q q K . q q S . q q',
  run: 'q . H q S . q . q . H q S . q s',
  runX: 'X . H q S . q . q . H q S . q s',
  half: 'K . . . H . . . S . . . H . . .',
  halfX: 'X . . . H . . . S . . . H . K .',
  half2: 'K . . K H . . . S . . . H . K .',
  half3: 'K . H . . . K K S . . . O . . .',
  skank: 'K . S . K . S . K . S . K . S .',
  skanX: 'X . S . K . S . K . S . K . S .',
  skan2: 'K H S H K K S H K H S H K K S s',
  four: 'K . H . K . H . K . H . K . H .',
  trip: 'K . . K . . S . K . . K . . S .',
  tripX: 'X . . K . . S . K . . K . . S .',
  toms: 'K . T . U . K . T . U . V . V .',
  stop: 'X . . . K . . . H H H H S . S .',
  fillA: 'K . H . S . H . S S T T U U V V',
  fillB: 'K . H . S . H . K . S S . S S S',
  fillC: 'T T . U U . V V . S S S S S S S',
  fillD: 'K . H . S . S . T . T U . U V V',
  climb: 'S . H . S . H . S . H . S . H .',
  roll: 'S . S . S . S . S . S . S S S S',
  hats: 'K . . . H . . . H . . . H . . .',
  hat8: 'K . H . H . H . K . H . H . H .',
  crash: 'X . . . . . . . . . . . . . . .',
  none: '. . . . . . . . . . . . . . . .',
  heart: 'k . k . . . . . . . . . . . . .',
  hear2: 'k . k . . . . . . . . . H . H .',
  // 12 cells
  shuf: 'K . H S . H K . H S . H',
  shufX: 'X . H S . H K . H S . H',
  shuf2: 'K . H S . K . . K S . H',
  shufF: 'K . H S . H S S S T U V',
  shufS: 'X . . . . . K . H S . .'
};
const SONGS = {
  // ---- title and death: slow, dark, hardly any drums
  calm: {
    cell: 240,
    bars: [
      'pE . . . pB . . . pe . . . pf . . . |heart',
      'pg . . . pf . . . pe . . . pB . . . |heart',
      'pC . . . pG . . . pe . . . pg . . . |heart',
      'pf . . . pe . . . pD . . . . . . . |hear2',
      'pE . . . pB . . . pe . . . pg . . . |heart',
      'pb . . . pg . . . pf . . . pe . . . |heart',
      'pC . . . pG . . . pe . . . pB . . . |heart',
      "'B . . . . . . . . . . . . . . . |hear2"
    ]
  },
  // ---- 1: E, 150 beats per minute
  nails: {
    cell: 240,
    bars: [
      'E . . . . . . . . . . . F . . . |crash',
      'E . . . . . . . . . . . Bb . A . |hats',
      'e . e e e . e e e . e e F . . . |hat8',
      'e . e e e . e e e . e e G . F . |fillB',
      // the riff
      'E . e e E . e e F . . e e e Bb . =a1 |rockX',
      'E . e e E . e e F . . e e e C . =a2 |rock',
      'a1 |rock',
      'E . e e G . e e F . e e Bb . . . =a3 |push',
      'a1 |rockX',
      'a2 |push',
      'E . e e E . e e G . . e A . Bb . =a4 |rock',
      'E . e e G . e e E/5 . E/4 . E/3 . E/1 . |fillB',
      // a fourth higher and back
      'a1+5 |pushX',
      'a2+5 |push',
      'a1 |rock',
      'E . e e E . e e E/3 . E/4 . E/5 . E/7 . |push',
      'E . . E . . e e G . . G . . F . =b1 |tripX',
      'E . . E . . e e A . . Bb . . A . =b2 |trip',
      'b1 |trip',
      'E e e E e e E e e E e e G . F . =b3 |fillD',
      // the tune, half as fast
      'E/5! . . . . . . . E/3! . . . E/4! . . . |halfX',
      'C/3! . . . . . . . C/1! . . . C/3! . . . |half',
      'G/5! . . . . . . . G/7! . . . G/5! . . . |half',
      'D/4! . . . . . . . . . . . D/2! . . . |half2',
      'E/5! . . . . . . . E/8! . . . . . . . |halfX',
      'C/6! . . . . . . . C/5! . . . C/3! . . . |half',
      'A/4! . . . . . . . A/6! . . . A/5! . . . |half2',
      'B/5! . . . . . . . B/#! . . . . . . . |fillC',
      // stops and a climb
      'E . , , E . , , e e e e F . G . |stop',
      'E . , , E . , , e e e e Bb . A . |stop',
      'E . e e F . e e Gb . e e G . e e |climb',
      'A . A . Bb . Bb . B . B . B B B B |roll',
      // melody over the muted string, double kick
      'E/5 e e E/5 e e E/4 e E/3 e e E/3 e e E/2 e =p1 |runX',
      'E/1 e e E/1 e e E/2 e E/3 e e E/3 e e E/4 e =p2 |run',
      'p1 |run',
      'E/8 e e E/8 e e E/7 e E/5 e e E/5 e e E/4 e =p3 |push',
      'p1 |runX',
      'p2 |run',
      'p3 |run',
      'E/3 e e E/2 e e E/1 e F . . . G . . . |fillA',
      // the riff once more, faster drums
      'a1 |dblX',
      'a2 |dbl',
      'a4 |dbl',
      'a3 |fillA',
      'a1+5 |dblX',
      'a3+5 |dbl',
      'b3 |dbl',
      'E . . . . . . . . . . . . . . . |crash'
    ]
  },
  // ---- 2: A, 171 beats per minute
  stampede: {
    cell: 210,
    bars: [
      ', . . . . . . . . . . . . . . . |toms',
      'a . a a a . a a a . a a a . a a |toms',
      'E . e e E . e e E . e e G . Gb . =s1 +5 |skanX',
      's1+5 |skank',
      's1+5 |skank',
      'E . e e E . e e E . e e Bb . A . =s2 +5 |skan2',
      's1+5 |skanX',
      's1+5 |skank',
      'E . e e G . e e A . e e Bb . B . =s3 +5 |skank',
      'E e E e E e E e G . F . E . . . =s4 +5 |fillB',
      // open chords
      'F . F . . F . F G . G . . G . G =u1 |rockX',
      'A . A . . A . A A . . . G . . . =u2 |rock',
      'u1 |rock',
      'C . C . . C . C B . . . . . . . |push',
      'u1 |rockX',
      'u2 |rock',
      'F . . F . . G . G . . A . . B . |push',
      'E . . . . . . . E . E . E . E E |fillA',
      // slow and heavy
      'A . . . . . a a . . a a Bb . A . =h1 |halfX',
      'A . . . . . a a . . a a C . Bb . =h2 |half3',
      'h1 |half2',
      'A . . . Eb . . . D . . . C . Bb . |half3',
      'h1 |halfX',
      'h2 |half3',
      'F . . . . . . . G . . . . . . . |half2',
      'E . . . . . . . . . E . F . Gb . |fillC',
      // runs
      'A/4 a A/6 a A/8 a A/6 a A/5 a A/6 a A/8 a A/5 a =r1 |runX',
      'G/5 g G/7 g G/5 g G/7 g G . . . . . . . |dbl',
      'r1 |run',
      'E/8 e E/7 e E/5 e E/7 e E/5 e E/4 e E/3 e E/2 e =r2 |run',
      'r1 |runX',
      'r2 |run',
      'F . F F G . G G A . A A B . B B |climb',
      'C . C C D . D D E . E E E E E E |roll',
      's1+5 |skanX',
      's2+5 |skan2',
      's1+5 |skank',
      's3+5 |skan2',
      's1+5 |skanX',
      's2+5 |skank',
      's4+5 |fillD',
      'A . . . . . . . . . . . . . . . |crash'
    ]
  },
  // ---- 3: E, beats of three cells
  shuffle: {
    cell: 240,
    bars: [
      'E . e E . e G . e A . e =w1 |shufX',
      'w1 |shuf',
      'E . e E . e Bb . A G . e =w2 |shuf',
      'w1 |shuf2',
      'w1+5 |shuf',
      'w2+5 |shuf',
      'w1 |shuf',
      'w2 |shuf2',
      'B . b B . b D . b E . b |shuf',
      'A . a A . a C . a D . a |shuf',
      'w1 |shuf',
      'E . e E . e B . B Bb . A |shufF',
      // stops
      'E . , , , , E . , G . E =v1 |shufS',
      'E . , , , , e . e e . e |shufS',
      'v1 |shufS',
      'E . , , , , Bb . , A . G |shufF',
      'w1+5 |shufX',
      'w2+5 |shuf2',
      'w1 |shuf',
      'w2 |shuf',
      'E/5 . E/4 E/3 . E/1 . . e E/3 . E/4 =l1 |shuf',
      'E/5 . . E/7 . E/5 . . e E/4 . E/3 =l2 |shuf2',
      'l1 |shuf',
      'E/8 . E/7 E/5 . E/4 E/3 . E/2 E/1 . e |shufF',
      'w1 |shufX',
      'w2 |shuf',
      'l1 |shuf',
      'l2 |shuf2',
      'A/4 . A/6 A/5 . A/4 . . a A/6 . A/5 |shuf',
      'A/8 . . A/6 . A/5 A/4 . a a . a |shuf',
      'l1 |shuf',
      'w2 |shuf2',
      'B . b B . b A . a A . a |shuf',
      'w2 |shuf2',
      'E . , G . , A . , Bb . , |shufF',
      'E . . . . . . . . . . . |shufX'
    ]
  },
  // ---- 4: slow and heavy, 141 beats per minute
  giant: {
    cell: 255,
    bars: [
      'E . . . . . . . . . . . Bb . A . =x1 |halfX',
      'E . . . . . . . . . . . F . G . =x2 |half2',
      'x1 |half',
      'E . . . Eb . . . D . . . C . . . =x3 |half3',
      'x1 |halfX',
      'x2 |half2',
      'E . . . . . e e G . . . F . . . =x4 |half3',
      'B . . . . . . . . . . . b b b b |fillC',
      // the same at twice the speed
      'E . e e e e Bb . A . e e e e F . =y1 |rockX',
      'E . e e e e Bb . A . e e G . F . =y2 |push',
      'y1 |rock',
      'E . e e E . Eb . D . d d D . C . |push',
      'y1 |rockX',
      'y2 |push',
      'y1+5 |rock',
      'B . b b B . b b A . A . G . G . |fillB',
      'E/3! . . . . . E/4! . E/5! . . . E/4! . E/3! . |halfX',
      'G/5! . . . . . . . G/7! . . . . . . . |half2',
      'A/6! . . . . . A/5! . A/4! . . . . . . . |half',
      'B/#! . . . . . . . B/5! . . . . . . . |half3',
      'E/8! . . . . . E/5! . E/4! . . . E/3! . . . |halfX',
      'C/3! . . . . . C/5! . C/6! . . . . . . . |half2',
      'D/4! . . . D/2! . . . G/5! . . . G/7! . . . |half',
      'E . . . . . . . . . e e e e e e |fillC',
      'x1 |halfX',
      'x3 |half3',
      'y1 |dblX',
      'y2 |dbl',
      'y1 |dbl',
      'y2+5 |dbl',
      'x4 |half3',
      'E . . . . . . . . . . . . . . . |crash'
    ]
  },
  // ---- 5: the queen. E, 180 beats per minute
  queen: {
    cell: 200,
    bars: [
      'E . . . . . . . F . . . . . . . |crash',
      'E . . . . . . . Bb . . . A . . . |halfX',
      'E e e E e e F e e E e e Bb e A e =q1 |dblX',
      'E e e E e e F e e G . . F . Eb . =q2 |dbl',
      'q1 |dbl',
      'E e e E e e F e e Bb . . B . C . =q3 |fillD',
      'q1+5 |dblX',
      'q1+5 |dbl',
      'q1 |dbl',
      'q3 |fillB',
      // heavy, half as fast
      'E . . . . . F . . . . . E . . . =d1 |halfX',
      'G . . . . . F . . . . . Eb . . . =d2 |half3',
      'd1 |half2',
      'Bb . . . . . A . . . G . F . . . |half3',
      'E/8! . . . . . . . E/7! . . . E/5! . . . |halfX',
      'C/6! . . . . . . . C/5! . . . C/3! . . . |half2',
      'A/4! . . . . . . . A/5! . . . A/6! . . . |half',
      'B/5! . . . . . . . B/#! . . . B . B . |fillC',
      // she comes after him
      'E/5 e E/5 e E/7 e E/5 e F . F . E/5 e E/3 e =n1 |runX',
      'E/3 e E/3 e E/5 e E/3 e G . G . F . F . =n2 |run',
      'n1 |run',
      'E/8 e E/7 e E/5 e E/4 e E/3 e E/2 e E/1 e e e |run',
      'n1 |runX',
      'n2 |run',
      'A/4 a A/4 a A/6 a A/4 a Bb . Bb . A/4 a A/8 a |run',
      'B . b B . b B . C . C . D . Eb . |climb',
      'E . , , E . , , F . , , F . , , |stop',
      'E . , , E . , , Bb . A . G . F . |stop',
      'q1 |skanX',
      'q2 |skank',
      'q1 |dblX',
      'q3 |fillA'
    ]
  },
  // ---- 6: the end
  won: {
    cell: 240,
    bars: [
      'G/5! . . . G/5! . G/7! . . . . . . . . . |rockX',
      'D/4! . . . D/2! . D/4! . . . . . . . . . |rock',
      'E/3! . . . E/3! . E/5! . . . . . E/4! . . . |rock',
      'C/3! . . . C/5! . C/6! . . . C/5! . C/3! . . . |push',
      'G/5! . . . G/7! . . . G/5! . . . G/7! . . . |rockX',
      'D/4! . . . D/4! . D/2! . D/4! . . . . . . . |rock',
      'C/6! . . . C/5! . C/3! . D/4! . . . D/2! . . . |push',
      'G . . . . . . . G . G . G . . . |crash'
    ]
  }
};
module.exports = { D, SONGS };
