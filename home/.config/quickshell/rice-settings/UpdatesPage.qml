import QtQuick
import Quickshell
import Quickshell.Io
import "Style.js" as Ui

Flickable {
    id: page
    property bool current
    property var info: ({})
    property string errorText: ""
    property string task: ""
    property bool details: false
    property bool confirm: false
    readonly property bool pending: !!info.target && info.target !== info.installed
    readonly property string home: Quickshell.env("HOME")
    readonly property int count: (info.files?.length ?? 0)
    readonly property bool busy: worker.running
    contentWidth: width
    contentHeight: stack.height + 42
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function call(action, arg) {
        if (busy) return
        errorText = ""
        confirm = false
        task = action
        const cmd = [home + "/.local/bin/vela-update", action].concat(arg ? [arg] : [])
        // Keep the installer alive if this page reloads or the window closes.
        worker.command = action === "apply"
            ? ["systemd-run", "--user", "--pipe", "--quiet", "--wait", "--collect"].concat(cmd)
            : cmd
        worker.running = true
    }
    onCurrentChanged: if (current) call("status")
    Component.onCompleted: if (current) call("status")
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text)
                    if (result.error) page.errorText = result.error
                    else page.info = result
                } catch (_) { page.errorText = "Update service unavailable. Check ~/.local/bin/vela-update." }
            }
        }
    }

    component Action: Rectangle {
        id: button
        required property string caption
        property bool primary: false
        signal pressed()
        height: 40
        width: label.implicitWidth + 32
        radius: 12
        color: primary ? (mouse.containsMouse ? "#fff" : "#d4bbff") : (mouse.containsMouse ? "#454054" : "#373346")
        opacity: enabled ? 1 : 0.55
        T { id: label; anchors.centerIn: parent; text: button.caption; font.bold: true; color: button.primary ? "#271639" : Ui.ink }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.pressed() }
    }

    Column {
        id: stack
        x: 26; y: 12
        width: page.width - 52
        spacing: 14
        Rectangle {
            id: hero
            width: parent.width; height: 222; radius: 23; clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#2b263c" }
                GradientStop { position: 1; color: "#473264" }
            }
            Item {
                visible: hero.width > 630
                anchors.right: parent.right; anchors.rightMargin: 30
                anchors.verticalCenter: parent.verticalCenter
                width: 260; height: 214
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        x: 49 - index * 5; y: 18 + index * 7
                        width: 168 + index * 10; height: 168 + index * 10
                        radius: 62; rotation: 26 + index * 12
                        color: "transparent"; border.color: "#36d7bbff"
                    }
                }
                Repeater {
                    model: ["#8156ce", "#b696fa", "#e6d7ff"]
                    Rectangle {
                        required property int index
                        required property string modelData
                        x: 75; y: 78 - index * 17
                        width: 112; height: 112; radius: 32; rotation: 45
                        color: modelData
                        transform: Scale { origin.x: 56; origin.y: 56; yScale: 0.7 }
                    }
                }
                T {
                    x: 105; y: 42; width: 52; height: 65
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    kind: "icon"; text: page.pending ? "\uf063" : "\uf019"; font.pixelSize: 36; color: "#462d70"
                    SequentialAnimation on y {
                        running: page.current && page.busy
                        loops: Animation.Infinite
                        NumberAnimation { to: 54; duration: 460; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 42; duration: 460; easing.type: Easing.InOutSine }
                    }
                }
            }
            Column {
                x: 26; anchors.verticalCenter: parent.verticalCenter
                spacing: 11
                T { text: "VELA SHELL   /   MAIN"; font.pixelSize: 12; font.letterSpacing: 1.5; font.bold: true; color: "#d4bbff" }
                T {
                    text: page.busy ? (page.task === "apply" ? "Installing changes…" : "Checking…")
                        : page.pending ? "Update available" : page.info.checked ? "You’re up to date" : "Shell updates"
                    font.pixelSize: 30; font.bold: true
                }
                T {
                    text: "Installed   " + (page.info.installed?.slice(0,8) || "Unregistered")
                        + (page.pending ? "    →    " + page.info.target.slice(0,8) : "")
                        + (page.info.checked ? "     ·     Checked " + Qt.formatDateTime(new Date(page.info.checked*1000), "dd MMM  HH:mm") : "")
                    color: "#d1c8e0"; font.pixelSize: 13
                }
                Row {
                    spacing: 9; topPadding: 6; enabled: !page.busy
                    Action {
                        primary: true
                        caption: page.pending ? (page.confirm ? "Confirm install" : "Install update") : "Check for updates"
                        onPressed: {
                            if (!page.pending) page.call("check")
                            else if (!page.confirm) page.confirm = true
                            else page.call("apply", page.info.target)
                        }
                    }
                    Action { visible: page.pending; caption: page.confirm ? "Cancel" : "Check again"; onPressed: page.confirm ? page.confirm = false : page.call("check") }
                    Action { caption: "GitHub  ↗"; onPressed: Qt.openUrlExternally("https://github.com/siraxuth/myshell-dots/commits/main/") }
                }
            }
        }
        T {
            width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText
            visible: text.length > 0; color: page.errorText ? "#ffabae" : "#d4bbff"
            text: page.errorText || (page.confirm ? "Install this revision from GitHub main? Vela backs up replaced files first. Reopen Settings after installation." : "")
        }
        ToggleRow {
            label: "Install updates daily"
            desc: "Runs code from GitHub main as your user. Pauses when a local edit conflicts."
            enabled: !page.busy && !!page.info.installed
            checked: page.info.auto === true
            onToggled: v => page.call("auto", v ? "on" : "off")
        }
        T { text: page.pending ? "What’s changing" : "Release notes"; font.pixelSize: 19; font.bold: true; topPadding: 6 }
        Repeater {
            model: page.info.cards?.length ? page.info.cards : (page.info.notes?.length ? [] :
                [{title:"Only changed files", body:"Check for updates to preview the latest changes. Your settings stay in place. Files you edited are listed separately before installation."}])
            Rectangle {
                required property var modelData
                width: stack.width; height: Math.max(modelData.image ? 154 : 118, summary.height + 36); radius: 16; color: Ui.panel
                Image {
                    id: art
                    visible: !!source.toString()
                    source: modelData.image ?? ""
                    asynchronous: true; fillMode: Image.PreserveAspectFit
                    x: 12; y: 10; width: Math.min(240, parent.width * 0.3); height: parent.height - 20
                }
                Column {
                    id: summary
                    anchors.verticalCenter: parent.verticalCenter
                    x: art.visible ? art.width+28 : 20; width: parent.width-x-20; spacing: 6
                    T { text: modelData.title; textFormat: Text.PlainText; width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 16; font.bold: true }
                    T { text: modelData.body; textFormat: Text.PlainText; width: parent.width; wrapMode: Text.Wrap; color: Ui.muted; lineHeight: 1.25 }
                }
            }
        }
        Repeater {
            model: page.info.notes ?? []
            T { required property string modelData; text: "•   " + modelData; textFormat: Text.PlainText; width: stack.width; wrapMode: Text.Wrap; color: Ui.muted }
        }
        T {
            visible: !!page.info.skipped?.length; width: stack.width; wrapMode: Text.Wrap; color: "#ffd296"; textFormat: Text.PlainText
            text: "Kept local changes\n" + (page.info.skipped ?? []).join("\n")
        }
        Row {
            spacing: 10
            Action { visible: page.pending; caption: (page.details ? "Hide" : "Review") + " files  ·  " + page.count; onPressed: page.details = !page.details }
            Action { visible: !!page.info.backup; caption: "Open last backup"; onPressed: Qt.openUrlExternally("file://" + page.info.backup) }
        }
        T {
            visible: page.pending && !!page.info.groups?.length
            text: "Build locally   " + (page.info.groups ?? []).join(", ")
            color: Ui.accent
        }
        T {
            visible: page.pending && page.details
            width: stack.width; wrapMode: Text.WrapAnywhere; color: Ui.muted; textFormat: Text.PlainText
            text: (page.info.files ?? []).join("\n"); lineHeight: 1.4; font.pixelSize: 13
        }
        T {
            visible: !!page.info.backup && !page.pending
            text: "Last installation changed " + page.info.lastCount + " files. Sign out and back in to load all native and Hyprland changes."
            width: stack.width; wrapMode: Text.Wrap; color: Ui.muted
        }
    }
}
