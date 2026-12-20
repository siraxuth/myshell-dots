pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.ported.services

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: window

        required property ShellScreen modelData

        screen: modelData
        color: "transparent"
        surfaceFormat.opaque: false

        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        WidgetRuntime {
            screen: window.modelData
        }
    }
}
