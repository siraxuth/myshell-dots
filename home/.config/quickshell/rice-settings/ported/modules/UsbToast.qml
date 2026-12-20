import QtQuick
import Shadow
import qs.ported.services

Item {
    id: root

    required property var usbService
    property double lastToastTime: 0
    property int toastDebounceMs: 400

    function deviceIcon(device, connected): string {
        const iconMap = {
            keyboard: { on: "keyboard", off: "keyboard_off" },
            mouse: { on: "mouse", off: "mouse_lock_off" },
            storage: { on: "usb", off: "usb_off" },
            audio: { on: "Media_Output", off: "Media_Output_Off" },
            video: { on: "videocam", off: "videocam_off" },
            hid: { on: "usb", off: "usb_off" },
            gamepad: { on: "videogame_asset", off: "videogame_asset_off" },
            phone: { on: "mobile_hand", off: "mobile_hand_off" },
            default: { on: "usb", off: "usb_off" }
        };
        const type = String(device?.type || "").toLowerCase();
        const icons = iconMap[type] || iconMap.default;
        return connected ? icons.on : icons.off;
    }

    function show(device, connected): bool {
        if (!UsbPrefs.usbNotifications)
            return false;
        if (connected && !UsbPrefs.usbConnectedToast)
            return false;
        if (!connected && !UsbPrefs.usbDisconnectedToast)
            return false;

        const now = Date.now();
        if (connected && now - lastToastTime < toastDebounceMs)
            return false;
        lastToastTime = now;

        const title = connected ? qsTr("Device Connected") : qsTr("Device Disconnected");
        const subtitle = (device.name || qsTr("USB Device")) + " • " + (device.type || "USB");
        Toaster.toast(title, subtitle, root.deviceIcon(device, connected));
        return true;
    }

    Component.onCompleted: Qt.callLater(() => {
        if (UsbPrefs.usbServiceToast)
            Toaster.toast(qsTr("USB monitor"), qsTr("Service active"), "usb");
    })

    Connections {
        target: root.usbService

        function onDeviceConnected(device): void {
            root.show(device, true);
        }

        function onDeviceDisconnected(device): void {
            root.show(device, false);
        }
    }
}
