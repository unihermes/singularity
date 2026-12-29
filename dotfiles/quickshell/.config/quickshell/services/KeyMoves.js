// Which control an arrow key goes to (controls/KeyNav.qml): the next line that
// way, and on it the one least to the side. Controls are rects { x, y, w, h } on one plane; the answer is an
// index into `rects`, -1 for none.

.pragma library

function contains(a, b) {
    return a.x <= b.x + 1 && a.y <= b.y + 1 && a.x + a.w >= b.x + b.w - 1 && a.y + a.h >= b.y + b.h - 1
}

// how far apart two spans are, 0 where they overlap
function gap(a0, a1, b0, b1) { return Math.max(0, b0 - a1, a0 - b1) }

function pick(rects, from, dir) {
    var across = dir === "left" || dir === "right"
    var sign = dir === "right" || dir === "down" ? 1 : -1
    // along the way pressed (p) and across it (q)
    function p0(r) { return across ? r.x : r.y }
    function p1(r) { return across ? r.x + r.w : r.y + r.h }
    function q0(r) { return across ? r.y : r.x }
    function q1(r) { return across ? r.y + r.h : r.x + r.w }
    var c = (p0(from) + p1(from)) / 2
    var best = -1, bestCost = Infinity
    for (var i = 0; i < rects.length; i++) {
        var r = rects[i]
        var ahead = ((p0(r) + p1(r)) / 2 - c) * sign
        if (ahead <= 1) continue
        var row = contains(r, from)
        // up and down leave the row; sideways may come back to it, last
        if (row && !across) continue
        if (!row && (sign > 0 ? p0(r) < c - 1 : p1(r) > c + 1)) continue
        var aside = gap(q0(from), q1(from), q0(r), q1(r))
        // sideways stays on the line
        if (across && aside > 0) continue
        var off = Math.abs((q0(r) + q1(r)) / 2 - (q0(from) + q1(from)) / 2)
        var cost = gap(p0(from), p1(from), p0(r), p1(r)) + aside * 0.05 + off * 0.05
            // between a row and what's in it, the row
            - (across ? 0 : Math.min(r.w, 2000) * 0.001) + (row ? 1e5 : 0)
        if (cost < bestCost) { bestCost = cost; best = i }
    }
    return best
}

// the one nearest to where `at` was, for when the current one goes away
function nearest(rects, at) {
    var best = -1, bestCost = Infinity
    for (var i = 0; i < rects.length; i++) {
        var r = rects[i]
        var cost = Math.abs(r.x + r.w / 2 - at.x - at.w / 2) + Math.abs(r.y + r.h / 2 - at.y - at.h / 2) * 2
        if (cost < bestCost) { bestCost = cost; best = i }
    }
    return best
}
