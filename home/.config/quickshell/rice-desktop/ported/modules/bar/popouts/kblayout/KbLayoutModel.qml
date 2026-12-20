pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Shadow
import Shadow.Config
import Shadow.I18n
import qs.ported.services

Item {
    id: model
    visible: false

    property alias visibleModel: visibleModel
    readonly property int activeIndex: Hypr.kbLayoutIndex
    readonly property string activeLabel: activeIndex >= 0 && activeIndex < Hypr.kbLayouts.length
        ? _pretty(Hypr.kbLayouts[activeIndex]) : Hypr.kbLayoutFull

    function start(): void { refresh(); }
    function refresh(): void { rebuild(); Hypr.refreshKeyboard(); }

    function switchTo(idx: int): void {
        if (idx < 0 || idx >= Math.min(4, Hypr.kbLayouts.length) || switchProc.running) return;
        switchProc.command = ["hyprctl", "switchxkblayout", "all", String(idx)];
        switchProc.running = true;
    }

    function _pretty(code: string): string {
        let description = code;
        for (const [name, token] of Hypr.kbMap) {
            if (token === code) { description = name; break; }
        }
        return Tr.trCtx("%1 - %2", "keyboard layout code and name").arg(code.toUpperCase()).arg(description);
    }

    function rebuild(): void {
        visibleModel.clear();
        // Use the exact indices of the current keyboard, including repeated
        // layout codes with different variants. Share the taskbar's active state.
        for (let i = 0; i < Hypr.kbLayouts.length; i++) {
            if (i !== activeIndex)
                visibleModel.append({layoutIndex: i, token: Hypr.kbLayouts[i], label: _pretty(Hypr.kbLayouts[i])});
        }
    }

    ListModel { id: visibleModel }
    Connections {
        target: Hypr
        function onKbLayoutIndexChanged(): void { model.rebuild(); }
        function onKbLayoutsChanged(): void { model.rebuild(); }
        function onKbMapChanged(): void { model.rebuild(); }
    }
    Process {
        id: switchProc
        onExited: Hypr.refreshKeyboard()
    }
}
