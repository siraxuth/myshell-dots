pragma Singleton

import ".."
import QtQuick
import Quickshell
import Shadow.Config
import Shadow.I18n
import Shadow.Services
import qs.ported.services
import qs.ported.utils

Searcher {
    id: root

    function transformSearch(search: string): string {
        return search.slice(GlobalConfig.launcher.actionPrefix.length);
    }

    list: variants.instances
    useFuzzy: GlobalConfig.launcher.useFuzzy.actions

    Variants {
        id: variants

        model: {
            const enableDangerous = GlobalConfig.launcher.enableDangerousActions;
            return [{"name": "Calculator", "description": "Calculate an expression", "icon": "calculate", "command": ["autocomplete", "calc"], "enabled": true, "dangerous": false}, {"name": "Random wallpaper", "description": "Choose a wallpaper from the shared library", "icon": "casino", "command": ["qs", "ipc", "-p", "@VELA_HOME@/.config/quickshell/rice-desktop", "call", "wallpaper", "randomWallpaper"], "enabled": true, "dangerous": false}, {"name": "Settings", "description": "Open Vela Shell settings", "icon": "settings", "command": ["@VELA_HOME@/.local/bin/shadow-settings", "0"], "enabled": true, "dangerous": false}, {"name": "Recorder", "description": "Open screen and microphone recording settings", "icon": "videocam", "command": ["@VELA_HOME@/.local/bin/shadow-settings", "5"], "enabled": true, "dangerous": false}, {"name": "Scheme / theme settings", "description": "Customize the active Vela Shell theme", "icon": "palette", "command": ["@VELA_HOME@/.local/bin/shadow-settings", "8"], "enabled": true, "dangerous": false}, {"name": "Variant settings", "description": "Open the current theme settings", "icon": "colors", "command": ["@VELA_HOME@/.local/bin/shadow-settings", "8"], "enabled": true, "dangerous": false}, {"name": "Display settings", "description": "Configure monitors and workspaces", "icon": "monitor", "command": ["@VELA_HOME@/.local/bin/shadow-settings", "16"], "enabled": true, "dangerous": false}, {"name": "Mouse & power", "description": "Pointer, battery and idle settings", "icon": "mouse", "command": ["@VELA_HOME@/.local/bin/shadow-settings", "17"], "enabled": true, "dangerous": false}, {"name": "Notifications", "description": "Open your notification center", "icon": "notifications", "command": ["@VELA_HOME@/.local/bin/shadow-notifications", "toggle"], "enabled": true, "dangerous": false}, {"name": "Do not disturb on", "description": "Keep notifications quiet", "icon": "notifications_off", "command": ["@VELA_HOME@/.local/bin/shadow-dnd", "on"], "enabled": true, "dangerous": false}, {"name": "Do not disturb off", "description": "Allow notification popups", "icon": "notifications_active", "command": ["@VELA_HOME@/.local/bin/shadow-dnd", "off"], "enabled": true, "dangerous": false}, {"name": "Lock", "description": "Lock the screen", "icon": "lock", "command": ["@VELA_HOME@/.local/bin/rice-session-lock"], "enabled": true, "dangerous": false}, {"name": "Suspend", "description": "Put the computer to sleep", "icon": "bedtime", "command": ["systemctl", "suspend"], "enabled": true, "dangerous": true}, {"name": "Shutdown", "description": "Turn off the computer", "icon": "power_settings_new", "command": ["systemctl", "poweroff"], "enabled": true, "dangerous": true}, {"name": "Restart", "description": "Restart the computer", "icon": "restart_alt", "command": ["systemctl", "reboot"], "enabled": true, "dangerous": true}] .filter(a => a.enabled && (enableDangerous || !a.dangerous));
        }

        Action {}
    }

    component Action: QtObject {
        required property var modelData
        readonly property string name: modelData.name ? Tr.trMarked(modelData.name) : Tr.trCtx("Unnamed", "launcher action with no name")
        readonly property string desc: modelData.description ? Tr.trMarked(modelData.description) : Tr.trCtx("No description", "launcher action with no description")
        readonly property string icon: modelData.icon ?? "help_outline"
        readonly property list<string> command: modelData.command ?? []
        readonly property bool enabled: modelData.enabled ?? true
        readonly property bool dangerous: modelData.dangerous ?? false

        function onClicked(list: AppList): void {
            if (command.length === 0)
                return;

            if (command[0] === "autocomplete" && command.length > 1) {
                list.search.text = `${GlobalConfig.launcher.actionPrefix}${command[1]} `;
            } else if (command[0] === "setMode" && command.length > 1) {
                list.screenState.launcher = false;
                Colours.setMode(command[1]);
            } else {
                list.screenState.launcher = false;
                if (!SessionManager.exec(command))
                    Quickshell.execDetached(command);
            }
        }
    }
}
