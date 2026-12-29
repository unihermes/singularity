// Takes the keys while recording: held modifiers show in captureMods,
// Escape alone cancels, and the first other key gives the combination
import QtQuick
import "KeyNames.js" as KeyNames

Item {
    id: sink

    // KeybindsBody, which holds what is being edited or recorded
    required property var body
    property bool active
    signal chord(string keys)
    signal cancelled()
    Keys.onPressed: event => {
        event.accepted = true
        var mods = event.modifiers
        if (KeyNames.MODIFIERS.indexOf(event.key) >= 0) {
            sink.body.captureMods = KeyNames.mods(mods)
            return
        }
        if (event.key === Qt.Key_Escape && !(mods & ~Qt.KeypadModifier)) {
            cancelled()
            return
        }
        var name = KeyNames.name(event.key)
        if (name === "") return
        var m = KeyNames.mods(mods)
        chord(m !== "" ? m + " + " + name : name)
    }
    Keys.onReleased: event => {
        event.accepted = true
        if (active) sink.body.captureMods = KeyNames.mods(event.modifiers)
    }
}
