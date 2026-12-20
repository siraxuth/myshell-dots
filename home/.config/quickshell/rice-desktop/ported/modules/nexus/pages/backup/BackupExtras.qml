pragma ComponentBehavior: Bound

import QtQuick.Controls
import QtQuick.Layouts
import Shadow.Config
import Shadow.I18n
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("More shell options")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: Tr.tr("Dashboard refresh")
        }
        StepperRow {
            first: true
            label: Tr.tr("Media refresh interval")
            subtext: Tr.tr("Milliseconds between media updates")
            value: Config.dashboard.mediaUpdateInterval
            from: 250
            to: 10000
            stepSize: 250
            onMoved: v => GlobalConfig.dashboard.mediaUpdateInterval = Math.round(v)
        }
        StepperRow {
            last: true
            label: Tr.tr("Resource refresh interval")
            subtext: Tr.tr("Milliseconds between performance updates")
            value: Config.dashboard.resourceUpdateInterval
            from: 1000
            to: 60000
            stepSize: 1000
            onMoved: v => GlobalConfig.dashboard.resourceUpdateInterval = Math.round(v)
        }

        SectionHeader {
            text: Tr.tr("Launcher")
        }
        TextFieldRow {
            first: true
            last: true
            label: Tr.tr("Special search prefix")
            subtext: Tr.tr("Prefix for special launcher searches")
            value: GlobalConfig.launcher.specialPrefix
            placeholderText: "@"
            maximumLength: 2
            smallField: true
            onEditingFinished: value => {
                if (value.length > 0)
                    GlobalConfig.launcher.specialPrefix = value;
            }
        }

        SectionHeader {
            text: Tr.tr("Desktop clock")
        }
        ToggleRow {
            first: true
            text: Tr.tr("Invert clock colors")
            checked: Config.background.desktopClock.invertColors
            onToggled: GlobalConfig.background.desktopClock.invertColors = checked
        }
        ToggleRow {
            text: Tr.tr("Clock background")
            checked: Config.background.desktopClock.background.enabled
            onToggled: GlobalConfig.background.desktopClock.background.enabled = checked
        }
        ToggleRow {
            text: Tr.tr("Blur clock background")
            checked: Config.background.desktopClock.background.blur
            onToggled: GlobalConfig.background.desktopClock.background.blur = checked
        }
        StepperRow {
            label: Tr.tr("Clock scale")
            value: Math.round(Config.background.desktopClock.scale * 100)
            from: 50
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.background.desktopClock.scale = v / 100
        }
        StepperRow {
            label: Tr.tr("Clock shadow opacity")
            value: Math.round(Config.background.desktopClock.shadow.opacity * 100)
            from: 0
            to: 100
            stepSize: 5
            onMoved: v => GlobalConfig.background.desktopClock.shadow.opacity = v / 100
        }
        StepperRow {
            label: Tr.tr("Clock shadow blur")
            value: Math.round(Config.background.desktopClock.shadow.blur * 100)
            from: 0
            to: 100
            stepSize: 5
            onMoved: v => GlobalConfig.background.desktopClock.shadow.blur = v / 100
        }
        StepperRow {
            label: Tr.tr("Clock background opacity")
            value: Math.round(Config.background.desktopClock.background.opacity * 100)
            from: 0
            to: 100
            stepSize: 5
            onMoved: v => GlobalConfig.background.desktopClock.background.opacity = v / 100
        }
        ToggleRow {
            last: true
            text: Tr.tr("Clock shadow")
            checked: Config.background.desktopClock.shadow.enabled
            onToggled: GlobalConfig.background.desktopClock.shadow.enabled = checked
        }

        SectionHeader {
            text: Tr.tr("Background visualiser")
        }
        ToggleRow {
            first: true
            text: Tr.tr("Auto-hide visualiser")
            checked: Config.background.visualiser.autoHide
            onToggled: GlobalConfig.background.visualiser.autoHide = checked
        }
        ToggleRow {
            last: true
            text: Tr.tr("Blur visualiser")
            checked: Config.background.visualiser.blur
            onToggled: GlobalConfig.background.visualiser.blur = checked
        }

        SectionHeader {
            text: Tr.tr("Background")
        }
        ToggleRow {
            first: true
            text: Tr.tr("Background layer")
            subtext: Tr.tr("Show the shell background layer")
            checked: Config.background.enabled
            onToggled: GlobalConfig.background.enabled = checked
        }
        ToggleRow {
            text: Tr.tr("Wallpaper layer")
            subtext: Tr.tr("Show wallpapers behind the shell")
            checked: Config.background.wallpaperEnabled
            onToggled: GlobalConfig.background.wallpaperEnabled = checked
        }
        ToggleRow {
            text: Tr.tr("Desktop clock")
            checked: Config.background.desktopClock.enabled
            onToggled: GlobalConfig.background.desktopClock.enabled = checked
        }
        ToggleRow {
            text: Tr.tr("Background visualiser")
            checked: Config.background.visualiser.enabled
            onToggled: GlobalConfig.background.visualiser.enabled = checked
        }
        StepperRow {
            last: true
            label: Tr.tr("Visualiser rounding")
            value: Math.round(Config.background.visualiser.rounding * 100)
            from: 0
            to: 300
            stepSize: 5
            onMoved: v => GlobalConfig.background.visualiser.rounding = v / 100
        }

        SectionHeader {
            text: Tr.tr("Live wallpaper")
        }
        InfoRow {
            first: true
            label: Tr.tr("Wallpaper studio")
            subtext: Tr.tr("Win+Shift+W opens the top picker. Video folder: %1").arg(Wallpapers.liveWallpapersDir)
        }
        RowButton {
            icon: "wallpaper"
            text: Tr.tr("Open wallpaper studio")
            onClicked: {
                const state = ShellState.forActive();
                if (state) {
                    state.launcher = false;
                    state.dashboard = false;
                    state.session = false;
                    state.sidebar = false;
                    state.utilities = false;
                    state.osd = false;
                    ShellState.componentsForActive()?.panels?.popouts?.close();
                    Qt.callLater(() => state.liveWallpaper = true);
                }
            }
        }
        ToggleRow {
            text: Tr.tr("Disable wallpaper transitions")
            checked: Wallpapers.disableAnimations
            onToggled: checked => {
                Wallpapers.disableAnimations = checked;
                Wallpapers.saveSettings();
            }
        }
        StepperRow {
            label: Tr.tr("Wallpaper transition duration (ms)")
            value: Wallpapers.animationDuration
            from: 1
            to: 2000
            stepSize: 25
            enabled: !Wallpapers.disableAnimations
            onMoved: value => {
                Wallpapers.animationDuration = Math.max(1, Math.min(2000, Math.round(value)));
                Wallpapers.saveSettings();
            }
        }
        ToggleRow {
            text: Tr.tr("Enable live wallpaper behavior rules")
            checked: Wallpapers.behaviorEnabled
            onToggled: checked => {
                Wallpapers.behaviorEnabled = checked;
                Wallpapers.saveSettings();
            }
        }
        ToggleRow {
            text: Tr.tr("Pause live wallpaper on battery")
            checked: Wallpapers.batteryLimitEnabled
            onToggled: checked => {
                Wallpapers.batteryLimitEnabled = checked;
                Wallpapers.saveSettings();
            }
        }
        StepperRow {
            label: Tr.tr("Battery pause threshold (%)")
            value: Wallpapers.batteryLimit
            from: 5
            to: 95
            stepSize: 5
            onMoved: value => {
                Wallpapers.batteryLimit = Math.max(5, Math.min(95, Math.round(value)));
                Wallpapers.saveSettings();
            }
        }
        ToggleRow {
            text: Tr.tr("Pause when an app is fullscreen")
            checked: Wallpapers.pauseOnFullscreen
            onToggled: checked => {
                Wallpapers.pauseOnFullscreen = checked;
                Wallpapers.saveSettings();
            }
        }
        ToggleRow {
            text: Tr.tr("Pause in game mode")
            checked: Wallpapers.pauseOnGameMode
            onToggled: checked => {
                Wallpapers.pauseOnGameMode = checked;
                Wallpapers.saveSettings();
            }
        }
        StepperRow {
            label: Tr.tr("Live wallpaper cache frame rate")
            subtext: Tr.tr("0 keeps the source frame rate")
            value: Wallpapers.maxFps
            from: 0
            to: 60
            stepSize: 5
            onMoved: value => {
                Wallpapers.maxFps = Math.max(0, Math.min(60, Math.round(value)));
                Wallpapers.saveSettings();
            }
        }
        RowButton {
            last: true
            icon: "refresh"
            text: Tr.tr("Refresh wallpaper thumbnails and metadata")
            onClicked: Wallpapers.refreshWallpapers()
        }

        SectionHeader {
            text: Tr.tr("Notification sound")
        }
        ToggleRow {
            first: true
            text: Tr.tr("Play notification sound")
            checked: NotificationSoundPrefs.enabled
            onToggled: checked => NotificationSoundPrefs.enabled = checked
        }
        TextFieldRow {
            label: Tr.tr("Sound preset")
            subtext: Tr.tr("Enter soft or crisp")
            value: NotificationSoundPrefs.soundId
            placeholderText: "soft"
            maximumLength: 16
            smallField: true
            onEditingFinished: value => {
                if (value === "soft" || value === "crisp")
                    NotificationSoundPrefs.soundId = value;
            }
        }
        StepperRow {
            label: Tr.tr("Sound volume")
            value: Math.round(NotificationSoundPrefs.volume * 100)
            from: 0
            to: 100
            stepSize: 1
            onMoved: v => NotificationSoundPrefs.volume = v / 100
        }
        RowButton {
            last: true
            icon: "play_arrow"
            text: Tr.tr("Preview notification sound")
            onClicked: Sounds.previewNotification()
        }

        SectionHeader {
            text: Tr.tr("Notes and events")
        }
        InfoRow {
            first: true
            label: NotesStore.loaded ? Tr.tr("Notes and tasks") : Tr.tr("Loading notes and tasks…")
            subtext: Tr.tr("These preferences save with notes.json and do not change note or task content.")
        }
        SelectRow {
            label: Tr.tr("Notes view")
            menuItems: [MenuItem { text: Tr.tr("Grid") }, MenuItem { text: Tr.tr("List") }]
            active: menuItems[NotesStore.viewMode === "list" ? 1 : 0]
            enabled: NotesStore.loaded
            onSelected: item => NotesStore.setViewMode(item.text === Tr.tr("List") ? "list" : "grid")
        }
        SelectRow {
            last: true
            label: Tr.tr("Task sorting")
            menuItems: [MenuItem { text: Tr.tr("Newest first") }, MenuItem { text: Tr.tr("Due date") }]
            active: menuItems[NotesStore.todoSortMode === "date" ? 1 : 0]
            enabled: NotesStore.loaded
            onSelected: item => {
                const next = item.text === Tr.tr("Due date") ? "date" : "latest";
                if (NotesStore.todoSortMode !== next) {
                    NotesStore.todoSortMode = next;
                    NotesStore.requestSave();
                }
            }
        }
    }
}
