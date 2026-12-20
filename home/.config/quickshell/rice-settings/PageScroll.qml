import QtQuick
import "Style.js" as Ui

// Scrollable page body: put rows inside, they stack in a Column.
Item {
    id: ps
    default property alias content: col.data
    property alias column: col

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: Ui.gutter
        anchors.topMargin: 8
        contentWidth: width
        // Leave breathing room after the final control when the page scrolls.
        contentHeight: col.implicitHeight + 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Behavior on contentY {
            enabled: !flick.dragging && !flick.flicking
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(e) {
                const max = Math.max(0, flick.contentHeight - flick.height)
                flick.contentY = Math.max(0, Math.min(max, flick.contentY - e.angleDelta.y * Prefs.wheel))
            }
        }

        Column {
            id: col
            width: flick.width
            spacing: Ui.gap
        }
    }
}
