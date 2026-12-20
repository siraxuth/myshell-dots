pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.ported.services

Item {
    id: root

    required property ShellScreen screen
    anchors.fill: parent
    readonly property string screenName: screen?.name ?? ""
    property var widgetItems: []

    function refreshLayout(): void {
        const items = WidgetsPrefs.layoutFor(screenName);
        widgetItems = Array.isArray(items) ? items.slice() : [];
    }

    onScreenNameChanged: refreshLayout()
    Component.onCompleted: refreshLayout()

    Connections {
        target: WidgetsPrefs
        function onLayoutReady(screenName: string): void {
            if (screenName === root.screenName)
                root.refreshLayout();
        }
        function onLayoutChanged(screenName: string): void {
            if (screenName === root.screenName)
                root.refreshLayout();
        }
    }

    Repeater {
        model: root.widgetItems

        Item {
            id: widgetHost

            required property var modelData
            required property int index

            readonly property var widgetPosition: WidgetRegistry.positionFor(modelData, root.width, root.height, root.screen.name)
            readonly property var widgetSize: WidgetRegistry.sizeFor(modelData, root.width, root.height)
            x: widgetPosition.x
            y: widgetPosition.y
            width: modelData.wProps?.stretchWidth || modelData.wStretchWidth || modelData.stretchWidth ? root.width : widgetSize.width
            height: modelData.wProps?.stretchHeight || modelData.wStretchHeight || modelData.stretchHeight ? root.height : widgetSize.height
            visible: modelData.enabled !== false
            z: index

            Widget {
                anchors.fill: parent
                widget: widgetHost.modelData
                screen: root.screen
            }
        }
    }
}
