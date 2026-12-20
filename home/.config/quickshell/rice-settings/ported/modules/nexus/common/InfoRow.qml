pragma ComponentBehavior: Bound

import QtQuick
import "../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.services
import qs.ported.modules.nexus.common

ConnectedRect {
    id: root

    property alias label: label.text
    property string subtext
    property alias value: value.text
    property string icon
    property color iconColour: "#b6b6b6"
    property Component leadingComponent: icon ? iconComp : null

    Layout.fillWidth: true
    implicitHeight: rowLayout.implicitHeight + rowLayout.anchors.margins * 2

    Component {
        id: iconComp

        MaterialIcon {
            text: root.icon
            color: root.iconColour
            fontStyle: Tokens.font.icon.small
        }
    }

    RowLayout {
        id: rowLayout

        anchors.fill: parent
        anchors.margins: 16
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: Tokens.spacing.medium

        Loader {
            visible: root.leadingComponent
            active: root.leadingComponent
            sourceComponent: root.leadingComponent
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                id: label

                Layout.fillWidth: true
                font: Qt.font({ family: "Inter", pixelSize: Ui.body })
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.subtext
                text: root.subtext
                color: Ui.muted
                font: Qt.font({ family: "Inter", pixelSize: Ui.caption })
                elide: Text.ElideRight
            }
        }

        StyledText {
            id: value

            Layout.maximumWidth: root.width / 2
            horizontalAlignment: Text.AlignRight
            color: Ui.muted
            font: Qt.font({ family: "Inter", pixelSize: Ui.body })
            elide: Text.ElideRight
        }
    }
}
