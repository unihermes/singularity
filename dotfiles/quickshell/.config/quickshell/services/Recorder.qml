// Screen recording and instant replay, both through gpu-screen-recorder
// (encoded on the GPU) in AV1 where the GPU encodes it and Settings asks
// for it, else H.264, with the sound mixed into one track:
//   recording  the focused screen until stopped, with the default output
//              and the mic, into ~/Videos/Recordings/<what had focus as it
//              started>
//   replay     the last Settings.replaySeconds of the game's screen, with
//              only the Game and Chat channels, kept in RAM while a game is
//              open, armed when one takes focus; save() writes it out to
//              ~/Videos/Replays/<game>
// Files are named "<game> <date> - <time> Recording" or "... Replay".
// `qs ipc call recorder toggle|save`, from SUPER+SHIFT+S and SUPER+R, which
// stay live in games (game-keys.lua). Each says what it did in a toast.
// Both run apart from the shell (KeptProcess), so a reload cuts neither off.

pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Singleton {
    id: root

    readonly property bool available: probe.found
    // the folders set in Settings, else these under ~/Videos
    readonly property string defaultRecordDir: Quickshell.env("HOME") + "/Videos/Recordings"
    readonly property string defaultReplayDir: Quickshell.env("HOME") + "/Videos/Replays"
    readonly property string recordDir: Settings.recordDir || defaultRecordDir
    readonly property string replayDir: Settings.replayDir || defaultReplayDir

    readonly property bool recording: recordJob.running
    // seconds since the recording started, ticking while it runs
    property int elapsed: 0
    readonly property bool replaying: replayJob.running
    // what the running replay is of: { game (which names its folder), window,
    // monitor, codec, seconds, dir }
    readonly property var replay: replaying ? replayJob.info : ({})
    readonly property string replayGame: replay.game || ""

    // what was just done, for the focused screen's toast (shell.qml)
    signal toast(string icon, string text)

    // Steam's games, gamescope, Minecraft and anything that says it's a game,
    // as game-keys.lua tells them
    function isGame(t) {
        var o = t ? t.lastIpcObject : null
        if (!o) return false
        var c = o.class || ""
        return /^steam_app_\d+$/.test(c) || c === "gamescope" || /^minecraft(?:\b|\*)/i.test(c)
            || o.contentType === "game"
    }

    // the folder a window's files go in: a game's title ("Overwatch"),
    // another app's name, less anything a path can't hold
    function folderFor(t) {
        var o = t ? t.lastIpcObject : null
        if (!o) return "Desktop"
        if (/^minecraft(?:\b|\*)/i.test(o.class || "")) return "Minecraft"
        var entry = isGame(t) ? null : Apps.byClass(o.class || "").entry
        var name = isGame(t) ? t.title : entry ? entry.name : String(o.class || "").replace(/^.*\./, "")
        return String(name || "").replace(/[\/\\:*?"<>|]/g, "").trim() || "Desktop"
    }

    function fileName(game, kind, date) {
        return game + " " + Qt.formatDateTime(date, "yyyy.MM.dd - HH.mm.ss") + " " + kind + ".mp4"
    }

    readonly property var focusedGame: isGame(Hyprland.activeToplevel) ? Hyprland.activeToplevel : null
    // the replay's own game is still open, by its window or one that took its place
    readonly property bool replayOpen: Hyprland.toplevels.values.some(t => isGame(t)
        && (t.address === replay.window || folderFor(t) === replayGame))
    readonly property bool wantReplay: available && Settings.replayOn

    onFocusedGameChanged: armReplay()
    readonly property string gameMonitor: focusedGame && focusedGame.monitor ? focusedGame.monitor.name : ""
    onGameMonitorChanged: refreshReplay()
    onWantReplayChanged: wantReplay ? armReplay() : restartReplay()
    // its game closed, or replay was turned off as no shell was up; the next
    // game takes a buffer of its own. A while for the windows to be listed, as
    // the shell starts.
    Timer {
        interval: 2000
        running: root.replaying && !root.replayStopping && (!root.replayOpen || !Settings.replayOn)
        onTriggered: root.restartReplay()
    }
    // A new length, codec, folder or screen takes a fresh buffer (game-keys.lua
    // moves a new game to the primary screen). Compared with what the replay
    // runs on, as they all arrive anew after a reload.
    function refreshReplay() {
        if (!replaying) return
        if (replay.seconds !== Settings.replaySeconds || replay.dir !== replayDir
            || (codecKnown && replay.codec !== codec)
            || (gameMonitor !== "" && folderFor(focusedGame) === replayGame && replay.monitor !== gameMonitor)) restartReplay()
    }
    Connections {
        target: Settings
        function onReplaySecondsChanged() { root.refreshReplay() }
    }
    onCodecChanged: refreshReplay()
    onCodecKnownChanged: { armReplay(); refreshReplay() }
    onReplayDirChanged: refreshReplay()

    // a replay length as Settings names it: "30 s", "1:30", "2 min"
    function lengthLabel(s) {
        return s < 60 ? s + " s" : s % 60 ? Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") : s / 60 + " min"
    }

    // whether this GPU encodes AV1, from the recorder's --info
    property bool av1Supported: false
    property bool codecKnown: false
    readonly property string codec: av1Supported && Settings.recordCodec === "av1" ? "av1" : "h264"

    onAvailableChanged: if (available) infoProc.running = true
    Process {
        id: infoProc
        command: ["gpu-screen-recorder", "--info"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.av1Supported = text.split("\n").indexOf("av1") !== -1
                root.codecKnown = true
            }
        }
    }

    function capture(monitor, audio) {
        return ["-w", monitor, "-f", "60", "-k", codec, "-q", "very_high", "-c", "mp4",
                "-a", audio, "-ac", "aac"]
    }

    // gpu-screen-recorder in a shell that makes its folder first; exec, so
    // signals reach the recorder itself. Hyprland going (a logout) ends it too.
    function launch(job, dir, args, info) {
        job.start(["sh", "-c", 'mkdir -p "$0" || exit\n'
            + 'read -r h < "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.lock"\n'
            + '[ -n "$h" ] && (waitpid -c 1 "$h" $$; kill -0 "$h" || kill -INT $$) >/dev/null 2>&1 &\n'
            + 'exec gpu-screen-recorder "$@"', dir].concat(args), info)
    }

    // --- recording ---

    function toggleRecording() { recording ? stopRecording() : startRecording() }

    function startRecording() {
        var mon = Hyprland.focusedMonitor
        if (!available || !recordJob.ready || recording || !mon) return
        var t = Hyprland.activeToplevel
        var game = folderFor(t && t.monitor === mon ? t : null)
        var dir = recordDir + "/" + game
        var file = dir + "/" + fileName(game, "Recording", new Date())
        elapsed = 0
        launch(recordJob, dir, capture(mon.name, "default_output|default_input").concat(["-o", file]),
            { file: file, since: Date.now() })
        toast("󰑊", "Recording")
    }

    // from a flyout: once it's out of the picture
    function startRecordingSoon() { recordDelay.restart() }
    Timer { id: recordDelay; interval: 300; onTriggered: root.startRecording() }

    // SIGINT: finish the file and quit
    function stopRecording() { recordJob.kill(2) }

    KeptProcess {
        id: recordJob
        name: "recording"
        onEnded: (info, code, errors) => {
            if (code === 0) {
                root.toast("󰓛", "Recording saved")
                root.announce("Recording saved", info.file)
            }
            else root.failed("Recording failed", errors)
        }
    }

    Timer {
        running: root.recording
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.elapsed = Math.round((Date.now() - recordJob.info.since) / 1000)
    }

    // --- instant replay ---

    function armReplay() {
        var g = focusedGame
        if (!wantReplay || !codecKnown || !replayJob.ready || replaying || !g || !g.monitor) return
        var game = folderFor(g), dir = replayDir + "/" + game
        // the Game and Chat channels' sinks (pipewire's channels.conf)
        launch(replayJob, dir, capture(g.monitor.name, "channel.game.monitor|channel.chat.monitor")
            .concat(["-r", String(Settings.replaySeconds), "-replay-storage", "ram", "-o", dir]),
            { game: game, window: g.address, monitor: g.monitor.name, codec: codec,
              seconds: Settings.replaySeconds, dir: replayDir })
    }

    // SIGINT ends a replay without saving it; as it ends, armReplay starts the
    // next one if it's still wanted
    property bool replayStopping: false
    function restartReplay() {
        if (!replaying || replayStopping) return
        replayStopping = true
        replayJob.kill(2)
    }

    // SIGUSR1 writes the buffer out; the recorder names the file itself and
    // prints its path
    function save() {
        if (replaying) replayJob.kill(10)
        else toast("󰑙", !available ? "Recorder not installed" : wantReplay ? "No game to replay" : "Instant replay off")
    }

    KeptProcess {
        id: replayJob
        name: "replay"
        follow: true
        onReadyChanged: { root.armReplay(); root.refreshReplay() }
        onLine: text => {
            var file = text.trim()
            if (!/\.mp4$/.test(file)) return
            var dir = file.slice(0, file.lastIndexOf("/"))
            var game = dir.slice(dir.lastIndexOf("/") + 1)
            root.toast("󰑙", "Replay saved")
            root.announce("Replay saved", file, dir + "/" + root.fileName(game, "Replay", new Date()))
        }
        onEnded: (info, code, errors) => {
            var stopped = root.replayStopping
            root.replayStopping = false
            if (stopped) root.armReplay()
            else if (code !== 0) root.failed("Instant replay stopped", errors)
        }
    }

    // --- telling ---

    // a notification with the file; Open plays it, Show in folder opens its
    // folder. With rename, the file takes that path first, unless it's taken
    function announce(title, file, rename) {
        Quickshell.execDetached(["sh", "-c",
            'if [ -n "$2" ] && [ ! -e "$2" ] && mv -- "$1" "$2"; then set -- "$2"; fi\n'
            + 'c=$(notify-send -a Recorder -i video-x-generic -h "string:x-singularity-file:$1" -A open=Open -A folder="Show in folder" "$0" "${1##*/}") || exit 0\n'
            + 'case $c in open) xdg-open "$1" ;; folder) xdg-open "${1%/*}" ;; esac', title, file, rename || ""])
    }

    function failed(title, err) {
        var lines = String(err).trim().split("\n").filter(l => l !== "")
        Quickshell.execDetached(["notify-send", "-a", "Recorder", "-u", "critical", title,
            lines.length ? lines[lines.length - 1] : "gpu-screen-recorder quit"])
    }

    CommandProbe { id: probe; name: "gpu-screen-recorder" }

    IpcHandler {
        target: "recorder"
        function toggle(): void { root.toggleRecording() }
        function save(): void { root.save() }
        function status(): string {
            return (root.recording ? "recording " + root.elapsed + "s" : "idle")
                + (root.replaying ? ", replay of " + root.replayGame : "")
        }
    }
}
