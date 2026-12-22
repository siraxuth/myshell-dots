pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.ported.components
import qs.ported.services

Item {
    id: root

    required property ScreenState screenState
    required property color surfaceColor

    readonly property bool needsKeyboard: screenState.capture
    readonly property bool shouldBeActive: screenState.capture
    property real offsetScale: shouldBeActive ? 0 : 1

    visible: offsetScale < 1
    anchors.topMargin: (-implicitHeight - 5) * offsetScale
    width: implicitWidth
    height: implicitHeight
    implicitHeight: content.implicitHeight
    implicitWidth: Math.min(620, parent.width > 0 ? parent.width : 620)
    opacity: 1 - offsetScale

    Connections {
        target: root.screenState
        function onCaptureChanged(): void {
            if (!root.screenState.capture && !CaptureSession.dispatching)
                CaptureSession.discardSession();
        }
    }

    Behavior on offsetScale {
        enabled: !CaptureSession.dispatching
        NumberAnimation { duration: root.shouldBeActive ? 85 : 70; easing.type: Easing.OutCubic }
    }

    Loader {
        id: content

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: parent.width

        active: root.shouldBeActive || root.visible

        sourceComponent: Content {
            surfaceColor: root.surfaceColor
            screenState: root.screenState
        }
    }
}
