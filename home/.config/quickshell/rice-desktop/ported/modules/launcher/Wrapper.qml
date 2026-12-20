pragma ComponentBehavior: Bound

import QtQuick
import Shadow.Config
import qs.ported.services
import qs.ported.components
import qs.ported.modules.launcher.services

Item {
    id: root

    required property ScreenState screenState
    required property var panels

    readonly property bool shouldBeActive: screenState.launcher && Config.launcher.enabled

    readonly property var dock: ShellState.componentsFor(screenState.modelData)?.dockPanel
    readonly property bool floating: !!(dock?.visible && dock.floatingLauncher)
    readonly property real clearance: floating ? (dock.edge === "bottom" ? dock.depth + (dock.joined ? 0 : 12) : 12) : 0
    readonly property real maxHeight: {
        let max = parent.height + Tokens.padding.extraLarge - clearance - (floating ? 36 : 0);
        if (screenState.dashboard)
            max -= panels.dashboard.nonAnimHeight;
        return max;
    }

    readonly property real slideOffset: (-implicitHeight - 5) * offsetScale
    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive)
            implicitHeight = Qt.binding(() => content.implicitHeight);
        else
            implicitHeight = implicitHeight; // Break binding during close anim
    }

    visible: offsetScale < 1
    anchors.bottomMargin: floating ? clearance - 10 * offsetScale : slideOffset
    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth || 630 // Hard coded fallback for first open
    opacity: 1 - offsetScale

    Component.onCompleted: Qt.callLater(() => Apps) // Load apps on init

    Behavior on offsetScale {
        Anim {}
    }

    Rectangle {
        visible: root.floating
        anchors.fill: parent
        radius: 24
        color: Colours.palette.m3surface
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3onSurface, 0.14)
    }
    Loader {
        id: content

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        active: root.shouldBeActive || root.visible

        sourceComponent: Content {
            screenState: root.screenState
            panels: root.panels
            maxHeight: root.maxHeight
        }
    }
}
