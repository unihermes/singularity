// A whole number from looks.lua as a slider, written when the drag ends

import Quickshell
import QtQuick
import "../../services"
import "../../flyouts"
import ".."

SettingsField {
    id: hi
    readonly property Item page: hostPage

    property var path: []
    property string key: ""
    previewKey: "windows"
    property int min: 0
    property int max: 20
    property string suffix: "px"
    // the hint when the value is editable
    property string note: ""
    readonly property var field: page.hyprField(path, key)
    // gaps can be a "top,right,bottom,left" string; that stays hand-edited
    readonly property bool live: field.editable && typeof field.value === "number"

    hint: !field.editable ? "Not a plain value in looks.lua"
        : !live ? "Set per side in looks.lua (" + field.value + ")" : note

    SlideControl {
        anchors.left: parent.left
        anchors.right: parent.right
        enabled: hi.live
        value: hi.live ? hi.field.value : 0
        minimum: hi.min
        maximum: hi.max
        suffix: hi.suffix === "" ? "" : " " + hi.suffix
        onCommitted: v => page.setHypr(hi.path, hi.key, v, hi.label + " " + v + hi.suffix)
    }
}
