// Proton VPN over WireGuard (services/Vpn.qml): its switch, saying whether
// it's up and where it comes out; what goes through it (qBittorrent only or
// Everything, the kill switch, at login); every imported server as a row (a
// click connects to it; Remove on hover), Import on the heading; and
// qBittorrent kept on the tunnel with the forwarded port.

import Quickshell
import QtQuick
import "../services"
import "../flyouts"

SettingsPage {
    id: page

    sectioned: true

    title: "VPN"
    description: "Proton VPN over WireGuard, for qBittorrent or everything."

    // how long it's been up, ticking by the minute
    property real now: Date.now()
    Timer {
        running: Vpn.up
        interval: 30000
        repeat: true
        triggeredOnStart: true
        onTriggered: page.now = Date.now()
    }
    function upFor() {
        var min = Math.max(0, Math.floor((now - Vpn.upSince) / 60000))
        return min < 60 ? min + " min" : Math.floor(min / 60) + " h " + (min % 60) + " min"
    }

    // "CA" from "CA#816", "US" from "US-CA#98"
    function code(name) { return name.split(/[#\- ]/)[0].slice(0, 3).toUpperCase() }

    SettingsField {
        label: "VPN"
        hint: Vpn.busy ? "Working…"
            : !Vpn.available ? Vpn.missing
            : Vpn.up ? (Vpn.stalled ? "No answer from " : "Connected to ") + Vpn.currentName
                + (Vpn.stalled ? "" : " for " + page.upFor())
            : Vpn.error !== "" ? Vpn.error
            : Vpn.servers.length === 0 ? "Import a server below"
            : Vpn.picked ? "Off; connects to " + Vpn.picked.name : "Off"

        Switch {
            anchors.right: parent.right
            checked: Vpn.up
            enabled: Vpn.available && Vpn.servers.length > 0 && !Vpn.busy
            onToggled: Vpn.toggle()
        }
    }

    // --- what goes through it -------------------------------------------

    FlyoutHeading { text: "WHAT GOES THROUGH IT" }

    SettingsField {
        label: "Route"
        hint: Settings.vpnFull ? "Every app, and DNS" : "qBittorrent only, nothing else"

        FlyoutSegmented {
            anchors.right: parent.right
            fill: false
            model: [{ value: "qbit", text: "qBittorrent only" }, { value: "full", text: "Everything" }]
            current: Settings.vpnFull ? "full" : "qbit"
            enabled: !Vpn.busy
            onPicked: v => { if ((v === "full") !== Settings.vpnFull) Vpn.setFull(v === "full") }
        }
    }

    SettingsField {
        label: "Kill switch"
        hint: !Settings.vpnFull ? "With Everything only" : "No internet if it drops"
        dimmed: !Settings.vpnFull

        Switch {
            anchors.right: parent.right
            checked: Settings.vpnFull && Settings.vpnKillSwitch
            enabled: Settings.vpnFull && !Vpn.busy
            onToggled: Vpn.setKillSwitch(!Settings.vpnKillSwitch)
        }
    }

    SettingsField {
        label: "Connect at login"
        hint: "If it was on when you left"

        Switch {
            anchors.right: parent.right
            checked: Settings.vpnAtLogin
            onToggled: Settings.setVpnAtLogin(!Settings.vpnAtLogin)
        }
    }

    // --- servers ----------------------------------------------------------

    FlyoutHeading {
        text: "SERVERS" + (Vpn.servers.length > 0 ? "  " + Vpn.servers.length : "")
        control: Component {
            FlyoutChip {
                icon: "󰐕"
                text: Vpn.importCount === 0 ? "None in Downloads"
                    : Vpn.importCount > 0 ? "Moved in " + Vpn.importCount
                    : "Import"
                onClicked: Vpn.importDownloads()
            }
        }
    }

    // a click connects; Remove on hover; 󰓢 forwards a port
    Repeater {
        model: Vpn.servers

        FlyoutRow {
            id: server
            required property var modelData
            readonly property bool on: Vpn.up && Vpn.upServer === modelData.id
            leadingIcon: "󰖂"
            label: modelData.name
            note: (modelData.country || modelData.id) + (modelData.pf === true ? "  ·  󰓢 forwards a port" : "")
            highlighted: on
            trailing: on ? (Vpn.stalled ? "No answer" : "Connected") : ""
            enabled: !on && !Vpn.busy && Vpn.available
            actionIcon: on ? "" : "󰆴"
            actionHint: "Remove"
            onActivated: Vpn.connect(modelData.id)
            onAction: {
                Vpn.remove(modelData.id)
                page.say("Removed " + modelData.name, false)
            }
        }
    }

    FlyoutRow {
        visible: Vpn.servers.length === 0
        enabled: false
        label: "No servers yet"
    }

    SettingsNote {
        text: "Import takes them from Downloads: account.protonvpn.com › Downloads › WireGuard, NAT-PMP on"
    }

    // --- qBittorrent --------------------------------------------------------

    FlyoutHeading { text: "QBITTORRENT" }

    SettingsField {
        label: "Forwarded port"
        hint: Vpn.port > 0 ? "qBittorrent's listening port"
            : !Vpn.hasNatpmp ? "libnatpmp isn't installed"
            : !Vpn.connected ? "While the VPN is on"
            : Vpn.current && Vpn.current.pf === false ? "This server doesn't forward ports"
            : Vpn.portError !== "" ? Vpn.portError
            : "Asking…"
        dimmed: Vpn.port === 0

        Row {
            anchors.right: parent.right
            spacing: Theme.spaceM

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Vpn.port > 0 ? String(Vpn.port) : "—"
                color: Vpn.port > 0 ? Theme.textStrong : Theme.subtext
                font.family: Theme.fontText
                font.pixelSize: Theme.fontBody
            }
            FlyoutChip {
                visible: Vpn.port > 0
                icon: "󰆏"
                text: "Copy"
                onClicked: Quickshell.execDetached(["wl-copy", String(Vpn.port)])
            }
        }
    }

    SettingsField {
        label: "Only over the VPN"
        hint: !Vpn.hasQbit ? "qBittorrent isn't installed"
            : !Settings.vpnQbit ? "Off; it uses any connection"
            : Vpn.qbitState === "restart" ? "Quit it once to apply"
            : Vpn.qbitState === "saved" ? "Downloads only while it's on"
            : Vpn.qbitState === "set" ? (Vpn.up ? "On the VPN" : "Waiting for the VPN")
            : "Checking…"
        dimmed: !Vpn.hasQbit

        Switch {
            anchors.right: parent.right
            checked: Settings.vpnQbit && Vpn.hasQbit
            enabled: Vpn.hasQbit
            onToggled: Settings.setVpnQbit(!Settings.vpnQbit)
        }
    }

    SettingsNote {
        text: "Its Web UI listens on 127.0.0.1:" + Vpn.qbitWebPort + " so the shell can set the port"
    }
}
