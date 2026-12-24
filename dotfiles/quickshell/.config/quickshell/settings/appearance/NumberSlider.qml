// A Settings integer as a slider, moved by `step`, clamped by
// Settings.limits and written when the drag ends.

import QtQuick
import "../../services"
import ".."

SettingsField {
    id: st

    property string key: ""
    property int step: 1
    property string suffix: ""
    defaultKey: key

    SlideControl {
        anchors.left: parent.left
        anchors.right: parent.right
        // guarded: these can evaluate before `key` is assigned
        value: Settings[st.key] || 0
        minimum: (Settings.limits[st.key] || { min: 0 }).min
        maximum: (Settings.limits[st.key] || { max: 0 }).max
        step: st.step
        suffix: st.suffix
        onCommitted: v => Settings.set(st.key, v)
    }
}
