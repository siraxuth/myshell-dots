pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Shadow.Config
import qs.ported.modules.bar.popouts as Bar

PanelWindow {
    id: preview
    required property var dock
    property Item target: null
    property string label: ""
    property int count: 0
    property var sourcePlayer: null
    property var chosen: null
    readonly property bool mediaHover: !!target && target === dock.mediaItem
    readonly property var sources: mediaHover ? dock.players : []
    readonly property var player: mediaHover ? (sources.includes(chosen) ? chosen : dock.player) : sourcePlayer
    readonly property bool switchable: sources.length > 1
    readonly property real duration: player?.lengthSupported && player.length > 0 && isFinite(player.length) ? player.length : 0
    readonly property bool seekable: duration > 0 && !!player?.positionSupported && !!player?.canSeek
    readonly property int mediaHeight: music ? 128 + (switchable ? 36 : 0) + (seekable ? 34 : 0) : 0
    function timeLabel(value) {
        const n = Math.max(0, Math.floor(value || 0))
        return (n >= 3600 ? Math.floor(n/3600) + ":" : "") + String(Math.floor(n/60)%60).padStart(2,"0") + ":" + String(n%60).padStart(2,"0")
    }
    Timer {
        interval: 500
        running: preview.visible && preview.seekable && preview.player.isPlaying && !scrub.pressed
        repeat: true; triggeredOnStart: true
        onTriggered: preview.player?.positionChanged()
    }
    property string panelName: ""
    readonly property bool enteringPassword: ready && panelState.currentName === "wirelesspassword"
    readonly property bool hasPanel: panelName !== ""
    readonly property bool panelReady: hasPanel && panelLoader.implicitWidth > 0 && panelLoader.implicitHeight > 0
    WlrLayershell.keyboardFocus: enteringPassword ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    Bar.PopoutState {
        id: panelState
        onDetachRequested: mode => {
            preview.dock.parts.panels.popouts.detach(mode)
            preview.dismiss()
        }
        onHasCurrentChanged: if (!hasCurrent && preview.ready && preview.hasPanel) preview.dismiss()
        onCurrentNameChanged: if (currentName === "wirelesspassword") leave.stop()
    }
    readonly property var localClients: target?.localClients ?? []
    readonly property bool listOpen: localClients.length > 0
    readonly property bool interactive: music || hasPanel || listOpen
    property bool ready: false
    property real along: 0
    readonly property bool music: !!player
    readonly property bool engaged: visible && (hover.hovered || scrub.pressed)
    function present(item, name, windows, source, panel = "") {
        if (enteringPassword) return
        panelName = panel
        panelState.currentName = panel
        panelState.hasCurrent = panel !== ""
        leave.stop()
        if (target !== item) chosen = null
        target = item
        label = name
        count = windows
        sourcePlayer = source
        const point = item.mapToItem(dock.contentItem, item.width/2, item.height/2)
        along = dock.vert ? point.y + (dock.screen.height-dock.height)/2 : point.x + (dock.screen.width-dock.width)/2
        if (!ready) delay.restart()
    }
    function seek(owner, title, fraction) {
        if (seekable && owner === player && title === (player.trackTitle || ""))
            owner.position = Math.min(1, Math.max(0, fraction)) * duration
    }
    function cycle(step) {
        const n = sources.length
        if (n > 1) chosen = sources[(sources.indexOf(player) + step + n) % n]
    }
    function release(item) {
        if (target !== item) return
        delay.stop()
        leave.restart()
    }
    function dismiss() {
        delay.stop()
        leave.stop()
        ready = false
        target = null
        panelName = ""
        panelState.currentName = ""
        panelState.hasCurrent = false
        sourcePlayer = null
        chosen = null
    }
    Timer { id: delay; interval: preview.interactive ? 190 : 280; onTriggered: preview.ready = !!preview.target }
    Timer { id: leave; interval: preview.interactive ? 320 : 85; onTriggered: if (!preview.engaged && !preview.enteringPassword) preview.dismiss() }
    screen: dock.screen
    contentItem.Config.screen: dock.screen.name
    contentItem.Tokens.screen: dock.screen.name
    visible: ready && !!target && dock.shown && dock.visible
    color: "transparent"
    WlrLayershell.namespace: "rice-dock-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors { left: dock.edge !== "right"; top: dock.edge !== "bottom"; right: dock.edge === "right"; bottom: dock.edge === "bottom" }
    readonly property int start: Math.max(6, Math.min(dock.available - (dock.vert ? implicitHeight : implicitWidth) - 6, along - (dock.vert ? implicitHeight : implicitWidth)/2))
    margins.left: dock.vert ? dock.depth : start
    margins.top: dock.vert ? start : dock.depth
    margins.right: dock.vert ? dock.depth : 0
    margins.bottom: dock.vert ? 0 : dock.depth
    implicitWidth: card.width + 12
    implicitHeight: card.height + 12
    mask: Region { width: preview.interactive ? preview.width : 0; height: preview.interactive ? preview.height : 0 }
    Item {
        id: bridge
        anchors.fill: parent
        HoverHandler {
            id: hover
            blocking: false
            onHoveredChanged: {
                if (hovered) leave.stop()
                else if (preview.ready) leave.restart()
            }
        }
    }
    Rectangle {
        id: card
        parent: bridge
        anchors.centerIn: parent
        width: preview.panelReady ? panelLoader.implicitWidth + 4 : preview.listOpen ? 342 : preview.music ? 300 : Math.min(300, name.implicitWidth + 26 + (preview.count > 1 ? 28 : 0))
        height: preview.panelReady ? Math.min(panelLoader.implicitHeight, preview.screen.height - preview.dock.depth - 40) + 4 : preview.mediaHeight + (preview.listOpen ? 48 + Math.min(6, preview.localClients.length) * 44 : preview.music ? 0 : 34)
        radius: preview.interactive ? 20 : 12
        color: "#191a1e"
        border.width: 1
        border.color: "#28ffffff"
        Flickable {
            id: viewport
            anchors.fill: parent
            anchors.margins: 2
            visible: preview.panelReady
            clip: true
            contentWidth: width
            contentHeight: panelLoader.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            Connections {
                target: panelState
                function onCurrentNameChanged() { viewport.contentY = 0 }
            }
            Loader {
                id: panelLoader
                active: preview.hasPanel && preview.ready
                sourceComponent: Bar.Content {
                    popouts: panelState
                    wirelessOnly: true
                }
            }
        }
        Row {
            visible: !preview.listOpen && !preview.music && !preview.panelReady
            anchors.centerIn: parent
            spacing: 8
            T {
                id: name
                text: preview.label
                textFormat: Text.PlainText
                font.pixelSize: 13; font.weight: Font.DemiBold
                width: Math.min(implicitWidth, 244)
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {
                visible: preview.count > 1
                width: 20; height: 20; radius: 7; color: "#33353c"
                T { anchors.centerIn: parent; text: preview.count; font.pixelSize: 11 }
            }
        }
        Column {
            visible: preview.listOpen
            x: 8; y: preview.mediaHeight
            width: parent.width - 16
            Item {
                width: parent.width; height: 40
                T {
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - output.width - 34; elide: Text.ElideRight
                    text: preview.label; font.weight: Font.DemiBold; textFormat: Text.PlainText
                }
                T {
                    id: output
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    text: preview.dock.screen?.name || ""; font.pixelSize: 11; color: "#b9bac6"
                }
            }
            ListView {
                width: parent.width; height: Math.min(6,count)*44
                clip: true
                model: preview.localClients
                boundsBehavior: Flickable.StopAtBounds
                onModelChanged: positionViewAtBeginning()
                delegate: Rectangle {
                    id: line
                    required property var modelData
                    readonly property var win: modelData?.wayland
                    width: ListView.view.width; height: 42; radius: 11
                    color: pick.containsMouse ? "#393b44" : win?.activated ? "#2b2d35" : "transparent"
                    Rectangle {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 24; radius: 7
                        color: line.win?.activated ? Look.accent : "#363841"
                        T { anchors.centerIn: parent; text: line.modelData?.workspace?.id ?? ""; font.pixelSize: 12; color: line.win?.activated ? "#171820" : "#ededf3" }
                    }
                    T {
                        x: 50; width: parent.width-62; anchors.verticalCenter: parent.verticalCenter
                        text: line.win?.title || preview.label; textFormat: Text.PlainText
                        elide: Text.ElideRight; font.pixelSize: 13
                    }
                    MouseArea {
                        id: pick
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: preview.dock.chooseWindow(line.modelData)
                    }
                }
            }
        }
        Item {
            visible: preview.switchable
            x: 14; y: 10; width: parent.width - 28; height: 30
            Row {
                anchors.fill: parent
                spacing: 6
                Rectangle {
                    width: 30; height: 30; radius: 15; color: prevSource.containsMouse ? "#38ffffff" : "#18ffffff"
                    T { anchors.centerIn: parent; text: "‹"; font.pixelSize: 20 }
                    MouseArea { id: prevSource; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: preview.cycle(-1) }
                }
                T {
                    width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter; font.pixelSize: 12; color: Look.accent; elide: Text.ElideRight
                    text: (preview.sources.indexOf(preview.player) + 1) + " / " + preview.sources.length + "   " + (preview.player?.identity || "")
                }
                Rectangle {
                    width: 30; height: 30; radius: 15; color: nextSource.containsMouse ? "#38ffffff" : "#18ffffff"
                    T { anchors.centerIn: parent; text: "›"; font.pixelSize: 20 }
                    MouseArea { id: nextSource; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: preview.cycle(1) }
                }
            }
        }
        Item {
            visible: preview.music
            x: 14; y: 14 + (preview.switchable ? 36 : 0); width: parent.width - 28; height: 100 + (preview.seekable ? 34 : 0)
            RoundImage { width: 52; height: 52; cornerRadius: 12; fallback: ""; source: preview.player?.trackArtUrl || "" }
            Column {
                x: 64; y: 4; width: parent.width - 86; spacing: 3
                T { width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: 14; font.weight: Font.DemiBold; text: preview.player?.trackTitle || preview.label }
                T { width: parent.width; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: 12; color: "#b8bbc5"; text: [preview.player?.trackArtist, preview.player?.identity].filter(Boolean).join("  ·  ") }
            }
            T { anchors.right: parent.right; y: 12; text: "↗"; font.pixelSize: 18; color: openApp.containsMouse ? Look.accent : "#b8bbc5" }
            MouseArea {
                id: openApp
                width: parent.width; height: 55
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: preview.dock.openPlayer(preview.player, preview.listOpen)
            }
            Item {
                id: timeline
                y: 58; width: parent.width; height: 30
                visible: preview.seekable
                readonly property real fraction: scrub.pressed ? scrub.pending : preview.seekable ? Math.min(1, Math.max(0, preview.player.position / preview.duration)) : 0
                readonly property int labelWidth: preview.duration >= 3600 ? 60 : 40
                T { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 11; text: preview.timeLabel(timeline.fraction * preview.duration) }
                T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 11; color: "#c3c8d3"; text: preview.timeLabel(preview.duration) }
                Rectangle {
                    x: timeline.labelWidth; width: parent.width - 2*x; anchors.verticalCenter: parent.verticalCenter
                    height: scrub.containsMouse || scrub.pressed ? 7 : 5; radius: 4; color: "#444852"
                    Rectangle { width: parent.width * timeline.fraction; height: parent.height; radius: 4; color: Look.accent }
                    Rectangle { x: parent.width * timeline.fraction - width/2; anchors.verticalCenter: parent.verticalCenter; width: scrub.pressed ? 14 : 10; height: width; radius: width/2; color: "#fafaff" }
                }
                MouseArea {
                    id: scrub
                    x: timeline.labelWidth; width: parent.width - 2*x; height: parent.height
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    property real pending: 0
                    property var owner: null
                    property string track: ""
                    function updateAt(px) { pending = Math.min(1, Math.max(0, px / width)) }
                    onPressed: mouse => {
                        owner = preview.player
                        track = owner?.trackTitle || ""
                        updateAt(mouse.x)
                    }
                    onPositionChanged: mouse => { if (pressed) updateAt(mouse.x) }
                    onReleased: mouse => {
                        updateAt(mouse.x)
                        preview.seek(owner, track, pending)
                        owner = null
                        if (!hover.hovered) leave.restart()
                    }
                    onCanceled: { owner = null; if (!hover.hovered) leave.restart() }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                spacing: 12
                Repeater {
                    model: 3
                    delegate: Rectangle {
                        required property int index
                        readonly property var sourcePlayer: preview.player
                        enabled: !!sourcePlayer && (index === 0 ? sourcePlayer.canGoPrevious : index === 1 ? sourcePlayer.canTogglePlaying : sourcePlayer.canGoNext)
                        opacity: enabled ? 1 : 0.32
                        width: index === 1 ? 68 : 48; height: 36; radius: 18
                        color: index === 1 ? (button.containsMouse ? Qt.lighter(Look.accent,1.14) : Look.accent) : button.containsMouse ? "#41434b" : "#292b31"
                        scale: button.pressed ? 0.94 : 1
                        Accessible.role: Accessible.Button
                        Accessible.name: index === 0 ? "Previous" : index === 2 ? "Next" : sourcePlayer?.isPlaying ? "Pause" : "Play"
                        T {
                            anchors.centerIn: parent
                            font.pixelSize: 15
                            color: parent.index === 1 ? "#141518" : "#f6f6fa"
                            text: parent.index === 0 ? "" : parent.index === 2 ? "" : parent.sourcePlayer?.isPlaying ? "" : ""
                        }
                        MouseArea {
                            id: button
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const p = parent.sourcePlayer
                                if (!p) return
                                if (parent.index === 0) p.previous()
                                else if (parent.index === 2) p.next()
                                else p.togglePlaying()
                            }
                        }
                    }
                }
            }
        }
    }
}
