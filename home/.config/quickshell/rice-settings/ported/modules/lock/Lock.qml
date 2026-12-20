pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.ported.components.misc

Scope {
    property alias lock: lock

    WlSessionLock {
        id: lock

        signal unlock

        LockSurface {
            lock: lock
            pam: pam
        }
    }

    // Boot lock: with SDDM autologin there is no greeter, so the first shell start of a
    // boot locks the session once (needs SHADOW_BOOT_LOCK=1 from the Hyprland exec-once).
    // A marker in XDG_RUNTIME_DIR (tmpfs, wiped every boot) stops shell restarts from re-locking.
    Timer {
        interval: 1200
        running: Quickshell.env("SHADOW_BOOT_LOCK") === "1"
        onTriggered: bootLockCheck.running = true
    }

    Process {
        id: bootLockCheck

        command: ["sh", "-c", "m=\"${XDG_RUNTIME_DIR:-/tmp}/shadow-boot-lock-done\"; [ -e \"$m\" ] && exit 0; : > \"$m\" && echo lock"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "lock")
                    lock.locked = true;
            }
        }
    }

    Pam {
        id: pam

        lock: lock
    }

    Loader {
        asynchronous: true
        active: true
        onLoaded: active = false

        // Force a load of a screencopy so the one in the lock works
        // My guess is the ICC backend loads async on first request, which if the lock is
        // the first request it fails to capture (because it's async and the compositor
        // refuses capture when locked)
        sourceComponent: ScreencopyView {
            captureSource: Quickshell.screens[0]
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "lock"
        description: "Lock the current session"
        onPressed: lock.locked = true
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "unlock"
        description: "Unlock the current session"
        onPressed: lock.unlock()
    }

    IpcHandler {
        function lock(): void {
            lock.locked = true;
        }

        function unlock(): void {
            lock.unlock();
        }

        function isLocked(): bool {
            return lock.locked;
        }

        target: "lock"
    }
}
