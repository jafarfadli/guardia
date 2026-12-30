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
  bed: { x: 1150, floor: 797, half: 78 },
  glow: { at: [700, 40], spread: [2.3, 1] },   // the bulbs along the ceiling, at night
};

// The window is behind whoever looks: its light falls on everything in the room, the papers on the
// board and the numbers too. Each pane is a shape on the wall that goes on over the floor.
const FLOOR = 792;
const pane = (x, y, w, h, slope) => {
  const top = (u) => y + (u - x) * slope, low = (u) => y + h + (u - x) * slope;
  const over = (u, v) => [Math.round((u + (v - FLOOR) * 0.9) * 10) / 10, Math.round((FLOOR + (v - FLOOR) * 0.62) * 10) / 10];
  const cut = (u) => Math.min(FLOOR, low(u)), out = [], L = x, R = x + w;
  const cross = x + (FLOOR - y - h) / (slope || 1e-9);      // where its lower edge meets the floor
  const wall = [[L, top(L)], [R, top(R)], [R, cut(R)]];
  if (cross > L && cross < R) wall.push([cross, FLOOR]);
  wall.push([L, cut(L)]);
  out.push(wall);
  const lo = [];
  if (low(L) > FLOOR) lo.push([L, FLOOR]); else if (cross > L && cross < R) lo.push([cross, FLOOR]);
  if (low(R) > FLOOR) lo.push([R, FLOOR]); else if (cross > L && cross < R) lo.push([cross, FLOOR]);
  if (lo.length === 2) { if (low(R) > FLOOR) lo.push(over(R, low(R))); if (low(L) > FLOOR) lo.push(over(L, low(L))); if (lo.length > 2) out.push(lo); }
  return out;
};
const panes = (x, y, w, h, slope, gap) => [0, 1].flatMap((j) => [0, 1].flatMap((i) => pane(x + i * (w + gap), y + j * (h + gap) + i * (w + gap) * slope, w, h, slope)));

