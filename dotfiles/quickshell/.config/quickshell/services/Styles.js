// The Styles: each a complete way of drawing the chrome. resolve() turns
// Settings.style and its dials into everything Theme hands out (the look
// cards use it too). Each style:
//   frame    panel and chip strokes: channel, double, single, none,
//            ruled, bevel (StyleFrame.qml)
//   modules  bar chips: "grouped", "outline", "filled", "taskbar" ("bare" only
//            from Settings.barChips)
//   mark     the strip's focused window: "pill" or "ground"
//   shadow   what Shadows turns on: "none", "soft" or "hard"
//   controls optional shared control family (Capsule uses Solid's pills)
//   lines    whether it has strokes (Heavy lines)
//   attach   flyouts "grown", "floating", or "auto" (flush on a full bar)
//   anim     how flyouts open when left to the style
//   glass    grounds 30% more see-through, light hairline
//   square   every corner square
//   evenCorners  every part takes Roundness as it is, a panel no rounder than
//            the chips in it
//   textBar  a plain bar whose levels are words (Theme.textBar)
//   finish   the Finish switches picking it sets
//   options  its own switches { id, label, hint, on }; one with `key` stands
//            for a shared Finish setting (with `value`/`off`), the rest are
//            Settings.styleOptions ids read with Theme.opt(id)
//   layout   optional bar arrangement the style's option of that id turns on:
//            "taskbar" (centre moved right, clock last), "menubar" (the same,
//            with the open windows left to the Dock), "topbar" (its own
//            centre kept, the open windows left to the Dock) or "order" (its
//            own module order, nothing else)
//   bar      optional { left, centre, right }: the arrangement its layout
//            option turns on, every module named (the centre only what it
//            names; any left out joins the right), plus `hidden`, modules it
//            never shows. Modules only such an arrangement names
//            (Settings.styleOnlyWidgets) appear only under it
//   windows  optional { focusedOpacity, unfocusedOpacity }
//   terminalOpacity  optional: the terminal's background opacity in percent
//            (90 without it), which See-through lowers with the panels
//   settings optional stock values over `stock` below
// Controls draw per style too (Switch, Slider, FlyoutSegmented, FlyoutChip).
//
// A style owns every Appearance setting but the look's colours
// (Looks.colourKeys): picking it sets them all to its default, its stock
// (stockOf) unless Save as default replaced it (Settings.userDefaults).

.pragma library

var order = ["channel", "double", "glass", "pane", "ubuntu", "terminal", "solid", "capsule", "rail", "bevel"]

