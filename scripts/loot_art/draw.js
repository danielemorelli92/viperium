// The pictures of the loot rolls. node draw.js <out>, called by
// scripts/generate_loot_art.py: two films of the die, whose last face is empty
// for the number that the game gives, two still ones and a sheet of signs.
const { chromium } = require('playwright'), D = require('./die.js'), out = process.argv[2];
const FRONT = 87, FRAMES = 64, BLUR = 5;

// The way of the die through the window, and how it turns as it rolls, worked
// out backwards from the face that must come up. LootDie.lua has the same way.
const RADIUS = 38, WAY = [[150, 226], [296, 232], [66, 250], [180, 236]];
const turn = (() => {
  const len = WAY.slice(1).map((p, i) => Math.hypot(p[0] - WAY[i][0], p[1] - WAY[i][1])), all = len.reduce((a, b) => a + b);
  const pos = u => { let s = (1 - Math.pow(1 - u, 1.9)) * all; for (let i = 0; i < len.length; i++) { if (s <= len[i] || i == len.length - 1) { const k = Math.min(1, s / len[i]); return [WAY[i][0] + (WAY[i + 1][0] - WAY[i][0]) * k, WAY[i][1] + (WAY[i + 1][1] - WAY[i][1]) * k]; } s -= len[i]; } };
  const n = 900, T = Array(n + 1); T[n] = D.facing(FRONT);
  for (let i = n; i > 0; i--) { const a = pos((i - 1) / n), b = pos(i / n), dx = b[0] - a[0], dy = b[1] - a[1], d = Math.hypot(dx, dy); T[i - 1] = d > 1e-9 ? D.mul(D.rot([-dy, dx, 0], -d * 1.25 / RADIUS), T[i]) : T[i]; }
  return u => T[Math.round(u * n)];
})();

// The second film swaps the numbers in sight at the end with those that are
// not: a result is never on the die twice.
const seen = D.F.filter(f => D.app(turn(1), f.n)[2] > .2 && f.num != FRONT).map(f => f.num);
const hidden = D.F.map(f => f.num).filter(n => n != FRONT && !seen.includes(n)), swap = {};
seen.forEach((n, i) => { if (hidden[i]) { swap[n] = hidden[i]; swap[hidden[i]] = n; } });
const labels = { A: n => n == FRONT ? 0 : n, B: n => n == FRONT ? 0 : swap[n] || n };
const inSight = { A: new Set(seen.map(labels.A)), B: new Set(seen.map(labels.B)) };
for (let n = 1; n <= 100; n++) if (inSight.A.has(n) && inSight.B.has(n)) throw new Error('twice: ' + n);
console.log([...inSight.A].sort((a, b) => a - b).join(', '));

