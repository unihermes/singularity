// How well one colour reads on another (WCAG 2 contrast, 1..21), and the
// nudge that makes one that doesn't readable. Colours are { r, g, b }, 0..1,
// as QML's are.

.pragma library

// what body text needs against its ground
var text = 4.5

function luminance(c) {
    var v = [c.r, c.g, c.b].map(x => x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4))
    return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]
}

function ratio(a, b) {
    var x = luminance(a), y = luminance(b)
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
}

function mix(a, b, t) {
    return { r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t }
}

// `c` moved towards `toward` just far enough to reach `least` on every one of
// `grounds`; `c` itself where it already does
function readable(c, toward, grounds, least) {
    for (var t = 0; t < 1; t += 0.02) {
        var m = mix(c, toward, t)
        if (grounds.every(g => ratio(m, g) >= least)) return m
    }
    return toward
}