var styles = {
    // the shell's own: Ubuntu Mono, a groove round each bar group, and the
    // module order Bar Widgets keeps
    channel: {
        name: "Channel", hint: "Grooved bands; flyouts grow from the bar groups",
        frame: "channel", modules: "grouped", mark: "pill",
        shadow: "none", lines: true, attach: "grown", anim: "fade",
        finish: { barSeparator: "none", gradient: false, headingUpper: true, headingRule: true, headingMark: "//", clockIsland: true },
        // the bar, panels and motion as `stock`
        options: [],
        // solid windows; the terminal a touch see-through, as it always was
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 90,
    },
    // an instrument panel: narrow Iosevka, the readouts (workspaces, the
    // clock to the second, weather) at the left, the open windows centred
    // in viewfinder brackets
    double: {
        name: "Double", hint: "Outlined chips, a stroke inside each; the open windows centred",
        layout: "order",
        bar: {
            left: ["controlcentre", "workspaces", "clock", "weather"],
            centre: ["windows"],
            right: ["visualizer", "privacy", "recorder", "failed", "updates", "drives", "claude", "tray", "devices",
                    "bluetooth", "network", "volume", "brightness", "battery", "notifications", "desktop"],
        },
        settings: {
            fontFamily: "Iosevka Nerd Font", fontSize: 19, barHeight: 34, barIconSize: 17, modulePad: 7,
            workspaceStyle: "blocks", windowStyle: "viewfinder", clockStyle: "seconds", vizStyle: "rise",
            notifStyle: "compact", powerStyle: "list", levelStyle: "edge", launcherLayout: "home",
            windowAnim: "fold",
        },
        frame: "double", modules: "outline", mark: "pill",
        shadow: "none", lines: true, attach: "auto", anim: "drop",
        finish: { barSeparator: "none", gradient: false, headingUpper: true, headingRule: true, clockIsland: true },
        options: [
            { id: "order", label: "Double's module order", hint: "Readouts at the left, the open windows centred", on: true },
            { id: "lit", label: "Inner stroke always lit", hint: "Not only on the open chip", on: false },
            { key: "heavyLines", label: "Heavy lines", hint: "Every stroke 2px, windows' borders too", on: false },
            { key: "headingMark", value: "//", off: "", label: "// before headings", hint: "An accent // ahead of each heading", on: true },
        ],
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 90,
    },
    glass: {
        name: "macOS", hint: "A frosted menu bar and a floating Dock",
        frame: "single", modules: "bare", mark: "ground",
        shadow: "soft", lines: false, attach: "floating", anim: "scale", glass: true, layout: "menubar",
        // as the macOS menu bar: the app's name and menus by the logo, then
        // status items running to the clock
        bar: {
            left: ["controlcentre", "activeapp", "appmenu", "workspaces"],
            // as the menu bar reads: live indicators, background services,
            // the tray, media and weather, then the system controls with the
            // network and battery nearest the search, notifications and clock
            right: ["privacy", "recorder", "failed", "updates", "drives", "claude", "tray", "devices",
                    "visualizer", "weather", "bluetooth", "volume", "brightness", "network", "battery", "search",
                    "notifications", "clock"],
        },
        settings: {
            radius: 12, fontFamily: "Liberation Sans", fontSize: 16, controlIcon: "apple",
            barHeight: 28, barIconSize: 16, modulePad: 5, windowIconSize: 22,
            workspaceStyle: "dots", windowStyle: "icons", clockStyle: "long", launcherLayout: "spotlight",
            notifStyle: "compact", altTabStyle: "previews", overviewLayout: "strip", overviewBackdrop: "clear",
            powerStyle: "full", windowAnim: "zoom",
        },
        finish: { barSeparator: "none", gradient: false, headingUpper: false, headingRule: false, headingMark: "", clockIsland: false },
        options: [
            { id: "menubar", label: "Menu bar layout", hint: "Status and the clock packed at the right, apps in the Dock", on: true },
            { id: "dock", label: "Dock", hint: "A floating Dock of pinned and open apps along the bottom", on: true },
            { id: "autohide", label: "Auto-hide Dock", hint: "Slides away over the windows; point at the bottom edge to bring it back", on: true },
            { id: "blur", label: "Heavy blur", hint: "Grounds a further step see-through", on: true },
            { id: "tint", label: "Accent-tinted glass", hint: "The frost takes a little of the accent", on: false },
            { id: "glow", label: "Glow on accents", hint: "Lit switches, thumbs and chips glow", on: true },
        ],
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 80,
    },
    pane: {
        name: "Windows", hint: "A taskbar along the bottom: Start menu, search box, square flat tiles",
        // quicker, as a desktop OS's taskbar is
        settings: {
            fontFamily: "Noto Sans", fontSize: 16, barHeight: 44, barIconSize: 22, windowIconSize: 28, windowIconPadding: 8, modulePad: 1, controlIcon: "windows",
            workspaceStyle: "numbers", windowStyle: "icons", clockStyle: "stack", vizStyle: "line", altTabStyle: "previews",
            powerStyle: "list", levelStyle: "edge", windowAnim: "rise", launcherLayout: "start", animShell: 75, animWindows: 75,
        },
        frame: "single", modules: "taskbar", mark: "pill",
        shadow: "soft", lines: true, attach: "auto", anim: "drop", square: true, layout: "taskbar",
        // as the Windows taskbar: Start, the search box, Task View, then the
        // open windows; the tray, the clock and the Action Centre at the right
        bar: {
            left: ["controlcentre", "search", "taskview", "workspaces", "windows"],
            right: ["tray", "devices", "recorder", "privacy", "drives", "failed", "updates", "claude",
                    "visualizer", "weather", "bluetooth", "network", "battery", "clock", "notifications", "desktop"],
            // Windows keeps these in its flyouts, not the taskbar
            hidden: ["volume", "brightness"],
        },
        finish: { barSeparator: "none", gradient: false, headingUpper: false, headingRule: false, headingMark: "", clockIsland: false },
        options: [
            { id: "taskbar", label: "Taskbar layout", hint: "Start, search and Task View at the left; the clock at the right", on: true },
            { key: "barPosition", value: "bottom", off: "top", label: "Bar at the bottom", hint: "Along the screen's bottom edge", on: true },
            { key: "shadows", label: "Shadows", hint: "Soft shadows under flyouts", on: true },
        ],
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 90,
    },
    ubuntu: {
        name: "Ubuntu", hint: "A top bar with the clock in the middle and a dock down the side",
        // GNOME's top bar: Activities and the workspaces at the left, the
        // clock and its notifications in the middle, the status at the right
        bar: {
            left: ["controlcentre", "workspaces"],
            centre: ["clock", "notifications"],
            right: ["privacy", "recorder", "failed", "updates", "drives", "claude", "tray", "devices",
                    "visualizer", "weather", "bluetooth", "network", "volume", "brightness", "battery"],
        },
        settings: {
            radius: 12, fontFamily: "Ubuntu Nerd Font", fontSize: 17, controlIcon: "ubuntu",
            barHeight: 28, barIconSize: 15, modulePad: 8, windowIconSize: 20,
            workspaceStyle: "dots", windowStyle: "icons", clockStyle: "day", vizStyle: "line",
            launcherLayout: "activities", launcherPosition: "full", notifStyle: "compact",
            altTabStyle: "previews", overviewLayout: "grid", powerStyle: "list", levelStyle: "pill",
            windowAnim: "zoom", dockPosition: "left",
        },
        frame: "single", modules: "bare", mark: "ground", controls: "solid",
        shadow: "soft", lines: false, attach: "floating", anim: "scale", layout: "topbar",
        finish: { barSeparator: "none", gradient: false, headingUpper: false, headingRule: false, headingMark: "", clockIsland: false },
        options: [
            { id: "topbar", label: "Top bar layout", hint: "The clock in the middle, the status at the right, apps in the dock", on: true },
            { id: "dock", label: "Dock", hint: "Pinned and open apps down the side, Show Apps at the end", on: true },
            { id: "panel", label: "Panel mode", hint: "The dock runs the whole edge; off, it floats in the middle", on: true },
            { id: "autohide", label: "Auto-hide dock", hint: "Slides away over the windows; point at its edge to bring it back", on: false },
            { id: "statuspill", label: "Status pill", hint: "The network, sound and battery icons share one rounded pill", on: true },
            { id: "clockpill", label: "Clock pill", hint: "The clock rests in a rounded pill", on: true },
            { id: "corners", label: "Rounded corners", hint: "The screen's top corners curve in under the bar", on: true },
            { key: "shadows", label: "Shadows", hint: "Soft shadows under menus and the dock", on: true },
        ],
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 95,
    },
    // a stock status bar: Terminus, plain modules with no frames round them
    // and the levels in words (VOL 21%), the workspaces and windows at the
    // left and the status running to the date and time at the far right
    terminal: {
        name: "Terminal", hint: "Text mode: Terminus, a plain bar with its levels in words, [bracketed] headings, block meters, nothing animated",
        layout: "order",
        bar: {
            left: ["controlcentre", "workspaces", "windows"],
            centre: [],
            right: ["visualizer", "failed", "updates", "drives", "privacy", "recorder", "claude", "tray", "devices",
                    "network", "bluetooth", "volume", "brightness", "battery", "weather", "notifications", "clock", "desktop"],
        },
        settings: {
            radius: 4, fontFamily: "Terminess Nerd Font", fontSize: 20, headingSize: "same", controlIcon: "terminal",
            barHeight: 30, barIconSize: 15, modulePad: 8, windowIconSize: 16, spacing: 80, rowScale: 100, flyoutWidth: 115,
            workspaceStyle: "numbers", windowStyle: "icons", clockStyle: "iso", vizStyle: "dots",
            launcherLayout: "line", notifStyle: "compact", powerStyle: "list", levelStyle: "number",
            overviewBackdrop: "solid", windowAnim: "none", animShell: 25,
        },
        // Pane's check boxes, segmented meters and ruled choices read as a TUI's
        frame: "single", modules: "bare", mark: "pill", controls: "pane",
        shadow: "none", lines: true, attach: "auto", anim: "none", evenCorners: true, textBar: true,
        finish: { barSeparator: "none", gradient: false, headingUpper: true, headingRule: true, headingMark: "shape-brackets", clockIsland: false },
        options: [
            { id: "order", label: "Terminal's module order", hint: "A status line: the session at the left, the date and time last", on: true },
            { key: "headingMark", value: "shape-brackets", off: "", label: "[Bracketed] headings", hint: "Each heading's label in brackets", on: true },
            { key: "heavyLines", label: "Heavy lines", hint: "Every stroke 2px, windows' borders too", on: false },
        ],
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 100,
    },
    // chunky and roomy: Geist Mono on a tall bar, each workspace showing its
    // app, the time alone in the middle
    solid: {
        name: "Solid", hint: "Filled blocks, no strokes; the time alone in the middle",
        layout: "order",
        bar: {
            left: ["controlcentre", "workspaces", "windows"],
            centre: ["clock"],
            right: ["visualizer", "weather", "tray", "devices", "privacy", "recorder", "drives", "failed", "updates",
                    "claude", "bluetooth", "network", "volume", "brightness", "battery", "notifications", "desktop"],
        },
        settings: {
            radius: 10, fontFamily: "GeistMono Nerd Font", fontSize: 17, headingSize: "larger",
            barHeight: 38, barIconSize: 19, modulePad: 10, windowIconSize: 20, spacing: 115, rowScale: 105,
            workspaceStyle: "apps", windowStyle: "lift", clockStyle: "time", vizStyle: "rise", launcherLayout: "grid",
            notifStyle: "banner", altTabStyle: "previews", powerStyle: "full", windowAnim: "slide",
        },
        frame: "none", modules: "filled", mark: "ground",
        shadow: "soft", lines: false, attach: "floating", anim: "scale",
        finish: { barSeparator: "none", headingUpper: true, headingRule: false, headingMark: "", clockIsland: true },
        options: [
            { id: "order", label: "Solid's module order", hint: "The time alone in the middle, music and weather at the right", on: true },
            { key: "shadows", label: "Shadows", hint: "Soft shadows under chips and panels", on: true },
            { id: "tint", label: "Accent-tinted chips", hint: "The bar's chips take a little of the accent", on: false },
            { key: "gradient", label: "Shaded grounds", hint: "A faint shade down the bar and panels", on: false },
        ],
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 100,
    },
    // soft and airy: Cascadia Code on three islands, music and weather at
    // the left, the workspaces and windows in the middle, the clock with the
    // notifications at the right
    capsule: {
        name: "Islands", hint: "Rounded islands, soft sections and pill controls",
        layout: "order",
        bar: {
            left: ["controlcentre", "visualizer", "weather"],
            centre: ["workspaces", "windows"],
            right: ["tray", "devices", "privacy", "recorder", "drives", "failed", "updates", "claude",
                    "bluetooth", "network", "volume", "brightness", "battery", "clock", "notifications", "desktop"],
        },
        frame: "none", modules: "bare", mark: "ground", controls: "solid",
        shadow: "soft", lines: false, attach: "floating", anim: "scale",
        settings: {
            radius: 14, barStyle: "islands", fontFamily: "CaskaydiaCove Nerd Font", fontSize: 17,
            barHeight: 36, barIconSize: 18, modulePad: 9, windowIconSize: 20, spacing: 125, rowScale: 110,
            workspaceStyle: "dots", windowStyle: "liquid", clockStyle: "day", launcherLayout: "mosaic",
            notifStyle: "banner", altTabStyle: "previews", overviewLayout: "strip", powerStyle: "full", windowAnim: "zoom",
        },
        finish: { barSeparator: "none", gradient: false, headingUpper: false, headingRule: false, headingMark: "", clockIsland: true },
        options: [
            { id: "order", label: "Islands' module order", hint: "Music and weather left, the workspaces in the middle, the clock right", on: true },
            { key: "shadows", label: "Shadows", hint: "Soft shadows under islands and panels", on: true },
        ],
    },
    // typeset: Space Mono, rules as a printed table's (heavy above and below
    // a panel and under the bar, hairlines between sections and under each
    // chip, no sides), § before headings, Roman numeral workspaces, and a
    // masthead: the date and weather at the left, the workspaces centred
    rail: {
        name: "Ruled", hint: "Typeset: heavy rules top and bottom, hairlines between, no sides",
        layout: "order",
        bar: {
            left: ["controlcentre", "clock", "weather"],
            centre: ["workspaces"],
            right: ["windows", "visualizer", "privacy", "recorder", "failed", "updates", "drives", "claude", "tray",
                    "devices", "bluetooth", "network", "volume", "brightness", "battery", "notifications", "desktop"],
        },
        frame: "ruled", modules: "outline", mark: "pill",
        shadow: "none", lines: true, attach: "auto", anim: "fade", square: true,
        settings: {
            fontFamily: "SpaceMono Nerd Font", fontSize: 17, headingSize: "same", controlIcon: "menu",
            barHeight: 32, barIconSize: 17, modulePad: 9, windowIconSize: 17, spacing: 110, rowScale: 105,
            workspaceStyle: "roman", windowStyle: "glide", clockStyle: "long", vizStyle: "line",
            launcherLayout: "drawer", notifStyle: "full", powerStyle: "list", levelStyle: "number",
            overviewLayout: "strip", windowAnim: "fade",
        },
        finish: { barSeparator: "none", gradient: false, headingUpper: false, headingRule: true, headingMark: "§", clockIsland: false },
        options: [
            { id: "order", label: "Ruled's module order", hint: "A masthead: the date at the left, the workspaces centred", on: true },
            { key: "headingMark", value: "§", off: "", label: "§ before headings", hint: "A section sign ahead of each heading", on: true },
            { key: "barSeparator", value: "dot", off: "none", label: "Points between modules", hint: "A centred point between the bar's modules", on: false },
            { key: "heavyLines", label: "Heavy lines", hint: "Hairlines 2px and heavy rules 4px", on: false },
        ],
        windows: { focusedOpacity: 100, unfocusedOpacity: 100 },
        terminalOpacity: 95,
    },
    // a workstation's front panel: IBM Plex Mono, the open windows as task
    // buttons by the menu, the workspaces centred, the clock in the status
    // well at the right
    bevel: {
        name: "Bevel", hint: "Raised edges, recessed controls and crisp offset shadows",
        layout: "order",
        bar: {
            left: ["controlcentre", "windows"],
            centre: ["workspaces"],
            right: ["visualizer", "weather", "tray", "devices", "privacy", "recorder", "drives", "failed", "updates",
                    "claude", "bluetooth", "network", "volume", "brightness", "battery", "clock", "notifications", "desktop"],
        },
        frame: "bevel", modules: "outline", mark: "pill",
        shadow: "hard", lines: true, attach: "floating", anim: "drop",
        settings: {
            radius: 2, fontFamily: "BlexMono Nerd Font", fontSize: 17, controlIcon: "menu",
            barHeight: 32, barIconSize: 17, modulePad: 5, spacing: 90, rowScale: 95,
            workspaceStyle: "blocks", windowStyle: "inset", clockStyle: "time", vizStyle: "rise",
            launcherLayout: "bar", powerStyle: "row", levelStyle: "edge", windowAnim: "drop",
        },
        finish: { barSeparator: "none", gradient: false, headingUpper: true, headingRule: true, headingMark: "::", clockIsland: true },
        options: [
            { id: "order", label: "Bevel's module order", hint: "Task buttons by the menu, the workspaces centred, the clock at the right", on: true },
            { key: "shadows", label: "Shadows", hint: "Crisp offset shadows under panels and chips", on: true },
        ],
    },
}

