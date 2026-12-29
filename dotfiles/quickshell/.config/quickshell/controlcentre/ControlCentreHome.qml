// Dashboard home (Pane beside its navigation, Solid under the tabs): the two
// levels, the switches, what's playing and the screen tools.
import QtQuick
import "../services"
import "../controls"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing

    LevelRow {
        icon: root.cc.levels.volumeIcon
        warn: Audio.muted
        value: Audio.percent
        valueText: Audio.muted ? "Muted" : Audio.percent + "%"
        onIconClicked: Audio.toggleMute()
        onMoved: v => Audio.setVolume(v)
    }
    LevelRow {
        visible: root.cc.levels.dimmable
        icon: "󰃠"
        value: root.cc.levels.brightness
        onIconClicked: root.cc.page = "display"
        onMoved: v => root.cc.levels.setBrightness(v)
    }
    FlyoutDivider {}
    CcSwitchList { cc: root.cc; from: 0; to: 3 }
    FlyoutDivider {}
    CcSwitchList { cc: root.cc; from: 3; to: 6 }
    FlyoutDivider {}
    CcMedia { cc: root.cc }
    FlyoutChipLine {
        onPicked: act => root.cc.run(act)
        chips: root.cc.toolActions
            // the foot under the tabs has Screenshot
            .filter(t => ["colourpick", "copytext", "record"].indexOf(t.act) >= 0 || (t.act === "screenshot" && !root.cc.tabbed))
            .map(t => ({ icon: t.icon, text: { screenshot: "Capture", colourpick: "Colour", copytext: "Text", record: Recorder.recording ? "Stop" : "Record" }[t.act], act: t.act }))
    }
}
