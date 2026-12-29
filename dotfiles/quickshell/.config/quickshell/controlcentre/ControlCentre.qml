// Control Centre: dashboard, Pane split navigation, and Glass mosaic.
// Detail pages share services and stay inside the same flyout.

import Quickshell
import Quickshell.Io
import QtQuick
import "../services"
import "../controls"
import "../services/Looks.js" as Looks
import "../services/Format.js" as Format

FlyoutPanel {
    id: controlCentre
    flyout: "controlcentre"
    sectionFrames: Theme.glass
    menuWidth: Theme.style === "pane" ? Theme.flyoutMenuWidth + Theme.fs(360)
        : Theme.glass ? Theme.flyoutMenuWidth + Theme.fs(60)
        : Theme.ccHome === "console" ? Theme.flyoutMenuWidth - Theme.fs(32)
        : tabbed ? Theme.flyoutMenuWidth + Theme.fs(40)
        : Theme.flyoutMenuWidth + Theme.fs(120)
    // first module in the bar -- run it into the left corner
    edgeMargin: Theme.glass ? Theme.edgeMargin : 0

    required property var shellRoot
    required property var settingsWin
    required property var systemWin
    required property var keybindsWin

    // tabs over the pages (CcTabs) and the ways out under them (CcFoot), in
    // a narrow panel whose pages take fewer columns and hairlines for headings
    readonly property bool tabbed: ["console", "strip", "tabs", "instrument"].indexOf(Theme.ccHome) >= 0

    // the levels and switches every home and page draws its own way
    readonly property CcLevels levels: CcLevels { cc: controlCentre }
    readonly property CcSwitches switches: CcSwitches { cc: controlCentre }

    // "" is home, anything else a page drawn in the same box
    property string page: ""
    // the one tile whose details are open, "" for none
    property string expanded: ""
    function expand(name) { expanded = expanded === name ? "" : name }

    // Opened on the page the bar asked for, home otherwise; the card's
    // uptime, the airplane state and the power profile are read each time.
    property bool sampledOpen: false
    function opened() {
        if (sampledOpen) return
        sampledOpen = true
        SystemStats.sampleUptime()
        rfkillRead.running = true
        PpdProfile.refresh()
        page = scope.controlPage
        scope.controlPage = ""
    }
    Component.onCompleted: if (open) opened()
    onOpenChanged: if (open) opened()
        else { sampledOpen = false; page = "" }
    Connections {
        target: controlCentre.scope
        function onControlPageChanged() {
            if (!controlCentre.open || controlCentre.scope.controlPage === "") return
            controlCentre.page = controlCentre.scope.controlPage
            controlCentre.scope.controlPage = ""
        }
    }
    onPageChanged: {
        expanded = ""
        if (page === "power") Session.refresh()
        if (page === "network") Network.refreshList()
    }

    readonly property var pageTitles: ({
        "": "OVERVIEW",
        "power": "POWER",
        "appearance": "APPEARANCE",
        "widgets": "BAR WIDGETS",
        "network": "NETWORK", "bluetooth": "BLUETOOTH", "sound": "SOUND",
        "display": "DISPLAY", "focus": "FOCUS", "tools": "SCREEN TOOLS"
    })

    // airplane mode: an rfkill soft block on every radio, read on open and
    // after each toggle
    property bool airplane: false

    // A Process that is still running ignores a new command, so a toggle
    // made while the last one runs waits here; only the latest one counts.
    property var airplaneNext: null

    function setAirplane(on) {
        airplane = on
        airplaneNext = on
        if (!rfkillSet.running) applyAirplane()
    }

    function applyAirplane() {
        rfkillSet.command = ["rfkill", airplaneNext ? "block" : "unblock", "all"]
        airplaneNext = null
        rfkillSet.running = true
    }

    Process {
        id: rfkillRead
        command: ["rfkill", "-rn", "-o", "SOFT"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n").filter(l => l !== "")
                controlCentre.airplane = lines.length > 0 && lines.every(l => l.trim() === "blocked")
            }
        }
    }

    Process {
        id: rfkillSet
        onExited: {
            if (controlCentre.airplaneNext !== null) controlCentre.applyAirplane()
            else rfkillRead.running = true
        }
    }

    readonly property string uptime: Format.duration(SystemStats.uptimeSec)
    readonly property string lookName: (Looks.looks[Settings.look] || {}).name || Settings.look

    FileView { id: hostFile; path: "/proc/sys/kernel/hostname"; blockLoading: true }
    FileView { id: osFile; path: "/etc/os-release"; blockLoading: true }
    readonly property string osName: {
        var m = osFile.text().match(/^NAME="?([^"\n]*)"?$/m)
        return m ? m[1] : ""
    }

    readonly property string hostName: hostFile.text().trim()

    // the app drawer, whatever the launcher's own layout
    function openApps() { scope.openApps() }

    // a chip or button on a home: the app drawer, a page here, or an action
    function go(act) {
        if (act === "apps") openApps()
        else if (act.startsWith("page:")) page = act.substring(5)
        else run(act)
    }

    function openModule(name) {
        var item = scope.barWindow ? scope.barWindow.widgetItem(name) : null
        if (item) scope.toggleFlyout(name, item)
    }

    function run(act) {
        scope.openFlyout = ""
        if (act === "settings") settingsWin.open("")
        else if (act === "system") systemWin.open()
        else if (act === "keybinds") keybindsWin.open()
        // the pause lets the flyout unmap before slurp/hyprpicker draw
        else if (act === "screenshot")
            Quickshell.execDetached(["sh", "-c", "sleep 0.2; ~/.config/hypr/screenshot.sh"])
        else if (act === "copytext")
            Quickshell.execDetached(["sh", "-c", "sleep 0.2; ~/.config/hypr/screenshot.sh text"])
        else if (act === "colourpick")
            Quickshell.execDetached(["sh", "-c", "sleep 0.2; ~/.config/hypr/colour-pick.sh"])
        else if (act === "record")
            Recorder.recording ? Recorder.stopRecording() : Recorder.startRecordingSoon()
        else if (act === "restartshell") Session.restartShell()
        else if (act.startsWith("into:")) Session.rebootInto(act.substring(5))
        else Session.run(act)
    }

    // the modules on the bar now, of every one there is
    readonly property var widgetKeys: {
        var l = Settings.widgetLayout()
        return Settings.widgetSections.reduce((a, s) => a.concat(l[s]), [])
    }
    readonly property int widgetsShown: widgetKeys.filter(k => Settings.widgetVisible(k)).length
    // the module square under the pointer, named in the heading
    property string widgetHover: ""

    // the note at the right of a page's title
    readonly property var pageHints: controlCentre.page === "appearance"
            ? (Settings.diffs.length > 0 ? [Settings.diffs.length + " changed"] : [])
            : controlCentre.page === "widgets"
            ? [controlCentre.widgetHover !== ""
                ? (Settings.widgetMeta[controlCentre.widgetHover] || {}).label
                : controlCentre.widgetsShown + " of " + controlCentre.widgetKeys.length]
            : controlCentre.page === "power"
            ? ["up " + controlCentre.uptime + " · since " + Qt.formatTime(SystemStats.bootTime, Theme.timeFormat)]
            : []
    readonly property string pageHint: pageHints.length > 0 ? pageHints[0] : ""

    readonly property bool home: page === ""

    // the Settings page behind the open one, for the gear at the top ("" on
    // Home, whose own Settings button opens the window)
    readonly property string settingsPage: ({
        network: "network", bluetooth: "bluetooth", sound: "audio", display: "display",
        focus: "notifications", power: "power", appearance: "appearance/colour", widgets: "appearance/bar"
    })[page] || ""
    function openPageSettings() { scope.openSettings(settingsPage) }

    // The screen tools and standalone windows.
    readonly property var toolActions: [
        { icon: "󰹑", act: "screenshot", name: "Screenshot" },
        { icon: "󰈊", act: "colourpick", name: "Colour picker" },
        { icon: "󰊄", act: "copytext", name: "Copy text" },
    ].concat(!Recorder.available ? []
        : [{ icon: Recorder.recording ? "󰓛" : "󰑊", act: "record", name: Recorder.recording ? "Stop recording" : "Record" }]
    ).concat([
        { icon: "󰒓", act: "settings", name: "Settings" },
        { icon: "󰍛", act: "system", name: "System" },
        { icon: "󰌌", act: "keybinds", name: "Keybinds" },
    ])
    readonly property var shortDetail: ({
        lock: "Screen only", suspend: "Wakes in a second", hibernate: "Saves to disk",
        logout: "To the login screen", reboot: "Restarts", poweroff: "Powers off"
    })
    readonly property var confirmed: ["logout", "reboot", "poweroff"]
    readonly property var powerActions: Session.actions.concat([
        { act: "restartshell", label: "Restart Shell", icon: "󰑓", detail: "Reloads Quickshell" }
    ])

    HeadCard {
        id: accountHeader
        visible: Theme.ccHome === "dashboard"
        glyph: "󰣇"
        title: Quickshell.env("USER") + "@" + controlCentre.hostName
        lines: [[controlCentre.osName, "up " + controlCentre.uptime].filter(s => s !== "").join(" · ")]

        IconButton {
            icon: "󰀻"
            implicitWidth: Theme.controlSize + Theme.spaceS
            implicitHeight: implicitWidth
            glyphSize: Theme.fontIconSize + Theme.spaceS
            onClicked: controlCentre.openApps()
        }
        IconButton {
            icon: "󰒓"
            implicitWidth: Theme.controlSize + Theme.spaceS
            implicitHeight: implicitWidth
            glyphSize: Theme.fontIconSize + Theme.spaceS
            onClicked: controlCentre.run("settings")
        }
        IconButton {
            icon: "󰌾"
            implicitWidth: Theme.controlSize + Theme.spaceS
            implicitHeight: implicitWidth
            glyphSize: Theme.fontIconSize + Theme.spaceS
            onClicked: controlCentre.run("lock")
        }
        IconButton {
            icon: "󰐥"
            implicitWidth: Theme.controlSize + Theme.spaceS
            implicitHeight: implicitWidth
            glyphSize: Theme.fontIconSize + Theme.spaceS
            onClicked: controlCentre.page = "power"
        }
    }

    CcTabs { id: iconTabs; visible: controlCentre.tabbed; cc: controlCentre }

    Item {
        width: parent.width
        height: panelRow.height
        Row {
            id: panelRow
            width: parent.width
            spacing: Theme.style === "pane" ? Theme.spaceXl : 0
            Column {
                id: navigation
                visible: Theme.style === "pane"
                width: Theme.fs(160)
                spacing: Theme.spaceXs
                Repeater {
                    model: [
                        { key: "", label: "Overview", icon: "󰋜" },
                        { key: "network", label: "Network", icon: "󰤨" },
                        { key: "bluetooth", label: "Bluetooth", icon: "󰂯" },
                        { key: "sound", label: "Sound", icon: "󰕾" },
                        { key: "display", label: "Display", icon: "󰃠" },
                        { key: "focus", label: "Focus", icon: "󰂚" },
                        { key: "power", label: "Power", icon: "󰐥" },
                        { key: "appearance", label: "Appearance", icon: "󰏘" },
                        { key: "widgets", label: "Bar Widgets", icon: "󰕮" },
                    ]
                    FlyoutRow {
                        required property var modelData
                        label: modelData.label
                        leadingIcon: modelData.icon
                        highlighted: controlCentre.page === modelData.key
                        onActivated: controlCentre.page = modelData.key
                    }
                }
            }
            Flickable {
                id: pageScroll
                width: parent.width - (navigation.visible ? navigation.width + parent.spacing : 0)
                height: Math.min(contentHeight, Math.max(Theme.rowHeightTall,
                    controlCentre.height - controlCentre.topOffset - controlCentre.padTop - controlCentre.padBottom
                        - (accountHeader.visible ? accountHeader.height + Theme.flyoutSpacing : 0)
                        - (controlCentre.tabbed ? iconTabs.height + foot.height + Theme.flyoutSpacing * 2 : 0)))
                contentHeight: pageBody.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                Connections {
                    target: controlCentre
                    function onPageChanged() { pageScroll.contentY = 0 }
                }
                Column {
                    id: pageBody
                    width: parent.width
                    spacing: Theme.flyoutSpacing
                    QuickHeader {
                        visible: Theme.quickSettings && controlCentre.page !== ""
                        text: controlCentre.pageTitles[controlCentre.page] || ""
                        hint: controlCentre.pageHint
                        settingsIcon: controlCentre.settingsPage !== ""
                        onSettingsClicked: controlCentre.openPageSettings()
                        onBack: controlCentre.page = ""
                    }

                    FlyoutHeading {
                        visible: !Theme.quickSettings && !controlCentre.tabbed && (navigation.visible || controlCentre.page !== "")
                        // Pane's navigation is beside it already
                        crumb: navigation.visible ? "" : "CONTROL CENTRE"
                        text: controlCentre.pageTitles[controlCentre.page] || ""
                        onCrumbClicked: controlCentre.page = ""
                        hints: controlCentre.pageHints
                        settingsIcon: controlCentre.settingsPage !== ""
                        onSettingsClicked: controlCentre.openPageSettings()
                    }

                    CcPart { when: controlCentre.home && Theme.ccHome === "glass"; sourceComponent: ControlCentreGlass { cc: controlCentre } }
                    CcPart { when: controlCentre.home && Theme.ccHome === "quick"; sourceComponent: ControlCentreQuick { cc: controlCentre } }
                    CcPart {
                        when: controlCentre.home && (Theme.ccHome === "dashboard" || Theme.ccHome === "tabs")
                        sourceComponent: ControlCentreHome { cc: controlCentre }
                    }
                    CcPart { when: controlCentre.home && Theme.ccHome === "instrument"; sourceComponent: ControlCentreInstrument { cc: controlCentre } }
                    CcPart { when: controlCentre.home && Theme.ccHome === "strip"; sourceComponent: ControlCentreStrip { cc: controlCentre } }
                    CcPart { when: controlCentre.home && Theme.ccHome === "console"; sourceComponent: ControlCentreConsole { cc: controlCentre } }

                    CcPart {
                        readonly property bool device: ["network", "bluetooth", "sound", "display"].indexOf(controlCentre.page) >= 0
                        when: !Theme.quickSettings && (device || (!Theme.glass && controlCentre.page === "focus"))
                        sourceComponent: ControlCentreDetails { cc: controlCentre }
                    }
                    CcPart {
                        when: Theme.quickSettings && ["network", "bluetooth", "sound", "display", "focus"].indexOf(controlCentre.page) >= 0
                        sourceComponent: ControlCentreQuickPages { cc: controlCentre }
                    }
                    CcPart {
                        when: Theme.glass && (controlCentre.page === "focus" || controlCentre.page === "tools")
                        sourceComponent: ControlCentreTilesGlass { cc: controlCentre }
                    }

                    CcPart { when: controlCentre.page === "appearance"; sourceComponent: ControlCentreLook { cc: controlCentre } }
                    // under the tabs the bar's modules finish the Look page
                    FlyoutDivider { visible: controlCentre.tabbed && controlCentre.page === "appearance" }
                    CcPart {
                        when: controlCentre.page === "widgets" || (controlCentre.tabbed && controlCentre.page === "appearance")
                        sourceComponent: ControlCentreWidgets { cc: controlCentre }
                    }

                    CcPart { when: controlCentre.page === "power" && Theme.glass; sourceComponent: ControlCentrePowerGlass { cc: controlCentre } }
                    CcPart { when: controlCentre.page === "power" && Theme.quickSettings; sourceComponent: ControlCentreQuickPower { cc: controlCentre } }
                    CcPart {
                        when: controlCentre.page === "power" && !Theme.glass && !Theme.quickSettings
                        sourceComponent: ControlCentrePower { cc: controlCentre }
                    }
                }
            }
        }
        ScrollBar {
            anchors.right: parent.right
            flickable: pageScroll
        }
    }

    CcFoot { id: foot; visible: controlCentre.tabbed; cc: controlCentre }
}
