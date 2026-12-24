// Appearance's Colour tab, laid out round the palette itself (the
// "palette workshop"). SCHEME: where the colours come from, the look as a
// dropdown each with its own strip, then the palette in use as a ramp of
// labelled swatches (the ten greys, then accent, good and alert); a click
// on one opens its hex under the ramp. The accent is one row of round
// swatches whose own-colour swatch opens its hex, Hue and Lightness in
// place; then Level colour.

import Quickshell
import Quickshell.Widgets
import QtQuick
import "../../services/Looks.js" as Looks
import "../../services"
import "../../flyouts"
import ".."

SettingsTab {
    id: colourTab
    tabId: "colour"

    // the ramp's swatch open in the editor
    property string role: "accent"
    readonly property var greys: ["base", "bar", "panel", "surface", "overlay",
                                  "border", "muted", "subtext", "text", "bright"]
    readonly property var roleHints: ({
        base: "The deepest ground: meter tracks, fields", bar: "The bar's ground",
        panel: "Flyouts' and windows' ground", surface: "Cards, chips, a lit tab",
        overlay: "Hover fills, the selected row", border: "Strokes and rules",
        muted: "Inactive marks, the channel's outer line", subtext: "Hints and secondary text",
        text: "Body text", bright: "Headings, values, emphasis",
        accent: "Selection, focus, the current item",
        good: "Charging, connected, done", alert: "Critical battery, errors, armed buttons",
    })
    function roleKey(r) {
        return r === "accent" ? "accent" : r === "good" ? "colourGood" : r === "alert" ? "colourAlert"
            : "palette" + r.charAt(0).toUpperCase() + r.slice(1)
    }
    function roleName(r) { return r.charAt(0).toUpperCase() + r.slice(1) }
    // set apart from the look's own
    function changed(r) {
        return r === "accent" ? Settings.accent !== Settings.lookAccent : (Settings[roleKey(r)] || "") !== ""
    }

    // a search for one of the editor's fields opens its swatch
    Connections {
        target: page
        function onHighlightChanged() {
            var h = page.highlight
            if (h === "Good" || h === "Alert") colourTab.role = h.toLowerCase()
            else if (h === "Custom accent" || h === "Hue" || h === "Lightness") colourTab.customOpen = true
            else if (h === "Palette roles") colourTab.role = "base"
        }
    }

    FlyoutHeading { text: "SCHEME" }

    SettingsField {
        label: "Palette"
        hint: Settings.colourMode === "wallpaper" ? "Tones from the wallpaper, made again when it changes"
            : "The look's own colours, as designed"
        Choices { key: "colourMode" }
    }

    SettingsField {
        label: "Look"
        hint: (Looks.looks[Settings.look] ? Looks.looks[Settings.look].description : "")
            + (Settings.colourMode === "wallpaper" ? "; its greys rest while the wallpaper's are on" : "")

        // each look by name, with its ten greys and its accent
        SettingsDropdown {
            anchors.right: parent.right
            width: Theme.fit(300)
            maxRows: 10
            model: Looks.order
            current: Settings.look
            labelFor: v => Looks.looks[v] ? Looks.looks[v].name : v
            swatchesFor: v => {
                var l = Looks.looks[v]
                return l ? colourTab.greys.map(g => l.palette[g]).concat([l.accent || l.palette.bright]) : []
            }
            onPicked: v => Settings.set("look", v)
        }
    }

    SettingsField {
        label: "Shade"
        visible: Settings.colourMode === "wallpaper"
        hint: "Dark or light grounds; apps follow"
        Choices { key: "colourVariant"; live: Settings.colourMode === "wallpaper" }
    }

    SettingsField {
        label: "Intensity"
        visible: Settings.colourMode === "wallpaper"
        hint: Wallpaper.generating ? "Generating palette…"
            : Settings.colourScheme === "muted" ? "Neutral, with the wallpaper's main colour as accent"
            : "How much wallpaper colour comes through"
        Choices { key: "colourScheme"; live: Settings.colourMode === "wallpaper" }
    }

    // The palette in use, darkest to brightest, then the accent and the
    // status hues set a little apart: each swatch with its name and hex, a
    // dot on one set apart from the look's own; a click opens it below.
    Row {
        id: ramp
        width: parent.width
        spacing: Theme.spaceXs
        readonly property int count: colourTab.greys.length + 3
        readonly property real gapAfterGreys: Theme.spaceM
        readonly property real cell: (width - spacing * (count - 1) - gapAfterGreys) / count

        Repeater {
            model: colourTab.greys.concat(["accent", "good", "alert"])

            Column {
                id: sw
                required property string modelData
                required property int index
                readonly property bool picked: colourTab.role === modelData
                readonly property color shade: Theme[modelData]
                width: ramp.cell + (index === colourTab.greys.length ? ramp.gapAfterGreys : 0)
                spacing: 2

                Rectangle {
                    x: sw.index === colourTab.greys.length ? ramp.gapAfterGreys : 0
                    width: ramp.cell
                    height: Theme.fs(44)
                    radius: Theme.radiusInner
                    color: sw.shade
                    border.width: sw.picked ? 2 : Theme.borderWidth
                    border.color: sw.picked ? Theme.textStrong : swMouse.containsMouse ? Theme.strokeHover : Theme.stroke

                    Rectangle {
                        visible: colourTab.changed(sw.modelData)
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spaceXs + 1
                        width: Theme.fs(7)
                        height: width
                        radius: Theme.pill(width)
                        color: Theme.accent
                        border.width: 1
                        border.color: Theme.base
                    }
                    MouseArea {
                        id: swMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            colourTab.role = sw.modelData
                            if (sw.modelData === "accent") colourTab.customOpen = true
                        }
                    }
                }
                Text {
                    x: sw.index === colourTab.greys.length ? ramp.gapAfterGreys : 0
                    width: ramp.cell
                    elide: Text.ElideRight
                    text: sw.modelData
                    color: sw.picked ? Theme.textStrong : Theme.text
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: sw.picked ? Theme.strongWeight(QsWindow.window) : Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontCaption
                }
                Text {
                    x: sw.index === colourTab.greys.length ? ramp.gapAfterGreys : 0
                    width: ramp.cell
                    elide: Text.ElideRight
                    text: String(sw.shade).slice(1)
                    color: Theme.subtext
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontEyebrow
                }
            }
        }
    }

    // a grey or status hue opened on the ramp, by hex; "" is the look's own.
    // A grey rests while the wallpaper palette is on
    HexColour {
        visible: colourTab.role !== "accent"
        label: colourTab.roleName(colourTab.role)
        key: colourTab.roleKey(colourTab.role)
        fallback: colourTab.role === "good" ? Theme.look.good
            : colourTab.role === "alert" ? Theme.look.alert
            : Theme.look.palette[colourTab.role] || Theme.accent
        grayscaleOnly: colourTab.role !== "good" && colourTab.role !== "alert"
        hint: !live ? "The wallpaper palette sets it" : colourTab.roleHints[colourTab.role] || ""
    }

    // the accent: the look's own first, a gap, the presets, your own, None;
    // your own opens its hex, hue and lightness under the row
    readonly property bool customAccent: Settings.accent !== "" && Settings.accents.indexOf(Settings.accent) === -1
    property bool customOpen: customAccent
    onCustomAccentChanged: if (customAccent) customOpen = true

    SettingsField {
        id: accentField
        label: "Accent"
        hint: Settings.colourMode === "wallpaper" ? "The wallpaper's own tone is used"
            : colourTab.customAccent ? "Your own colour"
            : Settings.accent === "" ? "None: the text colour marks the current item"
            : Settings.lookAccent !== "" && Settings.accent === Settings.lookAccent ? page.label(Settings.look) + "'s own"
            : "A preset"

        readonly property int swatch: Theme.chipHeight
        readonly property int lead: Settings.lookAccent !== "" ? Theme.spaceM : 0

        Row {
            anchors.right: parent.right
            spacing: Theme.spaceS
            enabled: Settings.colourMode !== "wallpaper"
            opacity: enabled ? 1 : 0.4

            Repeater {
                model: Settings.accents

                Item {
                    id: swatch
                    required property string modelData
                    required property int index
                    readonly property bool current: Settings.accent === modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: accentField.swatch + (index === 0 ? accentField.lead : 0)
                    height: accentField.swatch

                    Rectangle {
                        width: accentField.swatch
                        height: accentField.swatch
                        radius: width / 2
                        color: swatch.modelData
                        border.width: swatch.current ? 2 : swatchMouse.containsMouse ? Theme.borderWidth : 0
                        border.color: Theme.textStrong

                        MouseArea {
                            id: swatchMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Settings.set("accent", swatch.modelData)
                                colourTab.customOpen = false
                            }
                        }
                    }
                }
            }

            // your own: its colour when it's set, else a ring with a plus
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: accentField.swatch
                height: accentField.swatch
                radius: width / 2
                color: colourTab.customAccent ? Settings.accent : "transparent"
                border.width: colourTab.customOpen ? 2 : Theme.borderWidth
                border.color: colourTab.customOpen ? Theme.textStrong : customMouse.containsMouse ? Theme.strokeHover : Theme.muted

                Text {
                    visible: !colourTab.customAccent
                    anchors.centerIn: parent
                    text: "󰐕"
                    color: Theme.subtext
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontSmall
                }
                MouseArea {
                    id: customMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: colourTab.customOpen = !colourTab.customOpen
                }
            }

            FlyoutChip {
                anchors.verticalCenter: parent.verticalCenter
                text: "None"
                selected: Settings.accent === ""
                onClicked: {
                    Settings.set("accent", "")
                    colourTab.customOpen = false
                }
            }
        }
    }

    // your own accent: its hex, then its hue and lightness, its saturation
    // kept (with a floor, so a grey accent still has a hue to move through)
    SettingsIndent {
        id: customRows
        visible: colourTab.customOpen && Settings.colourMode !== "wallpaper"
        readonly property color base: Settings.accent !== "" ? Settings.accent : "#5555c8"
        function setHsl(h, l) {
            Settings.set("accent", String(Qt.hsla(h, Math.max(0.3, base.hslSaturation), l, 1)))
        }

        HexColour {
            label: "Custom accent"
            key: "accent"
            fallback: Theme.accent
            grayscaleOnly: false
            hint: colourTab.roleHints.accent
        }

        SettingsField {
            label: "Hue"

            Slider {
                anchors.right: parent.right
                width: Theme.fit(260)
                value: Math.max(0, customRows.base.hslHue) * 100
                onMoved: v => customRows.setHsl(v / 100, customRows.base.hslLightness)
            }
        }

        SettingsField {
            label: "Lightness"

            Slider {
                anchors.right: parent.right
                width: Theme.fit(260)
                value: customRows.base.hslLightness * 100
                onMoved: v => customRows.setHsl(Math.max(0, customRows.base.hslHue), Math.max(0.15, Math.min(0.85, v / 100)))
            }
        }
    }

    SettingsField {
        label: "Level colour"
        hint: "Volume, brightness and battery fills"
        Choices { key: "levelColour" }
    }
}
