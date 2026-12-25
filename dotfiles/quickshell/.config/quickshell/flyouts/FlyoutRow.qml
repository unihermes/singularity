// One line in a flyout: a label, an optional right-aligned value, and a
// click. Rows that are pure readout (battery health, time remaining) set
// `enabled: false` -- that drops the hover highlight and the pointer
// cursor so they don't advertise a click that does nothing.

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    // a preview of the shell inside a window keeps the shell's face
    property bool shellFont: false
    // for a Settings field after it (its hairline)
    readonly property bool isFlyoutRow: true
    readonly property var fontWindow: shellFont ? null : QsWindow.window

    property string label: ""
    property string trailing: ""
    // marks the current/active entry (connected network, paired device)
    property bool highlighted: false
    property bool enabled: true
    // the trailing text is the row's current setting (Top, Grayscale), not
    // a chevron or tick, so it reads like a stepper's value
    property bool trailingIsValue: false
    readonly property bool trailingGlyph: /[\ue000-\uf8ff\udb80-\udbbf]/.test(trailing)
    // the trailing value is trouble (a battery running low)
    property bool trailingAlert: false
    // a battery's level, 0..100, as a short meter before the trailing text,
    // lined up down a list; -1 for none. Green while charging, red with
    // trailingAlert.
    property int level: -1
    property bool charging: false
    // Glyphs in fixed-width cells at the right, in place of `trailing` while
    // that's empty: marks that have to line up down a list (a network's lock
    // and strength). "" leaves its cell blank.
    property var trailingIcons: []
    // a quiet word before the last of those glyphs, in a fixed column (a
    // network's strength in words beside its bars)
    property string iconsNote: ""
    // a quiet outlined word before everything at the right (Saved)
    property string tag: ""
    // a glyph in a fixed cell before the label (a device's type)
    property string leadingIcon: ""
    property color leadingColor: labelText.color
    // an image in the same cell, for an app's own icon
    property string leadingImage: ""
    // a quieter word straight after the label (a display's connector)
    property string note: ""
    // the note is styled text, for a part drawn brighter (a version's change)
    property bool noteStyled: false
    // the label's fixed width before the note, so notes line up down a
    // list (an alias's command); 0 sizes it to the label
    property real labelColumn: 0
    // a word in an accent tag before the trailing text (Primary)
    property string badge: ""
    // something is in flight (connecting, pairing, a rescan): the row's
    // text pulses until it settles, and the row stops taking clicks
    property bool busy: false
    // pulses like busy but still takes clicks, for work the same row
    // stops (a Bluetooth scan)
    property bool pulsing: busy
    // the label reports a failure (a refresh that didn't land)
    property bool alert: false

    signal activated()

    // the row can be dragged: past a few pixels a press becomes a drag,
    // reporting the pointer in window coordinates, and the release is a
    // drop rather than a click ((-1, -1) when the drag was cut short)
    property bool draggable: false
    property bool dragging: false
    signal dragMoved(point at)
    signal dropped(point at)

    // makes the row itself two clicks, for what can't be undone: the first
    // arms it -- alert-red, reading confirmText -- and the second, within
    // three seconds, emits activated()
    property string confirmText: ""
    readonly property bool armed: disarm.running

    // An optional second action (forget a network, remove a device), shown
    // on hover in place of the trailing text: an IconButton in confirm mode,
    // since what it does can't be undone from here. Armed, the label asks.
    property string actionIcon: ""
    property string actionHint: ""
    readonly property bool actionArmed: actionBtn.armed
    signal action()
    // or, for what's easily undone (ignore a package), a chip with this text
    // that acts on the first click
    property string actionText: ""
    // a plain second button before the action, acting on the first click
    // (make a popout a main window)
    property string extraIcon: ""
    signal extra()
    // the entry can't be used right now (a window a popout is blocking):
    // its label and image go quiet, though it still takes clicks
    property bool dimmed: false

    width: parent ? parent.width : 0
    readonly property bool compactMenu: {
        for (var p = parent; p; p = p.parent)
            if (p.compactMenu === true) return true
        return false
    }
    implicitHeight: compactMenu ? Math.max(Theme.row(20), Theme.fontBody + 2) : Theme.rowHeight

    // How the active entry is marked is the style's (Theme.rowMark): a
    // tick on the left edge, or an accent-tinted ground
    readonly property string mark: Theme.rowMark

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: -Theme.spaceS
        anchors.rightMargin: -Theme.spaceS
        radius: Theme.cardRadius(root)
        color: root.highlighted && mouse.containsMouse ? (Theme.glass ? Theme.washHover : Theme.hoverFill)
            : root.highlighted ? Theme.alpha(Theme.accent, mark === "tint" ? 0.24 : 0.18)
            : mouse.containsMouse ? (Theme.glass ? Theme.washHover : Theme.hoverFill) : "transparent"
    }

    // left edge tick on the active entry, instead of a fill: a filled row
    // would read as "hovered" next to the hover highlight
    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: -Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.indicatorWidth
        height: parent.height - 6
        radius: Theme.pill(width)
        color: Theme.accent

        visible: root.highlighted && root.mark === "tick"
    }

    Image {
        visible: root.leadingImage !== "" && root.leadingIcon === ""
        anchors.centerIn: leadText
        width: Theme.fontBody
        height: width
        sourceSize: Qt.size(width * 2, height * 2)
        source: root.leadingImage
        opacity: root.pulse * (root.dimmed ? 0.45 : 1)
    }

    Text {
        id: leadText
        visible: root.leadingIcon !== "" || root.leadingImage !== ""
        anchors.left: parent.left
        anchors.leftMargin: root.highlighted ? Theme.spaceM : 0
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconCell
        horizontalAlignment: Text.AlignHCenter
        text: root.leadingIcon
        color: root.leadingColor
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontBody
        font.weight: Theme.bodyWeight(root.fontWindow)
        opacity: root.pulse
    }

    Text {
        id: labelText
        anchors.left: leadText.visible ? leadText.right : parent.left
        anchors.leftMargin: leadText.visible ? (root.compactMenu ? Theme.spaceS : Theme.spaceM)
            : root.highlighted ? Theme.spaceM : 0
        anchors.verticalCenter: parent.verticalCenter
        // up to whatever sits at the right; the note takes what's left
        width: Math.max(0, Math.min(root.note === "" ? Infinity
            : root.labelColumn > 0 ? root.labelColumn : labelMetrics.advanceWidth + 1,
            root.labelEnd - Theme.spaceL - x))
        text: root.armed ? root.confirmText
            : root.showAction && root.actionArmed && root.actionHint !== "" ? root.actionHint : root.label
        elide: Text.ElideRight
        color: {
            if (root.alert || root.armed) return Theme.alert
            if (!root.enabled || root.dimmed) return Theme.subtext
            if (root.highlighted || mouse.containsMouse) return Theme.textStrong
            return Theme.text
        }
        font.family: Theme.textFont(root.fontWindow)
        font.pixelSize: Theme.fontBody
        font.weight: Theme.bodyWeight(root.fontWindow)
        opacity: root.pulse
    }

    // the label's full width, which an eliding Text's own implicitWidth
    // can't give without a binding loop
    TextMetrics {
        id: labelMetrics
        font: labelText.font
        text: labelText.text
    }

    // room kept clear before the first thing at the right, for a control
    // laid over the row there (the phone's Mirror, at trailingStart)
    property real reserve: 0
    // where the label's room ends: the first thing at the right
    readonly property real labelEnd: trailingStart - reserve
    readonly property real trailingStart: showAction ? (extraIcon !== "" ? extraBtn.x : actionText !== "" ? actionChip.x : actionBtn.x)
        : badgeTag.visible ? badgeTag.x
        : quietTag.visible ? quietTag.x
        : iconCells.visible ? iconCells.x
        : levelMeter.visible ? levelMeter.x : trailingText.x

    Text {
        visible: root.note !== ""
        anchors.left: labelText.right
        anchors.leftMargin: Theme.spaceM
        anchors.baseline: labelText.baseline
        width: Math.max(0, root.labelEnd - Theme.spaceL - x)
        elide: Text.ElideRight
        // on the one line: a phone notification's text comes with its newlines
        text: root.noteStyled ? root.note : root.note.replace(/\s+/g, " ")
        maximumLineCount: 1
        textFormat: root.noteStyled ? Text.StyledText : Text.PlainText
        color: Theme.subtext
        font.family: Theme.textFont(root.fontWindow)
        font.pixelSize: Theme.fontCaption
        font.weight: Theme.bodyWeight(root.fontWindow)
        opacity: root.pulse
    }

    HoverHandler { id: rowHover }
    // the keyboard is on the row (KeyNav)
    property bool keyHere: false
    readonly property bool showAction: (actionIcon !== "" || actionText !== "") && enabled && !busy && (rowHover.hovered || keyHere || actionArmed)

    Row {
        id: iconCells
        visible: !root.showAction && root.trailing === "" && root.trailingIcons.length > 0
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        opacity: root.pulse

        Repeater {
            id: iconRep
            model: root.trailingIcons

            Row {
                required property string modelData
                required property int index

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.iconsNote !== "" && index === iconRep.count - 1
                    width: Theme.fit(52)
                    horizontalAlignment: Text.AlignRight
                    rightPadding: Theme.spaceS
                    text: root.iconsNote
                    color: Theme.subtext
                    font.family: Theme.textFont(root.fontWindow)
                    font.pixelSize: Theme.fontSmall
                    font.weight: Theme.bodyWeight(root.fontWindow)
                }
                Text {
                    width: Theme.iconCell
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: trailingText.color
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.bodyWeight(root.fontWindow)
                }
            }
        }
    }

    ControlBox {
        id: quietTag
        visible: root.tag !== "" && !root.showAction
        anchors.right: iconCells.visible ? iconCells.left : trailingText.left
        anchors.rightMargin: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        width: tagText.implicitWidth + Theme.spaceM * 2
        height: tagText.implicitHeight + Theme.spaceXs
        radius: Theme.radiusSmall
        ground: "transparent"

        Text {
            id: tagText
            anchors.centerIn: parent
            text: root.tag
            color: Theme.subtext
            font.family: Theme.textFont(root.fontWindow)
            font.pixelSize: Theme.fontCaption
            font.weight: Theme.bodyWeight(root.fontWindow)
        }
    }

    Rectangle {
        id: badgeTag
        visible: root.badge !== "" && !root.showAction
        anchors.right: trailingText.left
        anchors.rightMargin: root.trailing === "" ? 0 : Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        width: badgeText.implicitWidth + Theme.spaceM * 2
        height: badgeText.implicitHeight + Theme.spaceXs
        radius: Theme.radiusSmall
        color: Theme.accent

        Text {
            id: badgeText
            anchors.centerIn: parent
            text: root.badge
            color: Theme.textOnAccent
            font.family: Theme.textFont(root.fontWindow)
            font.pixelSize: Theme.fontCaption
            font.weight: Theme.bodyWeight(root.fontWindow)
        }
    }

    // the widest level the trailing text gives, so the meters line up
    TextMetrics {
        id: levelColumn
        font: trailingText.font
        text: "󱐋 100%"
    }
    Meter {
        id: levelMeter
        visible: root.level >= 0 && !root.showAction
        anchors.right: parent.right
        anchors.rightMargin: levelColumn.advanceWidth + Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.row(40)
        fraction: root.level / 100
        fillColor: root.charging ? Theme.good : root.trailingAlert ? Theme.alert : Theme.meterFill
    }

    Text {
        id: trailingText
        visible: !root.showAction
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.trailing
        // On a readout row (battery health, humidity) the trailing text is
        // the information itself, so it reads strong. On a clickable row
        // it's decoration -- a chevron, a check -- and stays quiet; a state
        // in flight (connecting) sits between the two.
        color: root.trailingAlert ? Theme.alert
            : root.trailingIsValue ? (root.charging ? Theme.good : Theme.textStrong)
            : root.busy ? Theme.text
            : root.trailingGlyph ? Theme.textDisabled : Theme.subtext
        // icon glyphs turn up here (the check/ban marks on toggle rows),
        // and only the icon font has them; plain words take the row's own
        font.family: root.trailingGlyph ? Theme.fontIcon : Theme.textFont(root.fontWindow)
        font.pixelSize: Theme.fontBody
        font.weight: Theme.bodyWeight(root.fontWindow)
        opacity: root.pulse
    }

    property real pulse: 1
    SequentialAnimation on pulse {
        running: root.pulsing
        loops: Animation.Infinite
        // back to solid when it stops, not frozen mid-fade
        onRunningChanged: if (!running) root.pulse = 1
        NumberAnimation { to: 0.3; duration: Theme.durPulse; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: Theme.durPulse; easing.type: Easing.InOutSine }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: root.enabled && !root.busy
        enabled: root.enabled && !root.busy
        preventStealing: root.draggable
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        property point pressAt: Qt.point(0, 0)
        // a drop's release still clicks; this keeps it from activating
        property bool dropped: false

        onPressed: mouse => {
            pressAt = Qt.point(mouse.x, mouse.y)
            dropped = false
        }
        onPositionChanged: mouse => {
            if (!pressed || !root.draggable) return
            // a few pixels of slop, so a shaky click stays a click
            if (!root.dragging && Math.abs(mouse.x - pressAt.x) < 6 && Math.abs(mouse.y - pressAt.y) < 6) return
            root.dragging = true
            root.dragMoved(mapToItem(null, mouse.x, mouse.y))
        }
        onReleased: mouse => {
            if (!root.dragging) return
            root.dragging = false
            dropped = true
            root.dropped(mapToItem(null, mouse.x, mouse.y))
        }
        onCanceled: if (root.dragging) {
            root.dragging = false
            root.dropped(Qt.point(-1, -1))
        }
        onClicked: {
            if (dropped) return
            if (root.confirmText !== "" && !disarm.running) { disarm.restart(); return }
            disarm.stop()
            root.activated()
        }
    }

    Timer { id: disarm; interval: 3000 }

    // after the row's MouseArea, so it sits on top and takes its own clicks
    IconButton {
        id: actionBtn
        visible: root.showAction && root.actionText === ""
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        icon: root.actionIcon
        confirm: true
        onClicked: root.action()
    }

    IconButton {
        id: extraBtn
        visible: root.showAction && root.extraIcon !== ""
        anchors.right: root.actionText !== "" ? actionChip.left : actionBtn.left
        anchors.rightMargin: Theme.spaceXs
        anchors.verticalCenter: parent.verticalCenter
        icon: root.extraIcon
        onClicked: root.extra()
    }

    FlyoutChip {
        id: actionChip
        visible: root.showAction && root.actionText !== ""
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.actionText
        onClicked: root.action()
    }
}
