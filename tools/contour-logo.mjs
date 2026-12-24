// Draws a topographic contour map as a fastfetch logo: braille, 20 rows, a tone
// per cell. The Contours logo in services/FastfetchLogos.js is this one's output.
//
// Run: node tools/contour-logo.mjs [shape=mist] [line=fine] [lines=8] [seed=38] [sea=1] [js=1]
//   shape  island, peaks, archipelago, lens (compass), planet, relief (3D), mist (fading edges)
//   line   fine, index (every 4th bold), light (bold in shadow), stipple (dotted fill)
//   lines  how many heights are drawn; seed picks the terrain; sea adds dotted depth lines
//   js     prints the rows and tones to paste into FastfetchLogos.js, not a picture
//
// How it works: gradient noise (its octaves rotated, so no square shapes) plus a
// shape gives each dot a height. Each level draws the dots at or above it that have a
// neighbour below it, which makes lines one dot wide. A cell's tone is its
// dots' mean height, 0 to 7; FastfetchLogos.shades() turns tones into the look's colours.

const ROWS = 20, PH = ROWS * 4, TONES = 8, FADE = 50
const lerp = (a, b, t) => a + (b - a) * t, clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v))
const smooth = t => { t = clamp(t); return t * t * (3 - 2 * t) }
const hash = (x, y, z, s) => { let n = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(z, 2147483647) + Math.imul(s, 1274126177); n = Math.imul(n ^ n >>> 13, 1274126177); n = Math.imul(n ^ n >>> 15, 2246822519); return ((n ^ n >>> 16) >>> 0) / 4294967296 }
// gradient noise, its octaves turned against each other so nothing follows the grid
function noise(x, y, z, s) {
  const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z), f = t => t * t * t * (t * (t * 6 - 15) + 10), u = f(x - X), v = f(y - Y), w = f(z - Z)
  const c = (i, j, k) => { const a = hash(X + i, Y + j, Z + k, s) * 6.2832, q = hash(X + i, Y + j, Z + k, s + 99) * 2 - 1, r = Math.sqrt(1 - q * q)
    return Math.cos(a) * r * (x - X - i) + Math.sin(a) * r * (y - Y - j) + q * (z - Z - k) }
  return .5 + .85 * lerp(lerp(lerp(c(0,0,0), c(1,0,0), u), lerp(c(0,1,0), c(1,1,0), u), v), lerp(lerp(c(0,0,1), c(1,0,1), u), lerp(c(0,1,1), c(1,1,1), u), v), w)
}
const turn = (x, y, a) => [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)]
const fbm = (x, y, z, s) => { const [a, b] = turn(x, y, .6), [c, d] = turn(x, y, 1.9)
  return (noise(a, b, z, s) * 4 + noise(c * 1.9, d * 1.9, z * 1.9, s + 7) * 1.5) / 5.5 }
const bump = (x, y, cx, cy, rx, ry) => Math.exp(-(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2))

