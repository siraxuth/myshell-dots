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
    readonly property bool floating: !!(dock && (dock.visible ? dock.floatingLauncher : dock.launcherBlur))
    readonly property bool blur: floating && dock.launcherBlur
    readonly property bool curved: floating && dock.joined && dock.dc.launcherMode === "classic"
    readonly property string launchEdge: floating && dock.visible ? dock.edge : "bottom"
    readonly property bool sideDock: launchEdge === "left" || launchEdge === "right"
    readonly property real clearance: floating ? (dock.visible ? dock.depth + (curved ? 6 : 14) : 14) : 0
    readonly property real launchGap: floating ? clearance - 24 * offsetScale : 0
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
    anchors.bottomMargin: floating ? launchGap : slideOffset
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
        radius: root.curved ? 30 : 24
        color: Qt.alpha(root.curved ? root.dock.baseTone : Colours.palette.m3surface, root.blur ? 0.79 : 1)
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