// The signs -------------------------------------------------------------------------
const G = '#e3c07a';
const DEFS = `<defs><linearGradient id=gold x1=0 y1=0 x2=0 y2=1><stop offset=0 stop-color="#fff0be"/><stop offset=.45 stop-color="#d9ae5f"/><stop offset=1 stop-color="#7a5423"/></linearGradient>
<linearGradient id=goldr x1=0 y1=1 x2=0 y2=0><stop offset=0 stop-color="#f3d592"/><stop offset=1 stop-color="#6a481d"/></linearGradient>
<radialGradient id=emer cx=.38 cy=.28 r=.85><stop offset=0 stop-color="#4fc08d"/><stop offset=.45 stop-color="#1f7350"/><stop offset=1 stop-color="#0a2c1e"/></radialGradient>
<radialGradient id=btn cx=.5 cy=.25 r=.8><stop offset=0 stop-color="#47b583"/><stop offset=.6 stop-color="#1c6a4a"/><stop offset=1 stop-color="#0b3022"/></radialGradient>
<radialGradient id=dark cx=.4 cy=.3 r=.85><stop offset=0 stop-color="#1d4a37"/><stop offset=.6 stop-color="#0b2219"/><stop offset=1 stop-color="#030a07"/></radialGradient>
<radialGradient id=amb cx=.38 cy=.28 r=.85><stop offset=0 stop-color="#b9813a"/><stop offset=.5 stop-color="#6b431a"/><stop offset=1 stop-color="#2a1808"/></radialGradient>
<radialGradient id=ston cx=.38 cy=.28 r=.85><stop offset=0 stop-color="#5a625c"/><stop offset=.5 stop-color="#333a36"/><stop offset=1 stop-color="#171c19"/></radialGradient>
<radialGradient id=glow><stop offset=0 stop-color="#fff" stop-opacity=.95 /><stop offset=.4 stop-color="#fff" stop-opacity=.4 /><stop offset=1 stop-color="#fff" stop-opacity=0 /></radialGradient></defs>`;
const C = 64;
function medal(kind) {
  const r = 56, face = { need: 'dark', greed: 'amb', pass: 'ston' }[kind], pass = kind == 'pass';
  let s = `<circle cx=64 cy=67 r=59 fill="#000" opacity=.45 /><circle cx=64 cy=64 r=${r} fill="${pass ? '#6e6a5a' : 'url(#gold)'}"/><circle cx=64 cy=64 r=${r * .89} fill="${pass ? '#2a2d29' : 'url(#goldr)'}"/><circle cx=64 cy=64 r=${r * .83} fill="url(#${face})"/>`;
  if (kind == 'need') s += `<ellipse cx=64 cy=${C + r * .62} rx=${r * .42} ry=${r * .11} fill="#04140c" opacity=.6 />` + D.draw(64, 63, r * .68, D.mul(D.rot([1, .25, 0], .32), D.facing(100)));
  if (kind == 'greed') { const c = (a, b) => `<ellipse cx=${C + a * r} cy=${C + b * r + r * .1} rx=${r * .36} ry=${r * .17} fill="#7a5423"/><ellipse cx=${C + a * r} cy=${C + b * r} rx=${r * .36} ry=${r * .17} fill="url(#gold)" stroke="#7a5423"/><ellipse cx=${C + a * r} cy=${C + b * r} rx=${r * .22} ry=${r * .09} fill=none stroke="#8f6a2b" stroke-width=1.4 />`; s += c(-.2, .34) + c(.26, .24) + c(-.2, .16) + c(-.17, -.02) + c(.26, .06) + c(-.2, -.2); }
  if (pass) s += `<path d="M46 46L82 82M82 46L46 82" stroke="#d6d1bf" stroke-width=10 stroke-linecap=round />`;
  return s + `<path d="M27 52A39 39 0 0 1 101 52A53 45 0 0 0 27 52Z" fill="#fff" opacity=.13 />`;
}
const ring = `<circle cx=64 cy=64 r=59 fill=none stroke="#0a100d" stroke-width=9 /><circle cx=64 cy=64 r=60 fill=none stroke="url(#gold)" stroke-width=4 />`;
let rays = ''; for (let i = 0; i < 14; i++) { const a = i * 2 * Math.PI / 14, w = i % 2 ? .055 : .1, q = i % 2 ? 50 : 63; rays += `M64 64L${64 + q * Math.cos(a - w)} ${64 + q * Math.sin(a - w)}L${64 + q * Math.cos(a + w)} ${64 + q * Math.sin(a + w)}Z`; }
rays = `<radialGradient id=ry gradientUnits=userSpaceOnUse cx=64 cy=64 r=63><stop offset=0 stop-color="#fff"/><stop offset=.5 stop-color="#fff" stop-opacity=.8 /><stop offset=1 stop-color="#fff" stop-opacity=0 /></radialGradient><path d="${rays}" fill="url(#ry)"/>`;
const skull = `<circle cx=64 cy=64 r=61 fill="url(#dark)"/><g transform="translate(64 66) scale(1.75)"><path d="M0-22C-14-22-20-13-20-3-20 4-17 8-12 10V18H12V10C17 8 20 4 20-3 20-13 14-22 0-22Z" fill="url(#gold)"/><path d="M-9-5a5.5 6 0 1 0 .1 0ZM9-5a5.5 6 0 1 0 .1 0ZM0 5-3 11H3Z" fill="#0b2219"/><path d="M-5 13V18M0 13V18M5 13V18" stroke="#0b2219" stroke-width=1.6 /></g>`;
// The upper left corner of a window, 32 units in 128 pixels: the others are its reflections.
const corner = (fill, light, deep) => `<g transform="scale(4)"><path d="M32 4.5H17.5L4.5 17.5V32H32Z" fill="${fill}"/><path d="M32 4H17L4 17V32" fill=none stroke="#050807" stroke-width=7 stroke-opacity=.8 /><path d="M32 4H17L4 17V32" fill=none stroke="${light}" stroke-width=3 /><path d="M32 10H20L10 20V32" fill=none stroke="${G}" stroke-opacity=.32 /><path d="M8 1.6L14.4 8L8 14.4L1.6 8Z" fill="url(#emer)" stroke="${deep}" stroke-width=1.8 /></g>`;
const gift = `<g transform="scale(4)"><path d="M5 13H27V27H5Z" fill="#c79a55"/><path d="M3 8.5H29V14H3Z" fill="#ecd08d"/><path d="M13.6 8.5H18.4V27H13.6Z" fill="#7a5423"/><path d="M16 8C11 8 8 6.5 9 4.5S15 4 16 8C17 4 22 2.5 23 4.5S21 8 16 8Z" fill=none stroke="#ecd08d" stroke-width=2 /></g>`;
const small = D.draw(64, 64, 58, D.mul(D.rot([1, .25, 0], .32), D.facing(100)), { label: () => 0 });
const gem = `<path d="M64 14L114 64L64 114L14 64Z" fill="url(#emer)" stroke="url(#gold)" stroke-width=14 />`;
// A button with cut corners, stretched between its two ends.
const button = (fill, edge, wide, clear) => `<path d="M16 3H240L253 16V48L240 61H16L3 48V16Z" fill="${fill}" ${clear ? `fill-opacity=${clear}` : 'stroke="#050807" stroke-width=6'} /><path d="M16 3H240L253 16V48L240 61H16L3 48V16Z" fill=none stroke="${edge}" stroke-width=${wide} />`;
const cells = [medal('need'), medal('greed'), medal('pass'), ring, rays, `<circle cx=64 cy=64 r=64 fill="url(#glow)"/>`, skull,
  corner('#1b372b', '#f6dda0', '#d9ae5f'), corner('#0d1511', '#86602c', '#a57c3e'), gift, small, gem];
