import QtQuick
import Quickshell
import Quickshell.Io
import Shadow
import qs.ported.components.misc
import qs.ported.services

Scope {
    id: root

    property bool launcherInterrupted
    property var pendingLiveWallpaperState: null
    readonly property bool hasFullscreen: Hypr.focusedWorkspace?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) ?? false

    Timer {
        id: openLiveWallpaperTimer
        interval: 80
        onTriggered: {
            const state = root.pendingLiveWallpaperState;
            root.pendingLiveWallpaperState = null;
            if (state && !root.hasFullscreen && ShellState.forActive() === state)
                state.liveWallpaper = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "nexus"
        description: "Open Vela Settings"
        onPressed: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/shadow-settings"])
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "showall"
        description: "Toggle launcher, dashboard and osd"
        onPressed: {
            if (root.hasFullscreen)
                return;
            const v = ShellState.forActive();
            v.launcher = v.dashboard = v.osd = v.utilities = !(v.launcher || v.dashboard || v.osd || v.utilities);
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "capture"
        description: "Open screenshot and recording controls"
        onPressed: CaptureSession.toggle()
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "liveWallpaper"
        description: "Toggle live wallpaper picker"
        onPressed: {
            if (root.hasFullscreen)
                return;

            const state = ShellState.forActive();
            if (!state)
                return;

            if (state.liveWallpaper || root.pendingLiveWallpaperState === state) {
                openLiveWallpaperTimer.stop();
                root.pendingLiveWallpaperState = null;
                state.liveWallpaper = false;
                return;
            }

            state.launcher = false;
            state.dashboard = false;
            state.session = false;
            state.sidebar = false;
            state.utilities = false;
            state.osd = false;
            ShellState.componentsForActive()?.panels?.popouts?.close();

            state.liveWallpaper = false;
            root.pendingLiveWallpaperState = state;
            openLiveWallpaperTimer.restart();
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "widgetEditor"
        description: "Open desktop widget canvas"
        onPressed: {
            if (root.hasFullscreen)
                return;

            const state = ShellState.forActive();
            const screen = state?.modelData;
            if (!screen)
                return;

            openLiveWallpaperTimer.stop();
            root.pendingLiveWallpaperState = null;
            state.launcher = false;
            state.dashboard = false;
            state.liveWallpaper = false;
            state.session = false;
            state.sidebar = false;
            state.utilities = false;
            state.osd = false;
            ShellState.componentsForActive()?.panels?.popouts?.close();
            WidgetEditorController.open(screen.name, "");
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "dashboard"
        description: "Toggle dashboard"
        onPressed: {
            if (root.hasFullscreen)
                return;
            const screenState = ShellState.forActive();
            screenState.dashboard = !screenState.dashboard;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "session"
        description: "Toggle session menu"
        onPressed: {
            if (root.hasFullscreen)
                return;
            const screenState = ShellState.forActive();
            screenState.session = !screenState.session;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "launcher"
        description: "Toggle launcher"
        onPressed: root.launcherInterrupted = false
        onReleased: {
            if (!root.launcherInterrupted && !root.hasFullscreen) {
                const screenState = ShellState.forActive();
                if (screenState && !screenState.launcher)
                    screenState.liveWallpaper = false;
                if (screenState)
                    screenState.launcher = !screenState.launcher;
            }
            root.launcherInterrupted = false;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "launcherInterrupt"
        description: "Interrupt launcher keybind"
        onPressed: root.launcherInterrupted = true
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "sidebar"
        description: "Toggle sidebar"
        onPressed: {
            if (root.hasFullscreen)
                return;
            const screenState = ShellState.forActive();
            screenState.sidebar = !screenState.sidebar;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "utilities"
        description: "Toggle utilities"
        onPressed: {
            if (root.hasFullscreen)
                return;
            const screenState = ShellState.forActive();
            screenState.utilities = !screenState.utilities;
        }
    }

    IpcHandler {
        function toggle(drawer: string): void {
            if (list().split("\n").includes(drawer)) {
                if (root.hasFullscreen && ["launcher", "session", "dashboard"].includes(drawer))
                    return;
                const screenState = ShellState.forActive();
                screenState[drawer] = !screenState[drawer];
            } else {
                console.warn(lc, `Drawer "${drawer}" does not exist`);
            }
        }

        function list(): string {
            const screenState = ShellState.forActive();
            return Object.keys(screenState).filter(k => typeof screenState[k] === "boolean").join("\n");
        }

        function isOpen(drawer: string): string {
            const screenState = ShellState.forActive();
            if (typeof screenState[drawer] !== "boolean")
                return "unknown";
            return screenState[drawer] ? "1" : "0";
        }

        target: "drawers"
    }

    IpcHandler {
        function open(): void {
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/shadow-settings"]);
        }

        target: "nexus"
    }

    IpcHandler {
        function info(title: string, message: string, icon: string): void {
            Toaster.toast(title, message, icon, Toast.Info);
        }

        function success(title: string, message: string, icon: string): void {
            Toaster.toast(title, message, icon, Toast.Success);
        }

        function warn(title: string, message: string, icon: string): void {
            Toaster.toast(title, message, icon, Toast.Warning);
        }

        function error(title: string, message: string, icon: string): void {
            Toaster.toast(title, message, icon, Toast.Error);
        }

        target: "toaster"
    }

    LoggingCategory {
        id: lc

        name: "shadow.qml.shortcuts"
        defaultLogLevel: LoggingCategory.Info
    }
}
