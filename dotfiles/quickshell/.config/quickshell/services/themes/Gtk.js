// GTK apps: the look as libadwaita's named colours and a user sheet for GTK 3
// and 4, and the command that applies the settings. See Common.js.

.pragma library
.import "Common.js" as C

// The look in libadwaita's named colours: windows on panel, views on bar,
// headerbars, sidebars and cards on surface, popovers lifted. adw-gtk3
// reads them as @define-color, libadwaita as CSS variables.
function colours(theme) {
    var text = C.hex(theme.text), a = C.hex(theme.accent), t = C.hex(theme.textOnAccent)
    var alert = C.hex(theme.alert), onAlert = C.hex(C.onColor(theme, theme.alert))
    var good = C.hex(theme.good), onGood = C.hex(C.onColor(theme, theme.good))
    var shade = theme.isLight ? "rgba(0, 0, 0, 0.07)" : "rgba(0, 0, 0, 0.36)"
    return {
        window_bg_color: C.hex(theme.panel), window_fg_color: text,
        view_bg_color: C.hex(theme.bar), view_fg_color: text,
        headerbar_bg_color: C.hex(theme.surface), headerbar_fg_color: text,
        headerbar_border_color: C.hex(theme.border),
        headerbar_backdrop_color: C.hex(theme.panel),
        headerbar_shade_color: shade,
        headerbar_darker_shade_color: theme.isLight ? "rgba(0, 0, 0, 0.12)" : "rgba(0, 0, 0, 0.9)",
        sidebar_bg_color: C.hex(theme.surface), sidebar_fg_color: text,
        sidebar_backdrop_color: C.hex(theme.panel), sidebar_border_color: C.hex(theme.border),
        sidebar_shade_color: shade,
        secondary_sidebar_bg_color: C.hex(theme.panel), secondary_sidebar_fg_color: text,
        secondary_sidebar_backdrop_color: C.hex(theme.bar),
        secondary_sidebar_border_color: C.hex(theme.border),
        secondary_sidebar_shade_color: shade,
        card_bg_color: C.hex(theme.surface), card_fg_color: text, card_shade_color: shade,
        dialog_bg_color: C.hex(theme.panel), dialog_fg_color: text,
        popover_bg_color: C.hex(theme.isLight ? theme.panel : theme.overlay),
        popover_fg_color: text, popover_shade_color: shade,
        thumbnail_bg_color: C.hex(theme.surface), thumbnail_fg_color: text,
        shade_color: shade,
        accent_bg_color: a, accent_fg_color: t, accent_color: a,
        destructive_bg_color: alert, destructive_fg_color: onAlert, destructive_color: alert,
        error_bg_color: alert, error_fg_color: onAlert, error_color: alert,
        success_bg_color: good, success_fg_color: onGood, success_color: good,
    }
}

// gtk3.css and gtk4.css
function css(theme) {
    var o = colours(theme)
    var header = "/* " + C.GENERATED + " */\n"
    var named = "", vars = ":root {\n"
    for (var k in o) {
        named += "@define-color " + k + " " + o[k] + ";\n"
        vars += "  --" + k.replace(/_/g, "-") + ": " + o[k] + ";\n"
    }
    vars += "}\n"
    // selection as a solid accent fill, focused or not, as Qt and the
    // browsers draw it (a user sheet outranks the theme)
    var selection = "selection, *:selected, *:selected:focus, row:selected, treeview.view:selected,\n"
        + "entry selection, textview text selection, label selection {\n"
        + "  background-color: " + o.accent_bg_color + ";\n  color: " + o.accent_fg_color + ";\n}\n"
    // libadwaita's tab bars (Ghostty's tabs): the selected tab as one steady
    // accent fill. The rule above would also fill what's inside it, and no
    // tab animates its background: GTK fades between the accent and
    // libadwaita's currentColor mixes through black.
    var tabs = "tabbar tab, tabbar tab * {\n  transition: none;\n}\n"
        + "tabbar tab:selected, tabbar tab:selected:hover, tabbar tab:selected:active {\n"
        + "  background-color: " + o.accent_bg_color + ";\n  color: " + o.accent_fg_color + ";\n}\n"
        + "tabbar tab:selected *:selected, tabbar tab:selected label selection {\n"
        + "  background-color: transparent;\n  color: inherit;\n}\n"
    // libadwaita's toasts (Ghostty's "Copied to clipboard") as the shell's
    // panels: its ground, corners and stroke, the inner one in Double
    var bw = theme.borderWidth
    var toast = "toast {\n  background-color: " + C.rgba(theme.panelFill, theme.panelFill.a) + ";\n"
        + "  color: " + o.window_fg_color + ";\n"
        + "  border-radius: " + theme.panelFrameRadius + "px;\n"
        + "  border: " + (theme.frameStroked ? bw : 0) + "px solid " + C.rgba(theme.stroke, theme.stroke.a) + ";\n"
        + (theme.frameDouble ? "  outline: " + bw + "px solid " + C.hex(theme.frameStroke) + ";\n"
            + "  outline-offset: -" + (theme.frameInset + bw) + "px;\n" : "")
        + "}\n"
        + "toast button.circular { color: " + C.hex(theme.subtext) + "; background: none; }\n"
        + "toast button.circular:hover { color: " + C.hex(theme.text) + "; background-color: " + C.hex(theme.hoverSolid) + "; }\n"
    // no client-side shadow: Hyprland draws its own, and on X11 GTK3
    // paints it inside the window, where the border and blur go round it
    var decoration = "decoration {\n  box-shadow: none;\n  margin: 0;\n}\n"
    // Thunar's window at the panels' opacity: one see-through ground, and
    // what sits on it clear, or the window's and lists' own colours when solid
    var solid = theme.panelOpacity >= 1
    var thunar = "window.thunar {\n  background-color: "
        + (solid ? o.window_bg_color : C.rgba(theme.panelFill, theme.panelOpacity.toFixed(2))) + ";\n}\n"
        + "window.thunar .view:not(:selected):not(:hover):not(.rubberband), window.thunar .view header button {\n"
        + "  background-color: " + (solid ? o.view_bg_color : "transparent") + ";\n}\n"
        // the box dragged round files, only an outline: a fill would tint their icons
        + "window.thunar .view.rubberband, window.thunar .view rubberband {\n  background-color: transparent;\n}\n"
        + "window.thunar toolbar, window.thunar menubar, window.thunar statusbar,\n"
        + "window.thunar notebook > stack, window.thunar scrolledwindow {\n  background-color: transparent;\n}\n"
    // GTK4 without libadwaita still reads the named colours
    return { gtk3: header + named + selection + decoration + thunar,
             gtk4: header + vars + named + selection + tabs + toast }
}

