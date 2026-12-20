pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.services
import qs.ported.modules.launcher.services
import qs.ported.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Colours")
    isSubPage: true

    function scheduleSchemeReload(): void {
        schemeReloadTimer.restart();
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        Timer {
            id: schemeReloadTimer
            interval: 300
            onTriggered: Schemes.reload()
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            StyledText {
                text: Tr.tr("Current appearance")
                font: Tokens.font.title.medium
            }

            StyledText {
                Layout.fillWidth: true
                text: Tr.tr("%1 · %2 · %3").arg(Schemes.currentScheme || Tr.tr("Loading"))
                    .arg(Colours.light ? Tr.tr("Light") : Tr.tr("Dark"))
                    .arg(Schemes.currentVariant || Tr.tr("Loading"))
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
                wrapMode: Text.Wrap
            }
        }

        StyledText {
            text: Tr.tr("Colour schemes")
            font: Tokens.font.title.medium
        }

        Repeater {
            model: Schemes.list

            delegate: StyledRect {
                id: schemeRow
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: schemeContent.implicitHeight + Tokens.padding.medium * 2
                radius: Tokens.rounding.large
                color: `${schemeRow.modelData.name} ${schemeRow.modelData.flavour}` === Schemes.currentScheme
                    ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainer

                StateLayer {
                    anchors.fill: parent
                    radius: parent.radius
                    onClicked: {
                        const name = schemeRow.modelData.name;
                        const flavour = schemeRow.modelData.flavour;
                        Schemes.currentScheme = `${name} ${flavour}`;
                        Quickshell.execDetached(["shadow-theme", "set", "-n", name, "-f", flavour]);
                        root.scheduleSchemeReload();
                    }
                }

                RowLayout {
                    id: schemeContent
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        implicitWidth: Tokens.sizes.icon.medium
                        implicitHeight: implicitWidth
                        radius: Tokens.rounding.full
                        color: `#${schemeRow.modelData.colours.primary}`
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText { text: schemeRow.modelData.name; font: Tokens.font.body.medium }
                        StyledText {
                            text: schemeRow.modelData.flavour
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                        }
                    }

                    MaterialIcon {
                        visible: `${schemeRow.modelData.name} ${schemeRow.modelData.flavour}` === Schemes.currentScheme
                        text: "check"
                        color: Colours.palette.m3onSecondaryContainer
                        fontStyle: Tokens.font.icon.medium
                    }
                }
            }
        }

        StyledText {
            text: Tr.tr("Material 3 variant")
            font: Tokens.font.title.medium
        }

        Repeater {
            model: M3Variants.list

            delegate: StyledRect {
                id: variantRow
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: variantContent.implicitHeight + Tokens.padding.medium * 2
                radius: Tokens.rounding.large
                color: variantRow.modelData.variant === Schemes.currentVariant
                    ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainer

                StateLayer {
                    anchors.fill: parent
                    radius: parent.radius
                    onClicked: {
                        const variant = variantRow.modelData.variant;
                        Schemes.currentVariant = variant;
                        Quickshell.execDetached(["shadow-theme", "set", "-v", variant]);
                        root.scheduleSchemeReload();
                    }
                }

                RowLayout {
                    id: variantContent
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    spacing: Tokens.spacing.medium

                    MaterialIcon {
                        text: variantRow.modelData.icon
                        color: variantRow.modelData.variant === Schemes.currentVariant
                            ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText { text: variantRow.modelData.name; font: Tokens.font.body.medium }
                        StyledText {
                            Layout.fillWidth: true
                            text: variantRow.modelData.description
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                            wrapMode: Text.Wrap
                        }
                    }

                    MaterialIcon {
                        visible: variantRow.modelData.variant === Schemes.currentVariant
                        text: "check"
                        color: Colours.palette.m3onSecondaryContainer
                        fontStyle: Tokens.font.icon.medium
                    }
                }
            }
        }
    }
}
