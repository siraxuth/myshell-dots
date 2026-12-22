import QtQuick
import "Style.js" as Ui

Column {
    id: glass
    required property var ctl
    readonly property var prefs: ctl.dst.dock ?? ({})
    readonly property bool linked: prefs.sharedGlass === true
    width: parent.width
    spacing: Ui.gap
    ToggleRow {
        label: "Match screen border, Dock and Dashboard"
        desc: "Use one color and transparency on all displays, including Launcher"
        checked: glass.linked
        onToggled: v => glass.ctl.dset("dock","sharedGlass",v ? "on" : "off")
    }
    ToggleRow {
        visible: glass.linked
        label: "Shared blur"
        desc: glass.ctl.flat ? "Effects are paused by Lite or gaming mode" : "Blur the desktop behind the whole set"
        checked: glass.prefs.blur !== false
        onToggled: v => glass.ctl.dset("dock","blur",v ? "on" : "off")
    }
    SliderRow {
        visible: glass.linked
        label: "Shared opacity"
        desc: value >= 100 ? "Lower opacity to see the blur" : "Lower values show more of the desktop"
        from: 20; to: 100; step: 1; unit: "%"
        value: Math.round(Number(glass.prefs.opacity ?? 0.70) * 100)
        onCommitted: v => glass.ctl.dset("dock","opacity",Number((v / 100).toFixed(2)))
    }
}
