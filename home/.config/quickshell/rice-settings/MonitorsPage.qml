import Quickshell
import Quickshell.Io
import QtQuick
import "Style.js" as Ui

Column {
    id: page
    property var ctl
    property var mons: []
    spacing: 14

    Process {
        id: monProc
        command: ["bash", "-c", "\"$HOME/.local/bin/hypr-set\" monitors"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { try { page.mons = JSON.parse(text) } catch (e) { } }
        }
    }

    Timer { id: refresh; interval: 1500; onTriggered: monProc.running = true }

    function ratesFor(m, res) {
        for (let i = 0; i < m.modes.length; i++) {
            if (m.modes[i].res === res) return m.modes[i].rates
        }
        return []
    }
    function apply(name, res, rate, scale) {
        ctl.hrun(["monitor-set", name, res, rate, scale], "Display applied and saved")
        refresh.restart()
    }

    Repeater {
        model: page.mons
        delegate: Rectangle {
            id: card
            property var m: modelData
            property string curRes: m.width + "x" + m.height
            width: page.width
            height: inner.implicitHeight + 28
            radius: 12
            color: Ui.panel
            border.width: 1
            border.color: Ui.line

            Column {
                id: inner
                x: 16
                y: 14
                width: parent.width - 32
                spacing: 8

                T { text: card.m.name + "   " + card.curRes + " @ " + card.m.rate + " Hz   scale " + card.m.scale; font.bold: true }

                T { text: "Resolution"; color: Ui.muted; font.pixelSize: 12 }
                Seg {
                    options: card.m.modes.slice(0, 5).map(x => ({ label: x.res, value: x.res }))
                    current: card.curRes
                    onChosen: function(v) {
                        const r = page.ratesFor(card.m, v)
                        page.apply(card.m.name, v, r.length > 0 ? r[0] : card.m.rate, card.m.scale)
                    }
                }

                T { text: "Refresh rate"; color: Ui.muted; font.pixelSize: 12 }
                Seg {
                    options: page.ratesFor(card.m, card.curRes).slice(0, 6).map(x => ({ label: x + " Hz", value: x }))
                    current: card.m.rate
                    onChosen: function(v) { page.apply(card.m.name, card.curRes, v, card.m.scale) }
                }

                T { text: "Scale"; color: Ui.muted; font.pixelSize: 12 }
                Seg {
                    options: [
                        { label: "1x", value: "1" },
                        { label: "1.25x", value: "1.25" },
                        { label: "1.5x", value: "1.5" },
                        { label: "2x", value: "2" }
                    ]
                    current: String(card.m.scale)
                    onChosen: function(v) { page.apply(card.m.name, card.curRes, card.m.rate, v) }
                }
            }
        }
    }

    T {
        visible: page.mons.length === 0
        text: "No monitors found."
        color: Ui.muted
    }
}
