pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.ported.utils

Singleton {
    id: root

    property bool usbServiceToast: false
    property bool usbConnectedToast: true
    property bool usbDisconnectedToast: true
    property bool usbNotifications: true
    property bool loaded: false

    readonly property FileView file: FileView {
        path: `${Paths.config}/usb-notifications.json`
        watchChanges: true
        printErrors: false

        onLoaded: root.load(text())
        onLoadFailed: error => {
            root.loaded = true;
            if (error !== FileViewError.FileNotFound)
                console.warn(`[UsbPrefs] Could not load preferences: ${FileViewError.toString(error)}`);
        }
    }

    function load(raw: string): void {
        root.loaded = false;
        if (raw && raw.trim().length > 0) {
            try {
                const data = JSON.parse(raw);
                if (typeof data.usbServiceToast === "boolean")
                    root.usbServiceToast = data.usbServiceToast;
                if (typeof data.usbConnectedToast === "boolean")
                    root.usbConnectedToast = data.usbConnectedToast;
                if (typeof data.usbDisconnectedToast === "boolean")
                    root.usbDisconnectedToast = data.usbDisconnectedToast;
                if (typeof data.usbNotifications === "boolean")
                    root.usbNotifications = data.usbNotifications;
            } catch (e) {
                console.warn("[UsbPrefs] Invalid preference file:", e);
            }
        }
        root.loaded = true;
    }

    function save(): void {
        if (!root.loaded)
            return;
        file.setText(JSON.stringify({
            usbServiceToast: root.usbServiceToast,
            usbConnectedToast: root.usbConnectedToast,
            usbDisconnectedToast: root.usbDisconnectedToast,
            usbNotifications: root.usbNotifications
        }, null, 2));
    }

    onUsbServiceToastChanged: save()
    onUsbConnectedToastChanged: save()
    onUsbDisconnectedToastChanged: save()
    onUsbNotificationsChanged: save()
}
