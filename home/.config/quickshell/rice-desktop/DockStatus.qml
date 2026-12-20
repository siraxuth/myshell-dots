pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import qs.ported.services as Services
import qs.ported.utils as Utils

Grid {
    id: group
    required property var dock
    columns: dock.vert ? 1 : 5
    spacing: 1
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter
    readonly property int span: dock.vert ? implicitHeight : implicitWidth
    readonly property bool charging: [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(UPower.displayDevice.state)
    readonly property int percent: Math.round(UPower.displayDevice.percentage * 100)
    Repeater {
        model: ["network", "bluetooth", "battery"]
        delegate: Rectangle {
            id: control
            required property string modelData
            readonly property bool battery: modelData === "battery"
            readonly property bool wifi: modelData === "network"
            readonly property string title: battery ? "Battery " + group.percent + "%" : wifi ? "Wi-Fi" : "Bluetooth"
            visible: group.dock.dc[wifi ? "wifi" : modelData] !== false
            width: battery && !group.dock.vert ? 57 : 32
            height: 34
            radius: 11
            color: hit.containsMouse || group.dock.popup.target === control ? "#24ffffff" : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: title
            Row {
                anchors.centerIn: parent
                spacing: 1
                MIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 18
                    name: {
                        if (control.battery) return Utils.Icons.getBatteryIcon(UPower.displayDevice.percentage, group.charging)
                        if (control.wifi) return Services.Nmcli.active ? Utils.Icons.getNetworkIcon(Services.Nmcli.active.strength ?? 0) : "wifi_off"
                        if (!Bluetooth.defaultAdapter?.enabled) return "bluetooth_disabled"
                        return Bluetooth.devices.values.some(d => d.connected) ? "bluetooth_connected" : "bluetooth"
                    }
                    glyph: control.battery ? "" : control.wifi ? "" : ""
                    color: control.battery && group.charging ? "#a6e4be" : control.battery && group.percent <= 15 ? "#ffaba6" : "#f4f4f7"
                }
                T {
                    visible: control.battery && !group.dock.vert
                    anchors.verticalCenter: parent.verticalCenter
                    text: group.percent + "%"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function showPanel() { group.dock.popup.present(control, control.title, 0, null, control.modelData) }
                onEntered: showPanel()
                onExited: group.dock.popup.release(control)
                onClicked: { showPanel(); group.dock.popup.ready = true }
            }
        }
    }
    Rectangle {
        id: language
        visible: group.dock.dc.language !== false
        width: 34; height: 34; radius: 10
        color: input.containsMouse ? "#30ffffff" : "#14ffffff"
        readonly property string code: Services.Hypr.kbLayout.toUpperCase()
        Accessible.role: Accessible.Button
        Accessible.name: Services.Hypr.kbLayoutFull
        T {
            anchors.centerIn: parent
            text: language.code === "US" || language.code === "GB" ? "EN" : language.code || "–"
            font.pixelSize: 12; font.weight: Font.DemiBold
            width: 30; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
        }
        MouseArea {
            id: input
            anchors.fill: parent; hoverEnabled: true
            cursorShape: Services.Hypr.canSwitchKbLayout ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: group.dock.popup.present(language, Services.Hypr.kbLayoutFull, 0, null)
            onExited: group.dock.popup.release(language)
            onClicked: { group.dock.popup.dismiss(); Services.Hypr.cycleKbLayout() }
        }
    }
    DockVolume { dock: group.dock; visible: group.dock.dc.volume !== false }
}
