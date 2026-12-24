// The shell's looks: named sets of colours Theme hands out. Components
// never read this file; they ask Theme for a role. Switch with the
// Appearance page, the Control Centre or `qs ipc call look set <name>`.
// A look holds colours and a wallpaper; the rest of Appearance is the style's
// (Styles.js), so picking a look never changes the style or its default.
//
// A look has two halves:
//   settings  -- colours Appearance can also change (colourKeys), written
//                into Settings when the look is picked; colourBase fills in
//                any a look omits
//   the rest  -- fixed per look:
//     palette      the ten-role ramp (below)
//     accent       the one hue for marks; null = the ramp's bright
//     good, alert  status hues
//     scrim        how dark full-screen overlays dim
//     motion       a factor on every animation (0: never moves)
//     wallpaper    optional image in wallpapers/, put up when the look is picked
//     light        the same look on light grounds: its own description,
//                  palette, accent, good, alert and wallpaper; the rest is
//                  shared (shade())
//     layout       optional bar arrangement as Bar Widgets stores it
//                  ({ left, centre, right, hidden, anchor }); replaces the
//                  user's while the look is on
//
// `settings` keys are Settings.qml's, with values from Settings.choices.
//
// The palette's roles are semantic: base the most recessed ground (meter
// tracks), panel the flyouts' ground, overlay a hover fill, border a
// stroke, text/bright the foreground. A look's light half makes the grounds
// light and the foreground dark. Wallpaper colour mode swaps these ten for the
// image's tones (Wallpaper.qml).

.pragma library

// the look used when the chosen one is gone
var fallback = "singularity"

// shared defaults for the fixed half, so each look only states what differs
var base = {
    accent: null,
    scrim: 0.4,
    motion: 1,
}

