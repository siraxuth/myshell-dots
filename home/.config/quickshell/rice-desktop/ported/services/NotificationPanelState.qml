pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
Singleton {
    id: root
    property bool visible: false
    property string monitorName: ""
    FileView {
        id: state
        path: Quickshell.env("HOME")+"/.cache/rice/notification-panel-state.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.monitorName = JSON.parse(text()).monitor || ""; } catch(e) {} }
    }
    Process {
        id: subscription
        command: ["swaync-client","-s"]
        running: true
        stdout: SplitParser { onRead: function(line) { try { root.visible = JSON.parse(line).visible === true; if (root.visible) locateSoon.restart(); } catch(e) {} } }
        onExited: { root.visible=false; reconnect.restart(); }
    }
    Process {
        id: locate
        command: [Quickshell.env("HOME")+"/.local/bin/shadow-notifications","locate"]
        stdout: StdioCollector { onStreamFinished: { try { const s=JSON.parse(text); root.monitorName=s.monitor; root.visible=s.visible; } catch(e) {} } }
    }
    Timer { id: locateSoon; interval: 120; onTriggered: if (!locate.running) locate.running=true }
    Timer { id: reconnect; interval: 1000; onTriggered: subscription.running=true }
}
