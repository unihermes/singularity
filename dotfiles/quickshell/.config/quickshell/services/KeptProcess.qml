// A command that outlives the shell (scripts/kept-run.sh): a Process is killed
// by a reload or a restart, this one carries on and the next shell takes it up
// where it was. For what mustn't be cut short: an upgrade, a repair, a recording.
// One at a time by name.

import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root

    required property string name
    // whether one was already running is known; nothing starts before that
    property bool ready: false
    property bool running: false
    // what start() was given, back after a reload
    property var info: ({})
    // emit `line` for what it prints
    property bool follow: false
    signal line(string text)
    // code -1: it was killed
    signal ended(var info, int code, string errors)

    readonly property string dir: Paths.cacheDir + "/jobs/" + name

    function start(command, info) {
        if (!ready || running) return
        root.info = info || {}
        running = true
        run([JSON.stringify(root.info)].concat(command))
    }

    function kill(number) {
        if (running) Quickshell.execDetached(["sh", "-c",
            // one just started may not have said its pid yet
            'for i in 1 2 3 4 5 6 7 8 9 10; do [ -e "$0/rc" ] && exit\n'
            + '[ -s "$0/pid" ] && exec kill -"$1" "$(cat "$0/pid")"; sleep 0.1; done', dir, String(number)])
    }

    function parsed(text) {
        try { return JSON.parse(text) || {} } catch (e) { return {} }
    }

    function run(args) {
        waiter.code = null
        waiter.errors = []
        waiter.told = false
        waiter.command = [Quickshell.shellPath("scripts/kept-run.sh"), dir].concat(args)
        waiter.running = true
    }
    Component.onCompleted: run([])

    // its last line and its exit can come in either order
    function settle() {
        if (waiter.running || !waiter.told) return
        waiter.told = false
        running = false
        if (waiter.code !== null) ended(info, waiter.code, waiter.errors.join("\n").trim())
        ready = true
    }

    Process {
        id: waiter
        property var code: null
        property var errors: []
        property bool told: false
        stdout: SplitParser {
            onRead: text => {
                var m
                if (text === "done") { waiter.told = true; root.settle() }
                else if (waiter.code !== null) waiter.errors.push(text)
                else if ((m = /^running (.*)$/.exec(text))) {
                    root.info = root.parsed(m[1])
                    root.running = true
                    root.ready = true
                } else if ((m = /^ended (-?\d+) (.*)$/.exec(text))) {
                    root.info = root.parsed(m[2])
                    waiter.code = Number(m[1])
                }
            }
        }
        onExited: root.settle()
    }

    Process {
        running: root.follow && root.running
        command: ["tail", "-n", "0", "-F", root.dir + "/out"]
        stdout: SplitParser { onRead: text => root.line(text) }
    }
}
