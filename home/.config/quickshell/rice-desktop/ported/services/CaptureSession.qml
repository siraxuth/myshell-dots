pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.ported.components
import qs.ported.services
import qs.ported.utils

Singleton {
    id: root

    readonly property string helper: Quickshell.shellPath("ported/backend/capture-dashboard/dashboard.py")
    readonly property string nativeHelper: Quickshell.env("HOME") + "/.local/bin/shadow-capture"
    property bool cancelled: false
    function backend(path: string): var {
        return manifest.snapshotClean?.endsWith(".ppm") ? [nativeHelper] : ["/usr/bin/python3",helper];
    }
    property string manifestPath: ""
    property var manifest: ({})
    property var pendingRequest: ({})
    property bool preparing: false
    property bool dispatching: false
    property string targetScreenName: ""
    property string initialMode: "shot"

    function stateForScreen(name: string): var {
        if (name) {
            const screen = Quickshell.screens.find(item => item.name === name);
            if (screen)
                return ShellState.forScreen(screen);
            return null;
        }
        return ShellState.forActive();
    }

    function toggle(): void {
        if (preparing) { cancelled = true; return; }
        if (preparing || dispatching)
            return;

        const state = ShellState.forActive();
        if (!state)
            return;
        targetScreenName = state.modelData.name;
        if (state.capture)
            cancel();
        else
            prepare();
    }

    function prepare(): void {
        prepareForScreen(targetScreenName, "shot");
    }

    function prepareForScreen(name: string, mode: string): void {
        if (preparing || dispatching)
            return;
        const state = name ? stateForScreen(name) : ShellState.forActive();
        if (state)
            targetScreenName = state.modelData.name;
        if (!targetScreenName)
            return;
        initialMode = mode === "record" ? "record" : "shot";
        cancelled = false;
        preparing = true;
        prepareProcess.running = true;
    }

    function open(path: string): void {
        manifestPath = path;
        manifestFile.path = `file://${path}`;
    }

    function show(): void {
        const monitorName = targetScreenName || manifest.focusedMonitor;
        let state = stateForScreen(monitorName);
        if (!state)
            state = ShellState.forActive();
        if (!state) {
            discardSession();
            return;
        }

        targetScreenName = state.modelData.name;
        state.launcher = false;
        state.dashboard = false;
        state.liveWallpaper = false;
        state.session = false;
        state.sidebar = false;
        state.utilities = false;
        state.osd = false;
        state.capture = true;
    }

    function cancel(): void {
        if (preparing) cancelled = true;
        const state = stateForScreen(targetScreenName);
        if (state)
            state.capture = false;
        discardSession();
    }

    function discardSession(): void {
        const path = manifestPath;
        const cmd = backend(path);
        manifestPath = "";
        manifest = ({});
        targetScreenName = "";
        if (path)
            Quickshell.execDetached([...cmd, "cancel", path]);
    }

    function run(request: var): void {
        if (!manifestPath || dispatching)
            return;

        pendingRequest = request;
        dispatching = true;
        const state = stateForScreen(targetScreenName);
        if (state)
            state.capture = false;
        dispatchTimer.restart();
    }

    IpcHandler {
        target: "capture"
        function status(): string {
            const panel = ShellState.componentsForActive()?.panels?.capture;
            return JSON.stringify({preparing:root.preparing, active:!!panel?.shouldBeActive, visible:!!panel?.visible, opacity:panel?.opacity, monitors:root.manifest.monitors?.length ?? 0, windows:root.manifest.windows?.length ?? 0});
        }

        function open(path: string): void {
            root.open(path);
        }

        function close(): void {
            root.cancel();
        }
    }

    FileView {
        id: manifestFile

        printErrors: false
        watchChanges: false
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (root.targetScreenName && data.monitors?.some(monitor => monitor.name === root.targetScreenName))
                    data.focusedMonitor = root.targetScreenName;
                root.manifest = data;
                root.show();
            } catch (error) {
                console.warn("Unable to read capture session:", error);
                root.cancel();
            }
        }
        onLoadFailed: error => {
            console.warn("Unable to load capture session:", error);
            root.cancel();
        }
    }

    Process {
        id: prepareProcess

        command: [root.nativeHelper, "prepare"]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (!path) return;
                if (root.cancelled) {
                    Quickshell.execDetached([root.nativeHelper, "cancel", path]);
                    root.targetScreenName = "";
                } else root.open(path);
            }
        }
        onExited: (code, status) => {
            root.preparing = false;
            if (code !== 0) {
                root.targetScreenName = "";
                Quickshell.execDetached(["notify-send", "Capture unavailable", "Could not prepare a desktop snapshot."]);
            }
        }
    }

    Process {
        id: dispatchProcess

        command: [...root.backend(root.manifestPath), "dispatch", root.manifestPath, JSON.stringify(root.pendingRequest)]
        onExited: (code, status) => {
            const path = root.manifestPath;
            const cmd = root.backend(path);
            root.manifestPath = "";
            root.manifest = ({});
            root.dispatching = false;
            root.targetScreenName = "";
            if (code !== 0) {
                Quickshell.execDetached([...cmd, "cancel", path]);
                Quickshell.execDetached(["notify-send", "Capture failed", "The selected screen capture could not be completed."]);
            }
        }
    }

    Timer {
        id: dispatchTimer

        interval: root.pendingRequest.target === "region" || root.pendingRequest.mode === "record" ? 65 : 1
        onTriggered: dispatchProcess.running = true
    }
}