// h(x, y, seed) is the ground's height, 0 the coast and 1 the top; NaN is outside
const SHAPES = {
  island: { w: 56, h(x, y, s) { const d = Math.hypot((x - 56) / 54, (y - 40) / 39); return (1.02 - d ** 1.6 * 1.25 + (fbm(x / 27, y / 27, 3, s) - .5) * 1.25) / 1.15 }, sea: 1 },
  peaks: { w: 60, h(x, y, s) { const a = fbm(x / 24, y / 24, 5, s) - .5
    return 1.12 * bump(x, y, 40, 45, 30, 27) + .92 * bump(x, y, 83, 33, 22, 22) + a * .42 - .2 - Math.max(0, Math.hypot((x - 60) / 60, (y - 39) / 39) - .72) * 1.6 } },
  archipelago: { w: 60, h(x, y, s) { const e = Math.hypot((x - 60) / 60, (y - 40) / 40)
    return (fbm(x / 21, y / 21, 9, s) - .47) * 3 - Math.max(0, e - .55) * 2.4 + .12 }, sea: 1 },
  lens: { w: 44, h(x, y, s) { return Math.hypot(x - 43.5, y - 39.5) > 34.6 ? NaN : clamp((fbm(x / 26, y / 26, 2, s) - .2) * 1.65, .001) },
    extra(put) { for (let a = 0; a < 720; a++) { const t = a * Math.PI / 360; put(43.5 + Math.cos(t) * 37, 39.5 + Math.sin(t) * 37, .55) }
      for (let a = 0; a < 36; a++) { const t = a * Math.PI / 18, r = a % 9 ? 38.6 : 42; for (let q = 38; q <= r; q += .5) put(43.5 + Math.cos(t) * q, 39.5 + Math.sin(t) * q, a % 9 ? .55 : 1) } } },
  planet: { w: 62, h(x, y, s) { const dx = (x - 61.5) / 30, dy = (y - 39.5) / 30, d = dx * dx + dy * dy; if (d > .985) return NaN
      const z = Math.sqrt(1 - d), c = Math.cos(.4), n = Math.sin(.4), a = dx * c - dy * n, b = dx * n + dy * c
      return clamp((fbm(a * 1.5 + 5, b * 2.3 + 5, z * 1.5 + 5, s) - .2) * 1.65, .001) },
    extra(put, clear) { const c = Math.cos(-.32), n = Math.sin(-.32)
      for (let a = 0; a < 720; a++) { const t = a * Math.PI / 360; put(61.5 + Math.cos(t) * 30, 39.5 + Math.sin(t) * 30, .6) }
      for (const front of [0, 1]) for (const [r, t0] of [[43, .35], [46, .7], [50, .9], [57, .5]]) for (let a = 0; a < 1440; a++) {
        const t = a * Math.PI / 720, u = Math.cos(t) * r, v = Math.sin(t) * r * .2, x = 61.5 + u * c - v * n, y = 39.5 + u * n + v * c
        if ((Math.sin(t) > 0) != front) continue
        const inside = Math.hypot(x - 61.5, y - 39.5) < 31
        if (!front && inside) continue
        if (front && inside && r == 43) for (let q = -1; q < 5; q++) clear(x, y + q)
      }
      for (const front of [0, 1]) for (const [r, t0] of [[43, .35], [46, .7], [50, .9], [57, .5]]) for (let a = 0; a < 1440; a++) {
        const t = a * Math.PI / 720, u = Math.cos(t) * r, v = Math.sin(t) * r * .2, x = 61.5 + u * c - v * n, y = 39.5 + u * n + v * c
        if ((Math.sin(t) > 0) == front && (front || Math.hypot(x - 61.5, y - 39.5) > 31)) put(x, y, t0)
      } } },
  relief: { w: 60, tilt: 1, h(x, y, s) { const a = fbm(x / 22, y / 22, 4, s) - .5
    return 1.15 * bump(x, y, 54, 34, 30, 32) + .55 * bump(x, y, 90, 50, 20, 24) + .45 * bump(x, y, 22, 52, 18, 22) + a * .5 - .17 } },
  // the fade reaches past the top and bottom rows, so lines fill the whole height
  mist: { w: 60, h(x, y, s) { return clamp((fbm(x / 25, y / 25, 6, s) - .2) * 1.65, .001) },
    keep(x, y, s) { const d = Math.hypot((x - 60) / 60, (y - 39.5) / FADE) + (noise(x / 14, y / 14, 1, s) - .5) * .3; return smooth((1.02 - d) / .5) } },
}

