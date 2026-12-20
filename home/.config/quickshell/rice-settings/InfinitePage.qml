import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: page
    property var ctl
    property var st: ({ on: false, active: false, loaded: false, zoom: 1, step: 0.12,
        min: 0.2, pan: 180, speed: 1, dir: 1, native_pan: false,
        touchpad: 1, touchspeed: 1, touchdir: 1, touchpad_pan: false,
        pinchzoom: 1, touchzoom: 1, touchpad_zoom: false })
    property string message: ""
    function refresh() { if (!reader.running) reader.running = true }
    function act(args) {
        if (action.running) return
        action.command = [Quickshell.env("HOME") + "/.local/bin/rice-infinite"].concat(args)
        action.running = true
    }
    Process {
        id: reader
        command: [Quickshell.env("HOME") + "/.local/bin/rice-infinite", "state"]
        stdout: StdioCollector { onStreamFinished: { try { page.st = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: action
        stdout: StdioCollector { onStreamFinished: { try { page.st = JSON.parse(text); page.message = "" } catch (e) {} } }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: page.refresh()
    }
    Component.onCompleted: refresh()
    Timer { interval: 1000; running: page.visible; repeat: true; onTriggered: page.refresh() }
    PageScroll {
        anchors.fill: parent
        SectionTitle { text: "Infinite Desktop"; sub: "An endless canvas for the windows of one workspace" }
        ToggleRow {
            label: "Infinite Desktop"
            desc: page.st.on ? "Enabled on workspace " + page.st.workspace + (page.st.active ? " (here)" : " — switch there to use the canvas") : "Open a regular workspace, then press Super + I or enable here"
            checked: page.st.on
            onToggled: value => page.act([value ? "on" : "off"])
        }
        SettingRow {
            label: "Zoom"
            desc: Math.round(page.st.zoom * 100) + "% — Ctrl + wheel to zoom around the pointer"
            reserved: 160
            Btn { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "Reset to 100%"; onClicked: page.act(["reset"]) }
        }
        SliderRow { label: "Zoom step"; desc: "How far one wheel step zooms"; from: 0.05; to: 0.4; step: 0.01; decimals: 2; value: page.st.step; onCommitted: v => page.act(["set", "step", String(v)]) }
        SliderRow { label: "Minimum zoom"; desc: "How far you can zoom out"; from: 0.1; to: 0.9; step: 0.05; decimals: 2; value: page.st.min; onCommitted: v => page.act(["set", "min", String(v)]) }
        SliderRow { label: "Keyboard move step"; desc: "Super + Alt + arrows"; from: 32; to: 600; step: 8; value: page.st.pan; unit: " px"; onCommitted: v => page.act(["set", "pan", String(v)]) }
        SliderRow { label: "Mouse pan speed"; desc: "Hold Super + Alt and move the pointer; at the screen edge it keeps moving"; from: 0.5; to: 3; step: 0.1; decimals: 1; value: page.st.speed; onCommitted: v => page.act(["set", "speed", String(v)]) }
        ToggleRow { label: "Reverse mouse pan"; desc: "Move against the pointer instead of following it"; checked: page.st.dir === 2; onToggled: v => page.act(["set", "dir", v ? "2" : "1"]) }
        SectionTitle { text: "Touchpad"; sub: "Four fingers pan or pinch to zoom while Infinite Desktop is active" }
        ToggleRow { label: "Four-finger drag"; desc: "Active only on the canvas workspace. Three-finger workspace swipes stay as before."; checked: page.st.touchpad === 1; onToggled: v => page.act(["set", "touchpad", v ? "1" : "0"]) }
        SliderRow { label: "Touchpad pan speed"; desc: "How far the canvas follows your fingers"; from: 0.25; to: 4; step: 0.05; decimals: 2; value: page.st.touchspeed; onCommitted: v => page.act(["set", "touchspeed", String(v)]) }
        ToggleRow { label: "Reverse touchpad pan"; desc: "Off: the canvas follows your fingers"; checked: page.st.touchdir === 2; onToggled: v => page.act(["set", "touchdir", v ? "2" : "1"]) }
        ToggleRow { label: "Four-finger pinch zoom"; desc: "Pinch in to zoom out; spread fingers to zoom in"; checked: page.st.pinchzoom === 1; onToggled: v => page.act(["set", "pinchzoom", v ? "1" : "0"]) }
        SliderRow { label: "Pinch zoom speed"; desc: "How quickly the canvas zoom follows the pinch"; from: 0.25; to: 3; step: 0.05; decimals: 2; value: page.st.touchzoom; onCommitted: v => page.act(["set", "touchzoom", String(v)]) }
        SectionTitle { text: "Controls"; sub: "Super + I: enter / leave · Super + F: full screen, as before" }
        T {
            width: parent.width; wrapMode: Text.WordWrap
            text: "Four-finger touchpad drag: pan in any direction\nFour-finger pinch: zoom in and out live\nCtrl + wheel: zoom\nSuper + wheel: move vertically\nSuper + Shift + wheel: move horizontally\nSuper + Alt + arrows: move the canvas\nSuper + Ctrl + arrows: center the nearest window\nSuper + Alt + 0: reset zoom\nHold Super + Alt and move the mouse: pan"
            font.pixelSize: 14; color: "#b8b8c0"
        }
        T {
            width: parent.width; wrapMode: Text.WordWrap
            text: page.message || (!page.st.loaded ? "The Hyprland module is not loaded. Run the installer to activate it." : (!page.st.native_pan ? "Native mouse panning is unavailable in this Hyprland build. Keyboard and wheel controls remain available." : "Native mouse panning is ready."))
            color: page.message || !page.st.loaded ? "#ffb4ab" : "#9ec9bd"
        }
    }
}
