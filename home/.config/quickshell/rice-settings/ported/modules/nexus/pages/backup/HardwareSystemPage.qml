pragma ComponentBehavior: Bound

import QtQuick
import "../../../../../Style.js" as Ui
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.UPower
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root
    title: "Hardware & System"

    readonly property Timer gpuPoll: Timer {
        interval: 15000
        triggeredOnStart: true
        repeat: true
        running: root.visible && !!root.Window.window?.visible && PowerPrefs.gpuAvailable
        onTriggered: if (!PowerPrefs.gpuChangePending) PowerPrefs.refreshGpu()
    }

    readonly property var profileNames: ["power-saver", "balanced", "performance"]
    readonly property var profileLabels: ["Power saver", "Balanced", "Performance"]
    readonly property var timeoutValues: [0, 60, 120, 300, 600, 900, 1800]
    readonly property var timeoutLabels: ["Never", "1 min", "2 min", "5 min", "10 min", "15 min", "30 min"]
    readonly property var gpuModes: ["automatic", "power-save", "on"]
    readonly property var gpuLabels: ["Automatic", "Power save", "Keep on"]

    property string pendingPolicyAction: ""
    property string pendingPolicyTitle: ""
    property string pendingPolicyText: ""
    property string pendingProfile: ""
    property string pendingGpuMode: ""
    property string pendingTimeoutKey: ""
    property int pendingTimeoutValue: 0

    function beginPolicyConfirmation(action: string, title: string, text: string): void {
        pendingPolicyAction = action;
        pendingPolicyTitle = title;
        pendingPolicyText = text;
        policyDialog.open();
    }

    function requestProfile(profile: string): void {
        if (profile === PowerPrefs.profile)
            return;
        pendingProfile = profile;
        beginPolicyConfirmation("profile", qsTr("Apply power profile?"), qsTr("This immediately changes the system power profile to %1.").arg(profileLabels[profileNames.indexOf(profile)] ?? profile));
    }

    function requestGpuMode(mode: string): void {
        if (mode === PowerPrefs.gpuMode)
            return;
        pendingGpuMode = mode;
        const modeLabel = gpuLabels[gpuModes.indexOf(mode)] ?? mode;
        const description = mode === "automatic"
            ? qsTr("Apply a battery-aware NVIDIA runtime policy based on the current power source. It will not switch automatically on later AC/battery changes.")
            : qsTr("Apply the NVIDIA runtime policy %1. This may request administrator authorization.").arg(modeLabel);
        beginPolicyConfirmation("gpu", qsTr("Change GPU power policy?"), description);
    }

    function requestTimeout(key: string, seconds: int): void {
        if (PowerPrefs[key] === seconds)
            return;
        pendingTimeoutKey = key;
        pendingTimeoutValue = seconds;
        const names = {
            acScreenOff: qsTr("Screen off (AC)"), acLock: qsTr("Lock (AC)"), acSuspend: qsTr("Suspend (AC)"),
            batScreenOff: qsTr("Screen off (battery)"), batLock: qsTr("Lock (battery)"), batSuspend: qsTr("Suspend (battery)")
        };
        const timeoutLabel = timeoutLabels[timeoutValues.indexOf(seconds)] ?? String(seconds);
        beginPolicyConfirmation("timeout", qsTr("Change idle policy?"), qsTr("Set %1 to %2. This changes when the session turns off the screen, locks, or suspends.").arg(names[key] ?? key).arg(timeoutLabel));
    }

    function requestBrightnessApply(): void {
        beginPolicyConfirmation("brightness", qsTr("Apply battery brightness target?"), qsTr("This lowers ready displays to %1% and records their previous levels for manual restore.").arg(PowerPrefs.batteryBrightnessTarget));
    }

    function requestBrightnessRestore(): void {
        beginPolicyConfirmation("brightness-restore", qsTr("Restore saved brightness?"), qsTr("This restores display levels saved by a previous manual battery-brightness action."));
    }

    function applyPendingPowerChange(): void {
        switch (pendingPolicyAction) {
        case "profile": PowerPrefs.setProfile(pendingProfile); break;
        case "gpu": PowerPrefs.setGpuMode(pendingGpuMode); break;
        case "timeout": PowerPrefs.setTimeout(pendingTimeoutKey, pendingTimeoutValue); break;
        case "brightness": PowerPrefs.applyBatteryBrightness(true); break;
        case "brightness-restore": PowerPrefs.restoreBrightness(); break;
        }
        cancelPendingPowerChange();
    }

    function cancelPendingPowerChange(): void {
        pendingPolicyAction = "";
        pendingPolicyTitle = "";
        pendingPolicyText = "";
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap

        SectionHeader { first: true; text: "Displays & workspaces" }
        NavRow {
            first: true; last: true; icon: "display_settings"
            text: "Display arrangement"
            subtext: "Resolution, refresh rate, scale, monitor layout and workspace mode"
            onClicked: root.nState.openSubPage(1)
        }

        SectionHeader { text: "Pointer" }
        SliderRow {
            first: true; icon: "mouse"
            label: "Mouse sensitivity"
            subtext: PointerPrefs.mouseError || "Hyprland pointer speed; 0 is default"
            valueLabel: PointerPrefs.mouseSensitivity.toFixed(2)
            value: (PointerPrefs.mouseSensitivity + 1) / 2
            onMoved: v => PointerPrefs.setMouseSensitivity(Math.round((v * 2 - 1) * 20) / 20)
        }
        SliderRow {
            last: true; icon: "mouse"
            label: "Cursor size"
            subtext: PointerPrefs.cursorError || "Applies now and is saved for the next login"
            valueLabel: `${PointerPrefs.cursorSize} px`
            value: (PointerPrefs.cursorSize - 16) / 80
            onMoved: v => PointerPrefs.setCursorSize(16 + Math.round(v * 20) * 4)
        }

        SectionHeader { text: "Foot terminal" }
        ToggleRow {
            first: true; text: "Background blur"
            checked: FootPrefs.blurEnabled
            onToggled: FootPrefs.setBlurEnabled(checked)
        }
        SliderRow {
            label: "Background opacity"
            valueLabel: `${Math.round(FootPrefs.opacity * 100)}%`
            value: (FootPrefs.opacity * 100 - 55) / 45
            onMoved: v => FootPrefs.setOpacity(Math.round(55 + v * 45) / 100)
        }
        ToggleRow {
            text: "Blinking cursor"
            checked: FootPrefs.cursorBlinkEnabled
            onToggled: FootPrefs.setCursorBlinkEnabled(checked)
        }
        SliderRow {
            last: true; label: "Cursor blink interval"
            subtext: FootPrefs.loaded ? "Saved to foot.ini; restart Foot windows to apply" : "Loading Foot configuration"
            valueLabel: `${FootPrefs.cursorBlinkRate} ms`
            value: (FootPrefs.cursorBlinkRate - 250) / 750
            enabled: FootPrefs.cursorBlinkEnabled && FootPrefs.loaded
            onMoved: v => FootPrefs.setCursorBlinkRate(Math.round((250 + v * 750) / 50) * 50)
        }

        SectionHeader { text: "Power profile" }
        SelectRow {
            first: true; last: true
            label: qsTr("Power profile")
            subtext: PowerPrefs.profileError || qsTr("Applies after confirmation. Switching to battery selects Power saver.")
            menuItems: [
                MenuItem { text: "Power saver" },
                MenuItem { text: "Balanced" },
                MenuItem { text: "Performance" }
            ]
            active: menuItems[root.profileNames.indexOf(PowerPrefs.profile)] ?? menuItems[1]
            onSelected: item => root.requestProfile(root.profileNames[root.profileLabels.indexOf(item.text)])
        }

        SectionHeader {
            visible: PowerPrefs.gpuAvailable
            text: qsTr("Discrete GPU")
        }
        SelectRow {
            visible: PowerPrefs.gpuAvailable
            first: true; last: true
            label: qsTr("NVIDIA runtime policy")
            subtext: PowerPrefs.gpuChangePending ? qsTr("Applying…") : PowerPrefs.gpuError || (PowerPrefs.gpuMode === "automatic" ? qsTr("Current runtime status: %1; automatic mode will not switch on future power changes.").arg(PowerPrefs.gpuRuntimeStatus || qsTr("checking")) : qsTr("Current runtime status: %1; changes require confirmation.").arg(PowerPrefs.gpuRuntimeStatus || qsTr("checking")))
            menuItems: [
                MenuItem { text: qsTr("Automatic") },
                MenuItem { text: qsTr("Power save") },
                MenuItem { text: qsTr("Keep on") }
            ]
            active: menuItems[root.gpuModes.indexOf(PowerPrefs.gpuMode)] ?? menuItems[0]
            onSelected: item => root.requestGpuMode(root.gpuModes[menuItems.indexOf(item)])
        }

        SectionHeader { text: qsTr("Battery behavior") }
        SliderRow {
            first: true; label: "Battery brightness target"
            subtext: qsTr("Saves a target only. Display brightness changes only after you confirm an explicit apply action.")
            valueLabel: `${PowerPrefs.batteryBrightnessTarget}%`
            value: (PowerPrefs.batteryBrightnessTarget - 20) / 40
            onMoved: v => PowerPrefs.setBatteryBrightnessTarget(Math.round(20 + v * 40))
        }
        RowLayout {
            Layout.fillWidth: true
            TextButton {
                Layout.fillWidth: true
                text: qsTr("Apply target now")
                type: TextButton.Tonal
                disabled: !UPower.onBattery
                onClicked: root.requestBrightnessApply()
            }
            TextButton {
                Layout.fillWidth: true
                text: qsTr("Restore saved levels")
                type: TextButton.Text
                disabled: Object.keys(PowerPrefs.savedBrightness ?? {}).length === 0
                onClicked: root.requestBrightnessRestore()
            }
        }
        Repeater {
            model: [
                { label: "Screen off (AC)", key: "acScreenOff" },
                { label: "Lock (AC)", key: "acLock" },
                { label: "Suspend (AC)", key: "acSuspend" },
                { label: "Screen off (battery)", key: "batScreenOff" },
                { label: "Lock (battery)", key: "batLock" },
                { label: "Suspend (battery)", key: "batSuspend" }
            ]
            SelectRow {
                required property var modelData
                label: modelData.label
                menuItems: [
                    MenuItem { text: "Never" },
                    MenuItem { text: "1 min" },
                    MenuItem { text: "2 min" },
                    MenuItem { text: "5 min" },
                    MenuItem { text: "10 min" },
                    MenuItem { text: "15 min" },
                    MenuItem { text: "30 min" }
                ]
                active: menuItems[root.timeoutValues.indexOf(PowerPrefs[modelData.key])] ?? menuItems[0]
                onSelected: item => root.requestTimeout(modelData.key, root.timeoutValues[root.timeoutLabels.indexOf(item.text)])
            }
        }
        SelectRow {
            label: qsTr("Close lid on AC")
            subtext: qsTr("When undocked. With an external display, only the laptop screen turns off.")
            menuItems: [MenuItem { text: "Sleep" }, MenuItem { text: "Hibernate" }]
            active: menuItems[PowerPrefs.acLidAction === "hibernate" ? 1 : 0]
            onSelected: item => PowerPrefs.setLidAction("acLidAction", item.text === "Hibernate" ? "hibernate" : "suspend")
        }
        SelectRow {
            last: true; label: qsTr("Close lid on battery")
            subtext: qsTr("When undocked. With an external display, only the laptop screen turns off.")
            menuItems: [MenuItem { text: "Sleep" }, MenuItem { text: "Hibernate" }]
            active: menuItems[PowerPrefs.batLidAction === "hibernate" ? 1 : 0]
            onSelected: item => PowerPrefs.setLidAction("batLidAction", item.text === "Hibernate" ? "hibernate" : "suspend")
        }
        SectionHeader { text: "Other settings" }
        NavRow {
            first: true; last: true; icon: "event"
            text: "Calendar events"
            subtext: "Manage saved desktop calendar events"
            onClicked: root.nState.openSubPage(2)
        }

        Dialog {
            id: policyDialog
            modal: true
            anchors.centerIn: Overlay.overlay
            width: Math.min(440, root.width - Tokens.padding.large * 2)
            padding: 0
            title: ""
            palette.window: Colours.palette.m3surfaceContainerHigh
            palette.windowText: Colours.palette.m3onSurface
            palette.text: Colours.palette.m3onSurfaceVariant
            standardButtons: Dialog.NoButton
            background: StyledRect {
                color: Colours.palette.m3surfaceContainerHigh
                radius: Tokens.rounding.large
                border.width: 1
                border.color: Colours.palette.m3outlineVariant
            }
            contentItem: ColumnLayout {
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Tokens.padding.extraLarge
                    Layout.rightMargin: Tokens.padding.extraLarge
                    Layout.topMargin: Tokens.padding.extraLarge
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        radius: Tokens.rounding.medium
                        color: Colours.palette.m3secondaryContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "tune"
                            color: Colours.palette.m3onSecondaryContainer
                            fontStyle: Tokens.font.icon.medium
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.pendingPolicyTitle
                        color: Colours.palette.m3onSurface
                        font: Tokens.font.title.medium
                        wrapMode: Text.WordWrap
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.leftMargin: Tokens.padding.extraLarge
                    Layout.rightMargin: Tokens.padding.extraLarge
                    Layout.topMargin: Tokens.spacing.medium
                    Layout.bottomMargin: Tokens.padding.extraLarge
                    text: root.pendingPolicyText
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                    wrapMode: Text.WordWrap
                }

                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Colours.palette.m3outlineVariant
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Tokens.padding.extraLarge
                    Layout.rightMargin: Tokens.padding.extraLarge
                    Layout.topMargin: Tokens.padding.large
                    Layout.bottomMargin: Tokens.padding.extraLarge
                    spacing: Tokens.spacing.small

                    Item { Layout.fillWidth: true }

                    TextButton {
                        text: qsTr("Cancel")
                        type: TextButton.Tonal
                        horizontalPadding: Tokens.padding.large
                        verticalPadding: Tokens.padding.medium
                        onClicked: {
                            policyDialog.close();
                            root.cancelPendingPowerChange();
                        }
                    }

                    TextButton {
                        text: qsTr("Apply")
                        type: TextButton.Filled
                        horizontalPadding: Tokens.padding.large
                        verticalPadding: Tokens.padding.medium
                        onClicked: {
                            policyDialog.close();
                            root.applyPendingPowerChange();
                        }
                    }
                }
            }
            onRejected: root.cancelPendingPowerChange()
        }
    }
}
