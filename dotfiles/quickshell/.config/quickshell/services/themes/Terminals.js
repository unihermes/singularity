// The terminals' colours (Alacritty, Ghostty), Neovim's, and the triples shell
// scripts draw with. See Common.js.

.pragma library
.import "Common.js" as C

var ANSI = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]

// the ANSI slots as a lightness ramp in the look's tones (normal: muted
// to text, bright: subtext to bright), in ANSI order
function ansiRamp(theme) {
    var normal = [C.hex(theme.surface)], bright = [C.hex(theme.border)]
    for (var i = 1; i < 7; i++) {
        normal.push(C.mix(theme.muted, theme.text, i / 7))
        bright.push(C.mix(theme.subtext, theme.bright, i / 7))
    }
    normal.push(C.hex(theme.text)); bright.push(C.hex(theme.bright))
    return { normal: normal, bright: bright }
}

function alacritty(theme) {
    var ramp = ansiRamp(theme)
    var q = s => '"' + s + '"'
    var lines = ["# " + C.GENERATED,
        "", "[window]",
        "opacity = " + theme.panelOpacity.toFixed(2),
        "", "[colors.primary]",
        "background = " + q(C.hex(theme.base)),
        "foreground = " + q(C.hex(theme.text)),
        "dim_foreground = " + q(C.hex(theme.subtext)),
        "bright_foreground = " + q(C.hex(theme.bright)),
        "", "[colors.cursor]",
        "cursor = " + q(C.hex(theme.bright)),
        "text = " + q(C.hex(theme.base)),
        "", "[colors.selection]",
        "background = " + q(C.hex(theme.accent)),
        "text = " + q(C.hex(theme.textOnAccent)),
        "", "[colors.normal]"]
    for (var i = 0; i < 8; i++)
        lines.push(ANSI[i] + " = " + q(ramp.normal[i]))
    lines.push("", "[colors.bright]")
    for (i = 0; i < 8; i++)
        lines.push(ANSI[i] + " = " + q(ramp.bright[i]))
    return lines.join("\n") + "\n"
}

function ghostty(theme) {
    var ramp = ansiRamp(theme)
    var lines = ["# " + C.GENERATED,
        "",
        "background-opacity = " + theme.panelOpacity.toFixed(2),
        // without it Ghostty has Hyprland leave what's behind unblurred
        "background-blur = true",
        "background = " + C.hex(theme.base),
        "foreground = " + C.hex(theme.text),
        "cursor-color = " + C.hex(theme.bright),
        "cursor-text = " + C.hex(theme.base),
        "selection-background = " + C.hex(theme.accent),
        "selection-foreground = " + C.hex(theme.textOnAccent),
        ""]
    for (var i = 0; i < 8; i++) lines.push("palette = " + i + "=" + ramp.normal[i])
    for (i = 0; i < 8; i++) lines.push("palette = " + (i + 8) + "=" + ramp.bright[i])
    return lines.join("\n") + "\n"
}

// nvim's palette as a Lua table: the ramp, accent and status hues
function nvim(theme) {
    var q = c => '"' + C.hex(c) + '"'
    var lines = ["-- " + C.GENERATED,
        "return {"]
    for (var i = 0; i < C.ROLES.length; i++)
        lines.push("  " + C.ROLES[i] + " = " + q(theme[C.ROLES[i]]) + ",")
    lines.push("  accent = " + q(theme.accent) + ",",
        "  good = " + q(theme.good) + ",",
        "  alert = " + q(theme.alert) + ",",
        "}")
    return lines.join("\n") + "\n"
}

// For shell scripts that draw in the look: one N_<ROLE>='r;g;b' per role,
// plus N_ACCENT, to drop into an SGR sequence after 38;2; or 48;2;.
function shell(theme) {
    var lines = ["# " + C.GENERATED]
    for (var i = 0; i < C.ROLES.length; i++)
        lines.push("N_" + C.ROLES[i].toUpperCase() + "='" + C.triple(theme[C.ROLES[i]]) + "'")
    lines.push("N_ACCENT='" + C.triple(theme.accent) + "'")
    lines.push("N_ON_ACCENT='" + C.triple(theme.textOnAccent) + "'")
    lines.push("N_HEADING='" + C.triple(theme.headingColor) + "'")
    lines.push("T_ROUND=" + (theme.radius > 0 ? 1 : 0))
    lines.push("T_UPPER=" + (theme.headingUpper ? 1 : 0))
    return lines.join("\n") + "\n"
}
