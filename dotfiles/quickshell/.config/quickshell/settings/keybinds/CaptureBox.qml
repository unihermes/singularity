// A field's stand-in while keys are recorded: the held modifiers, or the prompt
import QtQuick
import "../../services"
import "../../controls"

ControlBox {
    id: box

    // KeybindsBody, which holds what is being edited or recorded
    required property var body
    property string prompt
    sunken: true
    ground: Theme.base
    edge: Theme.strokeFocus

    BindLabel {
        anchors.fill: parent
        anchors.leftMargin: Theme.spaceL
        verticalAlignment: Text.AlignVCenter
        color: box.body.captureMods !== "" ? Theme.textStrong : Theme.subtext
        text: box.body.captureMods !== "" ? box.body.captureMods + " + …" : box.prompt
    }
}
