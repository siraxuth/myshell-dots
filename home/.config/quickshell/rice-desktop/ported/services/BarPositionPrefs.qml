pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.ported.utils

Singleton {
    id: root

    property string position: "left"
    property var positions: ({})

    signal positionUpdated(screenName: string)

    function resolvedPosition(value: var): string {
        const allowed = ["left", "right", "top", "bottom", "top left", "top center", "top right", "center left", "center", "center right", "bottom left", "bottom center", "bottom right"];
        const normalized = String(value ?? "left").trim().toLowerCase().replace(/[-_]+/g, " ").replace(/\s+/g, " ");
        return allowed.includes(normalized) ? normalized : "left";
    }

    function positionFor(screenName: string): string {
        return screenName && root.positions[screenName]
            ? root.positions[screenName]
            : root.position;
    }

    function hasOverride(screenName: string): bool {
        return !!screenName && Object.prototype.hasOwnProperty.call(root.positions, screenName);
    }

    function persist(): void {
        storage.setText(JSON.stringify({ position: root.position, positions: root.positions }, null, 2));
    }

    function setPosition(value: string, screenName: string): void {
        const next = root.resolvedPosition(value);
        if (!screenName) {
            if (root.position === next)
                return;
            root.position = next;
        } else {
            if (root.hasOverride(screenName) && root.positions[screenName] === next)
                return;
            const updated = Object.assign({}, root.positions);
            updated[screenName] = next;
            root.positions = updated;
        }
        persist();
        positionUpdated(screenName);
    }

    function clearOverride(screenName: string): void {
        if (!root.hasOverride(screenName))
            return;
        const updated = Object.assign({}, root.positions);
        delete updated[screenName];
        root.positions = updated;
        persist();
        positionUpdated(screenName);
    }

    FileView {
        id: storage

        path: `${Paths.config}/bar-position.json`
        watchChanges: true
        onFileChanged: reload()
        printErrors: false

        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                root.position = root.resolvedPosition(parsed?.position);
                const positions = {};
                for (const name of Object.keys(parsed?.positions ?? {})) {
                    if (name.trim())
                        positions[name] = root.resolvedPosition(parsed.positions[name]);
                }
                root.positions = positions;
            } catch (e) {
                root.position = "left";
                root.positions = {};
            }
        }

        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                Qt.callLater(() => root.persist());
        }
    }
}
