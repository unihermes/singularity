// Strip home (Channel): the switches beside the two levels, which stand
// upright as a mixer's do, then what's playing. The pages are tabs over it
// (CcTabs), the ways out under it (CcFoot).
import QtQuick
import "../services"
import "../controls"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing

    Row {
        width: parent.width
        spacing: Theme.spaceL
        Column {
            id: switches
            width: parent.width - levels.width - Theme.borderWidth - parent.spacing * 2
            spacing: Theme.flyoutSpacing
            CcSwitchList { cc: root.cc; from: 0; to: 3 }
            FlyoutDivider {}
            CcSwitchList { cc: root.cc; from: 3; to: 6 }
        }
        Rectangle { width: Theme.borderWidth; height: switches.height; color: Theme.stroke }
        Row {
            id: levels
            spacing: Theme.spaceS
            VerticalLevel {
                height: switches.height
                icon: root.cc.levels.volumeIcon
                warn: Audio.muted
                value: Audio.percent
                onIconClicked: Audio.toggleMute()
                onMoved: v => Audio.setVolume(v)
            }
            VerticalLevel {
                visible: root.cc.levels.dimmable
                height: switches.height
                icon: "󰃠"
                value: root.cc.levels.brightness
                onIconClicked: root.cc.page = "display"
                onMoved: v => root.cc.levels.setBrightness(v)
            }
        }
    }
    FlyoutDivider { visible: media.playing }
    CcMedia { id: media; cc: root.cc; framed: false }
}
