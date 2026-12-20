pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Widgets
import Shadow.Config
import qs.ported.components
import qs.ported.services
import "../mac" as Mac

// Now Playing card in the MacShell style (https://github.com/0-ss/MacShell, MIT; see ../mac/NOTICE).
// Cover in its own frame on the left; title / artist / progress / controls on the right.
// The cover is never used as a background. The lyrics button swaps the card to a synced lyrics view
// (LRCLIB, fetched only while lyrics are open). Everything is laid out natively (no scale transform),
// so resizing the widget in the editor cannot divide by zero.
Item {
    id: root

    required property var widget
    readonly property string variant: widget.wVariant ?? "macDark"
    readonly property bool light: variant === "macLight"
    readonly property bool glass: variant === "macGlass"
    readonly property var player: Players.active

    readonly property real safeW: Math.max(1, width)
    readonly property real safeH: Math.max(1, height)
    readonly property real pad: Math.max(8, Math.min(safeW, safeH) * 0.09)
    readonly property real coverSize: Math.max(32, safeH - pad * 2)
    readonly property bool compact: safeH < 110

    readonly property color cardColor: light ? "#EEF0F2" : glass ? Qt.alpha("#202226", 0.62) : "#26272B"
    readonly property color frameColor: light ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.07)
    readonly property color fg: light ? "#16171A" : "#F2F2F4"
    readonly property color fg2: light ? Qt.alpha("#16171A", 0.55) : Qt.alpha("#F2F2F4", 0.58)

    // ── lyrics state ──
    property bool lyricsOn: false
    property var lyricLines: []          // [{ t: seconds (-1 = unsynced), text }]
    property bool lyricsSynced: false
    property string lyricsState: "idle"  // idle | loading | ok | none
    property string reqKey: ""
    property string qTitle: ""
    property string qArtist: ""
    property string qAlbum: ""
    property string qDur: "0"
    readonly property string trackKey: player ? `${player.trackTitle}|${player.trackArtist}|${player.trackAlbum}|${Math.round(player.lengthSupported ? player.length : 0)}` : ""
    readonly property real pos: player?.position ?? 0
    readonly property int lyricIdx: {
        const L = lyricLines;
        if (!lyricsSynced || !L || L.length === 0)
            return -1;
        const p = pos + 0.3;
        let lo = 0, hi = L.length - 1, r = -1;
        while (lo <= hi) {
            const mid = (lo + hi) >> 1;
            if (L[mid].t <= p) {
                r = mid;
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        return r;
    }

    function fmt(s: real): string {
        if (!Number.isFinite(s) || s < 0)
            return "--:--";
        const v = Math.floor(s);
        return `${Math.floor(v / 60)}:${String(v % 60).padStart(2, "0")}`;
    }

    function parseLrc(txt: string): var {
        const out = [];
        for (const line of String(txt).split(/\r?\n/)) {
            const re = /\[(\d+):(\d+(?:\.\d+)?)\]/g;
            const times = [];
            let m;
            while ((m = re.exec(line)) !== null)
                times.push(parseInt(m[1]) * 60 + parseFloat(m[2]));
            if (times.length === 0)
                continue;
            const text = line.replace(/\[[^\]]*\]/g, "").trim();
            for (const t of times)
                out.push({ t, text });
        }
        out.sort((a, b) => a.t - b.t);
        return out;
    }

    function applyLyrics(raw: string): void {
        let o = null;
        try {
            o = JSON.parse(raw);
        } catch (e) {}
        if (Array.isArray(o)) {
            let pick = null;
            for (const item of o) {
                if (item.syncedLyrics) {
                    pick = item;
                    break;
                }
                if (!pick && item.plainLyrics)
                    pick = item;
            }
            o = pick;
        }
        if (!o || o.instrumental) {
            lyricLines = [];
            lyricsSynced = false;
            lyricsState = "none";
            return;
        }
        if (o.syncedLyrics) {
            const l = parseLrc(o.syncedLyrics);
            if (l.length > 0) {
                lyricLines = l;
                lyricsSynced = true;
                lyricsState = "ok";
                return;
            }
        }
        if (o.plainLyrics) {
            const pl = String(o.plainLyrics).split(/\r?\n/).filter(x => x.trim() !== "").map(x => ({ t: -1, text: x.trim() }));
            if (pl.length > 0) {
                lyricLines = pl;
                lyricsSynced = false;
                lyricsState = "ok";
                return;
            }
        }
        lyricLines = [];
        lyricsSynced = false;
        lyricsState = "none";
    }

    function fetchLyrics(): void {
        if (!lyricsOn || !player || !player.trackTitle || lrcProc.running)
            return;
        reqKey = trackKey;
        qTitle = player.trackTitle;
        qArtist = player.trackArtist;
        qAlbum = player.trackAlbum;
        qDur = String(Math.round(player.lengthSupported ? player.length : 0));
        lyricsState = "loading";
        lrcProc.running = true;
    }

    onTrackKeyChanged: {
        lyricLines = [];
        lyricsSynced = false;
        lyricsState = "idle";
        if (lyricsOn)
            lyricsSoon.restart();
    }
    onLyricsOnChanged: {
        if (lyricsOn && lyricsState === "idle")
            lyricsSoon.restart();
    }

    Timer {
        id: lyricsSoon

        interval: 400
        onTriggered: root.fetchLyrics()
    }

    Process {
        id: lrcProc

        command: ["sh", "-c", "UA='shadow-macshell-widget'; curl -fsS --max-time 8 -A \"$UA\" -G https://lrclib.net/api/get --data-urlencode \"track_name=$1\" --data-urlencode \"artist_name=$2\" --data-urlencode \"album_name=$3\" -d \"duration=$4\" 2>/dev/null || curl -fsS --max-time 8 -A \"$UA\" -G https://lrclib.net/api/search --data-urlencode \"q=$2 $1\"", "sh", root.qTitle, root.qArtist, root.qAlbum, root.qDur]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.reqKey !== root.trackKey) {
                    root.lyricsState = "idle";
                    Qt.callLater(root.fetchLyrics);
                    return;
                }
                root.applyLyrics(text);
            }
        }
    }

    Component.onDestruction: lrcProc.running = false

    clip: true

    Timer {
        running: (root.player?.isPlaying ?? false) && root.visible
        interval: root.lyricsOn ? 250 : 500
        repeat: true
        triggeredOnStart: true
        onTriggered: root.player?.positionChanged()
    }

    Rectangle {
        anchors.fill: parent
        radius: Math.min(28, root.safeW / 2, root.safeH / 2)
        color: root.cardColor
        border.width: 1
        border.color: root.light ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.12)
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: root.pad

        // ── framed cover ──
        Rectangle {
            visible: !root.lyricsOn
            Layout.preferredWidth: root.coverSize
            Layout.preferredHeight: root.coverSize
            Layout.maximumWidth: root.safeW * 0.42
            Layout.maximumHeight: root.safeW * 0.42
            Layout.alignment: Qt.AlignVCenter
            radius: 16
            color: root.frameColor
            border.width: 1
            border.color: root.light ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.16)

            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 12
                color: root.light ? "#DADCDF" : "#3A3B40"

                Image {
                    id: cover

                    anchors.fill: parent
                    source: root.player ? Players.getArtUrl(root.player) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(256, 256)
                    visible: status === Image.Ready
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: cover.status !== Image.Ready
                    text: "music_note"
                    color: root.fg2
                    fontStyle: Tokens.font.icon.extraLarge
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            // ── header: title + artist + lyrics toggle ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Mac.MarqueeText {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        text: root.player ? (root.player.trackTitle || qsTr("Unknown title")) : qsTr("Not playing")
                        color: root.fg
                        fam: "Rubik"
                        pixelSize: root.lyricsOn ? 15 : 17
                        weight: Font.DemiBold
                        fade: 14
                        animate: root.player?.isPlaying ?? false
                    }

                    Mac.MarqueeText {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 19
                        visible: !root.compact || root.lyricsOn
                        text: root.player ? [root.player.trackArtist, root.player.trackAlbum].filter(t => t).join(" — ") : ""
                        color: root.fg2
                        fam: "Rubik"
                        pixelSize: 13
                        weight: Font.Medium
                        fade: 14
                        animate: root.player?.isPlaying ?? false
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    Layout.alignment: Qt.AlignTop
                    radius: 15
                    color: root.lyricsOn ? Qt.alpha(root.fg, 0.16) : "transparent"

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "lyrics"
                        color: root.lyricsOn ? root.fg : root.fg2
                        fontStyle: Tokens.font.icon.medium
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.lyricsOn = !root.lyricsOn
                    }
                }
            }

            // ── lyrics view ──
            Item {
                visible: root.lyricsOn
                Layout.fillWidth: true
                Layout.fillHeight: true

                StyledText {
                    anchors.centerIn: parent
                    visible: root.lyricLines.length === 0
                    text: root.lyricsState === "none" ? qsTr("No lyrics found") : qsTr("Searching for lyrics…")
                    color: root.fg2
                    font: Tokens.font.body.medium
                }

                ListView {
                    id: lyricView

                    anchors.fill: parent
                    visible: root.lyricLines.length > 0
                    clip: true
                    model: root.lyricLines
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds
                    currentIndex: Math.max(0, root.lyricIdx)
                    highlightMoveDuration: 250
                    preferredHighlightBegin: height * 0.35
                    preferredHighlightEnd: height * 0.55
                    highlightRangeMode: root.lyricsSynced ? ListView.ApplyRange : ListView.NoHighlightRange

                    delegate: Text {
                        id: line

                        required property var modelData
                        required property int index
                        readonly property bool cur: root.lyricsSynced && index === root.lyricIdx

                        width: lyricView.width
                        text: modelData.text || "♪"
                        wrapMode: Text.WordWrap
                        color: cur ? root.fg : root.fg2
                        opacity: !root.lyricsSynced || cur ? 1 : 0.7
                        font.family: "Rubik"
                        font.pixelSize: cur ? 17 : 14
                        font.weight: cur ? Font.DemiBold : Font.Medium
                    }
                }
            }

            Item {
                visible: !root.lyricsOn
                Layout.fillHeight: true
                Layout.preferredHeight: 1
            }

            // ── progress ──
            Item {
                id: bar

                readonly property real frac: root.player && root.player.length > 0 ? Math.max(0, Math.min(1, root.pos / root.player.length)) : 0

                visible: !root.compact && !root.lyricsOn
                Layout.fillWidth: true
                Layout.preferredHeight: 12

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Qt.alpha(root.fg, 0.14)

                    Rectangle {
                        width: parent.width * bar.frac
                        height: parent.height
                        radius: 2
                        color: root.fg
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: (root.player?.canSeek ?? false) && (root.player?.positionSupported ?? false) && (root.player?.length ?? 0) > 0
                    onClicked: mouse => root.player.position = Math.max(0, Math.min(1, mouse.x / Math.max(1, width))) * root.player.length
                }
            }

            RowLayout {
                visible: !root.compact && !root.lyricsOn
                Layout.fillWidth: true

                StyledText {
                    text: root.fmt(root.pos)
                    color: root.fg2
                    font: Tokens.font.label.small
                }
                Item { Layout.fillWidth: true }
                StyledText {
                    text: root.fmt(root.player?.length ?? -1)
                    color: root.fg2
                    font: Tokens.font.label.small
                }
            }

            // ── controls ──
            RowLayout {
                visible: !root.lyricsOn
                Layout.fillWidth: true
                spacing: 0

                Item { Layout.fillWidth: true }

                Repeater {
                    model: [
                        { kind: "shuffle", ok: root.player?.shuffleSupported ?? false, on: root.player?.shuffle ?? false },
                        { kind: "prev", ok: root.player?.canGoPrevious ?? false, on: false },
                        { kind: "play", ok: root.player?.canTogglePlaying ?? false, on: root.player?.isPlaying ?? false },
                        { kind: "next", ok: root.player?.canGoNext ?? false, on: false },
                        { kind: "repeat", ok: root.player?.loopSupported ?? false, on: (root.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None }
                    ]

                    delegate: Item {
                        id: btn

                        required property var modelData
                        readonly property bool primary: modelData.kind === "play" || modelData.kind === "prev" || modelData.kind === "next"

                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 28

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: btn.modelData.kind === "shuffle" ? "shuffle" : btn.modelData.kind === "prev" ? "skip_previous" : btn.modelData.kind === "next" ? "skip_next" : btn.modelData.kind === "repeat" ? (root.player?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat") : (btn.modelData.on ? "pause" : "play_arrow")
                            fill: btn.modelData.kind === "play" ? 1 : 0
                            color: Qt.alpha(root.fg, btn.primary ? (btn.modelData.ok ? 0.95 : 0.35) : (btn.modelData.on ? 0.95 : 0.4))
                            fontStyle: btn.modelData.kind === "play" ? Tokens.font.icon.extraLarge : Tokens.font.icon.large
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: btn.modelData.ok && root.player !== null
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const p = root.player;
                                switch (btn.modelData.kind) {
                                case "shuffle":
                                    p.shuffle = !p.shuffle;
                                    break;
                                case "prev":
                                    p.previous();
                                    break;
                                case "play":
                                    p.togglePlaying();
                                    break;
                                case "next":
                                    p.next();
                                    break;
                                case "repeat":
                                    p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Track : p.loopState === MprisLoopState.Track ? MprisLoopState.Playlist : MprisLoopState.None;
                                    break;
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }
    }
}
