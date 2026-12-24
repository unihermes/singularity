// A 0-1 value from looks.lua as a percentage slider, written when the drag ends

import Quickshell
import QtQuick
import "../../services"
import "../../flyouts"
import ".."

SettingsField {
    id: hp
    readonly property Item page: hostPage

    property var path: []
    property string key: ""
    previewKey: "windows"
    property int min: 50
    readonly property var field: page.hyprField(path, key)
    readonly property bool live: field.editable && typeof field.value === "number"
    readonly property int pct: live ? Math.round(field.value * 100) : 100

    hint: live ? "" : "Not a plain value in looks.lua"

    SlideControl {
        anchors.left: parent.left
        anchors.right: parent.right
        enabled: hp.live
        value: hp.pct
        minimum: hp.min
        maximum: 100
        step: 5
        suffix: "%"
        onCommitted: v => page.setHypr(hp.path, hp.key, v / 100, hp.label + " " + v + "%")
    }
}
