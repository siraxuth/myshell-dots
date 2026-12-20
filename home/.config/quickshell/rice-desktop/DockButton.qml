import QtQuick
Rectangle {
    id: button
    required property string glyph
    required property var popup
    required property string hint
    property bool selected: false
    signal pressed()
    width: 38; height: 38; radius: 12
    color: selected ? Look.accent : mouse.containsMouse ? "#30ffffff" : "#12ffffff"
    T { anchors.centerIn: parent; text: button.glyph; font.pixelSize: 15; color: button.selected ? "#101218" : "#fafafa" }
    MouseArea {
        id: mouse
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onEntered: if (button.hint) button.popup.present(button, button.hint, 0, null)
        onExited: if (button.hint) button.popup.release(button)
        onClicked: {
            if (button.hint) button.popup.dismiss()
            button.pressed()
        }
    }
}
