// Console home (Terminal): the levels, the switches and what's playing, under
// headings. The pages are tabs over it (CcTabs), the ways out under it (CcFoot).
import QtQuick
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

    FlyoutHeading { text: "LEVELS" }
    SegLevel {
        label: "VOL"
        value: Audio.percent
        warn: Audio.muted
        onMoved: v => Audio.setVolume(v)
    }
    SegLevel {
        visible: root.ddc || Brightness.available
        label: "LUX"
        value: root.ddc ? DdcBrightness.level(root.output) : Brightness.level
        onMoved: v => root.ddc ? DdcBrightness.set(root.output, v) : Brightness.set(v)
    }
    FlyoutHeading { text: "RADIOS" }
    Repeater {
        model: sw.list.slice(0, 3)
        CcSwitchRow { required property var modelData; entry: modelData; visible: modelData.usable }
    }
    FlyoutHeading { text: "SESSION" }
    Repeater {
        model: sw.list.slice(3)
        CcSwitchRow { required property var modelData; entry: modelData; visible: modelData.usable }
    }

    FlyoutHeading { visible: media.playing; text: "NOW PLAYING" }
    CcMedia { id: media; cc: root.cc; framed: false }
}
