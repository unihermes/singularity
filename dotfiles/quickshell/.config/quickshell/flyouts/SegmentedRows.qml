// FlyoutSegmented over several lines, `perRow` choices to each, for more
// choices than one strip has room for.
import QtQuick
import "../services"

Column {
    id: root
    property var model: []
    property var current
    property int perRow: model.length
    signal picked(var value)

    spacing: Theme.spaceXs

    Repeater {
        model: Math.ceil(root.model.length / Math.max(1, root.perRow))
        FlyoutSegmented {
            required property int index
            model: root.model.slice(index * root.perRow, (index + 1) * root.perRow)
            current: root.current
            onPicked: v => root.picked(v)
        }
    }
}
