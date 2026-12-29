// Console home (Terminal): the levels, the switches and what's playing,
// parted by hairlines. The pages are tabs over it (CcTabs), the ways out under it (CcFoot).
import QtQuick
import "../services"
import "../controls"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing

    SegLevel {
        label: "VOL"
        value: Audio.percent
        warn: Audio.muted
        onMoved: v => Audio.setVolume(v)
    }
    SegLevel {
        visible: root.cc.levels.dimmable
        label: "LUX"
        value: root.cc.levels.brightness
        onMoved: v => root.cc.levels.setBrightness(v)
    }
    FlyoutDivider {}
    Repeater {
        model: root.cc.switches.list.slice(0, 3)
        CcSwitchRow { required property var modelData; entry: modelData; visible: modelData.usable }
    }
    FlyoutDivider {}
    Repeater {
        model: root.cc.switches.list.slice(3)
        CcSwitchRow { required property var modelData; entry: modelData; visible: modelData.usable }
    }

    FlyoutDivider { visible: media.playing }
    CcMedia { id: media; cc: root.cc; framed: false }
}
