import QtQuick
import Quickshell
import Quickshell.Widgets
import Shadow.Config
import qs.ported.components
import qs.ported.services
import qs.ported.utils
import qs.ported.modules.launcher.services

Item {
    id: root

    required property var modelData
    required property ScreenState screenState

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        radius: Tokens.rounding.large
        onClicked: {
            Apps.launch(root.modelData);
            root.screenState.launcher = false;
        }
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.margins: Tokens.padding.small

        Item {
            id: icon
            width: parent.height * 0.8
            height: width
            anchors.verticalCenter: parent.verticalCenter
            IconImage {
                visible: !root.modelData?.localPath
                anchors.fill: parent
                asynchronous: true
                source: visible ? Quickshell.iconPath(root.modelData?.icon, "image-missing") : ""
            }
            MaterialIcon {
                visible: !!root.modelData?.localPath
                anchors.centerIn: parent
                text: root.modelData?.icon === "folder" ? "folder" : "description"
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
            }
        }

        Item {
            anchors.left: icon.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.verticalCenter: icon.verticalCenter

            implicitWidth: parent.width - icon.width - favouriteIcon.width
            implicitHeight: name.implicitHeight + comment.implicitHeight

            StyledText {
                id: name

                text: root.modelData?.name ?? ""
                textFormat: Text.PlainText
                width: parent.width - Tokens.spacing.large
                elide: Text.ElideMiddle
                font: Tokens.font.body.medium
            }

            StyledText {
                id: comment
                textFormat: Text.PlainText

                text: (root.modelData?.comment || root.modelData?.genericName || root.modelData?.name) ?? ""
                font: Tokens.font.body.small
                color: Colours.palette.m3outline

                elide: Text.ElideRight
                width: root.width - icon.width - favouriteIcon.width - Tokens.rounding.extraLargeIncreased

                anchors.top: name.bottom
            }
        }

        Loader {
            id: favouriteIcon

            asynchronous: true
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            active: root.modelData && Strings.testRegexList(GlobalConfig.launcher.favouriteApps, root.modelData.id)

            sourceComponent: MaterialIcon {
                text: "favorite"
                fill: 1
                color: Colours.palette.m3primary
            }
        }
    }
}
