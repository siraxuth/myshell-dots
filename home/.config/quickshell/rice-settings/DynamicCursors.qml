import QtQuick
import Quickshell
import Quickshell.Io
import "Style.js" as Ui

Column {
    id: panel
    width: parent.width
    spacing: Ui.gap
    property var info: ({})
    property string tab: "Motion"
    property string notice: ""
    property bool failed: false
    property bool busy: false
    property string result: ""
    readonly property var labels: ({"negative_quadratic":"Ease out","quadratic":"Ease in","linear":"Linear",
        "0":"Smooth","1":"Auto","2":"Pixel","none":"Still"})
    function run(action, change) {
        if (busy) return
        failed = false
        busy = true
        notice = (action === "update" || action === "rebuild") ? "Checking source and building if needed… Keep Settings open." : "Checking…"
        result = ""
        worker.command = [Quickshell.env("HOME")+"/.local/bin/vela-cursors", action, JSON.stringify(change || {})]
        worker.running = true
    }
    function save(key, value) {
        let edits = {}
        edits[key] = value
        run("save", edits)
    }
    Component.onCompleted: run("state")
    Process {
        id: worker
        stdout: StdioCollector { onStreamFinished: panel.result = text }
        onExited: (code, status) => {
            panel.busy = false
            try {
                const data = JSON.parse(panel.result)
                if (data.error) throw new Error(data.error)
                panel.info = data
                panel.notice = data.message || ""
            } catch (err) {
                panel.failed = true
                panel.notice = panel.result ? err.message : "Could not start vela-cursors"
            }
        }
    }
    SectionTitle {
        text: "Dynamic Cursors"
        sub: panel.info.version ? (panel.info.loaded ? "Loaded" : "Not loaded") + "   ·   Hyprland " + panel.info.version +
             (panel.info.revision ? "   ·   Local build " + panel.info.revision : "") : "Plugin status"
    }
    Flow {
        width: parent.width
        spacing: 8
        enabled: !panel.busy
        opacity: enabled ? 1 : 0.55
        Btn { text: "Check & update"; primary: true; onClicked: panel.run("update") }
        Btn { text: panel.info.loaded ? "Test zoom" : "Load plugin"; onClicked: panel.run(panel.info.loaded ? "test" : "load") }
        Btn { text: "Refresh"; onClicked: panel.run("state") }
        Btn { text: "Rebuild"; onClicked: panel.run("rebuild") }
    }
    T {
        width: parent.width
        wrapMode: Text.WordWrap
        font.pixelSize: Ui.caption
        color: panel.failed ? "#ff9e93" : Ui.muted
        text: panel.notice || "Changes save automatically. New plugin builds activate at the next login."
    }
    Flow {
        width: parent.width
        spacing: 5
        Repeater {
            model: ["Motion","Shake","Tilt","Stretch","Rotate","Image","Advanced"]
            delegate: Seg {
                required property string modelData
                options: [{label:modelData,value:modelData}]
                current: panel.tab
                onChosen: v => panel.tab = v
            }
        }
    }
    Repeater {
        model: panel.info.fields || []
        delegate: Loader {
            id: row
            required property var modelData
            readonly property var spec: modelData
            readonly property string key: spec.key
            readonly property var val: panel.info.values[key]
            readonly property var range: spec.bounds
            readonly property string group: key === "hw_debug" ? "advanced" :
                key.startsWith("hyprcursor.") ? "image" : key.includes(".") ? key.split(".")[0] : "motion"
            width: panel.width
            active: group === panel.tab.toLowerCase()
            visible: active
            enabled: !panel.busy
            sourceComponent: !range ? toggle : (range.length === 4 && typeof range[0] === "number") ? slider : choices
            Component {
                id: toggle
                ToggleRow {
                    label: row.spec.label; desc: row.spec.desc
                    checked: row.val
                    onToggled: v => panel.save(row.key,v)
                }
            }
            Component {
                id: slider
                SliderRow {
                    label: row.spec.label; desc: row.spec.desc
                    from: row.range[0]; to: row.range[1]; step: row.range[2]; unit: row.range[3]
                    decimals: step < 1 ? 1 : 0
                    value: row.val
                    onCommitted: v => panel.save(row.key, row.key === "hyprcursor.resolution" && v < 8 ? -1 : Number(v.toFixed(decimals)))
                }
            }
            Component {
                id: choices
                Column {
                    spacing: 6
                    T { text: row.spec.label; font.pixelSize: Ui.body }
                    Flow {
                        width: row.width
                        spacing: 5
                        Repeater {
                            model: row.range
                            delegate: Seg {
                                required property var modelData
                                readonly property string name: String(modelData)
                                options: [{label:panel.labels[name] || name.charAt(0).toUpperCase()+name.slice(1),value:name}]
                                current: String(row.val)
                                onChosen: v => panel.save(row.key,modelData)
                            }
                        }
                    }
                }
            }
        }
    }
    Row {
        visible: panel.tab === "Advanced"
        enabled: !panel.busy
        spacing: 8
        property bool confirming: false
        Btn {
            text: parent.confirming ? "Confirm reset" : "Reset effects"
            onClicked: {
                if (parent.confirming) panel.run("reset")
                parent.confirming = !parent.confirming
            }
        }
        Btn { visible: parent.confirming; text: "Cancel"; onClicked: parent.confirming = false }
    }
}
