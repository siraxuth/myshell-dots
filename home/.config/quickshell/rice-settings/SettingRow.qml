import QtQuick
import "Style.js" as Ui

Rectangle {
    id: row
    property string label: ""
    property string desc: ""
    property real reserved: 0
    readonly property real textW: Math.max(40, width - 32 - reserved)
    width: parent ? parent.width : 400
    height: Ui.row
    radius: Ui.radius
    color: Ui.panel
    border.width: 1
    border.color: Ui.line

    Column {
        anchors.left: parent.left
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        T { text: row.label; font.pixelSize: Ui.body; font.weight: Font.Medium; width: Math.min(implicitWidth, row.textW); elide: Text.ElideRight }
        T { kind: "reading"; text: row.desc; visible: row.desc.length > 0; color: Ui.muted; font.pixelSize: Ui.caption; width: Math.min(implicitWidth, row.textW); elide: Text.ElideRight }
    }
}