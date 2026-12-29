// A side panel coming out and going away as the windows do: Motion's Window
// animation says how, Window speed how fast. `panel` moves; the caller keeps
// its surface up while `reveal` is over 0. Styles that slide come in past the
// surface's own edge where it lies on the screen's (`edges`), and only a
// short way elsewhere, as the surface would cut them off.

import Quickshell
import QtQuick
import "../services"

Scope {
    id: root

    required property Item panel
    property bool open: false
    // the side it hangs from: "right", "top", "bottom", or "" for none
    property string side: ""
    property var edges: []

    // 0 away, 1 out
    property real reveal: 0
    readonly property bool moving: ticker.running
    readonly property string style: Settings.windowAnim
    readonly property int time: open ? Theme.durGlide : Math.round(Theme.durGlide * 0.7)

    property real from: 0
    property real at: 1
    // the surface has drawn once since it was put up; the motion waits for
    // it, so its first and longest frame doesn't eat the start
    property bool drawn: false
    property real waited: 0

    function play() {
        if (style === "none" || time <= 0) { ticker.stop(); reveal = open ? 1 : 0; return }
        if (reveal === 0) { drawn = false; waited = 0 }
        from = reveal
        at = 0
        ticker.restart()
    }
    onOpenChanged: play()
    Component.onCompleted: if (open) play()

    // a late frame moves it on by little more than one, so it never jumps
    FrameAnimation {
        id: ticker
        running: false
        onTriggered: {
            if (!root.drawn && root.waited < 0.15) { root.waited += frameTime; return }
            root.at = Math.min(1, root.at + Math.min(frameTime, root.at === 0 ? 0.008 : 0.025) * 1000 / Math.max(1, root.time))
            // Theme.ease, OutQuint, as Hyprland's windows
            root.reveal = root.from + ((root.open ? 1 : 0) - root.from) * (1 - Math.pow(1 - root.at, 5))
            if (root.at >= 1) stop()
        }
    }
    Connections {
        target: root.panel.Window.window
        function onFrameSwapped() { root.drawn = true }
    }

    readonly property real away: 1 - reveal
    readonly property string entry: style === "slide" ? (side || "bottom")
        : style === "rise" ? "bottom" : style === "drop" ? "top" : ""
    readonly property real travel: entry === "" ? 0
        : edges.indexOf(entry) === -1 ? Theme.sp(40) : entry === "right" ? panel.width : panel.height
    readonly property real shrink: style === "popin" ? 0.08 : style === "zoom" ? 0.3 : 0

    // the panel's `transform`, in this order
    readonly property Scale grow: Scale {
        origin.x: root.side === "right" ? root.panel.width : root.panel.width / 2
        origin.y: root.side === "top" ? 0 : root.side === "bottom" ? root.panel.height : root.panel.height / 2
        xScale: 1 - root.shrink * root.away
        yScale: 1 - (root.style === "fold" ? 0.95 : root.shrink) * root.away
    }
    readonly property Translate shift: Translate {
        x: root.entry === "right" ? root.travel * root.away : 0
        y: root.entry === "bottom" ? root.travel * root.away : root.entry === "top" ? -root.travel * root.away : 0
    }
}
