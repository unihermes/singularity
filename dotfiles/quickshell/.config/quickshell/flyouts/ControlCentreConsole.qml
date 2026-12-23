// Console home (Terminal): one narrow list in the panel's own frame, its
// groups under headings. A click on a switch's row flips it, the chevron
// at a row's end opens its page, and the rest is an icon strip at the foot
// whose names show in the top line.
import Quickshell
import QtQuick
import "../services"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing
    readonly property string output: cc.scope.modelData.name
    readonly property bool ddc: DdcBrightness.answered.indexOf(output) >= 0
    // the foot icon under the pointer
    property string hint: ""

    Timer {
        id: ddcRead
        interval: Theme.durMedium + 100
        onTriggered: if (DdcBrightness.has(root.output)) DdcBrightness.refresh()
    }
    Connections {
        target: root.cc
        function onOpenChanged() { if (root.cc.open) ddcRead.restart(); else { ddcRead.stop(); root.hint = "" } }
    }
    CcSwitches { id: sw; cc: root.cc }

    HeadCard {
        compact: true
        glyph: "󰣇"
        title: Quickshell.env("USER") + "@" + root.cc.hostName
        Text {
            text: root.hint !== "" ? root.hint : "up " + root.cc.uptime
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontBody
        }
    }
    FlyoutHeading { text: "LEVELS" }
    SegLevel {
        label: "VOL"
        value: Audio.percent
        warn: Audio.muted
        chevron: true
        onMoved: v => Audio.setVolume(v)
        onMoreClicked: root.cc.page = "sound"
    }
    SegLevel {
        visible: root.ddc || Brightness.available
        label: "LUX"
        value: root.ddc ? DdcBrightness.level(root.output) : Brightness.level
        chevron: true
        onMoved: v => root.ddc ? DdcBrightness.set(root.output, v) : Brightness.set(v)
        onMoreClicked: root.cc.page = "display"
    }
    FlyoutHeading { text: "RADIOS" }
    Repeater {
        model: sw.list.slice(0, 3)
        CcSwitchRow {
            required property var modelData
            cc: root.cc
            entry: modelData
            visible: modelData.usable
            // Airplane shares Wi-Fi's page, so leads there only without a Wi-Fi row
            page: modelData.key === "air" && sw.get("wifi").usable ? "" : modelData.page
        }
    }
    FlyoutHeading { text: "SESSION" }
    Repeater {
        model: sw.list.slice(3)
        CcSwitchRow { required property var modelData; cc: root.cc; entry: modelData; visible: modelData.usable }
    }

    FlyoutHeading { visible: media.playing; text: "NOW PLAYING" }
    CcMedia { id: media; cc: root.cc; framed: false }
    FlyoutDivider {}

    Row {
        id: foot
        width: parent.width
        Repeater {
            id: ways
            model: [
                { icon: "󰀻", name: "Apps", act: "apps" },
                { icon: "󰏘", name: "Appearance", act: "page:appearance" },
                { icon: "󰕮", name: "Bar Widgets", act: "page:widgets" },
                { icon: "󰹑", name: "Screenshot", act: "screenshot" },
                { icon: "󰒓", name: "Settings", act: "settings" },
                { icon: "󰌾", name: "Lock", act: "lock" },
                { icon: "󰐥", name: "Power", act: "page:power" },
            ]
            IconButton {
                id: way
                required property var modelData
                width: foot.width / ways.count
                height: Theme.rowHeightTall
                icon: modelData.icon
                onClicked: { root.hint = ""; root.cc.go(modelData.act) }
                HoverHandler {
                    onHoveredChanged: {
                        if (hovered) root.hint = way.modelData.name
                        else if (root.hint === way.modelData.name) root.hint = ""
                    }
                }
            }
        }
    }
}
