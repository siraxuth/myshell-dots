import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
Scope {
    Process { id: apply; command: [Quickshell.env("HOME") + "/.local/bin/shadow-power-efficiency", UPower.onBattery ? "battery" : "ac"] }
    Connections { target: UPower; function onOnBatteryChanged() { debounce.restart() } }
    Timer { id: debounce; interval: 400; onTriggered: if (!apply.running) apply.running = true; else restart() }
    Component.onCompleted: debounce.restart()
}
