#!/usr/bin/env node
// Makes pictures and the print sheet out of box.html.
//
//   node build.js [folder]           writes to build/output/pest-ctrl if there is no folder
//
//   front.png, spine.png, back.png   the panels, 300 dpi
//   flat.jpg                         all three side by side, 3000 pixels wide
//   print.pdf                        the sheet for the printer, 600 dpi, with bleed and crop marks
//
// It needs Node 18 or later, and Chrome or Chromium. CHROME=/path/to/it if it is in an unusual place.
'use strict';
const fs = require('fs'), os = require('os'), path = require('path'), { spawn } = require('child_process'), { pathToFileURL } = require('url');

const PX = 96;                        // CSS pixels per inch
const MARGIN = 48, BLEED = 12;        // around the box on the print sheet, in CSS pixels
const out = path.resolve(process.argv[2] || path.join(__dirname, '../../../build/output/pest-ctrl'));


// Chrome without a window. It reads commands from file descriptor 3 and answers on 4, as JSON with a zero byte at the end.
class Chrome {
  constructor() {
    this.home = fs.mkdtempSync(path.join(os.tmpdir(), 'box-'));
    const args = ['--headless=new', '--remote-debugging-pipe', '--user-data-dir=' + this.home, '--no-first-run', '--disable-background-networking', '--disable-component-update', '--hide-scrollbars'];
    if (process.getuid && process.getuid() === 0) args.push('--no-sandbox');         // it does not start as root without that
    this.waiting = new Map(); this.events = new Map(); this.last = 0;
    this.child = spawn(find(), args, { stdio: ['ignore', 'ignore', 'pipe', 'pipe', 'pipe'] });
    let said = '';
    this.child.stderr.on('data', d => { said = (said + d).slice(-1000); });
    this.child.stdio[3].on('error', () => {});
    this.gone = new Promise(done => { this.child.on('error', e => { said = e.message; done(); }); this.child.on('close', done); });
    this.gone.then(() => { for (const w of this.waiting.values()) w.no(new Error('Chrome stopped. ' + said)); });
    let rest = [];
    this.child.stdio[4].on('data', d => {
      for (let i; (i = d.indexOf(0)) >= 0; d = d.subarray(i + 1), rest = []) this.message(JSON.parse(Buffer.concat([...rest, d.subarray(0, i)])));
      rest.push(d);
    });
  }
  message({ id, method, result, error }) {
    if (method) { this.events.get(method)?.(); this.events.delete(method); return; }
    const w = this.waiting.get(id); this.waiting.delete(id);
    if (error) w.no(new Error(error.message)); else w.yes(result);
  }
  send(method, params = {}) {
    return new Promise((yes, no) => {
      this.waiting.set(++this.last, { yes, no });
      this.child.stdio[3].write(JSON.stringify({ id: this.last, method, params, sessionId: this.session }) + '\0');
    });
  }
  async open(file) {
    const { targetId } = await this.send('Target.createTarget', { url: 'about:blank' });
    this.session = (await this.send('Target.attachToTarget', { targetId, flatten: true })).sessionId;
    await this.send('Page.enable');
    const loaded = new Promise(done => this.events.set('Page.loadEventFired', done));
    await this.send('Page.navigate', { url: pathToFileURL(file).href });
    await loaded;
    await this.run(() => Promise.all([document.fonts.ready, ...[...document.images].map(i => i.decode())]).then(() => 0));
  }
  async run(f, ...args) {                                                            // runs f in the page
    const { result, exceptionDetails: e } = await this.send('Runtime.evaluate', { expression: `(${f})(...${JSON.stringify(args)})`, awaitPromise: true, returnByValue: true });
    if (e) throw new Error(e.exception?.description || e.text);
    return result.value;
  }
  async picture(x, y, width, height, scale, format, quality) {
    await this.send('Emulation.setDeviceMetricsOverride', { width: Math.ceil(x + width), height: Math.ceil(y + height), deviceScaleFactor: scale, mobile: false });
    return Buffer.from((await this.send('Page.captureScreenshot', { format, quality, clip: { x, y, width, height, scale: 1 } })).data, 'base64');
  }
  async close() {
    this.session = undefined; this.send('Browser.close').catch(() => {});
    await this.gone; fs.rmSync(this.home, { recursive: true, force: true, maxRetries: 5 });
  }
}

function find() {
  const names = ['google-chrome', 'google-chrome-stable', 'chromium', 'chromium-browser', 'chrome', 'chrome.exe'];
  const places = (process.env.PATH || '').split(path.delimiter).flatMap(d => names.map(n => path.join(d, n)));
  places.push('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe');
  const found = process.env.CHROME || places.find(p => fs.existsSync(p));
  if (!found) { console.error('There is no Chrome or Chromium here. CHROME=/path/to/it says where it is.'); process.exit(1); }
  return found;
}


