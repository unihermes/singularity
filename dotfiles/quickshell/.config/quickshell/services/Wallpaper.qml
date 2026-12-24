// The wallpaper and its colours. hypr/wallpaper.sh shows it (a new swaybg
// each change) and restores it at login; this keeps the list and the saved
// choice. In wallpaper colour mode matugen's palette is mapped onto the
// ramp's roles and tinted towards the image (tint()), cached per image and
// scheme so startup doesn't flash grey.

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string script: Quickshell.env("HOME") + "/.config/hypr/wallpaper.sh"
    // where the images are: the repo's wallpapers/, beside the script's link
    property string folder: ""
    readonly property string stateDir: Settings.stateDir

    property var images: []
    // the folders in there, as { key, title, images }; images beside them are
    // in none
    property var series: []
    // what the arrows, shuffling and the timer draw from: the series picked in
    // Settings, or every image when none of those is here
    readonly property var pool: {
        var picked = Settings.wallpaperSeries || [], out = []
        for (var s of series) if (picked.indexOf(s.key) !== -1) out = out.concat(s.images)
        return out.length > 0 ? out : images
    }
    property string current: ""
    readonly property int index: images.indexOf(current)
    readonly property string name: current === "" ? "" : current.substring(current.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "")
    // the name in words: monet_water_lilies_blue -> Monet water lilies blue
    readonly property string title: {
        var s = name.replace(/[_-]+/g, " ").trim()
        return s === "" ? s : s[0].toUpperCase() + s.slice(1)
    }

    // role -> "#rrggbb" (Muted has an accent of its own beside the ramp's
    // roles), or null while there's no palette for the current
    // image and scheme (Theme then stays grayscale)
    property var palette: null
    property bool generating: false

    readonly property bool wanted: Settings.colourMode === "wallpaper"
    readonly property string scheme: Settings.colourScheme
    // "dark" or "light": which of matugen's two schemes the ramp is built from
    readonly property string variant: Settings.colourVariant

    // A change fades the new image in over the old (WallpaperFade, on the
    // shell's animation time) and only then has hypr/wallpaper.sh put it up,
    // under the finished fade, so the swap is never seen.
    property bool fading: false
    property string fadeTo: ""
    property int fadeCount: 0
    // the fade's image is up from a change starting to the script finishing
    property bool overlayUp: false
    // a change waiting for the script's current run to finish
    property string queued: ""

    function set(path) {
        if (!path || path === current) return
        current = path
        saveState()
        fadeTo = path
        overlayUp = true
        fading = true
        fadeCount++
    }

    // one of the images by its file name
    function setNamed(file) {
        var path = images.find(p => p.endsWith("/" + file))
        if (path) set(path)
    }

    // the fade numbered n has played: swap the real wallpaper
    function commit(n) {
        if (n !== fadeCount || !fading) return
        fading = false
        if (setter.running) queued = fadeTo
        else run(fadeTo)
    }

    function run(path) {
        queued = ""
        setter.command = [script, "set", path, Settings.wallpaperFill]
        setter.running = true
    }

    function step(d) {
        if (pool.length === 0) return
        var at = pool.indexOf(current)
        set(pool[at < 0 ? 0 : (at + d + pool.length) % pool.length])
    }

    function shuffle() {
        var others = pool.filter(p => p !== current)
        if (others.length > 0) set(others[Math.floor(Math.random() * others.length)])
    }

    function saveState() {
        if (current === "") return
        stateFile.setText("shuffle=" + (Settings.wallpaperShuffle ? 1 : 0) + "\nwallpaper=" + current
            + "\nmode=" + Settings.wallpaperFill + "\nseries=" + (Settings.wallpaperSeries || []).join(",") + "\n")
    }

    // Bumped whenever the mapping below changes, so a palette cached by an
    // older mapping is regenerated rather than shown.
    readonly property int mappingVersion: 3
    function cacheValid(c) {
        return c.version === mappingVersion && c.scheme === scheme && c.variant === variant && !!c.colors
    }

    // how much of the source's saturation each Intensity lets in
    readonly property var tintStrength: ({
        "scheme-neutral": 0.3,
        "scheme-tonal-spot": 0.55,
        "scheme-vibrant": 0.8,
        "scheme-expressive": 0.8,
    })

    function hexOf(c) {
        function h2(v) { return ("0" + Math.round(v * 255).toString(16)).slice(-2) }
        return "#" + h2(c.r) + h2(c.g) + h2(c.b)
    }

    // a role keeps its lightness and takes the source's hue at `amount` of
    // its saturation (never less than it had)
    function tint(hex, source, amount) {
        var c = Qt.color(hex), src = Qt.color(source)
        var sat = Math.min(1, Math.max(c.hslSaturation, src.hslSaturation * amount))
        return hexOf(Qt.hsla(src.hslHue, sat, c.hslLightness, 1))
    }

    // Muted: every role at its lightness in a near-grey of the source's hue
    // (brown for a warm one), and the source itself, at a strength that
    // stands out, as the accent. A grey image gives a grey accent.
    function mutedColors(pick, variant) {
        var src = Qt.color(pick("source_color"))
        var hue = Math.max(0, src.hslHue), grey = src.hslSaturation < 0.04
        var warm = hue > 0.03 && hue < 0.15
        var sat = grey ? 0 : warm ? 0.12 : 0.06
        function neutral(k) { return hexOf(Qt.hsla(hue, sat, Qt.color(pick(k)).hslLightness, 1)) }
        var light = variant === "light"
        var from = light ? {
            base: "surface_dim", bar: "surface_container_low", panel: "surface",
            surface: "surface_container", overlay: "surface_container_highest",
            border: "outline_variant", muted: "outline", subtext: "on_surface_variant",
            text: "inverse_surface", bright: "on_surface",
        } : {
            base: "surface_container_lowest", bar: "surface", panel: "surface_container_low",
            surface: "surface_container", overlay: "surface_container_high",
            border: "surface_container_highest", muted: "outline_variant", subtext: "outline",
            text: "on_surface_variant", bright: "on_surface",
        }
        var out = {}
        for (var role in from) out[role] = neutral(from[role])
        out.accent = hexOf(Qt.hsla(hue, grey ? 0 : Math.min(0.65, Math.max(0.45, src.hslSaturation)),
                                   light ? 0.42 : 0.56, 1))
        return out
    }

    function refresh() {
        if (!wanted || current === "") return
        if (cacheValid(cache) && cache.image === current) {
            palette = cache.colors
            return
        }
        // a run already in flight is for a stale image or scheme; restarting
        // it drops that result instead of letting it land over this one
        matugen.running = false
        // Muted takes the image's most common colour, the rest its most saturated
        var source = scheme === "muted" ? ["--source-color-index", "0"] : ["--prefer", "saturation"]
        matugen.command = ["matugen", "image", current, "--mode", variant,
                           "--type", scheme === "muted" ? "scheme-neutral" : scheme]
            .concat(source, ["--json", "hex", "--dry-run", "--quiet"])
        generating = true
        matugen.running = true
    }

    onWantedChanged: refresh()
    onSchemeChanged: refresh()
    onVariantChanged: refresh()
    onCurrentChanged: refresh()

    Connections {
        target: Settings
        function onWallpaperShuffleChanged() { root.saveState() }
        function onWallpaperSeriesChanged() { root.saveState() }
        // the same image again, fitted the new way
        function onWallpaperFillChanged() {
            root.saveState()
            if (root.current !== "") Quickshell.execDetached([root.script, "set", root.current, Settings.wallpaperFill])
        }
    }

    // Align rotation to local clock boundaries, counting from midnight.
    SystemClock {
        precision: SystemClock.Minutes
        onDateChanged: {
            var interval = Settings.wallpaperInterval
            var minute = date.getHours() * 60 + date.getMinutes()
            if (interval > 0 && minute % interval === 0)
                root.shuffle()
        }
    }

    Process {
        id: setter
        onExited: code => {
            if (root.queued !== "") root.run(root.queued)
            else if (!root.fading) root.overlayUp = false
        }
    }

    Process {
        running: true
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                var images = [], series = []
                text.split("\n").forEach(line => {
                    var cells = line.split("\t")
                    if (cells.length < 3) return
                    var key = cells[0], path = cells[2]
                    images.push(path)
                    root.folder = path.split("/").slice(0, key === "" ? -1 : -2).join("/")
                    if (key === "") return
                    if (series.length === 0 || series[series.length - 1].key !== key)
                        series.push({ key: key, title: cells[1], images: [] })
                    series[series.length - 1].images.push(path)
                })
                root.series = series
                root.images = images
            }
        }
    }

    Process {
        running: true
        command: [root.script, "current"]
        stdout: StdioCollector {
            onStreamFinished: root.current = text.trim()
        }
    }

    Process {
        id: matugen
        stdout: StdioCollector {
            onStreamFinished: {
                root.generating = false
                var c
                try { c = JSON.parse(text).colors } catch (e) { return }
                if (!c) return
                var v = root.variant
                function pick(k) { return c[k][v].color }
                // grounds tinted from primary_container, strokes and text from
                // primary; the neutral scheme uses the seed colour
                var ground = pick("primary_container"), accent = pick("primary")
                if (Qt.color(ground).hslSaturation < 0.15) ground = accent = pick("source_color")
                var k = root.tintStrength[root.scheme] || 0.55
                // dark climbs the surface containers; light runs the other way
                var colors = root.scheme === "muted" ? root.mutedColors(pick, v) : v === "light" ? {
                    base:    root.tint(pick("surface_dim"),               ground, k),
                    bar:     root.tint(pick("surface_container_low"),     ground, k),
                    panel:   root.tint(pick("surface"),                   ground, k),
                    surface: root.tint(pick("surface_container"),         ground, k),
                    overlay: root.tint(pick("surface_container_highest"), ground, k),
                    border:  root.tint(pick("outline_variant"),           accent, k * 0.8),
                    muted:   root.tint(pick("outline"),                   accent, k * 0.8),
                    subtext: root.tint(pick("on_surface_variant"),        accent, k * 0.7),
                    text:    root.tint(pick("on_surface"),                accent, k * 0.5),
                    bright:  accent,
                } : {
                    base:    root.tint(pick("surface_container_lowest"),  ground, k),
                    bar:     root.tint(pick("surface"),                   ground, k),
                    panel:   root.tint(pick("surface_container_low"),     ground, k),
                    surface: root.tint(pick("surface_container"),         ground, k),
                    overlay: root.tint(pick("surface_container_high"),    ground, k),
                    border:  root.tint(pick("surface_container_highest"), ground, k),
                    muted:   root.tint(pick("outline_variant"),           accent, k * 0.8),
                    subtext: root.tint(pick("outline"),                   accent, k * 0.7),
                    text:    root.tint(pick("on_surface_variant"),        accent, k * 0.5),
                    bright:  accent,
                }
                root.palette = colors
                root.cache = { version: root.mappingVersion, image: root.current, scheme: root.scheme,
                               variant: v, colors: colors }
                cacheFile.setText(JSON.stringify(root.cache))
            }
        }
        onExited: code => { if (code !== 0) root.generating = false }
    }

    // What the last matugen run produced. Read before anything draws, so a
    // wallpaper-coloured shell starts wallpaper-coloured.
    property var cache: ({})

    FileView {
        id: cacheFile
        path: root.stateDir + "/palette.json"
        preload: true
        blockLoading: true
        printErrors: false
        onLoaded: {
            try { root.cache = JSON.parse(text()) } catch (e) { root.cache = {} }
            // trust the cache for the scheme before swaybg has been asked
            // which image it's showing; refresh() re-checks the image after
            if (root.wanted && root.cacheValid(root.cache))
                root.palette = root.cache.colors
        }
    }

    FileView { id: stateFile; path: root.stateDir + "/wallpaper.state"; printErrors: false }
}
