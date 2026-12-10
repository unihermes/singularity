// Settings: one flat sidebar of short pages under headings (each with what
// it's set to now), the search box at its top, and the open page beside it,
// split by a hairline. It opens on the last page used (Appearance the first
// time). Typed into, the search lists its hits (SettingsIndex.js) in place
// of the pages; a hit opens its page and rings the setting. A page can
// open another (Windows its rules, a sub-page whose sidebar entry stays its
// parent's). Changes apply at once, written straight to what they control.
// `/` focuses the search, where the arrow keys walk the pages or the hits;
// Escape clears, leaves the box, back from a sub-page, then closes. The
// page Loader exists only while visible.

import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import QtQuick
import "../services"
import "../settings"
import "../flyouts"
import "../services/SettingsIndex.js" as SettingsIndex
import "../services/Looks.js" as Looks
import "../services/Styles.js" as Styles

FloatingWindow {
    id: root

    // the open page; the last one stays for the next open
    property string currentPage: "appearance"
    // the setting a search result picked, for the page to scroll to and ring
    property string highlight: ""

    visible: false
    title: "Settings"
    // text in the system font (Theme.textFont)
    readonly property bool uiText: true
    color: "transparent"

    implicitWidth: Theme.windowSize.width
    implicitHeight: Theme.windowSize.height

    // pages that moved or merged keep their old names working, the six
    // Look pages as Appearance's tabs
    readonly property var aliases: ({ theme: "appearance/colour", wallpaper: "appearance/colour",
                                      bar: "appearance/bar", panels: "appearance/panels",
                                      windows: "appearance/shape", fonts: "appearance/type" })
    // an unknown or empty page opens the last one; "page/tab" opens a tab
    function open(page) {
        var parts = (aliases[page] || page).split("/")
        page = parts[0]
        if (parts.length > 1) showTab(page, parts[1])
        if (pages.some(p => p.id === page)) currentPage = page
        highlight = ""
        searchBar.text = ""
        visible = true
        Qt.callLater(() => nav.reveal(navCurrent))
    }
    function close() { visible = false }

    // the tab a tabbed page opens on: remembered for when it's built, and
    // shown now if it's open
    function showTab(pageId, tabId) {
        var pg = pages.find(p => p.id === pageId)
        if (!pg) return
        var t = {}
        for (var k in pane.pageTabs) t[k] = pane.pageTabs[k]
        t[pg.label] = tabId
        pane.pageTabs = t
        if (currentPage === pageId && pane.item && pane.item.tabs.some(x => x.id === tabId)) pane.item.tab = tabId
    }

    // the compositor closing it has to clear visible, or the next open()
    // would be a no-op
    onClosed: visible = false
    onVisibleChanged: if (visible) { chrome.keySink.forceActiveFocus(); Platform.refresh() }

    // the sidebar's groups, in order: how the desktop looks first, the
    // machine itself (the keys beside the keyboard), connections, apps, then
    // the clock and updates
    readonly property var groups: [
        { heading: "Look",        ids: ["appearance", "lockscreen", "notifications"] },
        { heading: "Device",      ids: ["display", "audio", "input", "keybinds", "devices", "power", "recording"] },
        { heading: "Connections", ids: ["network", "bluetooth", "vpn"] },
        { heading: "Apps",        ids: ["autostart", "filetypes", "shell"] },
        { heading: "System",      ids: ["datetime", "updates"] },
    ]
    // pages reached from another page, with the sidebar showing that one
    readonly property var subpages: ({ windowrules: "appearance" })
    readonly property string navCurrent: subpages[currentPage] || currentPage
    readonly property var pages: [
        { id: "network",       label: "Network",       icon: "󰤨", blurb: "Wi-Fi and the link",               source: "../settings/SettingsPageNetwork.qml" },
        { id: "vpn",           label: "VPN",           icon: "󰖂", blurb: "Proton over WireGuard",            source: "../settings/SettingsPageVpn.qml" },
        { id: "bluetooth",     label: "Bluetooth",     icon: "󰂯", blurb: "Adapter and devices",              source: "../settings/SettingsPageBluetooth.qml" },
        { id: "display",       label: "Display",       icon: "󰍹", blurb: "Resolution and scale",              source: "../settings/SettingsPageDisplay.qml" },
        { id: "audio",         label: "Sound",         icon: "󰕾", blurb: "Outputs and inputs",                source: "../settings/SettingsPageAudio.qml" },
        { id: "input",         label: "Keyboard & Mouse", icon: "󰌌", blurb: "Layouts, keys and pointer",      source: "../settings/SettingsPageInput.qml" },
        { id: "devices",       label: "Devices",       icon: "󰾰", blurb: "Phone, headset, USB and drives",    source: "../settings/SettingsPageDevices.qml" },
        { id: "power",         label: Platform.has("battery") ? "Battery & Idle" : "Power & Idle", icon: "󰂄", blurb: Session.hasLid ? "Profile, idle, sleep and the lid" : "Profile, idle and sleep", source: "../settings/SettingsPagePower.qml" },
        { id: "recording",     label: "Recording",     icon: "󰑋", blurb: "Screen and instant replay",         source: "../settings/SettingsPageRecording.qml" },
        { id: "appearance",    label: "Appearance",    icon: "󰏘", blurb: "Colour, shape, type, bar, panels, motion", source: "../settings/SettingsPageAppearance.qml" },
        { id: "lockscreen",    label: "Lock Screen",   icon: "󰌾", blurb: "Look and unlocking",                source: "../settings/SettingsPageLockScreen.qml" },
        { id: "notifications", label: "Notifications", icon: "󰂚", blurb: "Do Not Disturb, popups",            source: "../settings/SettingsPageNotifications.qml" },
        { id: "windowrules",   label: "Window Rules",  icon: "󰖲", blurb: "App rules and layouts",             source: "../settings/SettingsPageWindowRules.qml" },
        { id: "autostart",     label: "Login & Startup", icon: "󰐊", blurb: "Boot and what runs at login",     source: "../settings/SettingsPageAutostart.qml" },
        { id: "filetypes",     label: "Default Apps",  icon: "󰈔", blurb: "What opens what",                   source: "../settings/SettingsPageFileTypes.qml" },
        { id: "shell",         label: "Terminal",      icon: "󰆍", blurb: "Terminal app and aliases",          source: "../settings/SettingsPageShell.qml" },
        { id: "keybinds",      label: "Shortcuts",     icon: "󰘳", blurb: "Keybinds and presets",              source: "../settings/SettingsPageKeybinds.qml" },
        { id: "datetime",      label: "Date & Time",   icon: "󰥔", blurb: "Time zone and clock",               source: "../settings/SettingsPageDateTime.qml" },
        { id: "updates",       label: "Software Update", icon: "󰚰", blurb: "Checks, AUR and ignored",         source: "../settings/SettingsPageUpdates.qml" },
    ]
    readonly property var openPage: pages.find(p => p.id === currentPage) || null

    // --- the sidebar: what each page is set to now ---------------------------

    // only where it's cheap to know; a page without one shows what's inside
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: !!btAdapter && btAdapter.state === BluetoothAdapterState.Enabled
    readonly property var btConnected: btOn ? btAdapter.devices.values.filter(d => d.connected) : []

    function status(id) {
        switch (id) {
        case "network":
            if (Network.wired) return { text: "Wired · " + Network.wiredDevice }
            if (Network.ssid !== "") return { text: "Wi-Fi · " + Network.ssid, color: Theme.good }
            return { text: Network.powered ? "Not connected" : "Wi-Fi off" }
        case "bluetooth":
            if (!btAdapter) return { text: "No adapter" }
            if (!btOn) return { text: "Off" }
            return btConnected.length > 0
                ? { text: "On · " + btConnected.map(d => d.name).join(", "), color: Theme.good }
                : { text: "On" }
        case "audio":
            return Audio.ready
                ? { text: Audio.plainName(Audio.sink) + " · " + (Audio.muted ? "muted" : Audio.percent + "%") }
                : { text: "" }
        case "power": {
            var c = PpdProfile.choices.find(c => c.value === PpdProfile.profile)
            return { text: [c ? c.text : "", Battery.present ? Battery.percent + "%" : ""].filter(t => t).join(" · ") }
        }
        case "appearance": {
            var look = Looks.looks[Settings.look], style = Styles.get(Settings.style)
            return { text: [look ? look.name : Settings.look, style ? style.name : ""].filter(t => t).join(" · ") }
        }
        case "vpn":
            if (!Vpn.up) return { text: Vpn.servers.length > 0 ? "Off" : "" }
            if (Vpn.stalled) return { text: "No answer", color: Theme.alert }
            return { text: Vpn.currentName + (Vpn.port > 0 ? " · port " + Vpn.port : ""), color: Theme.good }
        case "devices": {
            if (Phone.connected || PhoneLink.connected)
                return { text: Phone.shownName + (Phone.mirroring ? " · on screen" : ""), color: Theme.good }
            if (PhoneLink.request) return { text: PhoneLink.request.name + " wants to pair", color: Theme.accent }
            if (Phone.unauthorized) return { text: "Phone waiting to be allowed" }
            var low = Peripherals.devices.find(d => Peripherals.isLow(d))
            if (low) return { text: low.name + " " + low.level + "%", color: Theme.alert }
            var on = Peripherals.devices.filter(d => d.level >= 0)
            return { text: on.map(d => d.name + " " + d.level + "%").join(" · ") }
        }
        case "recording":
            if (Recorder.recording) return { text: "Recording now", color: Theme.alert }
            return { text: Settings.replayOn ? "Replay on · " + Recorder.lengthLabel(Settings.replaySeconds) : "Replay off" }
        case "notifications":
            return { text: Settings.notifDnd ? "Do Not Disturb on" : "" }
        case "shell":
            return { text: Settings.terminalApp.charAt(0).toUpperCase() + Settings.terminalApp.slice(1) }
        case "datetime":
            return { text: Settings.clock24 ? "24-hour" : "12-hour" }
        case "updates":
            return Updates.count > 0
                ? { text: Updates.count + (Updates.count === 1 ? " update ready" : " updates ready"), color: Theme.accent }
                : { text: Updates.lastChecked ? "Up to date" : "" }
        }
        return { text: "" }
    }
    // the devices' properties, which plainName() reads to shorten the
    // output's name, only arrive while something tracks them
    PwObjectTracker { objects: root.visible ? Audio.devices : [] }

    readonly property var navGroups: groups.map(g => ({
        heading: g.heading,
        items: g.ids.map(id => {
            var p = pages.find(p => p.id === id), st = status(id)
            return { id: id, icon: p.icon, label: p.label,
                     line: st.text || "", lineColor: st.text && st.color ? st.color : Theme.subtext }
        })
    }))

    function select(pageId) {
        highlight = ""
        currentPage = pageId
        // a page's field may have had focus; give Escape back to the window
        chrome.keySink.forceActiveFocus()
    }

    // --- search ------------------------------------------------------------

    readonly property string query: searchBar.text.trim()
    readonly property var index: SettingsIndex.build(pages, { lid: Session.hasLid,
        touchpad: Platform.has("touchpad"), fingerprint: Platform.has("fingerprint"),
        charging: Platform.has("charge-modes"), backlight: Platform.has("backlight"),
        battery: Platform.has("battery") })
    // what the arrow keys walk: the pages, or what matched
    readonly property var rows: query === ""
        ? pages.map(p => ({ page: p.id, label: p.label, blurb: p.blurb, icon: p.icon, isPage: true }))
        : SettingsIndex.search(index, query, 30).map(e => ({
            page: e.page, label: e.label, icon: e.icon, isPage: e.isPage,
            blurb: SettingsIndex.path(e),
            entry: e }))
    // the hit the arrow keys are on; only drawn while the bar has focus
    property int cursor: 0
    readonly property bool searchFocused: searchBar.focused

    function focusSearch() { searchBar.forceFocus() }

    // with no query the arrows open the next page in the sidebar's order
    // at once; with one they walk the hits
    readonly property var order: groups.reduce((a, g) => a.concat(g.ids), [])
    function moveCursor(delta) {
        if (query === "") {
            var i = order.indexOf(navCurrent)
            highlight = ""
            currentPage = order[(i + delta + order.length) % order.length]
            nav.reveal(currentPage)
            return
        }
        if (rows.length === 0) return
        cursor = (cursor + delta + rows.length) % rows.length
        list.reveal(cursor)
    }

    function activate(row) {
        if (row.isPage) select(row.page)
        else reveal(row.entry)
        searchBar.text = ""
        chrome.keySink.forceActiveFocus()
    }

    // opens the result's page and hands it the setting (highlight first, so
    // a fresh page has it on load)
    function reveal(entry) {
        // on a tabbed page, the tab named by the entry's section
        showTab(entry.page, entry.section.toLowerCase())
        highlight = entry.label
        if (currentPage === entry.page) {
            if (pane.item) pane.item.highlight = ""
            if (pane.item) pane.item.highlight = entry.label
        } else {
            currentPage = entry.page
        }
    }

    // where the open page sits, for the title bar: its group, the page (a
    // sub-page under its parent) and the tab it's on
    readonly property string crumbs: {
        var g = groups.find(g => g.ids.indexOf(navCurrent) >= 0)
        var parts = g ? [g.heading] : []
        var nav = pages.find(p => p.id === navCurrent)
        if (nav) parts.push(nav.label)
        if (navCurrent !== currentPage && openPage) parts.push(openPage.label)
        var it = pane.item
        if (it && it.tabs && it.tabs.length > 0) {
            var t = it.tabs.find(x => x.id === it.tab)
            if (t) parts.push(t.label)
        }
        return parts.join(" › ")
    }

    WindowChrome {
        id: chrome
        window: root
        // from a sub-page, back to its parent first
        goBack: () => {
            if (!root.subpages[root.currentPage]) return false
            root.select(root.subpages[root.currentPage])
            return true
        }

        // `/` anywhere in the window, as long as no page field is typing:
        // the sink only sees keys nothing more local wanted, same as Escape
        Keys.onPressed: event => {
            if (event.text === "/") {
                root.focusSearch()
                event.accepted = true
            }
        }
    }

    // --- title bar, with the search in it ----------------------------------

    WindowHeader {
        id: header
        window: root
        title: "Settings"
        subtitle: root.crumbs
        linked: !!root.subpages[root.currentPage]
        onBack: root.select(root.subpages[root.currentPage])
    }

    // --- the panel: the pages (or what the search matched), then the page --

    WindowPanel {
        anchors.top: header.bottom
        anchors.topMargin: Theme.spaceXl
        x: Theme.windowPad
        width: root.width - Theme.windowPad * 2
        // the window's real size (a Font Size change leaves the window as is)
        height: root.height - y - Theme.windowPad

        Item {
            id: side
            x: Theme.panelPad
            y: Theme.panelPad
            width: Theme.fit(260)
            height: parent.height - Theme.panelPad * 2

            // the search, over the pages
        FlyoutInput {
            id: searchBar
            width: parent.width
            echoPassword: false
            glyph: "󰍉"
            placeholder: "Search settings"
            hints: focused ? ["↑↓", "Enter"] : ["/"]

            onTextChanged: root.cursor = 0
            onDownPressed: root.moveCursor(1)
            onUpPressed: root.moveCursor(-1)
            onTabPressed: root.moveCursor(1)
            onBackTabPressed: root.moveCursor(-1)
            onAccepted: {
                if (root.rows.length > 0 && root.query !== "") root.activate(root.rows[root.cursor])
            }
            // first clear the query, then leave the bar; the window's own
            // Escape closes it after that
            onEscapePressed: {
                if (text !== "") text = ""
                else chrome.keySink.forceActiveFocus()
            }
        }

            WindowSidebar {
                id: nav
                visible: root.query === ""
                anchors.top: searchBar.bottom
                anchors.topMargin: Theme.spaceM
                anchors.bottom: parent.bottom
                width: parent.width
                groups: root.navGroups
                current: root.navCurrent
                onSelected: id => root.select(id)
            }

            // what the search matched, under a count
            Item {
                visible: root.query !== ""
                anchors.top: searchBar.bottom
                anchors.topMargin: Theme.spaceM
                anchors.bottom: parent.bottom
                width: parent.width

                FlyoutHeading {
                    id: listHeading
                    width: parent.width - Theme.scrollGutter
                    text: root.rows.length === 1 ? "1 RESULT" : root.rows.length + " RESULTS"
                }

                Text {
                    anchors.top: listHeading.bottom
                    anchors.topMargin: Theme.spaceL
                    x: Theme.spaceL
                    visible: root.rows.length === 0
                    text: "Nothing matches"
                    color: Theme.subtext
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontSmall
                }

                Flickable {
                    id: list
                    anchors.top: listHeading.bottom
                    anchors.topMargin: Theme.spaceS
                    anchors.bottom: parent.bottom
                    width: parent.width - Theme.scrollGutter
                    contentHeight: listCol.implicitHeight
                    interactive: contentHeight > height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    // keep the arrow keys' row on screen
                    function reveal(i) {
                        var row = rowRepeater.itemAt(i)
                        if (!row) return
                        if (row.y < contentY) contentY = row.y
                        else if (row.y + row.height > contentY + height) contentY = row.y + row.height - height
                    }

                    Column {
                        id: listCol
                        width: list.width
                        spacing: 0

                        Repeater {
                            id: rowRepeater
                            model: root.query !== "" ? root.rows : []

                            SettingsSectionRow {
                                required property var modelData
                                required property int index
                                icon: modelData.icon
                                label: modelData.label
                                blurb: modelData.blurb || ""
                                current: root.searchFocused && root.cursor === index
                                onHovered: if (root.searchFocused) root.cursor = index
                                onClicked: root.activate(modelData)
                            }
                        }
                    }
                }

                ScrollBar {
                    anchors.right: parent.right
                    anchors.top: list.top
                    height: list.height
                    flickable: list
                }
            }
        }

        // the hairline between the pages and the page
        Rectangle {
            id: split
            x: side.x + side.width + Theme.panelPad
            y: Theme.panelPad
            width: Theme.borderWidth
            height: parent.height - Theme.panelPad * 2
            color: Theme.stroke
        }

        Item {
            x: split.x + split.width + Theme.panelPad + Theme.spaceS
            y: Theme.panelPad
            width: parent.width - x - Theme.panelPad
            height: parent.height - Theme.panelPad * 2

            // the page's icon and name, large, over its own description
            WindowPageTitle {
                id: pageTitle
                icon: root.openPage ? root.openPage.icon : ""
                actions: pane.item ? pane.item.actions : null
                // a sub-page under its parent's name
                label: !root.openPage ? ""
                    : root.subpages[root.currentPage] ? root.pages.find(p => p.id === root.subpages[root.currentPage]).label + " › " + root.openPage.label
                    : root.openPage.label
            }

            // the open page; built fresh on each switch
            Loader {
                id: pane
                // sections folded on this window's pages (FlyoutHeading),
                // kept across page switches and dropped with the window
                property var foldedSections: []
                // the tab each tabbed page was left on (SettingsPage.tabs)
                property var pageTabs: ({})
                anchors.top: pageTitle.bottom
                anchors.topMargin: Theme.spaceXs
                anchors.bottom: parent.bottom
                width: parent.width
                active: root.visible && root.openPage !== null
                // built off the render loop, so the window maps at once and
                // the page lands a moment later instead of holding up both
                asynchronous: true
                onLoaded: {
                    if (!item) return
                    item.titled = false
                    if (root.highlight !== "") item.highlight = root.highlight
                }
                source: root.openPage ? root.openPage.source : ""
            }
            Connections {
                target: pane.item
                function onGoTo(pageId) { root.select(pageId) }
                // a changed Appearance setting, on whichever tab
                function onShowSetting(label) {
                    // an Appearance setting; the few that moved to another
                    // page (the notification popups) are found by name
                    var e = root.index.find(x => !x.isPage && x.label === label && x.page === "appearance")
                        || root.index.find(x => !x.isPage && x.label === label)
                    if (e) root.reveal(e)
                }
            }
        }
    }
}
