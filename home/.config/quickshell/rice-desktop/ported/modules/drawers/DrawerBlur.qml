import QtQuick
import Quickshell

Region {
    required property var win
    required property rect bounds

    x: Math.floor(bounds.x)
    y: Math.floor(bounds.y)
    width: win.frameBlur && bounds.width > 0 ? Math.ceil(bounds.x + bounds.width) - x : 0
    height: win.frameBlur && bounds.height > 0 ? Math.ceil(bounds.y + bounds.height) - y : 0
    radius: Math.floor(Math.min(win.borderRounding, width / 2, height / 2))
}
