pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    property bool running: false
    property bool paused: false
    property bool pending: false
    property int elapsed: 0
    property real sampledAt: 0
    property real sampledSeconds: 0
    property int refCount: 0

    function start(extraArgs = []): void {
        if (!running && !action.running) action.exec([bin+"shadow-record", ...extraArgs])
    }
    function stop(): void {
        if (!action.running) action.exec([bin+"shadow-recorder","stop"])
    }
    function togglePause(): void {
        if (!pending && !action.running) action.exec([bin+"shadow-recorder","pause"])
    }
    function refresh(): void { settle.restart() }
    function tick(): void {
        tickTimer.stop()
        const diff = (Date.now()-sampledAt)/1000
        const seconds = sampledSeconds + (running && !paused && !pending ? Math.max(0,diff) : 0)
        elapsed = Math.floor(seconds)
        if (running && !paused && !pending) {
            if (diff < 0 || diff > 30) refresh()
            tickTimer.interval = Math.max(20,Math.ceil((elapsed+1-seconds)*1000))
            tickTimer.start()
        }
    }
    Component.onCompleted: refresh()
    FileView {
        path: Quickshell.env("HOME") + "/.cache/rice/record.json"
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); root.refresh() }
    }
    Timer { id: tickTimer; onTriggered: root.tick() }
    Timer { id: settle; interval: 35; onTriggered: if (readClock.running) restart(); else readClock.running = true }
    Timer { id: recheck; interval: 400; onTriggered: root.refresh() }
    Timer { interval: 2000; repeat: true; running: root.pending; onTriggered: root.refresh() }
    Process {
        id: readClock
        command: [root.bin+"shadow-recorder","clock"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s=JSON.parse(text)
                    root.sampledAt=Date.now()
                    root.sampledSeconds=Number(s.elapsed || 0)
                    root.paused=!!s.paused
                    root.pending=!!s.pending
                    root.running=!!s.recording
                    root.tick()
                } catch(e) { console.warn("Recorder clock unavailable",e) }
            }
        }
    }
    Process {
        id: action
        onExited: { root.refresh(); recheck.restart() }
    }
}
