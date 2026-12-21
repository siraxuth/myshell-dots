pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Shadow.Config
import qs.ported.services
import qs.ported.components.containers
import qs.ported.modules.bar as Bar

Scope {
    id: root

    required property ShellScreen screen
    required property Bar.BarWrapper bar

    readonly property string position: bar.position
    readonly property var dock: ShellState.componentsFor(screen)?.dockPanel
    function reserve(edge, base) {
        return dock?.needsSpace && (dock.joined || !dock.held) && dock.edge === edge ? Math.max(base, dock.depth + 5) : base;
    }

    ExclusionZone {
        anchors.left: true
        exclusiveZone: root.reserve("left", root.position === "left" ? root.bar.exclusiveZone : contentItem.Config.border.thickness)
    }

    ExclusionZone {
        anchors.top: true
        exclusiveZone: root.reserve("top", root.position === "top" ? root.bar.exclusiveZone : contentItem.Config.border.thickness)
    }

    ExclusionZone {
        anchors.right: true
        exclusiveZone: root.reserve("right", root.position === "right" ? root.bar.exclusiveZone : contentItem.Config.border.thickness)
    }

    ExclusionZone {
        anchors.bottom: true
        exclusiveZone: root.reserve("bottom", root.position === "bottom" ? root.bar.exclusiveZone : contentItem.Config.border.thickness)
    }

    component ExclusionZone: StyledWindow {
        screen: root.screen
        name: "border-exclusion"
        mask: Region {}
        implicitWidth: 1
        implicitHeight: 1
    }
}
