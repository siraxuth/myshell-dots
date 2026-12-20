pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services

Scope {
    id: root

    property bool opened: false
    property ShellScreen targetScreen: Quickshell.screens[0] ?? null
    property var items: []
    property var recent: []
    property string category: "all"
    property string query: ""
    property string hoveredLabel: ""

    readonly property var categories: [
        { id: "all", icon: "apps", label: "ทั้งหมด" },
        { id: "recent", icon: "history", label: "ล่าสุด" },
        { id: "smileys-emotion", icon: "mood", label: "ใบหน้า" },
        { id: "people-body", icon: "person", label: "ผู้คน" },
        { id: "animals-nature", icon: "pets", label: "ธรรมชาติ" },
        { id: "food-drink", icon: "restaurant", label: "อาหาร" },
        { id: "travel-places", icon: "travel_explore", label: "เดินทาง" },
        { id: "events", icon: "celebration", label: "เทศกาล" },
        { id: "activities", icon: "sports_soccer", label: "กิจกรรม" },
        { id: "objects", icon: "lightbulb", label: "สิ่งของ" },
        { id: "symbols", icon: "favorite", label: "สัญลักษณ์" },
        { id: "flags", icon: "flag", label: "ธง" }
    ]

    readonly property var filtered: {
        const needle = query.trim().toLowerCase();
        if (needle)
            return items.filter(item => (item.label + " " + item.keywords).toLowerCase().includes(needle));
        if (category === "recent")
            return recent.map(glyph => items.find(item => item.emoji === glyph)).filter(item => item !== undefined);
        if (category === "all")
            return items;
        return items.filter(item => item.group === category);
    }

    function toggle(): void {
        if (opened) {
            opened = false;
            return;
        }
        targetScreen = ShellState.forActive()?.modelData ?? Quickshell.screens[0];
        category = "all";
        query = "";
        opened = true;
        Qt.callLater(() => search.forceActiveFocus());
    }

    function choose(item): void {
        Quickshell.clipboardText = item.emoji;
        recent = [item.emoji].concat(recent.filter(glyph => glyph !== item.emoji)).slice(0, 24);
        recentFile.setText(JSON.stringify(recent));
        opened = false;
    }

    FileView {
        id: recentFile
        path: `${Quickshell.env("HOME")}/.local/state/rice/ported-ui/emoji-recent.json`
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                if (Array.isArray(saved))
                    root.recent = saved.filter(glyph => typeof glyph === "string").slice(0, 24);
            } catch (error) {
                console.warn("Emoji picker: could not read recent emojis", error);
            }
        }
    }

    FileView {
        path: `${Quickshell.env("HOME")}/.config/quickshell/rice-settings/ported/modules/emoji/emojis.json`
        onLoaded: {
            try {
                root.items = JSON.parse(text());
            } catch (error) {
                console.warn("Emoji picker: could not read emoji data", error);
            }
        }
    }

    IpcHandler {
        target: "emoji"
        function toggle(): void { root.toggle(); }
        function open(): void { if (!root.opened) root.toggle(); }
        function close(): void { root.opened = false; }
        function status(): string { return JSON.stringify({ opened: root.opened, items: root.items.length, category: root.category, query: root.query, results: root.filtered.length }); }
    }

    PanelWindow {
        id: window
        screen: root.targetScreen
        visible: root.opened
        color: "transparent"
        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        WlrLayershell.namespace: "shadow-emoji"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut {
            sequence: "Escape"
            onActivated: root.opened = false
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.opened = false
        }

        Rectangle {
            id: card
            width: Math.min(760, window.width - 32)
            height: Math.min(610, window.height - 32)
            anchors.centerIn: parent
            radius: Tokens.rounding.extraLarge
            color: Colours.palette.m3surfaceContainerLow
            border.width: 1
            border.color: Colours.palette.m3outlineVariant
            clip: true

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            Column {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                Row {
                    width: parent.width
                    height: 42
                    spacing: 12

                    Rectangle {
                        width: 42
                        height: 42
                        radius: 14
                        color: Colours.palette.m3primaryContainer
                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "mood"
                            color: Colours.palette.m3onPrimaryContainer
                            fontStyle: Tokens.font.icon.medium
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        StyledText {
                            text: "Emoji"
                            font: Tokens.font.title.medium
                        }
                        StyledText {
                            text: "เลือกแล้วคัดลอกทันที"
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                        }
                    }

                    Item { width: Math.max(0, parent.width - 42 - 12 - 190 - 36); height: 1 }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "close"
                        onClicked: root.opened = false
                        Accessible.name: "ปิดตัวเลือกอิโมจิ"
                    }
                }

                SearchBar {
                    id: search
                    width: parent.width
                    height: 48
                    placeholderText: "ค้นหาอิโมจิ เช่น smile, heart, cat"
                    onTextChanged: {
                        root.query = text;
                        if (grid)
                            grid.positionViewAtBeginning();
                    }
                    onAccepted: {
                        if (root.filtered.length > 0)
                            root.choose(root.filtered[0]);
                    }
                    Keys.onDownPressed: {
                        if (root.filtered.length > 0) {
                            grid.currentIndex = 0;
                            grid.forceActiveFocus();
                        }
                    }
                }

                Flickable {
                    width: parent.width
                    height: 42
                    contentWidth: tabs.width
                    contentHeight: height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: tabs
                        height: parent.height
                        spacing: 7

                        Repeater {
                            model: root.categories
                            delegate: Rectangle {
                                id: tab
                                required property var modelData
                                readonly property bool selected: root.category === modelData.id && !root.query
                                width: tabRow.implicitWidth + 24
                                height: 36
                                radius: 18
                                color: selected ? Colours.palette.m3secondaryContainer : tabHover.hovered ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainer

                                Row {
                                    id: tabRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    MaterialIcon {
                                        text: tab.modelData.icon
                                        color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                                        fontStyle: Tokens.font.icon.small
                                    }
                                    StyledText {
                                        text: tab.modelData.label
                                        color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                                        font: Tokens.font.label.medium
                                    }
                                }
                                HoverHandler { id: tabHover }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.query = "";
                                        search.clear();
                                        root.category = tab.modelData.id;
                                        grid.currentIndex = 0;
                                        grid.positionViewAtBeginning();
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Colours.palette.m3outlineVariant
                }

                Item {
                    width: parent.width
                    height: Math.max(0, parent.height - 42 - 48 - 42 - 1 - 38 - 16 * 5)

                    GridView {
                        id: grid
                        anchors.fill: parent
                        anchors.rightMargin: 8
                        clip: true
                        cellWidth: 64
                        cellHeight: 62
                        model: root.filtered
                        keyNavigationWraps: true
                        highlightMoveDuration: 0
                        ScrollBar.vertical: ScrollBar {}

                        Keys.onReturnPressed: if (currentIndex >= 0) root.choose(root.filtered[currentIndex])
                        Keys.onEnterPressed: if (currentIndex >= 0) root.choose(root.filtered[currentIndex])
                        Keys.onEscapePressed: root.opened = false

                        delegate: Rectangle {
                            id: tile
                            required property var modelData
                            required property int index
                            width: 56
                            height: 56
                            radius: 14
                            color: grid.activeFocus && grid.currentIndex === index ? Colours.palette.m3primaryContainer : tileHover.hovered ? Colours.palette.m3surfaceContainerHighest : "transparent"

                            StyledText {
                                anchors.centerIn: parent
                                text: tile.modelData.emoji
                                font.pixelSize: 30
                            }
                            HoverHandler {
                                id: tileHover
                                onHoveredChanged: root.hoveredLabel = hovered ? tile.modelData.label : ""
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.choose(tile.modelData)
                            }
                        }
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: root.filtered.length === 0
                        text: root.query ? "ไม่พบอิโมจิที่ตรงกับคำค้น" : "ยังไม่มีอิโมจิที่ใช้ล่าสุด"
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.medium
                    }
                }

                Row {
                    width: parent.width
                    height: 38
                    spacing: 8
                    MaterialIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "content_copy"
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.small
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 160
                        elide: Text.ElideRight
                        text: root.hoveredLabel || "คลิกเพื่อคัดลอก • Enter เลือกตัวแรก • Esc ปิด"
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.filtered.length + " รายการ"
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                    }
                }
            }
        }
    }
}
