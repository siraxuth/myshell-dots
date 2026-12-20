import QtQuick
import Quickshell
import Quickshell.Io
import "modules"
import "modules/drawers"
import "modules/background"
import "modules/areapicker"
import "services"

Scope {
    property bool launcherInterrupted: false
    required property ShellRoot host
    Binding { target: ShellState; property: "shellRoot"; value: host }
    GSFLoader {}
    Background {}
    Drawers {}
    AreaPicker {}
    IpcHandler {
        target: "importedUi"
        function dashboard(): void { const c = ShellState.componentsForActive(); if (c && c.rootWindow) { c.rootWindow.shadowDashboard.open = !c.rootWindow.shadowDashboard.open; } }
        function launcherArm(): void { launcherInterrupted = false; }
        function launcherInterrupt(): void { launcherInterrupted = true; }
        function launcherKey(): void { if (!launcherInterrupted) launcher(); launcherInterrupted = false; }
        function launcher(): void { const s = ShellState.forActive(); if (s) { s.liveWallpaper = false; s.capture = false; s.launcher = !s.launcher; } }
        function wallpaper(): void { const s = ShellState.forActive(); if (s) s.liveWallpaper = !s.liveWallpaper; }
        function capture(): void { CaptureSession.toggle(); }
        function status(): string {
            const c = ShellState.componentsForActive();
            return JSON.stringify({bar: c && c.bar ? c.bar.shouldBeVisible : null, surfaceAlpha: c && c.rootWindow ? c.rootWindow.surfaceColour.a : null, wallpaper: Wallpapers.actualCurrent, launcher: ShellState.forActive() ? ShellState.forActive().launcher : false, dashboard: c && c.rootWindow && c.rootWindow.shadowDashboard ? c.rootWindow.shadowDashboard.open : null});
        }
    }
}
