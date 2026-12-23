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
        if (!dock?.needsSpace || (!dock.joined && dock.held) || dock.edge !== edge)
            return base;
        return Math.max(base, dock.depth + 5) + (recommit.running ? 1 : 0);
    }

    // Recommit the layer only when the compositor lost its reservation on wake.
    readonly property int actual: dock?.monitor?.lastIpcObject?.reserved?.[["left","top","right","bottom"].indexOf(dock?.edge)] ?? -1
    readonly property bool missing: !!dock?.needsSpace && (dock.joined || !dock.held)
        && actual >= 0 && actual < dock.depth + 5
    onMissingChanged: if (missing) verify.restart()
    Timer {
        id: verify
        interval: 350
        onTriggered: if (root.missing) recommit.start()
    }
    Timer { id: recommit; interval: 60 }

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
