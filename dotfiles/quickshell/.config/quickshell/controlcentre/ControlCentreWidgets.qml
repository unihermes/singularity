// The Control Centre's Bar Widgets page (the end of the Look page under the
// tabs): every module as an icon in strips, dim while hidden.
import QtQuick
import "../services"
import "../controls"
import "../services/Styles.js" as Styles

GlassPage {
    id: root
    required property var cc
    Component.onDestruction: cc.widgetHover = ""

    Column {
        width: parent.width
        spacing: Theme.flyoutSpacing
        readonly property bool isSectionGroup: true
        readonly property bool sectioned: root.cc.framedRuns

        // a style's bar layout keeps an arrangement of its own; under the tabs,
        // with no page heading, the module under the pointer is named here
        CcTitle {
            readonly property string layout: ({ menubar: "Menu bar", topbar: "Top bar", order: Styles.get(Settings.style).name }[Settings.layoutKind] || "Taskbar") + " layout"
            label: root.cc.tabbed ? "Bar widgets" : Settings.taskbarLayoutOn ? layout : "On the bar"
            value: arrange.hot ? "Arrange"
                : reset.hot ? "Reset"
                : root.cc.tabbed && root.cc.widgetHover !== "" ? (Settings.widgetMeta[root.cc.widgetHover] || { label: "" }).label
                : ""
            FlyoutChip {
                id: arrange
                glyph: true
                transparent: true
                text: "󰏫"
                onClicked: root.cc.scope.editBar()
            }
            FlyoutChip {
                id: reset
                glyph: true
                transparent: true
                text: "󰕌"
                confirmText: "Reset?"
                enabled: !Settings.widgetsDefault
                onClicked: Settings.resetWidgets()
            }
        }

        Repeater {
            model: Settings.widgetSections

            Column {
                id: zone
                required property string modelData
                readonly property var keys: Settings.widgetLayout()[modelData]
                visible: keys.length > 0
                width: parent.width
                spacing: Theme.spaceS

                FlyoutHeading {
                    visible: !root.cc.tabbed
                    text: zone.modelData === "centre" ? "CENTRE" : zone.modelData.toUpperCase()
                    hints: [zone.keys.filter(k => Settings.widgetVisible(k)).length + " of " + zone.keys.length]
                }
                ModuleStrip {
                    keys: zone.keys
                    onHoveredChanged: root.cc.widgetHover = hovered
                }
            }
        }
    }
}
