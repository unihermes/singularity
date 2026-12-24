// A fastfetch logo drawn small: `rows` of braille, a dot per dot, in `ink` or,
// with `tones` (FastfetchLogos.tones), each cell in its height's shade.

import QtQuick
import "../services"
import "../services/FastfetchLogos.js" as FastfetchLogos

Canvas {
    id: root

    property var rows: []
    property var tones: null
    readonly property var shades: tones ? FastfetchLogos.shades(Theme) : []
    property color ink: Theme.text
    // 64 columns by 20 rows, two dots by four in each
    readonly property real dot: height / 80

    width: Math.round(height * 1.6)
    onRowsChanged: requestPaint()
    onInkChanged: requestPaint()
    onTonesChanged: requestPaint()
    onShadesChanged: requestPaint()
    onDotChanged: requestPaint()

    onPaint: {
        var c = getContext("2d")
        c.reset()
        c.fillStyle = ink
        var columns = rows.reduce((n, r) => Math.max(n, r.length), 0)
        var left = (width - columns * 2 * dot) / 2
        // the braille bits, by column then row
        var bits = [[1, 2, 4, 64], [8, 16, 32, 128]]
        for (var y = 0; y < rows.length; y++)
            for (var x = 0; x < rows[y].length; x++) {
                var cell = rows[y].charCodeAt(x) - 0x2800
                if (cell <= 0 || cell > 255) continue
                if (tones) c.fillStyle = "rgb(" + shades[tones[y][x]].join(",") + ")"
                for (var i = 0; i < 2; i++)
                    for (var j = 0; j < 4; j++)
                        if (cell & bits[i][j])
                            c.fillRect(left + (x * 2 + i) * dot, (y * 4 + j) * dot, dot, dot)
            }
    }
}
