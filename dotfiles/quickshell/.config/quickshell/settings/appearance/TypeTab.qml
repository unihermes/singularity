// Appearance's Type tab: the shell's font and size (SHELL FONT), how
// headings are set (HEADINGS), then how apps
// outside the shell look (APPS): their font, icons (a few shown beside the
// label) and cursor with its size.

import Quickshell
import QtQuick
import "../../services"
import "../../flyouts"
import ".."

SettingsTab {
    id: typeTab
    tabId: "type"

    FlyoutHeading { text: "SHELL FONT" }

    // The box shows the font in use, set in itself, and the list sets every
    // choice in its own font (one new since startup, once picked).
    SettingsField {
        label: "Font"
        defaultKey: "fontFamily"
        hint: Theme.fontText !== Settings.fontFamily
            ? page.label(Settings.fontFamily) + " isn't available, so " + page.label(Theme.fontText) + " stands in"
            : "Text and icons alike"

        SettingsDropdown {
            anchors.right: parent.right
            model: Fonts.available
            maxRows: 12
            onOpenChanged: if (open) Fonts.refresh()
            current: Theme.fontText
            labelFor: v => page.label(v)
            fontFor: v => Fonts.has(v) ? v : Theme.textFont(QsWindow.window)
            onPicked: v => Settings.set("fontFamily", v)
        }
    }

    // a picked font Qt couldn't load while running (see Fonts.qml)
    SettingsField {
        visible: Fonts.pending.length > 0
        label: Fonts.pending.length === 1 ? "1 new font" : Fonts.pending.length + " new fonts"
        hint: Fonts.pending.map(f => page.label(f)).join(", ") + " — usable after a restart"

        FlyoutChip {
            anchors.right: parent.right
            text: "Restart shell"
            onClicked: Session.restartShell()
        }
    }

    NumberSlider { label: "Font size"; hint: "Everything else scales with it"; key: "fontSize"; suffix: " px" }

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading { text: "HEADINGS" }

    // The mark before every heading: a preset, a shape or none; a mark of
    // its own set before stays on the list
    readonly property var markNames: ({
        "//": "Slashes", "::": "Colons", "§": "Section sign", "»": "Guillemet", "❯": "Prompt",
        ">_": "Terminal", "├─": "Branch", "▸": "Arrow", "•": "Dot",
        "shape-bar": "Accent bar", "shape-brackets": "Brackets", "shape-tab": "Rule tab",
        "shape-tag": "Filled tag", "": "None"
    })
    readonly property var markChoices: {
        var keys = Object.keys(markNames)
        return keys.indexOf(Settings.headingMark) === -1 ? keys.concat([Settings.headingMark]) : keys
    }

    SettingsField {
        label: "Mark"
        defaultKey: "headingMark"
        hint: "Drawn before every heading, in its colour"

        Row {
            anchors.right: parent.right
            spacing: Theme.spaceM

            SettingsDropdown {
                width: Theme.fit(160)
                model: typeTab.markChoices
                maxRows: model.length
                labelItem: MarkSample { names: typeTab.markNames }
                current: Settings.headingMark
                onPicked: v => Settings.set("headingMark", v)
            }
            // the mark's colour
            Choices { key: "headingMarkColour"; visible: !Settings.unused[key]; anchors.right: undefined }
        }
    }

    // Case, the rule and the size
    SettingsField {
        label: "Case"
        defaultKey: "headingUpper"
        FlyoutSegmented {
            anchors.right: parent.right
            fill: false
            model: [{ value: true, text: "VOLUME" }, { value: false, text: "Volume" }]
            current: Settings.headingUpper
            onPicked: v => Settings.set("headingUpper", v)
        }
    }

    SettingsField {
        label: "Heading rule"
        defaultKey: "headingRule"
        hint: "A line out to the panel's edge"
        OnChip { on: Settings.headingRule; onClicked: Settings.set("headingRule", !Settings.headingRule) }
    }

    SettingsField {
        label: "Heading size"
        hint: "Relative to body text"
        Choices { key: "headingSize" }
    }


    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading { text: "APPS" }

    // GTK/Qt apps' own font, independent of the shell's Font above
    SettingsField {
        label: "System font"
        hint: "GTK and Qt apps outside the shell"

        SettingsDropdown {
            anchors.right: parent.right
            model: Fonts.available
            maxRows: 12
            onOpenChanged: if (open) Fonts.refresh()
            current: Settings.systemFontFamily
            labelFor: v => page.label(v)
            fontFor: v => Fonts.has(v) ? v : Theme.textFont(QsWindow.window)
            onPicked: v => Settings.set("systemFontFamily", v)
        }
    }

    SettingsField {
        label: "Icons"
        hint: Settings.iconTheme !== Quickshell.env("QS_ICON_THEME")
            ? "GTK now, Qt apps when next opened; the shell after a restart"
            : "GTK now, Qt when next opened"

        // a few apps' icons from the theme picked here
        labelExtras: Repeater {
            model: DesktopThemes.preview
            Image {
                required property string modelData
                width: Theme.fs(20)
                height: width
                sourceSize: Qt.size(width * 2, height * 2)
                source: "file://" + modelData
                asynchronous: true
            }
        }

        SettingsDropdown {
            anchors.right: parent.right
            model: DesktopThemes.icons
            current: Settings.iconTheme
            labelFor: v => DesktopThemes.label(v)
            onPicked: v => Settings.set("iconTheme", v)
        }

        Component.onCompleted: DesktopThemes.refreshPreview()
    }

    // The shell's own icons use the theme it started with (QS_ICON_THEME)
    SettingsField {
        visible: Settings.iconTheme !== Quickshell.env("QS_ICON_THEME")
        label: "Shell icons"
        hint: "Still " + DesktopThemes.label(Quickshell.env("QS_ICON_THEME")) + " until the shell restarts"

        FlyoutChip {
            anchors.right: parent.right
            text: "Restart shell"
            onClicked: Session.restartShell()
        }
    }

    // the theme and its size on one row
    SettingsField {
        label: "Cursor"
        hint: "When apps next open"
        labelWidth: typeTab.width - cursorControls.width - Theme.spaceL

        Row {
            id: cursorControls
            anchors.right: parent.right
            spacing: Theme.spaceM

            SettingsDropdown {
                width: Theme.fit(220)
                model: DesktopThemes.cursors
                current: Settings.cursorTheme
                labelFor: v => DesktopThemes.label(v)
                onPicked: v => Settings.set("cursorTheme", v)
            }

            FlyoutStepper {
                width: Theme.fit(130)
                value: Settings.cursorSize
                minimum: Settings.limits.cursorSize.min
                maximum: Settings.limits.cursorSize.max
                suffix: "px"
                valueWidth: 48
                onStepped: d => Settings.step("cursorSize", d * 4)
            }
        }
    }
}
