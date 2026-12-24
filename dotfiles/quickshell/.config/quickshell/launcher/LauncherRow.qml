// One launcher result as a row, for any kind (app, file, clip, calc): its
// icon or glyph, the name, and the details (what the app is, where the file
// is, what the syntax does) under it, or at the right end when `oneLine`.
// The current row is lit as Settings' search hits are. `number` puts a key
// label before the icon; `large` is Spotlight's top hit; `apple` draws the
// current row as an accent-filled capsule with the kind of result at the right, and a pin to keep an app in the Dock
// and launcher (right-click or Ctrl+P too); `notes: false` is the name alone, no pin;
// `match` is picked out where it occurs in the name.

import Quickshell
import Quickshell.Widgets
import QtQuick
import "../services"
import "../flyouts"

Item {
    id: row

    required property var launcher
    required property var item
    property string kind: launcher.kind
    property bool current: false
    property bool oneLine: false
    property bool large: false
    property bool notes: true
    property string match: ""
    property bool apple: false
    property string number: ""
    signal hovered()
    signal clicked()

    readonly property bool isResult: kind === "calc" && item.kind === "result"
    // `|| ""`: switching mode can briefly hand a row the other mode's data
    readonly property string name: (kind === "clip" ? (item.isImage ? "Image" : item.preview)
        : kind === "calc" ? item.text : kind === "app" ? Apps.displayName(item) : item.name) || ""
    readonly property string note: !launcher.details || !notes ? ""
        : (kind === "file" ? Files.pretty(item.dir || "")
            : kind === "calc" ? item.hint
            : kind === "clip" ? ""
            : item.genericName || item.comment) || ""

    // the kind of result, for the apple look
    readonly property string kindLabel: !notes ? "" : kind === "app" ? "Application"
        : kind === "file" ? (item.isDir ? "Folder" : "Document")
        : kind === "clip" ? "Clipboard" : kind === "calc" ? (isResult ? "" : "Calculator") : ""
    readonly property color onFill: apple && current ? Theme.textOnAccent : Theme.text
    readonly property color onFillDim: apple && current ? Qt.alpha(Theme.textOnAccent, 0.75) : Theme.subtext

    // where `match` is in the name, or -1
    readonly property int matchAt: match === "" ? -1 : name.toLowerCase().indexOf(match.toLowerCase())
    function escaped(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/ /g, "&nbsp;")
    }

    width: parent ? parent.width : 0
    height: large ? Theme.fs(56) : oneLine ? launcher.lineHeight : launcher.rowHeight

    Rectangle {
        anchors.fill: parent
        radius: row.apple ? Theme.cardRadius(row) : Theme.radiusInner
        color: row.current ? (row.apple ? Theme.accent : Theme.selectedFill) : "transparent"
        border.width: row.current && !row.apple && Theme.frameStroked ? Theme.controlBorder(Theme.strokeHover) : 0
        border.color: Theme.strokeHover
        RowMark { on: row.current && !row.apple; radius: parent.radius }
    }

    Text {
        id: numberText
        visible: row.number !== ""
        x: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? Math.max(Theme.fs(34), implicitWidth + Theme.spaceM) : 0
        text: row.number
        color: row.current ? Theme.text : Theme.textDisabled
        font.family: Theme.fontText
        font.pixelSize: Theme.fontCaption
    }

    Item {
        id: iconCell
        x: Theme.spaceL + numberText.width
        width: row.large ? Theme.fs(36) : Theme.iconCell
        height: parent.height

        IconImage {
            id: appIcon
            visible: row.kind === "app"
            anchors.centerIn: parent
            implicitSize: iconCell.width
            source: visible ? Apps.iconPath(row.item.icon || "", true) : ""
        }

        Text {
            visible: !appIcon.visible
            anchors.centerIn: parent
            text: row.kind === "calc" ? (row.item.kind === "ref" ? "󰘧" : "󰃬")
                : row.kind === "file" ? (row.item.isDir ? "󰉋" : "󰈔")
                : row.item.isImage ? "󰋩" : "󰅍"
            color: row.apple ? row.onFill : row.current ? Theme.textStrong : Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: row.large ? Theme.fs(28) : Theme.fontIconSize
        }
    }

    Column {
        anchors.left: iconCell.right
        anchors.leftMargin: Theme.spaceM
        anchors.right: pin.visible ? pin.left : inlineNote.visible ? inlineNote.left : chevron.left
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            text: row.matchAt === -1 ? row.name
                : row.escaped(row.name.slice(0, row.matchAt))
                    + (row.current ? "<u>" : "<font color=\"" + Theme.headingMarkColor + "\">")
                    + row.escaped(row.name.slice(row.matchAt, row.matchAt + row.match.length))
                    + (row.current ? "</u>" : "</font>")
                    + row.escaped(row.name.slice(row.matchAt + row.match.length))
            // a copied page's HTML shows as its markup, not as rich text
            // with the images missing
            textFormat: row.matchAt === -1 ? Text.PlainText : Text.StyledText
            elide: Text.ElideRight
            maximumLineCount: 1
            color: row.apple ? row.onFill
                : row.isResult && !row.item.ok ? Theme.subtext
                : row.current || row.isResult ? Theme.textStrong : Theme.text
            font.family: Theme.fontText
            font.pixelSize: row.large ? Theme.fontHeadingSize + 2 : Theme.fontBody
            font.weight: row.isResult || row.large ? Theme.weightStrong : Theme.weightBody
        }

        Text {
            visible: !row.oneLine && row.note !== ""
            width: parent.width
            text: row.note
            elide: row.kind === "file" ? Text.ElideLeft : Text.ElideRight
            maximumLineCount: 1
            color: Theme.subtext
            font.family: Theme.fontText
            font.weight: Theme.weightBody
            font.pixelSize: Theme.fontCaption
        }
    }

    // one line: the details at the right end
    Text {
        id: inlineNote
        visible: row.oneLine && text !== ""
        anchors.right: chevron.left
        anchors.rightMargin: Theme.spaceM
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, row.width * 0.4)
        text: row.apple ? row.kindLabel : row.note
        elide: row.kind === "file" ? Text.ElideLeft : Text.ElideRight
        color: row.onFillDim
        font.family: Theme.fontText
        font.weight: Theme.weightBody
        font.pixelSize: Theme.fontCaption
    }

    // keep the app: lit while it's pinned, shown on the current or pointed-at row
    Text {
        id: pin
        z: 2
        readonly property bool pinned: row.kind === "app" && Apps.isPinned(row.item)
        visible: row.apple && row.notes && row.kind === "app" && (pinned || row.current || mouse.containsMouse)
        anchors.right: inlineNote.visible ? inlineNote.left : chevron.left
        anchors.rightMargin: Theme.spaceM
        anchors.verticalCenter: parent.verticalCenter
        text: pinned ? "󰐃" : "󰐄"
        color: row.apple && row.current ? Theme.textOnAccent : pinned ? Theme.accent : Theme.subtext
        opacity: pinned || pinMouse.containsMouse ? 1 : 0.7
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontIconSize
        MouseArea {
            id: pinMouse
            anchors.fill: parent
            anchors.margins: -Theme.spaceS
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Apps.togglePin(row.item)
        }
    }

    Text {
        id: chevron
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: "󰅂"
        visible: !row.apple
        opacity: row.current ? 1 : 0
        color: Theme.subtext
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontSmall
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: m => {
            if (row.launcher.pointerMoved(mouse, m.x, m.y)) row.hovered()
        }
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.RightButton) { if (row.apple && row.notes && row.kind === "app") Apps.togglePin(row.item) }
            else row.clicked()
        }
    }
}
