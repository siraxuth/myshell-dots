pragma ComponentBehavior: Bound

import QtQuick
import "../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

ConnectedRect {
    id: root

    property alias icon: icon.text
    property alias label: label.text
    property alias valueLabel: valueLabel.text
    property real value
    property string subtext

    signal moved(value: real)

    Layout.fillWidth: true
    implicitHeight: rowLayout.implicitHeight + rowLayout.anchors.margins + rowLayout.anchors.topMargin

    RowLayout {
        id: rowLayout

        anchors.fill: parent
        anchors.margins: 16
        anchors.topMargin: Tokens.padding.large
        spacing: Tokens.spacing.medium

        MaterialIcon {
            id: icon

            color: Ui.muted
            fontStyle: Tokens.font.icon.medium
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.subtext ? Tokens.spacing.extraSmall : Tokens.spacing.medium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                StyledText {
                    id: label

                    Layout.fillWidth: true
                    font: Qt.font({ family: "Inter", pixelSize: Ui.body })
                    elide: Text.ElideRight
                }

                StyledText {
                    id: valueLabel

                    color: Ui.muted
                    font: Qt.font({ family: "Inter", pixelSize: Ui.body })
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.subtext
                text: root.subtext
                color: Ui.muted
                font: Qt.font({ family: "Inter", pixelSize: Ui.caption })
                elide: Text.ElideRight
                wrapMode: Text.WordWrap
            }

            CustomMouseArea {
                wheelPassThrough: true
                Layout.fillWidth: true
                implicitHeight: 12 * 2

                StyledSlider {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: parent.implicitHeight

                    radius: Tokens.rounding.small
                    value: root.value
                    enabled: root.enabled
                    onInteraction: v => root.moved(v)
                }
            }
        }
    }
}