function get(name) { return styles[name] }

// the stock values every style starts from, settings' units as in
// Settings.limits
var stock = {
    radius: 6,
    fontFamily: "UbuntuMono Nerd Font",
    fontSize: 16,
    headingSize: "smaller",
    animTime: 100,
    animWindows: 100,
    animWorkspaces: 100,
    animShell: 100,
    windowAnim: "popin",
    spacing: 100,
    rowScale: 100,
    barHeight: 32,
    barIconSize: 17,
    windowIconSize: 18,
    windowIconPadding: 3,
    modulePad: 6,
    windowRounding: "shell",
    windowRadius: 6,
    tabBar: "shell",
    flyoutWidth: 100,
    launcherRows: 8,
    notifWidth: 380,
    barStyle: "full",
    barPosition: "top",
    dockPosition: "bottom",
    seeThrough: 100,
    shadows: true,
    heavyLines: false,
    plain: false,
    workspaceStyle: "pills",
    controlIcon: "arch",
    clockStyle: "stamp",
    windowStyle: "icons",
    windowScope: "workspace",
    iconTint: "colour",
    vizStyle: "mirror",
    launcherLayout: "list",
    launcherPosition: "centre",
    launcherDetails: true,
    notifStyle: "full",
    altTabStyle: "previews",
    altTabScope: "all",
    altTabBlur: false,
    aiPlacement: "sidebar",
    overviewLayout: "grid",
    overviewBackdrop: "dim",
    powerStyle: "row",
    levelStyle: "pill",
}

