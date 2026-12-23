// The Control Centre's Bar Widgets page (the end of the Look page under the
// tabs): every module as a square, dim while hidden.
import QtQuick
import "../services"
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
        FlyoutRow {
            visible: Settings.taskbarLayoutOn || root.cc.tabbed
            label: root.cc.tabbed && root.cc.widgetHover !== "" ? (Settings.widgetMeta[root.cc.widgetHover] || { label: "" }).label
                : !Settings.taskbarLayoutOn ? "Bar widgets"
                : "Editing the " + ({ menubar: "Menu bar", topbar: "Top bar", order: Styles.get(Settings.style).name }[Settings.layoutKind] || "Taskbar") + " layout"
            enabled: false
        }

        Repeater {
            model: Settings.widgetSections

            Column {
                id: zone
                required property string modelData
                required property int index
                readonly property var keys: Settings.widgetLayout()[modelData]
                visible: keys.length > 0
                width: parent.width
                spacing: Theme.spaceS

                FlyoutDivider { visible: root.cc.tabbed && zone.index > 0 }
                FlyoutHeading {
                    visible: !root.cc.tabbed
                    text: zone.modelData === "centre" ? "CENTRE" : zone.modelData.toUpperCase()
                    hints: [zone.keys.filter(k => Settings.widgetVisible(k)).length + " of " + zone.keys.length]
                }

                Flow {
                    id: mods
                    width: parent.width
                    spacing: Theme.spaceXs
                    // whole pixels, or rounding pushes the seventh to the next line
                    readonly property real cell: Math.floor((width - spacing * 6) / 7)

                    Repeater {
                        model: zone.keys

                        FlyoutChip {
                            required property string modelData
                            readonly property bool shown: Settings.widgetVisible(modelData)
                            width: mods.cell
                            height: mods.cell
                            glyph: true
                            text: (Settings.widgetMeta[modelData] || { icon: "" }).icon
                            opacity: shown ? 1 : 0.4
                            onHotChanged: {
                                if (hot) root.cc.widgetHover = modelData
                                else if (root.cc.widgetHover === modelData) root.cc.widgetHover = ""
                            }
                            onClicked: Settings.setWidgetVisible(modelData, !shown)
                        }
                    }
                }
            }
        }

        FlyoutDivider {}

        Row {
            id: widgetChips
            width: parent.width
            spacing: Theme.spaceS

            FlyoutChip {
                width: (widgetChips.width - widgetChips.spacing) / 2
                icon: "󰏫"
                text: root.cc.tabbed ? "Arrange" : "Arrange on the bar"
                onClicked: root.cc.scope.editBar()
            }
            FlyoutChip {
                width: (widgetChips.width - widgetChips.spacing) / 2
                icon: "󰕌"
                text: "Reset"
                confirmText: "Reset?"
                enabled: !Settings.widgetsDefault
                onClicked: Settings.resetWidgets()
            }
        }
    }
}
