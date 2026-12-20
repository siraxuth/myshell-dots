pragma ComponentBehavior: Bound

import QtQuick
import "../../../../../Style.js" as Ui
import QtQuick.Layouts
import Quickshell
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Widgets")

    property string widgetScreenName: Quickshell.screens[0]?.name ?? ""
    readonly property ShellScreen widgetScreen: Quickshell.screens.find(screen => screen.name === widgetScreenName) ?? null

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap

        Connections {
            target: Quickshell
            function onScreensChanged(): void {
                if (!Quickshell.screens.some(screen => screen.name === root.widgetScreenName))
                    root.widgetScreenName = Quickshell.screens[0]?.name ?? "";
            }
        }

        SectionHeader {
            first: true
            text: Tr.tr("Desktop widgets")
        }
        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Choose a display to preview and arrange its desktop widgets. Layouts save automatically per monitor.")
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.Wrap
        }
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Repeater {
                model: Quickshell.screens
                delegate: TextButton {
                    required property ShellScreen modelData
                    text: modelData.name
                    type: modelData.name === root.widgetScreenName ? TextButton.Filled : TextButton.Tonal
                    onClicked: root.widgetScreenName = modelData.name
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            StyledText {
                Layout.fillWidth: true
                text: root.widgetScreen ? `${root.widgetScreenName} · ${root.widgetScreen.width} × ${root.widgetScreen.height}` : Tr.tr("No display connected")
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }
            TextButton {
                text: Tr.tr("Open full-screen editor")
                enabled: !!root.widgetScreen && WidgetsPrefs.isReady(root.widgetScreenName)
                onClicked: WidgetEditorController.open(root.widgetScreenName, "")
            }
        }
        InfoRow {
            first: true
            label: Tr.tr("Desktop widgets")
            value: root.widgetScreen ? String(WidgetsPrefs.layoutFor(root.widgetScreenName).length) : Tr.tr("Unavailable")
            subtext: Tr.tr("Widgets saved for this display")
        }
        InfoRow {
            last: true
            label: Tr.tr("Layout status")
            value: !root.widgetScreen ? Tr.tr("No display") : !WidgetsPrefs.isReady(root.widgetScreenName) ? Tr.tr("Loading") : WidgetsPrefs.saveStates[root.widgetScreenName] === "error" ? Tr.tr("Could not save") : WidgetsPrefs.saveStates[root.widgetScreenName] === "loadError" ? Tr.tr("Could not load") : WidgetsPrefs.saveStates[root.widgetScreenName] === "saving" ? Tr.tr("Saving") : Tr.tr("Saved locally")
            subtext: Tr.tr("Layout files are stored separately for each monitor")
        }
        StyledText {
            Layout.fillWidth: true
            visible: !Quickshell.screens.length
            text: Tr.tr("Connect a display to manage desktop widgets.")
            color: Colours.palette.m3onSurfaceVariant
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
    }
}

