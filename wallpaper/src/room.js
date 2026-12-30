// The room as one flat drawing: a wall, a cork board, two things on the wall to read, a floor for
// the cats. Everything that changes (the stickies, the GitHub squares, the needles, the ping) is
// left out: Guardia draws it on top. This file says where it goes (GEOMETRY) and how each time of
// day is lit (MOODS); both travel to the app as room.json, so the two always agree.
import { TOKENS } from './tokens.gen.js';
import { stroke, poly, catmull, fill, clipTo, setInk, hatch } from './ink.js';
import { rng } from './math.js';

export const W = 1440, H = 900, D = 2;
const P = TOKENS.palette, INK = TOKENS.ink.color;

export const GEOMETRY = {
  width: W, height: H,
  board: [72, 70, 838, 562],
  github: [952, 72, 322, 214],
  squares: { x: 972, y: 144, step: 16.6, size: 13.4, weeks: 17, months: 136 },
  cpu: [1040, 400, 56], ram: [1186, 400, 56],
  dial: { from: 0.8, to: 2.2 },            // × π, clockwise from the right
  ping: [976, 508, 274, 98],
  floor: 811,                              // where paws stand
  bed: { x: 1162, floor: 800, half: 78 },
  lamp: [1348, 560],
};

// `from`: when it starts. `light`: the page is multiplied by `base`, stepping toward the lamp at
// night. The rest goes to the print grade (grade.js, Grade.swift).
export const MOODS = {
  pagi: { from: '05:00', light: { base: '#E9EDF6', steps: [] }, warm: -0.015, cool: 0.55, glow: 0.45, sun: 'morning' },
  siang: { from: '10:00', light: { base: '#FFFFFF', steps: [] }, warm: 0.0, cool: 0.18, glow: 0.45, sun: 'noon' },
  sore: { from: '15:00', light: { base: '#FFFFFF', steps: [] }, warm: 0.03, cool: 0, glow: 0.6, sun: 'late' },
  malam: { from: '18:00', light: { base: '#6D78A0', steps: [[640, '#7F84A4'], [440, '#A394A0'], [270, '#D3AD8C']] }, warm: 0, cool: 0.2, glow: 0.7, sun: null },
};
export const INK_SKIP = 0.12;

