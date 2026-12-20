pragma ComponentBehavior: Bound

import QtQuick
import "../../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Plugins")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap

        SectionHeader {
            first: true
            text: Tr.tr("Installed shell extension")
        }
        InfoRow {
            first: true
            label: Tr.tr("Shadow QML plugin")
            value: CUtils.version ? `v${CUtils.version}` : Tr.tr("Version unavailable")
        }
        InfoRow {
            last: true
            label: Tr.tr("Dynamic plugins")
            value: Tr.tr("Not available in this build")
        }
        SectionHeader {
            text: Tr.tr("Plugin management")
        }
        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Shadow native modules are built locally from the source included with this fork. There is no third-party plugin manager.")
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.WordWrap
        }
        InfoRow {
            first: true
            last: true
            label: Tr.tr("Supported update path")
            value: Tr.tr("Updates page / system package manager")
        }
    }
}
