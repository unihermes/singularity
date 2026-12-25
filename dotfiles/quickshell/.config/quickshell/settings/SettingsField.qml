// One setting on a Settings page: a label with an optional hint under it on
// the left, and whatever controls it on the right (chips, a stepper's
// buttons, a slider, a field). Rows grow to fit a hint or a wrapping Flow of
// chips rather than clipping them.

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    property string label: ""
    property string hint: ""
    // a glyph before the label (a battery or plug), and a row that's off
    property string mark: ""
    property bool dimmed: false
    // an image before the label and hint (an app's icon)
    property string image: ""
    // A setting with a default (Settings.defaults: the style's, or the
    // look's for a colour): while it differs the label is marked, and the
    // mark puts it back. "" for a field that isn't one.
    property string defaultKey: ""
    // what the Appearance preview outlines while the pointer is on the row:
    // a setting's key, or a part of the picture by name (bar, windows,
    // flyout, launcher, all)
    property string previewKey: defaultKey
    // the setting whose use decides whether the row shows (Settings.unused);
    // a row with a `visible` of its own adds `used` to it
    property string useKey: defaultKey
    readonly property bool used: !Settings.unused[useKey]
    visible: used
    readonly property bool modified: defaultKey !== "" && Settings.diffs.indexOf(defaultKey) !== -1
    // width of the label column; controls get the rest. A redesigned page
    // (SettingsPage.sectioned) widens it and keeps hints to one line.
    // On an open page (the windows) the controls get one fixed column and
    // the label the rest, a wider control taking from the label.
    property int labelWidth: hostPage && hostPage.openSections
            ? (!hasControl ? width + Theme.spaceXl
               : Math.max(Theme.fit(200), width - Math.max(Theme.fit(300), controlWidth) - Theme.spaceXl))
        : hostPage && hostPage.sectioned ? Theme.fit(320) : Theme.fit(240)
    // what the controls ask for (implicitWidth: one that fills the slot
    // would otherwise size the label by itself)
    readonly property real controlWidth: {
        var w = 0
        for (var i = 0; i < slot.children.length; i++)
            if (slot.children[i].visible) w = Math.max(w, slot.children[i].implicitWidth)
        return w
    }
    readonly property bool hasControl: {
        for (var i = 0; i < slot.children.length; i++)
            if (slot.children[i].visible) return true
        return false
    }
    readonly property bool oneLineHint: !!hostPage && hostPage.sectioned
    readonly property bool isSettingsField: true
    // other names a search finds the row by (the chips under it)
    property var aliases: []
    function answersTo(name) { return name !== "" && (label === name || aliases.indexOf(name) !== -1) }
    // false for a row that only repeats another field's label (the
    // Appearance page's list of changes), so a search lands on the field
    property bool searchable: true

    // the page, found by walking up, to ring a searched field (not named
    // `page`, which would shadow every page's own id)
    readonly property var hostPage: {
        var p = parent
        while (p) {
            if (p.isSettingsPage === true) return p
            p = p.parent
        }
        return null
    }
    readonly property bool lit: hostPage !== null && root.answersTo(hostPage.highlight)

    HoverHandler {
        enabled: root.previewKey !== "" && root.hostPage !== null
        onHoveredChanged: {
            if (hovered) root.hostPage.hoverKey = root.previewKey
            else if (root.hostPage.hoverKey === root.previewKey) root.hostPage.hoverKey = ""
        }
    }

    default property alias control: slot.data
    // items before the label (a radio row's ring and icon)
    property alias leading: leadSlot.data
    // the whole row takes the click (a radio row)
    property bool clickable: false
    signal clicked()

    TapHandler {
        enabled: root.clickable
        onTapped: root.clicked()
    }
    HoverHandler {
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
    }
    // small items on the label's line, after it (an icon theme's samples)
    property alias labelExtras: extras.data
    // small items in the hint's place, under the label (a week's days)
    property alias hintExtras: hintRow.data

    width: parent ? parent.width : 0
    implicitHeight: Math.max(Theme.fieldHeight, labels.implicitHeight + Theme.spaceM, slot.childrenRect.height + Theme.spaceM)

    // on an open page (SettingsPage.openSections), a hairline above a row
    // that follows another (or a list's row), midway through the column's gap
    readonly property bool followsField: {
        if (!hostPage || !hostPage.openSections || !parent) return false
        var kids = parent.children, prev = null
        for (var i = 0; i < kids.length; i++) {
            if (kids[i] === root) break
            if (kids[i].visible && kids[i].height > 0) prev = kids[i]
        }
        return !!prev && (prev.isSettingsField === true || prev.isFlyoutRow === true || prev.isInfoRow === true || prev.isTilesField === true)
    }
    Rectangle {
        visible: root.followsField
        y: -(root.parent && root.parent.spacing !== undefined ? root.parent.spacing : 0) / 2 - height / 2
        width: parent.width
        height: Theme.borderWidth
        color: Theme.stroke
    }

    // the ring: sized past the row's edges so it reads as around the
    // setting, not as another control in it
    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: -Theme.spaceS
        anchors.rightMargin: -Theme.spaceS
        radius: Theme.radiusInner
        color: Theme.selectedFill
        border.width: Theme.borderWidth
        border.color: Theme.accent
        opacity: root.lit ? 1 : 0
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: Theme.durMedium; easing.type: Theme.ease } }
    }

    Image {
        id: leadImage
        visible: root.image !== ""
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? Theme.iconCell : 0
        height: width
        sourceSize: Qt.size(width * 2, height * 2)
        source: root.image
    }

    Item {
        id: leadSlot
        readonly property bool shown: children.length > 0
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }

    Column {
        id: labels
        anchors.left: leadImage.visible ? leadImage.right : leadSlot.shown ? leadSlot.right : parent.left
        anchors.leftMargin: leadImage.visible || leadSlot.shown ? Theme.spaceM : 0
        width: root.labelWidth - Theme.spaceXl - x

        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        // the label, the mark of a change from the look, and anything shown
        // after them (`labelExtras`)
        Item {
            width: parent.width
            height: Math.max(labelText.implicitHeight, extras.height)

            Text {
                id: labelText
                // room for the dot only: the mark's wider hover text runs
                // on over the hint rather than eliding the label
                width: Math.min(implicitWidth, parent.width - (resetMark.visible ? Theme.fs(14) + Theme.spaceS : 0))
                text: (root.mark !== "" ? root.mark + "  " : "") + root.label
                elide: Text.ElideRight
                color: root.dimmed ? Theme.subtext : Theme.text
                font.family: Theme.textFont(QsWindow.window)
                font.pixelSize: Theme.fontBody
                font.weight: Theme.bodyWeight(QsWindow.window)
            }

            Text {
                id: resetMark
                visible: root.modified
                anchors.left: labelText.right
                anchors.leftMargin: Theme.spaceS
                anchors.verticalCenter: labelText.verticalCenter
                // under the pointer, what clicking puts back
                text: !resetMouse.containsMouse ? "●"
                    : "󰑓 " + (Settings.isColourKey(root.defaultKey) ? Settings.choiceLabel(Settings.look) : Settings.choiceLabel(Settings.style, "style") + " default")
                      + (root.hostPage && root.hostPage.valueText
                         ? ": " + root.hostPage.valueText(root.defaultKey, Settings.defaults[root.defaultKey]) : "")
                color: resetMouse.containsMouse ? Theme.textStrong : Theme.accent
                font.family: Theme.fontIcon
                font.pixelSize: resetMouse.containsMouse ? Theme.fontSmall : Theme.fontCaption
                z: 1

                Rectangle {
                    visible: resetMouse.containsMouse
                    anchors.fill: parent
                    anchors.margins: -Theme.spaceXs
                    z: -1
                    radius: Theme.radiusSmall
                    color: Theme.surface
                    border.width: Theme.borderWidth
                    border.color: Theme.accent
                }

                MouseArea {
                    id: resetMouse
                    anchors.fill: parent
                    anchors.margins: -Theme.spaceS
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Settings.resetKey(root.defaultKey)
                }
            }

            Row {
                id: extras
                anchors.left: resetMark.visible ? resetMark.right : labelText.right
                anchors.leftMargin: Theme.spaceL
                anchors.verticalCenter: labelText.verticalCenter
                spacing: Theme.spaceS
            }
        }

        Text {
            width: parent.width
            visible: root.hint !== ""
            text: root.hint
            wrapMode: root.oneLineHint ? Text.NoWrap : Text.WordWrap
            elide: root.oneLineHint ? Text.ElideRight : Text.ElideNone
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.pixelSize: Theme.fontSmall
            font.weight: Theme.bodyWeight(QsWindow.window)
        }

        Row {
            id: hintRow
            visible: children.length > 0
            topPadding: Theme.spaceXs
            spacing: Theme.spaceXs
        }
    }

    // controls are right-aligned by their own anchors inside this slot
    Item {
        id: slot
        anchors.left: parent.left
        anchors.leftMargin: root.labelWidth
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: childrenRect.height
    }
}
