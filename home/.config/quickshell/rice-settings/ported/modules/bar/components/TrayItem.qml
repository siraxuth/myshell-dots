pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray
import Shadow.Config
import qs.ported.components.effects
import qs.ported.services
import qs.ported.utils

MouseArea {
    id: root

    required property SystemTrayItem modelData
    required property int index

    acceptedButtons: Qt.LeftButton | Qt.RightButton
    hoverEnabled: true
    implicitWidth: Tokens.font.body.small.pointSize * 2
    implicitHeight: Tokens.font.body.small.pointSize * 2

    onClicked: event => {
        if (event.button === Qt.LeftButton)
            modelData.activate();
        else
            modelData.secondaryActivate();
    }

    ColouredIcon {
        id: icon

        anchors.fill: parent
        source: Icons.getTrayIcon(root.modelData.id, root.modelData.icon)
        colour: Colours.palette.m3secondary
        layer.enabled: Config.bar.tray.recolour
    }
}
