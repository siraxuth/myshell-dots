pragma ComponentBehavior: Bound

import "popouts" as BarPopouts
import "components"
import "components/workspaces"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Shadow.Config
import qs.ported.components
import qs.ported.services
import qs.ported.utils

GridLayout {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen
    required property bool isHorizontal
    required property rect dashboardHitRect
    readonly property int axisPadding: Tokens.padding.large
    readonly property int vPadding: Tokens.padding.large

    function closeTray(): void {
        if (!Config.bar.tray.compact)
            return;

        for (let i = 0; i < repeater.count; i++) {
            const tray = (repeater.itemAt(i) as EntryWrapper)?.item as Tray;
            if (tray)
                tray.expanded = false;
        }
    }

    function activeWindowContains(window: Item, along: real): bool {
        const extent = isHorizontal ? window.width : window.height;
        return along >= 0 && along < extent;
    }

    function activeWindowCenter(window: Item): real {
        const center = window.mapToItem(root, window.width / 2, window.height / 2);
        return isHorizontal ? center.x : center.y;
    }

    function checkPopout(along: real): void {
        const ch = childAt(isHorizontal ? along : width / 2, isHorizontal ? height / 2 : along) as EntryWrapper;

        if (ch?.entryId !== "tray")
            closeTray();

        if (!ch) {
            popouts.hasCurrent = false;
            return;
        }

        const id = ch.entryId;
        const top = isHorizontal ? ch.x : ch.y;

        if (id === "statusIcons" && Config.bar.popouts.statusIcons) {
            const items = (ch.item as StatusIcons).items;
            const icon = items.childAt(isHorizontal ? mapToItem(items, along, 0).x : items.width / 2, isHorizontal ? items.height / 2 : mapToItem(items, 0, along).y);
            if (icon) {
                popouts.currentName = icon.name;
                popouts.currentCenter = Qt.binding(() => isHorizontal ? icon.mapToItem(root, icon.implicitWidth / 2, 0).x : icon.mapToItem(root, 0, icon.implicitHeight / 2).y);
                popouts.hasCurrent = true;
            }
        } else if (id === "tray" && Config.bar.popouts.tray) {
            const tray = ch.item as Tray;
            if (!Config.bar.tray.compact || (tray.expanded && !tray.expandIconLoader.contains(mapToItem(tray.expandIconLoader, isHorizontal ? along : tray.implicitWidth / 2, isHorizontal ? tray.implicitHeight / 2 : along)))) {
                const itemCount = tray.itemRepeater.count;
                const layoutLength = isHorizontal ? tray.layout.implicitWidth : tray.layout.implicitHeight;
                const index = itemCount > 0 && layoutLength > 0
                    ? Math.floor((((along - top) - tray.padding * 2 + tray.spacing) / layoutLength) * itemCount)
                    : -1;
                const trayItem = tray.itemRepeater.itemAt(index);
                if (trayItem) {
                    popouts.currentName = `traymenu${index}`;
                    popouts.currentCenter = Qt.binding(() => trayItem.mapToItem(root, isHorizontal ? trayItem.implicitWidth / 2 : 0, isHorizontal ? 0 : trayItem.implicitHeight / 2)[isHorizontal ? "x" : "y"]);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
                tray.expanded = true;
            }
        } else if (id === "activeWindow" && Config.bar.popouts.activeWindow && Config.bar.activeWindow.showOnHover) {
            popouts.currentName = id.toLowerCase();
            popouts.currentCenter = (ch.item as Item).mapToItem(root, isHorizontal ? (ch.item as Item).implicitWidth / 2 : 0, isHorizontal ? 0 : (ch.item as Item).implicitHeight / 2)[isHorizontal ? "x" : "y"] ?? 0;
            popouts.hasCurrent = true;
        } else if (id === "clock") {
            popouts.currentName = "clock";
            popouts.currentCenter = (ch.item as Item).mapToItem(root, isHorizontal ? (ch.item as Item).implicitWidth / 2 : 0, isHorizontal ? 0 : (ch.item as Item).implicitHeight / 2)[isHorizontal ? "x" : "y"] ?? 0;
            popouts.hasCurrent = true;
        } else {
            popouts.hasCurrent = false;
        }
    }

    function handleWheel(along: real, angleDelta: point): void {
        const ch = childAt(isHorizontal ? along : width / 2, isHorizontal ? height / 2 : along) as EntryWrapper;
        if (ch?.entryId === "workspaces" && Config.bar.scrollActions.workspaces) {
            // Workspace scroll
            const mon = Hypr.monitorFor(screen);
            const specialWs = mon?.lastIpcObject.specialWorkspace.name;
            if (specialWs?.length > 0)
                Hypr.dispatch(Hypr.usingLua ? `hl.dsp.workspace.toggle_special("${specialWs.slice(8)}")` : `togglespecialworkspace ${specialWs.slice(8)}`);
            else if ((isHorizontal ? angleDelta.x : angleDelta.y) < 0 || mon.activeWorkspace?.id > 1)
                Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ workspace = "r${(isHorizontal ? angleDelta.x : angleDelta.y) > 0 ? "-" : "+"}1" })` : `workspace r${(isHorizontal ? angleDelta.x : angleDelta.y) > 0 ? "-" : "+"}1`);
        } else if (along < (isHorizontal ? screen.width : screen.height) / 2 && Config.bar.scrollActions.volume) {
            // Volume scroll on top half
            if ((isHorizontal ? angleDelta.x : angleDelta.y) > 0)
                Audio.incrementVolume();
            else if ((isHorizontal ? angleDelta.x : angleDelta.y) < 0)
                Audio.decrementVolume();
        } else if (Config.bar.scrollActions.brightness) {
            // Brightness scroll on bottom half
            const monitor = Brightness.getMonitorForScreen(screen);
            if ((isHorizontal ? angleDelta.x : angleDelta.y) > 0)
                monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
            else if ((isHorizontal ? angleDelta.x : angleDelta.y) < 0)
                monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
        }
    }

    rows: isHorizontal ? 1 : -1
    columns: isHorizontal ? -1 : 1
    rowSpacing: isHorizontal ? 0 : Tokens.spacing.medium
    columnSpacing: isHorizontal ? Tokens.spacing.small : 0

    Repeater {
        id: repeater

        model: ScriptModel {
            values: root.Config.bar.entries.values.filter(e => e.enabled)
        }

        DelegateChooser {
            role: "id"

            DelegateChoice {
                roleValue: "spacer"
                delegate: EntryWrapper {
                    Layout.fillWidth: root.isHorizontal
                    Layout.fillHeight: !root.isHorizontal
                }
            }
            DelegateChoice {
                roleValue: "logo"
                delegate: EntryWrapper {
                    OsIcon {
                        objectName: "taskbarLogo"
                    }
                }
            }
            DelegateChoice {
                roleValue: "workspaces"
                delegate: EntryWrapper {
                    Workspaces {
                        objectName: "taskbarWorkspaces"
                        screen: root.screen
                        fullscreen: root.fullscreen
                        isHorizontal: root.isHorizontal
                        maxWidth: root.width
                    }
                }
            }
            DelegateChoice {
                roleValue: "activeWindow"
                delegate: EntryWrapper {
                    ActiveWindow {
                        objectName: "taskbarActiveWindow"
                        bar: root
                        isHorizontal: root.isHorizontal
                    }
                }
            }
            DelegateChoice {
                roleValue: "tray"
                delegate: EntryWrapper {
                    Tray {
                        objectName: "taskbarTray"
                        isHorizontal: root.isHorizontal
                    }
                }
            }
            DelegateChoice {
                roleValue: "clock"
                delegate: EntryWrapper {
                    Clock {
                        objectName: "taskbarClock"
                        isHorizontal: root.isHorizontal
                    }
                }
            }
            DelegateChoice {
                roleValue: "statusIcons"
                delegate: EntryWrapper {
                    StatusIcons {
                        objectName: "taskbarStatusIcons"
                        isHorizontal: root.isHorizontal
                    }
                }
            }
            DelegateChoice {
                roleValue: "power"
                delegate: EntryWrapper {
                    Power {
                        objectName: "taskbarPowerButton"
                        screenState: root.screenState
                    }
                }
            }
        }
    }

    component EntryWrapper: Item {
        required property var modelData
        required property int index
        default property Item item
        readonly property string entryId: modelData.id

        Layout.topMargin: root.isHorizontal ? 0 : (index === 0 ? root.vPadding : 0)
        Layout.bottomMargin: root.isHorizontal ? 0 : (index === repeater.count - 1 ? root.vPadding : 0)
        Layout.leftMargin: root.isHorizontal && index === 0 ? root.axisPadding : 0
        Layout.rightMargin: root.isHorizontal && index === repeater.count - 1 ? root.axisPadding : 0
        Layout.fillWidth: false
        Layout.fillHeight: false
        Layout.alignment: root.isHorizontal ? (Qt.AlignLeft | Qt.AlignVCenter) : Qt.AlignHCenter

        implicitWidth: item?.implicitWidth ?? 0
        implicitHeight: item?.implicitHeight ?? 0

        children: item
    }
}
