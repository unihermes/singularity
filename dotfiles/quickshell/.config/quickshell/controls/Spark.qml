// A history line graph. Newest sample at the right edge; while history is
// still filling, the line starts partway across rather than stretching a
// few seconds over the whole width. Used by the System window.

import QtQuick
import Quickshell
import "../services"

Item {
    id: sp
    // [{ values, color, fill }] drawn in order, so put the one that
    // should sit on top last
    property var series: []
    property real ceiling: 1
    // the value at the bottom edge: a temperature's line reads better from
    // 30 °C than from 0
    property real floor: 0
    // no box of its own, for a graph inside a card that already has one
    property bool bare: false
    property string caption: ""
    // samples the full width stands for; one per second in the System window
    property int historyLength: 60
    // values drawn as faint rules across, labelled at the right ("60°")
    property var gridLines: []
    property string gridSuffix: ""

    width: parent ? parent.width : 0
    height: Theme.row(44)

    onSeriesChanged: canvas.requestPaint()
    onCeilingChanged: canvas.requestPaint()

    Rectangle {
        visible: !sp.bare
        anchors.fill: parent
        radius: Theme.radiusInner
        color: Theme.meterTrack
        border.width: Theme.borderWidth
        border.color: Theme.meterStroke
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        anchors.margins: sp.bare ? 0 : Theme.sp(3)
        onWidthChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height
            var step = w / (sp.historyLength - 1)
            ctx.strokeStyle = String(Theme.stroke)
            ctx.lineWidth = 1
            for (var g = 0; g < sp.gridLines.length; g++) {
                var gy = Math.round(sp.yOf(sp.gridLines[g], h)) + 0.5
                ctx.beginPath()
                ctx.moveTo(0, gy)
                ctx.lineTo(w, gy)
                ctx.stroke()
            }
            for (var s = 0; s < sp.series.length; s++) {
                var vals = sp.series[s].values
                if (!vals || vals.length < 2) continue
                var x0 = w - (vals.length - 1) * step
                ctx.beginPath()
                for (var i = 0; i < vals.length; i++) {
                    var y = sp.yOf(vals[i], h)
                    if (i === 0) ctx.moveTo(x0, y)
                    else ctx.lineTo(x0 + i * step, y)
                }
                ctx.strokeStyle = sp.series[s].color
                ctx.lineWidth = 1.5
                ctx.lineJoin = "round"
                ctx.stroke()
                if (sp.series[s].fill) {
                    ctx.lineTo(w, h)
                    ctx.lineTo(x0, h)
                    ctx.closePath()
                    ctx.globalAlpha = 0.14
                    ctx.fillStyle = sp.series[s].color
                    ctx.fill()
                    ctx.globalAlpha = 1
                }
            }
        }
    }

    function yOf(v, h) { return h - Math.max(0, Math.min(1, (v - floor) / (ceiling - floor))) * h }

    Repeater {
        model: sp.gridLines
        Text {
            required property real modelData
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceXs
            y: canvas.y + sp.yOf(modelData, canvas.height) - height - 1
            text: modelData + sp.gridSuffix
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontCaption
        }
    }

    Text {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.spaceS
        text: sp.caption

        color: Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontSmall
    }
}
