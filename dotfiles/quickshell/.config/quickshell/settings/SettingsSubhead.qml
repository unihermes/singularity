// A small label splitting one section into groups (the touchpad's Clicking,
// then Scrolling and typing), quieter than a heading and with no rule, so
// the rows under it stay in the same channel.

import QtQuick
import Quickshell
import "../services"

Text {
    width: parent ? parent.width : 0
    topPadding: Theme.spaceS
    elide: Text.ElideRight
    color: Theme.subtext
    font.family: Theme.textFont(QsWindow.window)
    font.weight: Theme.bodyWeight(QsWindow.window)
    font.pixelSize: Theme.fontCaption
    // in the windows, sentence case like their headings
    font.letterSpacing: Theme.isUi(QsWindow.window) ? 0 : Theme.headingSpacing
    text: Theme.isUi(QsWindow.window) ? Theme.sentence(caption) : Theme.heading(caption)

    property string caption: ""
}
