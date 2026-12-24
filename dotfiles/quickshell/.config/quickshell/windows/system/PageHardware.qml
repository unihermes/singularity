// What this machine physically is: board and firmware, graphics, the
// displays and the input devices attached to it, and every temperature and
// fan the kernel exposes.
//
// INPUT shows Hyprland's device names, which input.lua's device rules must
// match exactly.

import Quickshell
import QtQuick
import "../../services"
import "../../services/Format.js" as Format
import "../../flyouts"
import "../../settings"
// the page's own building blocks next door; QML needs the directory named
import "../system"

SystemPage {
    id: page

    subtitle: [SystemSpecs.board, SystemSpecs.chassis].filter(x => x).join("  ·  ")

    readonly property var win: QsWindow.window
    function go(id) { if (win) win.select(id) }
    function grid2(w, spacing) { return (w - spacing) / 2 }

    // --- identity -----------------------------------------------------------



    // what it is in two lines, and the one action worth having here
    HeadCard {
        glyph: /laptop|notebook|portable/i.test(SystemSpecs.chassis) ? "󰌢" : "󰇄"
        title: SystemSpecs.board || "This machine"
        lines: [
            [SystemSpecs.cpuModel, SystemStats.memTotalKb > 0 ? Format.kib(SystemStats.memTotalKb) + " RAM" : ""]
                .filter(x => x).join(" · "),
            SystemSpecs.gpuModel || "",
        ]

        FlyoutChip {
            text: SystemSpecs.copied ? "Copied" : "Copy specs"
            icon: SystemSpecs.copied ? "󰄬" : "󰆏"
            onClicked: SystemSpecs.copySummary()
        }
    }

    Column {
        width: parent.width

        InfoRow { label: "Chassis"; value: SystemSpecs.chassis || "--" }
        InfoRow {
            label: "Firmware"
            value: [SystemSpecs.biosVendor, SystemSpecs.biosVersion].filter(x => x).join(" ") || "--"
        }
        InfoRow {
            visible: SystemSpecs.biosDate !== ""
            label: "Firmware date"
            value: SystemSpecs.biosDate
        }
        InfoRow {
            label: "Buses"
            value: SystemSpecs.pciCount < 0 ? "--"
                : SystemSpecs.pciCount + " PCI · " + SystemSpecs.usbCount + " USB"
        }
    }

    // --- graphics -----------------------------------------------------------

    Item { width: 1; height: Theme.spaceS }
    FlyoutHeading { text: "GRAPHICS AND AUDIO" }

    InfoRow { label: "GPU"; value: SystemSpecs.gpuModel || "--" }
    Column {
        width: parent.width

        InfoRow { label: "Driver"; value: SystemSpecs.gpuDriver || "--" }
        InfoRow { label: "Mesa"; value: SystemSpecs.mesaVersion || "--" }
    }

    // each display a row, into Settings › Display
    Repeater {
        model: SystemSpecs.monitors

        FlyoutRow {
            required property var modelData
            leadingIcon: "󰍹"
            // named as the Display page names it: a laptop's panel by what
            // it is, a monitor by its model unless that's a hex code
            label: /^(eDP|LVDS|DSI)-/.test(modelData.name) ? "Built-in display"
                : modelData.model && !/^0x/i.test(modelData.model) ? modelData.model
                : modelData.description || modelData.name
            note: modelData.name
            trailing: modelData.width + "×" + modelData.height + " @ " + modelData.hz + " Hz"
                + (modelData.scale && modelData.scale !== 1 ? " · ×" + Number(modelData.scale).toFixed(2) : "")
                + "  󰁔"
            onActivated: Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "display"])
        }
    }
    FlyoutRow { visible: SystemSpecs.monitors.length === 0; enabled: false; label: "No displays reported" }

    // --- audio, in the graphics section --------------------------------------

    SettingsSubhead { caption: "AUDIO" }

    FlyoutRow {
        leadingIcon: Audio.ready && Audio.muted ? "󰝟" : "󰕾"
        label: Audio.ready ? Audio.sink.nickname || Audio.sink.description || "No output" : "No output"
        note: Audio.ready ? Audio.percent + "%" + (Audio.muted ? " · muted" : "") : ""
        trailing: "Settings  󰁔"
        onActivated: Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "audio"])
    }

    // --- sensors ------------------------------------------------------------

    Item { width: 1; height: Theme.spaceS }
    FlyoutHeading { text: "SENSORS" }

    // the hottest ten, two columns, hottest first down the left; the rest
    // behind Show all, as the long lists in Settings
    property bool allSensors: false
    readonly property var shownSensors: allSensors ? SystemStats.sensors : SystemStats.sensors.slice(0, 10)

    Grid {
        id: sensorGrid
        width: parent.width
        columns: 2
        columnSpacing: Theme.spaceXl
        rowSpacing: Theme.spaceM
        flow: Grid.TopToBottom
        rows: Math.ceil(page.shownSensors.length / 2)

        Repeater {
            model: page.shownSensors

            BarRow {
                required property var modelData
                width: page.grid2(sensorGrid.width, sensorGrid.columnSpacing)
                label: modelData.label
                sublabel: modelData.chip
                value: Math.round(modelData.c) + "°C"
                // the same 100C full scale the CPU tile uses, so two sensors
                // side by side are comparable at a glance
                fraction: modelData.c / 100
                critical: modelData.c >= 90
            }
        }
    }

    FlyoutRow {
        visible: SystemStats.sensors.length > 10
        label: page.allSensors ? "Show fewer" : "Show all " + SystemStats.sensors.length
        trailing: page.allSensors ? "󰅀" : (SystemStats.sensors.length - 10) + " more  󰅂"
        onActivated: page.allSensors = !page.allSensors
    }

    SettingsNote {
        visible: SystemStats.sensors.length === 0
        text: "No hwmon temperature nodes are readable"
    }

    Repeater {
        model: SystemStats.fans

        FlyoutRow {
            required property var modelData
            enabled: false
            leadingIcon: "󰈐"
            label: modelData.label
            note: modelData.chip
            trailing: modelData.rpm > 0 ? Math.round(modelData.rpm) + " rpm" : "stopped"
            trailingIsValue: true
        }
    }

    // --- input --------------------------------------------------------------

    Item { width: 1; height: Theme.spaceS }
    FlyoutHeading { text: "INPUT" }

    SettingsNote { text: "Named as Hyprland matches them, for device rules" }

    Column {
        id: inputGrid
        width: parent.width

        Repeater {
            model: SystemSpecs.inputs

            FlyoutRow {
                required property var modelData
                width: inputGrid.width
                enabled: false
                leadingIcon: ({ Keyboard: "󰌌", Pointer: "󰍽", Touch: "󰆽", Tablet: "󰓷" })[modelData.kind] || "󰌌"
                label: modelData.name
                note: modelData.kind.toLowerCase() + (modelData.detail ? " · " + modelData.detail : "")
            }
        }
    }
    FlyoutRow { visible: SystemSpecs.inputs.length === 0; enabled: false; label: "No input devices reported" }

    // --- tools --------------------------------------------------------------

    Item { width: 1; height: Theme.spaceS }
    FlyoutHeading { text: "TOOLS" }

    ToolList {
        tools: [
            { icon: "󰘚", label: "PCI devices", note: "lspci -k",
              run: "lspci -k; read -r _" },
            { icon: "󰗮", label: "USB devices", note: "lsusb, as a tree",
              run: "lsusb -t; lsusb; read -r _" },
            { icon: "󰏗", label: "Loaded modules", note: "lsmod",
              run: "lsmod | less" },
            { icon: "󰈙", label: "Kernel messages", note: "journalctl -k",
              run: "journalctl -k -b -e" },
            { icon: "󰌌", label: "Hyprland devices", note: "hyprctl devices",
              run: "hyprctl devices; read -r _" },
        ]
    }
}
