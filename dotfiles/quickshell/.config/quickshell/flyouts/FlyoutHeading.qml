// A section heading: the label, then a rule to the right edge. `hints`
// puts key hints at the rule's end; `control` a control (such a heading
// doesn't fold); `crumb` the page above, quieter, clickable as the way
// back (crumbClicked). A heading sharing its column with another folds its
// section (up to the next heading or FlyoutDivider) on click, by moving the
// rows into a hidden holder. Settings and System keep folds in a
// `foldedSections` list while open; flyouts unfold as they close.

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    // a preview of the shell inside a window keeps the shell's face
    property bool shellFont: false
    readonly property var fontWindow: shellFont ? null : QsWindow.window
    // in the Settings, System and Keybinds windows: no mark or rule, the
    // label small, in sentence case
    readonly property bool quiet: Theme.isUi(fontWindow)

    property string text: ""
    property url icon: ""
    property bool labelClickable: false
    signal labelClicked()
    // a name after the text, shown as written whatever the heading case
    // (a network's name, which is case-sensitive)
    property string asWritten: ""
    property var hints: []
    property string crumb: ""
    signal crumbClicked()
    property Component control: null
    // the label's size, the shell's heading size unless told otherwise
    property int textSize: Theme.fontHeadingSize
    readonly property alias labelItem: label
    // Move the heading's contents within its reserved row.
    property real centerOffset: 0

    // a gear at the end of the line (a flyout's first heading) for its Settings page
    property bool settingsIcon: false
    signal settingsClicked()
    readonly property bool isFlyoutHeading: true
    readonly property bool collapsible: mirrorOf ? mirrorOf.collapsible
        : hints.length === 0 && control === null && headingsBeside() > 0
    readonly property bool collapsed: mirrorOf ? mirrorOf.collapsed
        : holder.children.length > 0 || folding

    // A stand-in for another heading (StickyHeading's pinned copy): shows
    // that one's fold state, and clicking folds that one's section.
    property Item mirrorOf: null
    signal mirrorToggled()

    // set while a section starts folded, before its rows have moved
    property bool folding: false

    // in a sectioned column, out to just inside the sections' frames' outline
    x: -outdent
    width: parent ? parent.width + outdent : 0
    implicitHeight: Math.max(Theme.headingHeight, textSize + 2, controlBox.active ? controlBox.height : 0) + sectionRoom * (firstInColumn ? 1 : 2)

    // in a sectioned flyout, room round the heading for the sections' frames:
    // below it, and above it too unless it opens the column
    readonly property int sectionRoom: !parent || parent.sectioned !== true ? 0
        : inFlyout ? Theme.flyoutSpacing : quiet ? Theme.spaceL : Theme.spaceM
    readonly property int outdent: mirrorOf ? mirrorOf.outdent
        : !parent || quiet ? 0
        : !parent || parent.sectioned !== true ? 0
        : inFlyout ? Theme.spaceM : Theme.spaceL
    readonly property bool inFlyout: {
        for (var p = parent; p; p = p.parent)
            if (p.isFlyoutPage === true) return true
        return false
    }
    property bool firstInColumn: !!parent && parent.children[0] === root && (parent.isSectionGroup !== true || parent.opensPage === true)
    readonly property real lift: firstInColumn ? -sectionRoom / 2 : 0

    // other headings showing in the same column; while this one is hidden
    // (a flyout that's shut) there's no telling, so all of them count
    function headingsBeside() {
        if (!parent) return 0
        var n = 0
        var kids = parent.children
        for (var i = 0; i < kids.length; i++)
            if (kids[i] !== root && kids[i].isFlyoutHeading === true && (kids[i].visible || !root.visible)) n++
        return n
    }

    // the section's key: the page plus the text without counts or prices
    function key() {
        var name = text.replace(/[\d$%.,·:-]+/g, "").replace(/\s+/g, " ").trim()
        for (var p = parent; p; p = p.parent)
            if (typeof p.title === "string" && p.title !== "") return p.title + "/" + name
        return name
    }

    function sectionItems() {
        var kids = parent.children
        var out = []
        var i = 0
        while (i < kids.length && kids[i] !== root) i++
        var endsAtHeading = false
        for (i++; i < kids.length; i++) {
            var c = kids[i]
            if (c.isFlyoutHeading === true) { endsAtHeading = true; break }
            if (c.isSectionBreak === true) break
            out.push(c)
        }
        if (endsAtHeading && out.length > 0 && /^QQuickItem\(/.test(String(out[out.length - 1])))
            out.pop()
        return out
    }

    function collapse() {
        folding = false
        if (!collapsible || holder.children.length > 0) return
        var items = sectionItems()
        for (var i = 0; i < items.length; i++) items[i].parent = holder
    }

    function expand() {
        folding = false
        var col = parent
        var moving = []
        for (var i = 0; i < holder.children.length; i++) moving.push(holder.children[i])
        if (moving.length === 0) return
        // everything after the heading is re-added behind the unfolded rows
        // (a Column lays out in child order)
        var kids = col.children
        var at = 0
        while (at < kids.length && kids[at] !== root) at++
        var tail = []
        for (var k = at + 1; k < kids.length; k++) tail.push(kids[k])
        for (var j = 0; j < moving.length; j++) moving[j].parent = col
        for (var t = 0; t < tail.length; t++) {
            tail[t].parent = holder
            tail[t].parent = col
        }
    }

    // the nearest foldedSections list above, or null
    function memory() {
        for (var p = parent; p; p = p.parent)
            if (Array.isArray(p.foldedSections)) return p
        return null
    }

    function toggle() {
        if (collapsed) expand()
        else collapse()
        var m = memory()
        if (!m) return
        var k = key()
        var list = m.foldedSections.filter(x => x !== k)
        if (collapsed) list.push(k)
        m.foldedSections = list
    }

    onVisibleChanged: if (!visible && !mirrorOf && !memory()) expand()

    Component.onCompleted: {
        var m = memory()
        if (m && m.foldedSections.indexOf(key()) >= 0) {
            folding = true
            // after the rest of the page has been built
            Qt.callLater(collapse)
        }
    }

    Item {
        id: holder
        visible: false
        width: root.width
    }

    // a searched row in here: everything showing
    function reveal() {
        if (collapsed) toggle()
    }

    readonly property string shape: quiet ? "none" : Theme.headingShape

    // what comes before the label: the look's mark (Theme.headingPrefix),
    // or the opening piece of its shape (Theme.headingShape)
    Item {
        id: lead
        readonly property bool shown: width > 0
        anchors.left: parent.left
        anchors.verticalCenter: label.verticalCenter
        width: prefix.visible ? prefix.implicitWidth
            : bar.visible ? bar.width
            : notch.visible ? notch.x + notch.width : 0
        height: label.height

        Text {
            id: prefix
            visible: text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.shape === "brackets" ? "[" : root.quiet ? "" : Theme.headingPrefix
            color: Theme.headingMarkColor
            opacity: 0.65
            font: label.font
        }

        Rectangle {
            id: bar
            visible: root.shape === "bar"
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.borderWidth * 3
            height: label.font.pixelSize
            radius: width / 2
            color: Theme.headingMarkColor
        }

        // the rule's start, and the notch's left side
        Rectangle {
            id: leadLine
            visible: root.shape === "tab"
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.spaceL
            height: Theme.borderWidth
            color: Theme.stroke
        }
        Rectangle {
            id: notch
            visible: root.shape === "tab"
            x: leadLine.width
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.borderWidth
            height: label.font.pixelSize
            color: Theme.muted
        }
    }

    Row {
        id: crumbRow
        visible: root.crumb !== ""
        anchors.left: lead.shown ? lead.right : parent.left
        anchors.leftMargin: lead.shown ? Theme.spaceM : 0
        anchors.verticalCenter: label.verticalCenter
        spacing: Theme.spaceXs

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.quiet ? Theme.sentence(root.crumb) : Theme.heading(root.crumb)
            color: crumbMouse.containsMouse ? Theme.headingColor : Theme.subtext
            font.family: root.quiet ? Theme.fontUi : Theme.fontHeading
            font.pixelSize: Theme.fontCaption
            font.weight: label.font.weight

            MouseArea {
                id: crumbMouse
                anchors.fill: parent
                anchors.margins: -Theme.spaceXs
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.crumbClicked()
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅂"
            color: Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontCaption
        }
    }

    // the tag shape's pill behind the label
    Rectangle {
        visible: root.shape === "tag"
        anchors.fill: label
        anchors.leftMargin: -Theme.spaceS
        anchors.rightMargin: -Theme.spaceS
        anchors.topMargin: -Theme.spaceXs
        anchors.bottomMargin: -Theme.spaceXs
        radius: Theme.radiusInner
        color: Theme.accent
    }

    Image {
        id: headingIcon
        visible: root.icon.toString() !== ""
        anchors.left: crumbRow.visible ? crumbRow.right : lead.shown ? lead.right : parent.left
        anchors.leftMargin: (crumbRow.visible ? Theme.spaceS : lead.shown ? Theme.spaceM : 0)
            + (root.shape === "tag" ? Theme.spaceS : 0)
        anchors.verticalCenter: label.verticalCenter
        width: root.textSize
        height: width
        source: root.icon
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        MouseArea {
            anchors.fill: parent
            enabled: root.labelClickable
            cursorShape: Qt.PointingHandCursor
            onClicked: root.labelClicked()
        }
    }

    Text {
        id: label
        anchors.left: headingIcon.visible ? headingIcon.right : crumbRow.visible ? crumbRow.right : lead.shown ? lead.right : parent.left
        anchors.leftMargin: (headingIcon.visible ? Theme.spaceS : crumbRow.visible ? Theme.spaceXs : lead.shown ? Theme.spaceM : 0)
            + (root.shape === "tag" ? Theme.spaceS : 0)
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.lift + root.centerOffset
        text: (root.quiet ? Theme.sentence(root.text) : Theme.heading(root.text)) + (root.asWritten !== "" ? "  " + root.asWritten : "") + (root.labelClickable ? "  ▾" : "")
        color: root.shape === "tag" ? Theme.textOnAccent : root.quiet ? Theme.subtext : Theme.headingColor
        font.family: root.quiet ? Theme.fontUi : Theme.fontHeading
        font.pixelSize: root.quiet ? Theme.fontSmall : root.textSize
        font.weight: Theme.headingBold ? Theme.strongWeight(root.fontWindow) : Theme.bodyWeight(root.fontWindow)
        // tighter beside a crumb, which shares the line
        font.letterSpacing: root.quiet ? 0 : root.crumb !== "" ? Theme.headingSpacing / 2 : Theme.headingSpacing

        MouseArea {
            anchors.fill: parent
            anchors.margins: -Theme.spaceXs
            enabled: root.labelClickable
            cursorShape: Qt.PointingHandCursor
            onClicked: root.labelClicked()
        }
    }

    // the shape's closing piece after the label: a bracket, or the
    // notch's right side
    Item {
        id: tail
        anchors.left: label.right
        anchors.leftMargin: width > 0 ? Theme.spaceM : 0
        anchors.verticalCenter: label.verticalCenter
        width: closer.visible ? closer.implicitWidth : notchEnd.visible ? notchEnd.width : 0
        height: label.height

        Text {
            id: closer
            visible: root.shape === "brackets"
            anchors.verticalCenter: parent.verticalCenter
            text: "]"
            color: Theme.headingMarkColor
            font: label.font
        }
        Rectangle {
            id: notchEnd
            visible: root.shape === "tab"
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.borderWidth
            height: label.font.pixelSize
            color: Theme.muted
        }
    }

    // the tab shape is drawn on the rule, so keeps it
    Rectangle {
        visible: !root.quiet && (Theme.headingRule || root.shape === "tab")
        anchors.left: tail.right
        anchors.leftMargin: root.shape === "tab" ? 0 : root.shape === "tag" ? Theme.spaceL + Theme.spaceS : Theme.spaceL
        anchors.right: controlBox.active ? controlBox.left : chevron.visible ? chevron.left : hintRow.left
        anchors.rightMargin: root.hints.length > 0 || chevron.visible || controlBox.active ? Theme.spaceL : 0
        anchors.verticalCenter: label.verticalCenter
        height: Theme.borderWidth
        color: Theme.stroke
        opacity: 0.6
    }

    Text {
        id: chevron
        visible: root.collapsible
        anchors.right: root.gearShown ? gear.left : root.right
        anchors.rightMargin: gearGap
        anchors.verticalCenter: label.verticalCenter
        text: root.collapsed ? "󰅂" : "󰅀"
        // only while the pointer is on the heading, or the section is
        // folded and needs finding again; the rule keeps its length either way
        opacity: root.collapsed || foldMouse.containsMouse ? 1 : 0
        color: foldMouse.containsMouse ? Theme.text : Theme.subtext
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontSmall
    }

    Row {
        id: hintRow
        anchors.right: root.gearShown ? gear.left : root.right
        anchors.rightMargin: gearGap
        anchors.verticalCenter: label.verticalCenter
        spacing: Theme.spaceXl

        Repeater {
            model: root.hints

            Text {
                required property string modelData
                text: modelData.toUpperCase()
                color: Theme.subtext
                font.family: Theme.textFont(root.fontWindow)
                font.weight: Theme.bodyWeight(root.fontWindow)
                font.pixelSize: Theme.fontEyebrow
                font.letterSpacing: 1
            }
        }
    }

    MouseArea {
        id: foldMouse
        anchors.fill: parent
        enabled: root.collapsible
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.mirrorOf) {
                root.mirrorOf.toggle()
                root.mirrorToggled()
            } else {
                root.toggle()
            }
        }
    }

    Loader {
        id: controlBox
        active: root.control !== null
        sourceComponent: root.control
        anchors.right: root.gearShown ? gear.left : root.right
        anchors.rightMargin: gearGap
        anchors.verticalCenter: label.verticalCenter
    }

    readonly property bool gearShown: settingsIcon && !mirrorOf
    readonly property int gearGap: gearShown ? Theme.spaceM : 0
    Text {
        id: gear
        visible: root.gearShown
        anchors.right: parent.right
        anchors.verticalCenter: label.verticalCenter
        z: 2
        text: "󰒓"
        color: gearMouse.containsMouse ? Theme.textStrong : Theme.subtext
        font.family: Theme.fontIcon
        font.pixelSize: root.textSize
        MouseArea {
            id: gearMouse
            anchors.fill: parent
            anchors.margins: -Theme.spaceXs
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.settingsClicked()
        }
    }
}
