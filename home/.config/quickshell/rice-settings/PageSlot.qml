import QtQuick
import "Style.js" as Ui

// One settings page. Material "fade through": the old page fades away quickly,
// then the new one fades in while it grows slightly and rises into place.
Item {
    id: slot
    property int idx: 0
    property int cur: 0
    readonly property bool on: idx === cur
    default property alias content: inner.data
    // Backport of Shadow V3.57: create a page on first use or when search needs it.
    property Component page: null
    property var nav: null
    property bool seen: false
    onOnChanged: if (on) seen = true
    Component.onCompleted: if (on) seen = true

    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    visible: inner.opacity > 0.01
    enabled: on
    z: on ? 1 : 0

    Item {
        id: inner
        width: parent.width
        height: parent.height
        opacity: slot.on ? 1 : 0
        scale: slot.on ? 1 : (slot.idx < slot.cur ? 0.995 : 0.995)
        y: slot.on ? 0 : 6
        transformOrigin: Item.Top
        Loader {
            anchors.fill: parent
            active: slot.page !== null && (slot.on || slot.seen || !!(slot.nav && slot.nav.searchWanted))
            asynchronous: !slot.on
            sourceComponent: slot.page
            onLoaded: {
                slot.seen = true
                if (slot.nav) slot.nav.pageLoaded()
            }
        }
        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: slot.on ? 0 : 0 }
                NumberAnimation { duration: slot.on ? 150 : 70; easing.type: slot.on ? Easing.OutCubic : Easing.InCubic }
            }
        }
        Behavior on scale {
            SequentialAnimation {
                PauseAnimation { duration: slot.on ? 0 : 0 }
                NumberAnimation { duration: slot.on ? 180 : 70; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
            }
        }
        Behavior on y {
            SequentialAnimation {
                PauseAnimation { duration: slot.on ? 0 : 0 }
                NumberAnimation { duration: slot.on ? 180 : 70; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
            }
        }
    }
}
