import QtQuick

Rectangle {
    property real percentage: 0
    readonly property real fraction: Number.isFinite(percentage) ? Math.max(0, Math.min(100, percentage)) / 100 : 0
    anchors.bottom: parent.bottom
    width: parent.width
    height: parent.height * fraction
    visible: fraction > 0
    Behavior on height { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
}
