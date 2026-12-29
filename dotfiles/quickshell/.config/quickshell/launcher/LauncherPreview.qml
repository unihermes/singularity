// The Preview layout: a terminal finder. A prompt with the count of matches
// at its end, the results as one-line rows beside a pane on the current one
// (its icon large, what it is, and for an app its open windows and how often
// it's been opened), and the modes as tabs along the foot. Launcher details
// off leaves out the pane and the key hints.

import Quickshell.Widgets
import QtQuick
import "../services"
import "../controls"

Item {
    id: view

    required property var launcher
    anchors.fill: parent

    readonly property bool paned: Theme.launcherDetails
    // at least the pane's height
    readonly property int visibleRows: Math.max(Settings.launcherRows + (launcher.full ? 4 : 0),
        paned ? Math.ceil(Theme.fs(250) / (launcher.lineHeight + list.spacing)) : 0)
    readonly property var item: list.count > 0 ? launcher.items[list.currentIndex] || null : null
    readonly property string kind: launcher.kind

    readonly property int count: list.count
    readonly property bool sideways: false
    readonly property var chords: []
    function move(dx, dy) {
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + dy))
    }
    function current() { return item ? { item: item, kind: kind } : null }

    // matches out of all there is, where the whole is known
    readonly property string countText: {
        var n = launcher.items.length
        if (kind === "app") return n + "/" + Apps.searchIndex.length
        if (kind === "clip") return n + "/" + Clipboard.history.length
        return kind === "file" ? String(n) : ""
    }

    // "2 on I, III"
    function windowsText(entry) {
        var wins = Apps.windowsOf(entry)
        if (wins.length === 0) return "None open"
        var on = []
        wins.forEach(w => {
            var ws = w.workspace
            var name = !ws ? "" : ws.id < 0 ? "hidden"
                : Theme.workspaceStyle === "roman" ? ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][ws.id - 1] || ws.name
                : ws.name
            if (name !== "" && on.indexOf(name) === -1) on.push(name)
        })
        return wins.length + (on.length === 0 ? " open" : on[0] === "hidden" ? " hidden" : " on " + on.join(", "))
    }

    readonly property bool picture: !!item && kind === "file" && !item.isDir
        && /\.(png|jpe?g|gif|webp|bmp|svg|avif)$/i.test(item.name || "")
    readonly property string title: !item ? "" : kind === "app" ? Apps.displayName(item)
        : kind === "clip" ? (item.isImage ? "Image" : "Text") : kind === "calc" ? item.text : item.name || ""
    readonly property string about: !item ? "" : (kind === "app" ? item.comment || item.genericName
        : kind === "clip" ? item.preview : kind === "calc" ? item.hint : "") || ""
    readonly property var facts: {
        if (!item) return []
        if (kind === "app") {
            var opened = Apps.counts[item.id] || 0
            return [["Kind", item.genericName || Apps.groups.find(g => g.key === Apps.groupOf(item)).label],
                    ["Windows", windowsText(item)],
                    ["Opened", opened === 0 ? "Never" : opened === 1 ? "Once" : opened + " times"]]
        }
        if (kind === "file") {
            var ext = /[^.]\.([^.]+)$/.exec(item.name || "")
            return [["Kind", item.isDir ? "Folder" : ext ? ext[1].toUpperCase() + " file" : "File"],
                    ["In", Files.pretty(item.dir || "")]]
        }
        return []
    }

    Connections {
        target: view.launcher
        function onWasReset() { list.currentIndex = 0 }
        function onWasTyped() { list.currentIndex = 0 }
    }

    component Rule: Rectangle {
        width: parent ? parent.width : 0
        height: Theme.borderWidth
        color: Theme.stroke
    }
    component Quiet: Text {
        color: Theme.subtext
        font.family: Theme.fontText
        font.weight: Theme.weightBody
        font.pixelSize: Theme.fontSmall
    }

    PanelFrame {
        width: Theme.fit(view.launcher.full ? 960 : 760)
        height: body.implicitHeight + Theme.panelPad * 2
        // centred, or under the bar
        x: Math.round((parent.width - width) / 2)
        y: !view.launcher.underBar ? Math.round((parent.height - height) / 2)
            : view.launcher.atBottom ? parent.height - Theme.flyoutOffset - height
            : Theme.flyoutOffset

        Absorber {}

        Column {
            id: body
            x: Theme.panelPad
            y: Theme.panelPad
            width: parent.width - Theme.panelPad * 2
            spacing: Theme.spaceM

            LauncherField {
                launcher: view.launcher
                view: view
                glyph: "❯"
                borderless: true
                hints: view.countText !== "" ? [view.countText] : []
            }

            Rule {}

            Item {
                width: parent.width
                height: view.visibleRows * (view.launcher.lineHeight + list.spacing) - list.spacing

                LauncherEmpty { launcher: view.launcher; visible: list.count === 0 }

                ListView {
                    id: list
                    width: view.paned ? parent.width - pane.width - Theme.panelPad : parent.width
                    height: parent.height
                    clip: true
                    spacing: 1
                    boundsBehavior: Flickable.StopAtBounds
                    model: view.launcher.items
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    delegate: LauncherRow {
                        required property var modelData
                        required property int index
                        launcher: view.launcher
                        item: modelData
                        apple: true
                        oneLine: true
                        notes: false
                        match: view.kind === "calc" ? "" : view.launcher.query.trim()
                        current: ListView.isCurrentItem
                        width: list.width
                        onHovered: list.currentIndex = index
                        onClicked: view.launcher.activate(modelData, view.kind)
                    }
                }

                // the current result, up close
                Item {
                    id: pane
                    visible: view.paned
                    anchors.right: parent.right
                    width: Math.round(parent.width * 0.4)
                    height: parent.height

                    Rectangle {
                        width: Theme.borderWidth
                        height: parent.height
                        color: Theme.stroke
                    }

                    Column {
                        visible: !!view.item
                        x: Theme.panelPad * 2
                        y: Theme.spaceS
                        width: parent.width - x - Theme.spaceL
                        spacing: Theme.spaceS

                        Item {
                            width: parent.width
                            height: Theme.fs(88)

                            IconImage {
                                visible: view.kind === "app"
                                // a tile's empty margin hangs out, so its edge lines up with the text
                                x: Theme.appIconFill > 1 ? -Math.round(width * 0.06) : 0
                                implicitSize: parent.height
                                source: visible && view.item ? Apps.iconPath(view.item.icon || "", true) : ""
                            }
                            Image {
                                id: photo
                                visible: view.picture && status === Image.Ready
                                height: parent.height
                                width: parent.width
                                horizontalAlignment: Image.AlignLeft
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                sourceSize.height: height * 2
                                source: view.picture ? "file://" + view.item.path.split("/").map(encodeURIComponent).join("/") : ""
                            }
                            Text {
                                visible: view.kind !== "app" && !photo.visible
                                anchors.verticalCenter: parent.verticalCenter
                                text: !view.item ? "" : view.kind === "file" ? (view.item.isDir ? "󰉋" : "󰈔")
                                    : view.kind === "clip" ? (view.item.isImage ? "󰋩" : "󰅍")
                                    : view.item.kind === "ref" ? "󰘧" : "󰃬"
                                color: Theme.headingMarkColor
                                font.family: Theme.fontIcon
                                font.pixelSize: Theme.fs(56)
                            }
                        }
                        Text {
                            width: parent.width
                            text: view.title
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: Theme.textStrong
                            font.family: Theme.fontText
                            font.weight: Theme.weightStrong
                            font.pixelSize: Theme.fs(18)
                        }
                        Quiet {
                            visible: text !== ""
                            width: parent.width
                            text: view.about
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            maximumLineCount: view.facts.length > 0 ? 3 : 7
                            elide: Text.ElideRight
                        }
                    }

                    Column {
                        x: Theme.panelPad * 2
                        anchors.bottom: parent.bottom
                        width: parent.width - x - Theme.spaceL
                        spacing: Theme.spaceXs

                        Repeater {
                            model: view.facts
                            Item {
                                required property var modelData
                                width: parent.width
                                height: factLabel.implicitHeight
                                Quiet { id: factLabel; text: parent.modelData[0] }
                                Quiet {
                                    anchors.right: parent.right
                                    width: Math.min(implicitWidth, parent.width - factLabel.width - Theme.spaceL)
                                    text: parent.modelData[1]
                                    textFormat: Text.PlainText
                                    elide: view.kind === "file" ? Text.ElideLeft : Text.ElideRight
                                    color: Theme.text
                                }
                            }
                        }
                    }
                }
            }

            Rule {}

            Item {
                width: parent.width
                height: Theme.rowHeight

                Row {
                    id: tabs
                    height: parent.height
                    spacing: Theme.spaceXs

                    Repeater {
                        model: view.launcher.modes
                        ChoiceFace {
                            id: tab
                            required property string modelData
                            width: face.implicitWidth + Theme.spaceL * 2
                            height: tabs.height
                            on: modelData === view.launcher.mode
                            hot: tabMouse.containsMouse

                            Row {
                                id: face
                                anchors.centerIn: parent
                                spacing: Theme.spaceS
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: view.launcher.glyphs[tab.modelData]
                                    color: tab.on || tab.hot ? tab.ink : Theme.subtext
                                    font.family: Theme.fontIcon
                                    font.pixelSize: Theme.fontIconSize
                                }
                                Quiet {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ({ apps: "Apps", files: "Files", clipboard: "Clipboard", calc: "Calc" })[tab.modelData]
                                    color: tab.on || tab.hot ? tab.ink : Theme.subtext
                                }
                            }
                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.launcher.setMode(tab.modelData)
                            }
                        }
                    }
                }

                // Tab's own hint, the last, is what the tabs show
                Quiet {
                    visible: Theme.launcherDetails
                    anchors.left: tabs.right
                    anchors.leftMargin: Theme.spaceXl
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceS
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: view.launcher.hints.slice(0, -1).join("   ")
                }
            }
        }
    }
}
