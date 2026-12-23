// The Appearance page's preview, drawn by the shell's own pieces at a
// reduced scale over the wallpaper. `kind` is what the tab showing changes:
//   flyout    the bar and a volume flyout off it
//   bar       the whole bar, a little larger, its modules drawn as
//             set; a click on one picks it (`picked`, `pick`)
//   launcher  the bar and the launcher in its layout and position
//   windows   the bar and two windows, the left one focused
// `hoverKey` is the setting under the pointer on the page: the part of the
// picture it changes is outlined.

import Quickshell
import Quickshell.Widgets
import QtQuick
import "../../services"
import "../../flyouts"
import "../../bar"
import ".."

ClippingRectangle {
    id: lp
    property string kind: "flyout"
    // bar: the module picked for its settings, and a click picking one
    property string picked: ""
    signal pick(string id)
    property string hoverKey: ""

    // the settings behind each part, by key; a field may also name a part
    readonly property var parts: ({
        bar: ["barStyle", "barHeight", "barIconSize", "modulePad", "barSeparator", "barChips", "barPosition",
              "centreAnchor", "workspaceStyle", "controlIcon", "clockStyle", "clockIsland", "windowStyle",
              "windowScope", "windowIconSize", "windowIconPadding", "iconTint", "vizStyle", "vizBars",
              "vizShown", "musicTitle", "vizHideSilent", "levelNumbers"],
        windows: ["windowBorderWidth", "windowBorderFocused", "windowBorderFocusedHex", "windowBorderUnfocused",
                  "windowBorderUnfocusedHex", "windowRounding", "windowRadius", "windowShadow", "tabBar",
                  "focusedOpacity", "unfocusedOpacity", "windowAnim", "edgeGap", "animWindows"],
        flyout: ["flyoutWidth", "spacing", "rowScale", "fontFamily", "fontSize", "headingUpper", "headingRule",
                 "headingMark", "headingMarkColour", "headingSize", "levelColour", "flyoutAnim"],
        launcher: ["launcherLayout", "launcherPosition", "launcherDetails", "launcherRows"],
        all: ["look", "accent", "accentText", "colourGood", "colourAlert", "style", "styleOptions", "radius",
              "plain", "shadows", "gradient", "heavyLines", "seeThrough", "paletteBase", "paletteBar", "palettePanel",
              "paletteSurface", "paletteOverlay", "paletteBorder", "paletteMuted", "paletteSubtext", "paletteText",
              "paletteBright"]
    })
    readonly property string hot: {
        var k = hoverKey
        if (k === "") return ""
        if (k === "bar" || k === "windows" || k === "flyout" || k === "launcher" || k === "all") return k
        for (var r in parts)
            if (parts[r].indexOf(k) >= 0) return r
        return ""
    }
    readonly property real sc: kind === "bar" ? 0.8 : 0.62
    // the bar on its own edge, the rest off it
    readonly property bool atBottom: Theme.barPosition === "bottom"
    // the modules the preview draws (the rest show only now and then), and
    // the ones the Bar tab has settings for
    readonly property var drawn: ["controlcentre", "activeapp", "search", "taskview", "workspaces", "windows", "clock",
        "visualizer", "weather", "tray", "notifications", "bluetooth", "network", "volume", "battery"]
    readonly property var pickable: ["controlcentre", "workspaces", "windows", "clock", "music", "tray"]
    // below the bar: the flyout, the launcher or the windows
    readonly property Item below: kind === "flyout" ? flyout : kind === "launcher" ? launcher
        : kind === "windows" ? desk : null
    width: parent ? parent.width : 0
    height: Math.round(stage.height * sc) + Theme.spaceL * 2
    radius: Theme.sectionRadius
    color: Theme.glass ? Theme.panelTone : Theme.base

    Image {
        anchors.fill: parent
        source: Wallpaper.current !== "" ? "file://" + Wallpaper.current : ""
        sourceSize.width: 640
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: 0.85
    }

    Item {
        id: stage
        x: Theme.spaceL
        y: Theme.spaceL
        width: (lp.width - Theme.spaceL * 2) / lp.sc
        height: Theme.barHeight + (lp.below ? Theme.spaceS + lp.below.height : 0)
        scale: lp.sc
        transformOrigin: Item.TopLeft

        Item {
            id: barItem
            width: parent.width
            height: Theme.barHeight
            y: lp.atBottom && lp.below ? lp.below.height + Theme.spaceS : 0

            Rectangle {
                visible: !Theme.barIslands
                width: parent.width
                height: Theme.barHeight
                radius: Theme.barFloating ? Theme.barRadius : Theme.radiusSmall
                color: Qt.rgba(Theme.barTone.r, Theme.barTone.g, Theme.barTone.b, Theme.barOpacity)
                border.width: Theme.barFloating ? Theme.borderWidth : 0
                border.color: Theme.stroke
            }

            // the bar's three sections in the order the style and Bar
            // Widgets give them, each on its own island under Islands
            Repeater {
                id: sections
                model: Settings.widgetSections

                Item {
                    id: sect
                    required property string modelData
                    readonly property var keys: Settings.widgetOrder(modelData)
                        .filter(k => lp.drawn.indexOf(k) !== -1 && Settings.widgetVisible(k))
                    readonly property int edge: Theme.barInset + Theme.moduleGap
                    visible: keys.length > 0
                    width: grp.width
                    height: Theme.barHeight
                    // the centre group in the middle, unless that runs it
                    // into either side's
                    x: {
                        if (modelData === "left") return edge
                        if (modelData === "right") return barItem.width - width - edge
                        var l = sections.count > 2 ? sections.itemAt(0) : null
                        var r = sections.count > 2 ? sections.itemAt(2) : null
                        var lo = l && l.visible ? l.x + l.width + edge * 2 : 0
                        var hi = r && r.visible ? r.x - width - edge * 2 : barItem.width - width
                        return Math.max(lo, Math.min(Math.round((barItem.width - width) / 2), hi))
                    }

                    Rectangle {
                        visible: Theme.barIslands
                        x: -sect.edge
                        width: parent.width + sect.edge * 2
                        height: parent.height
                        radius: Theme.barRadius
                        color: Qt.rgba(Theme.barTone.r, Theme.barTone.g, Theme.barTone.b, Theme.barOpacity)
                        border.width: Theme.borderWidth
                        border.color: Theme.stroke
                    }

                    PreviewGroup {
                        id: grp
                        Repeater {
                            model: sect.keys
                            PreviewModule {}
                        }
                    }
                }
            }
        }

        // one bar module as it's set; on the Bar tab a click on one with
        // settings of its own picks it
        component PreviewModule: Item {
            id: pm
            required property string modelData
            readonly property string key: modelData
            readonly property string pid: key === "visualizer" ? "music" : key
            readonly property bool pickable: lp.kind === "bar" && lp.pickable.indexOf(pid) !== -1
            readonly property bool textClock: key === "clock" && lp.kind !== "bar"
            readonly property string art: key === "controlcentre" ? (lp.kind === "bar" ? "controlIcon" : "")
                : key === "workspaces" ? "workspaceStyle" : key === "windows" ? "windowStyle"
                : key === "clock" && lp.kind === "bar" ? "clockStyle"
                : key === "visualizer" && Settings.vizShown ? "vizStyle" : ""
            readonly property string artValue: ({ controlcentre: Settings.controlIcon, workspaces: Settings.workspaceStyle,
                windows: Settings.windowStyle, clock: Settings.clockStyle, visualizer: Settings.vizStyle })[key] || ""
            // narrower under the flyout, launcher and windows, where the bar is smaller
            readonly property real artWidth: Theme.fs((lp.kind === "bar"
                ? { controlcentre: 28, workspaces: 130, windows: 120, clock: 130, visualizer: 60 }
                : { workspaces: 80, windows: 70, visualizer: 44 })[key] || 0)
            readonly property string glyph: key === "controlcentre" ? (art === "" ? Theme.controlGlyph : "")
                : key === "visualizer" ? (art === "" ? "󰝚" : "")
                : ({ tray: Settings.trayDrawer ? "󰅁" : "󰀻  󰒓", network: "󰖩", bluetooth: "󰂯", notifications: "󰂚",
                     weather: "󰖐", search: "󰍉", taskview: "󰕮", activeapp: "󰀵", volume: "󰕾", battery: "󰂄" })[key] || ""
            width: mf.implicitWidth
            height: Theme.barHeight

            ModuleFrame {
                id: mf
                active: (lp.kind === "bar" && lp.picked === pm.pid) || (lp.kind === "flyout" && pm.key === "volume")
                readonly property bool level: pm.key === "volume" || pm.key === "battery"
                fixedWidth: level && !Theme.textBar ? Theme.moduleWidth : 0
                fillValue: !level || Theme.textBar ? -1 : pm.key === "volume" ? 0.45 : 0.8
                fillColor: pm.key === "battery" ? Theme.good : Theme.gaugeFill
                Item {
                    visible: pm.art !== ""
                    readonly property string value: pm.artValue
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    width: visible ? pm.artWidth : 0
                    height: Theme.fs(28)
                    ModuleArt { kind: pm.art; width: parent.width }
                }
                PreviewGlyph { visible: pm.glyph !== "" && !(mf.level && Theme.textBar); text: pm.glyph }
                Text {
                    visible: mf.level && Theme.textBar
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    text: pm.key === "volume" ? "VOL 45%" : "BAT 80%"
                    color: mf.active ? Theme.textOnAccent : Theme.textStrong
                    font.family: Theme.fontText
                    font.pixelSize: Theme.barLabelSize
                    font.weight: Theme.weightBody
                }
                Text {
                    visible: pm.textClock
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    text: Qt.formatDateTime(new Date(), Theme.timeFormat)
                    color: Theme.textStrong
                    font.family: Theme.fontText
                    font.pixelSize: Theme.barLabelSize
                    font.weight: Theme.weightBody
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: pm.pickable
                cursorShape: Qt.PointingHandCursor
                onClicked: lp.pick(pm.pid)
            }
        }

        // --- flyout --------------------------------------------------------
        PanelFrame {
            id: flyout
            visible: lp.kind === "flyout"
            readonly property int padX: Theme.channelWidth * 2 + 2 + Theme.spaceM
            readonly property int padY: Theme.channelWidth * 2 + 2 + Theme.spaceXs
            anchors.right: parent.right
            y: lp.atBottom ? 0 : Theme.barHeight + Theme.spaceS
            width: Theme.fit(260 * Settings.flyoutWidth / 100) + padX * 2
            height: flyCol.implicitHeight + padY * 2
            ground: Theme.glass ? Theme.panelFill : Theme.surface

            SectionRuns {
                x: Theme.channelWidth + 2
                width: flyout.width - x * 2
                height: flyout.height
                column: flyCol
                columnY: flyCol.y
                padY: Theme.spaceXs
            }

            Column {
                id: flyCol
                readonly property bool isFlyoutPage: true
                readonly property bool sectioned: true
                x: flyout.padX
                y: flyout.padY
                width: flyout.width - flyout.padX * 2
                spacing: Theme.flyoutSpacing

                FlyoutHeading { text: "VOLUME  45%"; shellFont: true }
                Slider { width: parent.width; value: 45; shellStyle: true }
                FlyoutDivider {}
                FlyoutAction { icon: "󰕾"; label: "Mute"; checked: false; shellStyle: true }
                FlyoutRow { label: "Speakers"; highlighted: true; shellFont: true }
                FlyoutRow { label: "More in Settings"; trailing: "󰁔"; shellFont: true }
            }
        }

        // --- launcher ------------------------------------------------------
        PanelFrame {
            id: launcher
            visible: lp.kind === "launcher"
            readonly property int pad: Theme.channelWidth * 2 + 3 + Theme.spaceL
            // the newer layouts as the nearest of these three
            readonly property string layout: ({ spotlight: "list", bar: "list", drawer: "list",
                home: "grid", start: "grid", mosaic: "grid", activities: "grid" })[Theme.launcherLayout] || Theme.launcherLayout
            x: Math.round((parent.width - width) / 2)
            y: lp.atBottom ? 0 : Theme.barHeight + Theme.spaceS
            width: Math.min(parent.width, Theme.fit(Theme.launcherPosition === "full" ? 760 : 600))
            height: lCol.implicitHeight + pad * 2
            ground: Theme.glass ? Theme.panelFill : Theme.panel

            Column {
                id: lCol
                x: launcher.pad
                y: launcher.pad
                width: launcher.width - launcher.pad * 2
                spacing: Theme.spaceM

                Rectangle {
                    width: parent.width
                    height: Theme.rowHeightTall
                    radius: Theme.radiusInner
                    color: Theme.fieldFill
                    border.width: Theme.borderWidth
                    border.color: Theme.strokeFocus
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Theme.spaceL
                        text: "󰍉  fir"
                        color: Theme.textStrong
                        font.family: Theme.fontText
                        font.pixelSize: Theme.fontBody
                        font.weight: Theme.weightBody
                    }
                }

                // list: rows, a second line under each with details on
                Column {
                    visible: launcher.layout === "list"
                    width: parent.width
                    Repeater {
                        model: [["󰈹", "Firefox", "Web browser"], ["󰉋", "Files", "File manager"], ["󰛖", "Fira Code", "Font"]]
                        FlyoutRow {
                            required property var modelData
                            required property int index
                            leadingIcon: modelData[0]
                            label: modelData[1]
                            note: Theme.launcherDetails ? modelData[2] : ""
                            highlighted: index === 0
                            shellFont: true
                        }
                    }
                }

                // grid: large icons, four across
                Row {
                    visible: launcher.layout === "grid"
                    spacing: Theme.spaceL
                    Repeater {
                        model: ["󰈹", "󰉋", "󰆍", "󰨞"]
                        Rectangle {
                            required property string modelData
                            required property int index
                            width: Theme.fs(64)
                            height: width
                            radius: Theme.radiusInner
                            color: index === 0 ? Theme.selectedFill : "transparent"
                            border.width: index === 0 ? Theme.borderWidth : 0
                            border.color: Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData
                                color: Theme.textStrong
                                font.family: Theme.fontIcon
                                font.pixelSize: Theme.fs(30)
                            }
                        }
                    }
                }

                // line: one row of names, dmenu-like
                Row {
                    visible: launcher.layout === "line"
                    spacing: Theme.spaceL
                    Repeater {
                        model: ["Firefox", "Files", "Fira Code"]
                        Rectangle {
                            required property string modelData
                            required property int index
                            width: lineText.implicitWidth + Theme.spaceM * 2
                            height: Theme.chipHeight
                            radius: Theme.radiusSmall
                            color: index === 0 ? Theme.accent : "transparent"
                            Text {
                                id: lineText
                                anchors.centerIn: parent
                                text: parent.modelData
                                color: parent.index === 0 ? Theme.textOnAccent : Theme.text
                                font.family: Theme.fontText
                                font.pixelSize: Theme.fontBody
                                font.weight: Theme.weightBody
                            }
                        }
                    }
                }
            }
        }

        // --- windows -------------------------------------------------------
        Item {
            id: desk
            visible: lp.kind === "windows"
            y: lp.atBottom ? 0 : Theme.barHeight
            width: parent.width
            height: Theme.fs(170)
            readonly property int gapOut: Settings.edgeGap
            readonly property int gapIn: Theme.fs(4)

            Repeater {
                model: 2
                Rectangle {
                    required property int index
                    readonly property bool focused: index === 0
                    x: desk.gapOut + index * (width + desk.gapIn * 2)
                    y: desk.gapOut + Theme.spaceS
                    width: (desk.width - desk.gapOut * 2 - desk.gapIn * 2) / 2
                    height: desk.height - y - desk.gapOut
                    radius: Theme.windowRadius
                    color: Theme.glass ? Theme.panelTone : Theme.panel
                    opacity: (focused ? Settings.focusedOpacity : Settings.unfocusedOpacity) / 100
                    border.width: Theme.windowBorderWidth
                    border.color: focused ? Theme.windowBorderActive : Theme.windowBorderInactive

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        radius: Math.max(0, parent.radius - parent.border.width)
                        color: "black"
                        visible: !parent.focused
                        opacity: lp.dimStrength
                    }

                    Column {
                        x: Theme.spaceL
                        y: Theme.spaceL
                        spacing: Theme.spaceS
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                width: Theme.fs(index === 0 ? 120 : 200 - index * 30)
                                height: Theme.fs(8)
                                radius: 2
                                color: index === 0 ? Theme.subtext : Theme.overlay
                            }
                        }
                    }
                }
            }
        }

        // the part the setting under the pointer changes, ringed
        component Outline: Rectangle {
            property Item target: null
            property string part: ""
            visible: !!target && target.visible && (lp.hot === part || lp.hot === "all")
            x: target ? target.x - Theme.spaceXs : 0
            y: target ? target.y - Theme.spaceXs : 0
            width: target ? target.width + Theme.spaceXs * 2 : 0
            height: target ? target.height + Theme.spaceXs * 2 : 0
            radius: Theme.radiusInner
            color: "transparent"
            border.width: Math.max(2, Theme.borderWidth * 2)
            border.color: Theme.accent
        }
        Outline { target: barItem; part: "bar" }
        Outline { target: flyout; part: "flyout" }
        Outline { target: launcher; part: "launcher" }
        Outline { target: desk; part: "windows" }
    }

    // Hyprland's dimming of the unfocused window, as the Desktop tab has it
    readonly property real dimStrength: {
        var p = parent
        while (p && p.hyprField === undefined) p = p.parent
        if (!p) return 0
        var on = p.hyprField(["decoration"], "dim_inactive").value === true
        return on ? Number(p.hyprField(["decoration"], "dim_strength").value) || 0 : 0
    }

    // Static previews absorb input; the Bar tab's modules are interactive.
    MouseArea {
        anchors.fill: parent
        enabled: lp.kind !== "bar"
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
    }
}
