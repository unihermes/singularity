// The lock screen's look, as the variables hypr/hyprlock.conf sources. See Common.js.

.pragma library
.import "Common.js" as C

// hyprlock's colours (hyprColour); the rest is the look's font, corners
// and strokes.
function variables(theme, settings) {
    var clockSize = theme.fs(settings.lockClockSize === "small" ? 40
        : settings.lockClockSize === "huge" ? 110 : 64)
    var c = C.hyprColour
    var lines = ["# " + C.GENERATED,
        "$n_base = " + c(theme.base),
        "$n_surface = " + c(theme.surface),
        "$n_border = " + c(theme.border),
        "$n_subtext = " + c(theme.subtext),
        "$n_text = " + c(theme.text),
        "$n_bright = " + c(theme.bright),
        "$n_focus = " + c(theme.strokeFocus),
        "$n_accent = " + c(theme.accent),
        "$n_alert = " + c(theme.alert),
        "$n_font = " + theme.fontText,
        "$n_radius = " + theme.radius,
        "$n_bw = " + theme.borderWidth,
        "$n_fs = " + theme.fs(16),
        "$n_fs_clock = " + clockSize]
    // the clock and the info line under it, placed as Lock Screen says
    var place = settings.lockClockPlace
    if (place === "top")
        lines.push("$n_clock_pos = 0, -60", "$n_clock_halign = center", "$n_clock_valign = top",
            "$n_info_pos = 0, " + -Math.round(60 + clockSize * 1.5), "$n_info_halign = center", "$n_info_valign = top")
    else if (place === "corner")
        lines.push("$n_clock_pos = 60, " + Math.round(60 + theme.fs(16) * 2), "$n_clock_halign = left", "$n_clock_valign = bottom",
            "$n_info_pos = 62, 60", "$n_info_halign = left", "$n_info_valign = bottom")
    else
        lines.push("$n_clock_pos = 0, " + Math.round(50 + clockSize * 0.6), "$n_clock_halign = center", "$n_clock_valign = center",
            "$n_info_pos = 0, 34",
            "$n_info_halign = center", "$n_info_valign = center")
    lines.push("$n_info_args = " + (settings.lockDate ? "date" : "none"))
    return lines.join("\n") + "\n"
}
