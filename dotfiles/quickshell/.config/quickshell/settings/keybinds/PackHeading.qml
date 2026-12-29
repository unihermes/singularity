// The presets' heading: the name, the rule, a note, and one chip.
import QtQuick
import "../../services"
import "../../controls"

Item {
    id: head
    property string text: ""
    property string note: ""
    property string allText: "All"
    signal allClicked()

    width: parent ? parent.width : 0
    height: Theme.rowHeightTall

    FlyoutHeading {
        anchors.left: parent.left
        anchors.right: noteLabel.left
        anchors.rightMargin: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: head.text
    }

    BindLabel {
        id: noteLabel
        anchors.right: allChip.left
        anchors.rightMargin: Theme.spaceM
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.subtext
        font.pixelSize: Theme.fontSmall
        text: head.note
    }

    FlyoutChip {
        id: allChip
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: head.allText
        onClicked: head.allClicked()
    }
}
