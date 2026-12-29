// The frame every System page shares: a one-line subtitle and a scrolling
// column, sectioned like a Settings page. Built fresh each visit; no status
// line, as these pages only read.

import QtQuick
import Quickshell
import "../../services"
import "../../controls"

Item {
    id: root

    property string subtitle: ""

    // read by the shared Settings rows (SettingsField and friends) to lay out
    // like an open Settings page: hairlines, a right-hand control column
    readonly property bool isSettingsPage: true
    readonly property bool sectioned: true
    readonly property bool openSections: Theme.isUi(QsWindow.window)
    property string highlight: ""
    property string hoverKey: ""

    default property alias content: col.data
    // the column's own width, for content that has to size cells by hand
    readonly property real contentWidth: col.width

    Column {
        id: header
        width: parent.width
        spacing: Theme.spaceS

        Text {
            width: parent.width
            visible: text !== ""
            text: root.subtitle
            elide: Text.ElideRight
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontSmall
        }
    }

    Item {
        anchors.top: header.bottom
        anchors.topMargin: header.visible ? Theme.spaceXl : 0
        anchors.bottom: parent.bottom
        width: parent.width

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.rightMargin: Theme.scrollGutter
            contentHeight: col.implicitHeight
            interactive: contentHeight > height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            SectionRuns {
                visible: !root.openSections
                x: Theme.spaceS
                width: flick.width - Theme.spaceS * 2
                column: col
                columnY: col.y
            }

            Column {
                id: col
                // sectioned: inset to clear the sections' frames
                readonly property int inset: root.openSections ? 0 : Theme.channelWidth + Theme.spaceL
                readonly property bool sectioned: true
                x: root.openSections ? 0 : Theme.spaceS + inset
                width: flick.width - x * 2
                spacing: Theme.spaceM
                topPadding: root.openSections ? 0 : Theme.channelWidth + Theme.spaceS
                // the last row of a full page would otherwise sit hard
                // against the window's rounded bottom border
                bottomPadding: Theme.spaceXl
            }
        }

        StickyHeading {
            width: flick.width
            flickable: flick
            column: col
        }

        ScrollBar {
            anchors.right: parent.right
            flickable: flick
        }
    }
}
