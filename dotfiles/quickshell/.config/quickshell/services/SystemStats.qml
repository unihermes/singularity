// Everything live the System window shows: CPU (overall, per core, clocks),
// memory, swap, filesystems, disk throughput, sensors, network, battery and
// the heaviest processes. Read from procfs/sysfs with FileView where it can
// (cheap each second); top (3s), ip (3s), a hwmon sweep (5s) and df (30s)
// shell out. A singleton so the lazily loaded pages need no null guards;
// the static half is SystemSpecs.qml. Samples only while `sampling`: the
// window is showing (`active`), a flyout that reads it is open
// (`flyoutActive`) or the desktop sidebar is on; the graphs start empty
// each open. The desktop's stats
// widget keeps the CPU, memory, temperature and filesystems going on their
// own (`light`).

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "ProcessGroups.js" as ProcessGroups

Singleton {
    id: root

    property bool active: false
    property bool flyoutActive: false
    readonly property bool sampling: active || flyoutActive || Settings.deskSidebar
    // the desktop's stats widget: CPU, memory, the temperature and the
    // filesystems only, while nothing above wants the rest
    readonly property bool light: !sampling && Settings.deskWidget("stats").on
    // set while the pointer is over a process list: a refresh landing then
    // is dropped, so a row can't move out from under a click
    property bool holdProcs: false

    // samples of history kept for the graphs, one per second
    readonly property int historyLength: 60

    // --- cpu -------------------------------------------------------------

    property real cpu: 0          // 0..1
    property var cores: []        // 0..1 per core
    property var coreMhz: []      // current clock per core, MHz
    readonly property real cpuMhz: coreMhz.length > 0
        ? coreMhz.reduce((a, b) => a + b, 0) / coreMhz.length : 0
    readonly property real cpuMhzPeak: coreMhz.length > 0 ? Math.max.apply(null, coreMhz) : 0
    property string governor: ""
    property string epp: ""       // energy performance preference, if the driver has one

    property real load1: 0
    property real load5: 0
    property real load15: 0
    property int procRunning: 0
    property int threadTotal: 0

    // --- memory ----------------------------------------------------------

    property real mem: 0          // 0..1, MemAvailable-based
    property real memTotalKb: 0
    property real memUsedKb: 0
    property real memAvailKb: 0
    property real memFreeKb: 0
    property real cachedKb: 0
    property real buffersKb: 0
    property real shmemKb: 0
    property real slabKb: 0
    property real dirtyKb: 0
    property real writebackKb: 0
    property real swap: 0
    property real swapTotalKb: 0
    property real swapFreeKb: 0

    // --- storage ---------------------------------------------------------

    // [{ source, target, fstype, size, used }], bytes
    property var filesystems: []
    // the root filesystem, pulled out of the list for the overview gauge
    readonly property var rootFs: filesystems.find(f => f.target === "/") || null
    readonly property real diskSize: rootFs ? rootFs.size : 0
    readonly property real diskUsed: rootFs ? rootFs.used : 0

    property real diskRead: -1    // bytes/s across every real disk
    property real diskWrite: -1
    property var diskReadHistory: []
    property var diskWriteHistory: []

    // --- sensors ---------------------------------------------------------

    property real tempC: -1       // the CPU package, -1 = no sensor found
    // [{ chip, label, c }] for every readable hwmon temperature
    property var sensors: []
    // [{ chip, label, rpm }]
    property var fans: []

    // --- network ---------------------------------------------------------

    property string iface: ""        // the default route's interface
    property string connType: ""     // "Wi-Fi" | "Ethernet" | "Other" | ""
    property string ipAddr: ""
    property int signalDbm: 1000     // 1000 = n/a (not wifi, or no reading yet)
    property real rxRate: -1         // bytes/s, -1 until two samples exist
    property real txRate: -1
    property real rxTotal: 0         // bytes since the interface came up
    property real txTotal: 0
    property var rxHistory: []
    property var txHistory: []
    // [{ name, state, mac, mtu, ipv4, ipv6, rx, tx }] for every interface
    property var interfaces: []
    property string gateway: ""
    property string dns: ""

    // --- battery ---------------------------------------------------------

    // POWER_SUPPLY_* from the battery's uevent, keys lowercased and with the
    // prefix dropped: status, capacity, cycle_count, voltage_now, ...
    property var bat: ({})
    property bool acOnline: false
    // [{ t, w }] draw readings over the last two minutes, which batWatts
    // averages: the instantaneous reading swings with every burst of load
    property var batDraw: []

    // --- uptime ----------------------------------------------------------

    property real uptimeSec: 0
    readonly property var bootTime: new Date(Date.now() - uptimeSec * 1000)

    // --- history ---------------------------------------------------------

    // Histories are replaced, never mutated in place: a push onto the same
    // array doesn't notify, and the graphs would never repaint.
    property var cpuHistory: []
    property var memHistory: []
    // the CPU package in °C, and the battery's percentage, for the cards
    property var tempHistory: []
    property var batHistory: []

    // --- processes -------------------------------------------------------

    // [{ pid, user, cpu, memKb, name }], heaviest first
    property var procs: []
    property string procSort: "cpu"      // "cpu" | "mem"
    // how many rows to fetch; the Processes page asks for more than the
    // Overview's summary does
    property int procLimit: 8
    readonly property string me: Quickshell.env("USER")

    // previous samples, for the deltas
    property var cpuPrev: null
    property var corePrev: []
    property var netPrev: null
    property var diskPrev: null

    function pushHistory(arr, v) {
        return arr.concat([v]).slice(-historyLength)
    }

    // The live numbers are the mean of the last few seconds' samples, by
    // name: one second alone swings with every burst of load.
    readonly property int smoothLength: 5
    property var recent: ({})
    function smooth(key, v) {
        var buf = (recent[key] || []).concat([v]).slice(-smoothLength)
        recent[key] = buf
        return buf.reduce((a, b) => a + b, 0) / buf.length
    }

    // --- sampling --------------------------------------------------------

    FileView { id: statFile;    path: "/proc/stat";      blockLoading: true }
    FileView { id: memFile;     path: "/proc/meminfo";   blockLoading: true }
    FileView { id: uptimeFile;  path: "/proc/uptime";    blockLoading: true }
    FileView { id: loadFile;    path: "/proc/loadavg";   blockLoading: true }
    FileView { id: routeFile;   path: "/proc/net/route"; blockLoading: true }
    FileView { id: diskFile;    path: "/proc/diskstats"; blockLoading: true }
    FileView { id: cpuinfoFile; path: "/proc/cpuinfo";   blockLoading: true }
    FileView {
        id: govFile
        path: "/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: eppFile
        path: "/sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: tempFile
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: batFile
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: acFile
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: rxFile
        path: root.iface !== "" ? "/sys/class/net/" + root.iface + "/statistics/rx_bytes" : ""
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: txFile
        path: root.iface !== "" ? "/sys/class/net/" + root.iface + "/statistics/tx_bytes" : ""
        blockLoading: true
        printErrors: false
    }

    // "cpu  user nice system idle iowait irq softirq steal ..." -> busy
    // fraction since the previous sample, or -1 with no previous sample
    function busy(fields, prev) {
        var f = fields.slice(1, 9).map(Number)
        var idle = f[3] + f[4]
        var total = f.reduce((a, b) => a + b, 0)
        var frac = -1
        if (prev) {
            var dt = total - prev.total
            if (dt > 0) frac = Math.max(0, Math.min(1, 1 - (idle - prev.idle) / dt))
        }
        return { frac: frac, sample: { idle: idle, total: total } }
    }

    function sampleCpu() {
        statFile.reload()
        var lines = statFile.text().split("\n")
        var nextCores = [], nextPrev = []
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim()
            if (line === "") continue
            // the cpu lines come first; nothing after is needed, and the
            // next one (intr) runs to thousands of fields
            if (!line.startsWith("cpu")) break
            var f = line.split(/\s+/)
            if (f[0] === "cpu") {
                var all = busy(f, cpuPrev)
                if (all.frac >= 0) {
                    cpu = smooth("cpu", all.frac)
                    cpuHistory = pushHistory(cpuHistory, cpu)
                }
                cpuPrev = all.sample
                // The lightweight desktop widget only displays aggregate CPU.
                if (!sampling) break
            } else if (/^cpu\d+$/.test(f[0])) {
                var n = nextPrev.length
                var c = busy(f, corePrev[n])
                nextCores.push(c.frac >= 0 ? smooth("cpu" + n, c.frac) : 0)
                nextPrev.push(c.sample)
            }
        }
        if (corePrev.length === nextPrev.length) cores = nextCores
        corePrev = nextPrev
    }

    // per-core clocks from /proc/cpuinfo (one read for all cores), on the 3s timer
    function sampleFreq() {
        cpuinfoFile.reload()
        var mhz = []
        var lines = cpuinfoFile.text().split("\n")
        for (var i = 0; i < lines.length; i++) {
            var m = lines[i].match(/^cpu MHz\s*:\s*([\d.]+)/)
            if (m) mhz.push(Number(m[1]))
        }
        coreMhz = mhz
        govFile.reload(); eppFile.reload()
        governor = govFile.text().trim()
        epp = eppFile.text().trim()
    }

    function sampleMem() {
        memFile.reload()
        var kv = {}
        var lines = memFile.text().split("\n")
        for (var i = 0; i < lines.length; i++) {
            var m = lines[i].match(/^(\w+):\s+(\d+)/)
            if (m) kv[m[1]] = Number(m[2])
        }
        memTotalKb = kv.MemTotal || 0
        memFreeKb = kv.MemFree || 0
        memAvailKb = kv.MemAvailable || 0
        cachedKb = kv.Cached || 0
        buffersKb = kv.Buffers || 0
        shmemKb = kv.Shmem || 0
        slabKb = kv.Slab || 0
        dirtyKb = kv.Dirty || 0
        writebackKb = kv.Writeback || 0
        // MemAvailable: MemFree leaves out reclaimable cache
        memUsedKb = memTotalKb - memAvailKb
        mem = memTotalKb > 0 ? memUsedKb / memTotalKb : 0
        memHistory = pushHistory(memHistory, mem)
        swapTotalKb = kv.SwapTotal || 0
        swapFreeKb = kv.SwapFree || 0
        swap = swapTotalKb > 0 ? (swapTotalKb - swapFreeKb) / swapTotalKb : 0
    }

    function sampleLoad() {
        loadFile.reload()
        var f = loadFile.text().trim().split(/\s+/)
        if (f.length < 4) return
        load1 = Number(f[0]); load5 = Number(f[1]); load15 = Number(f[2])
        var rt = f[3].split("/")
        procRunning = Number(rt[0]) || 0
        threadTotal = Number(rt[1]) || 0
    }

    function sampleTemp() {
        if (tempFile.path === "") return
        tempFile.reload()
        var t = tempFile.text().trim()
        var v = Number(t)
        tempC = (t === "" || isNaN(v)) ? -1 : smooth("temp", v / 1000)
    }

    // Whole disks only: the partitions on top of one would count the same
    // bytes a second time, and dm/loop devices a third.
    readonly property var diskRe: /^(nvme\d+n\d+|sd[a-z]+|vd[a-z]+|mmcblk\d+|hd[a-z]+)$/

    function sampleDisk() {
        diskFile.reload()
        var lines = diskFile.text().split("\n")
        var rd = 0, wr = 0
        for (var i = 0; i < lines.length; i++) {
            var f = lines[i].trim().split(/\s+/)
            if (f.length < 10 || !diskRe.test(f[2])) continue
            // sectors, always 512 bytes here whatever the drive's own
            // sector size -- the kernel reports this field in 512b units
            rd += Number(f[5]) * 512
            wr += Number(f[9]) * 512
        }
        var now = Date.now()
        if (diskPrev) {
            var dt = (now - diskPrev.t) / 1000
            if (dt > 0) {
                diskRead = smooth("diskRead", Math.max(0, (rd - diskPrev.rd) / dt))
                diskWrite = smooth("diskWrite", Math.max(0, (wr - diskPrev.wr) / dt))
                diskReadHistory = pushHistory(diskReadHistory, diskRead)
                diskWriteHistory = pushHistory(diskWriteHistory, diskWrite)
            }
        }
        diskPrev = { t: now, rd: rd, wr: wr }
    }

    function sampleNet() {
        // The default route's interface, re-read each sample so switching
        // from wifi to ethernet (or a VPN) follows without reopening.
        routeFile.reload()
        var best = "", bestMetric = Infinity
        var lines = routeFile.text().split("\n")
        for (var i = 1; i < lines.length; i++) {
            var f = lines[i].trim().split(/\s+/)
            if (f.length < 7 || f[1] !== "00000000") continue
            if (Number(f[6]) < bestMetric) { best = f[0]; bestMetric = Number(f[6]) }
        }
        if (best !== iface) {
            // new counters, so the old baseline would produce a garbage delta
            iface = best
            netPrev = null
            recent.rx = []; recent.tx = []
            rxRate = txRate = -1
            connType = best.startsWith("wl") ? "Wi-Fi"
                : best.startsWith("en") || best.startsWith("eth") ? "Ethernet"
                : best !== "" ? "Other" : ""
            if (best === "") { ipAddr = ""; signalDbm = 1000 }
        }
        if (iface === "") return

        rxFile.reload(); txFile.reload()
        var now = Date.now()
        var rx = Number(rxFile.text().trim()), tx = Number(txFile.text().trim())
        if (isNaN(rx) || isNaN(tx)) return
        rxTotal = rx; txTotal = tx
        if (netPrev) {
            var dt = (now - netPrev.t) / 1000
            if (dt > 0) {
                rxRate = smooth("rx", Math.max(0, (rx - netPrev.rx) / dt))
                txRate = smooth("tx", Math.max(0, (tx - netPrev.tx) / dt))
                rxHistory = pushHistory(rxHistory, rxRate)
                txHistory = pushHistory(txHistory, txRate)
            }
        }
        netPrev = { t: now, rx: rx, tx: tx }
    }

    function sampleUptime() {
        uptimeFile.reload()
        uptimeSec = Number(uptimeFile.text().split(" ")[0]) || 0
    }

    function sampleBattery() {
        if (batFile.path === "") return
        batFile.reload()
        var kv = {}
        var lines = batFile.text().split("\n")
        for (var i = 0; i < lines.length; i++) {
            var m = lines[i].match(/^POWER_SUPPLY_([A-Z0-9_]+)=(.*)$/)
            if (m) kv[m[1].toLowerCase()] = m[2]
        }
        // A plug-in or unplug flips what the draw means, so the window starts over
        if (kv.status !== bat.status) batDraw = []
        bat = kv
        var w = rawWatts(kv), now = Date.now()
        var draw = batDraw.filter(function (d) { return now - d.t < 120000 })
        if (w > 0) draw.push({ t: now, w: w })
        batDraw = draw
        if (acFile.path !== "") {
            acFile.reload()
            acOnline = acFile.text().trim() === "1"
        }
    }

    function sampleAll() {
        sampleCpu(); sampleMem(); sampleLoad(); sampleTemp()
        sampleDisk(); sampleNet(); sampleUptime()
        if (tempC >= 0) tempHistory = pushHistory(tempHistory, tempC)
        var cap = Number(bat.capacity)
        if (!isNaN(cap) && batFile.path !== "") batHistory = pushHistory(batHistory, cap / 100)
    }

    // --- battery, derived ------------------------------------------------

    // batteries report charge (Ah) or energy (Wh); both read as watt-hours
    function wh(key) {
        var v = Number(bat["energy_" + key])
        if (!isNaN(v) && v > 0) return v / 1e6
        var c = Number(bat["charge_" + key])
        var volt = Number(bat.voltage_min_design) || Number(bat.voltage_now)
        if (!isNaN(c) && c > 0 && volt > 0) return c * volt / 1e12
        return -1
    }
    readonly property real batNowWh:    bat.status !== undefined ? wh("now") : -1
    readonly property real batFullWh:   bat.status !== undefined ? wh("full") : -1
    readonly property real batDesignWh: bat.status !== undefined ? wh("full_design") : -1
    // Draw in watts from one uevent reading. power_now is watts already;
    // current_now needs the voltage to get there.
    function rawWatts(b) {
        var p = Number(b.power_now)
        if (!isNaN(p) && p > 0) return p / 1e6
        var i = Number(b.current_now), v = Number(b.voltage_now)
        if (!isNaN(i) && i > 0 && v > 0) return i * v / 1e12
        return -1
    }
    // The mean draw over the last two minutes, or as much of them as has
    // been sampled since the window opened
    readonly property real batWatts: {
        if (bat.status === undefined || batDraw.length === 0) return -1
        var sum = 0
        for (var i = 0; i < batDraw.length; i++) sum += batDraw[i].w
        return sum / batDraw.length
    }
    // What the pack holds now against what it held new: the number that says
    // whether a battery is worn out, which the percentage never does.
    readonly property real batHealth: batFullWh > 0 && batDesignWh > 0
        ? batFullWh / batDesignWh : -1
    readonly property bool batCharging: String(bat.status || "") === "Charging"
    // Hours left at the two-minute average draw; none at a draw that rounds to nothing
    readonly property real batHours: batWatts >= 0.05 && batNowWh > 0
        ? (batCharging ? (batFullWh - batNowWh) : batNowWh) / batWatts : -1

    // --- timers ----------------------------------------------------------

    // 1s, so the averaged gauges still move steadily
    Timer {
        interval: 1000
        repeat: true
        running: root.sampling || root.light
        triggeredOnStart: true
        onTriggered: {
            if (root.sampling) root.sampleAll()
            else { root.sampleCpu(); root.sampleMem(); root.sampleTemp() }
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: root.sampling
        triggeredOnStart: true
        onTriggered: {
            root.refreshProcs()
            root.refreshNetInfo()
            root.sampleFreq()
            root.sampleBattery()
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.sampling
        triggeredOnStart: true
        onTriggered: if (!sensorProc.running) sensorProc.running = true
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.sampling || root.light
        triggeredOnStart: true
        onTriggered: if (!dfProc.running) dfProc.running = true
    }

    // cleared on close, so the next open starts from fresh baselines
    onSamplingChanged: if (!sampling) {
        procs = []
        killName = ""
        procFilter = ""
        procAll = false
        cpuPrev = null; corePrev = []; netPrev = null; diskPrev = null
        recent = {}
        cpuHistory = []; memHistory = []; tempHistory = []; batHistory = []; batDraw = []
        diskReadHistory = []; diskWriteHistory = []; rxHistory = []; txHistory = []
        cpu = 0; cores = []
        diskRead = diskWrite = rxRate = txRate = -1
    }

    Component.onCompleted: {
        tempProbe.running = true
        batProbe.running = true
    }

    // --- one-off probes --------------------------------------------------

    // First CPU package sensor by driver: Intel, then AMD's two drivers,
    // then ARM SoCs, then the ACPI zone as a last resort.
    Process {
        id: tempProbe
        command: ["sh", "-c",
            "for want in coretemp k10temp zenpower cpu_thermal acpitz; do "
            + "for d in /sys/class/hwmon/hwmon*; do "
            + "[ \"$(cat $d/name 2>/dev/null)\" = \"$want\" ] && [ -r $d/temp1_input ] "
            + "&& { echo $d/temp1_input; exit 0; }; done; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim()
                if (p !== "") { tempFile.path = p; root.sampleTemp() }
            }
        }
    }

    // The battery's uevent and the mains adapter's online flag. Found once:
    // a battery doesn't move sysfs nodes while the machine is up.
    Process {
        id: batProbe
        command: ["sh", "-c",
            "for d in /sys/class/power_supply/*; do "
            + "t=$(cat $d/type 2>/dev/null); "
            + "[ \"$t\" = Battery ] && [ -r $d/uevent ] && { echo bat $d/uevent; break; }; done\n"
            + "for d in /sys/class/power_supply/*; do "
            + "t=$(cat $d/type 2>/dev/null); "
            + "[ \"$t\" = Mains ] && [ -r $d/online ] && { echo ac $d/online; break; }; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var f = lines[i].trim().split(" ")
                    if (f[0] === "bat" && f[1]) batFile.path = f[1]
                    if (f[0] === "ac" && f[1]) acFile.path = f[1]
                }
                root.sampleBattery()
            }
        }
    }

    // --- periodic processes ----------------------------------------------

    // every readable hwmon temperature and fan, swept since the set isn't
    // known in advance; chips and unlabelled sensors named in words
    function chipName(c) {
        if (c === "coretemp" || c === "k10temp" || c === "zenpower") return "CPU"
        if (c === "nvme") return "SSD"
        if (/^iwlwifi|^mt7|^ath/.test(c)) return "Wi-Fi card"
        if (/^BAT/.test(c)) return "battery"
        if (c === "amdgpu" || c === "nouveau" || c === "i915" || c === "xe") return "GPU"
        if (c === "acpitz") return "ACPI zone"
        if (/^dell_/.test(c)) return "Dell firmware"
        return c
    }
    function sensorLabel(l) {
        if (l === "Package id 0") return "CPU package"
        if (l === "temp") return "Sensor"
        if (/^temp\d+$/.test(l)) return "Sensor " + l.slice(4)
        if (/^fan\d+$/.test(l)) return "Fan " + l.slice(3)
        return l
    }

    Process {
        id: sensorProc
        command: ["sh", "-c", `
            for d in /sys/class/hwmon/hwmon*; do
                IFS= read -r n 2>/dev/null < "$d/name" || continue
                for kind in temp fan; do
                    for f in "$d"/"$kind"*_input; do
                        IFS= read -r v 2>/dev/null < "$f" || continue
                        l=; IFS= read -r l 2>/dev/null < "\${f%_input}_label"
                        b=\${f##*/}; l=\${l:-\${b%_input}}
                        case $kind in temp) tag=T;; fan) tag=F;; esac
                        printf '%s|%s|%s|%s\n' "$tag" "$n" "$l" "$v"
                    done
                done
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                var temps = [], fans = []
                var lines = text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var f = lines[i].split("|")
                    if (f.length < 4) continue
                    var v = Number(f[3])
                    if (isNaN(v)) continue
                    if (f[0] === "T") temps.push({ chip: f[1], label: f[2], c: v / 1000 })
                    // a fan reading 0 is a fan that is off, which is worth
                    // showing; one with no tacho reads as a missing file
                    else fans.push({ chip: f[1], label: f[2], rpm: v })
                }
                // a label several sensors on one chip share (the Dell
                // firmware's five Ambients) is numbered, in the chip's order
                var seen = ({}), total = ({})
                temps.forEach(t => total[t.chip + "|" + t.label] = (total[t.chip + "|" + t.label] || 0) + 1)
                temps.forEach(t => {
                    var k = t.chip + "|" + t.label
                    if (total[k] > 1) t.label += " " + (seen[k] = (seen[k] || 0) + 1)
                })
                temps.concat(fans).forEach(t => {
                    t.label = root.sensorLabel(t.label)
                    t.chip = root.chipName(t.chip)
                })
                temps.sort((a, b) => b.c - a.c)
                root.sensors = temps
                root.fans = fans
            }
        }
    }

    // every real filesystem; pseudo-filesystems excluded by type
    // either name can hold spaces, the mount point's or a network share's
    function parseDf(text) {
        return text.split("\n").map(line => /^(.+?)\s+(\/.*?)\s+(\S+)\s+(\d+)\s+(\d+)$/.exec(line.trim()))
            .filter(m => m).map(m => ({ source: m[1], target: m[2], fstype: m[3],
                                        size: Number(m[4]), used: Number(m[5]) }))
            .sort((a, b) => b.size - a.size)
    }

    Process {
        id: dfProc
        command: ["sh", "-c",
            "df -B1 --output=source,target,fstype,size,used -x tmpfs -x devtmpfs "
            + "-x efivarfs -x squashfs -x overlay -x ramfs 2>/dev/null | tail -n +2"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.filesystems = root.parseDf(text)
            }
        }
    }

    // addresses, gateway, resolvers and Wi-Fi signal, every 3s
    function refreshNetInfo() {
        if (netInfoProc.running) return
        netInfoProc.command = ["sh", "-c",
            "ip -j addr show 2>/dev/null || echo '[]'\n"
            + "echo ---\n"
            + "ip route show default 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == \"via\") print $(i + 1); exit}'\n"
            + "echo ---\n"
            // /etc/resolv.conf rather than resolvectl: it is there whether
            // or not systemd-resolved is, and it is what glibc actually uses
            + "awk '/^nameserver/{print $2}' /etc/resolv.conf 2>/dev/null | paste -sd' '\n"
            + "echo ---\n"
            // the link's signal level from the kernel's own table, not
            // `iw dev link`: iw isn't installed by default on Arch
            + "awk 'NR>2 {sub(/:$/,\"\",$1); sub(/\\.$/,\"\",$4); print $1\" \"$4}' /proc/net/wireless 2>/dev/null"]
        netInfoProc.running = true
    }

    Process {
        id: netInfoProc
        command: ["true"]
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = text.split(/^---$/m)
                var addrs
                try { addrs = JSON.parse(parts[0] || "[]") } catch (e) { addrs = [] }
                var out = []
                for (var i = 0; i < addrs.length; i++) {
                    var a = addrs[i]
                    var v4 = [], v6 = []
                    var info = a.addr_info || []
                    for (var j = 0; j < info.length; j++) {
                        if (info[j].family === "inet") v4.push(info[j].local)
                        // link-local v6 is on every interface and says
                        // nothing about connectivity
                        else if (info[j].family === "inet6" && info[j].scope === "global")
                            v6.push(info[j].local)
                    }
                    out.push({
                        name: a.ifname, state: a.operstate || "",
                        mac: a.address || "", mtu: a.mtu || 0,
                        ipv4: v4.join(", "), ipv6: v6.join(", "),
                    })
                }
                // the interface in use first, loopback last
                out.sort((a, b) => (a.name === root.iface ? -2 : a.name === "lo" ? 2 : 0)
                                 - (b.name === root.iface ? -2 : b.name === "lo" ? 2 : 0))
                root.interfaces = out
                var mine = out.find(x => x.name === root.iface)
                root.ipAddr = mine ? mine.ipv4 : ""

                root.gateway = (parts[1] || "").trim()
                root.dns = (parts[2] || "").trim()

                // Number("") is 0, which would read as a perfect 0 dBm
                var sig = 1000
                var wl = (parts[3] || "").trim().split("\n")
                for (var k = 0; k < wl.length; k++) {
                    var wf = wl[k].trim().split(/\s+/)
                    if (wf[0] === root.iface && wf[1] !== undefined) {
                        var n = Number(wf[1])
                        if (!isNaN(n)) sig = n
                    }
                }
                root.signalDbm = sig
            }
        }
    }

    // --- processes -------------------------------------------------------

    // the sort a run was started with; see onStreamFinished
    property string procRunSort: ""

    function refreshProcs() {
        if (procProc.running) return
        procRunSort = procSort
        procProc.running = true
    }

    // [{ name, memKb }]: the four holding the most memory, for the desktop
    // sidebar, every 3s while it's on (ps: resident memory doesn't need
    // top's second frame)
    property var procsByMem: []
    Process {
        id: memProcs
        command: ["ps", "-eo", "pid=,ppid=,rss=,comm="]
        stdout: StdioCollector {
            onStreamFinished: {
                root.procsByMem = ProcessGroups.group(ProcessGroups.memoryRows(text), "memKb").slice(0, 4)
            }
        }
    }
    Timer {
        interval: 3000
        repeat: true
        running: Settings.deskSidebar
        triggeredOnStart: true
        onTriggered: if (!memProcs.running) memProcs.running = true
    }

    // top's RES in KiB, which it still shortens past its column ("1.9g")
    function kbOf(res) {
        var m = String(res).match(/^([0-9.]+)([mgt]?)$/)
        return m ? Number(m[1]) * ({ "": 1, m: 1024, g: 1048576, t: 1073741824 })[m[2]] : 0
    }

    // Heaviest processes: top's second frame (a real 1s sample; ps and top's
    // first frame give lifetime averages). -e k keeps RES in KiB.
    Process {
        id: procProc
        command: ["sh", "-c",
            "top -b -n 2 -d 1 -o " + (root.procSort === "mem" ? "%MEM" : "%CPU")
            + " -e k -w 512 | awk '/^top -/{f++} f==2 && /^ *[0-9]+ /{"
            + "c=$12; for(i=13;i<=NF;i++) c=c\" \"$i; if (c==\"top\") next; "
            + "print $1\"|\"$2\"|\"$9\"|\"$6\"|\"c}'; ps -eo pid=,ppid=,rss=,comm="]
        stdout: StdioCollector {
            onStreamFinished: {
                // held while the pointer is over the list, so a row can't
                // reshuffle out from under a click on its kill button
                if (root.holdProcs && root.procs.length > 0) return
                // a run started before a sort change paints the old order: redo it
                if (root.procRunSort !== root.procSort) { root.refreshProcs(); return }
                var out = []
                var lines = text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var f = lines[i].split("|")
                    if (f.length < 5) continue
                    out.push({ pid: Number(f[0]), user: f[1], cpu: Number(f[2]),
                               memKb: root.kbOf(f[3]), name: f[4] })
                }
                // top sorts by its own rounding of the column; grouping re-sorts
                // on the exact sums, in a stable, visible order
                // a group just ended stays off the list while it exits
                var now = Date.now(), q = root.procFilter.trim().toLowerCase()
                var groups = ProcessGroups.group(out, root.procSort === "mem" ? "memKb" : "cpu", ProcessGroups.memoryRows(text))
                    .filter(g => !(root.ended[g.name] > now - 5000))
                root.procMatches = q === "" ? groups.length : groups.filter(g => g.name.toLowerCase().indexOf(q) !== -1).length
                root.procs = (q === "" ? groups : groups.filter(g => g.name.toLowerCase().indexOf(q) !== -1))
                    .slice(0, root.procLimit)
            }
        }
    }

    onProcSortChanged: if (sampling) {
        procs = []
        refreshProcs()
    }
    // a page asking for more rows than the last one showed: refetch rather
    // than wait up to 3s with a short list on screen
    onProcLimitChanged: if (sampling) refreshProcs()

    // the Processes page's search: groups whose name holds it
    property string procFilter: ""
    onProcFilterChanged: if (sampling) refreshProcs()
    // how many groups match, before the row limit
    property int procMatches: 0
    // the Processes page showing every group rather than the heaviest
    property bool procAll: false

    // Two-step end: the first click arms a group (by name, as its pids
    // change between samples) for 3s; the second ends every process in it:
    // TERM, then KILL for any still there 2s later. Another user's go
    // through pkexec. The row leaves at once, and `killNote` says how it went.
    property string killName: ""
    property string killNote: ""
    property bool killNoteError: false
    // name -> when it was ended, to keep it off the list while it exits
    property var ended: ({})
    property var killQueue: []

    Timer {
        id: killDisarm
        interval: 3000
        onTriggered: root.killName = ""
    }
    Timer {
        id: killNoteClear
        interval: 5000
        onTriggered: root.killNote = ""
    }

    function requestKill(group) {
        if (killName !== group.name) {
            killName = group.name
            killDisarm.restart()
            return
        }
        killName = ""
        killDisarm.stop()
        var e = {}
        for (var k in ended) e[k] = ended[k]
        e[group.name] = Date.now()
        ended = e
        procs = procs.filter(p => p.name !== group.name)
        killQueue = killQueue.concat([{ name: group.name, pids: group.pids || [group.pid], admin: group.user !== me }])
        runKill()
    }

    function runKill() {
        if (killProc.running || killQueue.length === 0) return
        var job = killQueue[0]
        killQueue = killQueue.slice(1)
        var pids = job.pids.join(" ")
        // alive: there and not a zombie waiting for its parent to reap it
        var script = "alive() { s=$(ps -o stat= -p $1 2>/dev/null); [ -n \"$s\" ] && [ \"${s#Z}\" = \"$s\" ]; }; "
            + "kill -TERM " + pids + " 2>/dev/null; "
            + "for i in 1 2 3 4 5 6 7 8 9 10; do left=; for p in " + pids + "; do alive $p && left=\"$left $p\"; done; "
            + "[ -z \"$left\" ] && exit 0; sleep 0.2; done; "
            + "kill -KILL $left 2>/dev/null; sleep 0.3; "
            + "for p in $left; do alive $p && exit 3; done; exit 0"
        killProc.job = job
        killProc.command = job.admin ? ["pkexec", "sh", "-c", script] : ["sh", "-c", script]
        killProc.running = true
    }

    Process {
        id: killProc
        property var job: null
        command: ["true"]
        onExited: code => {
            var n = job ? job.name : ""
            root.killNoteError = code !== 0
            root.killNote = code === 0 ? "Ended " + n
                : code === 126 || code === 127 ? n + " wasn't ended"
                : "Couldn't end " + n
            if (code !== 0 && job) {
                var e = {}
                for (var k in root.ended) if (k !== n) e[k] = root.ended[k]
                root.ended = e
            }
            killNoteClear.restart()
            root.refreshProcs()
            root.runKill()
        }
    }
}
