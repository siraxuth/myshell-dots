pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Shadow
import Shadow.Config
import qs.ported.components
import qs.ported.services

StyledClippingRect {
    id: root

    required property ShellScreen screen
    required property bool fullscreen
    property bool isHorizontal: false
    property real maxWidth: screen.width * 0.4

    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property bool onSpecial: !!monitor?.lastIpcObject.specialWorkspace?.name
    readonly property int activeWsId: monitor?.activeWorkspace?.id ?? 1
    readonly property int activeWsIdx: workspaceIndex(activeWsId)
    readonly property int shown: Math.max(1, Config.bar.workspaces.shown)
    readonly property var wsIds: {
        if (Config.bar.workspaces.showUnoccupied)
            return Array.from({
                length: shown
            }, (_, i) => i + 1);

        const allMonitors = !Config.bar.workspaces.perMonitor;
        const ignoredTags = GlobalConfig.bar.workspaces.ignoredTags;
        const workspaces = Hypr.workspaces.values.filter(w => w.id > 0 && (allMonitors || w.monitor === root.monitor) && (w.id === activeWsId || w.toplevels.values.some(t => !Hypr.isToplevelIgnored(t, ignoredTags))));
        const currentIdx = workspaces.findIndex(w => w.id === activeWsId);
        if (currentIdx < 0)
            return [];

        const end = CUtils.clamp(currentIdx + 1, Math.min(shown, workspaces.length), workspaces.length);
        const start = Math.max(0, end - shown);

        return workspaces.slice(start, end).map(w => w.id);
    }
    readonly property int groupOffset: Config.bar.workspaces.showUnoccupied ? Math.floor((activeWsId - 1) / shown) * shown : 0

    readonly property real displayedWidth: onSpecial ? (specialLoader.item?.implicitWidth ?? view.implicitWidth) : view.implicitWidth
    readonly property real displayedHeight: onSpecial ? (specialLoader.item?.implicitHeight ?? view.implicitHeight) : view.implicitHeight
    property real contentWidth: displayedWidth + Tokens.padding.extraSmall * 2

    function workspaceIndex(id: int): int {
        if (!Config.bar.workspaces.showUnoccupied)
            return wsIds.indexOf(id);
        return ((id - 1) % shown + shown) % shown;
    }

    implicitWidth: isHorizontal ? Math.max(0, Math.min(maxWidth, contentWidth)) : Tokens.sizes.bar.innerWidth
    implicitHeight: isHorizontal ? Tokens.sizes.bar.innerWidth : displayedHeight + Tokens.padding.extraSmall * 2

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.full

    Item {
        anchors.fill: parent
        visible: !root.fullscreen && !root.onSpecial

        WorkspaceList {
            id: view

            x: Tokens.padding.extraSmall
            y: Tokens.padding.extraSmall
            width: Math.max(0, parent.width - Tokens.padding.extraSmall * 2)
            height: Math.max(0, parent.height - Tokens.padding.extraSmall * 2)
            maxWidth: Math.max(0, root.maxWidth - Tokens.padding.extraSmall * 2)
            monitor: root.monitor
            wsIds: root.wsIds
            activeWsId: root.activeWsId
            activeIndex: root.activeWsIdx
            groupOffset: root.groupOffset
            isHorizontal: root.isHorizontal
        }
    }

    Loader {
        id: specialLoader
        anchors.fill: parent

        active: root.onSpecial
        visible: !root.fullscreen

        sourceComponent: Item {
            implicitWidth: specialList.implicitWidth + Tokens.padding.extraSmall * 2
            implicitHeight: specialList.implicitHeight + Tokens.padding.extraSmall * 2

            StyledRect {
                anchors.fill: parent
                radius: Tokens.rounding.full
                color: Qt.alpha(Colours.palette.m3scrim, Colours.light ? 0 : 0.2)
            }

            SpecialWorkspaces {
                id: specialList
                x: Tokens.padding.extraSmall
                y: Tokens.padding.extraSmall
                width: Math.max(0, parent.width - Tokens.padding.extraSmall * 2)
                height: Math.max(0, parent.height - Tokens.padding.extraSmall * 2)
                maxWidth: Math.max(0, root.maxWidth - Tokens.padding.extraSmall * 2)
                monitor: root.monitor
                isHorizontal: root.isHorizontal
            }
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }

    Behavior on contentWidth {
        Anim {}
    }
}
