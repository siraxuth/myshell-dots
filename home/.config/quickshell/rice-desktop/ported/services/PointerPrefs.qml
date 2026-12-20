pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.ported.utils

Singleton {
    id: root

    property real mouseSensitivity: 0
    property string mouseError: ""
    property string mouseProcessError: ""
    property real submittedMouseSensitivity: 0
    property int cursorSize: 24
    property int persistedCursorSize: 24
    property string cursorError: ""
    property string cursorProcessError: ""
    property int submittedCursorSize: 24

    function setMouseSensitivity(value: real): void {
        const next = Math.max(-1, Math.min(1, value));
        if (!Number.isFinite(next))
            return;

        mouseSensitivity = next;
        mouseError = "";
        sensitivityTimer.restart();
        persistTimer.restart();
    }

    function applyMouseSensitivity(): void {
        if (sensitivityProc.running)
            return;
        submittedMouseSensitivity = mouseSensitivity;
        mouseProcessError = "";
        sensitivityProc.command = ["hyprctl", "keyword", "input:sensitivity", submittedMouseSensitivity.toFixed(2)];
        sensitivityProc.running = true;
    }

    function persist(): void {
        storage.setText(JSON.stringify({
            mouseSensitivity: root.mouseSensitivity
        }, null, 2));
    }

    function setCursorSize(size: int): void {
        const next = Math.max(16, Math.min(96, Math.round(size / 4) * 4));
        if (next === cursorSize)
            return;
        cursorSize = next;
        cursorError = "";
        cursorTimer.restart();
    }

    function applyCursorSize(): void {
        if (cursorProc.running)
            return;
        submittedCursorSize = cursorSize;
        cursorProcessError = "";
        cursorProc.command = ["sh", Quickshell.shellPath("ported/services/set-cursor-size.sh"), String(submittedCursorSize)];
        cursorProc.running = true;
    }

    FileView {
        id: storage
        path: `${Paths.config}/input-prefs.json`
        printErrors: false
        watchChanges: true

        onLoaded: {
            try {
                const data = JSON.parse(text());
                const value = Number(data.mouseSensitivity ?? 0);
                root.mouseSensitivity = Number.isFinite(value) ? Math.max(-1, Math.min(1, value)) : 0;
                sensitivityTimer.restart();
            } catch (error) {
                root.mouseSensitivity = 0;
            }
        }

        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                Qt.callLater(root.persist);
        }
    }

    FileView {
        path: `${Paths.home}/.config/rice/cursor.json`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const saved = JSON.parse(text());
            if (Number.isFinite(saved.size)) {
                root.persistedCursorSize = saved.size;
                if (!cursorProc.running && !cursorTimer.running)
                    root.cursorSize = root.persistedCursorSize;
            }
        }
    }

    Timer {
        id: persistTimer
        interval: 180
        onTriggered: root.persist()
    }

    Timer {
        id: sensitivityTimer
        interval: 180
        onTriggered: root.applyMouseSensitivity()
    }

    Timer {
        id: cursorTimer
        interval: 180
        onTriggered: root.applyCursorSize()
    }

    Process {
        id: sensitivityProc
        stderr: StdioCollector { onStreamFinished: root.mouseProcessError = text.trim() }
        onExited: (code, status) => {
            if (code !== 0)
                root.mouseError = root.mouseProcessError || `Could not apply mouse sensitivity (exit ${code})`;
            if (code === 0 && root.mouseSensitivity !== root.submittedMouseSensitivity)
                sensitivityTimer.restart();
        }
    }

    Process {
        id: cursorProc
        stderr: StdioCollector { onStreamFinished: root.cursorProcessError = text.trim() }
        onExited: (code, status) => {
            if (code !== 0) {
                root.cursorError = root.cursorProcessError || `Could not apply cursor size (exit ${code})`;
                root.cursorSize = root.persistedCursorSize;
            } else {
                root.cursorError = "";
                sensitivityTimer.restart();
            }
            if (code === 0 && root.cursorSize !== root.submittedCursorSize)
                cursorTimer.restart();
        }
    }
}
