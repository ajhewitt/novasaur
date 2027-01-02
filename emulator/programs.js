// The programs on the emulator's page, in this order. A program is on the page if its file is in lib/.
// loads: how the page knows that a program has finished loading, so that it can hurry until then.
//   (nothing)  the program runs in the kernel bank at once, or stays in CP/M
//   'mode'     it checks and unpacks itself under CP/M first, then it changes the video mode
//   'title'    the same, and then it goes on unpacking behind its first page
module.exports = [
  {
    file: 'PESTCTRL.COM', name: 'Pest Ctrl', loads: 'title',
    about: 'Space starts. Arrows or WASD walk and turn, Q and E step sideways. Ctrl fires, and so does the right Shift key: use that one with WASD, because Ctrl+W closes the browser tab. Space opens doors and starts the elevator. You begin with your fists, the bug blaster stands straight ahead. Find the key on each floor, take it to the elevator and face its back wall to go up. 1 2 3 choose a gun, M turns the music off and on. 1 to 5 on the title start on that floor with all guns.'
  },
  {
    file: 'GRAZER.COM', name: 'Grazer',
    about: 'a maze chase. Space starts, arrows or WASD move, P pauses. Eat every seed and keep away from the beetles. After a pepper you can stomp on them.'
  },
  {
    file: 'TRACKER.COM', name: 'Tracker', loads: 'mode',
    about: 'plays MIDI files on the four voices. It brings a song, and you can load or drop your own. Space pauses, Esc leaves. Gray notes are those that got no voice.'
  },
  {
    file: 'LINEZ.COM', name: 'Linez',
    about: 'colored lines, the first demo for the machine.'
  },
  {
    file: 'XTEST.COM', name: 'XTEST',
    about: 'checks the instructions DD51 to ED58, in about 10 seconds.'
  }
];
