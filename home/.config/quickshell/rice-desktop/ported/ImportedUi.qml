import QtQuick
import Quickshell
import Quickshell.Io
import "modules"
import "modules/drawers"
import "modules/background"
import "modules/areapicker"
import "modules/lock" as RiceLock
import "services"
import "modules/launcher/services" as LauncherServices

Scope {
    property bool launcherInterrupted: false
    required property ShellRoot host
    Binding { target: ShellState; property: "shellRoot"; value: host }
    RiceLock.Lock {}
    GSFLoader {}
    Background {}
    Drawers {}
    AreaPicker {}

    // SwayNC places new popups on the focused output.
    readonly property var frameWindow: ShellState.componentsForActive()?.rootWindow ?? null
    readonly property bool detached: frameWindow?.borderLayoutThickness === 0
    readonly property string frameColour: {
        if (!frameWindow) return ""
        const colour = frameWindow.surfaceColour
        const opacity = frameWindow.linked ? frameWindow.dockPanel.glassOpacity : 1
        return "#" + [colour.r, colour.g, colour.b, opacity].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("")
    }
    onFrameColourChanged: frameSync.restart()
    onDetachedChanged: frameSync.restart()
    onFrameWindowChanged: frameSync.restart()
    Process { id: frameWriter }
    Timer {
        id: frameSync
        interval: 60
        onTriggered: {
            if (!frameWindow) return;
            if (frameWriter.running) { restart(); return; }
            frameWriter.command = [Quickshell.env("HOME") + "/.local/bin/rice-notify", "frame", detached ? "off" : "on", frameColour];
            frameWriter.running = true;
        }
    }
    IpcHandler {
        target: "importedUi"
        function session(): void { const s = ShellState.forActive(); if (s) { s.osd = false; s.session = !s.session; } }
        function controlCenter(): void { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-dashboard", "open", "control"]); }
        function dashboard(): void { const c = ShellState.componentsForActive(); if (c && c.rootWindow) { c.rootWindow.shadowDashboard.open = !c.rootWindow.shadowDashboard.open; } }
        function launcherArm(): void { launcherInterrupted = false; }
        function launcherInterrupt(): void { launcherInterrupted = true; }
        function launcherKey(): void { if (!launcherInterrupted) launcher(); launcherInterrupted = false; }
        function launcher(): void { const s = ShellState.forActive(); if (s) { s.liveWallpaper = false; s.capture = false; s.launcher = !s.launcher; } }
        function wallpaper(): void {
            const s = ShellState.forActive();
            if (!s) return;
            const w = ShellState.componentsForActive()?.rootWindow;
            if (w) { w.shadowDashboard.close(); w.shadowHotCorner.open = false; }
            s.dashboard = false;
            s.launcher = false;
            s.liveWallpaper = !s.liveWallpaper;
        }
        function capture(): void { CaptureSession.toggle(); }
        function launcherActions(search: string): string { return JSON.stringify(LauncherServices.Actions.query(">" + search).map(a => ({name:a.name,command:a.command}))); }
        function taskbars(): string { return JSON.stringify(Screens.screens.map(s => { const c = ShellState.componentsFor(s); return {screen:s.name, position:c && c.bar ? c.bar.position : "missing"}; })); }
        function hotCorner(monitor: string, show: bool): void {
            for (const screen of Screens.screens) {
                const c = ShellState.componentsFor(screen);
                if (c && c.rootWindow && (!monitor || screen.name === monitor)) c.rootWindow.shadowHotCorner.open = show;
            }
        }
        function hotCornerState(): string {
            return JSON.stringify(Screens.screens.map(screen => {
                const c=ShellState.componentsFor(screen); const w=c ? c.rootWindow : null; const p=w ? w.shadowHotCorner : null;
                return {screen:screen.name, open:p ? p.open : false, corner:p ? p.corner : "", t:p ? p.t : 0,
                    bounds:p ? p.joinedRect : null, sound:c?.panels?.osdRect, soundHovered:c?.panels?.soundHovered, contentHeight:p ? p.contentHeight : 0, edges:p ? [p.edgeLeft,p.edgeRight,p.edgeTop,p.edgeBottom] : [], width:w ? w.width : 0, height:w ? w.height : 0, surface:w ? w.surfaceColour.toString() : ""};
            }));
        }
        function notificationTarget(monitor: string): void { NotificationPanelState.monitorName=monitor; for (const screen of Screens.screens) { const st=ShellState.forScreen(screen); st.session=false; st.osd=false; } }
        function notificationState(): string { return JSON.stringify({visible:NotificationPanelState.visible, target:NotificationPanelState.monitorName, screens:Screens.screens.map(s => {const c=ShellState.componentsFor(s);const st=ShellState.forScreen(s);return {screen:s.name,blur:c && c.rootWindow ? c.rootWindow.notificationBackdropActive : null,session:st.session};})}); }
        function status(): string {
            const c = ShellState.componentsForActive();
            return JSON.stringify({screen: c?.modelData.name, picker: ShellState.forActive()?.liveWallpaper, pickerHeight: c?.panels?.liveWallpaper?.height, tabs: c?.rootWindow?.shadowDashboard?.tabs, bar: c && c.bar ? c.bar.shouldBeVisible : null, surfaceAlpha: c && c.rootWindow ? c.rootWindow.surfaceColour.a : null, wallpaper: Wallpapers.actualCurrent, launcher: ShellState.forActive() ? ShellState.forActive().launcher : false, dashboard: c && c.rootWindow && c.rootWindow.shadowDashboard ? c.rootWindow.shadowDashboard.open : null});
        }
    }
}
