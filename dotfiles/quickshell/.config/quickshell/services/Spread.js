// Where the workspace overview's Spread layout puts a workspace's windows:
// side by side, none covering another, as large as the area allows.

.pragma library

// boxes: each window's { x, y, w, h }. area: { x, y, w, h } to fill. gap:
// between windows. most: the largest scale one takes.
// Returns { x, y, k } per box, in the order given: a corner and a scale.
// All share one scale, so they keep their sizes beside each other, and rows
// follow where the windows sit.
function layout(boxes, area, gap, most) {
    var order = boxes.map(function (b, i) { return i })
    order.sort(function (i, j) {
        var a = boxes[i], b = boxes[j]
        return (a.y + a.h / 2) - (b.y + b.h / 2) || a.x - b.x || i - j
    })
    var best = null
    for (var count = 1; count <= order.length; count++) {
        var per = Math.ceil(order.length / count), rows = []
        for (var at = 0; at < order.length; at += per)
            rows.push(order.slice(at, at + per).sort(function (i, j) { return boxes[i].x - boxes[j].x || i - j }))
        var heights = 0, k = most
        rows.forEach(function (row) {
            var wide = 0, tall = 0
            row.forEach(function (i) { wide += boxes[i].w; tall = Math.max(tall, boxes[i].h) })
            k = Math.min(k, (area.w - gap * (row.length - 1)) / wide)
            heights += tall
        })
        k = Math.max(0.01, Math.min(k, (area.h - gap * (rows.length - 1)) / heights))
        if (!best || k > best.k) best = { k: k, rows: rows, heights: heights }
    }
    var out = []
    if (!best) return out
    var y = area.y + (area.h - best.heights * best.k - gap * (best.rows.length - 1)) / 2
    best.rows.forEach(function (row) {
        var wide = gap * (row.length - 1), tall = 0
        row.forEach(function (i) { wide += boxes[i].w * best.k; tall = Math.max(tall, boxes[i].h * best.k) })
        var x = area.x + (area.w - wide) / 2
        row.forEach(function (i) {
            out[i] = { x: x, y: y + (tall - boxes[i].h * best.k) / 2, k: best.k }
            x += boxes[i].w * best.k + gap
        })
        y += tall + gap
    })
    return out
}
