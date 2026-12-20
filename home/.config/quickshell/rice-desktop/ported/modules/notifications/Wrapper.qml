import QtQuick
import qs.ported.components

// Notification rendering is owned by Vela Shell's notification service.
// Keep layout references while removing the old content and its service tree.
Item {
    required property ScreenState screenState
    required property Item sidebarPanel
    required property bool utilitiesOnTop
    required property bool mirrored
    property var osdPanel
    property var sessionPanel
    property var utilitiesPanel
    visible: false
    implicitWidth: 0
    implicitHeight: 0
}
