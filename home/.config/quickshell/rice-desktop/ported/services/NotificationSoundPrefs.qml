pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Shadow.Config
import qs.ported.utils

// Local persisted notification sound preferences, independent of Config schema.
Singleton {
    id: root

    property bool enabled: true
    property string soundId: "soft"
    property real volume: 0.75
    property bool loaded: false

    readonly property FileView file: FileView {
        path: `${Paths.config}/notification-sound.json`
        printErrors: false
        onLoaded: root.load(text())
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                root.loaded = true;
                Qt.callLater(root.save);
            } else {
                root.loaded = true;
                console.warn(`[NotificationSoundPrefs] Could not load preferences: ${FileViewError.toString(error)}`);
            }
        }
    }

    function load(raw) {
        root.loaded = false;
        if (raw && raw.trim().length) {
            try {
                const data = JSON.parse(raw);
                if (typeof data.enabled === "boolean") root.enabled = data.enabled;
                if (data.soundId === "soft" || data.soundId === "crisp") root.soundId = data.soundId;
                if (typeof data.volume === "number" && isFinite(data.volume))
                    root.volume = Math.max(0, Math.min(1, data.volume));
            } catch (e) {
                console.warn("[NotificationSoundPrefs] Invalid preference file:", e);
            }
        }
        root.loaded = true;
    }

    function save() {
        if (!loaded) return;
        file.setText(JSON.stringify({ enabled: enabled, soundId: soundId, volume: volume }, null, 2));
    }

    onEnabledChanged: save()
    onSoundIdChanged: save()
    onVolumeChanged: save()
}
