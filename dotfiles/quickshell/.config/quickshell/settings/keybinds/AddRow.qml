// "Add a bind…": the last row of a group, or of an empty lookup
import QtQuick
import "../../controls"

Column {
    id: add

    // KeybindsBody, which holds what is being edited or recorded
    required property var body
    property string slot: ""
    property string section: ""
    property string keys: ""
    property string label: "Add a bind…"
    width: parent ? parent.width : 0

    FlyoutRow {
        leadingIcon: "󰐕"
        label: add.label
        highlighted: add.body.editSlot === add.slot
        trailing: add.body.editSlot === add.slot ? "󰅀" : "󰅂"
        enabled: add.body.model !== null && !add.body.busy
        onActivated: add.body.openAdd(add.slot, add.section, add.keys)
    }
    Loader {
        width: parent.width
        active: add.body.editSlot === add.slot
        visible: active
        sourceComponent: Component { BindEditor { body: add.body } }
    }
}
