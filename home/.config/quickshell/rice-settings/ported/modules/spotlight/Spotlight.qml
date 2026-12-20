pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Wayland
import qs.ported.components.misc
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.launcher.services

// Spotlight for Shadow, inspired by MacShell's MacBar Spotlight (https://github.com/0-ss/MacShell, MIT).
// Searches apps, open windows, calculator, files, clipboard history, emoji, launcher actions and the web.
// Toggle: Super+Ctrl+S (global shortcut "spotlight") or `qs ipc -c shadow call spotlight toggle`.
//
// Prefixes:  =  calculator   @  windows   /  files   #  clipboard   :  emoji   >  run command   ?  web search
Scope {
    id: root

    property bool opened: false
    property ShellScreen targetScreen: Quickshell.screens[0] ?? null
    property string query: ""
    property var results: []
    property int current: 0

    // async sources
    property var fileHits: []
    property var clipHits: []
    property string calcText: ""
    property var emojiItems: []
    property bool emojiLoaded: false
    property bool clipLoaded: false
    property var clipAll: []

    property string filter: "all"

    readonly property var filters: [
        { id: "all", label: qsTr("All"), icon: "search" },
        { id: "apps", label: qsTr("Apps"), icon: "apps" },
        { id: "windows", label: qsTr("Windows"), icon: "web_asset" },
        { id: "files", label: qsTr("Files"), icon: "folder" },
        { id: "clip", label: qsTr("Clipboard"), icon: "content_paste" },
        { id: "emoji", label: qsTr("Emoji"), icon: "mood" },
        { id: "calc", label: qsTr("Calc"), icon: "calculate" },
        { id: "actions", label: qsTr("Actions"), icon: "bolt" },
        { id: "web", label: qsTr("Web"), icon: "travel_explore" }
    ]

    // a typed prefix (=, @, /, #, :, >, ?) overrides the selected chip
    readonly property string mode: {
        const c = query.charAt(0);
        return ["=", "@", "/", "#", ":", ">", "?"].includes(c) ? c : "";
    }
    readonly property string scope: mode ? ({ "=": "calc", "@": "windows", "/": "files", "#": "clip", ":": "emoji", ">": "cmd", "?": "web" })[mode] : filter
    readonly property string term: (mode ? query.slice(1) : query).trim()
    readonly property bool isMath: /^[\d\s.,+\-*/^%()]+$/.test(term) && /[+\-*/^%]/.test(term) && /\d/.test(term)

    function setFilter(id: string): void {
        filter = id;
        current = 0;
        rebuild();
        debounce.restart();
    }

    function cycleFilter(dir: int): void {
        const i = filters.findIndex(f => f.id === filter);
        setFilter(filters[(i + dir + filters.length) % filters.length].id);
    }

    function toggle(): void {
        if (opened) {
            close();
            return;
        }
        open("");
    }

    function open(initial: string): void {
        targetScreen = ShellState.forActive()?.modelData ?? Quickshell.screens[0];
        query = initial;
        current = 0;
        opened = true;
        if (!emojiLoaded)
            emojiFile.reload();
        clipList.running = false;
        clipList.running = true;
        rebuild();
        Qt.callLater(() => {
            search.text = initial;
            search.forceActiveFocus();
        });
    }

    function close(): void {
        opened = false;
        fileProc.running = false;
        calcProc.running = false;
    }

    // ───────────── result building ─────────────
    function rebuild(): void {
        const out = [];
        const t = term;
        const lower = t.toLowerCase();
        const sc = scope;
        const all = sc === "all";
        const lim = n => all ? n : 40;

        if ((sc === "calc" || (all && isMath)) && calcText)
            out.push({ kind: "calc", title: calcText, sub: qsTr("Calculator · Enter to copy"), glyph: "calculate", payload: calcText });

        if (sc === "cmd" && t)
            out.push({ kind: "cmd", title: t, sub: qsTr("Run in terminal"), glyph: "terminal", payload: t });

        if (sc === "web" && t)
            out.push({ kind: "web", title: t, sub: qsTr("Search the web"), glyph: "travel_explore", payload: t });

        if (all || sc === "windows") {
            const wins = Hypr.toplevels.values.filter(w => w.title || w.lastIpcObject?.class);
            const matched = wins.filter(w => !lower || `${w.title} ${w.lastIpcObject?.class ?? ""}`.toLowerCase().includes(lower));
            for (const w of matched.slice(0, lim(4)))
                out.push({ kind: "window", title: w.title || w.lastIpcObject?.class, sub: `${w.lastIpcObject?.class ?? ""} · ${qsTr("workspace")} ${w.workspace?.name ?? "?"}`, glyph: "web_asset", icon: w.lastIpcObject?.class ?? "", payload: w.lastIpcObject?.address ?? "" });
        }

        if (all || sc === "apps") {
            const apps = t ? Apps.search(t) : Apps.query("");
            for (const a of apps.slice(0, all ? (t ? 8 : 6) : 60))
                out.push({ kind: "app", title: a.name, sub: a.comment || a.genericName || "", icon: a.icon, entry: a });
        }

        if ((all && t) || sc === "actions") {
            const acts = t ? Actions.query(t) : Actions.query("");
            for (const a of acts.slice(0, all ? 3 : 40))
                out.push({ kind: "action", title: a.name, sub: a.desc, glyph: a.icon, action: a });
        }

        if ((all && lower.length >= 2) || sc === "emoji") {
            let n = 0;
            for (const e of emojiItems) {
                if (!lower || (e.label + " " + e.keywords).toLowerCase().includes(lower)) {
                    out.push({ kind: "emoji", title: e.emoji, sub: e.label, payload: e.emoji });
                    if (++n >= (all ? 2 : 40))
                        break;
                }
            }
        }

        if ((all && lower.length >= 2) || sc === "clip") {
            const hits = clipAll.filter(c => !lower || c.text.toLowerCase().includes(lower));
            for (const c of hits.slice(0, lim(2)))
                out.push({ kind: "clip", title: c.text.replace(/\s+/g, " ").slice(0, 120), sub: qsTr("Clipboard"), glyph: "content_paste", payload: c.id });
        }

        if ((all && lower.length >= 2) || (sc === "files" && lower.length >= 1)) {
            for (const f of fileHits.slice(0, lim(5))) {
                const name = f.split("/").filter(x => x).pop();
                const dir = f.slice(0, f.length - name.length - 1).replace(Quickshell.env("HOME"), "~");
                out.push({ kind: "file", title: name || f, sub: dir, glyph: f.endsWith("/") ? "folder" : "draft", payload: f });
            }
        }

        if (all && t && out.length < 3)
            out.push({ kind: "web", title: t, sub: qsTr("Search the web"), glyph: "travel_explore", payload: t });

        results = out;
        if (current >= out.length)
            current = Math.max(0, out.length - 1);
    }

    function activate(r: var): void {
        if (!r)
            return;
        switch (r.kind) {
        case "app":
            Apps.launch(r.entry);
            break;
        case "window":
            if (r.payload)
                Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ window = "address:${r.payload}" })` : `focuswindow address:${r.payload}`);
            break;
        case "calc":
            Quickshell.execDetached(["wl-copy", r.payload]);
            break;
        case "file":
            Quickshell.execDetached(["xdg-open", r.payload]);
            break;
        case "emoji":
            Quickshell.clipboardText = r.payload;
            break;
        case "clip":
            if (/^\d+$/.test(String(r.payload)))
                Quickshell.execDetached(["sh", "-c", `cliphist decode ${r.payload} | wl-copy`]);
            break;
        case "action":
            if (r.action.command?.length > 0 && r.action.command[0] !== "autocomplete" && r.action.command[0] !== "setMode") {
                if (!SessionManager.exec(r.action.command))
                    Quickshell.execDetached(r.action.command);
            } else if (r.action.command?.[0] === "setMode") {
                Colours.setMode(r.action.command[1]);
            }
            break;
        case "cmd":
            Quickshell.execDetached([...GlobalConfig.general.apps.terminal, "sh", "-c", `${r.payload}; exec $SHELL`]);
            break;
        case "web":
            Quickshell.execDetached(["xdg-open", `https://duckduckgo.com/?q=${encodeURIComponent(r.payload)}`]);
            break;
        }
        close();
    }

    function iconFor(r: var): string {
        return r.icon ? Quickshell.iconPath(r.icon, "") : "";
    }

    // ───────────── async sources ─────────────
    Timer {
        id: debounce
        interval: 90
        onTriggered: {
            const t = root.term;
            const wantFiles = (root.scope === "files" && t.length >= 1) || (root.scope === "all" && t.length >= 2);
            fileProc.running = false;
            if (wantFiles)
                fileProc.search(t);
            else
                root.fileHits = [];

            if (root.scope === "calc" || (root.scope === "all" && root.isMath)) {
                calcProc.running = false;
                calcProc.expr = t;
                calcProc.running = true;
            } else {
                root.calcText = "";
            }
            root.rebuild();
        }
    }

    onQueryChanged: {
        current = 0;
        rebuild();
        debounce.restart();
    }

    Process {
        id: fileProc

        property string needle: ""
        property var acc: []

        function search(text: string): void {
            needle = text;
            acc = [];
            if (!text)
                return;
            // fd is fast, respects .gitignore; searches the home directory only
            command = ["fd", "--ignore-case", "--max-results", "40", "--max-depth", "6", "--type", "f", "--type", "d", "--exclude", ".cache", "--exclude", "node_modules", "--exclude", ".git", "--", text, Quickshell.env("HOME")];
            running = true;
        }

        stdout: SplitParser {
            onRead: line => {
                if (line)
                    fileProc.acc.push(line);
            }
        }
        onExited: {
            root.fileHits = acc.slice();
            root.rebuild();
        }
    }

    Process {
        id: calcProc

        property string expr: ""

        command: ["qalc", "-t", expr]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = text.trim();
                root.calcText = v.split("\n").pop();
                root.rebuild();
            }
        }
    }

    Process {
        id: clipList

        property var acc: []

        command: ["sh", "-c", "cliphist list 2>/dev/null | head -n 200"]
        onStarted: acc = []
        stdout: SplitParser {
            onRead: line => {
                const tab = line.indexOf("\t");
                if (tab > 0 && !line.includes("[[ binary data"))
                    clipList.acc.push({ id: line.slice(0, tab), text: line.slice(tab + 1) });
            }
        }
        onExited: {
            root.clipAll = acc.slice();
            root.rebuild();
        }
    }

    FileView {
        id: emojiFile

        path: `${Quickshell.env("HOME")}/.config/quickshell/rice-settings/ported/modules/emoji/emojis.json`
        onLoaded: {
            try {
                root.emojiItems = JSON.parse(text());
                root.emojiLoaded = true;
            } catch (e) {
                console.warn("Spotlight: could not read emoji data", e);
            }
        }
    }

    Connections {
        target: Hypr.toplevels
        function onValuesChanged(): void {
            if (root.opened)
                root.rebuild();
        }
    }

    IpcHandler {
        target: "spotlight"

        function toggle(): void { root.toggle(); }
        function open(): void { if (!root.opened) root.open(""); }
        function close(): void { root.close(); }
        function search(text: string): void { root.open(text); }
        function status(): string { return JSON.stringify({ opened: root.opened, query: root.query, results: root.results.length }); }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "spotlight"
        description: "Toggle Spotlight search"
        onPressed: root.toggle()
    }

    // ───────────── UI ─────────────
    PanelWindow {
        id: window

        screen: root.targetScreen
        visible: root.opened
        color: "transparent"
        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        WlrLayershell.namespace: "shadow-spotlight"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("black", 0.18)
            opacity: root.opened ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        Rectangle {
            id: card

            width: Math.min(680, window.width - 32)
            height: header.height + chips.height + 6 + (list.count > 0 ? Math.min(list.contentHeight, 440) + 8 : 0) + 20
            x: (window.width - width) / 2
            y: window.height * 0.2
            radius: 26
            color: Qt.alpha(Colours.palette.m3surfaceContainerLow, 0.94)
            border.width: 1
            border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.8)
            clip: true

            scale: root.opened ? 1 : 0.96
            opacity: root.opened ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
            Behavior on height { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            Item {
                id: header

                x: 14
                y: 10
                width: card.width - 28
                height: 56

                MaterialIcon {
                    id: searchIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search"
                    color: Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.large
                }

                TextField {
                    id: search

                    anchors.left: searchIcon.right
                    anchors.leftMargin: 10
                    anchors.right: hint.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    background: null
                    color: Colours.palette.m3onSurface
                    placeholderText: qsTr("Search…  (Tab = next filter, Ctrl+1–9 = pick filter)")
                    placeholderTextColor: Colours.palette.m3outline
                    font.pointSize: 15
                    selectByMouse: true
                    onTextChanged: root.query = text

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Down || (event.key === Qt.Key_N && (event.modifiers & Qt.ControlModifier))) {
                            root.current = Math.min(root.results.length - 1, root.current + 1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier))) {
                            root.current = Math.max(0, root.current - 1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.activate(root.results[root.current]);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            root.close();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Tab) {
                            root.cycleFilter(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Backtab) {
                            root.cycleFilter(-1);
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                            root.setFilter(root.filters[event.key - Qt.Key_1].id);
                            event.accepted = true;
                        }
                    }
                }

                StyledText {
                    id: hint
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.mode ? root.scope : ""
                    color: Colours.palette.m3primary
                    font: Tokens.font.label.medium
                }
            }

            Flickable {
                id: chips

                x: 14
                y: header.y + header.height + 2
                width: card.width - 28
                height: 36
                contentWidth: chipRow.width
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: chipRow

                    height: parent.height
                    spacing: 6

                    Repeater {
                        model: root.filters

                        delegate: Rectangle {
                            id: chip

                            required property var modelData
                            readonly property bool sel: root.scope === modelData.id

                            height: 30
                            anchors.verticalCenter: parent.verticalCenter
                            width: chipContent.implicitWidth + 22
                            radius: 15
                            color: sel ? Colours.palette.m3secondaryContainer : (chipHover.hovered ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainer)

                            Row {
                                id: chipContent

                                anchors.centerIn: parent
                                spacing: 5

                                MaterialIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: chip.modelData.icon
                                    color: chip.sel ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                                    fontStyle: Tokens.font.icon.small
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: chip.modelData.label
                                    color: chip.sel ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.label.medium
                                }
                            }

                            HoverHandler { id: chipHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.setFilter(chip.modelData.id);
                                    search.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            ListView {
                id: list

                x: 8
                y: chips.y + chips.height + 4
                width: card.width - 16
                height: Math.min(contentHeight, 440)
                clip: true
                model: root.results
                currentIndex: root.current
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                ScrollBar.vertical: ScrollBar {}

                delegate: Rectangle {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.current

                    width: list.width - 8
                    height: 52
                    radius: 16
                    color: selected ? Colours.palette.m3secondaryContainer : (rowHover.hovered ? Colours.palette.m3surfaceContainerHighest : "transparent")

                    HoverHandler {
                        id: rowHover
                        onHoveredChanged: if (hovered) root.current = row.index
                    }

                    Item {
                        id: iconBox
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34

                        IconImage {
                            anchors.fill: parent
                            visible: row.modelData.icon !== undefined && row.modelData.icon !== "" && status === Image.Ready
                            source: root.iconFor(row.modelData)
                            asynchronous: true
                        }
                        MaterialIcon {
                            anchors.centerIn: parent
                            visible: row.modelData.kind !== "emoji" && !(row.modelData.icon && root.iconFor(row.modelData))
                            text: row.modelData.glyph ?? "apps"
                            color: row.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.large
                        }
                        StyledText {
                            anchors.centerIn: parent
                            visible: row.modelData.kind === "emoji"
                            text: row.modelData.title
                            font.pixelSize: 26
                        }
                    }

                    Column {
                        anchors.left: iconBox.right
                        anchors.leftMargin: 12
                        anchors.right: kindTag.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        StyledText {
                            width: parent.width
                            visible: row.modelData.kind !== "emoji"
                            text: row.modelData.title
                            elide: Text.ElideRight
                            color: row.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                            font: Tokens.font.body.medium
                        }
                        StyledText {
                            width: parent.width
                            text: row.modelData.sub ?? ""
                            visible: text !== ""
                            elide: Text.ElideMiddle
                            color: row.selected ? Qt.alpha(Colours.palette.m3onSecondaryContainer, 0.75) : Colours.palette.m3outline
                            font: Tokens.font.body.small
                        }
                    }

                    StyledText {
                        id: kindTag
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: ({ app: qsTr("App"), window: qsTr("Window"), file: qsTr("File"), clip: qsTr("Clipboard"), emoji: qsTr("Emoji"), calc: qsTr("Calc"), action: qsTr("Action"), cmd: qsTr("Command"), web: qsTr("Web") })[row.modelData.kind] ?? ""
                        color: Colours.palette.m3outline
                        font: Tokens.font.label.small
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activate(row.modelData)
                    }
                }
            }
        }
    }
}
