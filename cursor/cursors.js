// The pointers of the two cats, as SVG in points. Same boxes and hot spots as macOS's own.
export const COATS = {
  kertas: { fill: '#F6E9CC', shade: '#DDC59A', edge: '#2B1C14', mark: '#C38F33', fur: '#E08E46', furShade: '#BF6D33', sock: '#F5E4C3', sockShade: '#DCC49B', stripe: '#B4602C', pad: '#E39A8E', claw: '#FFF8EA', yarn: '#A9573A', yarnShade: '#7E3B2B' },
  maestro: { fill: '#E8994F', shade: '#C67433', edge: '#2B1C14', tip: '#F5E4C3', mark: '#A35A2A', stripes: true, fur: '#E08E46', furShade: '#BF6D33', sock: '#F5E4C3', sockShade: '#DCC49B', stripe: '#A9572A', pad: '#E39A8E', claw: '#FFF8EA', yarn: '#3F6874', yarnShade: '#28474F' },
  maestra: { fill: '#2B2729', shade: '#171516', edge: '#FBF5E9', tip: '#FBF5E9', mark: '#5A5253', fur: '#2B2729', furShade: '#171516', sock: '#FBF5E9', sockShade: '#CFC5B2', stripe: '#4A4345', pad: '#E8A194', claw: '#FBF5E9', yarn: '#B04A3A', yarnShade: '#7C2F24', dark: true },
};
const svg = (w, h, body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" stroke-linejoin="round" stroke-linecap="round">${body}</svg>`;
// ink: the outline goes under the fill, so its full weight stays outside. Outside the ink runs a thin light
// line, or the shape loses its edge on a black screen (the black cat's arrow: the other way round)
const HALO = '#FBF0D8';
const ink = (c, d, w = 1.4) => (c.dark ? `<path d="${d}" fill="none" stroke="#1C1512" stroke-opacity=".55" stroke-width="${w * 2 + 0.9}"/>` : `<path d="${d}" fill="none" stroke="${HALO}" stroke-width="${w * 2 + 1.9}"/>`) + `<path d="${d}" fill="${c.edge}" stroke="${c.edge}" stroke-width="${w * 2}"/>`;

// tip at 5,5: straight left side, a soft notch and a short tail, a little uneven like a pen line
const ARROW = 'M5.2 5.2 C5.05 11 5.1 16.6 5.35 21.9 C6.9 20.9 8.3 19.6 9.5 18.3 C10.4 20.6 11.3 22.7 12.4 24.9 C13.6 24.6 14.8 24 15.8 23.3 C14.8 21.2 13.8 19.2 13 17.1 C15 17 16.9 16.9 18.7 16.5 C14.6 12.5 10 8.6 5.2 5.2 Z';
let clip = 0;
function arrow(c) {
  const id = `a${clip++}`;
  let inside = `<path d="${ARROW}" fill="${c.fill}"/><path d="M5 22.4 L9.7 17.6 L13.2 25.6 L16.6 23.6 L13.1 16.4 L19.6 16.8 L14 12.6 L12 15 L8 14.6 L5 18 Z" fill="${c.shade}"/>`;
  if (c.stripes) inside += `<path d="M4 13.6 C6.2 13.9 7.6 14.6 8.6 15.8 M4 17.6 C5.6 17.7 6.6 18.2 7.4 19 M12.6 10.4 C11.8 11.8 11.5 13 11.6 14.4 M16 13 C15.2 13.9 14.9 14.7 14.9 15.6" fill="none" stroke="${c.mark}" stroke-width="1.5"/>`;
  if (c.tip) inside += `<path d="M4 3.8 L4 11.4 C5.6 10.4 6.4 11.4 7.4 10.6 C8.6 9.8 9.4 10.4 11 9 Z" fill="${c.tip}"/>`;
  return ink(c, ARROW) + `<clipPath id="${id}"><path d="${ARROW}"/></clipPath><g clip-path="url(#${id})">${inside}</g>`;
}
// front legs, drawn upright
// reaching: leans to the left like the arrow, the middle claw's tip is what points
const REACH = 'M8.6 18.6 C8 16.4 9.1 14.8 10.8 14.9 C11.6 13.4 13.6 13 14.7 14.1 C15.7 12.7 17.9 12.8 18.7 14.4 C20.2 13.6 22 14.4 22.3 16 C24 16.4 24.5 18 24 19.6 C23.5 21.4 22.8 22.8 21.8 24.2 L21.8 33 L10.8 33 L10.8 24.2 C9.6 22.6 9 20.8 8.6 18.6 Z';
const OPEN = 'M8 14.6 C7.6 12.4 8.4 10.9 9.8 10.8 C11.1 10.7 11.9 11.6 12.3 13 C12.2 10.7 12.9 9.2 14.4 9.2 C15.9 9.2 16.6 10.6 16.7 12.6 C17.1 10.8 18.1 9.8 19.4 10.1 C20.9 10.4 21.4 11.9 21.1 13.9 C21.9 12.9 23 12.6 23.9 13.3 C25 14.2 24.9 15.7 24.2 17.3 C23.3 19.7 22.8 21.6 21.6 23.4 L21.6 29.4 L11 29.4 L11 23.6 C9.2 21.2 8.4 18 8 14.6 Z';
const SHUT = 'M8.6 18.6 C8 16.6 9 15 10.6 14.9 C11.2 13.7 13.2 13.3 14.3 14.4 C15.3 13.2 17.4 13.2 18.3 14.5 C19.6 13.6 21.6 14.1 22.1 15.6 C23.7 15.8 24.3 17.4 23.9 19 C23.5 21 22.8 22.4 21.6 23.8 L21.6 29.4 L11 29.4 L11 24 C9.7 22.4 9 20.6 8.6 18.6 Z';
function paw(c, d, extra, sockAt = 25, claws = '') {
  const id = `p${clip++}`;
  const line = `<path d="${d}" fill="none" stroke="${HALO}" stroke-width="${c.dark ? 4 : 4.7}"/>` + claws + `<path d="${d}" fill="#2B1C14" stroke="#2B1C14" stroke-width="${c.dark ? 2.4 : 2.8}"/>`;
  return line + `<clipPath id="${id}"><path d="${d}"/></clipPath><g clip-path="url(#${id})"><path d="${d}" fill="${c.sock}"/>`
    + `<path d="M20.4 8 L26 8 L26 36 L18.6 36 C20.8 26 21.6 20 20.4 8 Z" fill="${c.sockShade}"/>`
    + `<path d="M6 ${sockAt} C10 ${sockAt - 1.4} 12 ${sockAt + 1} 15 ${sockAt} C18 ${sockAt - 1} 21 ${sockAt + 0.9} 26 ${sockAt - 0.8} L26 36 L6 36 Z" fill="${c.fur}"/><path d="M19.6 ${sockAt - 1} L26 ${sockAt - 1} L26 36 L18.8 36 Z" fill="${c.furShade}"/>`
    + `</g>${extra}`;
}
const toe = (c, d) => `<path d="${d}" fill="none" stroke="#2B1C14" stroke-width="1.1"/>`;
const pads = (c, y) => `<g fill="${c.pad}"><ellipse cx="16.2" cy="${y + 6}" rx="3.1" ry="2.3"/><ellipse cx="10.9" cy="${y + 1.7}" rx="1.1" ry="1.5" transform="rotate(-14 10.9 ${y + 1.7})"/><ellipse cx="14.5" cy="${y}" rx="1.15" ry="1.6"/><ellipse cx="18.7" cy="${y + 0.6}" rx="1.15" ry="1.6" transform="rotate(10 18.7 ${y + 0.6})"/><ellipse cx="22.3" cy="${y + 3.2}" rx="1" ry="1.4" transform="rotate(26 22.3 ${y + 3.2})"/></g>`;
const claw = (c, x, y, h) => `<path d="M${x} ${y} L${x - 1.2} ${y + h} L${x + 1.2} ${y + h} Z" fill="${HALO}" stroke="${HALO}" stroke-width="2.6"/>` + `<path d="M${x - 1.25} ${y + h} C${x - 1.2} ${y + h * 0.55} ${x - 0.7} ${y + h * 0.25} ${x} ${y} C${x + 0.7} ${y + h * 0.25} ${x + 1.2} ${y + h * 0.55} ${x + 1.25} ${y + h}" fill="${c.claw}" stroke="#2B1C14" stroke-width="1"/>`;
const link = (c) => `<g transform="translate(-5.2 -5.6) rotate(-30 16 20)">`
  + paw(c, REACH, toe(c, 'M14.7 14.3 C15 15.6 15 16.8 14.8 18 M18.7 14.6 C19.1 15.8 19.1 17 18.8 18.2 M22.2 16.2 C22.4 17.2 22.3 18.1 21.9 18.9'), 26, claw(c, 12.6, 10.6, 3.6) + claw(c, 20.6, 10.9, 3.6) + claw(c, 16.6, 9.4, 4)) + '</g>';
const open = (c) => paw(c, OPEN, pads(c, 13.2), 26);
const shut = (c) => paw(c, SHUT, toe(c, 'M14.3 14.6 C14.6 15.8 14.6 16.8 14.4 17.8 M18.3 14.7 C18.7 15.8 18.7 16.8 18.4 17.8 M22 15.8 C22.2 16.8 22 17.6 21.7 18.3'));
// a pen stroke with two small serifs; both inks, so it shows on white and on black
function text(c) {
  const d = 'M9 3.6 C10.4 3.5 11.4 3.9 12 4.8 C12.6 3.9 13.6 3.5 15 3.6 M12 4.8 C12.1 9 11.9 13.4 12 17.4 M9 18.5 C10.4 18.6 11.4 18.3 12 17.4 C12.6 18.3 13.6 18.6 15 18.5';
  const [out, core] = c.dark ? ['#FBF5E9', '#1C1512'] : ['#FBF0D8', '#2B1C14'];
  return `<path d="${d}" fill="none" stroke="${out}" stroke-width="3.6"/><path d="${d}" fill="none" stroke="${core}" stroke-width="1.5"/>`;
}
// the ball of wool the cat plays with, rolling beside the arrow while an app is busy
function busy(c, turn = 0) {
  const e = c.dark ? '#FBF5E9' : c.edge;
  const string = 'M20 34.4 C21.6 35.8 23.4 34.6 24.8 35.4';
  const halo = c.dark ? '' : `<circle cx="18.4" cy="29.6" r="5.6" fill="none" stroke="${HALO}" stroke-width="3.1"/><path d="${string}" fill="none" stroke="${HALO}" stroke-width="4.2"/>`;
  return halo + arrow(c) + `<path d="${string}" fill="none" stroke="${e}" stroke-width="2.6"/><path d="${string}" fill="none" stroke="${c.yarn}" stroke-width="1.3"/>`
    + `<g transform="rotate(${turn} 18.4 29.6)"><circle cx="18.4" cy="29.6" r="5.6" fill="${c.yarn}" stroke="${e}" stroke-width="1.3"/><g fill="none" stroke="${c.yarnShade}" stroke-width="1.05"><path d="M14.2 27.4 C17 25.8 20 25.8 22.8 27.8"/><path d="M13.6 30 C16.6 28 20.4 28 23.4 30.4"/><path d="M14.6 32.6 C17 30.8 20 30.8 22 33"/><path d="M17 24.8 C15.6 28 15.6 31.4 17.2 34.4"/></g></g>`;
}
export const CURSORS = {
  arrow: { w: 28, h: 40, hot: [5, 5], draw: arrow, name: 'Panah' },
  link: { w: 32, h: 32, hot: [6, 5], draw: link, name: 'Tautan' },
  text: { w: 23, h: 22, hot: [12, 11], draw: text, name: 'Teks' },
  open: { w: 32, h: 32, hot: [16, 17], draw: open, name: 'Bisa digeser' },
  shut: { w: 32, h: 32, hot: [16, 17], draw: shut, name: 'Menggeser' },
  busy: { w: 28, h: 40, hot: [5, 5], draw: busy, name: 'Menunggu' },
};
export const make = (kind, coat, turn) => { const k = CURSORS[kind]; return svg(k.w, k.h, k.draw(COATS[coat], turn)); };