const signs = cells.map((c, i) => `<svg x=${i % 4 * 128} y=${(i >> 2) * 128} width=128 height=128 viewBox="0 0 128 128">${c}</svg>`).join('')
  + [button('url(#btn)', 'url(#gold)', 5), button('#101d17', '#b08a4a', 3), button('url(#gold)', '#fff0be', 3), button('#ffffff', '#ffffff', 4, .16)]
    .map((c, i) => `<svg x=${i % 2 * 256} y=${384 + (i >> 1) * 64} width=256 height=64>${c}</svg>`).join('');

(async () => {
  const browser = await chromium.launch(), page = await browser.newPage({ deviceScaleFactor: 1 });
  const shot = async (body, file, w, h, ground) => {
    await page.setViewportSize({ width: w, height: h });
    await page.setContent(`<body style="margin:0;background:${ground || 'transparent'}"><svg width=${w} height=${h} font-family="DejaVu Serif">${DEFS}${body}</svg>`);
    await page.screenshot({ path: `${out}/${file}.png`, omitBackground: !ground });
  };
  const ground = '#07110c';
  for (const [k, label] of Object.entries(labels)) {
    for (let q = 0; q < BLUR; q++) {
      let s = '';
      for (let i = 0; i < FRAMES; i++) s += D.draw(i % 8 * 128 + 64, (i >> 3) * 128 + 64, 60, turn(Math.min(1, (i + q * .09) / (FRAMES - 1))), { label });
      await shot(s, `film${k}${q}`, 1024, 1024, ground);
    }
    await shot(D.draw(128, 128, 120, turn(1), { num: FRONT, hot: 1, label }), `still${k}`, 256, 256, ground);
  }
  await shot(signs, 'signs', 512, 512);
  await shot('<circle cx=64 cy=64 r=56 fill=none stroke="#fff" stroke-width=9 />', 'ring', 128, 128);
  await browser.close();
})();
