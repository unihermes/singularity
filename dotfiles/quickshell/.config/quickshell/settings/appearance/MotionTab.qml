// Appearance's Motion tab, as a timeline. SPEED is the one dial for
// everything. ANIMATIONS is a track per part (windows, workspaces, the
// shell) over a ruler in ms, each bar as long as that part's animations
// take now; dragging a bar's end sets its speed, and how flyouts open sits
// at the end of the shell's. The window animations follow as tiles that
// play while hovered. With Animations off, SPEED is all there is.

import Quickshell
import QtQuick
import "../../services"
import ".."
import "../../controls"

SettingsTab {
    tabId: "motion"

    FlyoutHeading { text: "SPEED" }

    SettingsField {
        label: "Animations"
        hint: Settings.animTime === 0 ? "Off: everything is instant" : "The shell's and Hyprland's, every track at once"
        FlyoutSliderRow {
            anchors.right: parent.right
            width: Theme.fit(300)
            label: ""
            suffix: "%"
            value: Settings.animTime
            minimum: Settings.limits.animTime.min
            maximum: Settings.limits.animTime.max
            marks: Settings.animTimeMarks
            onMoved: v => Settings.set("animTime", v)
        }
    }

    Item { visible: tracks.moving; width: 1; height: Theme.spaceM }
    FlyoutHeading { visible: tracks.moving; text: "ANIMATIONS" }

    SettingsNote { visible: tracks.moving; text: "A track per part, as long as its animations take; drag a bar's end to set its speed" }

    // the ruler over the lanes, lined up with them
    Item {
        id: tracks
        readonly property bool moving: Settings.animTime > 0
        visible: moving
        width: parent.width
        height: Theme.fontCaption + Theme.spaceXs

        Item {
            x: windowsTrack.labelWidth
            width: parent.width - x - windowsTrack.trailingWidth - Theme.spaceL
            height: parent.height

            Repeater {
                model: 5
                Text {
                    required property int index
                    x: Math.min(parent.width - width, Math.max(0, parent.width * index / 4 - width / 2))
                    text: index * 100 + (index === 4 ? " ms" : "")
                    color: Theme.subtext
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontCaption
                }
            }
        }
    }

    SpeedTrack {
        id: windowsTrack
        label: "Window speed"
        hint: "Open, close, move; the sidebars too"
        key: "animWindows"
        base: 200
    }

    SpeedTrack {
        label: "Workspace speed"
        hint: "And the scratchpad"
        key: "animWorkspaces"
        base: 200
    }

    SpeedTrack {
        label: "Shell speed"
        hint: "Flyouts and hovers"
        key: "animShell"
        base: 150

        SettingsDropdown {
            anchors.right: parent.right
            width: parent.width
            // one joined to the bar only fades (FlyoutPanel)
            readonly property bool joined: Theme.flyoutGrown || (Theme.glass && !Theme.plain)
            model: Settings.choices.flyoutAnim.filter(v => !joined || (v !== "drop" && v !== "scale"))
            current: Settings.flyoutAnim
            labelFor: v => Settings.choiceLabel(v, "flyoutAnim")
            onPicked: v => Settings.set("flyoutAnim", v)
        }
    }

    // each tile plays its animation while the pointer is on it
    Tiles { key: "windowAnim"; label: "Window animation"; hint: "Windows, the scratchpad and the sidebars; hover to play"; art: animArt; columns: 4; tileHeight: Theme.fs(64) }

    Component { id: animArt; ModuleArt { kind: "windowAnim" } }
}