// Runs in the page: puts the box on a sheet with crop marks, and lets its edges run on into the bleed. At the sides
// that is a mirror image, above and below the last row of pixels. Only the ribbon goes on for real, because its flag
// leans to one side.
function sheet(margin, bleed) {
  const box = document.querySelector('.box'), w = box.offsetWidth, h = box.offsetHeight, folds = [...box.children].map(p => p.offsetLeft);
  const place = (parent, x, y, w, h, more) => {
    const d = document.createElement('div');
    d.style.cssText = `position: absolute; left: ${x}px; top: ${y}px; width: ${w}px; height: ${h}px; ${more}`;
    return parent.appendChild(d);
  };
  const paper = place(document.body, 0, 0, w + 2 * margin, h + 2 * margin, 'background: #fff');
  for (const edge of ['top', 'bottom', '']) {
    const height = edge ? bleed : h, y = { top: -bleed, bottom: h, '': 0 }[edge];
    const row = place(paper, margin - bleed, margin + y, w + 2 * bleed, height, 'overflow: hidden');
    for (const side of [-1, 1, 0]) {
      const part = edge || side ? box.cloneNode(true) : box;
      if (side < 0) part.querySelector('.ribbon').style.visibility = 'hidden';
      place(row, bleed + side * w, edge === 'bottom' ? bleed - h : 0, w, h,
        `transform-origin: center ${edge || 'top'}; transform: scale(${side ? -1 : 1}, ${edge ? 1000 : 1})`).append(part);
    }
  }
  box.querySelector('#back').style.overflow = 'visible';
  const mark = (...at) => place(paper, ...at, 'background: #000');
  for (const x of [...folds, w]) { mark(margin + x - 0.4, 4, 0.8, 26); mark(margin + x - 0.4, margin + h + 18, 0.8, 26); }
  for (const y of [0, h]) { mark(4, margin + y - 0.4, 26, 0.8); mark(margin + w + 18, margin + y - 0.4, 26, 0.8); }
  return [paper.offsetWidth, paper.offsetHeight];
}


// A PDF with one picture that fills the page. Viewers and printers draw gradients, masks and shadows in different ways.
// A picture looks the same everywhere.
function pdf(title, jpeg, [width, height], dpi) {
  const pt = v => +(v * 72 / PX).toFixed(3), inside = d => `[${[d, d, width - d, height - d].map(pt).join(' ')}]`;
  const parts = [], at = []; let length = 0;
  const put = (...a) => { for (const b of a) { parts.push(Buffer.from(b, 'latin1')); length += parts[parts.length - 1].length; } };
  const object = (head, body) => {
    at.push(length); put(`${at.length} 0 obj\n`);
    if (body) put(`<< ${head} /Length ${body.length} >>\nstream\n`, body, '\nendstream\nendobj\n'); else put(`<< ${head} >>\nendobj\n`);
  };
  put('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
  object('/Type /Catalog /Pages 2 0 R');
  object('/Type /Pages /Kids [3 0 R] /Count 1');
  object(`/Type /Page /Parent 2 0 R /MediaBox ${inside(0)} /BleedBox ${inside(MARGIN - BLEED)} /TrimBox ${inside(MARGIN)} /Resources << /XObject << /P 4 0 R >> >> /Contents 5 0 R`);
  object(`/Type /XObject /Subtype /Image /Width ${width / PX * dpi} /Height ${height / PX * dpi} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode`, jpeg);
  object('', `${pt(width)} 0 0 ${pt(height)} 0 0 cm /P Do`);
  object(`/Title (${title})`);
  const table = length;
  put(`xref\n0 ${at.length + 1}\n0000000000 65535 f \n`, ...at.map(a => String(a).padStart(10, '0') + ' 00000 n \n'));
  put(`trailer\n<< /Size ${at.length + 1} /Root 1 0 R /Info ${at.length} 0 R >>\nstartxref\n${table}\n%%EOF\n`);
  return Buffer.concat(parts);
}


async function main() {
  fs.mkdirSync(out, { recursive: true });
  const save = (name, data) => { fs.writeFileSync(path.join(out, name), data); console.log(`${name.padEnd(10)} ${(data.length / 1e6).toFixed(1)} MB`); };
  const chrome = new Chrome();
  try {
    await chrome.open(path.join(__dirname, 'box.html'));
    for (const name of ['front', 'spine', 'back']) {
      const [x, y, w, h] = await chrome.run(n => { const r = document.getElementById(n).getBoundingClientRect(); return [r.x, r.y, r.width, r.height]; }, name);
      save(name + '.png', await chrome.picture(x, y, w, h, 300 / PX, 'png'));
    }
    save('flat.jpg', await chrome.picture(0, 0, 1680, 912, 3000 / 1680, 'jpeg', 90));
    const size = await chrome.run(sheet, MARGIN, BLEED);
    save('print.pdf', pdf('Pest Ctrl, box', await chrome.picture(0, 0, ...size, 600 / PX, 'jpeg', 92), size, 600));
  } finally { await chrome.close(); }
  console.log('in ' + path.relative(process.cwd(), out));
}
main().catch(e => { console.error(e.message); process.exit(1); });
