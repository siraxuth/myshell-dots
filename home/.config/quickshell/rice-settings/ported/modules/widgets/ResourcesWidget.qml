pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.services
import "../../components/misc"

Item {
    id: root

    property bool bgVisible: true
    implicitWidth: 300
    implicitHeight: 100

    Ref { service: SystemUsage }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.large

        Stat {
            Layout.fillWidth: true
            icon: "memory"
            value: `${Math.round((SystemUsage.cpuPerc ?? 0) * 100)}%`
            label: qsTr("CPU")
        }
        Stat {
            Layout.fillWidth: true
            icon: "developer_board"
            value: SystemUsage.memTotal > 0 ? `${Math.round(SystemUsage.memUsed / SystemUsage.memTotal * 100)}%` : "--"
            label: qsTr("RAM")
        }
        Stat {
            Layout.fillWidth: true
            icon: "device_thermostat"
            value: SystemUsage.cpuTemp ? `${Math.round(SystemUsage.cpuTemp)}°` : "--"
            label: qsTr("Temp")
        }
    }

    component Stat: ColumnLayout {
        id: stat

        property string icon
        property string value
        property string label

        spacing: 0

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small / 2

            MaterialIcon {
                text: stat.icon
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.medium
            }
            StyledText {
                text: stat.value
                font: Tokens.font.body.builders.medium.weight(Font.Bold).build()
                color: Colours.palette.m3onSurface
                elide: Text.ElideRight
            }
        }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: stat.label
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
        }
    }
}
