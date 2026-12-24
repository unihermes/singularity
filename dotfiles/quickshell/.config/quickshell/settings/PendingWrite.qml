// A timer for a write that waits for the last of several changes. One still
// waiting when its page goes (another opens, Settings closes) is made then.

import QtQuick

Timer {
    Component.onDestruction: if (running) triggered()
}