export function drawRoom(c, mood) {
  const g = c.getContext('2d'), night = mood === 'malam', M = MOODS[mood];
  setInk(INK, D);
  const s = (pts) => pts.map(([x, y]) => [x * D, y * D]);
  const box = (x, y, w, h) => [[x, y], [x + w, y], [x + w, y + h], [x, y + h]];
  const F = (pts, col) => fill(g, s(pts), col);
  const L = (pts, o = {}) => stroke(g, s(pts), o);
  const O = (pts, o = {}) => poly(g, s(pts), { w: 2.1, ...o });
  const ell = (cx, cy, rx, ry, a0 = 0, a1 = Math.PI * 2, k = 60) => Array.from({ length: k + 1 }, (_, i) => { const t = a0 + (a1 - a0) * i / k; return [cx + Math.cos(t) * rx, cy + Math.sin(t) * ry]; });
  const shadow = (pts, dx = 6, dy = 7, a = 0.26) => F(pts.map(([x, y]) => [x + dx, y + dy]), `rgba(45,42,66,${a})`);
  const T = (str, x, y, size, o = {}) => {
    g.font = `${o.w ?? 700} ${size * D}px "${o.f ?? 'Shantell Sans'}"`; g.fillStyle = o.c ?? INK; g.textAlign = o.a ?? 'left'; g.textBaseline = 'alphabetic';
    g.fillText(str, x * D, y * D); return g.measureText(str).width / D;
  };

  // ---------------------------------------------------------------- the wall
  F(box(0, 0, W, H), '#93A9BF');
  const gr = rng(5);
  for (let i = 0; i < 260; i++) { const x = gr() * W, y = 40 + gr() * 580; L([[x, y], [x + 3 + gr() * 6, y + gr() * 2]], { w: 0.8, alpha: 0.13 }); }
  hatch(g, (u, v) => [u * D, v * D], [0, 30, 330, 640], { spacing: 9, dash: 70, gap: 12, alpha: 0.1, w: 0.8, angle: 0.9 });
  hatch(g, (u, v) => [u * D, v * D], [1130, 30, 1440, 640], { spacing: 7, dash: 70, gap: 12, alpha: 0.14, w: 0.8, angle: 0.9 });
  // where a poster hung for years, and a damp mark under the rail
  F([[1312, 128], [1402, 126], [1403, 246], [1313, 247]], 'rgba(222,230,238,.2)');
  F(ell(1356, 124, 2, 2), 'rgba(43,28,20,.5)');
  F(catmull([[18, 46], [62, 46], [58, 84], [46, 118], [34, 96], [22, 78]], true, 10), 'rgba(120,112,96,.13)');
  L(catmull([[62, 46], [58, 84], [46, 118], [34, 96], [22, 78], [18, 46]], false, 10), { w: 0.9, alpha: 0.2 });
  F(box(0, 0, W, 26), P.ivory); F(box(0, 26, W, 13), P.cherry); F(box(0, 35, W, 4), '#5f2b20');
  L([[0, 26], [W, 26]], { w: 1.8 }); L([[0, 39], [W, 39]], { w: 2 });
  F(box(0, 39, W, 7), 'rgba(45,42,66,.22)');
  // the wainscot
  F(box(0, 668, W, 122), '#5C7590');
  F(box(0, 660, W, 13), P.cherry); L([[0, 660], [W, 660]], { w: 2 }); L([[0, 673], [W, 673]], { w: 1.6 });
  F(box(0, 673, W, 7), 'rgba(45,42,66,.25)');
  for (let x = 24; x < W; x += 52) L([[x, 676], [x, 780]], { w: 1.1, alpha: 0.5, seed: x });
  for (const [x, y] of [[236, 742], [603, 716], [1003, 756], [1287, 712]]) L([[x, y], [x + 7, y + 2], [x + 11, y - 1]], { w: 1, alpha: 0.45 });
  F(box(0, 778, W, 14), P.cherry); L([[0, 778], [W, 778]], { w: 1.8 }); L([[0, 792], [W, 792]], { w: 2.2 });
  // the floor: planks, their grain, a path worn pale by paws
  F(box(0, 792, W, 108), P.pine);
  F(catmull([[150, 822], [500, 812], [900, 814], [1240, 822], [900, 836], [500, 836]], true, 12), 'rgba(240,214,160,.24)');
  F(box(0, 792, W, 8), 'rgba(60,40,40,.28)');
  const fr = rng(23);
  for (let i = 0; i < 110; i++) { const x = fr() * W, y = 802 + fr() * 96, l = 14 + fr() * 44; L([[x, y], [x + l * 0.5, y + fr() * 1.6], [x + l, y]], { w: 0.8, alpha: 0.16 }); }
  for (const [i, y] of [818, 850, 884].entries()) { L([[0, y], [W, y]], { w: 1.2, alpha: 0.6, seed: i }); for (let x = (i * 137) % 260; x < W; x += 260) L([[x, y], [x, y + 34]], { w: 1.1, alpha: 0.5 }); }

  // ---------------------------------------------------------------- the sun, from a window out of the picture
  const panes = (x0, y0, w, h, slope, gap, soft, screen, k = [[0, 0], [1, 0], [0, 1], [1, 1]]) => {
    for (const [mode, col] of [['soft-light', soft], ['screen', screen]]) {
      g.save(); g.globalCompositeOperation = mode;
      for (const [ix, iy] of k) { const x = x0 + ix * (w + gap), y = y0 + iy * (h + gap) + ix * (w + gap) * slope; F([[x, y], [x + w, y + w * slope], [x + w, y + h + w * slope], [x, y + h]], col); }
      g.restore();
    }
  };
  if (M.sun === 'late') panes(250, 70, 356, 254, 0.34, 16, 'rgba(255,214,140,.95)', 'rgba(255,190,110,.13)');
  if (M.sun === 'noon') panes(420, 590, 250, 150, 0.12, 14, 'rgba(255,240,205,.75)', 'rgba(255,232,190,.10)');
  if (M.sun === 'morning') panes(760, 214, 330, 236, -0.3, 16, 'rgba(236,242,255,.6)', 'rgba(214,226,255,.09)');

  // ---------------------------------------------------------------- the cork board
  {
    const [x, y, w, h] = GEOMETRY.board, f = box(x, y, w, h); shadow(f, 9, 11, 0.3);
    F(f, '#A87544'); F(box(x, y + h - 7, w, 7), '#8a5c33');
    for (let i = 0; i < 26; i++) { const a = x + 20 + gr() * (w - 80), l = 20 + gr() * 60, top = gr() < 0.5; L([[a, top ? y + 5 + gr() * 6 : y + h - 11 + gr() * 3], [a + l, top ? y + 6 + gr() * 5 : y + h - 10 + gr() * 3]], { w: 0.8, alpha: 0.3 }); }
    O(f, { w: 2.8 });
    for (const [a, b] of [[0, 0], [w, 0], [0, h], [w, h]]) L([[x + a, y + b], [x + a + (a ? -15 : 15), y + b + (b ? -15 : 15)]], { w: 1.2, alpha: 0.7 });
    const i = box(x + 15, y + 15, w - 30, h - 30); F(i, '#C79A66');
    const r = rng(11);
    g.save(); clipTo(g, s(i));
    for (let k = 0; k < 2100; k++) { const a = x + r() * w, b = y + r() * h, d = r(); F(box(a, b, 1.2 + r() * 2.4, 1 + r() * 1.4), d < 0.5 ? 'rgba(110,70,35,.35)' : 'rgba(240,210,160,.4)'); }
    // pin holes, and the pale squares older notes left
    for (let k = 0; k < 34; k++) F(ell(x + 40 + r() * (w - 80), y + 40 + r() * (h - 80), 1.1, 1.1), 'rgba(70,40,20,.6)');
    F([[x + 560, y + 300], [x + 700, y + 296], [x + 703, y + 336], [x + 563, y + 338]], 'rgba(240,214,165,.13)');
    F(box(x + 15, y + 15, w - 30, 8), 'rgba(45,42,66,.28)'); F(box(x + 15, y + 15, 7, h - 30), 'rgba(45,42,66,.2)');
    g.restore();
    O(i, { w: 1.9 });
  }

  // ---------------------------------------------------------------- github: a printed sheet, still empty
  {
    const [x, y, w, h] = GEOMETRY.github, f = box(x, y, w, h);
    shadow(f, 6, 8); F(f, P.paper); O(f, { w: 2 });
    for (const [tx, ty, a] of [[x - 12, y - 4, -0.6], [x + w - 34, y - 9, 0.5]]) { g.save(); g.translate((tx + 22) * D, (ty + 9) * D); g.rotate(a); g.fillStyle = 'rgba(222,196,130,.9)'; g.fillRect(-24 * D, -8 * D, 48 * D, 16 * D); g.restore(); }
    T('GITHUB', x + 20, y + 38, 19, { f: 'Alfa Slab One', w: 400 });
  }

  // ---------------------------------------------------------------- the Mac: two dials and a small screen
  {
    const x = 952, y = 322, w = 322, h = 310, f = box(x, y, w, h);
    shadow(f, 8, 10, 0.32); F(f, P.cherry); F(box(x, y + h - 9, w, 9), '#5b281d'); O(f, { w: 2.6 }); O(box(x + 9, y + 9, w - 18, h - 18), { w: 1.2, alpha: 0.55 });
    for (let i = 0; i < 12; i++) { const a = x + 14 + gr() * (w - 90), b = y + 14 + gr() * (h - 30), l = 24 + gr() * 50; L([[a, b], [a + l / 2, b + gr() * 2], [a + l, b]], { w: 0.8, alpha: 0.22 }); }
    for (const [a, b] of [[16, 16], [w - 16, 16], [16, h - 18], [w - 16, h - 18]]) { F(ell(x + a, y + b, 3.4, 3.4), P.brass); L(ell(x + a, y + b, 3.4, 3.4), { w: 1, taper: 0 }); }
    for (const [name, [cx, cy, r]] of [['CPU', GEOMETRY.cpu], ['RAM', GEOMETRY.ram]]) {
      F(ell(cx + 3, cy + 4, r + 5, r + 5), 'rgba(30,20,20,.35)'); F(ell(cx, cy, r + 5, r + 5), P.brass); L(ell(cx, cy, r + 5, r + 5), { w: 2, taper: 0 });
      F(ell(cx, cy, r, r), P.paper); L(ell(cx, cy, r, r), { w: 1.4, taper: 0 });
      const at = (t) => Math.PI * (GEOMETRY.dial.from + (GEOMETRY.dial.to - GEOMETRY.dial.from) * t);
      const band = (a, b, col) => F([...ell(cx, cy, r - 6, r - 6, at(a), at(b), 24), ...ell(cx, cy, r - 13, r - 13, at(b), at(a), 24)], col);
      band(0, 0.6, '#A9BE86'); band(0.6, 0.85, '#E0B457'); band(0.85, 1, '#C4604C');
      for (let k = 0; k <= 10; k++) { const a = at(k / 10), q = r - (k % 5 ? 11 : 16); L([[cx + Math.cos(a) * (r - 5), cy + Math.sin(a) * (r - 5)], [cx + Math.cos(a) * q, cy + Math.sin(a) * q]], { w: 1.3, taper: 0 }); }
      const tag = box(cx - 29, cy + r + 13, 58, 21); F(tag, P.cream); O(tag, { w: 1.4 }); T(name, cx, cy + r + 29, 14, { a: 'center', w: 800 });
    }
    const [sx, sy, sw, sh] = GEOMETRY.ping; F(box(sx - 5, sy - 5, sw + 10, sh + 10), P.brass); O(box(sx - 5, sy - 5, sw + 10, sh + 10), { w: 1.8 });
    F(box(sx, sy, sw, sh), '#22302C'); O(box(sx, sy, sw, sh), { w: 1.4 });
    T('PING', sx + 14, sy + 24, 13.5, { w: 800, c: '#9DB59A' });
    // its cable, down to a socket in the wainscot
    L(catmull([[1254, 632], [1256, 672], [1246, 706], [1258, 730]], false, 12), { w: 3, taper: 0 });
    F(box(1246, 726, 24, 26), P.ivory); O(box(1246, 726, 24, 26), { w: 1.5 }); F(box(1252, 730, 12, 9), INK); F(ell(1258, 745, 1.6, 1.6), INK);
  }

  // ---------------------------------------------------------------- the corner they live in
  const plant = (x, base) => {
    const leaf = (bx, by, len, a, wd, col) => {
      const tip = [bx + Math.cos(a) * len, by + Math.sin(a) * len], n = [-Math.sin(a) * wd, Math.cos(a) * wd], m = [(bx + tip[0]) / 2, (by + tip[1]) / 2 - 6];
      const p = catmull([[bx, by], [m[0] + n[0], m[1] + n[1]], tip, [m[0] - n[0], m[1] - n[1]]], true, 14); F(p, col); L([...p, p[0]], { w: 1.9, taper: 0 }); L([[bx, by], m, tip], { w: 1.2, alpha: 0.7 });
    };
    const G = ['#5E7B45', '#6F8C4E', '#4F6B3E'];
    [[-1.95, 104, 15], [-1.2, 98, 15], [-2.45, 88, 14], [-0.7, 82, 14], [-1.58, 122, 16], [-2.85, 62, 12], [-0.3, 60, 12]].forEach(([a, l, w], i) => leaf(x, base - 50, l, a, w, G[i % 3]));
    const pot = [[x - 32, base - 56], [x + 32, base - 56], [x + 25, base], [x - 25, base]]; shadow(pot, 6, 2, 0.25); F(pot, P.terracotta); F([[x + 8, base - 56], [x + 32, base - 56], [x + 25, base], [x + 4, base]], '#8f4730'); O(pot, { w: 2.2 });
    F(box(x - 36, base - 64, 72, 14), '#B9664A'); O(box(x - 36, base - 64, 72, 14), { w: 2 });
    L([[x - 14, base - 42], [x - 9, base - 30], [x - 13, base - 21], [x - 8, base - 12]], { w: 1.1, alpha: 0.6 });
  };
  const bed = ({ x }, base) => {
    F(ell(x + 5, base + 1, 92, 12), 'rgba(45,30,40,.3)');
    const b = [...ell(x, base - 24, 88, 21, Math.PI, 0, 30), [x + 81, base], [x - 81, base]]; F(b, '#4E7A72'); F([[x + 22, base - 42], [x + 88, base - 24], [x + 81, base], [x + 11, base]], '#3F665F'); L([...b, b[0]], { w: 2.4, taper: 0 });
    F(ell(x, base - 27, 69, 12), P.cream); L(ell(x, base - 27, 69, 12), { w: 1.7, taper: 0 });
    L([[x - 62, base - 10], [x - 40, base - 7], [x - 18, base - 9]], { w: 1.1, alpha: 0.5 });
  };
  const yarn = (x, base) => {
    F(ell(x + 3, base, 15, 4), 'rgba(45,30,40,.3)'); F(ell(x, base - 12, 13, 13), P['muted-red']); L(ell(x, base - 12, 13, 13), { w: 1.8, taper: 0 });
    for (const [a, b] of [[-0.4, 0.9], [0.5, 1.9], [1.4, 2.9]]) L(ell(x, base - 12, 8.5, 11, a, a + b, 14), { w: 1.1, alpha: 0.75 });
    L(catmull([[x + 11, base - 5], [x + 30, base + 2], [x + 46, base - 3], [x + 68, base + 4]], false, 10), { w: 1.7, color: '#8d3a2d', taper: 0.4 });
  };
  const lampshade = [[1322, 500], [1374, 500], [1392, 562], [1304, 562]];
  const lamp = (x, base) => {
    F(ell(x + 4, base, 32, 6), 'rgba(45,30,40,.28)');
    F(ell(x, base - 2, 30, 6), P['dark-wood']); L(ell(x, base - 2, 30, 6), { w: 2, taper: 0 }); L([[x, base - 6], [x, 560]], { w: 5, color: P['dark-wood'], taper: 0 });
    F(lampshade, P.mustard); F([[x + 6, 500], [x + 26, 500], [x + 44, 562], [x + 12, 562]], '#A5762A'); O(lampshade, { w: 2.3 });
  };
  plant(64, 806); lamp(1348, 806); bed(GEOMETRY.bed, 814); yarn(246, 838);

  light(c, mood);
  // the shade glows by itself: lit after the light is laid over the rest
  if (night) { F(lampshade, '#FFDD98'); O(lampshade, { w: 2.3 }); }
}

// The light of a mood laid over the whole page: one colour, or steps of it round the lamp.
export function light(c, mood) {
  const { base, steps } = MOODS[mood].light;
  if (base === '#FFFFFF' && !steps.length) return;
  const m = document.createElement('canvas'); m.width = c.width; m.height = c.height; const k = m.getContext('2d'), [lx, ly] = GEOMETRY.lamp;
  k.fillStyle = base; k.fillRect(0, 0, m.width, m.height);
  for (const [r, col] of steps) { k.fillStyle = col; k.beginPath(); k.ellipse(lx * D, ly * D, r * D, r * 0.9 * D, 0, 0, 7); k.fill(); }
  const g = c.getContext('2d');
  g.save(); g.globalCompositeOperation = 'multiply';
  if (steps.length) { g.filter = 'blur(10px)'; g.drawImage(m, -40, -40, m.width + 80, m.height + 80); } else g.drawImage(m, 0, 0);
  g.restore();
}