function make({ shape, line, lines, seed, sea }) {
  const S = SHAPES[shape], cols = S.w, W = cols * 2, grid = new Array(W * PH).fill(null), at = (x, y) => y * W + x
  const put = (x, y, t, l = 0, dim) => { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < W && y < PH) grid[at(x, y)] = { t, l, dim } }
  const clear = (x, y) => { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < W && y < PH) grid[at(x, y)] = null }
  const memo = new Map(), h = (x, y) => { const k = (x + 9) * 4096 + Math.round((y + 999) * 2); let v = memo.get(k); if (v === undefined) memo.set(k, v = S.h(x, y, seed)); return v }
  let top = 0; for (let y = 0; y < PH; y++) for (let x = 0; x < W; x++) { const v = h(x, y); if (v > top) top = v }
  const step = top / lines, lift = S.tilt ? 34 / lines : 0
  const src = (y, k) => S.tilt ? (y + k * lift - 53) / .56 + 42 : y
  const lit = (x, y) => { const gx = (h(x + 1, y) || 0) - (h(x - 1, y) || 0), gy = (h(x, y + 1) || 0) - (h(x, y - 1) || 0), m = Math.hypot(gx, gy) || 1; return (gx * .6 + gy * .8) / m }
  const from = S.sea && sea ? -2 : 0
  for (let k = from; k < lines; k++) {
    const L = k * step + 1e-6, on = (x, y) => { const v = h(x, src(y, k)); return v >= L }
    const heavy = line == 'index' && k >= 0 && k % 4 == 0, t = lines > 1 ? k / (lines - 1) : 1
    for (let y = 0; y < PH; y++) for (let x = 0; x < W; x++) {
      if (!on(x, y)) continue
      const edge = (ax, ay) => { const v = h(ax, src(ay, k)); return v < L }
      let e = edge(x - 1, y) || edge(x + 1, y) || edge(x, y - 1) || edge(x, y + 1)
      const l = e || heavy || line == 'light' ? lit(x, src(y, k)) : 0
      if (!e && (heavy || line == 'light' && k >= 0 && l < -.25)) e = edge(x - 2, y) || edge(x + 2, y) || edge(x, y - 2) || edge(x, y + 2) || edge(x - 1, y - 1) || edge(x + 1, y + 1) || edge(x - 1, y + 1) || edge(x + 1, y - 1)
      if (S.tilt && !e) { clear(x, y); continue }
      if (e && k < 0 && (x + y * 2) % 4 > 1 + (k == -1)) continue
      if (e) put(x, y, clamp(t), l, k < 0)
    }
  }
  if (line == 'stipple') { const B = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    for (let y = 0; y < PH; y++) for (let x = 0; x < W; x++) { if (S.tilt) break; const v = h(x, y) / top; if (v > 0 && !grid[at(x, y)] && v ** 1.5 * 9 > B[y % 4 * 4 + x % 4]) put(x, y, v, lit(x, y)) } }
  if (S.keep) for (let y = 0; y < PH; y++) for (let x = 0; x < W; x++) if (hash(x, y, 3, seed) >= S.keep(x, y, seed)) clear(x, y)
  if (S.extra) S.extra((x, y, t) => put(x, y, t, .3), clear)
  const cells = []
  for (let r = 0; r < ROWS; r++) for (let c = 0; c < cols; c++) {
    let bits = 0, n = 0, t = 0, dim = 0
    for (let j = 0; j < 4; j++) for (let i = 0; i < 2; i++) { const g = grid[at(c * 2 + i, r * 4 + j)]; if (g) { bits |= 1 << j * 2 + i; if (g.dim) dim++; n++; t += g.t } }
    cells.push(n ? { bits, tone: dim * 2 > n ? 0 : Math.round(t / n * (TONES - 1)) } : null)
  }
  return { cols, cells }
}
const ORDER = [0, 2, 4, 1, 3, 5, 6, 7]   // braille's bit order, as row * 2 + column

const opt = { shape: "mist", line: "fine", lines: 8, seed: 38, sea: 0, js: 0 }
for (const a of process.argv.slice(2)) {
  const [k, v] = a.split("=")
  if (!(k in opt) || v === undefined || (typeof opt[k] === "number" && !Number.isFinite(+v))) { console.error(`unknown option: ${a}`); process.exit(2) }
  opt[k] = typeof opt[k] === "number" ? +v : v
}
if (!SHAPES[opt.shape]) { console.error(`unknown shape: ${opt.shape} (${Object.keys(SHAPES).join(", ")})`); process.exit(2) }

const { cols, cells } = make(opt)
const used = cells.flatMap((q, i) => q ? [i % cols] : [])
const left = Math.min(...used), right = Math.max(...used) + 1
const BITS = [0, 2, 4, 1, 3, 5, 6, 7]   // braille's bit order, as row * 2 + column
const rows = Array.from({ length: ROWS }, (_, r) => cells.slice(r * cols + left, r * cols + right))
const glyph = q => String.fromCharCode(0x2800 + (q ? BITS.reduce((b, o, i) => b | (q.bits >> o & 1) << i, 0) : 0))
if (opt.js) {
  const block = f => rows.map(r => `        "${r.map(f).join("")}",`).join("\n")
  console.log(`    contours: [\n${block(glyph)}\n    ],\n\n    contours: [\n${block(q => q ? q.tone : " ")}\n    ],`)
} else {
  const grey = t => 90 + t * 23
  for (const r of rows) console.log(r.map(q => q ? `\x1b[38;2;${grey(q.tone)};${grey(q.tone)};${grey(q.tone)}m${glyph(q)}` : glyph(q)).join("") + "\x1b[0m")
}
