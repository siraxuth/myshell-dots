pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Effects
import qs.ported.services as Services
import Shadow.Config

PanelWindow {
    id: dock
    property string customOutput: ""
    function editDock(args) {
        const prefix = customOutput ? ["dock-screen",customOutput] : []
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desktop-set"].concat(prefix,args))
    }
    property var dc: ({})
    property var sharedStyle: ({})
    readonly property bool linked: sharedStyle.sharedGlass === true
    readonly property bool glassBlur: linked && sharedStyle.blur !== false && !Look.flat
    readonly property real glassOpacity: Look.flat ? 1 : Number(sharedStyle.opacity ?? 0.70)
    readonly property color glassColor: Qt.alpha(baseTone, glassOpacity)
    readonly property string edge: dc.position || "bottom"
    readonly property bool vert: edge === "left" || edge === "right"
    readonly property var state: Services.ShellState.forScreen(screen)
    readonly property var parts: Services.ShellState.componentsFor(screen)
    readonly property var workspace: monitor?.activeWorkspace
    readonly property bool fullscreenHere: !!(workspace?.lastIpcObject?.hasfullscreen ||
        workspace?.toplevels.values.some(t => Number(t.lastIpcObject?.fullscreen) >= 2) ||
        parts?.rootWindow?.hasFullscreen)
    readonly property bool needsSpace: dc.enabled === true && (held || shown) && !fullscreenHere
    Connections {
        target: Hyprland
        enabled: dock.dc.enabled === true
        function onRawEvent(event: HyprlandEvent): void {
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2",
                 "moveworkspace", "moveworkspacev2", "configreloaded"].includes(event.name))
                dock.outputChanged()
            if (["fullscreen","workspace","workspacev2","movewindow","movewindowv2","activespecial","closewindow","changefloatingmode","openwindow"].includes(event.name))
                settle.restart()
        }
    }
    // Wayland output geometry and Hyprland workspace migration settle separately.
    readonly property string geometryKey: [screen?.name, screen?.x, screen?.y,
        screen?.width, screen?.height, Quickshell.screens.length].join("/")
    onGeometryKeyChanged: outputChanged()
    function outputChanged() {
        if (!dc.enabled) return
        settle.restart()
        afterMigration.restart()
    }
    Timer {
        id: afterMigration
        interval: 950
        onTriggered: settle.restart()
    }
    Timer {
        id: settle
        interval: 100
        onTriggered: {
            Hyprland.refreshWorkspaces()
            Hyprland.refreshToplevels()
            Hyprland.refreshMonitors()
            if (dock.needsSpace) fit.restart()
        }
    }
    Timer {
        id: fit
        interval: 160
        onTriggered: {
            if (!dock.needsSpace || !dock.screen) return
            const floating = dock.workspace?.toplevels.values.some(t => t.lastIpcObject?.floating)
            if (!floating && !dock.monitor?.lastIpcObject?.specialWorkspace?.name) return
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/vela-fit-dock",
                dock.screen.name, dock.edge, String(dock.depth)])
        }
    }
    onNeedsSpaceChanged: if (needsSpace) fit.restart()
    onDepthChanged: if (needsSpace) fit.restart()
    Component.onCompleted: outputChanged()
    readonly property bool standalone: dc.hideTaskbar === true
    readonly property bool joined: dc.layout === "joined" && !besideTaskbar
    readonly property int depth: joined ? 68 : 76
    readonly property int seam: joined ? Math.round(parts?.rootWindow?.borderThickness ?? 12) : 0
    readonly property int sweep: joined ? Number(dc.curve ?? 30) : 0
    readonly property color baseTone: parts?.rootWindow?.surfaceColour ?? "#13151a"
    readonly property color panelColor: dc.background === false ? "transparent" : linked ? glassColor : Qt.rgba(baseTone.r,baseTone.g,baseTone.b,(Look.flat || (joined && dc.matchEdge !== false)) ? 1 : Number(dc.opacity ?? .85))
    readonly property bool launcherBlur: linked ? glassBlur : dc.launcherBlur === true && !Look.flat
    readonly property bool launcherOpen: !!(state?.launcher || parts?.panels?.launcher?.visible)
    readonly property bool dashboardOpen: !!(state?.dashboard || parts?.rootWindow?.shadowDashboard?.open)
    readonly property bool keepDashboard: dc.keepDashboard !== false
    readonly property bool blocked: !!((dashboardOpen && !keepDashboard) || state?.session || state?.liveWallpaper || state?.capture || fullscreenHere)
    function dismissPanels() {
        if (state) { state.launcher = false; state.dashboard = false }
        parts?.rootWindow?.shadowDashboard.close()
    }
    readonly property bool canLaunch: parts?.rootWindow?.contentItem.Config.launcher.enabled ?? true
    readonly property bool autoHide: dc.hover !== false
    property bool pinned: dc.pinnedStartup === true
    onCustomOutputChanged: pinned = dc.pinnedStartup === true
    readonly property bool startupPin: dc.pinnedStartup === true
    onStartupPinChanged: pinned = startupPin
    onAutoHideChanged: if (autoHide && visible) pinned = false
    property bool hovering: false
    readonly property bool held: !autoHide || pinned
    readonly property bool shown: !blocked && (held || hovering || launcherOpen || (dashboardOpen && keepDashboard))
    onBlockedChanged: if (blocked) hovering = false
    onEdgeChanged: { hovering = false; if (needsSpace) fit.restart() }
    readonly property int available: vert ? screen.height : screen.width
    readonly property int limit: Math.max(110, available - 2*Math.max(leftWing.extent,rightWing.extent) - sweep*2 - 48)
    readonly property var players: !visible || dc.media === false ? [] :
        Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld") && (p.isPlaying || (p.trackTitle && p.canTogglePlaying)))
    property var lastPlaying: null
    readonly property var playing: players.find(p => p.isPlaying) ?? null
    onPlayingChanged: if (playing) lastPlaying = playing
    readonly property var player: playing ?? (players.includes(lastPlaying) ? lastPlaying : players[0]) ?? null
    function appKey(name) {
        return String(name || "").toLowerCase().replace(/\.desktop$/, "").split(".").pop().replace(/[-_ ]browser$/, "").replace(/[^a-z0-9]/g, "")
    }
    function matches(p, key) {
        const k = appKey(key)
        return !!k && [p.desktopEntry, p.identity, p.dbusName.split(".")[3]].some(v => appKey(v) === k)
    }
    function forApp(app) {
        return players.find(p => p.isPlaying && matches(p, app.key)) ?? players.find(p => matches(p, app.key)) ?? null
    }
    function openPlayer(p, localOnly = false) {
        if (!p) return
        preview.dismiss()
        dismissPanels()
        if (p.canRaise && !localOnly) { p.raise(); return }
        // Chromium does not implement Raise. Prefer its media window across workspaces.
        const pid = Number(p.dbusName.match(/instance(\d+)$/)?.[1] || 0)
        const title = (p.trackTitle || "").toLowerCase()
        const clients = Services.Hypr.toplevels.values
        const candidates = clients.filter(c => c.wayland && (!localOnly || c.workspace?.monitor === monitor) && (matches(p,c.wayland.appId) || (pid && c.lastIpcObject?.pid === pid)))
        const sameProcess = candidates.filter(c => pid && c.lastIpcObject?.pid === pid)
        const group = sameProcess.length ? sameProcess : candidates
        const win = group.find(c => title && c.wayland.title.toLowerCase().includes(title)) ?? group[0]
        if (win) win.wayland.activate()
        else if (!localOnly && p.desktopEntry) DesktopEntries.heuristicLookup(p.desktopEntry)?.execute()
    }
    readonly property alias mediaItem: media
    readonly property alias popup: preview
    DockPreview { id: preview; dock: dock }
    onShownChanged: if (!shown) preview.dismiss()
    onPlayerChanged: if (preview.target === media) {
        if (player && !preview.engaged) preview.present(media, player.identity, 0, player)
        else if (!player) preview.dismiss()
    }
    readonly property var monitor: Services.Hypr.monitorFor(screen)
    readonly property string scope: dc.appScope || "workspace"
    readonly property var pins: dc.pinnedApps ?? []
    function pin(key,remove) {
        editDock([remove ? "dock-unpin" : "dock-pin",key])
    }
    function localWindows(app) {
        if (!monitor || !app) return []
        const key = (app.entry?.id || app.key).toLowerCase()
        return Services.Hypr.toplevels.values.filter(c => {
            if (!c.wayland?.appId || c.workspace?.monitor !== monitor) return false
            const id = c.wayland.appId
            return id === app.key || (DesktopEntries.heuristicLookup(id)?.id || id).toLowerCase() === key
        })
    }
    function chooseWindow(client) {
        if (!client?.wayland || !monitor || client.workspace?.monitor !== monitor) return
        const win = client.wayland
        preview.dismiss()
        dismissPanels()
        win.activate()
    }
    readonly property var items: {
        if (!visible) return []
        const apps = [], byKey = new Map()
        function add(key, win, savedKey) {
            const entry = DesktopEntries.heuristicLookup(key)
            if (!win && !entry) return
            const id = (entry?.id || key).toLowerCase()
            let app = byKey.get(id)
            if (!app) {
                app = {entry: entry, key: key, wins: [], pinKey: savedKey || (entry && pins.includes(entry.id) ? entry.id : "")}
                apps.push(app)
                byKey.set(id, app)
            }
            if (win) app.wins.push(win)
        }
        if (scope === "pins" || dc.showPins !== false)
            for (const key of pins) add(key,null,key)
        const active = monitor?.activeWorkspace?.id
        const clients = Services.Hypr.toplevels.values
        for (const win of ToplevelManager.toplevels.values) {
            if (!win.appId) continue
            if (scope === "workspace" || scope === "monitor") {
                const client = clients.find(c=>c.wayland === win)
                if (!client || !monitor) continue
                if (scope === "monitor" && client.workspace?.monitor !== monitor) continue
                if (scope === "workspace" && client.workspace?.id !== active && !(client.lastIpcObject?.pinned && client.workspace?.monitor === monitor)) continue
            }
            add(win.appId,win,"")
        }
        return scope === "pins" ? apps.filter(app=>app.pinKey) : apps
    }
    function iconPath(name) {
        if (!name) return ""
        const local = {discord:"/opt/Discord/discord.png",bambustudio:"/usr/share/icons/Papirus/48x48/apps/bambustudio.svg",solidcraft:"/usr/share/icons/hicolor/256x256/apps/solidcraft.png"}
        const file = local[name.toLowerCase().split(".").pop()]
        if (file) return "file://" + file
        if (name.startsWith("/")) return "file://" + name
        if (name.startsWith("file:")) return name
        return Quickshell.iconPath(name, true)
    }
    visible: dc.enabled === true && !fullscreenHere
    color: "transparent"
    anchors { bottom: edge === "bottom"; top: edge === "top"; left: edge === "left"; right: edge === "right" }
    implicitWidth: vert ? depth : (standalone ? screen.width : bar.width)
    implicitHeight: vert ? (standalone ? screen.height : bar.height) : depth
    // Auto-hide must meet the physical edge. Keep the reveal strip next to a shared taskbar.
    readonly property bool besideTaskbar: parts?.bar?.position === edge && !!parts?.bar?.shouldBeVisible
    exclusionMode: joined || (!held && !besideTaskbar) ? ExclusionMode.Ignore : held ? ExclusionMode.Auto : ExclusionMode.Normal
    WlrLayershell.layer: joined || !held ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "rice-dock"
    // The dock sits above the drawer layer. Leave the configured trigger open
    // even when the clock, tray or workspace group reaches the screen corner.
    readonly property var cornerPanel: parts?.rootWindow?.shadowHotCorner
    readonly property int cornerSize: standalone && cornerPanel?.visible && cornerPanel.corner.includes(edge) ? cornerPanel.trig : 0
    readonly property var dashboardPanel: parts?.rootWindow?.shadowDashboard
    readonly property bool reserveDashboard: !!(dashboardPanel?.edgeOn && dashboardPanel.pos === edge && !besideTaskbar && !blocked)
    readonly property bool sensorHovered: sensorHover.hovered || barHover.hovered
    readonly property bool merged: linked && joined && !!parts?.rootWindow
    readonly property bool paintFrame: merged && visible && shown && dc.background !== false
    readonly property rect middleBox: frameBox(bar, sweep, false)
    readonly property rect startBox: frameBox(leftWing, 20, true)
    readonly property rect endBox: frameBox(rightWing, 20, true)
    function frameBox(panel, inset, wing) {
        if (!paintFrame || !panel.visible) return Qt.rect(0,0,0,0)
        const x = edge === "right" ? screen.width - width : vert ? 0 : (screen.width-width)/2
        const y = edge === "bottom" ? screen.height - height : vert ? (screen.height-height)/2 : 0
        const lead = wing && panel.start ? 0 : inset
        const trim = wing ? inset : inset*2
        return Qt.rect(Math.round(x+panel.x+(vert ? 0 : lead)), Math.round(y+panel.y+(vert ? lead : 0)),
            panel.width-(vert ? 0 : trim), panel.height-(vert ? trim : 0))
    }
    BackgroundEffect.blurRegion: !merged && glassBlur && shown && dc.background !== false ? dockBlur : null
    function blurBounds(panel, inset) {
        const dx = vert ? 0 : inset, dy = vert ? inset : 0
        return panel.visible ? Qt.rect(Math.round(panel.x) + dx, Math.round(panel.y) + dy,
            Math.max(0, Math.round(panel.width) - 2*dx), Math.max(0, Math.round(panel.height) - 2*dy)) : Qt.rect(0,0,0,0)
    }
    Region {
        id: dockBlur
        readonly property rect box: dock.blurBounds(bar, dock.sweep)
        x: box.x; y: box.y; width: box.width; height: box.height
        Region {
            readonly property rect box: dock.blurBounds(leftWing, dock.joined ? 20 : 5)
            x: box.x; y: box.y; width: box.width; height: box.height
        }
        Region {
            readonly property rect box: dock.blurBounds(rightWing, dock.joined ? 20 : 5)
            x: box.x; y: box.y; width: box.width; height: box.height
        }
    }
    mask: Region {
        item: sensor
        // Pass the center of the physical edge through to the drawer window.
        Region {
            intersection: Intersection.Subtract
            width: dock.reserveDashboard ? Math.min(dock.width, dock.dashboardPanel.edgeItem.width) : 0
            height: dock.reserveDashboard ? Math.min(dock.height, dock.dashboardPanel.edgeItem.height) : 0
            x: dock.vert ? (dock.edge === "right" ? dock.width - width : 0) : (dock.width - width) / 2
            y: dock.vert ? (dock.height - height) / 2 : (dock.edge === "bottom" ? dock.height - height : 0)
        }
        Region { x: leftWing.x; y: leftWing.y; width: leftWing.visible ? leftWing.width : 0; height: leftWing.visible ? leftWing.height : 0 }
        Region { x: rightWing.x; y: rightWing.y; width: rightWing.visible ? rightWing.width : 0; height: rightWing.visible ? rightWing.height : 0 }
        Region {
            intersection: Intersection.Subtract
            width: dock.cornerSize
            height: dock.cornerSize
            x: dock.cornerPanel?.atRight ? dock.width - width : 0
            y: dock.cornerPanel?.atBottom ? dock.height - height : 0
        }
    }
    DockWing { id: leftWing; dock: dock; start: true }
    DockWing { id: rightWing; dock: dock; start: false }

    Item {
        id: sensor
        z: -1
        width: dock.blocked ? 0 : dock.vert ? (dock.shown ? parent.width : 4) : bar.width
        height: dock.blocked ? 0 : !dock.vert ? (dock.shown ? parent.height : 4) : bar.height
        x: !dock.vert ? bar.x : dock.edge === "right" ? parent.width - width : 0
        y: dock.vert ? bar.y : dock.edge === "bottom" ? parent.height - height : 0
        HoverHandler {
            id: sensorHover
            blocking: false
        }
    }
    readonly property bool pointerInside: sensorHovered || preview.engaged || preview.enteringPassword || leftWing.over || rightWing.over
    onPointerInsideChanged: {
        if (pointerInside && !blocked) {
            hide.stop()
            hovering = true
        } else hide.restart()
    }
    Timer { id: hide; interval: 320; onTriggered: if (!dock.pointerInside) dock.hovering = false }

    Rectangle {
        id: bar
        HoverHandler {
            id: barHover
            blocking: false
        }
        anchors.centerIn: parent
        readonly property var launcher: dock.parts?.panels?.launcher
        readonly property real naturalSpan: (dock.vert ? row.implicitHeight : row.implicitWidth) + 20
        readonly property real shoulderSpan: {
            if (!launcher?.curved || !dock.launcherOpen) return naturalSpan
            const target = Math.min(dock.limit, (dock.vert ? launcher.implicitHeight : launcher.implicitWidth) + 2 * launcher.flare + 44)
            return naturalSpan + Math.max(0, target - naturalSpan) * launcher.progress
        }
        width: dock.vert ? (dock.joined ? dock.depth : 60) : shoulderSpan + 2*dock.sweep
        height: dock.vert ? shoulderSpan + 2*dock.sweep : (dock.joined ? dock.depth : 60)
        radius: dock.joined ? 0 : 20
        color: dock.joined ? "transparent" : dock.panelColor
        border.width: dock.joined || dock.dc.background === false ? 0 : 1
        border.color: "#25ffffff"
        DockCurve {
            anchors.fill: parent
            visible: dock.joined && !dock.merged
            edge: dock.edge
            sweep: dock.sweep
            inset: dock.seam
            fill: dock.panelColor
        }
        visible: opacity > 0
        opacity: dock.shown ? 1 : 0
        enabled: dock.shown
        Behavior on opacity { enabled: !dock.blocked && !Look.lite; NumberAnimation { duration: 115 } }
        transform: Translate {
            x: dock.vert ? (dock.edge === "left" ? -1 : 1) * (1-bar.opacity) * 10 : 0
            y: dock.vert ? 0 : (dock.edge === "top" ? -1 : 1) * (1-bar.opacity) * 10
        }
        Grid {
            id: row
            anchors.centerIn: parent
            columns: dock.vert ? 1 : 9
            spacing: 8
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            DockButton {
                popup: preview
                visible: dock.canLaunch && dock.dc.appsButton !== false
                glyph: ""; hint: "Open launcher"
                onPressed: {
                    if (!dock.state) return
                    if (dock.parts?.rootWindow) dock.parts.rootWindow.shadowDashboard.close()
                    dock.state.launcher = !dock.state.launcher
                }
            }
            Rectangle { width: dock.vert ? 24 : 1; height: dock.vert ? 1 : 24; color: "#38ffffff"; visible: dock.canLaunch && dock.dc.appsButton !== false && dock.items.length > 0 }
            Flickable {
                id: strip
                visible: dock.items.length > 0
                readonly property int span: Math.min(dock.vert ? icons.implicitHeight : icons.implicitWidth, Math.max(44, dock.limit - 20 - (dock.canLaunch && dock.dc.appsButton !== false ? 55 : 0) - (media.visible ? (dock.vert ? media.height : media.width) + 17 : 0) - (mainStatus.visible ? mainStatus.span + 8 : 0) - (pin.visible ? 46 : 0)))
                width: dock.vert ? 44 : span
                height: dock.vert ? span : 44
                contentWidth: icons.implicitWidth
                contentHeight: icons.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                WheelHandler {
                    onWheel: e => {
                        const delta = (e.angleDelta.y || e.angleDelta.x) * .6
                        if (dock.vert) strip.contentY = Math.max(0,Math.min(strip.contentHeight-strip.height,strip.contentY-delta))
                        else strip.contentX = Math.max(0,Math.min(strip.contentWidth-strip.width,strip.contentX-delta))
                    }
                }
                Grid {
                    id: icons
                    columns: dock.vert ? 1 : Math.max(1,dock.items.length)
                    spacing: 3
                    Repeater {
                        model: dock.items
                        delegate: Rectangle {
                            id: tile
                            required property var modelData
                            readonly property var localClients: dock.localWindows(modelData)
                            readonly property var wins: localClients.map(c => c.wayland).filter(w => !!w)
                            readonly property int activeIndex: wins.findIndex(w => w.activated)
                            readonly property bool focused: activeIndex >= 0
                            readonly property string label: modelData.entry?.name || modelData.key.split(".").pop()
                            width: 44; height: 44; radius: 13
                            color: hit.containsMouse ? "#2affffff" : focused ? "#18ffffff" : "transparent"
                            readonly property var sourcePlayer: dock.forApp(modelData)
                            onSourcePlayerChanged: if (preview.target === tile && hit.containsMouse) preview.present(tile, label, wins.length, sourcePlayer)
                            Rectangle {
                                anchors.centerIn: parent
                                width: 32; height: 32; radius: 10
                                color: "#3e495c"
                                visible: ico.status !== Image.Ready
                                T { anchors.centerIn: parent; text: tile.label.slice(0,2).toUpperCase(); font.bold: true; font.pixelSize: 13 }
                            }
                            Image {
                                id: ico
                                anchors.centerIn: parent
                                width: 32; height: 32
                                fillMode: Image.PreserveAspectFit
                                sourceSize: Qt.size(64,64)
                                source: dock.iconPath(tile.modelData.entry?.icon || tile.modelData.key.toLowerCase())
                                scale: hit.pressed ? .92 : hit.containsMouse ? 1.08 : 1
                                Behavior on scale { enabled: !Look.lite; NumberAnimation { duration: 100 } }
                                layer.enabled: dock.dc.tint === true
                                layer.effect: MultiEffect { colorization: 1; colorizationColor: "#e4e4e7" }
                            }
                            Rectangle {
                                visible: tile.wins.length > 0
                                width: !dock.vert && tile.focused ? 13 : 4
                                height: dock.vert && tile.focused ? 13 : 4
                                x: dock.vert ? (dock.edge === "left" ? 0 : 40) : (44-width)/2
                                y: dock.vert ? (44-height)/2 : (dock.edge === "top" ? 0 : 40)
                                radius: 2; color: tile.focused ? Look.accent : "#9facb9"
                            }
                            MouseArea {
                                id: hit
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onEntered: preview.present(tile, tile.label, tile.wins.length, tile.localClients.length ? tile.sourcePlayer : null)
                                onExited: preview.release(tile)
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onClicked: e => {
                                    preview.dismiss()
                                    if (e.button === Qt.RightButton) {
                                        if (tile.modelData.entry) dock.pin(tile.modelData.pinKey || tile.modelData.entry.id,!!tile.modelData.pinKey)
                                        return
                                    }
                                    dock.dismissPanels()
                                    const entry = tile.modelData.entry
                                    const here = tile.localClients.filter(c => c.workspace?.id === dock.workspace?.id || c.lastIpcObject?.pinned)
                                    // Hover previews still offer every window on this monitor.
                                    const launchHere = entry && (tile.modelData.pinKey || dock.scope === "workspace")
                                    const choices = here.length || launchHere ? here : tile.localClients
                                    if (entry && (e.button === Qt.MiddleButton || !choices.length)) {
                                        entry.execute()
                                    } else if (choices.length) {
                                        const current = choices.findIndex(c => c.wayland?.activated)
                                        dock.chooseWindow(choices[(current + 1) % choices.length])
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Rectangle { width: dock.vert ? 24 : 1; height: dock.vert ? 1 : 24; color: "#38ffffff"; visible: media.visible }
            Grid {
                id: media
                HoverHandler {
                    onHoveredChanged: {
                        if (hovered && dock.player) preview.present(media, dock.player.identity, 0, dock.player)
                        else preview.release(media)
                    }
                }
                visible: dock.player !== null && dock.limit > 330
                spacing: 8
                columns: dock.vert ? 1 : 3
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter
                Item {
                    width: 34; height: 34
                    RoundImage { width: 34; height: 34; cornerRadius: 9; fallback: ""; source: dock.player?.trackArtUrl || "" }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dock.openPlayer(dock.player) }
                }
                Column {
                    visible: !dock.vert && dock.dc.nowText !== false && dock.limit > 600 && !!dock.player?.trackTitle
                    width: 122; spacing: 2
                    TapHandler { onTapped: dock.openPlayer(dock.player) }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    T { width: parent.width; elide: Text.ElideRight; font.pixelSize: 12; font.bold: true; text: dock.player?.trackTitle || "" }
                    T { width: parent.width; elide: Text.ElideRight; font.pixelSize: 11; color: "#bec2ce"; text: dock.player?.trackArtist || "" }
                }
                DockButton {
                    popup: preview
                    glyph: dock.player?.isPlaying ? "" : ""
                    hint: ""
                    enabled: !!dock.player?.canTogglePlaying
                    opacity: enabled ? 1 : 0.4
                    onPressed: dock.player?.togglePlaying()
                }
            }
            DockStatus {
                id: mainStatus
                dock: dock
                visible: !dock.standalone && span > 0
            }
            DockButton {
                popup: preview
                id: pin
                visible: dock.dc.pinButton !== false && dock.limit > 205
                glyph: ""; selected: dock.held
                hint: dock.held ? "Auto-hide dock" : "Keep dock visible"
                onPressed: {
                    const hideNext = dock.held
                    dock.pinned = false
                    dock.editDock(["dock","hover",hideNext ? "on" : "off"])
                }
            }
        }
    }
    SfxTap {}
}
