// Appearance's Shape tab, how everything is drawn and spaced: STYLE (with
// its finish), SPACE (the shell's and the windows' gaps), GLASS (opacity,
// dim and blur), WINDOW BORDERS (the focused and other windows' colours,
// each with the colour it comes to, and the width) and WINDOWS (corners,
// shadow, the rules a click away).
// Numbers are sliders, written when the drag ends, on/off a switch, and
// the finish a line of chips (StyleChips). A row that does nothing as
// things are set hides (Settings.unused).

import Quickshell
import QtQuick
import "../../services/Styles.js" as Styles
import "../../services"
import ".."
import "../../controls"

SettingsTab {
    id: shapeTab
    tabId: "shape"

    FlyoutHeading { text: "STYLE" }

    Tiles { key: "style"; label: "Style"; hint: Styles.get(Settings.style).hint; art: styleArt; columns: 5; tileHeight: Theme.fs(80) }

    NumberSlider {
        label: "Roundness"; key: "radius"; suffix: " px"
        hint: "Chips, panels, the bar and every window"
    }

    SettingsField {
        label: "Finish"
        aliases: ["Shadows", "Shaded grounds", "Heavy lines", "Plain"]
        hint: finishChips.only ? "Plain: bare chips, no shadows" : "The style's touches"
        labelWidth: Theme.fit(200)
        StyleChips { id: finishChips }
    }

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading { text: "SPACE" }

    // a preset for the three dials (Spacing and Row height here, Height on
    // the Bar tab); moving a dial off every preset reads as Custom
    Tiles {
        key: "density"; label: "Density"; art: densityArt; columns: 4
        tileHeight: Theme.fs(64)
        hint: ({ compact: "Tighter gaps and shorter rows", normal: "The shell as designed",
                 roomy: "Wider gaps and taller rows", custom: "Your own, from the dials below" })[Settings.density] || ""
    }

    NumberSlider { label: "Spacing"; hint: "Every gap and padding"; key: "spacing"; step: 5; suffix: "%" }
    NumberSlider { label: "Row height"; hint: "Lists, fields and chips"; key: "rowScale"; step: 5; suffix: "%" }
    HyprInt { label: "Window gaps"; note: "Between windows"; path: ["general"]; key: "gaps_in"; max: 20 }
    NumberSlider {
        label: "Edge gaps"; key: "edgeGap"; suffix: " px"
        hint: Theme.barFull ? "Windows to the screen edges" : "The bar and windows to the screen edges"
    }

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading { text: "GLASS" }

    NumberSlider { label: "See-through"; hint: Theme.glass ? "The bar, panels, terminal and Thunar; macOS adds more" : "The bar, every panel, the terminal and Thunar"; key: "seeThrough"; step: 5; suffix: "%" }
    NumberSlider { label: "Focused opacity"; hint: "The window with focus"; key: "focusedOpacity"; step: 5; suffix: "%" }
    NumberSlider { label: "Unfocused opacity"; hint: "Every other window"; key: "unfocusedOpacity"; step: 5; suffix: "%" }

    // a looks.lua on/off
    component HyprSwitch: Switch {
        property var path: []
        property string key: ""
        property string what: ""
        readonly property var field: shapeTab.page.hyprField(path, key)
        anchors.right: parent ? parent.right : undefined
        enabled: field.editable
        checked: field.value === true
        onToggled: shapeTab.page.setHypr(path, key, field.value !== true, what + (field.value === true ? " off" : " on"))
    }

    SettingsField {
        label: "Dim unfocused"
        previewKey: "windows"
        hint: "Darken the windows you're not in"
        HyprSwitch { path: ["decoration"]; key: "dim_inactive"; what: "Dim unfocused" }
    }
    HyprPercent {
        label: "Dim strength"; path: ["decoration"]; key: "dim_strength"; min: 0
        visible: page.hyprField(["decoration"], "dim_inactive").value === true
        hint: live ? "How dark" : "Not a plain value in looks.lua"
    }

    SettingsField {
        label: "Blur"
        previewKey: "windows"
        hint: "Behind translucent windows and the shell"
        HyprSwitch { path: ["decoration", "blur"]; key: "enabled"; what: "Blur" }
    }
    HyprInt { visible: page.blurOn; label: "Blur size"; note: "Each pass's spread"; path: ["decoration", "blur"]; key: "size"; min: 1; max: 30; suffix: "" }
    HyprInt { visible: page.blurOn; label: "Blur passes"; note: "More is smoother"; path: ["decoration", "blur"]; key: "passes"; min: 1; max: 4; suffix: "" }

    // --- window borders: the colours and width beside the corners ------

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading { text: "WINDOW BORDERS" }

    // what each takes, the colour it comes to beside the choice
    component BorderSwatch: Rectangle {
        width: Theme.chipHeight
        height: Theme.chipHeight
        radius: Theme.radiusSmall
        border.width: Theme.borderWidth
        border.color: Theme.stroke
    }

    SettingsField {
        label: "Focused border"
        hint: "The window with focus"
        Choices { id: focusedChoice; key: "windowBorderFocused" }
        BorderSwatch {
            anchors.right: focusedChoice.left
            anchors.rightMargin: Theme.spaceM
            y: (focusedChoice.height - height) / 2
            color: Settings.windowBorderFocused === "text" ? Theme.text
                : Settings.windowBorderFocused === "custom" ? (Settings.windowBorderFocusedHex || Theme.strokeFocus)
                : Theme.strokeFocus
        }
    }

    HexColour {
        label: "Focused colour"
        key: "windowBorderFocusedHex"
        fallback: Theme.strokeFocus
    }

    SettingsField {
        label: "Unfocused border"
        hint: "Every other window"
        Choices { id: unfocusedChoice; key: "windowBorderUnfocused" }
        BorderSwatch {
            anchors.right: unfocusedChoice.left
            anchors.rightMargin: Theme.spaceM
            y: (unfocusedChoice.height - height) / 2
            color: Settings.windowBorderUnfocused === "none" ? "transparent"
                : Settings.windowBorderUnfocused === "custom" ? (Settings.windowBorderUnfocusedHex || Theme.border)
                : Theme.border
        }
    }

    HexColour {
        label: "Unfocused colour"
        key: "windowBorderUnfocusedHex"
        fallback: Theme.border
    }

    SettingsField {
        label: "Border width"
        hint: Settings.windowBorderWidth === "style" ? "As thick as the shell's strokes" : "Every window's border"
        Choices { key: "windowBorderWidth" }
    }

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading { text: "WINDOWS" }

    SettingsField {
        label: "Window corners"
        hint: Settings.windowRounding === "shell" ? (Settings.unused.radius ? "Square like the shell's panels" : "Rounded like the shell's panels") : "A rounding of their own"
        Choices { key: "windowRounding" }
    }

    NumberSlider {
        label: "Window rounding"; key: "windowRadius"; suffix: " px"
        hint: "Corner radius"
    }

    SettingsField {
        label: "Window shadow"
        hint: Settings.windowShadow === "style" ? (Theme.shadow === "none" ? "The style's: none, or Shadows is off" : "The style's soft shadow")
            : "Under every window"
        Choices { key: "windowShadow" }
    }

    SettingsField {
        label: "Tab bar"
        hint: "Over grouped windows: the open tab's fill"
        Choices { key: "tabBar" }
    }

    FlyoutRow {
        leadingIcon: "󰖲"
        label: "Window rules"
        note: "Per app: where it opens and its size; popups and dialogs; workspace layouts"
        trailing: "󰅂"
        onActivated: shapeTab.page.goTo("windowrules")
    }

    // Four rows of a list at the preset's gap and height
    Component {
        id: densityArt
        Column {
            readonly property var d: ({ compact: [2, 5], normal: [4, 6], roomy: [6, 7], custom: [4, 6] })[parent ? parent.value : "normal"] || [4, 6]
            width: Theme.fs(56)
            spacing: Theme.fs(d[0])
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    width: parent.width * (index === 2 && parent.parent && parent.parent.value === "custom" ? 0.6 : 1)
                    height: Theme.fs(parent.d[1])
                    radius: Theme.pill(height)
                    color: index === 0 ? Theme.accent : Theme.alpha(Theme.text, 0.25)
                }
            }
        }
    }

    Component { id: styleArt; StyleArt {} }
}
