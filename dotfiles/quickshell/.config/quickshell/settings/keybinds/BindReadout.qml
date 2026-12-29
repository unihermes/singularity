// What a bind that can't be edited here runs, and why not
import QtQuick
import "../../services"
import "../../controls"
import ".."

SettingsIndent {
    id: ro

    // KeybindsBody, which holds what is being edited or recorded
    required property var body
    // set by the Loader's component; undefined for the moment between
    // the readout being built and the row arriving, or the row going
    property var row: null

    SettingsField {
        labelWidth: Theme.fit(170)
        label: "Does"
        hint: ro.row ? ro.row.reason : ""
        searchable: false

        BindLabel {
            anchors.left: parent.left
            anchors.right: parent.right
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            maximumLineCount: 4
            color: Theme.text
            font.pixelSize: Theme.fontSmall
            text: ro.row ? ro.row.cmdSrc : ""
        }
    }
    Item {
        width: parent.width
        height: Theme.rowHeightTall

        FlyoutChip {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Open at line " + (ro.row ? ro.row.line : "")
            icon: "󰏌"
            onClicked: if (ro.row) ro.body.openConf(ro.row.line)
        }
    }
}
