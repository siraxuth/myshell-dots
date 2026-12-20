pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.services

RowLayout {
    id: root

    required property var lock

    spacing: Tokens.spacing.largeIncreased * 2

    Component {
        id: detailsPanel
        ColumnLayout {

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: Tokens.spacing.medium

        Loader {
            Layout.fillWidth: true
            active: LockLook.get("weather", true)
            visible: active
            sourceComponent: WeatherInfo { rootHeight: root.height }
        }

        Fetch {
            Layout.fillWidth: true
            rootHeight: root.height
        }

        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            active: LockLook.get("media", true)
            visible: active
            sourceComponent: Media { lock: root.lock }
        }
    }
    }

    Loader {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.fillHeight: true
        active: LockLook.get("layout","center") !== "left"
        visible: active
        sourceComponent: detailsPanel
    }
    Center {
        lock: root.lock
    }

    Loader {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.fillHeight: true
        active: LockLook.get("layout","center") === "left"
        visible: active
        sourceComponent: detailsPanel
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: Tokens.spacing.medium

        Loader {
            Layout.fillWidth: true
            active: LockLook.get("resources", true)
            visible: active
            sourceComponent: Resources {}
        }

        StyledRect {
            visible: LockLook.get("notifications", true)
            Layout.fillWidth: true
            Layout.fillHeight: true

            bottomRightRadius: Tokens.rounding.extraLarge
            radius: Tokens.rounding.medium
            color: Colours.tPalette.m3surfaceContainer

            NotifDock {
                lock: root.lock
            }
        }
    }
}
