// The style's own touches as a line of chips, lit while on: its options
// that arrange the bar (`bar`, on the Bar tab), else the ones that change
// how it draws, then the finishes any style can take. One that would do
// nothing as things are set isn't shown (Settings.unused).

import QtQuick
import "../../services/Styles.js" as Styles
import "../../services"
import "../../flyouts"

Flow {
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

    visible: options.length > 0
    width: parent ? parent.width : 0
    spacing: Theme.spaceS

    Repeater {
        model: chips.options

        FlyoutChip {
            required property var modelData
            readonly property bool on: modelData.key ? Settings[modelData.key] : Theme.opt(modelData.id)
            text: modelData.label
            icon: on ? "󰄬" : ""
            selected: on
            onClicked: {
                if (modelData.key) Settings.set(modelData.key, !on)
                else Settings.setStyleOption(modelData.id, !on)
            }
        }
    }
}