// GTK settings, written live to dconf in one shell command (a dragged
// slider would otherwise start a dbus round trip per step).
function command(theme, settings, dir) {
    var font = settings.systemFontFamily + " " + C.FONT_SIZE
    var monoFont = C.MONO_FONT + " " + C.FONT_SIZE
    var scheme = theme.isLight ? "prefer-light" : "prefer-dark"
    var suffix = theme.isLight ? "" : "-dark"
    var iface = "org.gnome.desktop.interface"
    var q = C.shellQuote
    return ["sh", "-c",
        "gsettings set " + iface + " font-name " + q(font) + "; " +
        "gsettings set " + iface + " document-font-name " + q(font) + "; " +
        "gsettings set " + iface + " monospace-font-name " + q(monoFont) + "; " +
        // adw-gtk3 where it's installed, else Adwaita, which GTK3 at
        // least draws dark rather than falling back to light
        "t=adw-gtk3" + suffix + "; for d in /usr/share/themes \"$HOME/.local/share/themes\" \"$HOME/.themes\"; do " +
        "[ -d \"$d/$t/gtk-3.0\" ] && f=1; done; [ \"$f\" ] || t=Adwaita" + suffix + "; " +
        "gsettings set " + iface + " gtk-theme \"$t\"; " +
        "gsettings set " + iface + " color-scheme " + q(scheme) + "; " +
        "gsettings set " + iface + " icon-theme " + q(settings.iconTheme) + "; " +
        "gsettings set " + iface + " cursor-theme " + q(settings.cursorTheme) + "; " +
        "gsettings set " + iface + " cursor-size " + settings.cursorSize + "; " +
        // no headerbar buttons (GTK4 reads it from the portal)
        "gsettings set org.gnome.desktop.wm.preferences button-layout ':'; " +
        // GTK on X11 reads none of that but XSETTINGS: xsettingsd serves
        // the same, started here or told to reload
        "command -v xsettingsd >/dev/null || exit 0; " +
        "c=" + q(dir + "/xsettingsd.conf") + "; mkdir -p \"$(dirname \"$c\")\"; " +
        "printf '%s\\n' \"Net/ThemeName \\\"$t\\\"\" " +
        q("Net/IconThemeName \"" + settings.iconTheme + "\"") + " " +
        q("Gtk/CursorThemeName \"" + settings.cursorTheme + "\"") + " " +
        q("Gtk/CursorThemeSize " + settings.cursorSize) + " " +
        q("Gtk/FontName \"" + font + "\"") + " " +
        q("Gtk/MonospaceFontName \"" + monoFont + "\"") + " " +
        q("Gtk/DecorationLayout \":\"") + " " +
        "'Xft/Antialias 1' 'Xft/Hinting 1' 'Xft/HintStyle \"hintslight\"' 'Xft/RGBA \"rgb\"' > \"$c\"; " +
        "pkill -HUP -x xsettingsd || setsid -f xsettingsd -c \"$c\" >/dev/null 2>&1"]
}