// `from`: when it starts. `light`: the page is multiplied by `base`, stepping toward the bulbs at
// night. The rest goes to the print grade (grade.js, Grade.swift).
export const MOODS = {
  pagi: { from: '05:00', light: { base: '#E9EDF6', steps: [] }, warm: -0.015, cool: 0.55, glow: 0.45, sun: { panes: panes(690, 262, 300, 226, -0.26, 16), soft: [236, 242, 255, 0.6], screen: [214, 226, 255, 0.09] } },
  siang: { from: '10:00', light: { base: '#F3EFEC', steps: [] }, warm: 0.0, cool: 0.18, glow: 0.45, sun: { panes: panes(452, 392, 236, 236, 0.1, 15), soft: [255, 240, 205, 0.7], screen: [255, 232, 190, 0.09] } },
  sore: { from: '15:00', light: { base: '#E8DDD8', steps: [] }, warm: 0.02, cool: 0, glow: 0.42, sun: { panes: panes(196, 64, 316, 256, 0.3, 17), soft: [255, 218, 150, 0.7], screen: [255, 196, 120, 0.1] } },
  malam: { from: '18:00', light: { base: '#66719B', steps: [[560, '#7C80A2'], [440, '#9C8F9F'], [330, '#C6A58E']] }, warm: 0, cool: 0.2, glow: 0.7, sun: { panes: panes(360, 520, 214, 206, -0.12, 14), soft: [196, 214, 255, 0.75], screen: [150, 180, 255, 0.16] } },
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
  // a damp mark under the rail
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

  // ---------------------------------------------------------------- plants
  const GREEN = [['#6B8A4C', '#54713E'], ['#7C9A57', '#62803F'], ['#587744', '#456037']];
  // a leaf along a bent spine: one half in the light, one in its own shade
  const leaf = ([bx, by], a, len, wide, o = {}) => {
    const { sag = 0, tone = 0, veins = 4, blunt = 0.9 } = o, [lit, dim] = GREEN[tone % 3], n = 18;
    const spine = Array.from({ length: n + 1 }, (_, i) => { const t = i / n; return [bx + Math.cos(a) * len * t, by + Math.sin(a) * len * t + sag * t * t]; });
    const nrm = spine.map((p, i) => { const q = spine[Math.min(n, i + 1)], r = spine[Math.max(0, i - 1)], d = Math.hypot(q[0] - r[0], q[1] - r[1]) || 1; return [-(q[1] - r[1]) / d, (q[0] - r[0]) / d]; });
    const w = (t) => wide * Math.pow(Math.sin(Math.PI * Math.pow(t, blunt)), 0.8);
    const side = (k) => spine.map((p, i) => [p[0] + nrm[i][0] * w(i / n) * k, p[1] + nrm[i][1] * w(i / n) * k]);
    // the half that turns down is the darker one
    const down = nrm[n >> 1][1] > 0 ? 1 : -1, A = side(1), B = side(-1);
    F([...A, ...B.slice().reverse()], lit); F([...(down > 0 ? A : B), ...spine.slice().reverse()], dim);
    L([...A, ...B.slice().reverse(), A[0]], { w: 1.8, taper: 0, seed: Math.round(bx + len) });
    L(spine, { w: 1.2, alpha: 0.75, taper: 0.6 });
    for (let k = 1; k <= veins; k++) { const i = Math.round(n * (0.18 + 0.6 * k / (veins + 1))), j = Math.min(n, i + 2); for (const s of [1, -1]) L([spine[i], [spine[j][0] + nrm[j][0] * w(j / n) * 0.8 * s, spine[j][1] + nrm[j][1] * w(j / n) * 0.8 * s]], { w: 0.8, alpha: 0.4 }); }
  };
  // a pot one looks into a little: what grows comes out of the earth inside, and hangs over the rim
  const pot = (x, base, { top = 34, foot = 24, h = 56, lip = 13, col = P.terracotta, dark = '#8f4730', light: lt = '#B9664A', deep = 7 }, inside, over = () => {}) => {
    const y = base - h, cap = y - lip;
    F(ell(x + 9, base + 2, foot + 17, 7), 'rgba(45,30,40,.3)');
    F(ell(x, cap, top + 4, deep), dark); L(ell(x, cap, top + 4, deep), { w: 1.8, taper: 0 });
    F(ell(x, cap + 2, top - 1, deep - 2), '#4A3024'); for (const [a, b] of [[-14, 1], [-3, 3], [9, 1], [17, 3]]) L([[x + a, cap + b], [x + a + 4, cap + b + 0.5]], { w: 1, alpha: 0.6 });
    inside(cap + 2);
    const body = [[x - top, y], [x - foot, base - 2], ...ell(x, base - 2, foot, 4.5, Math.PI, 0, 14), [x + foot, base - 2], [x + top, y]];
    F(body, col); F([[x + top * 0.36, y], [x + top, y], [x + foot, base - 2], ...ell(x, base - 2, foot, 4.5, 0, Math.PI * 0.36, 8)], dark); L([...body, body[0]], { w: 2.1, taper: 0 });
    const rim = [...ell(x, cap, top + 4, deep, Math.PI, 0, 24), ...ell(x, y, top + 4, deep, 0, Math.PI, 24)];
    F([...ell(x, y + 4, top, deep, Math.PI, 0, 20), ...ell(x, y, top, deep, 0, Math.PI, 20)], 'rgba(45,30,40,.35)');
    F(rim, lt); F([...ell(x, cap, top + 4, deep, Math.PI * 0.34, 0, 12), ...ell(x, y, top + 4, deep, 0, Math.PI * 0.34, 12)], col); L([...rim, rim[0]], { w: 2, taper: 0 });
    over(cap + 2);
  };
  // left: a low bushy one, some of its leaves over the rim
  pot(72, 812, {}, (y) => {
    for (const [dx, a, len, wd, o] of [[-10, -2.35, 84, 13, { sag: 16, tone: 2 }], [10, -0.85, 82, 13, { sag: 16, tone: 2 }], [-4, -1.95, 108, 14, { sag: 6, tone: 1 }], [5, -1.22, 104, 14, { sag: 8, tone: 0 }], [0, -1.6, 126, 15, { tone: 1, veins: 5 }]]) leaf([72 + dx, y], a, len, wd, o);
  }, (y) => { leaf([60, y + 1], -2.75, 62, 12, { sag: 34, tone: 0 }); leaf([86, y + 1], -0.45, 60, 12, { sag: 36, tone: 1 }); });
  // right, where the lamp was: a tall one with big leaves up its stem
  pot(1352, 814, { top: 40, foot: 30, h: 62, lip: 14, col: '#D8C49A', dark: '#B79C6E', light: '#E6D6B0', deep: 8 }, (y) => {
    const stem = catmull([[1350, y], [1346, y - 90], [1354, y - 190], [1348, y - 286]], false, 14), stem2 = catmull([[1360, y], [1372, y - 70], [1378, y - 150]], false, 12);
    L(stem2, { w: 5, color: '#6E5A3A', taper: 0.2 }); L(stem, { w: 6.4, color: '#6E5A3A', taper: 0.25 });
    for (const [px, py, a, len, wd, o] of [
      [1377, y - 96, -0.25, 58, 17, { sag: 16, tone: 2 }], [1373, y - 76, -2.9, 50, 15, { sag: 18, tone: 2 }], [1378, y - 148, -1.0, 62, 18, { sag: 8, tone: 0 }], [1378, y - 140, -2.1, 52, 15, { sag: 8, tone: 1 }],
      [1347, y - 112, -2.95, 70, 20, { sag: 22, tone: 0 }], [1351, y - 160, -0.2, 66, 19, { sag: 20, tone: 1 }], [1353, y - 196, -2.75, 72, 20, { sag: 16, tone: 2 }],
      [1352, y - 226, -0.45, 70, 20, { sag: 14, tone: 0 }], [1350, y - 256, -2.45, 66, 18, { sag: 10, tone: 1 }], [1348, y - 278, -0.85, 64, 17, { sag: 6, tone: 2 }], [1348, y - 284, -1.65, 70, 16, { tone: 1 }],
    ]) leaf([px, py], a, len, wd, { blunt: 0.8, veins: 5, ...o });
  });
  // above it, one that hangs from the rail and trails
  {
    const x = 1360, y = 176;
    L([[x, 40], [x, 62]], { w: 2.2, taper: 0, color: '#8a6a3f' }); L(ell(x, 58, 4, 4), { w: 1.8, taper: 0 });
    for (const k of [-1, 1]) L([[x, 62], [x + 31 * k, y - 34]], { w: 2, color: '#B89A66', taper: 0 });
    L([[x, 62], [x + 2, y - 34]], { w: 2, color: '#8f7647', taper: 0 });
    F(ell(x, y - 34, 33, 6), '#2F5149'); L(ell(x, y - 34, 33, 6), { w: 1.8, taper: 0 }); F(ell(x, y - 33, 27, 4), '#4A3024');
    const vine = (pts, seed) => {
      const v = catmull(pts, false, 12); L(v, { w: 2, color: '#5F6F3C', taper: 0.5 });
      const r = rng(seed); for (let i = 5; i < v.length; i += 5) { const s = (i / 5) % 2 ? 1 : -1; leaf(v[i], Math.PI / 2 - s * (0.75 + r() * 0.35), 19 + r() * 7, 7.5, { tone: i, veins: 0, blunt: 0.72 }); }
    };
    for (const [dx, a, l, tone] of [[-16, -2.5, 30, 0], [14, -0.7, 31, 1], [-6, -1.9, 34, 2], [6, -1.3, 33, 0]]) leaf([x + dx, y - 34], a, l, 9, { tone, veins: 0, sag: 6, blunt: 0.75 });
    const b = [...ell(x, y - 34, 33, 6, Math.PI, 0, 20), [x + 27, y - 4], ...ell(x, y - 4, 20, 7, 0, Math.PI, 14), [x - 27, y - 4]];
    F(b, '#4E7A72'); F([[x + 11, y - 29], [x + 33, y - 34], [x + 27, y - 4], ...ell(x, y - 4, 20, 7, 0, Math.PI * 0.4, 6)], '#3F665F'); L([...b, b[0]], { w: 2.1, taper: 0 });
    L([[x - 30, y - 20], [x - 10, y - 16], [x + 10, y - 16], [x + 29, y - 20]], { w: 1.6, color: P.cream, taper: 0.2 });
    vine([[x - 26, y - 34], [x - 38, y - 8], [x - 34, y + 34], [x - 44, y + 78], [x - 36, y + 118]], 3);
    vine([[x + 27, y - 34], [x + 39, y - 4], [x + 33, y + 30], [x + 42, y + 62]], 8);
    vine([[x + 4, y - 30], [x + 8, y], [x + 1, y + 42], [x + 8, y + 84]], 12);
  }

  // ---------------------------------------------------------------- the cats' things
  // a round bed: the back of its rim stands behind whoever sleeps in it, the front lies before the paws
  {
    const { x } = GEOMETRY.bed, base = 822;
    F(ell(x + 7, base, 100, 11), 'rgba(45,30,40,.3)');
    const out = [...ell(x, base - 34, 94, 22, Math.PI, Math.PI * 2, 40), ...catmull([[x + 94, base - 34], [x + 98, base - 16], [x + 86, base - 1]], false, 8), ...ell(x, base - 3, 84, 5, 0, Math.PI, 20), ...catmull([[x - 86, base - 1], [x - 98, base - 16], [x - 94, base - 34]], false, 8)];
    F(out, '#4E7A72'); F([...ell(x, base - 34, 94, 22, -0.5, 0, 10), ...catmull([[x + 94, base - 34], [x + 98, base - 16], [x + 86, base - 1]], false, 8), [x + 34, base + 1], [x + 52, base - 20]], '#3F665F');
    L([...out, out[0]], { w: 2.3, taper: 0 });
    // inside: the shade under the back rim, then the soft bottom
    F(ell(x, base - 32, 70, 14), '#C9B48A'); F([...ell(x, base - 29, 68, 11, 0, Math.PI, 30), ...ell(x, base - 29, 68, 7, Math.PI, Math.PI * 2, 30)], P.cream); L(ell(x, base - 32, 70, 14), { w: 1.7, taper: 0 });
    // stitched into cushions, with a paw on the front
    for (const [a, l] of [[-0.86, 13], [-0.55, 10], [0.55, 10], [0.86, 13]]) { const p = [x + 82 * a, base - 24 + 8 * (1 - Math.abs(a))]; L([p, [p[0] + a * 7, p[1] + l]], { w: 1.4, alpha: 0.7 }); }
    for (const a of [-2.4, -1.95, -1.2, -0.75]) L([[x + Math.cos(a) * 73, base - 33 + Math.sin(a) * 15], [x + Math.cos(a) * 88, base - 34 + Math.sin(a) * 20]], { w: 1.4, alpha: 0.7 });
    F(ell(x, base - 6.5, 6, 4.4), P.cream); for (const [a, b] of [[-7, -12], [-2.5, -14.5], [2.5, -14.5], [7, -12]]) F(ell(x + a, base + b, 2, 2.4), P.cream);
  }
  const yarn = (x, base) => {
    F(ell(x + 3, base, 15, 4), 'rgba(45,30,40,.3)'); F(ell(x, base - 12, 13, 13), P['muted-red']); L(ell(x, base - 12, 13, 13), { w: 1.8, taper: 0 });
    for (const [a, b] of [[-0.4, 0.9], [0.5, 1.9], [1.4, 2.9]]) L(ell(x, base - 12, 8.5, 11, a, a + b, 14), { w: 1.1, alpha: 0.75 });
    L(catmull([[x + 11, base - 5], [x + 30, base + 2], [x + 46, base - 3], [x + 68, base + 4]], false, 10), { w: 1.7, color: '#8d3a2d', taper: 0.4 });
  };
  yarn(246, 838);

  // ---------------------------------------------------------------- little bulbs under the ceiling
  const bulbs = [];
  for (const [a, b, sag, n] of [[14, 330, 22, 6], [330, 668, 24, 6], [772, 1108, 24, 6], [1108, 1426, 22, 6]]) {
    const at = (t) => [a + (b - a) * t, 43 + sag * 4 * t * (1 - t)];
    L(Array.from({ length: 25 }, (_, i) => at(i / 24)), { w: 1.7, taper: 0, color: '#3B2B22' });
    for (let i = 0; i < n; i++) bulbs.push(at((i + 0.5) / n));
    for (const h of [a, b]) { F(ell(h, 42, 2.6, 2.6), P.brass); L(ell(h, 42, 2.6, 2.6), { w: 1, taper: 0 }); }
  }
  const glass = (col, hot) => bulbs.forEach(([x, y], i) => {
    const b = [[x - 2.4, y + 4], [x - 5, y + 10], [x - 3.4, y + 15.5], [x, y + 17.5], [x + 3.4, y + 15.5], [x + 5, y + 10], [x + 2.4, y + 4]];
    if (hot) { F(ell(x, y + 10, 19, 19), 'rgba(255,214,140,.16)'); F(ell(x, y + 10, 12, 12), 'rgba(255,220,150,.3)'); }
    F(catmull(b, true, 6), col); L(catmull([...b, b[0]], false, 6), { w: 1.3, taper: 0, seed: i });
    F(box(x - 2.6, y - 1, 5.2, 5.4), '#4A3A2C');
  });
  glass('#EFE3C0', false);

  light(c, mood);
  // the bulbs shine by themselves: lit after the light is laid over the rest
  if (night) glass('#FFE3A2', true);
}

