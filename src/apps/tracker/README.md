# Tracker

Plays MIDI files. The notes fall onto the keys of a piano, and they sound when they get there.

![Tracker](tracker.png)

`lib/tracker.com` runs from CP/M. `A>TRACKER SONG` plays SONG.MID, and `A>TRACKER` plays the song that comes with it: "In the Hall of the Mountain King" by Edvard Grieg. Space pauses, Esc goes back to CP/M. It needs ROM v2.

Three notes sound at a time, on voices 1 to 3, and voice 0 plays the drums (channel 10). When a song needs more, the bass and the melodies come first, and chords make room. What stays silent is drawn in gray, and a long note comes back when a voice is free. Of several drums at the same time, the most important one is heard: snare, clap, crash, kick, and hi-hats last. Every MIDI program gets one of 15 sounds. Volume, expression, the sustain pedal and tempo changes work, pitch bend does not. A file can have 48 kB and 31 tracks. CP/M reads about 3 kB per second, and shows a dot for each of them.

## How it works

- Video mode 36: 160 × 240 pixels in 256 colors at 75 Hz, because the envelope of voice 3 only moves there. VSTART shifts the whole picture down by one row per frame, so each row of notes is drawn once. To make the keys stand still, two rows are drawn again each time: the first one of the keys, and the first one below the black keys. With very many notes the picture moves every other frame.
- The HAL loads VSTART when a frame begins. So it is set one frame ahead, and then there are 10 ms to draw the two rows before the beam gets there. Everything that takes long looks for a new frame in between.
- A note is VOICE, GATE off, NOTE and GATE on. Its level also goes straight to the register of the voice: the envelope moves 15 times a second, and without that a note could start 67 ms late.
- The program sits where the kernel was. Esc loads the kernel from the ROM again and answers the call to 3CH, in which CP/M is still waiting. CP/M returns from it to the program, and a warm start loads the CCP.

## Files

| File | |
|---|---|
| `tracker.asm`, `vars.asm` | The program and its variables |
| `tables.js` | Keys, colors, sounds and drums, and the code that is the same for the three voices |
| `song.js` | The song. `node src/apps/tracker/song.js mountain.mid` writes it as a MIDI file |
| `build.js` | Puts it all together: `node src/apps/tracker/build.js` writes `lib/tracker.com` |
| `test.js` | Plays songs and compares them with the MIDI file, for `emulator/test/run.js` |
