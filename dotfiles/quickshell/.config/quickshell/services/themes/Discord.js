// Discord's theme. See Common.js.

.pragma library
.import "Common.js" as C

// Discord as an Equicord theme (Themes tab: Singularity), reloaded live.
// Colours: DiscordRecolor's sheet maps its variables onto Discord's; the
// _s ones outrank its own theme file if that's on too. Grounds as
// Gtk.js lays them out, the text ramp bright to muted, links and
// boosts a step brighter than the accent, warnings in it as Yazi.js's are.
// Layout: `sheet`, the repo's discord.css, drawn in the --n-*
// values: frames, corners and headings of the look and style, and the
// system font, as GTK and Qt apps get. discord.css carries
// HorizontalServerList's sheet, which turns the server list along the top.
function css(theme, font, sheet) {
    var rgb = c => Math.round(c.r * 255) + ", " + Math.round(c.g * 255) + ", " + Math.round(c.b * 255)
    var lifted = C.mixColor(theme.accent, theme.bright, 0.4)
    var popup = theme.isLight ? theme.panel : theme.overlay
    var recolor = {
        settingsicons: "1",
        font: '"' + font + '", sans-serif',
        accentcolor: rgb(theme.accent), accentcolor2: rgb(lifted), linkcolor: rgb(lifted),
        mentioncolor: rgb(theme.accent), warningcolor: rgb(theme.accent),
        successcolor: rgb(theme.good), dangercolor: rgb(theme.alert),
        framecolor: rgb(theme.border) + ", 1",
        textbrightest: rgb(theme.bright), textbrighter: rgb(theme.text),
        textbright: rgb(C.mixColor(theme.text, theme.subtext, 0.5)), textdark: rgb(theme.subtext),
        textdarker: rgb(C.mixColor(theme.subtext, theme.muted, 0.5)), textdarkest: rgb(theme.muted),
        backgroundcode: rgb(theme.base), backgroundaccent: rgb(theme.surface),
        backgroundprimary: rgb(theme.panel), backgroundsecondary: rgb(theme.bar),
        backgroundsecondaryalt: rgb(C.mixColor(theme.bar, theme.base, 0.5)),
        backgroundtertiary: rgb(theme.base),
        backgroundfloating: rgb(popup),
    }
    // the panel frame (PanelFrame): a line, and in Double a gap and
    // an inner line
    var bw = theme.borderWidth
    var edge = theme.frameStroked ? bw : 0
    var gutter = theme.frameDouble ? theme.frameInset : 0
    var inner = theme.frameDouble ? bw : 0
    var px = n => n + "px"
    // a colour with its alpha (Glass's strokes are see-through), where
    // hex() would read #aarrggbb's first six as a colour
    var css = c => c.a < 1 ? C.rgba(c, Math.round(c.a * 100) / 100) : C.hex(c)
    // the grounds at the style's opacity (Glass, See-through), so the
    // window shows through them as the shell's panels do; the base
    // between the panels at half that. Window transparency in Equicord
    // lets it through the window too.
    var o = theme.panelOpacity
    var see = (c, a) => css(theme.alpha(c, a))
    // the heading mark: theme.headingPrefix's text, or its shape drawn
    // with the --n-mark-* boxes either side of the label
    var shape = theme.headingShape
    var shell = {
        base: see(theme.base, o < 1 ? o / 2 : 1), bar: C.hex(theme.bar), panel: css(theme.panelFill),
        surface: see(theme.surface, o),
        // Glass's glow: lit things (the open channel and server, the
        // message box while typing) glow in the accent
        glow: theme.glow ? "0 0 8px " + C.rgba(theme.accent, 0.7) : "none",
        popup: C.hex(popup), muted: C.hex(theme.muted), subtext: C.hex(theme.subtext),
        bright: C.hex(theme.bright), accent: C.hex(theme.accent), "on-accent": C.hex(theme.textOnAccent),
        hover: C.hex(theme.hoverSolid), selected: C.hex(theme.selectedSolid),
        stroke: C.rgba(theme.stroke, theme.stroke.a),
        "section-line": C.rgba(theme.sectionLine, theme.sectionLine.a),
        heading: C.hex(shape === "tag" ? theme.textOnAccent : theme.headingColor), mark: C.hex(theme.headingMarkColor),
        "mark-text": shape === "text" ? JSON.stringify(theme.headingPrefix)
            : shape === "brackets" ? '"["' : shape === "tag" ? "none" : '""',
        "mark-end": shape === "brackets" ? '"]"' : shape === "tab" ? '""' : "none",
        "mark-gap": shape === "text" ? (theme.headingPrefix ? "1ch" : "0")
            : shape === "tag" ? "0" : px(theme.spaceM),
        "mark-w": shape === "bar" ? px(bw * 3) : shape === "tab" ? px(theme.spaceL) : "auto",
        "mark-h": shape === "bar" || shape === "tab" ? "1em" : "auto",
        "mark-fill": shape === "bar" ? C.hex(theme.headingMarkColor)
            : shape === "tab" ? "linear-gradient(" + css(theme.stroke) + ", " + css(theme.stroke)
                + ") center / 100% " + px(bw) + " no-repeat" : "transparent",
        "mark-radius": shape === "bar" ? px(bw * 1.5) : "0",
        "mark-notch": px(shape === "tab" ? bw : 0),
        "tag-fill": shape === "tag" ? C.hex(theme.accent) : "transparent",
        "tag-pad": shape === "tag" ? px(theme.spaceS) : "0",
        "heading-case": theme.headingUpper ? "uppercase" : "none",
        "heading-spacing": px(theme.headingSpacing),
        rule: px(theme.headingRule ? bw : 0),
        font: '"' + font + '"',
        bw: px(bw), edge: css(theme.frameLine),
        "edge-w": px(edge), gutter: px(gutter), "gutter-fill": "transparent",
        "inner-w": px(inner), inner: css(theme.frameStroke),
        depth: px(edge + gutter + inner),
        gap: px(theme.spaceS),
        radius: px(theme.radius), "radius-inner": px(theme.radiusInner),
        "radius-section": px(theme.sectionRadius), "radius-panel": px(theme.panelFrameRadius),
    }
    var lines = ["/**", " * @name Singularity",
        " * @description The shell's look. " + C.GENERATED,
        " * @author Singularity", " */", "",
        "@import url(https://mwittrien.github.io/BetterDiscordAddons/Themes/DiscordRecolor/DiscordRecolor.css);",
        "", ":root {"]
    for (var k in recolor) lines.push("  --" + k + "_s: " + recolor[k] + ";")
    for (k in shell) lines.push("  --n-" + k + ": " + shell[k] + ";")
    lines.push("}", "", ".theme-dark, .theme-light, .theme-amoled, .visual-refresh {",
        "  --radius-xs: " + px(theme.radiusSmall) + ";",
        "  --radius-sm: " + px(theme.radius) + ";",
        "  --radius-md: " + px(theme.sectionRadius) + ";",
        "  --radius-lg: " + px(theme.panelFrameRadius) + ";",
        "  --radius-xl: " + px(theme.panelFrameRadius) + ";",
        "  --focus-primary: " + C.hex(theme.accent) + ";",
        "  --scrollbar-thin-thumb: " + C.hex(theme.border) + ";",
        "  --scrollbar-auto-thumb: " + C.hex(theme.border) + ";",
        "  --scrollbar-thin-track: transparent;",
        "  --scrollbar-auto-track: transparent;",
        "}", "",
        "::selection {",
        "  background-color: " + C.hex(theme.accent) + ";",
        "  color: " + C.hex(theme.textOnAccent) + ";",
        "}", "")
    return lines.join("\n") + "\n" + sheet
}
