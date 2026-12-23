//@ pragma Env QML_IMPORT_PATH=@VELA_HOME@/.local/share/shadow-shell/native/qml
import Quickshell
import Quickshell.Io
import "ported" as Ported
import QtQuick
import Quickshell.Services.UPower as Power

ShellRoot {
    id: root
    // Routine reloads are silent; reload failures retain Quickshell's error popup.
    Connections {
        target: Quickshell
        function onReloadCompleted(): void { Quickshell.inhibitReloadPopup(); }
    }
    function dockFor(output) {
        return cfg.dockDisplays?.[output] ?? cfg.dock ?? {}
    }
    property var cfg: ({ widgets: {}, clock: {}, dock: {}, lock: {} })
    property string cfgText: ""
    property string wallpaper: ""
    property bool locked: false
    readonly property string home: Quickshell.env("HOME")
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property int sw: scr ? scr.width : 1920
    readonly property int sh: scr ? scr.height : 1080
    readonly property var clocks: Quickshell.screens.map(s => (cfg.shareWidgets === false ? cfg.widgetDisplays?.[s.name] : cfg)?.clock).filter(c => c?.enabled)

    Process {
        id: cfgProc
        // desktop.json, then "@@flat" while rice-effects has blur and transparency off
        command: ["bash", "-c", "cat \"$HOME/.config/rice/desktop.json\" 2>/dev/null; [ -e \"$HOME/.cache/rice/flat\" ] && printf '@@flat'; [ -e \"$HOME/.cache/rice/lite\" ] && printf '@@lite'; printf '@@accent'; sed -n 's/^@define-color accent *\\(#[0-9a-fA-F]\\{6\\}\\).*/\\1/p' \"$HOME/.config/waybar/colors.css\" 2>/dev/null | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const fl = text.indexOf("@@flat") >= 0
                if (fl !== Look.flat) Look.flat = fl
                const lt = text.indexOf("@@lite") >= 0
                if (lt !== Look.lite) Look.lite = lt
                const ai = text.indexOf("@@accent")
                if (ai >= 0) {
                    const ac = text.substring(ai + 8).trim()
                    if (/^#[0-9a-fA-F]{6}$/.test(ac) && Look.accent.toString() !== ac.toLowerCase()) Look.accent = ac
                }
                const t = (ai >= 0 ? text.substring(0, ai) : text).replace("@@flat", "").replace("@@lite", "")
                if (t.trim().length === 0 || t === root.cfgText) return
                try {
                    const j = JSON.parse(t)
                    root.cfgText = t
                    root.cfg = j
                    Look.blur = j.widgetBlur !== false
                    Look.theme = j.widgetTheme === "google" || j.widgetTheme === "outline" ? j.widgetTheme : "shadow"
                    Look.adapt = j.widgetAdapt !== false
                } catch (e) { }
            }
        }
    }
    Connections {
        target: ConfigEvents
        function onChanged(file: string): void {
            if (["desktop.json", "flat", "lite", "colors.css", "*"].includes(file)) refreshConfig.restart()
        }
    }
    Timer {
        id: refreshConfig
        interval: 45
        running: true
        onTriggered: { if (cfgProc.running) restart(); else cfgProc.running = true }
    }

    Process {
        id: wpProc
        command: [home + "/.local/bin/shadow-wallpaper", "get"]
        stdout: StdioCollector { onStreamFinished: root.wallpaper = text.trim() }
    }
    Timer {
        interval: Power.UPower.onBattery ? 30000 : 10000
        running: Look.adapt || root.clocks.some(c => c.placement !== "draggable")
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!wpProc.running) wpProc.running = true }
    }

    Process {
        id: lockProc
        command: ["bash", "-c", "pgrep -x hyprlock >/dev/null && echo 1 || echo 0"]
        stdout: StdioCollector { onStreamFinished: root.locked = text.trim() === "1" }
    }
    Timer {
        interval: 2000
        running: root.clocks.some(c => c.onlyLocked)
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!lockProc.running) lockProc.running = true }
    }

    // reads how bright the wallpaper is in each part of the screen, so every widget can pick dark or light text
    WallLum { path: root.wallpaper; sw: root.sw; sh: root.sh }

    Variants {
        model: Quickshell.screens
        WidgetDesktop { host: root }
    }

    // ---- dashboard (middle of the bar edge, SUPER + W for wallpapers)

    InstagramAlerts {}
    Ported.ImportedUi { host: root }
    IdlePolicy {}
    PowerEfficiency {}
    PowerProfileSync {}
    WifiMenu { }
    BluetoothMenu { }

    function dockPanelFor(name) {
        for (const panel of docks.instances)
            if (panel.modelData?.name === name) return panel
        return null
    }
    Variants {
        id: docks
        model: Quickshell.screens
        Dock {
            required property ShellScreen modelData
            screen: modelData
            sharedStyle: root.cfg.dock ?? ({})
            dc: root.dockFor(modelData.name)
            customOutput: root.cfg.dockDisplays?.[modelData.name] ? modelData.name : ""
        }
    }


}
