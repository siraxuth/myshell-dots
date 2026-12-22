import Quickshell
import Quickshell.Io
import QtQuick
import qs.ported.services

// Hot corner: touch the chosen screen corner and the panel slides out (Settings > Hot corners).
Item {
    id: hc
    property string screenName: ""
    property real edgeLeft: 12
    property real edgeRight: 12
    property real edgeTop: 12
    property real edgeBottom: 12
    property bool available: true
    property bool soundHovered: false
    onSoundHoveredChanged: {
        if (soundHovered) { leaveTimer.stop(); graceTimer.stop() }
        else if (open && !hover.hovered && !areaHover.hovered && !trigHover.hovered) leaveTimer.restart()
    }
    property real motionScale: 1
    readonly property rect joinedRect: visible && t > 0.005 ? Qt.rect(holder.x, holder.y, holder.width, holder.height) : Qt.rect(0, 0, 0, 0)
    readonly property rect hitRect: !visible ? Qt.rect(0, 0, 0, 0) : (open || t > 0.02) ? joinedRect : Qt.rect(trigger.x, trigger.y, trigger.width, trigger.height)
    property var cfg: ({ enabled: false })
    property var st: ({})
    property bool open: false
    property string cfgText: ""
    property string lastOpenCmd: ""
    property bool cmdSeen: false
    // after it closes while the pointer is still in the corner, wait until the pointer leaves the corner
    property bool armed: true
    property real t: 0

    readonly property real spd: cfg.speed ? cfg.speed : 1
    readonly property string corner: cfg.corner ? cfg.corner : "bottom-right"
    readonly property bool atBottom: corner.indexOf("bottom") === 0
    readonly property bool atRight: corner.indexOf("right") > 0
    readonly property int trig: cfg.trigger ? cfg.trigger : 4
    // Settings > Hot corners > Size: the whole panel (text, icons, spacing) is drawn bigger or smaller
    readonly property real sc: cfg.scale ? Math.max(0.75, Math.min(1.5, cfg.scale)) : 1
    readonly property real pw: panel.width * sc
    readonly property real contentHeight: panel.height * sc
    readonly property real ph: Math.min(panel.height * sc, Math.max(1, height - edgeTop - edgeBottom))

    // emphasized decelerate in, emphasized accelerate out (Material 3 motion)
    NumberAnimation {
        id: tAnim
        target: hc
        property: "t"
    }
    function animateTo(v) {
        tAnim.stop()
        tAnim.to = v
        tAnim.duration = (v > 0.5 ? 280 : 200) * Math.max(0, hc.motionScale) / hc.spd
        tAnim.easing.type = Easing.BezierSpline
        tAnim.easing.bezierCurve = v > 0.5 ? [0.05, 0.7, 0.1, 1.0, 1, 1] : [0.3, 0.0, 0.8, 0.15, 1, 1]
        tAnim.start()
    }

    function refresh() { if (open && visible && !stateProc.running) stateProc.running = true }
    function run(cmd, arg, closeFirst) {
        if (closeFirst) hc.open = false
        if (cmd === "capture-record") {
            CaptureSession.prepareForScreen(hc.screenName, "record")
            return
        }
        const s = Object.assign({}, hc.st)
        if (cmd === "close") {
            return
        } else if (cmd === "allapps") {
            const screen = Quickshell.screens.find(s => s.name === hc.screenName)
            const state = screen ? ShellState.forScreen(screen) : ShellState.forActive()
            if (state) state.launcher = true
        } else if (cmd === "settings") {
            Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-settings\""])
        } else if (cmd === "wallpaper") {
            Quickshell.execDetached(["bash", "-c", "sleep 0.25; \"$HOME/.local/bin/rice-wallpaper\""])
        } else if (cmd === "lock") {
            Quickshell.execDetached(["bash", "-c", "sleep 0.3; loginctl lock-session || hyprlock"])
        } else {
            // instant feedback, the real state follows a moment later
            if (cmd === "awake" || cmd === "wifi" || cmd === "bluetooth" || cmd === "dnd" || cmd === "gaming") s[cmd] = !s[cmd]
            if (cmd === "mic") s.mic_muted = !s.mic_muted
            if (cmd === "record" && arg === "stop") s.recording = false
            if (cmd === "wall") s.wall = arg
            if (cmd === "scheme") s.scheme = arg
            hc.st = s
            Quickshell.execDetached(["bash", "-c", "sleep \"$3\"; \"$HOME/.local/bin/rice-hotcorner\" \"$1\" \"$2\" \"$4\"", "_", cmd, arg, closeFirst ? "0.35" : "0", hc.screenName])
        }
        soon.restart()
        later.restart()
    }

    anchors.fill: parent
    visible: cfg.enabled === true && available
    Item {
        id: area
        x: holder.x; y: holder.y; width: holder.width; height: holder.height
        HoverHandler {
            id: areaHover
            enabled: hc.open
            onHoveredChanged: {
                if (hovered) { leaveTimer.stop(); graceTimer.stop() }
                else if (hc.open && !hover.hovered && !trigHover.hovered) leaveTimer.restart()
            }
        }
    }

    // ---- settings + "open now" requests
    Process {
        id: cfgProc
        command: ["bash", "-c", "cat \"$HOME/.config/rice/hotcorner.json\" 2>/dev/null || \"$HOME/.local/bin/rice-hotcorner\" config; echo; echo '@@'; cat \"$HOME/.cache/rice/hotcorner-open\" 2>/dev/null; echo '@@'; [ -e \"$HOME/.cache/rice/flat\" ] && echo flat"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.split("@@")
                const c = p[0].trim()
                // blur & transparency off (rice-effects: Lite or gaming mode): a solid panel
                const fl = p.length > 2 && p[2].trim() === "flat"
                if (c.length > 0 && c + fl !== hc.cfgText) {
                    try { const j = JSON.parse(c); if (fl) { j.transparency = false; j.blur = false } hc.cfg = j; hc.cfgText = c + fl } catch (e) { }
                }
                const o = p.length > 1 ? p[1].trim() : ""
                if (hc.cmdSeen && o.length > 0 && o !== hc.lastOpenCmd) targetProc.running = true
                hc.lastOpenCmd = o
                hc.cmdSeen = true
            }
        }
    }
    Connections {
        target: ConfigEvents
        function onChanged(file: string): void {
            if (["hotcorner.json", "flat", "hotcorner-open", "*"].includes(file)) refreshConfig.restart()
        }
    }
    Timer {
        id: refreshConfig
        interval: 45
        running: true
        onTriggered: { if (cfgProc.running) restart(); else cfgProc.running = true }
    }

    Process {
        id: targetProc
        command: [Quickshell.env("HOME") + "/.local/bin/shadow-notifications", "mouse"]
        stdout: StdioCollector { onStreamFinished: if (text.trim() === hc.screenName) hc.open = true }
    }

    // ---- live status while open
    Process {
        id: stateProc
        command: [Quickshell.env("HOME") + "/.local/bin/rice-hotcorner", "state", "panel"]
        stdout: StdioCollector { onStreamFinished: { try { hc.st = JSON.parse(text) } catch (e) { } } }
    }
    Timer { interval: 4000; running: hc.open && hc.visible; repeat: true; onTriggered: hc.refresh() }
    Timer { id: soon; interval: 450; onTriggered: hc.refresh() }
    Timer { id: later; interval: 1600; onTriggered: hc.refresh() }

    // ---- corner trigger
    Item {
        id: trigger
        width: hc.trig
        height: hc.trig
        x: hc.atRight ? parent.width - width : 0
        y: hc.atBottom ? parent.height - height : 0
        HoverHandler {
            id: trigHover
            onHoveredChanged: { if (hovered) { leaveTimer.stop(); graceTimer.stop() } else if (hc.open && !hover.hovered) leaveTimer.restart() }
        }
        MouseArea {
            id: triggerMouse
            anchors.fill: parent
            hoverEnabled: true
            onEntered: if (hc.armed && !hc.open) openTimer.restart()
            onExited: { openTimer.stop(); hc.armed = true }
            onClicked: { openTimer.stop(); hc.open = !hc.open }
        }
    }
    Timer { id: openTimer; interval: Math.max(1, hc.cfg.delay !== undefined ? hc.cfg.delay : 150); onTriggered: if (hc.visible && triggerMouse.containsMouse && hc.armed) hc.open = true }

    // ---- close when the pointer leaves
    Timer {
        id: leaveTimer
        interval: 380
        onTriggered: if (hc.cfg.close_on_leave !== false && !panel.pinned && !hover.hovered && !trigHover.hovered && !areaHover.hovered && !hc.soundHovered) shotCheck.running = true
    }
    // a screenshot (Print) is being taken while the panel is open: stay, so the panel can be in the picture
    Process {
        id: shotCheck
        command: ["bash", "-c", "[ -e \"$HOME/.cache/rice/shooting\" ] && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "1") { shotWait.restart(); return }
                if (!panel.pinned && !hover.hovered && !trigHover.hovered && !areaHover.hovered && !hc.soundHovered) hc.open = false
            }
        }
    }
    Timer { id: shotWait; interval: 400; onTriggered: if (hc.open && !hover.hovered && !trigHover.hovered && !areaHover.hovered && !hc.soundHovered) shotCheck.running = true }
    Timer {
        // opened but the pointer never came into the panel
        id: graceTimer
        interval: 1400
        onTriggered: if (hc.cfg.close_on_leave !== false && !panel.pinned && !hover.hovered && !trigHover.hovered && !areaHover.hovered && !hc.soundHovered) hc.open = false
    }
    onAvailableChanged: if (!available) open = false
    onVisibleChanged: if (!visible) open = false
    onCornerChanged: if (open) { tAnim.stop(); t = 1 }
    onOpenChanged: {
        animateTo(open ? 1 : 0)
        if (open) { refresh(); graceTimer.restart() }
        else { armed = !trigHover.hovered; panel.pinned = false; graceTimer.stop(); leaveTimer.stop(); shotWait.stop(); openTimer.stop() }
    }

    Item {
        id: holder
        width: hc.pw
        height: hc.ph
        // Keep layout fixed; the entire joined surface slides in from its side.
        x: (hc.atRight ? parent.width - hc.edgeRight - width : hc.edgeLeft)
           + (1 - hc.t) * (hc.atRight ? hc.pw + hc.edgeRight : -(hc.pw + hc.edgeLeft))
        y: hc.atBottom ? parent.height - hc.edgeBottom - height : hc.edgeTop
        visible: hc.t > 0.005

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) { leaveTimer.stop(); graceTimer.stop() }
                else if (hc.open) leaveTimer.restart()
            }
        }

        Flickable {
            anchors.fill: parent
            clip: true
            contentWidth: width
            contentHeight: panel.height * hc.sc
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height

            HotCornerPanel {
                id: panel
                width: Math.min(hc.cfg.width || 400, (hc.width - hc.edgeLeft - hc.edgeRight) / hc.sc)
                onPinnedChanged: if (!pinned && hc.open) graceTimer.restart()
                showBg: false
                cfg: hc.cfg
                st: hc.st
                open: hc.open
                // content stays pinned to the corner while the shape reveals it
                transformOrigin: Item.TopLeft
                scale: hc.sc
                x: 0
                y: 0
                onAct: function(cmd, arg, closeFirst) { hc.run(cmd, arg, closeFirst) }
                onLaunch: function(entry) { hc.open = false; entry.execute() }
            }
        }
    }

    SfxTap { visible: hc.open }
}
