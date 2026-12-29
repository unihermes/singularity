// Volume/brightness OSD on every screen (both are system-wide), fading on
// its own, per Theme.levelStyle: a bar under the bar, a vertical bar at the
// right edge, or the number over a box that fills with the level (Terminal's
// is LevelBlocks). The ChatMix dial too, as Game against Chat.

import Quickshell
import QtQuick
import "../services"
import "../controls"

OverlayWindow {
    id: root

    // Re-armed by the timer; the surface stays mapped through the fade --
    // see ModeToast.
    property bool active: false
    // "volume", "brightness" or "chatmix"; decides the icon and which level
    // the fill bar tracks.
    property string mode: "volume"

    readonly property int level: mode === "volume" ? Audio.percent : Brightness.level
    readonly property bool chatmix: mode === "chatmix"
    readonly property string icon: mode === "volume" ? (Audio.muted ? "󰖁" : "󰕾")
        : chatmix ? Channels.sideIcon
        : "󰃠"

    visible: active || box.opacity > 0
    layerNamespace: "singularity-toast"
    // Nothing here is interactive: no keyboard (the base's default), and
    // clicks fall straight through to whatever's beneath the toast.
    mask: Region {}

    // Brightness loads asynchronously from sysfs and volume settles once the
    // Pipewire sink reports ready, so both fire an initial "change" shortly
    // after startup that isn't a user action -- ignored until this settles.
    property bool ready: false
    Timer { interval: 1500; running: true; onTriggered: root.ready = true }

    // where the level stood when this run of changes began, for LevelBlocks;
    // another output's level isn't a change of this one's
    property int from: 0
    property int lastVolume: 0
    property int lastBrightness: 0
    property var lastSink: null

    function track(which) {
        var fresh = !root.active || root.mode !== which
        if (which === "brightness") {
            if (fresh) root.from = root.lastBrightness
        } else if (which === "volume") {
            var sink = Audio.ready ? Audio.sink : null
            if (!sink || sink !== root.lastSink) root.from = Audio.percent
            else if (fresh) root.from = root.lastVolume
            root.lastSink = sink
            root.lastVolume = Audio.percent
        }
    }

    function show(which) {
        root.track(which)
        // the clock island shows these itself
        if (!root.ready || Settings.islandActive) return
        root.mode = which
        root.active = true
        hideTimer.restart()
    }

    Connections {
        target: Audio
        function onPercentChanged() { root.show("volume") }
        function onMutedChanged() { root.show("volume") }
    }

    Connections {
        target: Channels
        function onTurned() { root.show("chatmix") }
    }

    Connections {
        target: Brightness
        function onAdjusted() { root.show("brightness") }
        // after adjusted, and for the quiet changes that don't send it
        function onLevelChanged() { root.lastBrightness = Brightness.level }
    }

    Timer {
        id: hideTimer
        interval: 2000
        onTriggered: root.active = false
    }

    readonly property bool edge: Theme.levelStyle === "edge"
    readonly property bool number: Theme.levelStyle === "number"
    readonly property bool blocks: number && Theme.textBar && !chatmix

    PanelFrame {
        id: box
        // A small gap off the bar, whichever edge it's on; or
        // halfway down the screen's right edge
        x: root.edge ? root.width - width - Theme.edgeMargin * 2 : Math.round((root.width - width) / 2)
        y: root.edge ? Math.round((root.height - height) / 2)
            : Theme.barPosition === "bottom" ? root.height - Theme.barExtent - height - Theme.spaceL
            : Theme.barExtent + Theme.spaceL

        width: root.edge ? Theme.fs(44) : root.blocks ? blockRow.implicitWidth + Theme.spaceXl * 2
            : root.number ? Math.max(Theme.fit(130), numberRow.implicitWidth + Theme.spaceXl * 2)
            : Theme.fit(220)
        height: root.edge ? Theme.fs(220) : root.blocks ? blockRow.implicitHeight + Theme.spaceXl
            : root.number ? numberRow.implicitHeight + Theme.spaceL
            : row.implicitHeight + Theme.sp(18)

        // the edge: the icon over a level that fills upward
        Column {
            visible: root.edge
            anchors.fill: parent
            anchors.margins: Theme.spaceXl
            spacing: Theme.spaceM

            Text {
                id: edgeIcon
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.icon
                color: Theme.text
                font.family: Theme.fontIcon
                font.pixelSize: Theme.fontIconSize
            }

            BalanceMeter {
                visible: root.chatmix
                anchors.horizontalCenter: parent.horizontalCenter
                width: Theme.fs(8)
                height: Math.max(0, parent.height - edgeIcon.height - parent.spacing)
                vertical: true
                balance: Channels.balance
            }

            Rectangle {
                visible: !root.chatmix
                anchors.horizontalCenter: parent.horizontalCenter
                width: Theme.fs(8)
                height: Math.max(0, parent.height - edgeIcon.height - parent.spacing)
                radius: Math.min(width / 2, Theme.radiusSmall)
                color: Theme.meterTrack
                border.width: Theme.borderWidth
                border.color: Theme.stroke

                Rectangle {
                    visible: !Theme.glass
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: parent.height * Math.max(0, Math.min(1, root.level / 100))
                    radius: parent.radius
                    color: root.mode === "volume" && Audio.muted ? Theme.textDisabled : Theme.meterFill
                    Behavior on height { NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
                }
                GlassLevelFill {
                    visible: Theme.glass
                    vertical: true
                    fraction: root.level / 100
                    corner: parent.radius
                    fillColor: root.mode === "volume" && Audio.muted ? Theme.textDisabled : Theme.meterFill
                }
            }
        }

        LevelBlocks {
            id: blockRow
            visible: root.blocks
            anchors.centerIn: parent
            icon: root.icon
            level: root.level
            from: root.from
            muted: root.mode === "volume" && Audio.muted
        }

        // the number: the icon and the level as a figure, the box filled
        // behind them up to the level, inside its frame
        Item {
            id: numberFill
            visible: root.number && !root.blocks && !root.chatmix
            anchors.fill: parent
            anchors.margins: Theme.frameDouble ? Theme.frameInset + Theme.borderWidth
                : Theme.frameCustom ? 2 : box.border.width

            GlassLevelFill {
                fraction: root.level / 100
                corner: Math.max(0, box.radius - numberFill.anchors.margins)
                sheen: Theme.glass
                // the figure crosses the fill's edge, so the fill keeps the
                // panel's text readable on it
                fillColor: root.mode === "volume" && Audio.muted ? Theme.overlay
                    : Theme.isLight ? Qt.alpha(Theme.meterFill, 0.45)
                    : Theme.underText(Theme.meterFill)
            }
        }

        Row {
            id: numberRow
            visible: root.number && !root.blocks
            anchors.centerIn: parent
            spacing: Theme.spaceM

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.icon
                color: Theme.text
                font.family: Theme.fontIcon
                font.pixelSize: Theme.fontLead
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.chatmix ? (Channels.side === "" ? Channels.sideText
                        : Channels.sideText + " " + Math.round(Math.abs(Channels.balance) * 100) + "%")
                    : root.mode === "volume" && Audio.muted ? "Muted" : root.level + "%"
                color: Theme.textStrong
                font.family: Theme.textFont(QsWindow.window)
                font.pixelSize: Theme.fontLead
                font.bold: true
            }
        }

        opacity: root.active ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Theme.durMedium; easing.type: Theme.ease }
        }

        Row {
            id: row
            visible: !root.edge && !root.number
            anchors.verticalCenter: parent.verticalCenter
            x: Theme.spaceXl
            width: parent.width - Theme.spaceXl * 2
            spacing: Theme.spaceL

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.chatmix ? "󰊴" : root.icon
                color: Theme.text
                font.family: Theme.fontIcon
                font.pixelSize: Theme.fontIconSize
            }

            Meter {
                visible: !root.chatmix
                anchors.verticalCenter: parent.verticalCenter
                width: row.width - row.spacing - Theme.fs(24)
                border.color: Theme.stroke
                fraction: root.level / 100
                fillColor: root.mode === "volume" && Audio.muted ? Theme.textDisabled : Theme.meterFill
            }

            // ChatMix: Game's icon, the dial, Chat's
            BalanceMeter {
                visible: root.chatmix
                anchors.verticalCenter: parent.verticalCenter
                width: row.width - (row.spacing + Theme.fs(24)) * 2
                border.color: Theme.stroke
                balance: Channels.balance
            }
            Text {
                visible: root.chatmix
                anchors.verticalCenter: parent.verticalCenter
                text: "󰭹"
                color: Theme.text
                font.family: Theme.fontIcon
                font.pixelSize: Theme.fontIconSize
            }
        }
    }
}
