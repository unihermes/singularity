// The card at the top of a System or Settings page: a glyph (or an app's
// icon, `image`), the answer
// large, a line or two of what's behind it, and the page's own actions at
// its end (the chips or a switch go in as children). `rule` draws a
// hairline under it, to keep it apart from the rows that follow.

import Quickshell.Widgets
import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    property string glyph: ""
    // an icon file in the glyph's place
    property string image: ""
    property color glyphColor: Theme.textStrong
    property string title: ""
    // quieter lines under the title; empty ones are left out
    property var lines: []
    property bool rule: false
    // one line: the title with its quieter lines beside it, at body size
    property bool compact: false

    default property alias actions: chips.data

    width: parent ? parent.width : 0
    implicitHeight: Math.max(Theme.fieldHeight, text.implicitHeight + Theme.spaceL * 2)

    Text {
        id: icon
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: (root.compact ? Theme.fontBody : Theme.fontTitle) * 1.4
        horizontalAlignment: Text.AlignHCenter
        text: root.image === "" ? root.glyph : ""
        color: root.glyphColor
        font.family: Theme.fontIcon
        font.pixelSize: root.compact ? Theme.fontBody + Theme.spaceS : Theme.fontTitle

        IconImage {
            visible: root.image !== ""
            anchors.centerIn: parent
            implicitSize: Theme.fontTitle * 1.4
            source: root.image
        }
    }

    Column {
        id: text
        anchors.left: icon.right
        anchors.leftMargin: Theme.spaceL
        anchors.right: chips.left
        anchors.rightMargin: chips.width > 0 ? Theme.spaceL : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            elide: Text.ElideRight
            textFormat: root.compact ? Text.StyledText : Text.PlainText
            text: !root.compact ? root.title
                : root.title + " <font color=\"" + Theme.subtext + "\">"
                  + root.lines.filter(l => l !== "").join(" · ") + "</font>"
            color: Theme.textStrong
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.strongWeight(QsWindow.window)
            font.pixelSize: root.compact ? Theme.fontBody : Theme.fontTitle
            // a long name shrinks to body size before it elides
            fontSizeMode: root.compact ? Text.FixedSize : Text.HorizontalFit
            minimumPixelSize: Theme.fontBody
        }
        Repeater {
            model: root.compact ? [] : root.lines.filter(l => l !== "")
            Text {
                required property string modelData
                width: parent.width
                elide: Text.ElideRight
                text: modelData
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontSmall
            }
        }
    }

    Row {
        id: chips
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spaceS
    }

    Rectangle {
        visible: root.rule
        anchors.bottom: parent.bottom
        width: parent.width
        height: Theme.borderWidth
        color: Theme.stroke
    }
}