// The edge gap each bar shape starts at: a full bar runs to the screen's
// edges and the windows meet it, a floating one leaves room all round.
var edgeGaps = { full: 0, floating: 10, islands: 10 }

// a style's stock default: `stock`, what picking it sets (finish, windows),
// then its own `settings`
function stockOf(name) {
    var out = { style: name }, k
    for (k in stock) out[k] = stock[k]
    var fin = finish(name)
    for (k in fin) out[k] = fin[k]
    var win = windows(name)
    for (k in win) out[k] = win[k]
    var own = get(name).settings || {}
    for (k in own) out[k] = own[k]
    if (out.edgeGap === undefined) out.edgeGap = edgeGaps[out.barStyle] || 0
    return out
}

var windowDefaults = { focusedOpacity: 100, unfocusedOpacity: 100 }

// the window opacity picking the style sets, with windowDefaults filled in
function windows(name) {
    var w = get(name).windows || {}, out = {}
    for (var k in windowDefaults) out[k] = w[k] !== undefined ? w[k] : windowDefaults[k]
    return out
}

// the settings that can draw a part their own way, at the value that
// leaves it to the style
var deferred = { barChips: "auto", flyoutAnim: "auto", windowBorderWidth: "style", windowShadow: "style" }

// what picking the style sets: Finish switches and styleOptions (ids on),
// and every part drawn its own way handed back to the style (`deferred`).
// A setting another style's option stands for is put back too, so leaving
// that style undoes it: a valued one (Pane's bar at the bottom) to its off
// value, a switch to its default.
function finish(name) {
    var st = get(name), out = {}
    for (var d in deferred) out[d] = deferred[d]
    for (var n in styles) {
        var others = styles[n].options
        for (var j = 0; j < others.length; j++) {
            var p = others[j]
            if (p.key && !(p.key in out)) out[p.key] = p.value !== undefined ? offValue(p) : p.on
        }
    }
    for (var k in st.finish) out[k] = st.finish[k]
    var ids = []
    for (var i = 0; i < st.options.length; i++) {
        var o = st.options[i]
        if (o.key) out[o.key] = o.value !== undefined ? (o.on ? o.value : offValue(o)) : o.on
        else if (o.on) ids.push(o.id)
    }
    out.styleOptions = ids.join(",")
    return out
}

