import Quickshell
import Quickshell.Io
import QtQuick
import "Style.js" as Ui

Column {
    id: alerts
    required property var ctl
    property var report: ({ apps: [] })
    property string feedback: ""
    width: parent.width
    enabled: !job.running
    spacing: Ui.gap

    function run(args) {
        if (job.running) return
        job.command = ["python3", Quickshell.env("HOME") + "/.local/bin/vela_alerts.py"].concat(args)
        job.running = true
    }
    function stamp(value) {
        return value ? Qt.formatDateTime(new Date(value * 1000), "dd MMM HH:mm:ss") : "—"
    }
    Process {
        id: job
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text)
                    if (reply.error) { alerts.feedback = reply.error; return }
                    alerts.report = reply
                    const action = job.command[2]
                    if (action === "set") {
                        if (job.command[4] === "add") appName.text = ""
                        alerts.feedback = "Saved · " + job.command[3]
                    } else if (action === "test") {
                        const app = reply.apps.find(a => a.name === job.command[3])
                        alerts.feedback = app.mode === "off" ? "Blocked by app rule" :
                            reply.receipt ? "Test received by SwayNC" : "Test sent · receipt not confirmed"
                    } else alerts.feedback = ""
                    if (alerts.feedback) alerts.ctl.status = alerts.feedback
                } catch (e) { alerts.feedback = "Could not read app settings" }
            }
        }
    }
    Component.onCompleted: run(["status"])
    SectionTitle {
        text: "App notifications"
        sub: "Pop-up also keeps a copy in the center. Center is silent. Off drops new notifications. Sound controls the shell chime."
    }
    Row {
        spacing: 10
        Btn { text: "Refresh"; onClicked: alerts.run(["status"]) }
        T {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, alerts.width - 144)
            elide: Text.ElideRight
            text: alerts.report.dnd === null ? "SwayNC unavailable" : alerts.report.dnd ? "Do Not Disturb is on" :
                  alerts.report.inhibited ? "Pop-ups are inhibited" : alerts.feedback || "Local tests check desktop delivery only"
            color: Ui.muted
            font.pixelSize: Ui.caption
        }
    }
    ToggleRow {
        visible: typeof alerts.report.dnd === "boolean"
        label: "Do Not Disturb"
        desc: "Silence normal pop-ups across all apps"
        checked: alerts.report.dnd === true
        onToggled: value => alerts.run(["dnd", value ? "on" : "off"])
    }
    Repeater {
        model: alerts.report.apps
        delegate: Rectangle {
            id: card
            required property var modelData
            width: alerts.width
            height: rows.implicitHeight + 24
            radius: Ui.radius
            color: Ui.panel
            border.width: 1; border.color: Ui.line
            function apply(key, value) { alerts.run(["set", modelData.name, key, value]) }
            Column {
                id: rows
                x: 16; y: 12; width: parent.width - 32
                spacing: 10
                Item {
                    width: parent.width; height: 36
                    T {
                        width: Math.max(0, parent.width - modes.width - 8)
                        anchors.verticalCenter: parent.verticalCenter
                        textFormat: Text.PlainText; text: card.modelData.name
                        font.bold: true; font.pixelSize: Ui.body; elide: Text.ElideRight
                    }
                    Seg {
                        id: modes
                        anchors.right: parent.right
                        current: card.modelData.mode
                        options: [{label:"Pop-up",value:"popup"},{label:"Center",value:"center"},{label:"Off",value:"off"}]
                        onChosen: value => card.apply("mode", value)
                    }
                }
                Flow {
                    width: parent.width; spacing: 10
                    Btn { text: "Send test"; onClicked: alerts.run(["test", card.modelData.name]) }
                    Btn { visible: !card.modelData.builtin; text: "Remove rule"; onClicked: card.apply("remove", "") }
                    Row {
                        height: 38; spacing: 8
                        enabled: card.modelData.mode === "popup"
                        opacity: enabled ? 1 : 0.45
                        T { text: "Sound"; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Ui.caption }
                        Tog { checked: card.modelData.sound; anchors.verticalCenter: parent.verticalCenter; onToggled: value => card.apply("sound", value ? "on" : "off") }
                    }
                }
                T {
                    width: parent.width; wrapMode: Text.WordWrap; color: Ui.muted; font.pixelSize: Ui.caption
                    text: "App received   " + alerts.stamp(card.modelData.events.native) + "     ·     Test   " + alerts.stamp(card.modelData.events.test)
                        + (card.modelData.name === "Instagram" ? "     ·     Badge   " + alerts.stamp(card.modelData.events.badge) : "")
                }
            }
        }
    }
    ToggleRow {
        label: "Instagram unread backup"
        desc: "Alert when the unread count in the Brave window title increases"
        checked: alerts.report.apps.find(a => a.name === "Instagram")?.fallback ?? true
        onToggled: value => alerts.run(["set","Instagram","fallback",value ? "on" : "off"])
    }
    Flow {
        width: parent.width; spacing: 8
        Btn { text: "Instagram alerts"; onClicked: Quickshell.execDetached(["brave","--profile-directory=Default","https://www.instagram.com/accounts/notifications/"]) }
        Btn { text: "Brave privacy"; onClicked: Quickshell.execDetached(["brave","--profile-directory=Default","brave://settings/privacy"]) }
        Btn { text: "Open Liney"; onClicked: Quickshell.execDetached(["gtk-launch","dev.cytechteam.liney"]) }
    }
    T {
        width: parent.width; wrapMode: Text.WordWrap; color: Ui.muted; font.pixelSize: Ui.caption
        text: "Instagram permission in Brave · " + (alerts.report.instagramPermission || "Checking…")
            + ". Check push messaging in Brave privacy settings. Liney skips the chat you’re currently viewing."
    }
    Row {
        width: parent.width; spacing: 10
        Field { id: appName; width: parent.width - add.width - 10; placeholder: "Exact notification app name"; onAccepted: add.clicked() }
        Btn { id: add; text: "Add app"; onClicked: alerts.run(["set",appName.text,"add",""]) }
    }
}
