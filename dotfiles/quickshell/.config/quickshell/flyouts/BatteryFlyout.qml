// The level large with the time left and the draw beside it, the last 24 hours
// as one rounded bar per hour, then the power profile as one strip and readout
// rows (draw, energy, health).

import Quickshell.Services.UPower
import QtQuick
import Quickshell
import "../services"
import "../controls"
import "../services/Format.js" as Format

FlyoutPanel {
    id: batteryFlyout
    flyout: "battery"
    menuWidth: Theme.flyoutMenuWidth
    // last module in the bar -- run it into the right corner
    edgeMargin: 0

    readonly property int chargeState: Battery.present ? Battery.device.state : UPowerDeviceState.Unknown

    // the state in the Power page's words, and the time UPower gives for it
    readonly property string stateWords: chargeState === UPowerDeviceState.Charging ? "Charging"
        : chargeState === UPowerDeviceState.Discharging ? "On battery"
        : chargeState === UPowerDeviceState.FullyCharged ? "Full"
        : Battery.pluggedIn ? "Plugged in, not charging" : "Not charging"
    readonly property string timeWords: {
        var d = Battery.device
        if (chargeState === UPowerDeviceState.Discharging && d.timeToEmpty > 0)
            return Format.duration(d.timeToEmpty) + " left"
        if (chargeState === UPowerDeviceState.Charging && d.timeToFull > 0)
            return Format.duration(d.timeToFull) + " to full"
        return ""
    }

    FlyoutHeading {
        text: "BATTERY"
        settingsIcon: true
        onSettingsClicked: scope.openSettings("power")
    }

    Item {
        width: parent.width
        implicitHeight: Math.max(level.implicitHeight, side.implicitHeight)

        Text {
            id: level
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Battery.present ? Battery.percent + "%" : "—"
            color: Theme.textStrong
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.strongWeight(QsWindow.window)
            font.pixelSize: Theme.fontHero
        }
        Column {
            id: side
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            Text {
                anchors.right: parent.right
                text: [batteryFlyout.stateWords, batteryFlyout.timeWords].filter(t => t !== "").join(" · ")
                color: Theme.text
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontSmall
            }
            Text {
                anchors.right: parent.right
                visible: Battery.present && Battery.device.changeRate !== 0
                text: visible ? Math.abs(Battery.device.changeRate).toFixed(1) + " W" : ""
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontSmall
            }
        }
    }

    Column {
        id: historyChart
        width: parent.width
        spacing: Theme.spaceS
        visible: Battery.discharging || Battery.history.length > 1
        property real now: Date.now()

        Timer {
            interval: 60000
            running: batteryFlyout.open
            repeat: true
            triggeredOnStart: true
            onTriggered: historyChart.now = Date.now()
        }

        Text {
            text: "Last 24 hours"
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.pixelSize: Theme.fontCaption
        }

        // the mean level of each of the last 24 clock hours, -1 where nothing was logged
        readonly property var hourly: {
            var hour = 3600000
            var end = Math.floor(now / hour) * hour + hour
            var sum = [], n = []
            for (var i = 0; i < 24; i++) { sum.push(0); n.push(0) }
            var h = Battery.history
            for (var k = 0; k < h.length; k++) {
                var slot = 23 - Math.floor((end - h[k].t) / hour)
                if (slot < 0 || slot > 23) continue
                sum[slot] += h[k].v
                n[slot]++
            }
            return sum.map((v, i) => n[i] > 0 ? v / n[i] : -1)
        }

        Item {
            width: parent.width
            height: Theme.row(80)

            Repeater {
                model: [100, 50, 0]
                Item {
                    required property int modelData
                    width: parent.width
                    y: bars.y + bars.height * (1 - modelData / 100)
                    Text {
                        anchors.verticalCenter: parent.top
                        text: modelData + "%"
                        color: Theme.subtext
                        font.family: Theme.textFont(QsWindow.window)
                        font.pixelSize: Theme.fontCaption
                    }
                    Rectangle {
                        x: bars.x
                        width: bars.width
                        height: Theme.borderWidth
                        color: Theme.meterStroke
                    }
                }
            }

            Item {
                id: bars
                x: Theme.sp(36)
                y: Theme.fontCaption / 2
                width: parent.width - x
                height: parent.height - Theme.fontCaption

                readonly property real slot: width / 24
                readonly property real barWidth: Math.max(2, slot - Theme.sp(2))

                Repeater {
                    model: historyChart.hourly
                    Rectangle {
                        required property int index
                        required property real modelData
                        readonly property bool logged: modelData >= 0
                        width: bars.barWidth
                        x: index * bars.slot + (bars.slot - width) / 2
                        height: logged ? Math.max(width, modelData * bars.height) : width
                        y: bars.height - height
                        radius: width / 2
                        color: logged ? Theme.good : Theme.meterStroke
                        opacity: logged ? 1 : 0.5
                    }
                }
            }

            Text {
                anchors.centerIn: bars
                visible: Battery.history.length < 2
                text: "Collecting battery history…"
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.pixelSize: Theme.fontCaption
            }
        }

        // hour labels every six hours, under the first bar of that hour
        Item {
            x: bars.x
            width: parent.width - x
            height: Theme.fontCaption + Theme.spaceXs
            Repeater {
                model: 24
                Text {
                    required property int index
                    readonly property date start: new Date(Math.floor(historyChart.now / 3600000) * 3600000 - (23 - index) * 3600000)
                    visible: start.getHours() % 6 === 0
                    x: Math.max(0, Math.min(parent.width - width, (index + 0.5) * bars.slot - width / 2))
                    text: Qt.formatTime(start, Theme.hours("HH"))
                    color: Theme.subtext
                    font.family: Theme.textFont(QsWindow.window)
                    font.pixelSize: Theme.fontCaption
                }
            }
        }
    }

    FlyoutRow {
        visible: PpdProfile.profile === ""
        label: "power-profiles-daemon not answering"
        enabled: false
    }

    FlyoutSegmented {
        flush: true
        visible: PpdProfile.profile !== ""
        model: PpdProfile.choices
        current: PpdProfile.profile
        onPicked: v => PpdProfile.set(v)
    }

    FlyoutRow {
        visible: Battery.present && Battery.device.changeRate !== 0
        leadingIcon: "󱐋"
        label: "Power draw"
        trailing: visible ? Math.abs(Battery.device.changeRate).toFixed(1) + " W" : ""
        trailingIsValue: true
        enabled: false
    }

    FlyoutRow {
        visible: Battery.present && Battery.device.energyCapacity > 0
        leadingIcon: "󰁹"
        label: "Energy"
        trailing: visible ? Battery.device.energy.toFixed(1) + " of " + Battery.device.energyCapacity.toFixed(1) + " Wh" : ""
        trailingIsValue: true
        enabled: false
    }

    FlyoutRow {
        visible: Battery.present && Battery.device.healthSupported
        label: "Health"
        trailing: visible ? Math.round(Battery.device.healthPercentage) + "%" : ""
        trailingIsValue: true
        enabled: false
    }

    FlyoutDivider {}
}
