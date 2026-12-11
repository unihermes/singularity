// Appearance's Panels tab: POPUPS (the level popup, the flyouts' size, and
// the way to the notification popups' own settings), LAUNCHER and OVERLAYS
// (the switcher, the overview, the power menu, the backdrop behind them).
// Each section is a picture of its panels as they're set (PanelArt) beside
// its settings: choices as segments, sizes as sliders, on/off as switches.
// A size that doesn't apply rests dimmed. Nothing folds away.

import Quickshell
import QtQuick
import "../../services"
import "../../flyouts"
import ".."

SettingsTab {
    tabId: "panels"

    FlyoutHeading { text: "POPUPS" }

    Beside {
        kind: "popups"
        side: true

        SettingsField {
            label: "Notification popups"
            hint: "Set on Notifications"
            FlyoutChip {
                anchors.right: parent.right
                text: "Open Notifications"
                onClicked: page.goTo("notifications")
            }
        }
        SettingsField {
            label: "Level popup"
            hint: Settings.islandActive ? "In the clock island instead" : "Volume and brightness"
            Choices { key: "levelStyle"; live: !Settings.islandActive }
        }
        Stepper { slider: true; label: "Flyout width"; hint: "For long names"; key: "flyoutWidth"; step: 10; suffix: "%" }
    }

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading {
        text: "LAUNCHER"
        control: Component {
            FlyoutChip {
                text: "Open launcher"
                onClicked: Quickshell.execDetached(["qs", "ipc", "call", "launcher", "toggle", "apps"])
            }
        }
    }

    Tiles { key: "launcherLayout"; label: "Launcher layout"; art: launcherArt; columns: 5; tileHeight: Theme.fs(40); inline: true }

    Beside {
        kind: "launcher"
        side: true

        SettingsField {
            label: "Launcher position"
            hint: Theme.launcherPlaced ? "" : "Set by the layout"
            Choices { key: "launcherPosition"; live: Theme.launcherPlaced }
        }
        SettingsField {
            label: "Launcher details"
            defaultKey: "launcherDetails"
            hint: Settings.launcherDetails ? "Descriptions and key hints" : "Names only"
            OnChip { on: Settings.launcherDetails; onClicked: Settings.set("launcherDetails", !Settings.launcherDetails) }
        }
        Stepper {
            slider: true
            label: "Rows shown"; key: "launcherRows"
            hint: "Before it scrolls"
        }
    }

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading {
        text: "OVERLAYS"
        control: Component {
            Row {
                spacing: Theme.spaceS
                FlyoutChip {
                    text: "Overview"
                    onClicked: Quickshell.execDetached(["qs", "ipc", "call", "overlay", "toggle"])
                }
                FlyoutChip {
                    text: "Power menu"
                    onClicked: Quickshell.execDetached(["qs", "ipc", "call", "power", "menu"])
                }
            }
        }
    }

    Beside {
        kind: "overlays"
        side: true

        SettingsField {
            label: "Window switcher"
            hint: "ALT+Tab"
            Choices { key: "altTabStyle" }
        }
        SettingsField {
            label: "Switcher windows"
            hint: "And the bar's window list"
            Choices { key: "altTabScope" }
        }
        SettingsField {
            label: "Switcher blur"
            defaultKey: "altTabBlur"
            hint: "Frosted backdrop behind ALT+Tab"
            OnChip { on: Settings.altTabBlur; onClicked: Settings.set("altTabBlur", !Settings.altTabBlur) }
        }
        SettingsField {
            label: "Workspace overview"
            hint: "SUPER+W"
            Choices { key: "overviewLayout" }
        }
        SettingsField {
            label: "Power menu"
            Choices { key: "powerStyle" }
        }
        SettingsField {
            label: "Backdrop"
            hint: "Behind the overlays"
            Choices { key: "overviewBackdrop" }
        }
        Stepper {
            slider: true
            label: "Overlay dimming"; key: "scrim"; step: 5; suffix: "%"
            enabled: Settings.overviewBackdrop === "dim"
            hint: enabled ? "How dark Dim is" : "With the Dim backdrop"
        }
    }

    Component { id: launcherArt; LauncherArt {} }
}
