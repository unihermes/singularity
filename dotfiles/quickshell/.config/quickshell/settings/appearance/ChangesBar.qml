// The bar at the foot of the Appearance page while anything differs: how
// many settings differ from the defaults (the style's default for the
// style's settings, the look as designed for its colours), with Save as
// default (the style's settings only) and Reset beside it. Review opens the
// list of changes above it, each with a way to its field and a way back, and
// Factory reset at its end.

import Quickshell
import QtQuick
import "../../services"
import ".."
import "../../controls"

Column {
    id: cb
    // the Appearance page this sits on, found by walking up
    readonly property Item page: {
        for (var p = parent; p; p = p.parent)
            if (p.isSettingsPage === true) return p
        return null
    }
    property bool open: false
    readonly property string styleName: page.label(Settings.style, "style")
    readonly property string baseName: styleName + "'s default and " + page.label(Settings.look) + "'s colours"

    width: parent ? parent.width : 0
    spacing: Theme.spaceS

    // the changes, scrolling on their own past a handful
    ControlBox {
        visible: cb.open
        width: parent.width
        height: Math.min(changes.implicitHeight, Theme.fit(230)) + Theme.spaceS * 2
        radius: Theme.sectionRadius
        ground: Theme.surface
        edge: Theme.strokeHover

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: Theme.spaceS
            anchors.leftMargin: Theme.spaceL
            anchors.rightMargin: Theme.spaceL
            contentHeight: changes.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: changes
                width: flick.width

                Text {
                    visible: Settings.isDefault
                    width: parent.width
                    topPadding: Theme.spaceS
                    bottomPadding: Theme.spaceS
                    wrapMode: Text.WordWrap
                    text: "No changes"
                    color: Theme.subtext
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontSmall
                }

                Repeater {
                    model: Settings.diffs

                    SettingsField {
                        id: change
                        required property string modelData
                        // shares its label with the field it stands for
                        searchable: false
                        // listed even while its own row hides
                        visible: true
                        label: cb.page.keyLabels[modelData] || modelData
                        hint: cb.page.valueText(modelData, Settings.defaults[modelData])
                            + "  →  " + cb.page.valueText(modelData, Settings[modelData])

                        Row {
                            anchors.right: parent.right
                            spacing: Theme.spaceS
                            FlyoutChip {
                                visible: !Settings.unused[change.modelData]
                                text: "Show"
                                onClicked: cb.page.showSetting(change.label)
                            }
                            FlyoutChip {
                                text: "Undo"
                                onClicked: Settings.resetKey(change.modelData)
                            }
                        }
                    }
                }

                SettingsField {
                    visible: !Settings.isDefault
                    searchable: false
                    label: "Undo all"
                    hint: "Put every change back to " + cb.baseName

                    FlyoutChip {
                        anchors.right: parent.right
                        text: "Undo all"
                        confirmText: "Undo " + Settings.diffs.length + "?"
                        onClicked: Settings.reset()
                    }
                }

                SettingsField {
                    label: "Factory reset"
                    hint: Settings.hasUserDefault ? "Forget " + cb.styleName + "'s saved default and go back to its stock"
                        : "No saved default for " + cb.styleName + " — its stock is the default"

                    FlyoutChip {
                        anchors.right: parent.right
                        text: "Forget"
                        confirmText: "Forget it?"
                        enabled: Settings.hasUserDefault
                        onClicked: {
                            Settings.factoryReset()
                            cb.page.say(cb.styleName + "'s saved default cleared, back to stock", false)
                        }
                    }
                }
            }
        }
    }

    ControlBox {
        width: parent.width
        height: Theme.rowHeightTall + Theme.spaceL
        radius: Theme.sectionRadius
        ground: Theme.surface
        edge: Theme.strokeFocus

        Row {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceM

            Rectangle {
                visible: !Settings.isDefault
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.fs(8)
                height: width
                radius: Theme.pill(width)
                color: Theme.accent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Settings.isDefault ? (Settings.hasUserDefault ? "As you saved " + cb.styleName + "'s default" : cb.styleName + " as stock")
                    : Settings.diffs.length + " changed from " + cb.baseName
                color: Settings.isDefault ? Theme.subtext : Theme.textStrong
                font.family: Theme.textFont(QsWindow.window)
                font.pixelSize: Theme.fontSmall
                font.weight: Theme.bodyWeight(QsWindow.window)
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceS
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceS

            FlyoutChip {
                text: cb.open ? "Review  󰅀" : "Review  󰅃"
                selected: cb.open
                onClicked: cb.open = !cb.open
            }
            // two clicks: overwriting the style's old default can't be undone
            FlyoutChip {
                text: "Save as default"
                confirmText: "Replace " + cb.styleName + "'s?"
                enabled: Settings.styleChanged
                onClicked: {
                    Settings.saveAsDefault()
                    page.say("Saved as " + cb.styleName + "'s default; colours stay the look's", false)
                }
            }
            FlyoutChip {
                text: "Reset"
                confirmText: "Reset?"
                enabled: !Settings.isDefault
                onClicked: {
                    Settings.reset()
                    page.say("Back to " + cb.baseName, false)
                }
            }
        }
    }
}