var looks = {
    singularity: {
        name: "Singularity",
        description: "Greys and indigo",
        palette: {
            base: "#0b0b0b", bar: "#121212", panel: "#141414", surface: "#1a1a1a", overlay: "#242424",
            border: "#303030", muted: "#4d4d4d", subtext: "#7a7a7a", text: "#d0e2fa", bright: "#ebebeb",
        },
        accent: "#5555c8",
        // desaturated hard, so they read as a tinted grey rather than alerts
        good: "#7d9b7d", alert: "#a87676",
        wallpaper: "pissarro_boulevard_montmartre_at_night.jpg",
        settings: {},
        light: {
            palette: {
                base: "#dcdcdc", bar: "#f2f2f2", panel: "#f8f8f8", surface: "#ebebeb", overlay: "#dfdfdf",
                border: "#c6c6c6", muted: "#8e8e8e", subtext: "#5c5c5c", text: "#25324a", bright: "#141414",
            },
            accent: "#5555c8",
            good: "#4f7a4f", alert: "#9a4f4f",
            wallpaper: "monet_haystacks_snow_and_sun.jpg",
        },
    },
    // Ports of well-known editor themes: their grounds and foregrounds laid
    // along the ramp, their signature hue as the accent (light, so accent
    // text is white outright).
    arch: {
        name: "Arch",
        description: "Blue-black greys and the Arch logo's blue",
        palette: {
            base: "#0d1014", bar: "#12161b", panel: "#161a20", surface: "#1c2128", overlay: "#252b33",
            border: "#313842", muted: "#4d5663", subtext: "#7c8794", text: "#dce4ec", bright: "#f4f7fa",
        },
        accent: "#1793d1",
        good: "#57a773", alert: "#d9534f",
        wallpaper: "jansson_dawn_over_riddarfjarden.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Cool near-white greys and the Arch logo's blue, deepened",
            palette: {
                base: "#d5dce3", bar: "#eff3f6", panel: "#f7f9fb", surface: "#e6ebf0", overlay: "#d9e0e7",
                border: "#bec8d2", muted: "#8592a0", subtext: "#51606e", text: "#212b35", bright: "#0d1014",
            },
            accent: "#1179ac",
            good: "#2f7d4c", alert: "#c23b36",
            wallpaper: "kuindzhi_sea_crimea.jpg",
        },
    },
    yaru: {
        name: "Yaru",
        description: "Ubuntu's charcoal greys and its orange",
        palette: {
            base: "#171717", bar: "#1d1d1d", panel: "#242424", surface: "#2e2e2e", overlay: "#383838",
            border: "#454545", muted: "#5e5e5e", subtext: "#9a9a9a", text: "#e6e6e6", bright: "#ffffff",
        },
        accent: "#e95420",
        good: "#3eb34f", alert: "#c7162b",
        wallpaper: "monet_mills_at_westzijderveld.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Ubuntu's light greys and its orange",
            palette: {
                base: "#dedede", bar: "#f2f2f2", panel: "#fafafa", surface: "#ebebeb", overlay: "#dfdfdf",
                border: "#c8c8c8", muted: "#929292", subtext: "#5e5e5e", text: "#2b2b2b", bright: "#111111",
            },
            accent: "#e95420",
            good: "#0e8420", alert: "#c7162b",
            wallpaper: "signac_cassis_cap_lombard.jpg",
        },
    },
    nord: {
        name: "Nord",
        description: "Polar Night greys, Snow Storm text, a Frost blue accent",
        palette: {
            base: "#242933", bar: "#292e39", panel: "#2e3440", surface: "#3b4252", overlay: "#434c5e",
            border: "#4c566a", muted: "#616e88", subtext: "#9aa3b5", text: "#d8dee9", bright: "#eceff4",
        },
        accent: "#81a1c1",
        good: "#a3be8c", alert: "#bf616a",
        wallpaper: "monet_waterloo_gray_weather.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Snow Storm grounds, Polar Night text, a Frost blue accent",
            palette: {
                base: "#d8dee9", bar: "#eceff4", panel: "#f4f6f9", surface: "#e5e9f0", overlay: "#dbe1ea",
                border: "#c2cad8", muted: "#8a94a8", subtext: "#4c566a", text: "#2e3440", bright: "#242933",
            },
            accent: "#5e81ac",
            good: "#5f7f4a", alert: "#b04a55",
            wallpaper: "sisley_fog_voisins.jpg",
        },
    },
    dracula: {
        name: "Dracula",
        description: "Dracula's purple-greys and purple",
        palette: {
            base: "#191a21", bar: "#21222c", panel: "#282a36", surface: "#303241", overlay: "#3a3c4e",
            border: "#44475a", muted: "#6272a4", subtext: "#9aa3c4", text: "#f8f8f2", bright: "#ffffff",
        },
        accent: "#bd93f9",
        good: "#50fa7b", alert: "#ff5555",
        wallpaper: "monet_petite_creuse.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Alucard, Dracula's cream daylight theme, and its purple",
            palette: {
                base: "#e8e3d0", bar: "#f7f2e0", panel: "#fffbeb", surface: "#efead8", overlay: "#e2ddca",
                border: "#cec8b2", muted: "#9a9478", subtext: "#6c664b", text: "#2a2a2a", bright: "#111111",
            },
            accent: "#644ac9",
            good: "#14710a", alert: "#cb3a2a",
            wallpaper: "pissarro_lacroix_fog.jpg",
        },
    },
    tokyonight: {
        name: "Tokyo",
        description: "Tokyo Night's deep indigo and its blue",
        palette: {
            base: "#13141c", bar: "#16161e", panel: "#1a1b26", surface: "#1f2335", overlay: "#292e42",
            border: "#3b4261", muted: "#565f89", subtext: "#737aa2", text: "#c0caf5", bright: "#dfe5ff",
        },
        accent: "#7aa2f7",
        good: "#9ece6a", alert: "#f7768e",
        wallpaper: "monet_le_havre_at_night.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Tokyo Night Day's pale blue-greys and its blue",
            palette: {
                base: "#d0d5e3", bar: "#e1e2e7", panel: "#ebecf1", surface: "#d8dbe6", overlay: "#c8cddd",
                border: "#b4b9cd", muted: "#848cb5", subtext: "#5a638f", text: "#343b58", bright: "#1f2540",
            },
            accent: "#2e7de9",
            good: "#587539", alert: "#c64343",
            wallpaper: "monet_shadows_on_the_sea.jpg",
        },
    },
    catppuccin: {
        name: "Catppuccin",
        description: "Mocha's soft darks and Mauve",
        palette: {
            base: "#11111b", bar: "#181825", panel: "#1e1e2e", surface: "#252536", overlay: "#313244",
            border: "#45475a", muted: "#6c7086", subtext: "#a6adc8", text: "#cdd6f4", bright: "#eef1ff",
        },
        accent: "#cba6f7",
        good: "#a6e3a1", alert: "#f38ba8",
        wallpaper: "monet_parliament_sun_in_fog.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Latte's soft lights and Mauve",
            palette: {
                base: "#dce0e8", bar: "#e6e9ef", panel: "#eff1f5", surface: "#e0e3eb", overlay: "#ccd0da",
                border: "#bcc0cc", muted: "#9ca0b0", subtext: "#5c5f77", text: "#4c4f69", bright: "#2c2e44",
            },
            accent: "#8839ef",
            good: "#358a23", alert: "#d20f39",
            wallpaper: "monet_haystacks_snow_and_sun.jpg",
        },
    },
    onedark: {
        name: "OneDark",
        description: "Atom's One Dark greys and its blue",
        palette: {
            base: "#1b1d23", bar: "#21252b", panel: "#282c34", surface: "#2c313c", overlay: "#353b45",
            border: "#3e4451", muted: "#5c6370", subtext: "#828997", text: "#abb2bf", bright: "#d7dae0",
        },
        accent: "#61afef",
        good: "#98c379", alert: "#e06c75",
        wallpaper: "sisley_orchard_in_spring.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Atom's One Light greys and its blue",
            palette: {
                base: "#dfe0e2", bar: "#f0f0f1", panel: "#fafafa", surface: "#eaeaeb", overlay: "#dcdddf",
                border: "#c9cace", muted: "#93949b", subtext: "#686b77", text: "#383a42", bright: "#202227",
            },
            accent: "#4078f2",
            good: "#3f8a3e", alert: "#ca4238",
            wallpaper: "signac_seine_at_herblay.jpg",
        },
    },
    kanagawa: {
        name: "Kanagawa",
        description: "Sumi ink and Fuji white, a Crystal Blue accent",
        palette: {
            base: "#16161d", bar: "#1a1a22", panel: "#1f1f28", surface: "#2a2a37", overlay: "#363646",
            border: "#54546d", muted: "#727169", subtext: "#9e9a85", text: "#dcd7ba", bright: "#ede8cf",
        },
        accent: "#7e9cd8",
        good: "#98bb6c", alert: "#c34043",
        wallpaper: "monet_fishing_nets.jpg",
        settings: { accentText: "white" },
        light: {
            description: "Lotus paper and ink, a blue accent",
            palette: {
                base: "#d5cea3", bar: "#ece5b6", panel: "#f2ecbc", surface: "#e5ddb0", overlay: "#dcd5ac",
                border: "#c7be8f", muted: "#8a8980", subtext: "#6a6858", text: "#545464", bright: "#2f2f45",
            },
            accent: "#4d699b",
            good: "#5d7540", alert: "#c84053",
            wallpaper: "monet_golden_lily_pond.jpg",
        },
    },
}
var order = Object.keys(looks)

