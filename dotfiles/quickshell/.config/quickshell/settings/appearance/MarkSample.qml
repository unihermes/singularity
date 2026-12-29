// A heading mark's name as a heading wearing that mark, for the Mark
// dropdown (SettingsDropdown.labelItem): the value is the Loader's.
import QtQuick
import "../../services"
import "../../controls"

Item {
    id: root
    readonly property string mark: parent && parent.value !== undefined ? parent.value : ""
    property var names: ({})
    readonly property string shape: mark.indexOf("shape-") === 0 ? mark.slice(6) : "text"
    implicitHeight: name.implicitHeight

    Text {
        id: lead
        anchors.verticalCenter: parent.verticalCenter
        text: root.shape === "brackets" ? "[" : root.shape === "text" ? root.mark : ""
        color: Theme.headingMarkColor
        font: name.font
    }
    AccentBar { visible: root.shape === "bar"; label: name }
    // the rule tab: the rule up to the name, its two sides, and on after it
    Repeater {
        model: root.shape === "tab" ? [
            { x: 0, w: Theme.spaceL, h: Theme.borderWidth },
            { x: Theme.spaceL, w: Theme.borderWidth, h: name.font.pixelSize },
            { x: name.x + name.width + Theme.spaceM, w: Theme.borderWidth, h: name.font.pixelSize },
            { x: name.x + name.width + Theme.spaceM, w: Theme.spaceXl, h: Theme.borderWidth },
        ] : []
        Rectangle {
            required property var modelData
            anchors.verticalCenter: parent.verticalCenter
            x: modelData.x; width: modelData.w; height: modelData.h
            color: Theme.subtext
        }
    }
    Rectangle {
        visible: root.shape === "tag"
        anchors.fill: name
        anchors.leftMargin: -Theme.spaceS
        anchors.rightMargin: -Theme.spaceS
        radius: Theme.radiusInner
        color: Theme.accent
    }
    Text {
        id: name
        anchors.verticalCenter: parent.verticalCenter
        x: root.shape === "bar" ? Theme.spaceL
            : root.shape === "tab" ? Theme.spaceL + Theme.spaceM
            : root.shape === "tag" ? Theme.spaceS
            : lead.text !== "" ? lead.width + Theme.spaceM : 0
        text: root.names[root.mark] || "Custom"
        color: root.shape === "tag" ? Theme.textOnAccent : Theme.textStrong
        font.family: Theme.fontHeading
        font.pixelSize: Theme.fontBody
    }
    Text {
        visible: root.shape === "brackets"
        anchors.verticalCenter: parent.verticalCenter
        x: name.x + name.width + Theme.spaceM
        text: "]"
        color: Theme.headingMarkColor
        font: name.font
    }
}
