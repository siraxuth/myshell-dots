import QtQuick
import "Style.js" as Ui

Rectangle {
    id: sw
    property bool checked: false
    signal toggled(bool value)
    readonly property bool sfxOwn: true     // its own on/off sound, not the click
    width: 44
    height: 24
    radius: 12
    color: sw.checked ? Ui.accent : Ui.line
    Behavior on color { ColorAnimation { duration: 150 } }

    Rectangle {
        width: 18
        height: 18
        radius: 9
        y: 3
        x: sw.checked ? 23 : 3
        color: sw.checked ? Ui.onAccent : Ui.muted
        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: { Sfx.play(sw.checked ? "switch-off" : "switch-on"); sw.toggled(!sw.checked) }
    }
}
