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
    property string manifestPath: ""
    property var manifest: ({})
    property var pendingRequest: ({})
    property bool preparing: false
    property bool dispatching: false
    property string targetScreenName: ""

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
        if (preparing || dispatching)
            return;
        const state = ShellState.forActive();
        if (state)
            targetScreenName = state.modelData.name;
        if (!targetScreenName)
            return;
        preparing = true;
        prepareProcess.running = true;
    }

    function open(path: string): void {
        manifestPath = path;
        manifestFile.path = `file://${path}`;
    }

    function show(): void {
        const monitorName = manifest.focusedMonitor ?? targetScreenName;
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
        const state = stateForScreen(targetScreenName);
        if (state)
            state.capture = false;
        discardSession();
    }

    function discardSession(): void {
        const path = manifestPath;
        manifestPath = "";
        manifest = ({});
        targetScreenName = "";
        if (path)
            Quickshell.execDetached(["/usr/bin/python3", helper, "cancel", path]);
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
                root.manifest = JSON.parse(text());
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

        command: ["/usr/bin/python3", root.helper, "prepare"]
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

        command: ["/usr/bin/python3", root.helper, "dispatch", root.manifestPath, JSON.stringify(root.pendingRequest)]
        onExited: (code, status) => {
            const path = root.manifestPath;
            root.manifestPath = "";
            root.manifest = ({});
            root.dispatching = false;
            root.targetScreenName = "";
            if (code !== 0) {
                Quickshell.execDetached(["/usr/bin/python3", root.helper, "cancel", path]);
                Quickshell.execDetached(["notify-send", "Capture failed", "The selected screen capture could not be completed."]);
            }
        }
    }

    Timer {
        id: dispatchTimer

        interval: 120
        onTriggered: dispatchProcess.running = true
    }
}
