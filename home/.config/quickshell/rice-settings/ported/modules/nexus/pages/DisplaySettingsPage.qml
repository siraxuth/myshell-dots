pragma ComponentBehavior: Bound

import QtQuick
import "../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root
    title: "Display & Workspaces"
    isSubPage: true
    property string arrangement: "extend"
    property var positions: ({})

    function buildLines(): var {
        const mons = Displays.monitors;
        if (!mons.length) return [];
        const primary = mons.find(m => m.focused) ?? mons[0];
        if (arrangement === "single")
            return mons.map(m => m.name === primary.name ? `monitor=${m.name},preferred,0x0,${m.scale}` : `monitor=${m.name},disable`);
        if (arrangement === "mirror")
            return mons.map(m => m.name === primary.name ? `monitor=${m.name},preferred,0x0,${m.scale}` : `monitor=${m.name},preferred,0x0,${m.scale},mirror,${primary.name}`);
        return mons.map(m => `monitor=${m.name},preferred,${m.x}x${m.y},${m.scale}`);
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap

        SectionHeader { first: true; text: "Monitors" }
        SelectRow {
            first: true; last: true; label: "Arrangement"
            menuItems: [MenuItem { text: "Extend" }, MenuItem { text: "Mirror" }, MenuItem { text: "Single" }]
            active: menuItems[root.arrangement === "mirror" ? 1 : root.arrangement === "single" ? 2 : 0]
            onSelected: item => root.arrangement = item.text.toLowerCase()
        }
        Repeater {
            model: Displays.monitors
            ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                SectionHeader { text: modelData.name + (modelData.focused ? " · Primary" : "") }
                InfoRow { first: true; label: "Current mode"; value: `${modelData.width}×${modelData.height} @ ${Number(modelData.refreshRate).toFixed(2)} Hz` }
                InfoRow { last: true; label: "Scale"; value: `×${modelData.scale}` }
            }
        }
        SectionHeader { text: "Workspaces" }
        SelectRow {
            first: true; last: true; label: "Workspace mode"
            menuItems: [MenuItem { text: "Separate per monitor" }, MenuItem { text: "Shared" }]
            active: menuItems[WorkspacePrefs.mode === "shared" ? 1 : 0]
            onSelected: item => WorkspacePrefs.setMode(item.text === "Shared" ? "shared" : "separate")
        }
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: buttons.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainer
            RowLayout {
                id: buttons
                anchors.centerIn: parent
                spacing: Tokens.spacing.medium
                Button { text: "Refresh"; onClicked: Displays.refresh() }
                Button { text: "Apply"; onClicked: confirmDialog.open() }
            }
        }
        StyledText { Layout.fillWidth: true; wrapMode: Text.Wrap; text: Displays.error; color: Colours.palette.m3error; visible: !!Displays.error }
    }
    Dialog {
        id: confirmDialog
        title: "Apply display configuration?"
        modal: true
        standardButtons: Dialog.Cancel | Dialog.Apply
        onApplied: Displays.applyLines(root.buildLines())
        StyledText { text: "This writes monitors.conf, creates a unique timestamped .bak backup, then reloads Hyprland. It does not apply live monitor keywords."; wrapMode: Text.Wrap }
    }
}
