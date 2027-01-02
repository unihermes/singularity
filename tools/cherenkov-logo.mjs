// Draws a Cherenkov ring as a fastfetch logo: braille, 64 by 20, a tone per cell.
// The Cherenkov ring logo in services/FastfetchLogos.js is this one's output.
//
// Run: node tools/cherenkov-logo.mjs [density=2] [seed=17] [js=1]
//   density  how many of the ring's dots are lit, 1 to 3; seed scatters them
//   js       prints the rows and tones to paste into FastfetchLogos.js, not a picture
//
// How it works: each dot is lit by chance, likeliest on the ring, which ends sharply
// outside and fades inwards, with a few stray hits elsewhere. A cell's tone is its
// brightest dot's, 0 to 7; FastfetchLogos.shades() turns tones into the look's colours.

const W = 128, H = 80, COLS = W / 2, ROWS = H / 4, RADIUS = 36, WIDEN = 1.15

const opt = { density: 2, seed: 17, js: 0 }
for (const a of process.argv.slice(2)) {
  const [k, v] = a.split("=")
  if (!(k in opt) || !v || !Number.isFinite(+v)) { console.error(`unknown option: ${a}`); process.exit(2) }
  opt[k] = +v
}

// seeded random numbers, 0 to 1
let state = opt.seed * 7919
function random() {
  state = state + 0x6D2B79F5 | 0
  let t = Math.imul(state ^ state >>> 15, 1 | state)
  t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t
  return ((t ^ t >>> 14) >>> 0) / 4294967296
}

const cells = Array.from({ length: ROWS }, () => Array.from({ length: COLS }, () => ({ bits: 0, tone: -1 })))
const BITS = [[1, 8], [2, 16], [4, 32], [64, 128]]   // braille's bits, by row then column
function light(x, y, tone) {
  const cell = cells[y >> 2][x >> 1]
  cell.bits |= BITS[y % 4][x % 2]
  cell.tone = Math.max(cell.tone, tone)
}

for (let y = 0; y < H; y++)
  for (let x = 0; x < W; x++) {
    const d = Math.hypot((x - W / 2) / WIDEN, y - (H - 1) / 2) - RADIUS
    const glow = d > 0 ? Math.exp(-d * d / 3) : .75 * Math.exp(d / 5) + .25 * Math.exp(-d * d / 4)
    if (random() < glow * (.45 + .17 * opt.density)) light(x, y, .5 + glow * 6.5)
    else if (random() < .004 * opt.density) light(x, y, random() * 2)
  }

const glyph = c => String.fromCharCode(0x2800 + c.bits)
if (opt.js) {
  const block = f => cells.map(r => `        "${r.map(f).join("")}",`).join("\n")
  console.log(`    cherenkov: [\n${block(glyph)}\n    ],\n\n    cherenkov: [\n${block(c => c.bits ? Math.round(c.tone) : " ")}\n    ],`)
} else {
  const grey = c => 90 + Math.round(c.tone) * 23
  for (const r of cells) console.log(r.map(c => c.bits ? `\x1b[38;2;${grey(c)};${grey(c)};${grey(c)}m${glyph(c)}` : glyph(c)).join("") + "\x1b[0m")
}
