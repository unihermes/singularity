// Strip home (Channel): a wide panel in three columns, the switches on the
// left, the two levels upright between, now playing, battery and the
// account on the right, and the ways out along the foot.
import Quickshell
import QtQuick
import QtQuick.Layouts
import "../services"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing
    readonly property string output: cc.scope.modelData.name
    readonly property bool ddc: DdcBrightness.answered.indexOf(output) >= 0

    Timer {
        id: ddcRead
        interval: Theme.durMedium + 100
        onTriggered: if (DdcBrightness.has(root.output)) DdcBrightness.refresh()
    }
    Connections {
        target: root.cc
        function onOpenChanged() { if (root.cc.open) ddcRead.restart(); else ddcRead.stop() }
    }
    CcSwitches { id: sw; cc: root.cc }

    RowLayout {
        width: parent.width
        spacing: Theme.spaceL

        Column {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: Theme.flyoutSpacing
            FlyoutHeading { text: "CONNECT" }
            Repeater {
                model: sw.list.slice(0, 3)
                ControlRow {
                    required property var modelData
                    visible: modelData.usable
                    icon: modelData.icon
                    title: modelData.title
                    caption: modelData.caption
                    checked: modelData.on
                    split: modelData.key !== "air"
                    onClicked: modelData.toggle()
                    onMoreClicked: root.cc.page = modelData.page
                }
            }
            FlyoutHeading { text: "SESSION" }
            Repeater {
                model: sw.list.slice(3)
                ControlRow {
                    required property var modelData
                    icon: modelData.icon
                    title: modelData.title
                    caption: modelData.caption
                    checked: modelData.on
                    usable: modelData.usable
                    split: modelData.page !== ""
                    onClicked: modelData.toggle()
                    onMoreClicked: root.cc.page = modelData.page
                }
            }
        }

        Rectangle { Layout.fillHeight: true; Layout.preferredWidth: Theme.borderWidth; color: Theme.sectionLine }

        Column {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: Theme.fs(54) * 2 + Theme.spaceM
            spacing: Theme.flyoutSpacing
            FlyoutHeading { text: "LEVELS" }
            Row {
                spacing: Theme.spaceM
                VerticalLevel {
                    icon: Audio.muted ? "󰖁" : "󰕾"
                    warn: Audio.muted
                    value: Audio.percent
                    onIconClicked: Audio.toggleMute()
                    onMoved: v => Audio.setVolume(v)
                }
                VerticalLevel {
                    visible: root.ddc || Brightness.available
                    icon: "󰃠"
                    value: root.ddc ? DdcBrightness.level(root.output) : Brightness.level
                    onIconClicked: root.cc.page = "display"
                    onMoved: v => root.ddc ? DdcBrightness.set(root.output, v) : Brightness.set(v)
                }
            }
        }

        Rectangle { Layout.fillHeight: true; Layout.preferredWidth: Theme.borderWidth; color: Theme.sectionLine }

        Column {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: Theme.flyoutSpacing
            FlyoutHeading { text: "NOW" }
            CcMedia { cc: root.cc }
            HeadCard {
                visible: Battery.present
                glyph: "󰁹"
                title: Battery.percent + "%"
                lines: [Battery.percent <= 15 ? "Low" : "Battery"]
            }
            HeadCard {
                glyph: "󰣇"
                title: Quickshell.env("USER") + "@" + root.cc.hostName
                lines: ["up " + root.cc.uptime]
            }
        }
    }

    FlyoutChipLine {
        onPicked: act => root.cc.go(act)
        chips: [
            { icon: "󰀻", text: "", act: "apps" },
            { icon: "󰹑", text: "", act: "screenshot" },
            { icon: "󰏘", text: "", act: "page:appearance" },
            { icon: "󰕮", text: "", act: "page:widgets" },
            { icon: "󰒓", text: "", act: "settings" },
            { icon: "󰌾", text: "", act: "lock" },
            { icon: "󰐥", text: "", act: "page:power" },
        ]
    }
}
