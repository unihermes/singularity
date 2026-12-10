// The processor: what it is, how it's being scheduled, and what every
// thread is doing right now. The per-core bars are the point of the page --
// an average of 25% across eight threads is a very different machine from
// one thread pinned at 100%, and only the bars tell the two apart.

import Quickshell
import QtQuick
import "../../services"
import "../../services/Format.js" as Format
import "../../flyouts"
// the page's own building blocks next door; QML needs the directory named
import "../system"

SystemPage {
    id: page

    subtitle: SystemSpecs.cpuModel || "--"

    // the window, for the rows that open another page
    readonly property var win: {
        var p = page.parent
        while (p && p.currentPage === undefined) p = p.parent
        return p
    }
    function go(id) { if (win) win.select(id) }

    FlyoutHeading { text: "NOW" }

    // the total large, the clocks and the heat beside it, and its minute at
    // the card's right
    HeadCard {
        glyph: "󰻠"
        glyphColor: SystemStats.cpu >= 0.9 ? Theme.alert : Theme.textStrong
        title: SystemStats.cpuHistory.length > 0 ? Format.pct(SystemStats.cpu) + " busy" : "--"
        lines: [
            SystemStats.cpuMhz > 0 ? (SystemStats.cpuMhz / 1000).toFixed(2) + " GHz average, "
                + (SystemStats.cpuMhzPeak / 1000).toFixed(2) + " GHz peak" : "",
            (SystemStats.tempC >= 0 ? Math.round(SystemStats.tempC) + "°C" : "")
                + (PpdProfile.profile !== "" ? (SystemStats.tempC >= 0 ? " · " : "") + PpdProfile.profile + " profile" : ""),
        ]

        Spark {
            width: Theme.fit(260)
            height: Theme.fit(56)
            series: [{ values: SystemStats.cpuHistory, color: Theme.accent, fill: true }]
            ceiling: 1
            caption: "60s · peak " + (SystemStats.cpuHistory.length > 0
                ? Format.pct(Math.max.apply(null, SystemStats.cpuHistory)) : "--")
        }
    }

    // --- per core ----------------------------------------------------------

    Item { width: 1; height: Theme.spaceS }
    FlyoutHeading { text: "THREADS" }

    // A grid of one bar per thread rather than the single strip the old
    // window had: with a label and a clock against each, a pinned thread
    // can be named instead of just counted.
    Grid {
        width: parent.width
        columns: 2
        columnSpacing: Theme.spaceXl
        rowSpacing: Theme.spaceXs

        readonly property int cellWidth: (width - columnSpacing) / 2

        Repeater {
            model: SystemStats.cores

            Item {
                required property int index
                required property var modelData

                width: parent.cellWidth
                height: Theme.rowHeight

                Text {
                    id: coreLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.fs(34)
                    text: index
                    color: Theme.subtext
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontSmall
                }

                Meter {
                    anchors.left: coreLabel.right
                    anchors.right: corePct.left
                    anchors.rightMargin: Theme.spaceL
                    anchors.verticalCenter: parent.verticalCenter
                    fraction: modelData
                    fillColor: modelData >= 0.9 ? Theme.alert : Theme.meterFill
                }

                Text {
                    id: corePct
                    anchors.right: coreMhz.left
                    anchors.rightMargin: Theme.spaceL
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.fs(38)
                    horizontalAlignment: Text.AlignRight
                    text: Format.pct(modelData)
                    color: Theme.textStrong
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontSmall
                }

                Text {
                    id: coreMhz
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.fs(56)
                    horizontalAlignment: Text.AlignRight
                    text: SystemStats.coreMhz[index] !== undefined
                        ? (SystemStats.coreMhz[index] / 1000).toFixed(2) + "G" : ""
                    color: Theme.muted
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontSmall
                }
            }
        }
    }

    // --- details ------------------------------------------------------------

    Item { width: 1; height: Theme.spaceS }
    FlyoutHeading { text: "DETAILS" }

    // how it's scheduled, then the silicon, two to a line; the model is the
    // page's subtitle, and the clocks and heat are in the card
    Grid {
        id: details
        width: parent.width
        columns: 2
        columnSpacing: Theme.spaceXl
        readonly property real cell: (width - columnSpacing) / 2

        InfoRow {
            width: details.cell
            label: "Load (1, 5, 15 min)"
            // and what that is per thread, which is the figure that means
            // something: past 1.00, work is queueing
            value: SystemStats.load1.toFixed(2) + " · " + SystemStats.load5.toFixed(2)
                + " · " + SystemStats.load15.toFixed(2)
            valueColor: SystemStats.cores.length > 0 && SystemStats.load1 > SystemStats.cores.length
                ? Theme.alert : undefined
        }
        InfoRow {
            width: details.cell
            label: "Load a thread"
            value: SystemStats.cores.length > 0 ? (SystemStats.load1 / SystemStats.cores.length).toFixed(2) : "--"
        }
        InfoRow {
            width: details.cell
            label: "Runnable"
            value: SystemStats.procRunning + " of " + SystemStats.threadTotal + " threads"
        }
        InfoRow { width: details.cell; label: "Governor"; value: SystemStats.governor || "--" }
        InfoRow {
            width: details.cell
            label: "Energy preference"
            value: SystemStats.epp || "--"
        }
        // the one thing here that can be changed, where it's changed
        FlyoutRow {
            width: details.cell
            label: "Power profile"
            note: PpdProfile.profile !== "" ? PpdProfile.profile : "not available"
            trailing: "Settings  󰁔"
            onActivated: Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "power"])
        }
        InfoRow { width: details.cell; label: "Scaling driver"; value: SystemSpecs.cpuDriver || "--" }
        InfoRow { width: details.cell; label: "Vendor"; value: SystemSpecs.cpuVendor || "--" }
        InfoRow {
            width: details.cell
            label: "Topology"
            value: SystemSpecs.cpuCores > 0
                ? SystemSpecs.cpuCores + " cores · " + SystemSpecs.cpuThreads + " threads"
                : SystemStats.cores.length + " threads"
        }
        InfoRow {
            width: details.cell
            label: "Clock range"
            value: SystemSpecs.cpuMaxMhz > 0
                ? (SystemSpecs.cpuMinMhz / 1000).toFixed(2) + " – "
                  + (SystemSpecs.cpuMaxMhz / 1000).toFixed(2) + " GHz" : "--"
        }
        InfoRow { width: details.cell; label: "Cache"; value: SystemSpecs.cpuCache || "--" }
    }

    // --- heaviest -----------------------------------------------------------

    Item { width: 1; height: Theme.spaceS }
    ProcessTable { heading: "HEAVIEST PROCESSES"; reserveRows: 5; machineShare: true }

    FlyoutRow {
        label: "All processes"
        trailing: "󰅂"
        onActivated: page.go("processes")
    }
}
