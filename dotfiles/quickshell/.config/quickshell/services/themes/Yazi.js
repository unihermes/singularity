// yazi's colours, as a flavor, and the theme.toml that picks it. See Common.js.

.pragma library
.import "Common.js" as C

function flavor(theme) {
    var q = c => '"' + C.hex(c) + '"'
    var st = o => "{ " + Object.keys(o).map(k => k + " = " + (typeof o[k] === "boolean" ? o[k] : q(o[k]))).join(", ") + " }"
    var on = theme.textOnAccent, border = theme.border
    var boxed = { border: st({ fg: border }), title: st({ fg: theme.accent }) }
    var section = (name, keys) => ["", "[" + name + "]"].concat(Object.keys(keys).map(k => k + " = " + keys[k]))
    var lines = ["# " + C.GENERATED]
    lines = lines.concat(section("mgr", {
        cwd: st({ fg: theme.accent }),
        find_keyword: st({ fg: theme.accent, bold: true, underline: true }),
        find_position: st({ fg: theme.subtext, italic: true }),
        marker_copied: st({ fg: theme.good, bg: theme.good }),
        marker_cut: st({ fg: theme.alert, bg: theme.alert }),
        marker_marked: st({ fg: theme.subtext, bg: theme.subtext }),
        marker_selected: st({ fg: theme.accent, bg: theme.accent }),
        count_copied: st({ fg: C.onColor(theme, theme.good), bg: theme.good }),
        count_cut: st({ fg: C.onColor(theme, theme.alert), bg: theme.alert }),
        count_selected: st({ fg: on, bg: theme.accent }),
        border_style: st({ fg: border }),
    }))
    lines = lines.concat(section("tabs", {
        active: st({ fg: on, bg: theme.accent, bold: true }),
        inactive: st({ fg: theme.subtext, bg: theme.surface }),
    }))
    lines = lines.concat(section("mode", {
        normal_main: st({ fg: on, bg: theme.accent, bold: true }),
        normal_alt: st({ fg: theme.accent, bg: theme.surface }),
        select_main: st({ fg: theme.base, bg: theme.bright, bold: true }),
        select_alt: st({ fg: theme.bright, bg: theme.surface }),
        unset_main: st({ fg: C.onColor(theme, theme.alert), bg: theme.alert, bold: true }),
        unset_alt: st({ fg: theme.alert, bg: theme.surface }),
    }))
    lines = lines.concat(section("indicator", {
        parent: st({ fg: theme.bright, bg: theme.overlay }),
        current: st({ fg: on, bg: theme.accent }),
        preview: st({ fg: theme.bright, bg: theme.overlay }),
    }))
    lines = lines.concat(section("status", {
        perm_sep: st({ fg: theme.muted }),
        perm_type: st({ fg: theme.accent }),
        perm_read: st({ fg: theme.text }),
        perm_write: st({ fg: theme.subtext }),
        perm_exec: st({ fg: theme.good }),
        progress_label: st({ fg: theme.bright, bold: true }),
        progress_normal: st({ fg: theme.accent, bg: theme.surface }),
        progress_error: st({ fg: theme.alert, bg: theme.surface }),
    }))
    lines = lines.concat(section("which", {
        border: boxed.border,
        mask: st({ bg: theme.panel }),
        cand: st({ fg: theme.accent }),
        rest: st({ fg: theme.muted }),
        desc: st({ fg: theme.text }),
        separator_style: st({ fg: theme.muted }),
    }))
    for (var name of ["confirm", "spot", "pick", "input", "cmp", "tasks", "help"]) {
        var keys = { border: boxed.border }
        if (name !== "cmp" && name !== "pick") keys.title = boxed.title
        if (name === "pick" || name === "cmp") keys.active = st({ fg: on, bg: theme.accent })
        if (name === "input") keys.selected = st({ fg: on, bg: theme.accent })
        if (name === "confirm") keys.btn_yes = st({ fg: on, bg: theme.accent, bold: true })
        if (name === "spot") {
            keys.tbl_col = st({ fg: theme.accent })
            keys.tbl_cell = st({ fg: on, bg: theme.accent })
        }
        if (name === "tasks") keys.hovered = st({ fg: theme.accent, bold: true })
        if (name === "help") {
            keys.chord = st({ fg: theme.accent })
            keys.hovered = st({ fg: theme.bright, bg: theme.overlay, bold: true })
        }
        lines = lines.concat(section(name, keys))
    }
    lines = lines.concat(section("notify", {
        title_info: st({ fg: theme.good }),
        title_warn: st({ fg: theme.accent }),
        title_error: st({ fg: theme.alert }),
    }))
    // the look's ramp rather than a rainbow: folders in the accent,
    // media brighter than plain files, archives dimmer
    var rule = (match, o) => "  { " + match + ", " + st(o).slice(2, -2) + " },"
    lines.push("", "[filetype]", "rules = [",
        rule('mime = "**/image/*"', { fg: theme.bright }),
        rule('mime = "**/{audio,video}/*"', { fg: theme.bright }),
        rule('mime = "**/application/{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma,compress,archive,cpio,arj,xar,ms-cab*}"', { fg: theme.subtext }),
        rule('mime = "**/application/{pdf,doc,rtf}"', { fg: theme.bright }),
        rule('mime = "vfs/{absent,stale}"', { fg: theme.muted }),
        rule('url = "*", is = "orphan"', { fg: theme.alert }),
        rule('url = "*", is = "exec"', { fg: theme.good }),
        rule('url = "*", is = "dummy"', { fg: theme.alert }),
        rule('url = "*/", is = "dummy"', { fg: theme.alert }),
        rule('url = "*/"', { fg: theme.accent, bold: true }),
        "]")
    return lines.join("\n") + "\n"
}

// The theme.toml that picks the flavor, for a `current` that is missing or was
// written here; null leaves the user's own alone.
function pick(current) {
    var mark = "# " + C.GENERATED
    if (current !== "" && current.indexOf(mark) !== 0) return null
    return [mark, "", "[flavor]", 'dark = "singularity"', 'light = "singularity"'].join("\n") + "\n"
}
