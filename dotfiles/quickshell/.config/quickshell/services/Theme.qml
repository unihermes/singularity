// The one stylesheet: colour, type, shape, spacing and motion for the whole
// shell. Layers, most specific wins: the look (Looks.js), what Appearance
// sets (Settings, the style in Styles.js), and the semantic roles here.
// Components use roles (hoverFill, not overlay), the type scale, row(),
// sp()/named steps and dur(); never their own hex, font or pixel sizes.

pragma Singleton

import Quickshell
import QtQuick
import "Looks.js" as Looks
import "Styles.js" as Styles

Singleton {
    id: root

    // --- the look ------------------------------------------------------------

    readonly property string lookName: Looks.looks[Settings.look] ? Settings.look : Looks.fallback
    readonly property var look: Looks.looks[lookName]

    // what the style and its dials decide (Styles.resolve)
    readonly property var resolved: Styles.resolve({
        style: Settings.style, styleOptions: Settings.styleOptions, radius: Settings.radius, barStyle: Settings.barStyle,
        barHeight: Settings.barHeight, spacing: Settings.spacing, seeThrough: Settings.seeThrough, shadows: Settings.shadows,
        heavyLines: Settings.heavyLines, flyoutAnim: Settings.flyoutAnim, barChips: Settings.barChips,
        plain: Settings.plain })
    // the style in force
    readonly property string style: resolved.styleName
    readonly property string controlStyle: resolved.controlStyle
    // Terminal's bar: plain modules, on an accent block while open, the
    // levels written out over their fill (VOL 21%), and every filled
    // background short of the bar's height (blockHeight)
    readonly property bool textBar: resolved.textBar
    // Plain (Shape) over any style: a classic flat desktop. Styles.resolve
    // gives bare chips, flush flyouts, no shadows and hairlines; here the
    // bar runs full width with levels as text, rows in panels go unframed,
    // and shaded grounds and glow are off.
    readonly property bool plain: Settings.plain
    // one of the style's own options, on or off
    function opt(id) { return Styles.has(Settings.styleOptions, id) }

    // The look's ramp, with Appearance's per-role overrides in grayscale,
    // or the wallpaper's palette in wallpaper mode.
    readonly property var gray: {
        var p = look.palette, out = {}
        for (var r in p) {
            var v = Settings["palette" + r.charAt(0).toUpperCase() + r.slice(1)]
            out[r] = v ? v : p[r]
        }
        return out
    }
    readonly property var roles: Settings.colourMode === "wallpaper" && Wallpaper.palette
        ? Wallpaper.palette : gray

    // --- palette: the ramp, darkest to brightest ------------------------------

    readonly property color base:    roles.base
    readonly property color bar:     roles.bar
    // the flyouts' ground, a step above the bar
    readonly property color panel:   roles.panel
    readonly property color surface: roles.surface
    readonly property color overlay: roles.overlay
    readonly property color border:  roles.border
    readonly property color muted:   roles.muted
    // under Glass the dim text is drawn over the wallpaper, so it's pulled
    // most of the way to the main text colour to stay legible
    readonly property color subtext: glass ? Qt.tint(roles.subtext, Qt.rgba(text.r, text.g, text.b, 0.65))
        : roles.subtext
    readonly property color text:    roles.text
    readonly property color bright:  roles.bright

    // a light theme overall, told by base's lightness
    readonly property bool isLight: base.hslLightness > 0.5

    // status hues never follow the wallpaper, so they always read
    readonly property color good:    Settings.colourGood || look.good
    readonly property color alert:   Settings.colourAlert || look.alert

    // the look's one hue, for marks (ticks, focus, current item); the
    // wallpaper's bright in wallpaper mode
    readonly property bool hasAccent: Settings.accent !== "" && Settings.colourMode !== "wallpaper"
    readonly property color accent: hasAccent ? Settings.accent : bright

    // --- semantic colours -----------------------------------------------------
    // named for the state; components prefer these over the ramp

    // emphasised text: values, titles, hovered labels
    readonly property color textStrong:    bright
    // a row or button under the pointer
    readonly property color hoverFill:     overlay
    // a bare chip under the pointer or open on a see-through bar (Glass, the
    // taskbar): a wash of the foreground, which an opaque grey would clash with
    readonly property bool washed: glass || moduleTaskbar
    readonly property color washHover:  isLight ? Qt.rgba(0, 0, 0, 0.07) : Qt.rgba(1, 1, 1, 0.09)
    readonly property color washActive: isLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(1, 1, 1, 0.16)
    // a ground's alpha where the blur can't frost it (a display scaled under
    // 1, looks.lua), lifted so it reads as frosted as elsewhere
    // and a shade deeper, as frost over the wallpaper would be
    function unfrostedTone(c) { return Qt.darker(c, 1.2) }
    function unfrosted(a) { return a + (1 - a) * 0.6 }
    // a smaller control under the pointer, or a chip/tab that's lit
    readonly property color hoverFillSoft: glass ? washHover : surface
    readonly property color selectedFill:  glass ? washActive : overlay
    readonly property color selectedStroke: hasAccent ? accent : muted
    // text on an accent fill: white unless the accent is too bright (by
    // perceived brightness), or as Appearance pins it. Not named onAccent:
    // QML reads on<Name> as a signal handler.
    readonly property color textOnAccent: Settings.accentText === "white" ? "#ffffff"
        : Settings.accentText === "dark" ? "#111111"
        : 0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b > 0.65 ? "#111111" : "#ffffff"
    // the inner half of a double frame
    readonly property color frameStroke:   muted
    // a field's ground: inputs, key-capture boxes
    readonly property color fieldFill:     glass ? washHover : surface
    // Glass draws one light hairline instead of the ramp's border
    readonly property bool glass: resolved.glass
    // Ubuntu's Control Centre is laid out as GNOME's Quick Settings
    readonly property bool quickSettings: style === "ubuntu"
    // which home the Control Centre opens on: dashboard (Pane), strip
    // (Channel), console (Terminal), tabs (Solid), instrument (Double and
    // every style with none of its own); Glass and Ubuntu keep their own
    readonly property string ccHome: glass ? "glass" : quickSettings ? "quick"
        : ({ pane: "dashboard", channel: "strip", terminal: "console", solid: "tabs" })[style] || "instrument"
    readonly property color stroke: glass ? (isLight ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.14))
        : border
    readonly property color strokeHover:   muted
    readonly property color strokeFocus:   hasAccent ? accent : subtext
    // dim text, kept legible over a see-through ground and in Terminus' thin strokes
    readonly property color textDisabled:  glass || textBar ? subtext : muted
    readonly property color meterTrack:    glass ? washHover : textBar ? overlay : base
    readonly property color meterStroke:   glass ? stroke : surface
    // level colour: meters, sliders and the bar's level chips
    readonly property color meterFill:     Settings.levelColour === "good" ? good
        : Settings.levelColour === "text" ? text : accent
    readonly property color gaugeFill:     meterFill
    // text on a level-colour fill, chosen as textOnAccent is
    readonly property color textOnMeter: 0.299 * meterFill.r + 0.587 * meterFill.g + 0.114 * meterFill.b > 0.65 ? "#111111" : "#ffffff"
    // the dimming behind full-screen overlays
    readonly property color scrim:         Qt.rgba(0, 0, 0, Settings.scrim / 100)
    // the ground of flyouts, windows, cards and the bar (See-through)
    // Glass lifts dark palette colours into a neutral frost, leaving enough
    // opacity for text while letting the blurred background colour through.
    readonly property real panelOpacity: Math.min(1, resolved.opacity / 100 + (resolved.opacity < 100 ? (glass ? 0.18 : 0.06) : 0))
    function glassTone(c) {
        var frost = isLight ? c : Qt.tint(c, Qt.rgba(1, 1, 1, 0.14))
        return opt("tint") ? Qt.tint(frost, Qt.rgba(accent.r, accent.g, accent.b, 0.14)) : frost
    }
    readonly property color barTone: glass ? glassTone(bar) : bar
    readonly property color panelTone: glass ? glassTone(panel) : panel
    readonly property color panelFill:     Qt.rgba(panelTone.r, panelTone.g, panelTone.b, panelOpacity)
    // flyouts share the bar's ground, tone and opacity, so they read as one frosted material
    readonly property color flyoutFill: Qt.rgba(barTone.r, barTone.g, barTone.b, barOpacity * (glass ? 0.94 : 1))
    // Inner groups are a light wash over the frost, rather than another
    // opaque panel obscuring the wallpaper and the optional accent tint.
    readonly property color sectionFill: glass ? (isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.07)) : panelFill
    // Glass's glow option: lit things glow in the accent
    readonly property bool glow: glass && opt("glow") && !plain

    // --- type ------------------------------------------------------------------

    // One font for text and icons, always a non-Mono Nerd Font: "Mono"
    // squeezes every icon into one cell, so mixed icons look mismatched.
    readonly property string fontText: Fonts.resolve(Settings.fontFamily)
    readonly property string fontIcon: fontText
    // the Settings, System and Keybinds windows (`uiText` on the window) set
    // their text in the system font, at its own weights; the shell keeps fontText
    readonly property string fontUi: Fonts.resolve(Settings.systemFontFamily)
    Connections {
        target: Settings
        function onFontFamilyChanged() { Fonts.need(Settings.fontFamily) }
        function onSystemFontFamilyChanged() { Fonts.need(Settings.systemFontFamily) }
    }
    function isUi(w) { return !!w && w.uiText === true }
    function textFont(w) { return isUi(w) ? fontUi : fontText }
    function bodyWeight(w) { return isUi(w) ? Font.Normal : weightBody }
    function strongWeight(w) { return isUi(w) ? Font.Medium : weightStrong }

    // Font Size as a factor of 16px; every font size and text row goes
    // through fs(), so rows grow with their text.
    readonly property real fontScale: Settings.fontSize / Settings.fontSizeBase

    function fs(n) { return Math.round(n * fontScale) }

    // the bar's labels and icons, which follow Font size too
    function barFs(n) { return fs(n) }

    // The type scale, in pixels (rows are laid out in pixels too).
    readonly property int fontEyebrow:  fs(11)   // the spaced-out line over a window's title
    readonly property int fontCaption:  fs(12)   // a row's second line, key hints
    readonly property int fontSmall:    fs(14)   // headings, captions, secondary lines
    readonly property int fontBody:     fs(16)   // labels, values, chips, inputs
    readonly property int fontLead:     fs(18)   // a notification's title
    readonly property int fontIconSize: fs(16)   // Nerd Font glyphs inside rows
    readonly property int fontTitle:    fs(22)   // a flyout's headline figure (temperature)
    readonly property int fontHero:     fs(34)   // the one big glyph a flyout leads with

    // Section headings (FlyoutHeading), written in caps; title-case looks
    // lower them with heading().
    readonly property bool headingBold:    true
    readonly property bool headingUpper:   Settings.headingUpper
    readonly property real headingSpacing: headingUpper ? 1.2 : 0
    readonly property bool headingRule:    Settings.headingRule
    readonly property color headingColor:  subtext
    // drawn before every heading, "" for none, in its own colour; a
    // "shape-" mark draws a shape instead of text: "bar" an accent stroke,
    // "brackets" the label in brackets, "tab" the label in a notch of the
    // rule, "tag" the label on an accent pill ("text" otherwise)
    readonly property string headingShape: Settings.headingMark.indexOf("shape-") === 0
        ? Settings.headingMark.slice(6) : "text"
    readonly property string headingPrefix: headingShape === "text" ? Settings.headingMark : ""
    readonly property color headingMarkColor: Settings.headingMarkColour === "text" ? text
        : Settings.headingMarkColour === "muted" ? muted
        : hasAccent ? Qt.lighter(accent, 1.4) : subtext
    // the headings' size against body text
    readonly property int fontHeadingSize: Settings.headingSize === "larger" ? fs(18)
        : Settings.headingSize === "same" ? fontBody : fontCaption
    // acronyms title case leaves alone
    readonly property var headingKeep: ["AUR", "CPU", "GPU", "RAM", "MEM", "IP", "DND", "USB",
                                        "HDMI", "VPN", "UI", "SSD", "OS", "WIFI", "PC", "KDE"]
    // the windows' quiet headings: a capital to start, acronyms and names kept
    readonly property var sentenceNames: ({ "qbittorrent": "qBittorrent", "wi-fi": "Wi-Fi", "bluetooth": "Bluetooth",
        "proton": "Proton", "wireguard": "WireGuard", "hyprland": "Hyprland", "linux": "Linux", "windows": "Windows",
        "xkb": "XKB", "flatpak": "Flatpak", "steam": "Steam", "ghostty": "Ghostty" })
    function sentence(t) {
        var first = true
        return String(t).split(/(\s+)/).map(w => {
            if (/^\s*$/.test(w)) return w
            var named = sentenceNames[w.toLowerCase()]
            if (named) { first = false; return named }
            // a model or code (S2417DG, 2.4GHz): as written
            if (/\d/.test(w)) { first = false; return w }
            if (headingKeep.indexOf(w.replace(/[^A-Za-z]/g, "").toUpperCase()) !== -1) { first = false; return w.toUpperCase() }
            var lw = w.toLowerCase()
            if (first && /[a-z]/.test(lw)) { first = false; return lw.charAt(0).toUpperCase() + lw.slice(1) }
            return lw
        }).join("")
    }

    function heading(t) {
        if (headingUpper) return String(t).toUpperCase()
        return String(t).split(/(\s+)/).map(w => {
            if (headingKeep.indexOf(w.replace(/[^A-Za-z]/g, "").toUpperCase()) !== -1) return w.toUpperCase()
            var lw = w.toLowerCase()
            return lw.charAt(0).toUpperCase() + lw.slice(1)
        }).join("")
    }


    // --- shape -----------------------------------------------------------------

    readonly property int radius:      resolved.radius
    // Terminal: one corner for everything, with no steps in or out from it
    readonly property bool evenCorners: resolved.evenCorners
    // a floating bar or islands: concentric with the chips (or groups)
    // centred in it
    readonly property int barRadius: resolved.barRadius <= 0 ? 0
        : evenCorners ? radius
        : moduleGrouped ? groupRadius + Math.floor((barHeight - groupHeight) / 2)
        : resolved.barRadius + Math.floor((barHeight - moduleHeight) / 2)
    // one step in from the outer stroke, floored at 0
    readonly property int radiusInner: evenCorners ? radius : Math.max(0, radius - 2)
    // a page's blocks in Settings and System: section frames, the tab strip,
    // previews and the bars at a page's foot
    readonly property int sectionRadius: evenCorners ? radius : radius > 0 ? radius + 3 : 0
    // small controls inside a row: stepper buttons, drag handles
    readonly property int radiusSmall: evenCorners ? radius : Math.max(0, radius - 3)
    // one cell of a segmented level (Slider)
    readonly property int radiusCell: Math.min(fs(2), radiusSmall)
    // a pill, dot or capsule `size` px across: round only as far as Roundness
    function pill(size) { return Math.min(size / 2, radius) }
    // the corner of a shape `by` px inside one with corner `outer`, so the
    // two curves stay concentric
    function inside(outer, by) { return Math.max(0, outer - by) }
    // a card's or a row hover's corner: the nearest `cardRadius` an
    // ancestor sets (a panel whose rows sit unframed in its padding), else
    // radiusInner
    function cardRadius(item) {
        for (var p = item ? item.parent : null; p; p = p.parent)
            if (p.cardRadius !== undefined) return p.cardRadius
        return radiusInner
    }
    // "double": a second stroke inset; "single": the outer one; "none": no
    // stroke, the ground marks the edge
    readonly property string frameStyle: resolved.frameStyle
    readonly property bool frameDouble: frameStyle === "double"
    readonly property bool frameNone:   frameStyle === "none"
    // "channel": outer line, dark groove, inner line (Channel.qml)
    readonly property bool frameChannel: frameStyle === "channel"
    readonly property bool frameCustom: ["ruled", "bevel"].indexOf(frameStyle) !== -1 && !plain
    // "ruled": horizontal rules only, as a typeset table's: heavy ones above
    // and below a panel and under the bar, hairlines between sections and
    // under chips and controls
    readonly property bool frameRuled: frameStyle === "ruled" && !plain
    readonly property color ruleHeavy: subtext
    readonly property color bevelLight: Qt.lighter(surface, isLight ? 1.12 : 2)
    readonly property color bevelDark: Qt.darker(surface, isLight ? 1.6 : 2)
    // every style but None draws the plain outer stroke
    readonly property bool frameStroked: !frameNone
    // rows inside a panel are framed (SectionRuns) in every style but Ubuntu
    readonly property bool sectionFramed: style !== "ubuntu" && !plain
    // from a section frame's edge in to its ground, past its innermost line
    readonly property int sectionDepth: frameChannel ? channelWidth
        : frameDouble ? 2 + borderWidth : frameStroked ? borderWidth : 0
    // that innermost line's colour
    readonly property color sectionLine: frameChannel ? channelInner : frameDouble ? frameStroke : stroke

    // the channel's bands, outside in; channelWidth is all of them
    readonly property color channelOuter: Qt.tint(border, Qt.rgba(muted.r, muted.g, muted.b, 0.3))
    readonly property color channelGroove: base
    readonly property color channelInner: border
    readonly property int channelGrooveWidth: 1
    readonly property int channelWidth: borderWidth * 2 + channelGrooveWidth
    // the inside corner where a channel's width changes (grown flyouts)
    readonly property int channelFillet: 7
    // a panel's edge in to its section frames (FlyoutPanel, SectionRuns)
    readonly property int sectionInset: channelWidth + 2
    // a panel's outer corners (flyouts, toasts, the windows' and
    // Hyprland's): concentric with the sections inside, so a section is
    // never rounder than the panel around it. Square at Roundness 0.
    readonly property int panelFrameRadius: evenCorners ? radius : radius > 0 ? sectionRadius + sectionInset : 0
    // Hyprland's windows: rounded like the panels, bordered like the strokes,
    // unless Appearance's Desktop tab sets them its own way
    readonly property int windowRadius: Settings.windowRounding === "own" ? Settings.windowRadius : panelFrameRadius
    readonly property int windowBorderWidth: Settings.windowBorderWidth === "style" ? borderWidth
        : Number(Settings.windowBorderWidth)
    readonly property color windowBorderActive: Settings.windowBorderFocused === "text" ? text
        : Settings.windowBorderFocused === "custom" && Settings.windowBorderFocusedHex !== "" ? Settings.windowBorderFocusedHex
        : strokeFocus
    readonly property color windowBorderInactive: Settings.windowBorderUnfocused === "none" ? "transparent"
        : Settings.windowBorderUnfocused === "custom" && Settings.windowBorderUnfocusedHex !== "" ? Settings.windowBorderUnfocusedHex
        : border
    // their shadow: the style's (with Shadows on), none, or a set size
    readonly property string windowShadow: Settings.windowShadow === "style" ? (shadow === "hard" ? "small" : shadow)
        : Settings.windowShadow === "off" ? "none" : Settings.windowShadow
    // A control's stroke in a panel (chips, fields, steppers, cards): under
    // None only where a lit or focused state shows.
    function controlBorder(c) {
        if (frameCustom) return 0
        if (frameStroked) return borderWidth
        return Qt.colorEqual(c, stroke) || Qt.colorEqual(c, "transparent") ? 0 : borderWidth
    }
    function controlStroke(c) {
        if (frameChannel && Qt.colorEqual(c, stroke)) return channelOuter
        if (frameChannel && Qt.colorEqual(c, strokeHover)) return subtext
        return c
    }
    // under None a control with no ground gets the field's
    function controlFill(c) {
        return frameNone && Qt.colorEqual(c, "transparent") ? fieldFill : c
    }
    readonly property int borderWidth: resolved.borderWidth
    // how far the inner stroke sits inside a panel's outer one
    readonly property int frameInset:  3
    // how a list marks its current row: "tick" or "tint"
    readonly property string rowMark: controlStyle === "solid" ? "tint" : "tick"
    // the left-edge bar marking the current row in a list
    readonly property int indicatorWidth: 2
    readonly property int meterHeight: 6

    // --- spacing ---------------------------------------------------------------

    // Spacing on every gap and padding, Row height on rows
    readonly property real density: Settings.spacing / 100
    function sp(n) { return Math.round(n * density) }
    // a text-bearing row: scaled with the font and Row height
    readonly property real densityHalf: Settings.rowScale / 100
    function row(n) { return Math.round(fs(n) * densityHalf) }
    // a box that holds text: grows with roomy rows, never shrinks
    function fit(n) { return Math.round(fs(n) * Math.max(1, densityHalf)) }

    // the steps every gap and padding is picked from
    readonly property int spaceXs:  sp(2)
    readonly property int spaceS:   sp(4)
    readonly property int spaceM:   sp(6)
    readonly property int spaceL:   sp(8)
    readonly property int spaceXl:  sp(12)
    readonly property int spaceXxl: sp(16)
    // inside a flyout's frame, and inside a window's
    readonly property int panelPad:  sp(10)
    readonly property int windowPad: sp(16)
    // kept free beside a scrolling page for its ScrollBar
    readonly property int scrollGutter: sp(10)
    // the size Settings and System open at: fixed, scaled by Font Size only
    readonly property size windowSize: Qt.size(fs(1044), fs(755))
    // between a flyout and the screen edge it's clamped against
    readonly property int edgeMargin: 6

    // control heights, so controls side by side line up
    readonly property int rowHeight:      row(21)   // list rows, steppers
    readonly property int rowHeightDense: row(19)   // packed lists: packages, gauges, calendar days
    readonly property int rowHeightTall:  row(23)   // action rows, inputs
    readonly property int fieldHeight:    row(25)   // settings fields, section rows
    readonly property int chipHeight:     row(18)   // chips, segmented strips
    readonly property int controlSize:    chipHeight // square +/-, icon buttons
    // on/off switches (Switch.qml)
    readonly property int switchWidth:   row(28)
    readonly property int switchHeight:  row(16)
    readonly property int headingHeight: Math.max(fs(16), fontHeadingSize + 2)
    // the faint surface a window's framed panels sit on (WindowPanel.qml)
    readonly property color panelTint: Qt.rgba(surface.r, surface.g, surface.b, 0.35)
    // the scrim under a caption over an image
    readonly property color captionScrim: Qt.rgba(base.r, base.g, base.b, 0.75)
    // the column an icon sits in at the start of a row
    readonly property int iconCell:      fs(20)

    // --- motion ----------------------------------------------------------------

    // Every duration is one of these three steps, scaled by dur(); 0 makes
    // them instant. A look can opt out (its `motion` factor). They match
    // Hyprland's speeds in looks.lua: layers 100 ms, fades 150, windows and
    // workspaces 200.
    readonly property real animFactor: look.motion * Settings.animTime / 100 * Settings.animShell / 100
    function dur(ms) { return Math.round(ms * animFactor) }
    // colour, hover and small moves / panels and toasts appearing / meters
    // filling and big moves
    readonly property int durFast:   dur(100)
    readonly property int durMedium: dur(150)
    readonly property int durSlow:   dur(200)
    // the busy pulse's half-cycle; not scaled, it's a status signal
    readonly property int durPulse:  600

    // Hyprland's "singularity" bezier (0.22, 1, 0.36, 1) is OutQuint
    readonly property int ease: Easing.OutQuint

    // --- the bar ---------------------------------------------------------------

    // Bar geometry. Settings.set() is the one way to change these; flyouts
    // anchor to barHeight and icons size off it.
    readonly property string barPosition: Settings.barPosition
    readonly property int barHeight:  resolved.barHeight
    // Floating and Islands sit barMargin in from the screen edges (the
    // windows' edge gap); barExtent is where things anchored to the bar start.
    // Plain (Shape): the bar full width whatever the shape, flat, no
    // hairline, levels as text; and see `plain`
    readonly property bool barPlain:    plain
    readonly property bool barFloating: Settings.barStyle === "floating" && !barPlain
    readonly property bool barIslands:  Settings.barStyle === "islands" && !barPlain
    readonly property bool barFull:     !barFloating && !barIslands
    // Glass on a full-width bar: an open module's chip is the flyout's own
    // ground, running down into it (the chip draws nothing; the flyout outlines the neck)
    readonly property bool glassTab:    glass && !plain && barFull
    readonly property int barMargin:  barFull ? 0 : Settings.edgeGap
    readonly property int barExtent:  barHeight + barMargin * 2
    // between the bar's (or an island's) edge and its outermost module
    readonly property int barInset: barFloating ? spaceXs : barIslands ? spaceM
        : moduleGrouped ? channelWidth + 1 : 0
    // the workspace indicator and clock chip styles -- see Looks.js
    readonly property string workspaceStyle: Settings.workspaceStyle
    // what the Names style calls each workspace, "" where it has none
    readonly property var workspaceNames: Settings.workspaceNames.split(",").map(s => s.trim())
    readonly property string clockStyle: Settings.clockStyle
    // one format per clock style; thin spaces around the divider (a mono
    // space is too wide)
    // the two-line clock's text, a little over the bar's labels
    readonly property int stackLabelSize: Math.round(barLabelSize * 1.1)
    readonly property var clockFormats: ({
        stamp: "HH:mm:ss\u2009|\u2009MM/dd/yy",
        time:  "HH:mm",
        day:   "ddd d MMM\u2002HH:mm",
        long:  "dddd, MMMM d\u2002\u00b7\u2002HH:mm",
        seconds: "HH:mm:ss",
        stack: "HH:mm\nM/d/yyyy",
        iso:   "yyyy-MM-dd\u2002HH:mm",
        custom: Settings.clockFormat || "HH:mm",
    })
    // the Control Centre button's glyph
    readonly property var controlGlyphs: ({
        arch: "󰣇", menu: "󰍜", apple: "󰀵", windows: "󰖳", ubuntu: "󰕈", terminal: "󰆍",
    })
    readonly property string controlGlyph: controlGlyphs[Settings.controlIcon] || "󰣇"
    // the open-windows strip and app icons in the bar -- see Looks.js
    readonly property string windowStyle: Settings.windowStyle
    // ALT+Tab reaching every workspace widens the bar's strip too
    readonly property string windowScope: Settings.altTabScope === "all" ? "all" : Settings.windowScope
    readonly property string windowMark: resolved.windowMark
    readonly property string iconTint: Settings.iconTint
    // under panels and solid chips -- see Looks.js and flyouts/Shadow.qml
    readonly property string shadow: resolved.shadow
    // the bar's audio visualizer -- see Looks.js
    readonly property string vizStyle: Settings.vizStyle
    // a top-to-bottom shading on grounds -- see Looks.js
    readonly property bool gradient: Settings.gradient && !plain && !glass
    function shadeTop(c) { return Qt.tint(c, Qt.rgba(1, 1, 1, isLight ? 0.35 : 0.06)) }
    function shadeBottom(c) { return Qt.tint(c, Qt.rgba(0, 0, 0, isLight ? 0.06 : 0.12)) }
    // the weights text and its emphasis are set in -- see Looks.js
    readonly property int weightBody: Looks.fontWeights[fontText] === "bold" ? Font.Bold : Font.Normal
    readonly property int weightStrong: Font.Bold
    // section headings' face -- see Looks.js
    readonly property string fontHeading: fontText
    // the volume/brightness popup -- see Looks.js and LevelToast
    readonly property string levelStyle: Settings.levelStyle
    // the power menu -- see Looks.js and PowerMenu
    readonly property string powerStyle: Settings.powerStyle
    // behind the full-screen overlays (overview, ALT+Tab, the full
    // launcher, the power menu's row and list): dimmed, clear or solid
    readonly property color backdrop: Settings.overviewBackdrop === "solid" ? base
        : Settings.overviewBackdrop === "clear" ? "transparent" : scrim
    // the workspace overview -- see Looks.js and WorkspaceOverlay
    readonly property string overviewLayout: Settings.overviewLayout
    // the ALT+Tab switcher -- see Looks.js and AltTabSwitcher
    readonly property string altTabStyle: Settings.altTabStyle
    readonly property string altTabScope: Settings.altTabScope
    // between the bar's modules, and the room each gap takes with one
    readonly property string barSeparator: Settings.barSeparator
    readonly property int moduleSpacing: moduleGap + (barSeparator === "none" ? 0 : spaceL)
    // notification popups -- see Looks.js and NotificationCard
    readonly property string notifStyle: Settings.notifStyle
    readonly property bool launcherDetails: Settings.launcherDetails
    readonly property string launcherPosition: Settings.launcherPosition
    // the launcher -- see Looks.js and launcher/Launcher.qml
    readonly property string launcherLayout: Settings.launcherLayout
    // the launcher layouts the Position setting places; the rest have their own place
    readonly property bool launcherPlaced: ["list", "grid", "line", "spotlight", "home"].indexOf(launcherLayout) !== -1
    readonly property string flyoutAttach: resolved.flyoutAttach
    // how flyouts open and where they sit -- see Looks.js and FlyoutPanel
    readonly property string flyoutAnim: resolved.flyoutAnim
    // a Qt date format, 12-hour when Date & Time asks; every clock uses it
    function hours(fmt) {
        return Settings.clock24 ? fmt : fmt.replace(/HH:mm(:ss)?/g, "h:mm$1 AP")
    }
    readonly property string timeFormat: hours("HH:mm")
    // how the bar's chips are drawn -- see Looks.js
    readonly property string moduleStyle: resolved.moduleStyle
    // "grouped": each bar section is one channel holding bare chips
    readonly property bool moduleGrouped: moduleStyle === "grouped"
    // "taskbar": bare full-height slots, an accent rule on the open one
    readonly property bool moduleTaskbar: moduleStyle === "taskbar"
    // the styles whose open chip fills with the accent
    readonly property bool moduleOpenFill: moduleStyle === "filled" || textBar
    readonly property int groupHeight: moduleHeight + 2
    readonly property int groupRadius: radius > 0 ? radius + channelWidth : 0
    // "grown": a flyout hangs off its module's group, one outline round both
    readonly property bool flyoutGrown: flyoutAttach === "grown" && moduleGrouped && frameChannel
    // from the bar's screen edge to a flyout's near edge: flush lays the
    // box's stroke over the bar's edge line, floating leaves a gap
    readonly property real flyoutOffset: barHeight + barMargin - borderWidth
    // every bar flyout's width, before FlyoutPanel scales it by the font
    // and Flyout width
    readonly property int flyoutMenuWidth: 300
        + (flyoutAttach === "floating" ? spaceM + borderWidth : 0)
    // between a flyout's rows, and round its headings
    readonly property int flyoutSpacing: spaceS

    readonly property real barOpacity: panelOpacity
    // chips follow the bar's height, floored so the frame doesn't eat them
    readonly property int moduleHeight: moduleTaskbar ? barHeight : Math.max(18, barHeight - 6)
    // the tallest a bar chip's level fill is drawn
    readonly property int levelHeight: textBar ? moduleHeight : barHeight - 12
    readonly property int modulePadH:   sp(Math.max(0, Settings.modulePad + (moduleTaskbar ? 4 : glass ? -1 : 0)))
    // One open window's slot in the bar's strip, and the hover box's
    // height there and in the tray; slots sit flush, so neighbouring boxes
    // meet
    readonly property int windowIconSize: Math.min(moduleHeight - 8, barFs(Settings.windowIconSize))
    readonly property int windowIconPadding: sp(Settings.windowIconPadding)
    // how much the taskbar enlarges an app icon so its tile fills the slot:
    // MacTahoe and Rounded draw their tiles inside a 6% empty margin
    readonly property real appIconFill: /^(MacTahoe|Rounded)/.test(Settings.iconTheme) ? 1.13 : 1
    readonly property int iconSlotW:    windowIconSize + windowIconPadding * 2
    readonly property int iconHoverHeight: moduleStyle === "grouped" ? groupHeight - channelWidth * 2
        : textBar ? blockHeight : moduleTaskbar ? moduleHeight : moduleHeight - 2
    // a tray icon's slot, tighter than a window's
    readonly property int trayIconSize: barFs(moduleTaskbar ? 20 : 16)
    readonly property int traySlotW:    trayIconSize + spaceM
    // gap between adjacent modules, the same on both sides of the bar
    readonly property int moduleGap:    resolved.moduleGap
    // the gauge modules' shared width, so their fills compare
    readonly property int moduleWidth:  glass ? 40 : 54
    readonly property int levelChipWidth: glass && !plain ? sp(84) : moduleWidth
    // the taskbar's Start, search and Task View buttons, square
    readonly property int buttonWidth:  moduleTaskbar ? moduleHeight : glass ? moduleHeight + modulePadH * 2 : moduleWidth
    // the space inside the chip's frame, capped to it
    readonly property int iconSize:     Math.min(moduleHeight - (glass ? 4 : 8), barFs(Settings.barIconSize))
    // one size for every bar label (clock, media, counts), capped the same way
    readonly property int barLabelSize: textBar ? Math.min(moduleHeight - 4, barFs(14.4)) : Math.min(moduleHeight - 8, barFs(15))
    // a filled background in Terminal's bar
    readonly property int blockHeight: moduleHeight - 4
    // a level's fill under Terminal's light text: a pale colour is deepened
    function underText(c) {
        var l = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
        return l > 0.4 ? Qt.darker(c, l / 0.36) : c
    }
}
