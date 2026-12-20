pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.services

Item {
    id: root

    property string variant: "compact"
    property bool bgVisible: true
    readonly property bool full: variant === "full"
    readonly property bool round: variant === "round"

    RowLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium
        visible: !root.round

        MaterialIcon {
            text: Weather.icon
            color: Colours.palette.m3secondary
            fontStyle: Tokens.font.icon.extraLarge
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall
            StyledText {
                Layout.fillWidth: true
                visible: root.full && !!Weather.city
                text: Weather.city
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small
                StyledText {
                    text: Weather.temp
                    font: Tokens.font.title.large
                    color: Colours.palette.m3primary
                }
                StyledText {
                    Layout.fillWidth: true
                    text: Weather.description
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }
            StyledText {
                Layout.fillWidth: true
                visible: root.full
                text: `${Weather.humidity}% · ${Weather.windSpeed} km/h`
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.extraSmall
        visible: root.round
        MaterialIcon {
            Layout.alignment: Qt.AlignHCenter
            text: Weather.icon
            color: Colours.palette.m3secondary
            fontStyle: Tokens.font.icon.large
        }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Weather.temp
            font: Tokens.font.title.medium
            color: Colours.palette.m3primary
        }
        StyledText {
            Layout.fillWidth: true
            text: Weather.description
            font: Tokens.font.label.small
            color: Colours.palette.m3onSurfaceVariant
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }
}
