pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.utils
import qs.ported.modules.nexus.common

PageBase {
    id: root
    title: "Connectivity & audio (backup controls)"
    property int editingIndex: -1
    property var selectedAdapter: Bluetooth.defaultAdapter

    function commandArray(text) {
        const trimmed = text.trim();
        return trimmed.length ? trimmed.split(/\s+/) : [];
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader { Layout.topMargin: Tokens.spacing.large; text: "VPN providers" }
        ToggleRow {
            first: true
            text: "VPN connection"
            checked: VPN.connected
            disabled: VPN.connecting || VPN.disconnecting || VPN.providers.length === 0
            onToggled: VPN.toggle()
        }
        ItemList {
            id: vpnList
            showList: true
            placeholderIcon: "vpn_key"
            placeholderText: "No VPN providers configured"
            model: ScriptModel { values: [...VPN.providers] }
            delegate: RowLayout {
                required property var modelData
                required property int index
                anchors.left: vpnList.list.contentItem.left
                anchors.right: vpnList.list.contentItem.right
                implicitHeight: Tokens.padding.large * 2 + providerName.implicitHeight
                StyledText {
                    id: providerName
                    Layout.fillWidth: true
                    text: modelData.displayName || modelData.name
                    font: Tokens.font.body.medium
                    elide: Text.ElideRight
                }
                IconButton {
                    icon: modelData.id === VPN.selectedProvider ? "check_circle" : "radio_button_unchecked"
                    type: IconButton.Text
                    onClicked: VPN.setActiveProvider(index)
                }
                IconButton {
                    icon: VPN.connected && modelData.id === VPN.selectedProvider ? "link_off" : "link"
                    type: IconButton.Text
                    enabled: !VPN.connecting && !VPN.disconnecting
                    onClicked: {
                        if (modelData.id !== VPN.selectedProvider)
                            VPN.setActiveProvider(index);
                        else
                            VPN.toggle();
                    }
                }
                IconButton {
                    icon: "edit"
                    type: IconButton.Text
                    onClicked: {
                        editingIndex = index;
                        newName.value = modelData.name || "";
                        newDisplay.value = modelData.displayName || "";
                        newInterface.value = modelData.interface || "";
                        addDialog.open();
                    }
                }
                IconButton {
                    icon: "keyboard_arrow_up"
                    type: IconButton.Text
                    enabled: index > 0
                    onClicked: VPN.providers.move(index, index - 1)
                }
                IconButton {
                    icon: "keyboard_arrow_down"
                    type: IconButton.Text
                    enabled: index < VPN.providers.length - 1
                    onClicked: VPN.providers.move(index, index + 1)
                }
                IconButton {
                    icon: "delete"
                    type: IconButton.Text
                    onClicked: VPN.deleteProvider(index)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            RowButton {
                Layout.fillWidth: true
                icon: "add"
                text: "Add custom provider"
                onClicked: {
                editingIndex = -1;
                newName.value = "";
                newDisplay.value = "";
                newInterface.value = "";
                addDialog.open();
            }
            }
            RowButton {
                Layout.fillWidth: true
                icon: "bolt"
                text: "Quick-add Tailscale"
                onClicked: VPN.addProvider({name: "tailscale", displayName: "Tailscale", interface: "tailscale0", connectCmd: [], disconnectCmd: []})
            }
        }
        RowButton {
            icon: "bolt"
            text: "Quick-add NetBird"
            onClicked: VPN.addProvider({name: "netbird", displayName: "NetBird", interface: "wt0", connectCmd: [], disconnectCmd: []})
        }
        RowButton {
            last: true
            icon: "bolt"
            text: "Quick-add Cloudflare WARP"
            onClicked: VPN.addProvider({name: "warp", displayName: "Cloudflare WARP", interface: "CloudflareWARP", connectCmd: [], disconnectCmd: []})
        }
        StyledText {
            Layout.fillWidth: true
            text: VPN.status.reason ? VPN.status.reason : VPN.status.state
            color: VPN.status.state === "error" ? Colours.palette.m3error : Colours.palette.m3outline
            font: Tokens.font.label.small
            wrapMode: Text.Wrap
        }

        SectionHeader { Layout.topMargin: Tokens.spacing.large; text: "Bluetooth adapter" }
        ToggleRow {
            first: true
            text: "Bluetooth"
            checked: root.selectedAdapter?.enabled ?? false
            onToggled: checked => { if (root.selectedAdapter) root.selectedAdapter.enabled = checked; }
        }
        RowButton {
            text: "Adapter: " + (root.selectedAdapter?.name ?? "None")
            icon: "bluetooth"
            disabled: true
        }
        Repeater {
            model: Bluetooth.adapters
            delegate: RowButton {
                required property var modelData
                text: `${root.selectedAdapter === modelData ? "✓ " : ""}${modelData.name} (${modelData.adapterId})`
                icon: "bluetooth"
                onClicked: root.selectedAdapter = modelData
            }
        }
        ToggleRow {
            text: "Discoverable"
            disabled: !(root.selectedAdapter?.enabled ?? false)
            checked: root.selectedAdapter?.discoverable ?? false
            onToggled: checked => { if (root.selectedAdapter) root.selectedAdapter.discoverable = checked; }
        }
        ToggleRow {
            last: true
            text: "Pairable"
            disabled: !(root.selectedAdapter?.enabled ?? false)
            checked: root.selectedAdapter?.pairable ?? false
            onToggled: checked => { if (root.selectedAdapter) root.selectedAdapter.pairable = checked; }
        }

        StepperRow { label: "Discoverable timeout (seconds)"; value: root.selectedAdapter?.discoverableTimeout ?? 0; from: 0; to: 3600; stepSize: 30; onMoved: v => { if (root.selectedAdapter) root.selectedAdapter.discoverableTimeout = Math.round(v); } }
        StepperRow { last: true; label: "Pairable timeout (seconds)"; value: root.selectedAdapter?.pairableTimeout ?? 0; from: 0; to: 3600; stepSize: 30; onMoved: v => { if (root.selectedAdapter) root.selectedAdapter.pairableTimeout = Math.round(v); } }

        SectionHeader { Layout.topMargin: Tokens.spacing.large; text: "Audio controls" }
        SliderRow {
            first: true
            icon: Icons.getVolumeIcon(Audio.volume, Audio.muted)
            label: "Output volume"
            valueLabel: Strings.percentOne(value)
            value: Audio.volume
            enabled: !Audio.muted
            onMoved: v => Audio.setVolume(v)
        }
        TextFieldRow { label: "Output volume (%)"; value: Math.round(Audio.volume * 100).toString(); placeholderText: "0–100"; smallField: true; onEditingFinished: text => { const n = Number(text); if (Number.isInteger(n) && n >= 0 && n <= 100) Audio.setVolume(n / 100); } }
        ToggleRow { text: "Mute output"; checked: Audio.muted; onToggled: checked => Audio.setStreamMuted(Audio.sink, checked) }
        SliderRow {
            icon: "mic"
            label: "Input volume"
            valueLabel: Strings.percentOne(value)
            value: Audio.sourceVolume
            enabled: !Audio.sourceMuted
            onMoved: v => Audio.setSourceVolume(v)
        }
        TextFieldRow { label: "Input volume (%)"; value: Math.round(Audio.sourceVolume * 100).toString(); placeholderText: "0–100"; smallField: true; onEditingFinished: text => { const n = Number(text); if (Number.isInteger(n) && n >= 0 && n <= 100) Audio.setSourceVolume(n / 100); } }
        ToggleRow { last: true; text: "Mute input"; checked: Audio.sourceMuted; onToggled: checked => Audio.setStreamMuted(Audio.source, checked) }

        Popup {
            id: addDialog
            parent: Overlay.overlay
            anchors.centerIn: parent
            width: Math.min(400, parent.width - Tokens.padding.large * 2)
            modal: true
            padding: Tokens.padding.large
            background: StyledRect { color: Colours.palette.m3surfaceContainerHigh; radius: Tokens.rounding.large }
            contentItem: ColumnLayout {
                StyledText { text: "Add VPN provider"; font: Tokens.font.title.medium }
                TextFieldRow { id: newName; label: "Provider name"; onValueEdited: value => newName.value = value }
                TextFieldRow { id: newDisplay; label: "Display name"; onValueEdited: value => newDisplay.value = value }
                TextFieldRow { id: newInterface; label: "Interface"; onValueEdited: value => newInterface.value = value }
                RowLayout {
                    TextButton { Layout.fillWidth: true; text: "Cancel"; onClicked: addDialog.close() }
                    TextButton {
                        Layout.fillWidth: true
                        text: "Add"
                        enabled: newName.value.trim().length > 0 && newInterface.value.trim().length > 0
                        onClicked: {
                            if (editingIndex >= 0)
                                VPN.updateProvider(editingIndex, {name: newName.value.trim(), displayName: newDisplay.value.trim(), interface: newInterface.value.trim(), connectCmd: [], disconnectCmd: []});
                            else
                                VPN.addProvider({name: newName.value.trim(), displayName: newDisplay.value.trim(), interface: newInterface.value.trim(), connectCmd: [], disconnectCmd: []});
                            editingIndex = -1;
                            addDialog.close();
                        }
                    }
                }
            }
        }
    }
}
