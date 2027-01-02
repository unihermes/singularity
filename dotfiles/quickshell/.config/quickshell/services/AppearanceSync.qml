// Carries the appearance out to the other apps: themes/*.js give the text of
// each file, this decides when and writes them. Everything lands in
// ~/.local/state/singularity/ (never ~/.config, which links into the repo):
//   alacritty.toml   colours and opacity, imported (alacritty watches it)
//   ghostty.conf     the same; open windows get SIGUSR2
//   nvim.lua         the editor's palette (colors/singularity.lua, watched)
//   ~/.claude/themes/singularity.json
//   hyprlock.conf    hyprlang variables sourced by hypr/hyprlock.conf
//   gtk3.css, gtk4.css   libadwaita colours
//   qt6ct-colors.conf, qt6ct.qss   QPalette colours + AppStyle.js's flat sheet
//   term-colors.sh   "r;g;b" triples for starship-path.sh and fastfetch
//   starship.toml, fastfetch.jsonc   the repo's configs, recoloured,
//                    the second with the picked logo
//   zathura          zathura's colours
// Discord gets an Equicord theme and yazi a flavor in ~/.config/yazi, where
// they are installed.
// Zen's and Floorp's profiles get a marked block in user.js
// and Floorp its userChrome.css; both get a userContent.css
// that keeps a few sites' loading canvas dark. GTK and Qt
// apps also get dark/light, icon and cursor themes and the system font, set only here:
// gsettings for GTK (live), xsettingsd.conf for GTK on X11 (live),
// qt6ct.conf for Qt (next launch), the
// XCursor fallback index.theme, and xdg/gtk-*/settings.ini for the cursor
// of GTK and Chromium apps on X11.

import Quickshell
import Quickshell.Io
import QtQuick
import "FastfetchLogos.js" as FastfetchLogos
import "themes/Common.js" as C
import "themes/Terminals.js" as Terminals
import "themes/Claude.js" as Claude
import "themes/Hyprlock.js" as Hyprlock
import "themes/Zathura.js" as Zathura
import "themes/Yazi.js" as Yazi
import "themes/Discord.js" as Discord
import "themes/Gtk.js" as Gtk
import "themes/QtApps.js" as QtApps
import "themes/Browsers.js" as Browsers

