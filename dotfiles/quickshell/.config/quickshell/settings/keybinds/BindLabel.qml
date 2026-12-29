// The Keybinds page's plain text.
import Quickshell
import QtQuick
import "../../services"

Text {
    color: Theme.text
    font.family: Theme.textFont(QsWindow.window)
    font.weight: Theme.bodyWeight(QsWindow.window)
    font.pixelSize: Theme.fontBody
    elide: Text.ElideRight
}
