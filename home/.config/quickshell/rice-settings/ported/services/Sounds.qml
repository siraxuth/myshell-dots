pragma Singleton

import QtQuick
import QtMultimedia
import Quickshell
import Shadow.Config
import qs.ported.services

// Small sound API used by shell controls. Notification preferences live in a
// local JSON store instead of the v2.5 native config schema.
Singleton {
    id: root

    readonly property int invalidHandle: -1
    readonly property int chargeHandle: 1
    property bool enabled: true
    property real masterVolume: 0.75
    property bool chargePending: false
    property bool confirmPending: false
    property bool notificationPending: false

    function sourceFor(soundId: string): url {
        const path = String(soundId || "").trim();
        if (!path)
            return "";
        if (path.startsWith("file://"))
            return path;
        if (path.startsWith("/"))
            return `file://${path}`;
        return Qt.resolvedUrl(path.startsWith("assets/") ? `../${path}` : `../assets/${path}`);
    }

    SoundEffect {
        id: chargeLoop
        loops: SoundEffect.Infinite
        volume: 0.42
        onStatusChanged: if (status === SoundEffect.Ready && root.chargePending && !playing) play()
    }

    SoundEffect {
        id: confirmSound
        loops: 1
        volume: 0.58
        onStatusChanged: if (status === SoundEffect.Ready && root.confirmPending) {
            root.confirmPending = false;
            play();
        }
    }

    SoundEffect {
        id: notificationSound
        loops: 1
        onStatusChanged: if (status === SoundEffect.Ready && root.notificationPending) {
            root.notificationPending = false;
            if (root.enabled && NotificationSoundPrefs.loaded && NotificationSoundPrefs.enabled)
                play();
        }
    }

    function playNotification(): void {
        if (!enabled || !NotificationSoundPrefs.loaded || !NotificationSoundPrefs.enabled)
            return;
        notificationPending = true;
        notificationSound.source = sourceFor(`assets/sounds/notification-${NotificationSoundPrefs.soundId}.wav`);
        notificationSound.volume = Math.max(0, Math.min(1, NotificationSoundPrefs.volume));
        notificationSound.stop();
        if (notificationSound.status === SoundEffect.Ready) {
            notificationPending = false;
            notificationSound.play();
        }
    }

    function previewNotification(): void {
        playNotification();
    }

    function playUntilStopped(soundId: string, gain: real, _restart: bool): int {
        if (!enabled)
            return invalidHandle;
        chargePending = true;
        chargeLoop.source = sourceFor(soundId);
        chargeLoop.volume = Math.max(0, Math.min(1, gain * masterVolume));
        if (chargeLoop.status === SoundEffect.Ready && !chargeLoop.playing)
            chargeLoop.play();
        return chargeHandle;
    }

    function stopSfx(handle: int): void {
        if (handle === chargeHandle) {
            chargePending = false;
            chargeLoop.stop();
        }
    }

    function playSfx(soundId: string): int {
        if (!enabled)
            return invalidHandle;
        confirmPending = true;
        confirmSound.source = sourceFor(soundId);
        confirmSound.volume = Math.max(0, Math.min(1, 0.78 * masterVolume));
        confirmSound.stop();
        if (confirmSound.status === SoundEffect.Ready) {
            confirmPending = false;
            confirmSound.play();
        }
        return 2;
    }
}
