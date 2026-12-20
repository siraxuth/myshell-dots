import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
Scope {
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/ported-ui/power-prefs.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: debounce.restart()
    }
    Connections { target: UPower; function onOnBatteryChanged() { debounce.restart(); } }
    Timer { id: debounce; interval: 250; onTriggered: if (!apply.running) apply.running = true; else retry.restart() }
    Timer { id: retry; interval: 250; onTriggered: debounce.restart() }
    Process { id: apply; command: [Quickshell.env("HOME") + "/.local/bin/shadow-idle", "apply", UPower.onBattery ? "battery" : "ac"] }
    Component.onCompleted: debounce.restart()
}