// The light of a mood laid over the whole page: the window, then one colour or steps of it round
// the bulbs. Grade.swift does the same to what the app draws.
export function light(c, mood) {
  const { light: { base, steps }, sun } = MOODS[mood], g = c.getContext('2d');
  if (sun) {
    for (const [mode, [r, gr, b, a]] of [['soft-light', sun.soft], ['screen', sun.screen]]) {
      g.save(); g.globalCompositeOperation = mode; g.fillStyle = `rgba(${r},${gr},${b},${a})`; g.beginPath();
      for (const p of sun.panes) { p.forEach(([x, y], i) => (i ? g.lineTo(x * D, y * D) : g.moveTo(x * D, y * D))); g.closePath(); }
      g.fill(); g.restore();
    }
  }
  if (base === '#FFFFFF' && !steps.length) return;
  const m = document.createElement('canvas'); m.width = c.width; m.height = c.height; const k = m.getContext('2d'), { at: [lx, ly], spread: [sx, sy] } = GEOMETRY.glow;
  k.fillStyle = base; k.fillRect(0, 0, m.width, m.height);
  for (const [r, col] of steps) { k.fillStyle = col; k.beginPath(); k.ellipse(lx * D, ly * D, r * sx * D, r * sy * D, 0, 0, 7); k.fill(); }
  g.save(); g.globalCompositeOperation = 'multiply';
  if (steps.length) { g.filter = 'blur(10px)'; g.drawImage(m, -40, -40, m.width + 80, m.height + 80); } else g.drawImage(m, 0, 0);
  g.restore();
}
