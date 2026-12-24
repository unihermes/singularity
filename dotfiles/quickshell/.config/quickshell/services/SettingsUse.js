// Which settings do nothing as things are set now: ones the style leaves no
// room for (Roundness on a square one), and ones another choice idles (the
// clock's format unless it's Custom). Settings.unused is this for the live
// settings. A field on the Settings pages hides while its key is here
// (SettingsField.useKey), and search leaves it out (SettingsIndex `key`).

.pragma library
.import "Styles.js" as Styles

// the launcher layouts that size to their results (Rows shown)
var rowLayouts = ["list", "grid", "preview", "spotlight", "home", "bar"]
// the launcher layouts the Position setting places; the rest have their own place
var placedLayouts = ["list", "grid", "preview", "spotlight", "home"]

// s: Settings, or the same names. Returns { key: true }, a style's own
// options (Styles.js `options`) under their ids.
function unused(s) {
    var st = Styles.get(s.style), out = {}
    if (!st) return out
    function idle(when, keys) { if (when) keys.forEach(k => out[k] = true) }
    function shown(k) { return s.widgetVisible(k) }
    var modules = Styles.resolve(s).moduleStyle

    // the style
    idle(!!st.square, ["radius"])
    idle(s.plain || st.shadow === "none", ["shadows"])
    idle(s.plain || !st.lines, ["heavyLines"])
    idle(s.plain || !!st.glass, ["gradient"])
    idle(s.plain, ["barStyle", "glow"])
    idle(!s.plain && s.barStyle !== "full", ["corners"])
    idle(modules === "bare", ["lit"])
    idle(s.style === "solid" && modules !== "filled", ["tint"])
    idle(!s.dockOn, ["dockPosition", "autohide", "panel"])

    // colours: the wallpaper's palette brings its own
    var wall = s.colourMode === "wallpaper"
    idle(wall, ["accent", "paletteBase", "paletteBar", "palettePanel", "paletteSurface", "paletteOverlay",
                "paletteBorder", "paletteMuted", "paletteSubtext", "paletteText", "paletteBright"])
    idle(!wall, ["colourScheme"])

    // windows
    idle(s.windowRounding !== "own", ["windowRadius"])
    var bare = s.windowBorderWidth === "0"
    idle(bare, ["windowBorderFocused", "windowBorderUnfocused"])
    idle(bare || s.windowBorderFocused !== "custom", ["windowBorderFocusedHex"])
    idle(bare || s.windowBorderUnfocused !== "custom", ["windowBorderUnfocusedHex"])

    // headings
    idle(s.headingMark === "", ["headingMarkColour"])
    idle(s.headingMark === "shape-tab", ["headingRule"])

    // the bar and its modules
    idle(!["volume", "brightness", "battery"].some(shown) || (s.plain && !st.textBar), ["levelNumbers"])
    idle(s.widgetOrder("centre").filter(shown).length < 2, ["centreAnchor"])
    idle(!shown("windows") && !shown("tray") && s.workspaceStyle !== "apps", ["iconTint"])
    idle(!shown("workspaces"), ["workspaceStyle"])
    idle(!shown("workspaces") || s.workspaceStyle !== "names", ["workspaceNames"])
    idle(!shown("windows"), ["windowStyle", "windowIconSize", "windowIconPadding"])
    // ALT+Tab reaching every workspace takes the bar's list with it (Theme.windowScope)
    idle(!shown("windows") || s.altTabScope === "all", ["windowScope"])
    idle(!shown("clock"), ["clockStyle", "clockIsland"])
    idle(!shown("clock") || s.clockStyle !== "custom", ["clockFormat"])
    idle(!shown("visualizer"), ["vizShown", "musicTitle", "vizHideSilent"])
    idle(!shown("visualizer") || !s.vizShown, ["vizStyle", "vizBars"])
    idle(!shown("tray"), ["trayDrawer"])
    idle(!shown("tray") || s.trayHidden.length === 0, ["trayHidden"])

    // panels
    idle(s.islandActive, ["levelStyle"])
    idle(placedLayouts.indexOf(s.launcherLayout) === -1, ["launcherPosition"])
    idle(rowLayouts.indexOf(s.launcherLayout) === -1, ["launcherRows"])
    idle(s.overviewBackdrop !== "dim" && !s.altTabBlur, ["scrim"])

    // motion
    idle(s.animTime === 0, ["animWindows", "animWorkspaces", "animShell", "windowAnim", "flyoutAnim"])

    // the other pages
    idle(!s.replayOn, ["replaySeconds"])
    idle(!s.vpnFull, ["vpnKillSwitch"])
    return out
}
