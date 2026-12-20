pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.ported.utils

Singleton {
    id: root

    property var controller
    function dockFor(output) {
        return controller?.dst?.dockDisplays?.[output] ?? controller?.dst?.dock ?? {}
    }
    function hidesBar(output) {
        const d = dockFor(output)
        return !!d.hideTaskbar && (!!controller?.dst?.dockDisplays?.[output] || !!d.enabled)
    }
    function editDisplay(output, action, key, value) {
        if (!controller || !output) return
        const data = JSON.parse(JSON.stringify(controller.dst))
        const profiles = data.dockDisplays ?? {}
        const args = ["dock-screen", output, action]
        if (action === "reset") {
            delete profiles[output]
        } else {
            const d = profiles[output] ?? Object.assign({}, data.dock, {hideTaskbar: hidesBar(output)})
            args.push(key)
            if (action === "mode") {
                d.enabled = key === "both" || key === "dock"
                d.hideTaskbar = key === "dock" || key === "none"
            } else if (action === "dock") {
                d[key] = value
                args.push(typeof value === "boolean" ? (value ? "on" : "off") : String(value))
            } else {
                const pins = (d.pinnedApps || []).filter(k => k !== key)
                if (action === "dock-pin") { pins.push(key); d.showPins = true }
                d.pinnedApps = pins
            }
            profiles[output] = d
        }
        data.dockDisplays = profiles
        controller.dst = data
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desktop-set"].concat(args))
        controller.status = "Applied"
    }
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
        error = "";
        storage.setText(JSON.stringify({ position: root.position, positions: root.positions }, null, 2));
    }

    property string error: ""
    function setAll(value: string): void {
        if (!["left", "right", "top", "bottom"].includes(value)) return;
        const updated = Object.assign({}, positions);
        for (const screen of Quickshell.screens) delete updated[screen.name];
        position = value;
        positions = updated;
        persist();
        positionUpdated("");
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

        onSaveFailed: failure => {
            root.error = "Could not save taskbar position · " + FileViewError.toString(failure);
            reload();
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                Qt.callLater(() => root.persist());
        }
    }
}
