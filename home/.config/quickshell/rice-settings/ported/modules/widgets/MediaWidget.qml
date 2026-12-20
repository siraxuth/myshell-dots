pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.dashboard.media

Item {
    id: root

    required property var widget
    property string variant: "full"
    property bool bgVisible: true
    property int lyricsLines: 1
    property string lyricsAlignment: "left"
    readonly property var player: Players.active
    readonly property real duration: Math.max(0, Number(player?.length ?? 0))
    readonly property bool showAlbumArt: root.widget.wProps?.showAlbumArt !== false
    readonly property bool showControls: root.widget.wProps?.showControls !== false
    readonly property bool showProgress: root.widget.wProps?.showProgress !== false
    readonly property string albumArtUrl: root.player ? Players.getArtUrl(root.player) : ""

    function timeString(seconds: real): string {
        if (!Number.isFinite(seconds) || seconds < 0)
            return "--:--";
        const value = Math.floor(seconds);
        const hours = Math.floor(value / 3600);
        const minutes = Math.floor((value % 3600) / 60);
        const secs = String(value % 60).padStart(2, "0");
        return hours > 0 ? `${hours}:${String(minutes).padStart(2, "0")}:${secs}` : `${minutes}:${secs}`;
    }

    Timer {
        running: root.player?.isPlaying ?? false
        interval: Math.max(250, GlobalConfig.dashboard.mediaUpdateInterval)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.player?.positionChanged()
    }

    Item {
        anchors.fill: parent
        visible: root.variant !== "round" && root.showAlbumArt && root.albumArtUrl.length > 0
        clip: true

        Image {
            anchors.fill: parent
            source: root.albumArtUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize: Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.56)
        }
    }

    Loader {
        anchors.fill: parent
        active: root.variant === "lyrics" || root.variant === "simpleLyrics"
        sourceComponent: Component {
            LyricsAndSelector { anchors.fill: parent }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.small
        visible: root.variant !== "lyrics" && root.variant !== "simpleLyrics" && !root.player
        MaterialIcon {
            Layout.alignment: Qt.AlignHCenter
            text: "music_off"
            color: Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.large
        }
        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Nothing playing")
            font: Tokens.font.body.medium
            horizontalAlignment: Text.AlignHCenter
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.WordWrap
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.medium
        visible: root.variant !== "lyrics" && root.variant !== "simpleLyrics" && !!root.player && root.variant !== "round"

        StyledRect {
            Layout.fillHeight: true
            Layout.preferredWidth: Math.min(parent.height, parent.width * 0.38)
            Layout.minimumWidth: 54
            visible: !root.showAlbumArt || root.albumArtUrl.length === 0
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainer
            clip: true
            Image {
                anchors.fill: parent
                source: root.showAlbumArt ? root.albumArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
                visible: root.showAlbumArt && status === Image.Ready
            }
            MaterialIcon {
                anchors.centerIn: parent
                visible: !root.showAlbumArt || !root.albumArtUrl || !parent.children.some(item => item instanceof Image && item.status === Image.Ready)
                text: "album"
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.large
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Tokens.spacing.small
            StyledText {
                Layout.fillWidth: true
                text: root.player?.trackTitle || Tr.tr("Unknown track")
                font: Tokens.font.title.medium
                color: Colours.palette.m3onSurface
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                text: root.player?.trackArtist || Tr.tr("Unknown artist")
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                visible: root.variant === "full" && !!root.player?.trackAlbum
                text: root.player?.trackAlbum ?? ""
                font: Tokens.font.label.small
                color: Colours.palette.m3secondary
                elide: Text.ElideRight
            }
            RowLayout {
                Layout.fillWidth: true
                visible: root.showProgress
                spacing: Tokens.spacing.small
                StyledText {
                    text: root.timeString(root.player?.position ?? 0)
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                }
                StyledSlider {
                    Layout.fillWidth: true
                    value: root.duration > 0 ? Math.max(0, Math.min(1, (root.player?.position ?? 0) / root.duration)) : 0
                    enabled: !!root.player?.canSeek && root.duration > 0
                    onInteraction: value => {
                        if (root.player?.canSeek && root.duration > 0)
                            root.player.position = value * root.duration;
                    }
                }
                StyledText {
                    text: root.timeString(root.duration)
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                visible: root.showControls
                spacing: Tokens.spacing.small
                IconButton {
                    type: IconButton.Tonal
                    icon: "skip_previous"
                    Accessible.name: Tr.tr("Previous track")
                    disabled: !root.player?.canGoPrevious
                    onClicked: root.player?.previous()
                }
                IconButton {
                    type: IconButton.Filled
                    icon: root.player?.isPlaying ? "pause" : "play_arrow"
                    Accessible.name: root.player?.isPlaying ? Tr.tr("Pause") : Tr.tr("Play")
                    disabled: !root.player?.canTogglePlaying
                    onClicked: root.player?.togglePlaying()
                }
                IconButton {
                    type: IconButton.Tonal
                    icon: "skip_next"
                    Accessible.name: Tr.tr("Next track")
                    disabled: !root.player?.canGoNext
                    onClicked: root.player?.next()
                }
            }
        }
    }

    StyledRect {
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        visible: root.variant === "round" && !!root.player
        radius: Math.min(width, height) / 2
        color: Colours.palette.m3surfaceContainer
        clip: true
        Image {
            anchors.fill: parent
            source: root.showAlbumArt ? root.albumArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
            visible: root.showAlbumArt && status === Image.Ready
        }
        Rectangle {
            anchors.fill: parent
            visible: root.showAlbumArt && root.albumArtUrl.length > 0
            color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.56)
        }
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Tokens.padding.large * 2
            spacing: Tokens.spacing.extraSmall
            StyledText {
                Layout.fillWidth: true
                text: root.player?.trackTitle || Tr.tr("Nothing playing")
                font: Tokens.font.title.small
                color: Colours.palette.m3onSurface
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
            IconButton {
                Layout.alignment: Qt.AlignHCenter
                visible: root.showControls
                type: IconButton.Filled
                icon: root.player?.isPlaying ? "pause" : "play_arrow"
                disabled: !root.player?.canTogglePlaying
                onClicked: root.player?.togglePlaying()
            }
        }
    }
}