// the colours a look doesn't state, so picking any look sets all of them
var colourBase = {
    // the ramp's roles one by one, "" for the look's own (grayscale only)
    paletteBase: "", paletteBar: "", palettePanel: "", paletteSurface: "", paletteOverlay: "",
    paletteBorder: "", paletteMuted: "", paletteSubtext: "", paletteText: "", paletteBright: "",
    // the status hues, "" for the look's own
    colourGood: "",
    colourAlert: "",
    // text on an accent fill: "auto" picks white or dark by the accent's
    // brightness
    accentText: "auto",
    // the heading mark's colour, level fills' and the windows' borders'
    headingMarkColour: "accent",
    levelColour: "accent",
    windowBorderFocused: "accent",
    windowBorderFocusedHex: "",
    windowBorderUnfocused: "border",
    windowBorderUnfocusedHex: "",
}

// the fixed half's adjustable parts, in Settings' units ("" for no accent,
// scrim in percent)
function adjustable(look) {
    return {
        accent: look.accent || "",
        scrim: Math.round(look.scrim * 100),
    }
}

// the Settings keys a look sets: its colours, accent and scrim
var colourKeys = Object.keys(colourBase).concat(["accent", "scrim"])

// a look with its fixed half filled in from `base` and the rest of its
// colours from `colourBase`
function complete(look) {
    for (var b in base)
        if (look[b] === undefined) look[b] = base[b]
    for (var s in colourBase)
        if (look.settings[s] === undefined) look.settings[s] = colourBase[s]
    var a = adjustable(look)
    for (var k in a)
        if (look.settings[k] === undefined) look.settings[k] = a[k]
    return look
}
for (var n in looks) {
    var own = looks[n]
    own.light = complete(Object.assign({}, own, { settings: Object.assign({}, own.settings), wallpaper: "" }, own.light))
    complete(own)
}

