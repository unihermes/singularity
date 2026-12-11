// Ubuntu's Power page: the battery, the power profile, then the session
// actions as pills; the ones that end the session take a second click, and
// Reboot opens its boot targets below it.

import QtQuick
import "../services"

Column {
    id: root
    required property var cc
    property string armed: ""

    width: parent.width
    spacing: Theme.spaceS

    onVisibleChanged: if (!visible) { armed = ""; cc.expanded = "" }
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }

    QuickRow {
        visible: Battery.present
        icon: Battery.discharging ? "󰁹" : "󰂄"
        label: "Battery"
        trailing: Battery.percent + "%"
    }

    Row {
        visible: PpdProfile.profile !== ""
        width: parent.width
        spacing: Theme.spaceS
        Repeater {
            model: PpdProfile.choices
            QuickRow {
                required property var modelData
                width: (parent.width - parent.spacing * (PpdProfile.choices.length - 1)) / PpdProfile.choices.length
                label: modelData.text
                lit: modelData.value === PpdProfile.profile
                onClicked: PpdProfile.set(modelData.value)
            }
        }
    }

    QuickCard {
        Repeater {
            model: root.cc.powerActions
            Column {
                id: item
                required property var modelData
                readonly property bool confirm: root.cc.confirmed.indexOf(modelData.act) !== -1
                readonly property bool hasTargets: modelData.act === "reboot" && Session.rebootTargets.length > 0
                width: parent.width
                spacing: 0

                QuickRow {
                    flat: true
                    icon: item.modelData.icon
                    label: item.modelData.label
                    caption: root.armed === item.modelData.act ? "Click again"
                        : root.cc.shortDetail[item.modelData.act] || item.modelData.detail || ""
                    danger: root.armed === item.modelData.act
                    onClicked: {
                        if (item.confirm && root.armed !== item.modelData.act) {
                            root.armed = item.modelData.act
                            disarm.restart()
                            return
                        }
                        root.armed = ""
                        root.cc.run(item.modelData.act)
                    }
                }
                QuickRow {
                    flat: true
                    visible: item.hasTargets
                    icon: "󰜉"
                    label: "Reboot into…"
                    trailing: root.cc.expanded === "reboot" ? "󰅃" : "󰅀"
                    onClicked: root.cc.expand("reboot")
                }
                Repeater {
                    model: item.hasTargets && root.cc.expanded === "reboot" ? Session.rebootTargets : []
                    QuickRow {
                    flat: true
                        required property var modelData
                        x: Theme.spaceL
                        width: parent.width - Theme.spaceL
                        icon: modelData.icon
                        label: modelData.label
                        onClicked: root.cc.run("into:" + modelData.act)
                    }
                }
            }
        }
    }
}
