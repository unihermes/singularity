
import Quickshell
import QtQuick
import "../../services"
import ".."
import "../../controls"

FlyoutSegmented {
    id: ch
    // the Appearance page this sits on, found by walking up
    readonly property Item page: {
        for (var p = parent; p; p = p.parent)
            if (p.isSettingsPage === true) return p
        return null
    }

    property string key: ""
    Component.onCompleted: page.markField(this, key)

    anchors.right: parent.right
    fill: false
    model: Settings.choices[key] || []
    labelFor: v => page.label(v, key)
    current: Settings[key]
    onPicked: v => {
        page.holdInPlace(ch)
        Settings.set(key, v)
    }
}
