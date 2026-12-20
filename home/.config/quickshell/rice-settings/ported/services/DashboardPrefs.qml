pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.ported.utils

// Per-screen dashboard hover/drag enablement. Missing entries default to enabled.
Singleton {
    id: root

    property var disabledScreens: ({})

    function isEnabledFor(screenName: string): bool {
        return !!screenName && root.disabledScreens[screenName] !== true;
    }

    function setEnabledFor(screenName: string, enabled: bool): void {
        if (!screenName || root.isEnabledFor(screenName) === enabled)
            return;

        const next = Object.assign({}, root.disabledScreens);
        if (enabled)
            delete next[screenName];
        else
            next[screenName] = true;
        root.disabledScreens = next;
        persist();
    }

    function persist(): void {
        storage.setText(JSON.stringify(root.disabledScreens, null, 2));
    }

    FileView {
        id: storage

        path: `${Paths.config}/dashboard-monitors.json`
        watchChanges: true
        printErrors: false

        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                const disabled = {};
                if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
                    for (const name of Object.keys(parsed)) {
                        if (name.trim() && parsed[name] === true)
                            disabled[name] = true;
                    }
                }
                root.disabledScreens = disabled;
            } catch (error) {
                root.disabledScreens = ({});
            }
        }
    }
}
