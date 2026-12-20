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
import qs.ported.utils
import qs.ported.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Taskbar")
    isSubPage: true

    function moveBarEntry(index: int, offset: int): void {
        const entries = GlobalConfig.bar.entries;
        const next = index + offset;
        if (index >= 0 && index < entries.values.length && next >= 0 && next < entries.values.length)
            entries.move(index, next);
    }

    function setBarEntryEnabled(index: int, enabled: bool): void {
        const entries = GlobalConfig.bar.entries;
        if (index >= 0 && index < entries.values.length)
            entries.at(index).enabled = enabled;
    }

    function entryLabel(id: string): string {
        return ({
            logo: Tr.tr("Shadow logo"),
            workspaces: Tr.tr("Workspaces"),
            spacer: Tr.tr("Spacer"),
            activeWindow: Tr.tr("Active window"),
            tray: Tr.tr("System tray"),
            clock: Tr.tr("Clock"),
            statusIcons: Tr.tr("Status icons"),
            power: Tr.tr("Power button")
        })[id] ?? id;
    }

    function entryIcon(id: string): string {
        return ({
            logo: "home",
            workspaces: "workspaces",
            spacer: "more_horiz",
            activeWindow: "web_asset",
            tray: "widgets",
            clock: "schedule",
            statusIcons: "signal_cellular_alt",
            power: "power_settings_new"
        })[id] ?? "extension";
    }

    function setBarPosition(position: string, screenName: string): void {
        BarPositionPrefs.setPosition(position, screenName);
    }

    function screenExcludedByOtherRule(screenName: string): bool {
        return Strings.testRegexList(Config.bar.excludedScreens.filter(rule => rule !== screenName), screenName);
    }

    function setScreenExcluded(screenName: string, excluded: bool): void {
        const screens = GlobalConfig.bar.excludedScreens.slice();
        const index = screens.indexOf(screenName);
        if (excluded && index < 0)
            screens.push(screenName);
        else if (!excluded && index >= 0)
            screens.splice(index, 1);
        else
            return;
        GlobalConfig.bar.excludedScreens = screens;
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap

        SectionHeader {
            first: true
            text: Tr.tr("Taskbar position · All displays")
        }

        GridLayout {
            Layout.fillWidth: true
            columns: width < 580 ? 2 : 4
            columnSpacing: Ui.gap
            rowSpacing: Ui.gap
            Repeater {
                model: ["left", "top", "bottom", "right"]
                delegate: Rectangle {
                    id: tile
                    required property string modelData
                    readonly property bool horizontal: modelData === "top" || modelData === "bottom"
                    readonly property bool selected: BarPositionPrefs.position === modelData && Quickshell.screens.every(s => BarPositionPrefs.positionFor(s.name) === modelData)
                    Layout.fillWidth: true
                    Layout.preferredWidth: 140
                    implicitHeight: 118
                    radius: Ui.radius
                    color: selected ? "#372e49" : hover.hovered ? Ui.hover : Ui.panel
                    border.color: selected || activeFocus || hover.hovered ? Ui.accent : Ui.line
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: "Move taskbar on all displays to " + modelData
                    Accessible.onPressAction: applyEdge()
                    function applyEdge(): void { BarPositionPrefs.setAll(modelData); }
                    Keys.onReturnPressed: applyEdge()
                    Keys.onSpacePressed: applyEdge()
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: tile.applyEdge() }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 16; width: 86; height: 52; radius: 7
                        color: Ui.canvas; border.color: tile.selected ? Ui.accent : "#777484"
                        Rectangle {
                            width: tile.horizontal ? parent.width - 10 : 7
                            height: tile.horizontal ? 7 : parent.height - 10
                            radius: 3
                            x: tile.modelData === "right" ? parent.width - width - 5 : 5
                            y: tile.modelData === "bottom" ? parent.height - height - 5 : 5
                            color: tile.selected ? Ui.accent : Ui.muted
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 80; font.pixelSize: Ui.body; font.weight: Font.DemiBold
                        color: tile.selected ? Ui.accent : Ui.ink
                        text: tile.modelData.charAt(0).toUpperCase() + tile.modelData.slice(1)
                    }
                }
            }
        }
        StyledText {
            Layout.fillWidth: true
            text: BarPositionPrefs.error || "Choose an edge above to move all connected displays. Use the rows below for independent placement."
            color: BarPositionPrefs.error ? "#ff9f9f" : Ui.muted
            wrapMode: Text.WordWrap
        }
        Repeater {
            model: Quickshell.screens
            delegate: ConnectedRect {
                id: monitorRow
                required property ShellScreen modelData
                readonly property string output: modelData.name
                Layout.fillWidth: true
                implicitHeight: Ui.row
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6
                    ColumnLayout {
                        Layout.fillWidth: true
                        Text { text: monitorRow.output; color: Ui.ink; font.pixelSize: Ui.body; font.weight: Font.DemiBold }
                        Text { text: (BarPositionPrefs.hasOverride(monitorRow.output) ? "Custom" : "Shared") + " · " + BarPositionPrefs.positionFor(monitorRow.output); color: Ui.muted; font.pixelSize: Ui.caption }
                    }
                    Repeater {
                        model: ["shared", "left", "top", "bottom", "right"]
                        delegate: Rectangle {
                            id: choice
                            required property string modelData
                            readonly property bool selected: (BarPositionPrefs.hasOverride(monitorRow.output) ? BarPositionPrefs.positionFor(monitorRow.output) : "shared") === modelData
                            implicitHeight: 36; implicitWidth: caption.implicitWidth + 24; radius: 10
                            color: selected ? Ui.accent : over.hovered ? Ui.hover : Ui.rail
                            activeFocusOnTab: true
                            border.color: activeFocus ? Ui.ink : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: monitorRow.output + " " + modelData
                            function choose(): void {
                                if (modelData === "shared") BarPositionPrefs.clearOverride(monitorRow.output);
                                else root.setBarPosition(modelData, monitorRow.output);
                            }
                            Accessible.onPressAction: choose()
                            Keys.onReturnPressed: choose()
                            Keys.onSpacePressed: choose()
                            Text { id: caption; anchors.centerIn: parent; font.pixelSize: 14; color: choice.selected ? Ui.onAccent : Ui.ink; text: choice.modelData.charAt(0).toUpperCase() + choice.modelData.slice(1) }
                            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: choice.choose() }
                        }
                    }
                }
            }
        }

        SectionHeader {
            text: Tr.tr("Visible on monitors")
        }
        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Choose which monitors show the taskbar. Regex-based exclusions are read-only here; edit the config to change those rules.")
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.Wrap
        }
        Repeater {
            model: Quickshell.screens
            delegate: ToggleRow {
                required property ShellScreen modelData
                required property int index
                first: index === 0
                last: index === Quickshell.screens.length - 1
                text: modelData.name
                subtext: root.screenExcludedByOtherRule(modelData.name) ? Tr.tr("Excluded by a matching pattern in the config file") : Tr.tr("Show the taskbar on this monitor")
                enabled: !root.screenExcludedByOtherRule(modelData.name)
                checked: !BarPositionPrefs.hidesBar(modelData.name) && !Strings.testRegexList(Config.bar.excludedScreens, modelData.name)
                onToggled: {
                    root.setScreenExcluded(modelData.name, false)
                    BarPositionPrefs.editDisplay(modelData.name, "dock", "hideTaskbar", !checked)
                }
            }
        }

        StepperRow {
            first: true; last: true
            label: Tr.tr("Bar thickness")
            subtext: Tr.tr("Thickness of the taskbar at its current edge")
            value: TokenConfig.sizes.bar.innerWidth
            from: 24
            to: 96
            stepSize: 1
            onMoved: v => TokenConfig.sizes.bar.innerWidth = v
        }

        SectionHeader {
            text: Tr.tr("Bar modules")
        }
        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Reorder modules with the arrow buttons and toggle which ones appear on the taskbar.")
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.Wrap
        }
        Repeater {
            model: Config.bar.entries.values

            StyledRect {
                id: entryRow
                required property var modelData
                required property int index

                Layout.fillWidth: true
                implicitHeight: row.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.medium
                color: Colours.layer(Colours.palette.m3surfaceContainer, 2)

                RowLayout {
                    id: row
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.small
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        text: root.entryIcon(entryRow.modelData.id)
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.medium
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.entryLabel(entryRow.modelData.id)
                        elide: Text.ElideRight
                    }

                    IconButton {
                        type: IconButton.Text
                        icon: "arrow_upward"
                        disabled: entryRow.index === 0
                        Accessible.name: Tr.tr("Move %1 up").arg(root.entryLabel(entryRow.modelData.id))
                        onClicked: root.moveBarEntry(entryRow.index, -1)
                    }

                    IconButton {
                        type: IconButton.Text
                        icon: "arrow_downward"
                        disabled: entryRow.index === Config.bar.entries.values.length - 1
                        Accessible.name: Tr.tr("Move %1 down").arg(root.entryLabel(entryRow.modelData.id))
                        onClicked: root.moveBarEntry(entryRow.index, 1)
                    }

                    StyledSwitch {
                        checked: entryRow.modelData.enabled !== false
                        Accessible.name: Tr.tr("Show %1").arg(root.entryLabel(entryRow.modelData.id))
                        onToggled: root.setBarEntryEnabled(entryRow.index, checked)
                    }
                }
            }
        }

        // Behaviour
        SectionHeader {
            first: true
            text: Tr.tr("Behaviour")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Persistent")
            subtext: Tr.tr("Keep the bar visible at all times")
            checked: Config.bar.persistent
            onToggled: GlobalConfig.bar.persistent = checked
        }

        ToggleRow {
            text: Tr.tr("Show on hover")
            subtext: Tr.tr("Reveal the bar when the cursor reaches the screen edge")
            checked: Config.bar.showOnHover
            onToggled: GlobalConfig.bar.showOnHover = checked
        }

        StepperRow {
            last: true
            label: Tr.tr("Drag threshold")
            subtext: Tr.tr("Pixels dragged before the bar reveals")
            value: Config.bar.dragThreshold
            from: 0
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.bar.dragThreshold = v
        }

        // Components
        SectionHeader {
            text: Tr.tr("Components")
        }

        NavRow {
            first: true
            icon: "workspaces"
            text: Tr.tr("Workspaces")
            subtext: Tr.tr("Indicators, window icons")
            onClicked: root.nState.openSubPage(6)
        }

        NavRow {
            icon: "web_asset"
            text: Tr.tr("Active window")
            subtext: Tr.tr("Title display, popout")
            onClicked: root.nState.openSubPage(7)
        }

        NavRow {
            icon: "widgets"
            text: Tr.tr("Tray")
            subtext: Tr.tr("System tray icons")
            onClicked: root.nState.openSubPage(8)
        }

        NavRow {
            icon: "signal_cellular_alt"
            text: Tr.tr("Status icons")
            subtext: Tr.tr("Visible indicators")
            onClicked: root.nState.openSubPage(9)
        }

        NavRow {
            last: true
            icon: "schedule"
            text: Tr.tr("Clock")
            subtext: Tr.tr("Date, icon, background")
            onClicked: root.nState.openSubPage(10)
        }

        // Scroll actions
        SectionHeader {
            text: Tr.tr("Scroll actions")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Workspaces")
            subtext: Tr.tr("Scroll over the workspace indicator to switch workspaces")
            checked: Config.bar.scrollActions.workspaces
            onToggled: GlobalConfig.bar.scrollActions.workspaces = checked
        }

        ToggleRow {
            text: Tr.tr("Volume")
            subtext: Tr.tr("Scroll on the first half of the bar to adjust volume")
            checked: Config.bar.scrollActions.volume
            onToggled: GlobalConfig.bar.scrollActions.volume = checked
        }

        ToggleRow {
            last: true
            text: Tr.tr("Brightness")
            subtext: Tr.tr("Scroll on the second half of the bar to adjust brightness")
            checked: Config.bar.scrollActions.brightness
            onToggled: GlobalConfig.bar.scrollActions.brightness = checked
        }
    }
}
