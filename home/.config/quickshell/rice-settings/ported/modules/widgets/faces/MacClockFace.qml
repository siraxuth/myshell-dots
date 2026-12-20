import QtQuick
import "../mac" as Mac

// Shadow adapter for the MacShell clock (see ../mac/NOTICE).
// Scale is guarded: during editor resize/variant switches the face can briefly be 0x0.
Item {
    id: root

    required property var widget
    readonly property string variant: widget?.wVariant ?? "macDark"
    readonly property real fit: (width > 8 && height > 8 && inner.width > 0 && inner.height > 0) ? Math.min(width / inner.width, height / inner.height) : 0.01

    clip: true

    Mac.MacClockWidget {
        id: inner

        style: root.variant === "macLight" ? "light" : root.variant === "macGlass" ? "liquid" : "dark"
        size: "small"
        darkGlass: true
        cityCode: String(root.widget?.wProps?.city ?? "BKK").toUpperCase().slice(0, 4)
        scale: root.fit
        transformOrigin: Item.TopLeft
        x: (root.width - width * scale) / 2
        y: (root.height - height * scale) / 2
        visible: root.width > 8 && root.height > 8
    }
}
