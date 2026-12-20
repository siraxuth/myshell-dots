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
    property bool frameReady: false
    // Resolve once for this selection: a background cache publication must not
    // tear down and reopen a video that is already on screen.
    property string playbackSource: ""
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

    function selectSource(): void {
        playbackError = false;
        frameReady = false;
        playbackSource = videoActive && Wallpapers.propertiesLoaded ? Wallpapers.playbackPath(source) : "";
        Qt.callLater(syncPlayback);
    }
    function syncPlayback(): void {
        if (playbackError || !videoActive || !player.source) return;
        if (shouldPause) {
            if (player.playbackState === MediaPlayer.PlayingState) player.pause();
        } else if (player.playbackState !== MediaPlayer.PlayingState) player.play();
    }
    onSourceChanged: selectSource()
    onShouldPauseChanged: syncPlayback()
    Component.onCompleted: selectSource()
    Connections {
        target: Wallpapers
        function onPropertiesLoadedChanged(): void { if (Wallpapers.propertiesLoaded) root.selectSource(); }
    }

    CachingImage {
        anchors.fill: parent
        path: root.videoActive ? Wallpapers.thumbPath(root.source) : ""
        visible: !root.frameReady || root.playbackError
    }
    MediaPlayer {
        id: player
        source: root.playbackSource ? "file://" + root.playbackSource : ""
        videoOutput: output
        audioOutput: null
        loops: MediaPlayer.Infinite
        onSourceChanged: Qt.callLater(root.syncPlayback)
        onMediaStatusChanged: Qt.callLater(root.syncPlayback)
        onErrorOccurred: (error, errorString) => {
            // A removed or stale cached file can fall back to the original once.
            const original = Wallpapers.cleanWallpaperPath(root.source);
            if (root.playbackSource !== original) {
                root.playbackSource = original;
                return;
            }
            root.playbackError = true;
            console.warn("Live wallpaper playback failed:", errorString);
        }
    }
    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        opacity: root.frameReady ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }
    Connections {
        target: output.videoSink
        function onVideoFrameChanged(): void { root.frameReady = true; }
    }
}
