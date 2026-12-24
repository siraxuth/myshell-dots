pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Io
import Shadow.Config
import qs.ported.services as Services
import qs.ported.utils as Utils

Item {
    id: wing
    readonly property bool over: wingHover.hovered
    HoverHandler { id: wingHover }
    required property var dock
    required property bool start
    readonly property bool vert: dock.vert
    readonly property bool spaces: start !== (dock.dc.swapSides === true)
    readonly property int span: vert ? dock.screen.height : dock.screen.width
    readonly property int budget: spaces ? Math.min(420, Math.max(290, Math.floor(span * .23))) : Math.min(520, Math.max(vert ? 306 : 362, Math.floor(span * .28)))
    readonly property bool enabledGroup: dock.standalone && (spaces ? dock.dc.workspaces !== false : (dock.dc.tray !== false && SystemTray.items.values.length > 0) || dock.dc.clock !== false || status.span > 0)
    readonly property int extent: enabledGroup ? Math.min(budget, (vert ? group.implicitHeight : group.implicitWidth) + 60) : 0
    width: vert ? 58 : extent
    height: vert ? extent : 58
    x: vert ? (dock.edge === "left" ? 0 : parent.width-width) : start ? 0 : parent.width-width
    y: vert ? (start ? 0 : parent.height-height) : dock.edge === "top" ? 0 : parent.height-height
    visible: enabledGroup && dock.shown
    readonly property var monitor: Services.Hypr.monitorFor(dock.screen)
    readonly property int current: monitor?.activeWorkspace?.id ?? 1
    readonly property int windowSize: Math.max(1,Math.min(10,Math.floor((budget-60)/30)))
    FileView {
        id: orderFile
        path: wing.spaces && wing.enabledGroup ? Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/"
            + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/vela-order" : ""
        watchChanges: true
        // Keep the last complete order while an atomic replacement is loading.
        property var ids: []
        onLoaded: ids = text().trim().split(/\s+/).map(Number).filter(id => id > 0)
        onFileChanged: reload()
    }
    readonly property var localSpaces: {
        if (!spaces || !enabledGroup || !monitor) return []
        const order = orderFile.ids
        const rank = id => order.includes(id) ? order.indexOf(id) : order.length + id
        return Services.Hypr.workspaces.values.filter(w => w.id > 0 && w.monitor === monitor)
            .map(w => w.id).sort((a,b) => rank(a)-rank(b))
    }
    // ActiveWorkspace can change one event before the new workspace is listed.
    // Retain the previous scroll position until both agree.
    readonly property int currentSlot: localSpaces.indexOf(current)
    readonly property int visibleSlots: Math.min(windowSize, localSpaces.length)
    property int firstSlot: 0
    function alignSlots() {
        if (currentSlot < 0) return
        firstSlot = Math.max(0, Math.min(localSpaces.length - windowSize,
            currentSlot - Math.floor(windowSize / 2)))
    }
    onLocalSpacesChanged: Qt.callLater(alignSlots)
    onCurrentSlotChanged: Qt.callLater(alignSlots)
    onWindowSizeChanged: Qt.callLater(alignSlots)
    function focusLocal(id) {
        if (id === undefined || !localSpaces.includes(id)) return
        dock.dismissPanels()
        Services.Hypr.focusWorkspace(id)
    }
    // A touchpad scroll emits a stream of wheel events, including inertia.
    // Keep the latch outside the delegate so changing slots cannot reset it.
    property bool scrollTaken: false
    Timer { id: scrollIdle; interval: 220; onTriggered: wing.scrollTaken = false }
    function scrollLocal(event) {
        const delta = event.pixelDelta.y || event.angleDelta.y
        if (event.phase === Qt.ScrollBegin) scrollTaken = false
        if (!delta || event.phase === Qt.ScrollMomentum) return
        if (event.pixelDelta.y || event.phase !== Qt.NoScrollPhase || Math.abs(delta) < 120) {
            scrollIdle.restart()
            if (scrollTaken) return
            scrollTaken = true
        }
        stepLocal(delta)
    }
    function stepLocal(delta) {
        const index = localSpaces.indexOf(current)
        if (index >= 0 && delta) focusLocal(localSpaces[index + (delta > 0 ? -1 : 1)])
    }
    readonly property var trayList: !spaces && enabledGroup && dock.dc.tray !== false ? SystemTray.items.values.filter(i => i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id)) : []
    Rectangle {
        anchors.fill: parent
        anchors.margins: 5
        radius: 18
        visible: !wing.dock.joined
        color: wing.dock.panelColor
    }
    DockCurve {
        visible: wing.dock.joined && !wing.dock.merged
        anchors.fill: parent
        edge: wing.dock.edge
        fill: wing.dock.panelColor
        sweep: 20
        inset: wing.dock.seam
    }
    Grid {
        id: group
        anchors.centerIn: parent
        columns: wing.vert ? 1 : 16
        spacing: 2
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        Item {
            id: viewport
            visible: wing.spaces && wing.visibleSlots > 0
            readonly property int length: Math.max(0, wing.visibleSlots * 30 - 2)
            width: wing.vert ? 28 : length
            height: wing.vert ? length : 28
            clip: true
            Item {
                width: wing.vert ? 28 : wing.localSpaces.length * 30
                height: wing.vert ? wing.localSpaces.length * 30 : 28
                property real scroll: wing.firstSlot * 30
                Behavior on scroll {
                    enabled: wing.visible && !Look.lite
                    NumberAnimation { duration: 185; easing.type: Easing.OutCubic }
                }
                x: wing.vert ? 0 : -scroll
                y: wing.vert ? -scroll : 0
                Repeater {
                    model: wing.localSpaces.length
                    delegate: Rectangle {
                        id: space
                        required property int index
                        readonly property int modelData: wing.localSpaces[index] ?? -1
                        x: wing.vert ? 0 : index * 30
                        y: wing.vert ? index * 30 : 0
                        Behavior on color { ColorAnimation { duration: 120 } }
                        readonly property bool selected: wing.current === modelData
                        readonly property bool occupied: Services.Hypr.workspaces.values.some(w=>w.id === modelData && w.toplevels.values.length>0)
                        width: 28; height: 28; radius: 10
                        color: selected ? Look.accent : wsMouse.containsMouse ? "#38ffffff" : occupied ? "#14ffffff" : "transparent"
                        T {
                            anchors.centerIn: parent
                            text: space.index + 1
                            color: space.selected ? "#13131a" : space.occupied ? "#f4f4f9" : "#999dab"
                            font.pixelSize: 13; font.bold: space.selected
                        }
                        MouseArea {
                            id: wsMouse
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: wing.focusLocal(space.modelData)
                            onWheel: e => wing.scrollLocal(e)
                        }
                    }
                }
            }
        }
        Grid {
            id: trayArea
            visible: wing.trayList.length > 0
            columns: wing.vert ? 1 : 2
            readonly property int room: wing.budget - 64 - status.span - (timeBox.visible ? (wing.vert ? timeBox.height : timeBox.width) : 0)
            readonly property int slotsAvailable: Math.max(2, Math.floor(room / 28))
            readonly property bool overflow: wing.trayList.length > slotsAvailable
            readonly property int pageSize: overflow ? slotsAvailable - 1 : slotsAvailable
            readonly property int pages: Math.max(1, Math.ceil(wing.trayList.length / pageSize))
            property int page: 0
            readonly property int offset: Math.min(page, pages - 1) * pageSize
            onPagesChanged: page = Math.min(page, pages - 1)
            function advance(step) {
                wing.dock.popup.dismiss()
                page = (page + pages + step) % pages
            }
            WheelHandler {
                enabled: trayArea.overflow
                onWheel: event => trayArea.advance((event.angleDelta.y || event.angleDelta.x) > 0 ? -1 : 1)
            }
            Rectangle {
                visible: trayArea.overflow
                width: 28; height: 28; radius: 9
                color: more.containsMouse ? "#36ffffff" : "#14ffffff"
                Accessible.role: Accessible.Button
                Accessible.name: "Tray page " + (trayArea.page + 1) + " of " + trayArea.pages
                MIcon { anchors.centerIn: parent; size: 16; name: wing.vert ? "expand_more" : "chevron_right"; glyph: wing.vert ? "⌄" : "›" }
                MouseArea {
                    id: more
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: wing.dock.popup.present(parent, "Tray  " + (trayArea.page + 1) + " / " + trayArea.pages, 0, null)
                    onExited: wing.dock.popup.release(parent)
                    onClicked: event => trayArea.advance(event.button === Qt.RightButton ? -1 : 1)
                }
            }
            Item {
                // Keep the page button and clock stationary even on a short last page.
                readonly property int length: Math.min(trayArea.pageSize, wing.trayList.length) * 28
                width: wing.vert ? 28 : length
                height: wing.vert ? length : 28
                Grid {
                    columns: wing.vert ? 1 : trayArea.pageSize
                    Repeater {
                        model: wing.trayList.slice(trayArea.offset, trayArea.offset + trayArea.pageSize)
                        delegate: Rectangle {
                            id: trayIcon
                            required property int index
                            required property var modelData
                            width: 28; height: 28; radius: 9
                            color: trayMouse.containsMouse ? "#24ffffff" : "transparent"
                            Image {
                                id: image
                                anchors.centerIn: parent; width: 18; height: 18
                                sourceSize: Qt.size(24,24)
                                source: Utils.Icons.getTrayIcon(trayIcon.modelData.id,trayIcon.modelData.icon)
                                fillMode: Image.PreserveAspectFit
                            }
                            T { anchors.centerIn: parent; visible: image.status !== Image.Ready; text: (trayIcon.modelData.title || trayIcon.modelData.id || "?").slice(0,1) }
                            MouseArea {
                                id: trayMouse
                                onEntered: {
                                    const app = trayIcon.modelData
                                    wing.dock.popup.present(trayIcon, app.tooltipTitle || app.title || app.id || "Tray", 0, null, app.hasMenu ? "traymenu" + wing.trayList.indexOf(app) : "")
                                }
                                onExited: wing.dock.popup.release(trayIcon)
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onClicked: e=>{
                                    wing.dock.popup.dismiss()
                                    const item=trayIcon.modelData
                                    if ((e.button === Qt.RightButton || item.onlyMenu) && item.hasMenu) {
                                        const pos=mapToItem(wing.dock.contentItem,e.x,e.y)
                                        item.display(wing.dock,Math.round(pos.x),Math.round(pos.y))
                                    } else if (e.button===Qt.MiddleButton) item.secondaryActivate()
                                    else item.activate()
                                }
                            }
                        }
                    }
                }
            }
        }
        DockStatus {
            id: status
            dock: wing.dock
            visible: !wing.spaces && span > 0
        }
        Rectangle {
            id: timeBox
            visible: !wing.spaces && wing.dock.dc.clock !== false
            width: wing.vert ? 46 : 82; height: wing.vert ? 40 : 36; radius: 10
            color: timeMouse.containsMouse ? "#20ffffff" : "transparent"
            Column {
                anchors.centerIn: parent
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: timeBox.visible ? Services.Time.format(wing.vert ? "hh:mm" : GlobalConfig.bar.clock.showSeconds ? "hh:mm:ss" : "hh:mm") : ""
                    font.pixelSize: wing.vert ? 12 : 14; font.bold: true
                }
                T {
                    visible: wing.dock.dc.date !== false && !wing.vert
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: timeBox.visible ? Services.Time.format("ddd d MMM") : ""
                    font.pixelSize: 11; color: "#c6cad5"
                }
            }
            MouseArea {
                id: timeMouse
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const dash = wing.dock.parts?.rootWindow?.shadowDashboard
                    if (!dash) return
                    if (dash.open) dash.close()
                    else { wing.dock.dismissPanels(); dash.show("dashboard",false) }
                }
            }
        }
    }
}
