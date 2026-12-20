import Quickshell
import Quickshell.Io
import QtQuick
Scope {
    Process {
        id: monitor
        command: ["gdbus","monitor","--system","--dest","org.freedesktop.UPower.PowerProfiles","--object-path","/org/freedesktop/UPower/PowerProfiles"]
        running: true
        stdout: SplitParser { onRead: function(line) { if (line.indexOf("ActiveProfile") >= 0) refresh.restart(); } }
        onExited: reconnect.restart()
    }
    Timer { id: reconnect; interval: 2000; onTriggered: monitor.running = true }
    Timer { id: refresh; interval: 180; onTriggered: if (!sync.running) sync.running = true }
    Process { id: sync; command: [Quickshell.env("HOME")+"/.local/bin/shadow-power-profile","sync"]; running: true }
}
