// A Control Centre home or page, built only while it shows (`when`).
import QtQuick

Loader {
    property bool when: false
    active: when
    visible: active
    width: parent ? parent.width : 0
}
