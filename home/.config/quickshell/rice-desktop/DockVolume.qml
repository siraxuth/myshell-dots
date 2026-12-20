pragma ComponentBehavior: Bound
import QtQuick
import qs.ported.services as Services
import qs.ported.utils as Utils

Rectangle {
    id: volume
    required property var dock
    width: 34
    height: 34
    radius: 11
    color: mouse.containsMouse || dock.popup.target === volume ? "#24ffffff" : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: Services.Audio.muted ? "Muted" : "Volume " + Math.round(Services.Audio.volume * 100) + "%"
    MIcon {
        anchors.centerIn: parent
        size: 19
        name: Utils.Icons.getVolumeIcon(Services.Audio.volume, Services.Audio.muted)
        glyph: Services.Audio.muted ? "" : Services.Audio.volume > 0.5 ? "" : ""
        color: Services.Audio.muted ? "#f4aca8" : "#f4f4f7"
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onEntered: volume.dock.popup.present(volume, "Volume", 0, null, "audio")
        onExited: volume.dock.popup.release(volume)
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                volume.dock.popup.present(volume, "Volume", 0, null, "audio")
                volume.dock.popup.ready = true
            } else if (Services.Audio.sink?.audio) {
                Services.Audio.sink.audio.muted = !Services.Audio.muted
            }
        }
        onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x
            if (delta > 0) Services.Audio.incrementVolume()
            else if (delta < 0) Services.Audio.decrementVolume()
        }
    }
}
