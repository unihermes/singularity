// Appearance: one page, seven tabs in three groups by what they change
// (LOOK: Colour, Desktop, Type; LAYOUT: Shape, Bar, Panels; BEHAVIOUR:
// Motion), each under a preview of what it changes;
// a row that does nothing as things are set hides (Settings.unused). While
// anything differs from the baseline, ChangesBar floats at the page's foot
// (Review, Save as default, Reset), whose Show opens the tab a change is
// on; a changed field is marked and its mark resets it. Shell settings are
// Settings.qml (shared with the Control Centre); window settings go to
// hyprland.json, then a reload. Each tab's rows live in appearance/; this
// keeps what they reach through `page`.

import Quickshell
import Quickshell.Io
import QtQuick
import "../services/HyprTables.js" as HyprTables
import "../services"
import "../flyouts"
import "appearance"

SettingsPage {
    id: page

    title: "Appearance"
    sectioned: true
    footer: ChangesBar {}
    footerVisible: !Settings.isDefault

    // grouped by what they change: how it looks, how it is laid out, how it moves
    tabs: [
        { id: "colour",  label: "Colour",  icon: "󰏘", file: "ColourTab",  group: "LOOK" },
        { id: "desktop", label: "Desktop", icon: "󰸉", file: "DesktopTab", group: "LOOK" },
        { id: "type",    label: "Type",    icon: "󰛖", file: "TypeTab",    group: "LOOK" },
        { id: "shape",   label: "Shape",   icon: "󰠲", file: "ShapeTab",   group: "LAYOUT" },
        { id: "bar",     label: "Bar",     icon: "󰕰", file: "BarTab",     group: "LAYOUT" },
        { id: "panels",  label: "Panels",  icon: "󰕮", file: "PanelsTab",  group: "LAYOUT" },
        { id: "motion",  label: "Motion",  icon: "󰗘", file: "MotionTab",  group: "BEHAVIOUR" },
    ]

    // a small bar, flyout, launcher or windows, drawn by the shell's own
    // pieces, showing what the tab changes
    pinned: LivePreview {
        kind: ({ colour: "flyout", desktop: "windows", shape: "windows", type: "flyout", bar: "bar", panels: "launcher", motion: "windows" })[page.tab]
        picked: page.pickedModule
        hoverKey: page.hoverKey
        onPick: id => page.barModule = id
    }
    // Panels draws a picture beside each of its sections instead
    pinnedVisible: page.tab !== "panels"
    // the module picked on the Bar tab's preview, for its settings
    property string barModule: "workspaces"
    // the Control Centre's, always there, when the bar doesn't have that one
    readonly property string pickedModule: Settings.widgetVisible(barModule === "music" ? "visualizer" : barModule)
        ? barModule : "controlcentre"

    stickyColumn: rows.item || rows

    function label(v, key) { return Settings.choiceLabel(v, key) }

    // the field a control sits in, marked as holding `key` when it has a
    // default (Settings.defaults)
    function markField(control, key) {
        var f = control.parent ? control.parent.parent : null
        if (!f || f.isSettingsField !== true) return
        if (f.useKey === "") f.useKey = key
        if (f.defaultKey === "" && Settings.defaults[key] !== undefined) f.defaultKey = key
    }

    // --- the list of changes (ChangesBar) -------------------------------------

    // What each setting with a default is called on this page, for the list
    // of changes; the same as its field's label, so "Show" can find it
    readonly property var keyLabels: ({
        style: "Style", styleOptions: "Finish", radius: "Roundness", barStyle: "Bar shape", edgeGap: "Edge gaps",
        focusedOpacity: "Focused opacity", unfocusedOpacity: "Unfocused opacity",
        spacing: "Spacing", rowScale: "Row height",
        barHeight: "Height", barIconSize: "Icon size", modulePad: "Module padding",
        windowIconSize: "Window icon size", windowIconPadding: "Window icon padding",
        windowBorderWidth: "Border width", windowBorderFocused: "Focused border",
        windowBorderFocusedHex: "Focused colour", windowBorderUnfocused: "Unfocused border",
        windowBorderUnfocusedHex: "Unfocused colour", windowRounding: "Window corners",
        windowRadius: "Window rounding", windowShadow: "Window shadow", tabBar: "Tab bar",
        flyoutWidth: "Flyout width", launcherRows: "Rows shown", notifWidth: "Popup width",
        seeThrough: "See-through", scrim: "Overlay dimming", barSeparator: "Separators", barChips: "Bar chips", plain: "Plain",
        shadows: "Shadows", gradient: "Shaded grounds", heavyLines: "Heavy lines",
        headingUpper: "Case", headingRule: "Heading rule", headingMark: "Mark",
        headingMarkColour: "Mark colour", headingSize: "Heading size",
        fontFamily: "Font", fontSize: "Font size", windowAnim: "Window animation", animTime: "Animations", animWindows: "Window speed",
        animWorkspaces: "Workspace speed", animShell: "Shell speed", barPosition: "Position", dockPosition: "Dock position", workspaceStyle: "Workspaces",
        controlIcon: "Control Centre icon", clockStyle: "Clock", clockIsland: "Clock island", windowStyle: "Open windows", windowScope: "Windows shown",
        iconTint: "App icons", vizStyle: "Visualizer", vizBars: "Visualizer bars", vizShown: "Music visualizer", musicTitle: "Music title", vizHideSilent: "Hide when silent", levelNumbers: "Level numbers", flyoutAnim: "Flyouts open",
        launcherLayout: "Launcher layout", launcherPosition: "Launcher position",
        launcherDetails: "Launcher details", notifStyle: "Notification popups",
        altTabStyle: "Window switcher", altTabScope: "Switcher windows",
        overviewLayout: "Workspace overview",
        overviewBackdrop: "Backdrop", powerStyle: "Power menu", levelStyle: "Level popup",
        accent: "Accent", levelColour: "Level colour", accentText: "Text on the accent",
        colourGood: "Good", colourAlert: "Alert",
        paletteBase: "Base", paletteBar: "Bar", palettePanel: "Panel", paletteSurface: "Surface",
        paletteOverlay: "Overlay", paletteBorder: "Border", paletteMuted: "Muted",
        paletteSubtext: "Subtext", paletteText: "Text", paletteBright: "Bright",
    })
    readonly property var keyUnits: ({ radius: "px", edgeGap: "px", spacing: "%", rowScale: "%",
                                         barHeight: "px", barIconSize: "px", modulePad: "px",
                                         windowIconSize: "px", windowIconPadding: "px",
                                         flyoutWidth: "%", notifWidth: "px", windowRadius: "px", seeThrough: "%", scrim: "%",
                                         focusedOpacity: "%", unfocusedOpacity: "%",
                                         fontSize: "px", animTime: "%", animWindows: "%", animWorkspaces: "%", animShell: "%" })
    function valueText(k, v) {
        if (typeof v === "boolean") return v ? "on" : "off"
        if (typeof v === "number") return v + (keyUnits[k] || "")
        if (v === "") return Settings.hexKeys.indexOf(k) !== -1 ? page.label(Settings.look) + "'s own" : "none"
        return page.label(v, k)
    }

    // the tab showing's rows, built when it's picked
    Loader {
        id: rows
        width: parent ? parent.width : 0
        property string shown: ""
        function load() {
            var t = page.tabs.find(x => x.id === page.tab)
            if (!t || shown === t.id) return
            shown = t.id
            setSource("appearance/" + t.file + ".qml", { page: page })
        }
        Component.onCompleted: load()
    }
    onTabChanged: rows.load()

    // --- windows: looks.lua, and hyprland.json over it ------------------------

    // { "general": {key: {editable, value}}, "decoration.blur": ... }, a
    // table being null when the file doesn't have it
    property var conf: ({})
    readonly property var tablePaths: [["general"], ["decoration"], ["decoration", "blur"]]

    // Hyprland's own defaults, for keys the file leaves out
    readonly property var hyprDefaults: ({
        "general.gaps_in": 5,
        "decoration.dim_inactive": false, "decoration.blur.enabled": true,
        "decoration.dim_strength": 0.5, "decoration.blur.size": 8, "decoration.blur.passes": 1,
    })

    readonly property bool blurOn: hyprField(["decoration", "blur"], "enabled").value === true

    function hyprField(path, key) {
        var o = HyprLuaWrite.override(path, key)
        if (o !== undefined) return { editable: true, value: o }
        // looks.lua takes the style's blur from a state file
        if (path[1] === "blur" && Theme.windowBlur[key] !== undefined) return { editable: true, value: Theme.windowBlur[key] }
        var t = conf[path.join(".")]
        if (!t) return { editable: false, value: hyprDefaults[path.join(".") + "." + key] }
        var f = t[key]
        return f === undefined ? { editable: true, value: hyprDefaults[path.join(".") + "." + key], unset: true } : f
    }

    function reread() {
        luaFile.reload()
        luaFile.waitForJob()
        var src = luaFile.text()
        var out = {}
        tablePaths.forEach(p => out[p.join(".")] = src === "" ? null : HyprTables.readConfig(src, p))
        conf = out
        if (src === "") say("Couldn't read " + HyprLuaWrite.looksPath, true)
    }

    function setHypr(path, key, v, message) {
        HyprLuaWrite.setLocal([[path, key, v]], message, (ok, msg) => page.say(msg, !ok))
    }

    Component.onCompleted: {
        reread()
        // picks up fonts and themes installed since the shell started
        Fonts.refresh()
        DesktopThemes.refresh()
    }

    FileView {
        id: luaFile
        path: HyprLuaWrite.looksPath
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: if (!HyprLuaWrite.busy) page.reread()
    }

}
