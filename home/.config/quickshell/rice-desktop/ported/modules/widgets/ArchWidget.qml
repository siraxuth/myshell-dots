pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.services

Item {
    id: root

    property bool bgVisible: true
    implicitWidth: 420
    implicitHeight: 420

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Tokens.spacing.medium

        MaterialIcon {
            Layout.alignment: Qt.AlignHCenter
            text: "terminal"
            color: Colours.palette.m3primary
            fontStyle: Tokens.font.icon.extraLarge
        }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Tr.tr("Arch Linux")
            font: Tokens.font.title.large
            color: Colours.palette.m3onSurface
        }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Tr.tr("Keep it simple.")
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
        }
    }
}
