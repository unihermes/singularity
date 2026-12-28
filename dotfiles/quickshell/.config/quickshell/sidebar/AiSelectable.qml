// Transcript text a drag selects.
import QtQuick
import "../services"

TextEdit {
    readOnly: true
    selectByMouse: true
    wrapMode: TextEdit.Wrap
    color: Theme.text
    selectionColor: Theme.selectedStroke
    selectedTextColor: Theme.hasAccent ? Theme.textOnAccent : Theme.textStrong
    font.family: Theme.fontText
    font.weight: Theme.weightBody
    font.pixelSize: Theme.fontBody
}
