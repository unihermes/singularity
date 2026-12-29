// Zathura's colours. See Common.js.

.pragma library
.import "Common.js" as C

// zathura's chrome on the ramp, and search highlights in the accent.
function colours(theme) {
    var q = c => '"' + C.hex(c) + '"'
    var set = (k, v) => "set " + k + " " + v
    var lines = ["# " + C.GENERATED,
        set("recolor-darkcolor", q(theme.text)), set("recolor-lightcolor", q(theme.base)),
        set("default-bg", q(theme.base)), set("default-fg", q(theme.text)),
        set("statusbar-bg", q(theme.bar)), set("statusbar-fg", q(theme.subtext)),
        set("inputbar-bg", q(theme.bar)), set("inputbar-fg", q(theme.bright)),
        set("notification-bg", q(theme.bar)), set("notification-fg", q(theme.text)),
        set("notification-error-bg", q(theme.bar)), set("notification-error-fg", q(theme.alert)),
        set("completion-bg", q(theme.surface)), set("completion-fg", q(theme.text)),
        set("completion-highlight-bg", q(theme.accent)), set("completion-highlight-fg", q(theme.textOnAccent)),
        set("highlight-color", '"' + C.rgba(theme.accent, 0.3) + '"'),
        set("highlight-active-color", '"' + C.rgba(theme.accent, 0.5) + '"')]
    return lines.join("\n") + "\n"
}