Scope {
    id: root

    readonly property string dir: Settings.stateDir
    readonly property string home: Quickshell.env("HOME")

    // Writes a file, by its name in `dir` or its whole path; `after` runs once it has changed
    function save(path, text, after) {
        AtomicFileWrite.write({ path: path.charAt(0) === "/" ? path : dir + "/" + path,
                                transform: () => text, after: after || "" })
    }

    // both only when they're installed
    CommandProbe { id: equicordProbe; name: "equicord"; onFoundChanged: if (found) debounce.restart() }
    CommandProbe { id: yaziProbe; name: "yazi"; onFoundChanged: if (found) debounce.restart() }

    function renderTerminals() {
        save("alacritty.toml", Terminals.alacritty(Theme))
        save("ghostty.conf", Terminals.ghostty(Theme), "pkill -USR2 -x ghostty; true")
        save("nvim.lua", Terminals.nvim(Theme))
        save("term-colors.sh", Terminals.shell(Theme))
    }

    function renderApps() {
        save(home + "/.claude/themes/singularity.json", Claude.json(Theme))
        save("hyprlock.conf", Hyprlock.variables(Theme, Settings))
        save("zathura", Zathura.colours(Theme))
        if (yaziProbe.found) {
            save(home + "/.config/yazi/flavors/singularity.yazi/flavor.toml", Yazi.flavor(Theme))
            AtomicFileWrite.write({ path: home + "/.config/yazi/theme.toml", transform: Yazi.pick })
        }
        if (equicordProbe.found && discordSheet.ready)
            save(home + "/.config/Equicord/themes/singularity.theme.css",
                Discord.css(Theme, Settings.systemFontFamily, discordSheet.text()))
    }

    // GTK's and Qt's sheets; applyGtk() sets what GTK takes from dconf
    function renderDesktopApps() {
        const css = Gtk.css(Theme)
        save("gtk3.css", css.gtk3)
        save("gtk4.css", css.gtk4)
        save("qt6ct-colors.conf", QtApps.colours(Theme))
        save("qt6ct.qss", QtApps.sheet(Theme))
        save(home + "/.config/qt6ct/qt6ct.conf", QtApps.conf(Settings, dir))
    }

    // only when something changed: every set restyles each running GTK app
    function applyGtk() {
        const command = Gtk.command(Theme, Settings, dir), text = command.join("\n")
        if (text === gtkSync.sent) return
        if (gtkSync.running) { gtkSync.again = true; return }
        gtkSync.sent = text
        gtkSync.command = command
        gtkSync.running = true
    }

    // the lock screen's info line besides the date (track, unread count),
    // in a file lock-info.sh reads
    readonly property string lockInfo: {
        var out = []
        var p = Media.player
        if (Settings.lockMedia && p && p.isPlaying)
            out.push("󰝚  " + (p.trackArtist ? p.trackArtist + " – " : "") + (p.trackTitle || p.identity))
        if (Settings.lockNotifs && Notifications.unread > 0)
            out.push("󰂚  " + Notifications.unread + " unread")
        if (Settings.lockBattery && Battery.present)
            out.push(Battery.glyph + "  " + Battery.percent + "%")
        return out.join("\n")
    }
    onLockInfoChanged: lockInfoWrite.restart()
    Timer {
        id: lockInfoWrite
        interval: 500
        onTriggered: root.save("lock-info", root.lockInfo + "\n")
    }

    // The profile file with the marked block swapped in: built on the
    // repo's copy (source) when the browser has one, else on the file itself.
    function writeProfileFile(path, source, open, close, lines) {
        var base = source && source.ready ? source.text() : null
        AtomicFileWrite.write({
            path: path,
            transform: text => Browsers.withBlock(base !== null ? base : text, open, close, lines),
        })
    }

    function renderBrowsers() {
        var prefs = Browsers.prefs(Theme), chrome = Browsers.chrome(Theme), content = Browsers.content(Theme)
        for (var i = 0; i < browsers.length; i++) {
            var b = browsers[i]
            var profile = Browsers.activeProfile(b.base, b.installs.text(), b.profiles.text())
            if (!profile) continue
            writeProfileFile(profile + "/user.js", b.userJs, "// ", "", prefs)
            if (b.chrome)
                writeProfileFile(profile + "/chrome/userChrome.css", b.chrome, "/* ", " */", chrome)
            writeProfileFile(profile + "/chrome/userContent.css", null, "/* ", " */", content)
        }
    }

    // Coalesced like Settings' own save: the steppers fire several steps in
    // a row, and each step would rewrite every file.
    Timer {
        id: debounce
        interval: 200
        onTriggered: {
            root.renderTerminals()
            starshipTemplate.render(); fastfetchTemplate.render()
            root.renderApps(); root.renderDesktopApps(); root.applyGtk(); root.renderBrowsers()
        }
    }

    // what the files are drawn from: any of it changing renders them again
    readonly property var inputs: [
        Theme.radius, Theme.resolved, Theme.roles, Theme.fontScale, Theme.fontText,
        Theme.frameDouble, Theme.look, Theme.accent, Theme.isLight, Theme.borderWidth,
        Theme.panelOpacity, Theme.panelFill, Theme.glow, Theme.headingColor, Theme.headingBold,
        Theme.headingUpper, Theme.headingRule, Theme.headingShape, Theme.headingPrefix,
        Theme.headingMarkColor,
        Settings.lockClockSize, Settings.lockClockPlace, Settings.lockDate,
        Settings.systemFontFamily, Settings.cursorTheme, Settings.cursorSize, Settings.iconTheme,
    ]
    onInputsChanged: debounce.restart()

    Process {
        id: gtkSync
        // the command last run, so an unchanged one isn't run again
        property string sent: ""
        // a change that arrived while this was running, run once it's done
        property bool again: false
        onExited: if (again) { again = false; root.applyGtk() }
    }

    // Repo configs re-rendered in the current colours; watched, so editing
    // one regenerates its copy.
    component Template: FileView {
        property string out
        // the text to write, before it is recoloured
        property var edit: t => t
        preload: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: debounce.restart()
        function render() {
            var t = text()
            if (t) root.save(out, C.recolour(Theme, edit(t)))
        }
    }
    Template { id: starshipTemplate;  path: root.home + "/.config/starship.toml"; out: "starship.toml" }
    Template { id: fastfetchTemplate; path: root.home + "/.config/fastfetch/config.jsonc"; out: "fastfetch.jsonc"
               edit: t => FastfetchLogos.apply(t, Settings.fastfetchLogo, FastfetchLogos.shades(Theme)) }
    Connections {
        target: Settings
        function onFastfetchLogoChanged() { fastfetchTemplate.render() }
    }

    // Each browser's profile lists, re-read when it adds or switches profile.
    readonly property var browsers: [
        { base: root.home + "/.config/zen", installs: zenInstalls, profiles: zenProfiles },
        { base: root.home + "/.config/floorp", installs: floorpInstalls, profiles: floorpProfiles,
          userJs: floorpUserJs, chrome: floorpChrome },
    ]
    // re-read when it changes, and the configs rendered again
    component ProfileSource: FileView {
        property bool ready: false
        preload: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { ready = true; debounce.restart() }
        onLoadFailed: ready = false
    }

    ProfileSource { id: zenInstalls;    path: root.home + "/.config/zen/installs.ini" }
    ProfileSource { id: zenProfiles;    path: root.home + "/.config/zen/profiles.ini" }
    ProfileSource { id: floorpInstalls; path: root.home + "/.config/floorp/installs.ini" }
    ProfileSource { id: floorpProfiles; path: root.home + "/.config/floorp/profiles.ini" }

    // Floorp's prefs and chrome from the repo, plus the look's block, written
    // into whichever profile is active; watched, so edits rewrite the copy
    ProfileSource { id: floorpUserJs; path: root.home + "/.config/floorp/singularity/user.js" }
    ProfileSource { id: floorpChrome; path: root.home + "/.config/floorp/singularity/userChrome.css" }
    // Discord's layout sheet, the same way
    ProfileSource { id: discordSheet; path: root.home + "/.config/singularity/discord.css" }

    // Hyprland's state files, read by shared.lua and looks.lua: file name ->
    // its one line. Changes are coalesced (steppers fire once per step) and
    // a config-only reload follows every write that changed a file on disk,
    // the first after a start or hot reload too: one that matches what's
    // there leaves Hyprland alone.
    readonly property var hyprFiles: ({
        "animations": Settings.animTime + " " + Settings.animWindows + " " + Settings.animWorkspaces,
        // how windows open, close and minimize
        "window-anim": Settings.windowAnim,
        "borders": [Theme.windowBorderActive, Theme.windowBorderInactive].map(C.hyprColour).join(" "),
        // window corners, rounded like the shell's panels, so its own
        // windows' frames fill Hyprland's clip and every other window matches
        "rounding": String(Theme.windowRadius),
        // the tab bar over grouped windows
        "groupbar": [Settings.tabBar === "accent" ? Theme.accent : Theme.selectedSolid, Theme.bar,
                     Settings.tabBar === "accent" ? Theme.textOnAccent : Theme.text, Theme.subtext, Theme.accent]
            .map(c => C.hyprColour(Theme.alpha(c, 1))).join(" "),
        // the windows' gap from the screen's edges, which a floating bar keeps too
        "gaps": String(Settings.edgeGap),
        // focused and unfocused opacity, as 0-1 fractions
        "window-opacity": (Settings.focusedOpacity / 100) + " " + (Settings.unfocusedOpacity / 100),
        // the bar's extent at the top (0 at the bottom), for the Notes rule
        "bar-top": String(Theme.barPosition === "top" ? Theme.barExtent : 0),
        // the blur behind see-through surfaces: size, passes and vibrancy; Glass's is heavier, as a frost
        "blur": Theme.windowBlur.size + " " + Theme.windowBlur.passes + " " + Theme.windowBlur.vibrancy,
        // the windows' border width and shadow, from the style
        "window-frame": Theme.windowBorderWidth + " " + Theme.windowShadow,
    })
    // what each file was last written with
    property var hyprWritten: ({})

    function writeHypr() {
        for (const name in hyprFiles) {
            const text = hyprFiles[name] + "\n"
            if (hyprWritten[name] === text) continue
            hyprWritten[name] = text
            AtomicFileWrite.write({
                path: root.dir + "/" + name,
                transform: () => text,
                done: status => { if (status === "ok") hyprReload.restart() },
            })
        }
    }

    onHyprFilesChanged: hyprDebounce.restart()
    Timer {
        id: hyprDebounce
        interval: 200
        onTriggered: root.writeHypr()
    }
    Timer {
        id: hyprReload
        interval: 150
        onTriggered: Quickshell.execDetached(["hyprctl", "reload", "config-only"])
    }

    // Cursor and icon themes for Hyprland's login environment (`cursor`:
    // "<theme> <size>", `icons`); the pointer changes live via setcursor, and
    // Hyprland's environment for apps it starts from now on via hl.env.
    function writeCursor(apply) {
        var line = Settings.cursorTheme + " " + Settings.cursorSize
        var env = Object.entries(Apps.cursorEnv)
            .map(([k, v]) => "hl.env(" + JSON.stringify(k) + ", " + JSON.stringify(v) + ")").join("; ")
        save("cursor", line + "\n", apply ? "hyprctl setcursor " + C.shellQuote(Settings.cursorTheme) + " " + Settings.cursorSize
            + " >/dev/null; hyprctl eval " + C.shellQuote(env) + " >/dev/null" : "")
        // the XCursor fallback, for apps that read neither gsettings nor
        // XCURSOR_THEME
        var index = "[Icon Theme]\nName=Default\nComment=Default cursor theme\nInherits="
            + Settings.cursorTheme + "\n"
        save(root.home + "/.local/share/icons/default/index.theme", index)
        // GTK on X11 reads no gsettings, and Chromium/Electron there take
        // their pointer from GTK; env.lua puts xdg/ on XDG_CONFIG_DIRS
        var ini = "[Settings]\ngtk-cursor-theme-name=" + Settings.cursorTheme
            + "\ngtk-cursor-theme-size=" + Settings.cursorSize + "\n"
        for (var v of ["gtk-3.0", "gtk-4.0"])
            save("xdg/" + v + "/settings.ini", ini)
    }
    function writeIcons() {
        var theme = Settings.iconTheme
        save("icons", theme + "\n")
    }

    // Stepping the size fires once per step; one setcursor at the end is enough.
    Timer {
        id: cursorDebounce
        interval: 200
        onTriggered: root.writeCursor(true)
    }

    Connections {
        target: Settings
        function onCursorThemeChanged() { cursorDebounce.restart() }
        function onCursorSizeChanged() { cursorDebounce.restart() }
        function onIconThemeChanged() { root.writeIcons() }
    }

    // Plus the first sync. root.dir needn't exist yet: FileView.setText and
    // AtomicFileWrite both create missing parent directories.
    Component.onCompleted: {
        writeHypr()
        writeCursor(false)
        writeIcons()
        debounce.restart()
    }
}
