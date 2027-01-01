// Makes pictures and the print sheet of a box. Every box has a build.js that calls this with its own folder:
//
//   node assets/games/grazer/build.js [folder]      writes to build/output/grazer if there is no folder
//
//   front.png, spine.png, back.png   the panels, 300 dpi
//   flat.jpg, flat.pdf               all three side by side, as a picture and in real size for printing
//   print.pdf                        the same with bleed and crop marks
//
// Words and shapes are vectors in the PDFs, so they are sharp at every size. The painting, the lettering, the portraits
// and the screenshots are pictures there, too, just as they are in the folder images. So are soft shadows.
//
// It needs Node 18 or later, and Chrome or Chromium. CHROME=/path/to/it if it is in an unusual place.
'use strict';
const fs = require('fs'), os = require('os'), path = require('path'), { spawn } = require('child_process'), { pathToFileURL } = require('url');

const PX = 96;                        // CSS pixels per inch
const MARGIN = 48, BLEED = 12;        // around the box on the print sheet, in CSS pixels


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
  async pdf(width, height) {
    await this.send('Emulation.clearDeviceMetricsOverride');
    const inches = { paperWidth: width / PX, paperHeight: height / PX, marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0 };
    return Buffer.from((await this.send('Page.printToPDF', { ...inches, printBackground: true, generateTaggedPDF: false })).data, 'base64');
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
// that is a mirror image, above and below the last row of pixels. What has the attribute data-bleed is longer than the
// back is wide, and goes on for real. It must be on the back.
function sheet(margin, bleed) {
  const box = document.querySelector('.box'), w = box.offsetWidth, h = box.offsetHeight, folds = [...box.children].map(p => p.offsetLeft);
  const place = (parent, x, y, w, h, more) => {
    const d = document.createElement('div');
    d.style.cssText = `position: absolute; left: ${x}px; top: ${y}px; width: ${w}px; height: ${h}px; ${more}`;
    return parent.appendChild(d);
  };
  const paper = place(document.body, 0, 0, w + 2 * margin, h + 2 * margin, 'background: #fff');
  paper.id = 'paper';
  for (const edge of ['top', 'bottom', '']) {
    const height = edge ? bleed : h, y = { top: -bleed, bottom: h, '': 0 }[edge];
    const row = place(paper, margin - bleed, margin + y, w + 2 * bleed, height, 'overflow: hidden');
    for (const side of [-1, 1, 0]) {
      const part = edge || side ? box.cloneNode(true) : box;
      if (side < 0) for (const long of part.querySelectorAll('[data-bleed]')) long.style.visibility = 'hidden';
      if (part !== box) part.classList.add('copy');
      place(row, bleed + side * w, edge === 'bottom' ? bleed - h : 0, w, h,
        `transform-origin: center ${edge || 'top'}; transform: scale(${side ? -1 : 1}, ${edge ? 1000 : 1})`).append(part);
    }
  }
  if (box.querySelector('[data-bleed]')) box.querySelector('#back').style.overflow = 'visible';
  const mark = (...at) => place(paper, ...at, 'background: #000');
  for (const x of [...folds, w]) { mark(margin + x - 0.4, 4, 0.8, 26); mark(margin + x - 0.4, margin + h + 18, 0.8, 26); }
  for (const y of [0, h]) { mark(4, margin + y - 0.4, 26, 0.8); mark(margin + w + 18, margin + y - 0.4, 26, 0.8); }
  const a = margin - bleed;
  return { size: [w + 2 * margin, h + 2 * margin], edges: [[a, a, w + 2 * bleed, bleed], [a, margin + h, w + 2 * bleed, bleed], [a, margin, bleed, h], [margin + w, margin, bleed, h]] };
}

// Runs in the page: pictures of the edges instead of the copies that made them. They get cut off, and a PDF with nine
// boxes in it would be slow.
function frame(pictures) {
  for (const copy of document.querySelectorAll('.copy')) copy.remove();
  return Promise.all(pictures.map(([x, y, w, h, png]) => {
    const i = new Image(w, h);
    i.style.cssText = `position: absolute; left: ${x}px; top: ${y}px`;
    i.src = 'data:image/png;base64,' + png;
    document.getElementById('paper').prepend(i);
    return i.decode();
  })).then(() => 0);
}

// Says in a PDF where the sheet is cut (TrimBox) and how far the colors go beyond that (BleedBox). A PDF can be
// continued at its end: with a new version of the page, and a table that says where it is.
function cut(pdf, [width, height]) {
  const text = pdf.toString('latin1'), [, n, page] = text.match(/(\d+) 0 obj\n(<<\/Type \/Page\n[^]*?)>>\nendobj/);
  const inside = d => `[${[d, d, width - d, height - d].map(v => v * 72 / PX).join(' ')}]`;
  const more = `${n} 0 obj\n${page}\n/TrimBox ${inside(MARGIN)}\n/BleedBox ${inside(MARGIN - BLEED)}>>\nendobj\n`;
  const [, trailer, table] = text.match(/trailer\n<<([^]*?)>>\nstartxref\n(\d+)\n%%EOF\s*$/);
  const at = String(pdf.length).padStart(10, '0');
  return Buffer.concat([pdf, Buffer.from(`${more}xref\n${n} 1\n${at} 00000 n \ntrailer\n<<${trailer}\n/Prev ${table}>>\nstartxref\n${pdf.length + more.length}\n%%EOF\n`, 'latin1')]);
}


async function main(folder, out) {
  fs.mkdirSync(out, { recursive: true });
  const save = (name, data) => { fs.writeFileSync(path.join(out, name), data); console.log(`${name.padEnd(10)} ${(data.length / 1e6).toFixed(1)} MB`); };
  const chrome = new Chrome();
  try {
    await chrome.open(path.join(folder, 'box.html'));
    const [width, height] = await chrome.run(() => { const b = document.querySelector('.box'); return [b.offsetWidth, b.offsetHeight]; });
    for (const name of ['front', 'spine', 'back']) {
      const [x, y, w, h] = await chrome.run(n => { const r = document.getElementById(n).getBoundingClientRect(); return [r.x, r.y, r.width, r.height]; }, name);
      save(name + '.png', await chrome.picture(x, y, w, h, 300 / PX, 'png'));
    }
    save('flat.jpg', await chrome.picture(0, 0, width, height, 3000 / width, 'jpeg', 90));
    save('flat.pdf', await chrome.pdf(width, height));
    const { size, edges } = await chrome.run(sheet, MARGIN, BLEED), pictures = [];
    for (const e of edges) pictures.push([...e, (await chrome.picture(...e, 600 / PX, 'png')).toString('base64')]);
    await chrome.run(frame, pictures);
    save('print.pdf', cut(await chrome.pdf(...size), size));
  } finally { await chrome.close(); }
  console.log('in ' + path.relative(process.cwd(), out));
}

// folder: where box.html is. to: where the pictures go
module.exports = (folder, to) => {
  const out = path.resolve(to || path.join(__dirname, '../../build/output', path.basename(folder)));
  return main(folder, out).catch(e => { console.error(e.message); process.exit(1); });
};
