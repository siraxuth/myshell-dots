import QtQuick
import "Style.js" as Ui

Row {
    id: seg
    property var options: []
    property string current: ""
    signal chosen(string value)
    spacing: 4

    Repeater {
        model: seg.options
        delegate: Rectangle {
            width: segText.implicitWidth + 26
            height: 36
            radius: 9
            color: seg.current === modelData.value ? Ui.accent : (segMouse.containsMouse ? Ui.hover : Ui.rail)
            border.width: 1
            border.color: Ui.line
            Behavior on color { ColorAnimation { duration: 140 } }
            T {
                id: segText
                anchors.centerIn: parent
                text: modelData.label
                font.pixelSize: 14
                color: seg.current === modelData.value ? Ui.onAccent : Ui.ink
            }
            MouseArea {
                id: segMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: seg.chosen(modelData.value)
            }
        }
    }
}