// a look as it is on dark or light grounds (Settings.colourVariant)
function shade(name, variant) {
    var l = looks[name]
    return l && variant === "light" ? l.light : l
}

// The accents the Appearance page offers besides the look's own: one per
// hue around the wheel, at a lightness that reads on dark and light grounds.
var accents = [
    "#e5484d", "#f76b15", "#f5b70a", "#8fc93a", "#30a46c",
    "#12a594", "#0091ff", "#5555c8", "#8e4ec6", "#d6409f",
]

// The look the template configs (starship, fastfetch) are written in:
// their colours are this ramp, and AppearanceSync maps each one to the current role.
var reference = "singularity"

// The fonts packages/pacman.txt and the styles name: Nerd Font families (not
// "Mono", which squashes icons; not "Propo"). The first is the fallback.
// Appearance offers these and every other installed font (Fonts.qml).
var fonts = [
    "UbuntuMono Nerd Font", "JetBrainsMono Nerd Font", "FiraCode Nerd Font", "Hack Nerd Font",
    "CaskaydiaCove Nerd Font", "SauceCodePro Nerd Font", "BlexMono Nerd Font", "VictorMono Nerd Font",
    "GeistMono Nerd Font", "CommitMono Nerd Font", "SpaceMono Nerd Font", "MartianMono Nerd Font",
    "Mononoki Nerd Font", "Terminess Nerd Font", "Iosevka Nerd Font",
    // proportional faces, for the styles that follow a desktop OS (macOS,
    // Windows, Ubuntu)
    "Liberation Sans", "Noto Sans", "Ubuntu Nerd Font",
]
// the fonts' own names, not the Nerd Fonts' renamed families
var fontLabels = {
    "UbuntuMono Nerd Font": "Ubuntu Mono", "JetBrainsMono Nerd Font": "JetBrains Mono",
    "FiraCode Nerd Font": "Fira Code", "Hack Nerd Font": "Hack",
    "CaskaydiaCove Nerd Font": "Cascadia Code", "SauceCodePro Nerd Font": "Source Code Pro",
    "BlexMono Nerd Font": "IBM Plex Mono", "VictorMono Nerd Font": "Victor Mono",
    "GeistMono Nerd Font": "Geist Mono", "CommitMono Nerd Font": "Commit Mono",
    "SpaceMono Nerd Font": "Space Mono", "MartianMono Nerd Font": "Martian Mono",
    "Mononoki Nerd Font": "Mononoki", "Terminess Nerd Font": "Terminus",
    "Iosevka Nerd Font": "Iosevka",
    "Liberation Sans": "Liberation Sans", "Noto Sans": "Noto Sans",
    "Ubuntu Nerd Font": "Ubuntu",
}
function fontLabel(family) { return fontLabels[family] || family.replace(/ Nerd Font$/, "") }

// fc-list's "family<tab>file" lines as { family: [files] }, both in order,
// without the Nerd Fonts' Mono and Propo variants and names that would need
// escaping in the configs they're written to
function parseFonts(text) {
    var found = {}
    text.split("\n").sort().forEach(line => {
        var tab = line.indexOf("\t")
        var family = line.slice(0, Math.max(0, tab)).trim()
        if (family === "" || family[0] === "." || / Nerd Font (Mono|Propo)$/.test(family) || /["\\,;]/.test(family)) return
        if (!found[family]) found[family] = []
        var file = line.slice(tab + 1)
        if (found[family].indexOf(file) === -1) found[family].push(file)
    })
    return found
}

// The weight body text is set in, for the fonts that need other than
// regular: Ubuntu Mono has no medium, and its regular reads thin.
var fontWeights = { "UbuntuMono Nerd Font": "bold" }

// Density's presets: Spacing, Row height and Bar height at once (rows move
// half as far as the gaps)
var densities = {
    compact: { spacing: 75, rowScale: 88, barHeight: 28 },
    normal:  { spacing: 100, rowScale: 100, barHeight: 32 },
    roomy:   { spacing: 130, rowScale: 115, barHeight: 36 },
}
