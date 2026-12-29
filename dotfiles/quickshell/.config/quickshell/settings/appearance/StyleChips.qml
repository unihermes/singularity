// The style's own touches as chips at a row's end, lit while on: its options
// that arrange the bar (`bar`, on the Bar tab), else the ones that change
// how it draws, then the finishes any style can take. One that would do
// nothing as things are set isn't shown (Settings.unused). More than four
// share out over even lines, so none is left alone on the last; just one is
// a switch, its name for the row's hint (`only`).

import QtQuick
import "../../services/Styles.js" as Styles
import "../../services"
import "../../controls"

Column {
    id: chips
    property bool bar: false
    readonly property var shared: [
        { key: "shadows", label: "Shadows" },
        { key: "gradient", label: "Shaded grounds" },
        { key: "heavyLines", label: "Heavy lines" },
        { key: "plain", label: "Plain" },
    ]
    readonly property var options: {
        var own = Styles.get(Settings.style).options
        var all = bar ? own.filter(o => o.bar)
            : own.filter(o => !o.bar).concat(shared.filter(o => !own.some(x => x.key === o.key)))
        return all.filter(o => !Settings.unused[o.key || o.id])
    }
    readonly property var only: options.length === 1 ? options[0] : null
    function isOn(o) { return o.key ? Settings[o.key] : Theme.opt(o.id) }
    function flip(o) {
        if (o.key) Settings.set(o.key, !isOn(o))
        else Settings.setStyleOption(o.id, !isOn(o))
    }
    readonly property var lines: {
        if (only) return []
        var n = Math.ceil(options.length / 4), out = []
        for (var i = 0, at = 0; i < n; i++) {
            var take = Math.ceil((options.length - at) / (n - i))
            out.push(options.slice(at, at + take))
            at += take
        }
        return out
    }

    anchors.right: parent ? parent.right : undefined
    spacing: Theme.spaceS

    Switch {
        visible: chips.only !== null
        anchors.right: parent.right
        checked: chips.only !== null && chips.isOn(chips.only)
        onToggled: chips.flip(chips.only)
    }

    Repeater {
        model: chips.lines

        Row {
            id: line
            required property var modelData
            anchors.right: parent ? parent.right : undefined
            spacing: Theme.spaceS

            Repeater {
                model: line.modelData

                FlyoutChip {
                    required property var modelData
                    text: modelData.label
                    selected: chips.isOn(modelData)
                    onClicked: chips.flip(modelData)
                }
            }
        }
    }
}
