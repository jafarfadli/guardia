// Draws the room in each mood and saves what the app needs: the pictures, room.json (where things
// are and how each mood is lit), the system picture, and the check values for Grade.swift.
// usage: node scripts/render-room.mjs [--only sore] [--preview]   (--preview: only into build/preview)
import http from 'node:http';
import { readFile, mkdir, writeFile } from 'node:fs/promises';
import { extname, join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const arg = (name) => { const i = process.argv.indexOf('--' + name); return i > 0 ? process.argv[i + 1] : null; };
const preview = process.argv.includes('--preview');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.woff2': 'font/woff2' };
const server = http.createServer(async (req, res) => {
  try {
    const path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    const data = await readFile(join(root, path));
    res.writeHead(200, { 'content-type': types[extname(path)] || 'application/octet-stream', 'cache-control': 'no-store' });
    res.end(data);
  } catch { res.writeHead(404); res.end(); }
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const out = join(root, preview ? 'build/preview' : 'guardia-app/Resources/room');
await mkdir(out, { recursive: true });
const browser = await puppeteer.launch({
  executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--hide-scrollbars'],
});
try {
  const tab = await browser.newPage();
  tab.on('console', (m) => { if (['error', 'warning'].includes(m.type())) console.log(`[${m.type()}]`, m.text()); });
  tab.on('pageerror', (e) => console.log('[pageerror]', e.message));
  await tab.goto(`http://127.0.0.1:${server.address().port}/wallpaper/room.html`, { waitUntil: 'load' });
  await tab.waitForFunction('window.__guardia?.ready', { timeout: 60000 });
  const info = await tab.evaluate(() => { const { GEOMETRY, MOODS, INK_SKIP, grade } = window.__room; return { GEOMETRY, MOODS, INK_SKIP, grade }; });
  const moods = Object.keys(info.MOODS).filter((m) => !arg('only') || arg('only').split(',').includes(m));
  for (const mood of moods) {
    const jpg = Buffer.from(await tab.evaluate((m) => window.__room.room(m, 'image/jpeg', 0.93), mood), 'base64');
    await writeFile(join(out, `${mood}.jpg`), jpg);
    // the same room for the lock screen and Mission Control
    if (!preview && mood === 'sore') await writeFile(join(root, 'dotfiles/wallpaper/kamar-2d.jpg'), jpg);
    console.log(mood, `${(jpg.length / 1e6).toFixed(1)} MB`);
  }
  if (!preview) {
    const rows = Object.entries(info.MOODS).map(([name, m]) => ({ name, from: m.from, base: m.light.base, steps: m.light.steps.map(([radius, colour]) => ({ radius, colour })), warm: m.warm, cool: m.cool, glow: m.glow, sun: m.sun ?? null }));
    await writeFile(join(out, 'room.json'), JSON.stringify({ geometry: info.GEOMETRY, moods: rows, inkSkip: info.INK_SKIP, grade: info.grade }, null, 1) + '\n');
    const patches = {};
    for (const mood of Object.keys(info.MOODS)) patches[mood] = await tab.evaluate((m) => window.__room.patches(m), mood);
    await writeFile(join(root, 'guardia-app/Tests/grade.json'), JSON.stringify(patches) + '\n');
  }
} finally {
  await browser.close();
  server.close();
}
