// Which OS boots (systemd-boot's default, or Windows' own firmware entry
// first in BootOrder, via install.sh's singularity-boot helper and pkexec;
// shown only with a second OS), the kernel (one Start entry per OS, its
// kernels picked under it), a one-off restart into
// another OS or the BIOS, ly's autologin (singularity-autologin, asks for
// the password), and what runs at login: ~/.config/autostart and the opt-in
// /etc/xdg/autostart entries (autostart.sh has the rules). Services are
// systemd user units, not this page.

import Quickshell
import Quickshell.Io
import QtQuick
import "../services"
import "../flyouts"

SettingsPage {
    id: page

    sectioned: true
    // every row showing; the headings still fold their sections
    essentialRows: 0

    title: "Login & Startup"
    description: "What starts when the PC boots and when you log in."

    Component.onCompleted: {
        Autostart.refresh()
        bootRead()
        autologinRead()
    }

    // --- boot ------------------------------------------------------------------

    readonly property string bootHelper: "/usr/local/lib/singularity/singularity-boot"
    // [{ id, text, icon }]: the OSes that boot, in menu order -- not the
    // firmware setup, the EFI default loader or the power entries -- one per
    // OS however many kernels it has, then "windows" for Windows' own firmware
    // entry on another disk
    property var bootEntries: []
    // [{ id, text, icon, version }]: the kernels of the Linux with more than
    // one, as their entries; empty with one kernel
    property var kernels: []
    property string bootDefault: ""
    // what's running now, to say so under the choice
    property string bootSelected: ""
    property bool bootBusy: false

    function bootRead() { bootReader.running = true }

    // the OS's logo (Nerd Font), by entry id and title
    function bootIcon(id, title) {
        var t = (id + " " + title).toLowerCase()
        if (/windows/.test(t)) return "󰖳"
        if (/osx|macos/.test(t)) return "󰀵"
        if (/arch|cachyos/.test(t)) return "󰣇"
        if (/fedora/.test(t)) return "󰣛"
        if (/ubuntu/.test(t)) return "󰕈"
        if (/debian/.test(t)) return "󰣚"
        return "󰌽"
    }

    // the OS's name, without the kernel version systemd-boot adds to tell
    // entries apart ("Arch Linux (7.3.7-2-cachyos)" is "Arch Linux")
    function bootName(e) {
        if (e.id === "auto-windows") return "Windows"
        if (e.id === "auto-osx") return "macOS"
        return (e.title || e.showTitle || e.id).replace(/\s*\([^)]*\)\s*$/, "").replace(/\.(efi|conf)$/, "")
    }

    // a Linux entry's kernel, by its id, title, version and image
    function kernelOf(e) {
        var t = [e.id, e.title, e.showTitle, e.version, e.linux].join(" ").toLowerCase()
        var v = (String(e.version || e.showTitle || "").match(/\d+\.\d+(\.\d+)?/) || [""])[0]
        if (/cachyos/.test(t)) return { text: "CachyOS", icon: "󱐋", version: v }
        if (/-lts\b|\blts\b/.test(t)) return { text: "LTS", icon: "󰒃", version: v }
        if (/-zen\b|\bzen\b/.test(t)) return { text: "Zen", icon: "󰚀", version: v }
        if (/hardened/.test(t)) return { text: "Hardened", icon: "󰒘", version: v }
        return { text: "Stock", icon: "󰣇", version: v }
    }

    function entryText(id) {
        var k = kernels.find(b => b.id === id)
        if (k) return k.text + " kernel"
        return (bootEntries.find(b => b.id === id) || { text: id }).text
    }

    Process {
        id: bootReader
        command: ["sh", "-c", "[ -x " + page.bootHelper + " ] && exec pkexec " + page.bootHelper + " list"]
        stdout: StdioCollector {
            onStreamFinished: {
                // line 1: bootctl's entries; line 2: Windows' firmware entry
                var lines = text.trim().split("\n")
                var list, fw
                try { list = JSON.parse(lines[0]) } catch (e) { list = [] }
                try { fw = JSON.parse(lines[1]) } catch (e) { fw = {} }
                if (!Array.isArray(list)) list = []
                var oses = list.filter(e => e.type !== "loader" && e.type !== "auto" || /^auto-(windows|osx)$/.test(e.id))
                // fallback images stay in the boot menu (hold Space), off this page
                var full = oses.filter(e => !/fallback/i.test(e.id + " " + (e.title || "")))
                if (full.length > 0) oses = full
                var d = oses.find(e => e.isDefault), s = oses.find(e => e.isSelected)

                // entries of one OS name are its kernels: one Start entry,
                // standing for the kernel that boots by default (or runs now)
                var entries = [], kernels = []
                oses.forEach(e => {
                    var name = page.bootName(e)
                    var same = oses.filter(o => page.bootName(o) === name)
                    if (same.length > 1 && !/^auto-/.test(e.id)) {
                        if (same[0] !== e) return
                        var pick = same.find(o => o === d) || same.find(o => o === s) || same[0]
                        entries.push({ id: pick.id, text: name, icon: page.bootIcon(pick.id, name) })
                        if (kernels.length === 0)
                            kernels = same.map(o => Object.assign({ id: o.id }, page.kernelOf(o)))
                        return
                    }
                    entries.push({ id: e.id, text: name, icon: page.bootIcon(e.id, name) })
                })
                var fwWindows = fw.windows === true && !oses.some(e => e.id === "auto-windows")
                if (fwWindows) entries.push({ id: "windows", text: "Windows", icon: "󰖳" })
                page.bootEntries = entries
                page.kernels = kernels
                page.bootDefault = fwWindows && fw.first ? "windows" : d ? d.id : ""
                page.bootSelected = s ? s.id : ""
            }
        }
    }

    Process {
        id: bootWriter
        stderr: StdioCollector { id: bootErr }
        onExited: code => {
            page.bootBusy = false
            var e = bootErr.text.trim()
            var name = page.entryText(page.bootDefault)
            if (code === 0) page.say(name + (page.kernels.some(k => k.id === page.bootDefault)
                                             ? " from the next boot" : " starts from now on"), false)
            // 126/127: pkexec was dismissed or refused
            else page.say("Not changed" + (e ? ": " + e : ""), true)
            page.bootRead()
        }
    }

    function bootSet(id) {
        bootBusy = true
        bootDefault = id
        bootWriter.command = ["pkexec", bootHelper, "default", id]
        bootWriter.running = true
    }

    // --- signing in at boot ---------------------------------------------------

    readonly property string autologinHelper: "/usr/local/lib/singularity/singularity-autologin"
    // whether the helper is there at all, so the switch only shows with ly
    property bool autologinAvailable: false
    // ly logs this user in at boot -- you, or someone else ("" when off)
    property string autologinUser: ""
    readonly property bool autologinOn: autologinUser === Quickshell.env("USER")
    property bool autologinBusy: false

    function autologinRead() { autologinReader.running = true }

    Process {
        id: autologinReader
        command: ["sh", "-c", "[ -x " + page.autologinHelper + " ] && grep -E '^auto_login_(user|session) = ' /etc/ly/config.ini"]
        stdout: StdioCollector {
            onStreamFinished: {
                var kv = {}
                text.split("\n").forEach(l => {
                    var m = l.match(/^(auto_login_\w+) = (.*)$/)
                    if (m) kv[m[1]] = m[2].trim()
                })
                page.autologinAvailable = "auto_login_user" in kv
                var on = kv.auto_login_user && kv.auto_login_user !== "null"
                    && kv.auto_login_session && kv.auto_login_session !== "null"
                page.autologinUser = on ? kv.auto_login_user : ""
            }
        }
    }

    Process {
        id: autologinWriter
        stderr: StdioCollector { id: autologinErr }
        onExited: code => {
            page.autologinBusy = false
            var e = autologinErr.text.trim()
            if (code === 0) page.say(page.autologinOn ? "Asks for the password at boot again"
                                                      : "Starts without a password from the next boot", false)
            // 126/127: pkexec was dismissed or refused
            else page.say("Not changed" + (e ? ": " + e : ""), true)
            page.autologinRead()
        }
    }

    function autologinSet(on) {
        autologinBusy = true
        autologinWriter.command = ["pkexec", autologinHelper, on ? "on" : "off"]
        autologinWriter.running = true
    }

    Connections {
        target: Autostart
        function onWrote(message, isError) { page.say(message, isError) }
    }

    // an icon name or path from a desktop entry, as an image source
    function iconSource(icon) {
        if (!icon) return ""
        return icon.startsWith("/") ? "file://" + icon : Apps.iconPath(icon, true)
    }

    // an autostart entry's icon: its own, else the installed app's it
    // starts (apps that write their own entry often leave Icon= out)
    function entryIcon(entry) {
        var own = iconSource(entry.icon)
        if (own !== "") return own
        var app = Apps.appFor(entry.file, entry.exec, entry.name)
        return app && app.icon ? iconSource(app.icon) : ""
    }

    // the user units that are enabled, to say which package entries one of
    // them already covers (xdg-user-dirs.desktop and xdg-user-dirs.service)
    property var units: []
    Process {
        running: true
        command: ["systemctl", "--user", "list-unit-files", "--state=enabled", "--no-legend", "--plain"]
        stdout: StdioCollector {
            onStreamFinished: page.units = text.split("\n").map(l => l.split(/\s+/)[0]).filter(u => u !== "")
        }
    }
    function unitFor(entry) {
        var u = entry.file.replace(/\.desktop$/, ".service")
        return units.indexOf(u) >= 0 ? u : ""
    }

    // One entry: its icon, what it is, what it runs, the switch, and Remove
    // for the user's own.
    component Entry: SettingsField {
        id: row
        required property var entry

        image: page.entryIcon(entry)
        label: entry.name
        // the command is the honest answer to "what is this", and for an
        // entry with no Comment it is the only one available
        hint: entry.scope === "system" && page.unitFor(entry) !== "" ? "Already run by " + page.unitFor(entry)
            : (entry.runnable ? "" : "Unavailable here · ") + (entry.comment !== "" ? entry.comment : entry.exec)

        // no verticalCenter here: the control slot takes its height from
        // childrenRect (a binding loop); centring inside the Row is fine
        Row {
            anchors.right: parent.right
            spacing: Theme.spaceM

            Switch {
                anchors.verticalCenter: parent.verticalCenter
                checked: row.entry.enabled
                // an entry whose TryExec is gone, or that asks for a desktop
                // this isn't, would never run however it is set
                enabled: row.entry.runnable && !AtomicFileWrite.busy
                onToggled: Autostart.setEnabled(row.entry, !row.entry.enabled)
            }

            FlyoutChip {
                visible: row.entry.scope === "user"
                text: "Remove"
                confirmText: "Remove " + row.entry.name + "?"
                enabled: !AtomicFileWrite.busy
                onClicked: Autostart.remove(row.entry)
            }
        }
    }

    // the Start entry standing for the kernels: the one that boots by
    // default, else the one running
    readonly property string linuxEntry: (bootEntries.find(b => kernels.some(k => k.id === b.id)) || { id: "" }).id
    // Start's choice: a kernel entry stands for its OS's entry
    readonly property string startCurrent: kernels.some(k => k.id === bootDefault) ? linuxEntry : bootDefault
    function osText(id) {
        return (bootEntries.find(b => b.id === (kernels.some(k => k.id === id) ? linuxEntry : id)) || { text: id }).text
    }

    readonly property bool bootSection: bootEntries.length > 1 || kernels.length > 1 || Session.rebootTargets.length > 0
        || autologinAvailable

    FlyoutHeading {
        visible: page.bootSection
        text: "WHEN THE PC STARTS"
    }

    SettingsField {
        visible: page.bootEntries.length > 1
        label: "Start"
        hint: page.bootSelected === "" ? "Boots straight in, no menu"
            : "Running " + page.osText(page.bootSelected) + " now"

        FlyoutSegmented {
            visible: page.bootEntries.length <= 3
            anchors.right: parent.right
            fill: false
            model: page.bootEntries.map(b => ({ value: b.id, text: b.text, icon: b.icon }))
            current: page.startCurrent
            enabled: !page.bootBusy
            onPicked: v => { if (v !== page.startCurrent) page.bootSet(v) }
        }
        SettingsDropdown {
            visible: page.bootEntries.length > 3
            anchors.right: parent.right
            width: Theme.fit(220)
            model: page.bootEntries.map(b => b.id)
            labelFor: v => (page.bootEntries.find(b => b.id === v) || { text: v }).text
            glyphFor: v => (page.bootEntries.find(b => b.id === v) || { icon: "" }).icon
            current: page.startCurrent
            enabled: !page.bootBusy
            onPicked: v => { if (v !== page.startCurrent) page.bootSet(v) }
        }
    }

    // Which kernel the Linux above boots with; shown with more than one
    SettingsField {
        visible: page.kernels.length > 1
        label: "Kernel"
        hint: {
            var run = page.kernels.find(k => k.id === page.bootSelected)
            var next = page.kernels.find(k => k.id === page.bootDefault)
            var now = run ? "Running " + run.text + (run.version ? " " + run.version : "") : ""
            if (next && run && next !== run) return now + " · " + next.text + " from the next boot"
            return now !== "" ? now : "CachyOS is tuned for desktop responsiveness; Stock is Arch's own"
        }

        FlyoutSegmented {
            anchors.right: parent.right
            fill: false
            model: page.kernels.map(k => ({ value: k.id, text: k.text, icon: k.icon }))
            current: page.linuxEntry
            enabled: !page.bootBusy
            onPicked: v => { if (v !== page.bootDefault) page.bootSet(v) }
        }
    }

    // Once only, then back to the default above: Session.rebootInto, the
    // same as the Control Centre's Reboot chevron
    SettingsField {
        visible: Session.rebootTargets.length > 0
        label: "Restart into"
        hint: "Just this once"

        Row {
            anchors.right: parent.right
            spacing: Theme.spaceS

            Repeater {
                model: Session.rebootTargets

                FlyoutChip {
                    required property var modelData
                    icon: modelData.icon
                    text: modelData.label
                    confirmText: "Restart now?"
                    onClicked: Session.rebootInto(modelData.act)
                }
            }
        }
    }

    SettingsField {
        visible: page.autologinAvailable
        label: "Sign in at boot"
        hint: page.autologinUser !== "" && !page.autologinOn
                ? "Off for you; boots straight in as " + page.autologinUser
            : page.autologinOn ? "Boots straight to the desktop; logging out still asks"
            : "Asks for your password at the greeter"

        Switch {
            anchors.right: parent.right
            checked: !page.autologinOn
            enabled: !page.autologinBusy
            onToggled: page.autologinSet(!page.autologinOn)
        }
    }

    Item {
        visible: page.bootSection
        width: 1
        height: Theme.spaceM
    }

    // --- at login ------------------------------------------------------------

    FlyoutHeading { text: "AT LOGIN" + (Autostart.userEntries.length > 0 ? "  " + Autostart.userEntries.length : "") }

    Repeater {
        model: Autostart.userEntries
        Entry {
            required property var modelData
            entry: modelData
        }
    }

    // Add an app…: a search and the matching apps under it, a click adding
    // one, as Add a rule… and Other network… open in place.
    property bool adding: false
    property string query: ""
    // the apps not already starting at login, best matches first
    readonly property var matches: adding
        ? Apps.list(query).filter(a => !Autostart.userEntries.some(e => e.file === a.id + ".desktop"))
        : []
    readonly property int shownMatches: 6

    FlyoutRow {
        label: "Add an app…"
        note: Autostart.loaded && Autostart.userEntries.length === 0 ? "nothing of yours yet" : ""
        trailing: "󰐕"
        highlighted: page.adding
        onActivated: {
            page.adding = !page.adding
            page.query = ""
            search.text = ""
            if (page.adding) Qt.callLater(search.forceFocus)
        }
    }

    SettingsIndent {
        visible: page.adding

        Item {
            width: parent.width
            height: search.implicitHeight

            FlyoutInput {
                id: search
                anchors.left: parent.left
                anchors.right: cancel.left
                anchors.rightMargin: Theme.spaceM
                echoPassword: false
                glyph: "󰍉"
                placeholder: "Search apps"
                onTextChanged: page.query = text
                onAccepted: if (page.matches.length > 0) addRow.pick(page.matches[0])
                onEscapePressed: page.adding = false
            }
            FlyoutChip {
                id: cancel
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Cancel"
                onClicked: page.adding = false
            }
        }

        Repeater {
            id: addRow
            function pick(app) {
                Autostart.add(app)
                page.adding = false
            }
            model: page.matches.slice(0, page.shownMatches)

            FlyoutRow {
                required property var modelData
                leadingImage: page.iconSource(modelData.icon)
                leadingIcon: modelData.icon ? "" : "󰣆"
                label: modelData.name
                trailing: modelData.genericName || ""
                onActivated: addRow.pick(modelData)
            }
        }

        FlyoutRow {
            visible: page.matches.length > page.shownMatches
            enabled: false
            label: "and " + (page.matches.length - page.shownMatches) + " more; type to narrow"
        }
        FlyoutRow {
            visible: page.matches.length === 0
            enabled: false
            label: "No app matches"
        }
    }

    // --- from packages ---------------------------------------------------------

    // only entries that can run in this session, and not ones a systemd
    // unit already runs unless they're on
    readonly property var runnableEntries: Autostart.systemEntries.filter(e => e.runnable)
    readonly property var packageEntries: runnableEntries.filter(e => e.enabled || unitFor(e) === "")
    readonly property int leftOut: runnableEntries.length - packageEntries.length

    SettingsSubhead { caption: "FROM PACKAGES" }

    SettingsNote {
        text: "Off until you turn one on" + (page.leftOut > 0
            ? "  ·  " + page.leftOut + " left out, already run by a service" : "")
    }

    Repeater {
        model: page.packageEntries
        Entry {
            required property var modelData
            entry: modelData
        }
    }

    FlyoutRow {
        visible: Autostart.loaded && page.packageEntries.length === 0
        enabled: false
        label: "No package entries left to add"
    }
}
