// A clickable bar module: icon, optional readout, and the click that opens
// its flyout, in a full-height Item so the whole bar height clicks.

import QtQuick
import "../services"

Item {
    id: root

    property string icon: ""
    // a level's name, which Terminal's bar writes in the icon's place (VOL)
    property string word: ""
    readonly property bool worded: Theme.textBar && word !== ""
    // open on Terminal's accent block, which a level's fill takes the place of
    readonly property bool onBlock: Theme.textBar && active && !(worded && !fillHidden)
    property string label: ""
    // highlights the module while its flyout is open
    property bool active: false
    // false when the open state is a sidebar, not a flyout (ModuleFrame)
    property bool tabbable: true
    // dims the icon when the thing it represents is off/absent
    property bool dimmed: false
    property bool acceptWheel: false
    property int padH: Theme.modulePadH
    property int iconSize: Theme.iconSize
    // -1 for a normal chip; 0..1 replaces the readout with a fill bar and
    // the exact number moves into the flyout (Plain bar, or Level numbers: the number as text)
    property real fillValue: -1
    readonly property bool levelText: (Theme.barPlain || Theme.textBar && word !== "" || Settings.levelNumbers) && isLevel && fillValue >= 0
    // the number stands without its fill; Terminal's has both unless Level numbers is on
    readonly property bool fillHidden: levelText && (!worded || Settings.levelNumbers)
    // a level's warning colour (a low battery) carries into its text when there is no fill
    readonly property bool textTinted: fillHidden && !Qt.colorEqual(fillColor, Theme.gaugeFill)
    // false for a fill that is a warning, not a level (privacy): never a percent
    property bool isLevel: true
    property color fillColor: Theme.gaugeFill
    property int fixedWidth: 0
    // the width the chip adds around its content: padding and brackets
    readonly property int chrome: frame.chrome
    // ...and around the label, which also has the icon and its gap beside it
    readonly property real labelChrome: chrome
        + (icon !== "" ? iconText.implicitWidth + frame.spacing : 0)
    // caps the label and elides it, for text of unbounded length (a track
    // title); 0 lets the label take whatever width it needs
    property int labelMaxWidth: 0
    // the label in the strong weight (the menu bar's app name)
    property bool labelBold: false
    // overrides the lightness-based colour, for the few modules whose whole
    // point is to be noticed (privacy, failed units)
    property color iconColor: "transparent"
    // a count in a bubble on the icon's top-right corner, drawn over the
    // chip so its width doesn't change; 0 hides it
    property int badge: 0
    // the alert colour, for a count that's trouble (failed services)
    property bool badgeAlert: false
    // a small dot on the same corner, for a state with no count (a device
    // running low, the phone on screen); the badge wins
    property bool dot: false
    property color dotColor: Theme.alert
    // the icon turns, for work under way (Updates installing)
    property bool spinning: false

    readonly property int badgeInset: Theme.borderWidth + 1

    signal activated()

    // Slides to its new slot when Bar Widgets reorders the bar; the bar
    // switches this on once startup layout has settled (shell.qml)
    property bool slideX: false
    Behavior on x {
        enabled: root.slideX
        NumberAnimation { duration: Theme.durMedium; easing.type: Theme.ease }
    }
    signal middleClicked()
    signal rightClicked()
    signal wheeled(int delta)

    // Glass's level chips: the percent beside a centred icon
    readonly property bool glassLevel: Theme.glass && !Theme.plain && fillValue >= 0
    // Gauge icons are always bright: they sit on top of the fill, and the
    // fill sweeps under them, so anything dimmer loses contrast as it passes.
    readonly property color fg: active && fillValue < 0 && Theme.moduleOpenFill && !(Theme.glassTab && tabbable) ? Theme.textOnAccent
        : (active || fillValue >= 0)
        ? Theme.textStrong
        : (dimmed ? Theme.textDisabled : Theme.text)

    implicitWidth: frame.implicitWidth
    implicitHeight: Theme.barHeight

    ModuleFrame {
        id: frame
        anchors.centerIn: parent
        active: root.active
        tabbable: root.tabbable
        padH: root.padH
        fillValue: root.fillHidden ? -1 : root.fillValue
        fillColor: root.worded ? Theme.underText(root.fillColor) : root.fillColor
        // room for 100%, so the fill's track never changes width
        fixedWidth: root.worded && !root.fillHidden ? Math.ceil(wordMetrics.advanceWidth) + root.chrome
            : root.levelText ? 0 : root.fixedWidth

        Text {
            id: iconText
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: root.worded ? labelText.anchors.verticalCenterOffset : 0
            visible: root.icon !== ""
            text: root.worded ? root.word : root.icon
            color: root.onBlock ? Theme.textOnAccent
                : root.worded ? (root.textTinted ? root.fillColor : Theme.textStrong)
                : root.iconColor.a > 0 ? root.iconColor : root.fg
            font.family: Theme.fontIcon
            font.pixelSize: root.worded ? Theme.barLabelSize : root.iconSize
            font.weight: root.worded ? Theme.weightBody : Font.Normal

            RotationAnimation on rotation {
                running: root.spinning
                loops: Animation.Infinite
                from: 0; to: 360
                duration: Theme.durPulse * 2
                onRunningChanged: if (!running) iconText.rotation = 0
            }

            Rectangle {
                visible: root.badge > 0
                // over the icon's corner, but kept inside the chip's
                // outline, clear of its stroke
                x: Math.min(parent.width - width * 0.3, parent.width + root.chrome / 2 - width - root.badgeInset)
                y: Math.max(parent.height / 2 - frame.chipHeight / 2 + root.badgeInset,
                    parent.height / 2 - Theme.iconSize / 2 - height / 2 + 1)
                height: Math.round(Theme.barFs(9) * 1.3)
                width: Math.max(height, badgeText.implicitWidth + 4)
                radius: Theme.pill(height)
                color: root.badgeAlert ? Theme.alert : Theme.accent
                border.width: 1
                border.color: Theme.bar

                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: root.badge > 99 ? "99+" : root.badge
                    color: root.badgeAlert ? Theme.base : Theme.textOnAccent
                    font.family: Theme.fontText
                    font.pixelSize: Theme.barFs(9)
                    font.weight: Font.Bold
                }
            }

            Rectangle {
                visible: root.dot && root.badge === 0
                x: Math.min(parent.width - width / 2, parent.width + root.chrome / 2 - width - root.badgeInset)
                y: Math.max(parent.height / 2 - frame.chipHeight / 2 + root.badgeInset,
                    parent.height / 2 - Theme.iconSize / 2 - height / 2 + 1)
                width: Math.round(Theme.barFs(9) * 0.7)
                height: width
                radius: width / 2
                color: root.dotColor
                border.width: 1
                border.color: Theme.bar
            }
        }

        Text {
            id: labelText
            anchors.verticalCenter: parent.verticalCenter
            // shifted down by the gap between line box and ink centres, so
            // digits don't sit high
            anchors.verticalCenterOffset: root.stacked ? -1 : root.inkNudge(labelInk)
            visible: text !== ""
            text: root.levelText || root.glassLevel ? Math.round(root.fillValue * 100) + "%" : root.label
            width: root.labelMaxWidth > 0 ? Math.min(implicitWidth, root.labelMaxWidth) : implicitWidth
            elide: Text.ElideRight
            color: root.onBlock ? Theme.textOnAccent : root.textTinted ? root.fillColor
                : root.worded ? Theme.textStrong : root.fg
            font.family: Theme.fontText
            font.pixelSize: root.stacked ? Theme.stackLabelSize : Theme.barLabelSize
            font.weight: root.labelBold || root.glassLevel ? Theme.weightStrong : Theme.weightBody
            horizontalAlignment: Text.AlignHCenter
            // two lines keep clear of the bar's edges, whatever the font's own spacing
            lineHeight: root.stacked ? Math.min(0.95, Theme.stackLineHeight / labelMetrics.height) : 1
        }
    }

    // a label of two lines (the clock's Stack style), set a size smaller
    readonly property bool stacked: label.indexOf("\n") !== -1

    FontMetrics {
        id: labelMetrics
        font: labelText.font
    }

    TextMetrics {
        id: wordMetrics
        font: labelText.font
        text: "VOL 100%"
    }

    // A fixed reference string, not the live text: per-glyph ink varies, and
    // following the label would make it bob every time the number changed.
    TextMetrics {
        id: labelInk
        font: labelText.font
        text: "0"
    }

    function inkNudge(m) {
        var line = (m.boundingRect.top + m.boundingRect.bottom) / 2
        var ink  = (m.tightBoundingRect.top + m.tightBoundingRect.bottom) / 2
        return line - ink
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) root.middleClicked()
            else if (mouse.button === Qt.RightButton) root.rightClicked()
            else root.activated()
        }
        // accumulate to one notch per step so a touchpad flick doesn't
        // jump the level, and sideways swipes (y = 0) do nothing
        property real wheelAccum: 0
        onWheel: wheel => {
            if (!root.acceptWheel) return
            wheelAccum += wheel.angleDelta.y
            while (Math.abs(wheelAccum) >= 120) {
                root.wheeled(wheelAccum > 0 ? 1 : -1)
                wheelAccum -= wheelAccum > 0 ? 120 : -120
            }
        }
    }
}
