import QtQuick
import Quickshell
import Quickshell.Wayland

// React to title changes only. Never send window titles or message text to the helper.
Scope {
    id: root
    function unread(app, title) {
        if (!/brave|instagram/i.test(app) || !/(?:^|[ •·—-])Instagram(?:$|\s+[-—]\s+Brave$)/i.test(title)) return -1
        const match = title.match(/^\s*\((\d+)\+?\)/)
        return match ? Number(match[1]) : 0
    }
    Variants {
        model: ToplevelManager.toplevels.values
        delegate: QtObject {
            required property var modelData
            readonly property int count: root.unread(modelData?.appId || "", modelData?.title || "")
            property int previous: -1
            onCountChanged: {
                if (previous >= 0 && count > previous) fallback.restart()
                previous = count
            }
            Component.onCompleted: previous = count
        }
    }
    Timer {
        id: fallback
        interval: 2200
        onTriggered: Quickshell.execDetached(["python3", Quickshell.env("HOME") + "/.local/bin/vela_alerts.py", "badge"])
    }
}
