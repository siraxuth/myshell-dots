pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Shadow.Config
import Shadow.Models
import qs.ported.services
import qs.ported.utils

Searcher {
    id: root

    readonly property string currentNamePath: `${Paths.state}/wallpaper/path.txt`
    readonly property list<string> smartArg: GlobalConfig.services.smartScheme ? [] : ["--no-smart"]
    readonly property string fallback: Quickshell.shellPath("ported/assets/wallpaper.webp")

    property bool showPreview: false
    readonly property string current: showPreview ? (isVideoPath(previewPath) ? previewPath : thumbnailIndex[cleanWallpaperPath(previewPath)] || previewPath) : actualCurrent
    property string previewPath
    property string actualCurrent
    property bool previewColourLock
    property bool pendingPreviewClear
    property var propertiesCache: ({})
    property bool propertiesLoaded: false
    property int filterMode: 0 // 0 = static, 1 = live, 2 = all
    property string colorFilter: ""

    property bool disableAnimations: false
    property int animationDuration: 500
    readonly property bool animsEnabled: !disableAnimations
    property bool behaviorEnabled: true
    property bool batteryLimitEnabled: true
    property int batteryLimit: 40
    property bool pauseOnFullscreen: true
    property bool pauseOnGameMode: true
    property int maxFps: 30
    property bool settingsLoaded: false
    property int thumbGeneration: 0
    property var thumbnailIndex: ({})
    property string pendingPlayback: ""

    readonly property string liveWallpapersDir: Quickshell.env("SHADOW_LIVE_WALLPAPERS_DIR") || `${Paths.videos}/Wallpapers`
    readonly property string liveHelperPath: Quickshell.shellPath("ported/backend/update-live-thumbs.py")

    function getCategoryFor(w: FileSystemEntry): string {
        let category = w.parentDir.slice(Paths.wallsdir.length + 1);
        if (category.includes("/"))
            category = category.slice(0, category.indexOf("/"));
        return category;
    }

    function isVideoPath(path: string): bool {
        return typeof path === "string" && /\.(mp4|mkv|webm|avi|mov)$/i.test(path);
    }

    function cleanWallpaperPath(path: string): string {
        return String(path || "").replace(/^file:\/\//, "");
    }

    function thumbPath(path: string): string {
        const clean = cleanWallpaperPath(path);
        if (!clean)
            return "";
        if (thumbnailIndex[clean]) return thumbnailIndex[clean];
        const fileName = clean.split("/").pop();
        return `${Paths.cache}/live_thumbs/${fileName}.jpg`;
    }

    function videoThumbPath(path: string): string {
        return thumbPath(path);
    }

    function playbackPath(path: string): string {
        const clean = cleanWallpaperPath(path);
        const entry = propertiesCache[clean] || propertiesCache[path];
        return entry?.playback ? cleanWallpaperPath(entry.playback) : clean;
    }

    function hasPlaybackCache(path: string): bool {
        const clean = cleanWallpaperPath(path);
        const entry = propertiesCache[clean] || propertiesCache[path];
        return !!entry?.playback;
    }

    function ensurePlaybackCache(path: string): void {
        const clean = cleanWallpaperPath(path);
        if (!isVideoPath(clean) || hasPlaybackCache(clean)) return;
        pendingPlayback = clean;
        optimizeTimer.restart();
    }

    function requestThumbnail(path: string): void {
        const clean = cleanWallpaperPath(path);
        if (!clean || thumbnailIndex[clean]) return;
        priorityThumb.filePath = clean;
        if (!priorityThumb.running) priorityThumb.running = true;
    }

    function acceptThumbnail(line: string): void {
        try {
            const item = JSON.parse(line);
            if (item.path && item.thumb)
                thumbnailIndex = Object.assign({}, thumbnailIndex, { [item.path]: item.thumb });
        } catch (error) { console.warn("Thumbnail update:", error); }
    }

    Timer {
        id: optimizeTimer
        interval: 1500
        onTriggered: {
            if (!root.pendingPlayback || root.pendingPlayback !== root.actualCurrent) return;
            if (transcodeProc.running) { restart(); return; }
            transcodeProc.filePath = root.pendingPlayback;
            root.pendingPlayback = "";
            transcodeProc.running = true;
        }
    }

    function matchesColor(path: string, filter: string): bool {
        if (!filter)
            return true;
        const clean = cleanWallpaperPath(path);
        const entry = propertiesCache[clean] || propertiesCache[path];
        return entry ? entry.color === filter || (entry.colors || []).includes(filter) : false;
    }

    function cycleColorFilter(reverse = false): void {
        const colors = ["", "red", "orange", "yellow", "green", "blue", "purple", "pink", "white", "black"];
        let index = colors.indexOf(colorFilter);
        if (index < 0)
            index = 0;
        colorFilter = colors[(index + (reverse ? colors.length - 1 : 1)) % colors.length];
    }

    function saveSettings(): void {
        liveSettingsView.setText(JSON.stringify({
            disableAnimations,
            animationDuration,
            behaviorEnabled,
            batteryLimitEnabled,
            batteryLimit,
            pauseOnFullscreen,
            pauseOnGameMode,
            maxFps
        }, null, 4));
    }

    function refreshWallpapers(): void {
        if (!refreshProc.running)
            refreshProc.running = true;
    }

    function refreshVideoThumbnails(): void {
        if (!videoThumbsProc.running)
            videoThumbsProc.running = true;
    }

    readonly property var allEntries: {
        const entries = [];
        if (filterMode === 0 || filterMode === 2) {
            for (const entry of wallpapers.entries || [])
                if (matchesColor(entry.path, colorFilter))
                    entries.push(entry);
        }
        if (filterMode === 1 || filterMode === 2) {
            for (const entry of liveWallpapers.entries || [])
                if (isVideoPath(entry.path) && matchesColor(entry.path, colorFilter))
                    entries.push(entry);
        }
        return entries;
    }

    function setRandom(): void {
        const entries = root.allEntries;
        if (entries.length) setWallpaper(entries[Math.floor(Math.random() * entries.length)].path);
    }

    function setWallpaper(path: string): void {
        const clean = cleanWallpaperPath(path);
        requestThumbnail(clean);
        ensurePlaybackCache(clean);
        previewPath = clean;
        actualCurrent = clean;
        Quickshell.execDetached([Paths.home + "/.local/bin/shadow-wallpaper", "set", clean]);
    }

    function preview(path: string): void {
        if (!path) {
            stopPreview();
            return;
        }
        requestThumbnail(path);
        previewPath = path;
        showPreview = true;

        if (Colours.scheme === "dynamic")
            getPreviewColoursProc.running = true;
    }

    function stopPreview(): void {
        showPreview = false;
        if (previewColourLock)
            pendingPreviewClear = true;
        else
            Colours.showPreview = false;
    }

    onPreviewColourLockChanged: {
        if (!previewColourLock && pendingPreviewClear)
            Colours.showPreview = false;
    }

    list: wallpapers.entries
    key: "relativePath"
    useFuzzy: GlobalConfig.launcher.useFuzzy.wallpapers
    extraOpts: useFuzzy ? ({}) : ({
            forward: false
        })

    IpcHandler {
        function randomWallpaper(): void { root.setRandom(); }
        function previewFile(path: string): void { if (path) root.preview(path); else root.stopPreview(); }
        function catalog(): string {
            return JSON.stringify({current: root.actualCurrent, walls: root.allEntries.map(e => ({path: e.path, thumb: root.isVideoPath(e.path) ? root.thumbPath(e.path) : e.path, name: e.relativePath || e.name || e.path.split("/").pop()}))});
        }

        function get(): string {
            return root.actualCurrent;
        }

        function set(path: string): void {
            root.setWallpaper(path);
        }

        function list(): string {
            return root.list.map(w => w.path).join("\n");
        }

        target: "wallpaper"
    }

    FileView {
        path: root.currentNamePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let wall = text().trim();
            if (!wall) {
                wall = root.fallback;
                root.setWallpaper(root.fallback);
            }
            root.actualCurrent = wall;
            root.previewColourLock = false;
        }
        onLoadFailed: {
            root.actualCurrent = root.fallback;
            root.previewColourLock = false;
            root.setWallpaper(root.fallback);
        }
    }

    FileSystemModel {
        id: wallpapers

        recursive: true
        path: Paths.wallsdir
        filter: FileSystemModel.Images
    }

    FileSystemModel {
        id: liveWallpapers

        recursive: true
        path: root.liveWallpapersDir
        filter: FileSystemModel.Files
    }

    FileView {
        id: liveSettingsView
        onFileChanged: reload()
        path: `${Paths.config}/Wallpaper_Settings.json`
        watchChanges: true
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text().trim());
                root.disableAnimations = data.disableAnimations ?? false;
                root.animationDuration = Math.max(1, Math.min(2000, Number(data.animationDuration) || 500));
                root.behaviorEnabled = data.behaviorEnabled ?? true;
                root.batteryLimitEnabled = data.batteryLimitEnabled ?? true;
                root.batteryLimit = Math.max(5, Math.min(95, Number(data.batteryLimit) || 40));
                root.pauseOnFullscreen = data.pauseOnFullscreen ?? true;
                root.pauseOnGameMode = data.pauseOnGameMode ?? true;
                const fps = Number(data.maxFps);
                root.maxFps = Number.isFinite(fps) ? Math.max(0, Math.min(60, Math.round(fps))) : 30;
            } catch (error) {
                console.warn("Unable to read live wallpaper settings:", error);
            }
            root.settingsLoaded = true;
        }
        onLoadFailed: error => {
            root.settingsLoaded = true;
            if (error === FileViewError.FileNotFound)
                Qt.callLater(() => root.saveSettings());
        }
    }

    FileView {
        id: propsFileView
        onFileChanged: reload()
        path: `${Paths.cache}/wallpaper_properties.json`
        watchChanges: true
        printErrors: false
        onLoadFailed: root.propertiesLoaded = true
        onLoaded: {
            try {
                root.propertiesCache = JSON.parse(text().trim());
            } catch (error) {
                root.propertiesCache = ({});
            }
            root.propertiesLoaded = true;
        }
    }

    Process {
        id: transcodeProc
        property string filePath: ""
        command: ["nice", "-n", "10", "/usr/bin/python3", root.liveHelperPath, "--optimize", "--file", filePath, Paths.wallsdir, root.liveWallpapersDir]
        onExited: propsFileView.reload()
    }

    Process {
        id: refreshProc
        command: ["/usr/bin/python3", root.liveHelperPath, Paths.wallsdir, root.liveWallpapersDir]
        onExited: propsFileView.reload()
    }

    Process {
        id: videoThumbsProc
        command: ["nice", "-n", "10", "/usr/bin/python3", root.liveHelperPath, "--thumbnails-only", "--priority", root.actualCurrent, Paths.wallsdir, root.liveWallpapersDir]
        stdout: SplitParser { onRead: line => root.acceptThumbnail(line) }
    }

    FileView {
        path: `${Paths.cache}/thumbnail_index.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.thumbnailIndex = JSON.parse(text()); }
            catch (error) { console.warn("Thumbnail index:", error); }
        }
    }

    Process {
        id: priorityThumb
        property string filePath: ""
        command: ["/usr/bin/python3", root.liveHelperPath, "--thumbnail", filePath]
        stdout: SplitParser { onRead: line => root.acceptThumbnail(line) }
    }

    // Keep video previews available for the picker, including newly added live wallpapers.
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: root.refreshVideoThumbnails()
    }

    Component.onCompleted: root.refreshVideoThumbnails()

    Process {
        id: getPreviewColoursProc

        command: ["true"]
        stdout: StdioCollector {
            onStreamFinished: {
                Colours.load(text, true);
                Colours.showPreview = true;
            }
        }
    }
}
