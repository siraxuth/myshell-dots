pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Shadow.Services
import qs.ported.services as ShellServices
import qs.ported.components.misc

Scope {
    id: root
    property alias lock: sessionLock
    property bool bootLockPending: false
    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/rice-lock-" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")

    WlSessionLock {
        id: sessionLock
        signal authenticatedUnlock
        property bool powerMenuRequested: false
        property bool startupLock: false
        onLockStateChanged: {
            if (locked) { powerMenuRequested = false; return; }
            startupLock = false;
            if (powerMenuRequested) {
                powerMenuRequested = false;
                Qt.callLater(() => {
                    const state = ShellServices.ShellState.forActive();
                    if (state && !sessionLock.locked) state.session = true;
                });
            }
        }

        onSecureStateChanged: {
            // A restart cannot mark an unsuccessful lock as completed.
            if (secure && root.bootLockPending) {
                root.bootLockPending = false;
                bootLockMark.running = true;
            }
        }

        LockSurface {
            lock: sessionLock
            pam: authenticator
        }
    }

    Process {
        id: bootLockCheck
        running: Quickshell.env("SHADOW_BOOT_LOCK") !== "0"
        command: ["sh", "-c", "test -f \"$1\" || printf lock", "rice-lock", root.marker]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "lock") {
                    root.bootLockPending = true;
                    sessionLock.startupLock = true;
                    sessionLock.locked = true;
                }
            }
        }
    }
    Process {
        id: bootLockMark
        command: ["sh", "-c", "umask 077; : > \"$1\"", "rice-lock", root.marker]
    }

    Pam {
        id: authenticator
        lock: sessionLock
        requirePassword: sessionLock.startupLock
        onAuthenticated: sessionLock.authenticatedUnlock()
    }

    Connections {
        target: SessionManager
        function onLockRequested(): void { sessionLock.locked = true; }
        function onAboutToSleep(): void { sessionLock.locked = true; }
    }

    CustomShortcut {
        name: "lock"
        description: "Lock the current session"
        onPressed: sessionLock.locked = true
    }

    IpcHandler {
        target: "lock"
        function lock(): void { sessionLock.locked = true; }
        function isLocked(): bool { return sessionLock.locked; }
        function isSecure(): bool { return sessionLock.secure; }
    }
}
