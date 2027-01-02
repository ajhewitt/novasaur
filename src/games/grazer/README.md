# Grazer

A maze chase. You are a small green dinosaur. Eat every seed and keep away from the four beetles: Hunter runs straight at you, Sneak aims for the place four tiles ahead of you, Patrol walks from corner to corner and chases you when you are near, and Rover forgets one time in four what it wanted. After a pepper they are scared for a while, and you can stomp on them. The side tunnel leads from one edge to the other, and now and then there is an egg to collect.

![Grazer](grazer.png)

It comes in [a box](../../../assets/games/grazer/README.md).

`lib/grazer.com` runs from CP/M: `A>GRAZER`. Space starts, arrows or WASD move, P pauses, Ctrl-Alt-Del leaves. It runs on any ROM since January 2024, because it draws its letters with GLYPH at DD50. Sound needs ROM v2, with an older one the game is silent.

## How it works

- Video mode 4: 320 × 240 pixels in 8 colors, two pixels in a byte. The world moves 37 times a second.
- The sprites are programs. `art.js` compares each picture with the next one and compiles the difference into 8080 code that writes only the bytes that change, on a short way through them.
- Sound is VOICE, NOTE and GATE. An effect names a wave and its envelope and then the notes, in steps of 1/15 s, the pace of the envelopes. Voice 1 plays the effects, voice 2 the footsteps, and voice 0 adds noise when you stomp or get caught.

## Files

| File | |
|---|---|
| `grazer.asm` | The game |
| `art.js` | Pictures, maze, wall tiles and the sprite compiler. It produces the second half of the program |
| `build.js` | Puts both together: `node src/games/grazer/build.js` writes `lib/grazer.com` |
| `test.js` | A robot that plays, for `emulator/test/run.js` |
