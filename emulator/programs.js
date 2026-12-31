// The programs on the emulator's page, in this order. A program is on the page if its file is in lib/.
// loads: how the page knows that a program has finished loading, so that it can hurry until then.
//   (nothing)  the program runs in the kernel bank at once, or stays in CP/M
//   'mode'     it checks and unpacks itself under CP/M first, then it changes the video mode
//   'title'    the same, and then it goes on unpacking behind its first page
module.exports = [
  {
    file: 'GRAZER.COM', name: 'Grazer',
    about: 'a maze chase. Space starts, arrows or WASD move, P pauses. Eat every seed and keep away from the beetles. After a pepper you can stomp on them.'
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
