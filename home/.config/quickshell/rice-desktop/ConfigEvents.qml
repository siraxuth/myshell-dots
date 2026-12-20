pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: events
    readonly property string home: Quickshell.env("HOME")
    signal changed(string file)
    Process {
        id: monitor
        command: ["inotifywait", "-mq", "-e", "close_write,moved_to,moved_from,delete,create", "--format", "%f",
                  "--include", "/(desktop[.]json|dashboard[.]json|hotcorner[.]json|wifi-open|bluetooth-open|dashboard-open|hotcorner-open|flat|lite|gaming-on|colors[.]css)$",
                  events.home + "/.config/rice", events.home + "/.cache/rice", events.home + "/.config/waybar"]
        running: true
        stdout: SplitParser { onRead: line => events.changed(line.trim()) }
        onExited: retry.restart()
    }
    Timer { id: retry; interval: 15000; onTriggered: monitor.running = true }
    // Keep commands usable if inotifywait is missing or a directory is replaced.
    Timer { interval: monitor.running ? 60000 : 1000; running: true; repeat: true; onTriggered: events.changed("*") }
}