// what an option with a `value` sets when it's off
function offValue(o) { return o.off !== undefined ? o.off : "none" }

function has(opts, id) { return (opts || "").split(",").indexOf(id) !== -1 }

// s: { style, styleOptions, radius, barStyle, barHeight, spacing, seeThrough, shadows, heavyLines, flyoutAnim,
//      barChips, plain }; barChips other than "auto" frames the bar's chips its own way under any
// style. Plain flattens any style: bare chips on a full bar, flyouts flush
// under it, no shadows, hairlines only (Theme.plain does the rest).
function resolve(s) {
    var st = styles[s.style]
    var modules = s.barChips && s.barChips !== "auto" ? s.barChips : s.plain ? "bare" : st.modules
    var attach = s.plain ? "flush"
        : st.attach === "auto" ? (s.barStyle === "full" ? "flush" : "floating") : st.attach
    var radius = st.square ? 0 : s.radius
    var see = st.glass ? (has(s.styleOptions, "blur") ? 0.6 : 0.7) : 1
    return {
        styleName: s.style,
        controlStyle: st.controls || s.style,
        frameStyle: st.frame,
        moduleStyle: modules,
        windowMark: st.mark,
        shadow: s.shadows && !s.plain ? st.shadow : "none",
        borderWidth: s.heavyLines && st.lines && !s.plain ? 2 : 1,
        radius: radius,
        barRadius: radius,
        flyoutAttach: attach,
        flyoutAnim: !s.flyoutAnim || s.flyoutAnim === "auto" ? st.anim : s.flyoutAnim,
        barHeight: s.barHeight,
        // the gap between bar modules follows Spacing, never closing up;
        // Glass's square chips sit flush
        moduleGap: modules === "taskbar" || st.glass ? 0 : Math.max(1, Math.round(2 * s.spacing / 100)),
        opacity: Math.round(s.seeThrough * see),
        terminalOpacity: Math.round((st.terminalOpacity || 90) * s.seeThrough / 100),
        glass: !!st.glass,
        textBar: !!st.textBar,
        evenCorners: !!st.evenCorners,
    }
}
