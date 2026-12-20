pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: look
    property var values: ({})
    readonly property bool managed: values.managed === true
    function get(key: string, fallback: var): var {
        return managed && values[key] !== undefined ? values[key] : fallback;
    }
    readonly property string clockFont: ({bebas:"Bebas Neue",orbitron:"Orbitron",outfit:"Outfit",grotesk:"Space Grotesk",unbounded:"Unbounded",shoulders:"Big Shoulders Display"})[get("clock_font","default")] || ""
    readonly property string user: Quickshell.env("USER")
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/lock.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { look.values = JSON.parse(text()) } catch (e) { console.warn("Invalid lock appearance", e) } }
    }
}
