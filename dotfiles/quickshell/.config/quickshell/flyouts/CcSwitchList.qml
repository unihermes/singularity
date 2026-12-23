// Some of the Control Centre's switches (CcSwitches' entries `from` up to
// `to`) as rows with the style's switch.
import QtQuick
import "../services"

Column {
    id: root
    required property var cc
    property int from: 0
    property int to: 6
    width: parent ? parent.width : 0
    spacing: Theme.flyoutSpacing
    Repeater {
        model: root.cc.switches.list.slice(root.from, root.to)
        ControlRow {
            required property var modelData
            visible: modelData.usable
            icon: modelData.icon
            title: modelData.title
            caption: modelData.caption
            checked: modelData.on
            onClicked: modelData.toggle()
        }
    }
}
