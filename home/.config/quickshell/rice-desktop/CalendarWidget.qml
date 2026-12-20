import QtQuick
import qs.ported.services as Shared

Item {
    id: cal
    property real bg: 1   // card background opacity (widget editor)
    property var pal: null
    readonly property color cFg: pal ? pal.fg : "#F6F5F4"
    property date now: new Date()
    property int off: 0
    property date selectedDate: new Date()
    readonly property string selectedKey: Shared.Events.formatDateKey(selectedDate)
    readonly property var selectedEvents: {
        const index = Shared.Events.rangeIndex
        return Shared.Events.getEvents(selectedKey)
    }
    readonly property color accent: pal ? pal.primary : "#F6F5F4"

    readonly property var days: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }
    function monthStart() { return new Date(now.getFullYear(), now.getMonth() + off, 1) }
    function title() { return monthStart().toLocaleDateString(Qt.locale("en_US"), "MMMM yyyy") }
    function cells() {
        const m = monthStart()
        const lead = (m.getDay() + 6) % 7
        const out = []
        for (let i = 0; i < 42; i++) {
            const c = new Date(m.getFullYear(), m.getMonth(), 1 - lead + i)
            out.push({ d: c.getDate(), date: c, key: Shared.Events.formatDateKey(c), cur: c.getMonth() === m.getMonth(), today: sameDay(c, now) })
        }
        return out
    }

    Timer { interval: 30000; running: true; repeat: true; onTriggered: cal.now = new Date() }

    Card { anchors.fill: parent; k: cal.bg; pal: cal.pal }

    Row {
        id: head
        x: 24
        y: 20
        width: parent.width - 48
        T {
            kind: "title"
            text: cal.title()
            font.pixelSize: 17
            font.bold: true
            color: cal.cFg
            width: parent.width - 76
            anchors.verticalCenter: parent.verticalCenter
        }
        Repeater {
            model: [{ g: "‹", d: -1 }, { g: "›", d: 1 }]
            delegate: Rectangle {
                width: 34
                height: 34
                radius: 17
                color: navMouse.containsMouse ? (cal.pal ? cal.pal.chipHover : Qt.rgba(1, 1, 1, 0.14)) : (cal.pal ? cal.pal.chip : Qt.rgba(1, 1, 1, 0.07))
                Behavior on color { ColorAnimation { duration: 140 } }
                T { anchors.centerIn: parent; text: modelData.g; font.pixelSize: 18; color: cal.cFg }
                MouseArea {
                    id: navMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    property bool sfxOwn: true
                    onClicked: { Sfx.play(modelData.d > 0 ? "page-next" : "page-prev"); cal.off += modelData.d }
                }
            }
        }
    }

    Grid {
        id: grid
        x: 24
        y: 72
        columns: 7
        columnSpacing: 0
        rowSpacing: 2
        readonly property real cellW: (cal.width - 48) / 7

        Repeater {
            model: cal.days
            delegate: Item {
                width: grid.cellW
                height: 24
                T { anchors.centerIn: parent; text: modelData; font.pixelSize: 12; color: cal.pal ? cal.pal.fg3 : "#8a8a8f" }
            }
        }
        Repeater {
            model: cal.cells()
            delegate: Item {
                id: dayCell
                readonly property bool selected: modelData.key === cal.selectedKey
                readonly property var events: {
                    const index = Shared.Events.rangeIndex
                    return Shared.Events.getEvents(modelData.key)
                }
                width: grid.cellW
                height: 26
                Rectangle {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    radius: 12
                    color: dayCell.selected || modelData.today ? cal.accent : "transparent"
                    opacity: dayCell.selected ? 1 : 0.3
                }
                T {
                    kind: "number"
                    anchors.centerIn: parent
                    text: modelData.d
                    font.pixelSize: 13
                    font.bold: modelData.today
                    color: dayCell.selected ? (cal.pal ? cal.pal.inkOn : "#0d0d0d") : (modelData.cur ? cal.cFg : (cal.pal ? cal.pal.fg4 : "#55555a"))
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: 4; height: 4; radius: 2
                    visible: dayCell.events.length > 0
                    color: dayCell.selected ? (cal.pal ? cal.pal.inkOn : "#0d0d0d") : cal.accent
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.selectedDate = modelData.date
                }
            }
        }
    }

    Column {
        id: agenda
        x: 24; y: grid.y + grid.height + 6
        width: parent.width - 48
        spacing: 2
        T {
            width: parent.width
            text: Qt.formatDate(cal.selectedDate, "ddd, d MMM")
            font.pixelSize: 10; font.bold: true
            color: cal.cFg
        }
        Flickable {
            width: parent.width
            height: Math.max(0, cal.height - agenda.y - 30)
            contentHeight: entries.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            Column {
                id: entries
                width: parent.width
                spacing: 2
                T {
                    visible: cal.selectedEvents.length === 0
                    width: parent.width
                    text: "Nothing planned"
                    font.pixelSize: 11
                    color: cal.pal ? cal.pal.fg2 : "#c8c8cc"
                }
                Repeater {
                    model: cal.selectedEvents
                    T {
                        required property var modelData
                        width: entries.width
                        text: [modelData.time || "All day", modelData.title].join(" · ")
                        font.pixelSize: 11
                        color: cal.cFg
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
