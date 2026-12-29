// Qt apps, through qt6ct, which reads these at the app's next launch.
// See Common.js.

.pragma library
.import "Common.js" as C
.import "AppStyle.js" as AppStyle

// The GTK colours as QPalette's 21 roles in enum order; Light..Shadow are
// Fusion's bevels derived from Button. Accent is left to Highlight.
function palette(theme, disabled) {
    var fg = disabled ? theme.muted : theme.text
    var button = theme.surface
    return [fg, button, Qt.lighter(button, 1.5), Qt.lighter(button, 1.25),
        Qt.darker(button, 2), Qt.darker(button, 1.5), fg, theme.bright, fg,
        theme.bar, theme.panel, "#000000",
        disabled ? theme.overlay : theme.accent, disabled ? theme.subtext : theme.textOnAccent,
        theme.accent, C.mix(theme.accent, theme.subtext, 0.5),
        C.mix(theme.bar, theme.surface, 0.5), theme.base,
        theme.surface, theme.text, theme.subtext]
}

// qt6ct-colors.conf
function colours(theme) {
    var argb = c => "#ff" + C.hex(c).slice(1)
    var row = d => palette(theme, d).map(argb).join(", ")
    return ["[ColorScheme]",
        "active_colors=" + row(false),
        "disabled_colors=" + row(true),
        "inactive_colors=" + row(false)].join("\n") + "\n"
}

// qt6ct.qss: AppStyle's sheet in the look's colours
function sheet(theme) {
    var c = {}
    for (var i = 0; i < C.ROLES.length; i++) c[C.ROLES[i]] = C.hex(theme[C.ROLES[i]])
    c.accent = C.hex(theme.accent); c.onAccent = C.hex(theme.textOnAccent)
    return AppStyle.qss({ c: c, isLight: theme.isLight, radius: theme.radius, radiusSmall: theme.radiusSmall,
        frameRadius: theme.sectionRadius })
}

// qt6ct.conf. custom_palette must be on, or color_scheme_path is ignored.
function conf(settings, dir) {
    var generalSpec = settings.systemFontFamily + "," + C.FONT_SIZE + ",-1,5,50,0,0,0,0,0"
    var fixedSpec = C.MONO_FONT + "," + C.FONT_SIZE + ",-1,5,50,0,0,0,0,0"
    var lines = ["[Appearance]",
        "color_scheme_path=" + dir + "/qt6ct-colors.conf",
        "custom_palette=true",
        "icon_theme=" + settings.iconTheme,
        "style=Fusion",
        "",
        "[Fonts]",
        "fixed=\"" + fixedSpec + "\"",
        "general=\"" + generalSpec + "\"",
        "",
        "[Interface]",
        // icon-only toolbars, Qt's own default; qt6ct's puts text beside
        // each icon, which overflows toolbars such as qBittorrent's
        "toolbutton_style=0",
        "stylesheets=" + dir + "/qt6ct.qss"]
    return lines.join("\n") + "\n"
}
