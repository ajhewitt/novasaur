// KeyboardEvent.code -> PS/2 set 2 make code (0xE0xx = extended).
const PS2 = {
  KeyA: 0x1C, KeyB: 0x32, KeyC: 0x21, KeyD: 0x23, KeyE: 0x24, KeyF: 0x2B, KeyG: 0x34, KeyH: 0x33, KeyI: 0x43,
  KeyJ: 0x3B, KeyK: 0x42, KeyL: 0x4B, KeyM: 0x3A, KeyN: 0x31, KeyO: 0x44, KeyP: 0x4D, KeyQ: 0x15, KeyR: 0x2D,
  KeyS: 0x1B, KeyT: 0x2C, KeyU: 0x3C, KeyV: 0x2A, KeyW: 0x1D, KeyX: 0x22, KeyY: 0x35, KeyZ: 0x1A,
  Digit0: 0x45, Digit1: 0x16, Digit2: 0x1E, Digit3: 0x26, Digit4: 0x25, Digit5: 0x2E, Digit6: 0x36, Digit7: 0x3D,
  Digit8: 0x3E, Digit9: 0x46, Minus: 0x4E, Equal: 0x55, BracketLeft: 0x54, BracketRight: 0x5B, Backslash: 0x5D,
  Semicolon: 0x4C, Quote: 0x52, Backquote: 0x0E, Comma: 0x41, Period: 0x49, Slash: 0x4A, Space: 0x29,
  Enter: 0x5A, Backspace: 0x66, Tab: 0x0D, Escape: 0x76, CapsLock: 0x58, ShiftLeft: 0x12, ShiftRight: 0x59,
  ControlLeft: 0x14, AltLeft: 0x11, ControlRight: 0xE014, AltRight: 0xE011,
  F1: 0x05, F2: 0x06, F3: 0x04, F4: 0x0C, F5: 0x03, F6: 0x0B, F7: 0x83, F8: 0x0A, F9: 0x01, F10: 0x09, F11: 0x78, F12: 0x07,
  ArrowUp: 0xE075, ArrowDown: 0xE072, ArrowLeft: 0xE06B, ArrowRight: 0xE074, Home: 0xE06C, End: 0xE069,
  PageUp: 0xE07D, PageDown: 0xE07A, Insert: 0xE070, Delete: 0xE071, NumLock: 0x77, ScrollLock: 0x7E,
  Numpad0: 0x70, Numpad1: 0x69, Numpad2: 0x72, Numpad3: 0x7A, Numpad4: 0x6B, Numpad5: 0x73, Numpad6: 0x74,
  Numpad7: 0x6C, Numpad8: 0x75, Numpad9: 0x7D, NumpadDecimal: 0x71, NumpadAdd: 0x79, NumpadSubtract: 0x7B,
  NumpadMultiply: 0x7C, NumpadDivide: 0xE04A, NumpadEnter: 0xE05A
};
const ps2Make = c => c > 255 ? [0xE0, c & 255] : [c];
const ps2Break = c => c > 255 ? [0xE0, 0xF0, c & 255] : [0xF0, c];
// Character -> [code, shift], US layout, for text typed by the loader or a phone.
const CHARS = {};
for (const [k, c] of Object.entries(PS2)) if (/^Key/.test(k)) { CHARS[k[3].toLowerCase()] = [c, 0]; CHARS[k[3]] = [c, 1]; }
'0123456789'.split('').forEach((d, i) => { CHARS[d] = [PS2['Digit' + d], 0]; CHARS[')!@#$%^&*('[i]] = [PS2['Digit' + d], 1]; });
[['Minus', '-_'], ['Equal', '=+'], ['BracketLeft', '[{'], ['BracketRight', ']}'], ['Backslash', '\\|'], ['Semicolon', ';:'],
  ['Quote', '\'"'], ['Backquote', '`~'], ['Comma', ',<'], ['Period', '.>'], ['Slash', '/?'], ['Space', '  ']]
  .forEach(([k, s]) => { CHARS[s[1]] = [PS2[k], 1]; CHARS[s[0]] = [PS2[k], 0]; });
CHARS['\r'] = CHARS['\n'] = [0x5A, 0]; CHARS['\b'] = [0x66, 0]; CHARS['\t'] = [0x0D, 0]; CHARS['\x1b'] = [0x76, 0];
if (typeof module !== 'undefined') module.exports = { PS2, CHARS, ps2Make, ps2Break };
