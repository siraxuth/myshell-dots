import QtQuick
import QtMultimedia
import Quickshell.Services.UPower
import Shadow.Config
import qs.ported.components.images
import qs.ported.services

Item {
    id: root

    required property string source

    readonly property bool videoActive: Wallpapers.isVideoPath(source)
    property bool playbackError: false
    readonly property bool batteryLimited: Wallpapers.batteryLimitEnabled
        && UPower.displayDevice?.isPresent
        && UPower.displayDevice?.isLaptopBattery
        && UPower.displayDevice?.state === UPowerDeviceState.Discharging
        && UPower.displayDevice?.percentage * 100 <= Wallpapers.batteryLimit
    readonly property bool shouldPause: !Wallpapers.showPreview && Wallpapers.behaviorEnabled && (
        (Wallpapers.pauseOnGameMode && GameMode.enabled)
        || (Wallpapers.pauseOnFullscreen && (Hypr.activeToplevel?.lastIpcObject?.fullscreen ?? 0) > 0)
        || batteryLimited
    )

    visible: videoActive

    function syncPlayback(): void {
        if (playbackError)
            return;
        if (!videoActive || !player.source) {
            player.stop();
            return;
        }
        if (shouldPause) {
            if (player.playbackState === MediaPlayer.PlayingState)
                player.pause();
        } else if (player.playbackState !== MediaPlayer.PlayingState) {
            player.play();
        }
    }

    onSourceChanged: {
        playbackError = false;
        Qt.callLater(syncPlayback);
    }
    onShouldPauseChanged: syncPlayback()
    Component.onCompleted: syncPlayback()

    CachingImage {
        id: thumbnail
        anchors.fill: parent
        path: root.videoActive ? Wallpapers.thumbPath(root.source) : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        visible: !!path && player.playbackState !== MediaPlayer.PlayingState
    }

    MediaPlayer {
        id: player
        source: root.videoActive ? "file://" + Wallpapers.playbackPath(root.source) : ""
        videoOutput: output
        audioOutput: null
        loops: MediaPlayer.Infinite

        onSourceChanged: {
            root.playbackError = false;
            Qt.callLater(root.syncPlayback);
        }
        onMediaStatusChanged: root.syncPlayback()
        onPlaybackStateChanged: root.syncPlayback()
        onErrorOccurred: (error, errorString) => {
            root.playbackError = true;
            console.warn("Live wallpaper playback failed:", errorString);
        }
    }

    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        opacity: player.playbackState === MediaPlayer.PlayingState ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Wallpapers.animsEnabled ? Math.max(1, Math.min(2000, Wallpapers.animationDuration || 500)) : 1
                easing.type: Easing.InOutCubic
            }
        }
    }
}
