// The Control Centre's Power page (not Glass or Ubuntu): the battery, the
// actions as one-line boxes, the power profile at the foot.
import QtQuick
import "../services"
import "../controls"

Column {
    id: root
    required property var cc
    width: parent.width

    FlyoutRow {
        visible: Battery.present
        label: "Battery"
        trailing: Battery.percent + "%"
        enabled: false
    }

    Repeater {
        model: root.cc.powerActions

        Column {
            id: powerItem
            required property var modelData
            width: parent.width
            bottomPadding: Theme.spaceS

            PowerRow {
                icon: powerItem.modelData.icon
                label: powerItem.modelData.label
                caption: root.cc.shortDetail[powerItem.modelData.act] || powerItem.modelData.detail || ""
                confirmText: root.cc.confirmed.indexOf(powerItem.modelData.act) !== -1 ? "Click again" : ""
                // Reboot's boot targets
                buttons: powerItem.modelData.act === "reboot" ? Session.rebootTargets : []
                onActivated: root.cc.run(powerItem.modelData.act)
                onPicked: act => root.cc.run("into:" + act)
            }
        }
    }

    FlyoutSegmented {
        visible: PpdProfile.profile !== ""
        model: PpdProfile.choices
        current: PpdProfile.profile
        onPicked: v => PpdProfile.set(v)
    }
}
