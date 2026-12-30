// Draws one set of pointers (cursor/cursors.js) into guardia-app/Resources/cursor: 1, 2, 5 and 10 times,
// the frames of the ball of wool under each other.   node scripts/render-cursors.mjs [maestro|maestra|kertas]
import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';
import { COATS, CURSORS, make } from '../cursor/cursors.js';

const coat = process.argv[2] ?? 'maestro';
if (!COATS[coat]) throw new Error(`no such set: ${coat}`);
const out = join(dirname(fileURLToPath(import.meta.url)), '../guardia-app/Resources/cursor');
await mkdir(out, { recursive: true });
const browser = await puppeteer.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
try {
  const tab = await browser.newPage();
  for (const [kind, { w, h }] of Object.entries(CURSORS)) {
    const n = kind === 'busy' ? 15 : 1;
    const frames = Array.from({ length: n }, (_, i) => make(kind, coat, (i * 360) / n));
    for (const x of n > 1 ? [1, 2] : [1, 2, 5, 10]) {
      const url = await tab.evaluate(async (frames, w, h) => {
        const c = document.createElement('canvas'); c.width = w; c.height = h * frames.length;
        for (const [i, svg] of frames.entries()) {
          const im = new Image();
          im.src = 'data:image/svg+xml,' + encodeURIComponent(svg.replace(/width="\d+" height="\d+"/, `width="${w}" height="${h}"`));
          await im.decode(); c.getContext('2d').drawImage(im, 0, i * h, w, h);
        }
        return c.toDataURL();
      }, frames, w * x, h * x);
      await writeFile(join(out, `${kind}@${x}x.png`), Buffer.from(url.split(',')[1], 'base64'));
    }
  }
  console.log('wrote', coat, 'to guardia-app/Resources/cursor');
} finally { await browser.close(); }
