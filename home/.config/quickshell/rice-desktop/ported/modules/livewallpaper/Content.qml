pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.utils

Item {
    id: root

    required property ScreenState screenState

    readonly property var entries: {
        const words = query.text.trim().toLowerCase().split(/\s+/).filter(Boolean);
        if (!words.length) return Wallpapers.allEntries;
        return Wallpapers.allEntries.filter(entry => {
            const label = (entry.relativePath || entry.name || entry.path.split("/").pop()).toLowerCase();
            return words.every(word => label.includes(word));
        });
    }
    onEntriesChanged: {
        if (!ready) return;
        previewTimer.stop();
        Wallpapers.stopPreview();
        navigated = false;
        headerNavigation = false;
        syncToCurrent();
        Qt.callLater(updateScroll);
    }
    property bool ready: false
    readonly property int itemCount: entries.length
    property int selIndex: 0
    property bool navigated: false
    property bool headerNavigation: false
    property int headerIndex: 0

    readonly property real nonAnimHeight: layout.implicitHeight + Tokens.padding.large * 2

    implicitWidth: 960
    implicitHeight: nonAnimHeight

    focus: true
    onActiveFocusChanged: {
        if (!activeFocus && screenState.liveWallpaper)
            focusTimer.restart();
    }

    function selPath(i: int): string {
        return (i >= 0 && i < entries.length) ? entries[i].path : "";
    }

    function syncToCurrent(): void {
        const c = Wallpapers.actualCurrent;
        if (!c) { selIndex = 0; return; }
        for (let i = 0; i < entries.length; i++) {
            if (entries[i].path === c) { selIndex = i; return; }
        }
        selIndex = 0;
    }

    function move(delta: int): void {
        navigated = true;
        selIndex = Math.max(0, Math.min(itemCount - 1, selIndex + delta));
        previewTimer.restart();
        updateScroll();
    }

    function focusHeader(): void {
        headerIndex = Wallpapers.filterMode === 2 ? 0 : Wallpapers.filterMode === 0 ? 1 : 2;
        headerNavigation = true;
    }

    function chooseFilter(mode: int): void {
        headerNavigation = false;
        navigated = false;
        Wallpapers.filterMode = mode;
    }

    function activateHeaderItem(): void {
        headerNavigation = false;
        switch (headerIndex) {
        case 0:
            root.chooseFilter(2);
            break;
        case 1:
            root.chooseFilter(0);
            break;
        case 2:
            root.chooseFilter(1);
            break;
        case 3:
            root.selectRandom();
            break;
        }
    }

    function updateScroll(): void {
        if (selIndex >= 0 && selIndex < itemCount)
            strip.positionViewAtIndex(selIndex, ListView.Center);
    }

    Timer {
        id: focusTimer
        interval: 0
        repeat: false
        onTriggered: {
            if (!root.screenState.liveWallpaper)
                return;
            root.updateScroll();
            query.forceActiveFocus();
        }
    }

    Component.onCompleted: {
        ready = true;
        navigated = false;
        syncToCurrent();
        focusTimer.restart();
    }
    Component.onDestruction: Wallpapers.stopPreview()

    Connections {
        target: root.screenState

        function onLiveWallpaperChanged(): void {
            if (!root.screenState.liveWallpaper) return;
            root.navigated = false;
            root.headerNavigation = false;
            root.syncToCurrent();
            focusTimer.restart();
        }
    }

    Connections {
        target: Wallpapers

        function onAllEntriesChanged(): void {
            if (root.screenState.liveWallpaper && !root.navigated)
                root.syncToCurrent();
        }
    }

    function handleKey(event) {
        event.accepted = false;
        if (event.key === Qt.Key_Escape) {
            if (query.text.length) { query.clear(); event.accepted = true; return; }
            Wallpapers.stopPreview();
            root.screenState.liveWallpaper = false;
            event.accepted = true;
        } else if (root.headerNavigation && event.key === Qt.Key_Left) {
            root.headerIndex = Math.max(0, root.headerIndex - 1);
            event.accepted = true;
        } else if (root.headerNavigation && event.key === Qt.Key_Right) {
            root.headerIndex = Math.min(3, root.headerIndex + 1);
            event.accepted = true;
        } else if (root.headerNavigation && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            root.activateHeaderItem();
            event.accepted = true;
        } else if (root.headerNavigation && event.key === Qt.Key_Down) {
            root.headerNavigation = false;
            event.accepted = true;
        } else if (!root.headerNavigation && event.key === Qt.Key_Up) {
            root.focusHeader();
            event.accepted = true;
        } else if (!root.headerNavigation && event.key === Qt.Key_Left) {
            root.move(-1);
            event.accepted = true;
        } else if (!root.headerNavigation && (event.key === Qt.Key_Right || event.key === Qt.Key_Down)) {
            root.move(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const path = root.selPath(root.selIndex);
            if (!path) { event.accepted = true; return; }
            if (path) {
                if (Colours.scheme === "dynamic" && path !== Wallpapers.actualCurrent)
                    Wallpapers.previewColourLock = true;
                Wallpapers.setWallpaper(path);
            }
            root.screenState.liveWallpaper = false;
            event.accepted = true;
        } else if (event.key === Qt.Key_Tab) {
            root.selectRandom();
            event.accepted = true;
        } else if (event.key === Qt.Key_Backtab) {
            Wallpapers.cycleColorFilter(false);
            event.accepted = true;
        }
    }

    function selectRandom(): void {
        if (entries.length <= 1) return;
        let idx = selIndex;
        while (idx === selIndex) idx = Math.floor(Math.random() * entries.length);
        selIndex = idx;
        navigated = true;
        previewTimer.restart();
        updateScroll();
    }

    Timer {
        id: previewTimer

        interval: 100
        onTriggered: {
            const path = root.selPath(root.selIndex);
            if (path) Wallpapers.preview(path);
            else Wallpapers.stopPreview();
            query.forceActiveFocus();
        }
    }

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            MaterialIcon {
                text: "wallpaper"
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.medium
            }

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Wallpaper")
                font: Tokens.font.title.medium
                color: Colours.palette.m3onSurface
            }

            IconTextButton {
                id: allFilterButton
                icon: "collections"
                text: qsTr("All")
                isToggle: true
                checked: Wallpapers.filterMode === 2
                border.width: root.headerNavigation && root.headerIndex === 0 ? 2 : 0
                border.color: Colours.palette.m3primary
                onClicked: root.chooseFilter(2)
            }
            IconTextButton {
                id: staticFilterButton
                icon: "image"
                text: qsTr("Static")
                isToggle: true
                checked: Wallpapers.filterMode === 0
                border.width: root.headerNavigation && root.headerIndex === 1 ? 2 : 0
                border.color: Colours.palette.m3primary
                onClicked: root.chooseFilter(0)
            }
            IconTextButton {
                id: liveFilterButton
                icon: "smart_display"
                text: qsTr("Live")
                isToggle: true
                checked: Wallpapers.filterMode === 1
                border.width: root.headerNavigation && root.headerIndex === 2 ? 2 : 0
                border.color: Colours.palette.m3primary
                onClicked: root.chooseFilter(1)
            }
            IconTextButton {
                id: randomButton
                icon: "shuffle"
                text: qsTr("Random")
                border.width: root.headerNavigation && root.headerIndex === 3 ? 2 : 0
                border.color: Colours.palette.m3primary
                onClicked: { root.headerNavigation = false; root.selectRandom(); }
            }

            StyledText {
                text: qsTr("↑ Menu  ← → Navigate  Enter Select")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: 14
            color: Colours.palette.m3surfaceContainer
            border.color: query.activeFocus ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
            MaterialIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "search"; color: Colours.palette.m3primary; fontStyle: Tokens.font.icon.medium }
            TextInput {
                id: query
                x: 48
                width: parent.width - 164
                anchors.verticalCenter: parent.verticalCenter
                focus: true
                clip: true
                selectByMouse: true
                color: Colours.palette.m3onSurface
                font: Tokens.font.body.medium
                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    if (event.modifiers & Qt.ControlModifier) return;
                    root.handleKey(event);
                }
                StyledText { visible: !query.text && !query.preeditText; text: qsTr("Search wallpapers by name…"); color: Colours.palette.m3onSurfaceVariant; font: query.font }
            }
            StyledText { anchors.right: parent.right; anchors.rightMargin: 48; anchors.verticalCenter: parent.verticalCenter; text: root.itemCount + " / " + Wallpapers.allEntries.length; color: Colours.palette.m3onSurfaceVariant; font: Tokens.font.body.small }
            MaterialIcon { visible: query.text.length > 0; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "close"; color: Colours.palette.m3onSurface; fontStyle: Tokens.font.icon.medium
                MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: { query.clear(); query.forceActiveFocus(); } }
            }
        }
        // Color filter bar
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small

            // Active badge
            StyledRect {
                anchors.verticalCenter: parent.verticalCenter
                color: Wallpapers.colorFilter !== "" ? Colours.palette.m3secondaryContainer : "transparent"
                radius: Tokens.rounding.small
                implicitWidth: badgeRow.implicitWidth + (Wallpapers.colorFilter !== "" ? Tokens.padding.medium : Tokens.padding.small)
                implicitHeight: 26

                Row {
                    id: badgeRow
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        text: "palette"
                        fontStyle: Tokens.font.icon.small
                        color: Wallpapers.colorFilter !== "" ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3outline
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        text: {
                            if (!Wallpapers.colorFilter || Wallpapers.colorFilter === "") return qsTr("All");
                            const map = {"red": qsTr("Red"), "orange": qsTr("Orange"), "yellow": qsTr("Yellow"), "green": qsTr("Green"), "blue": qsTr("Blue"), "purple": qsTr("Purple"), "pink": qsTr("Pink"), "white": qsTr("White"), "black": qsTr("Black")};
                            return map[Wallpapers.colorFilter] || Wallpapers.colorFilter;
                        }
                        font: Tokens.font.body.small
                        color: Wallpapers.colorFilter !== "" ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    MaterialIcon {
                        visible: Wallpapers.colorFilter !== ""
                        text: "close"
                        fontStyle: Tokens.font.icon.small
                        color: Colours.palette.m3onSecondaryContainer
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                StateLayer {
                    radius: parent.radius
                    disabled: Wallpapers.colorFilter === ""
                    onClicked: Wallpapers.colorFilter = ""
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1; height: 18
                color: Colours.palette.m3outlineVariant
            }

            // Color pills
            Repeater {
                model: [
                    { id: "red", hex: "#E53935" },
                    { id: "orange", hex: "#FB8C00" },
                    { id: "yellow", hex: "#FDD835" },
                    { id: "green", hex: "#4CAF50" },
                    { id: "blue", hex: "#2196F3" },
                    { id: "purple", hex: "#9C27B0" },
                    { id: "pink", hex: "#EC407A" },
                    { id: "white", hex: "#FFFFFF" },
                    { id: "black", hex: "#1A1A1A" }
                ]

                delegate: Item {
                    id: pillDel
                    required property var modelData
                    readonly property bool isSelected: Wallpapers.colorFilter === modelData.id

                    anchors.verticalCenter: parent.verticalCenter
                    width: isSelected ? 28 : 20
                    height: 20

                    Behavior on width { Anim { duration: 150 } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width; height: parent.height
                        radius: Tokens.rounding.small
                        color: pillDel.modelData.hex
                        border.width: pillDel.isSelected ? 2 : (pillDel.modelData.id === "black" || pillDel.modelData.id === "white" ? 1 : 0)
                        border.color: pillDel.isSelected ? Colours.palette.m3onSurface : Colours.palette.m3outlineVariant

                        StateLayer {
                            radius: parent.radius
                            onClicked: {
                                if (Wallpapers.colorFilter === pillDel.modelData.id)
                                    Wallpapers.colorFilter = "";
                                else
                                    Wallpapers.colorFilter = pillDel.modelData.id;
                            }
                        }
                    }
                }
            }
        }

        // Empty state
        StyledText {
            visible: root.entries.length === 0
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: query.text.length ? qsTr("No matches. Press Esc to clear your search.") : qsTr("No wallpapers found for this filter.")
            color: Colours.palette.m3onSurfaceVariant
        }

        // Tile strip
        ListView {
            id: strip

            visible: root.entries.length > 0
            Layout.fillWidth: true
            implicitHeight: 180
            clip: true
            orientation: ListView.Horizontal
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: width
            reuseItems: true
            spacing: Tokens.spacing.medium
            model: root.entries

            Behavior on contentX { Anim {} }

            delegate: Tile {
                required property int index
                required property var modelData

                wallpaperPath: modelData.path
                active: root.selIndex === index
                onClicked: {
                    root.headerNavigation = false;
                    root.selIndex = index;
                    const path = modelData.path;
                    if (Colours.scheme === "dynamic" && path !== Wallpapers.actualCurrent)
                        Wallpapers.previewColourLock = true;
                    Wallpapers.setWallpaper(path);
                    root.screenState.liveWallpaper = false;
                }
            }
        }
    }

    component Tile: Item {
        id: tile

        property string wallpaperPath
        property bool active
        signal clicked

        readonly property bool isVideo: Wallpapers.isVideoPath(wallpaperPath)
        readonly property string thumbPath: {
            if (!wallpaperPath) return "";
            return Wallpapers.thumbnailIndex[Wallpapers.cleanWallpaperPath(wallpaperPath)]
                || (isVideo ? Wallpapers.thumbPath(wallpaperPath) : Wallpapers.cleanWallpaperPath(wallpaperPath));
        }

        readonly property string formatIcon: isVideo ? "smart_display" : "image"
        readonly property string formatText: {
            let props = Wallpapers.propertiesCache[wallpaperPath];
            if (props) {
                let str = typeof props === "string" ? props : (props.info || "");
                let parts = str.split(", ");
                if (parts.length >= 2) return parts[1].trim();
            }
            return wallpaperPath.split(".").pop().toUpperCase();
        }
        readonly property string fpsText: {
            let props = Wallpapers.propertiesCache[wallpaperPath];
            if (props) {
                let str = typeof props === "string" ? props : (props.info || "");
                let parts = str.split(", ");
                if (parts.length === 3) return parts[2].trim();
            }
            return "";
        }
        readonly property string resText: {
            let props = Wallpapers.propertiesCache[wallpaperPath];
            if (props) {
                let str = typeof props === "string" ? props : (props.info || "");
                let parts = str.split(", ");
                return parts[0].trim();
            }
            let fileName = wallpaperPath.split("/").pop();
            return fileName.substring(0, fileName.lastIndexOf(".")) || fileName;
        }

        implicitWidth: 200
        implicitHeight: thumb.implicitHeight + lbl.implicitHeight + Tokens.spacing.small

        StyledClippingRect {
            id: thumb

            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            implicitWidth: tile.width
            implicitHeight: Math.round(implicitWidth / 16 * 9)
            radius: Tokens.rounding.medium
            color: tile.active ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHigh
            border.width: tile.active ? 3 : 0
            border.color: Colours.palette.m3primary

            MaterialIcon {
                anchors.centerIn: parent
                text: tile.formatIcon
                color: tile.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).build()
                visible: !preview.visible
            }

            Image {
                id: preview

                anchors.fill: parent
                visible: status === Image.Ready
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize.width: 384
                sourceSize.height: 216
                source: tile.thumbPath ? "file://" + tile.thumbPath : ""
            }

            // Format badge (top-left)
            StyledRect {
                z: 2
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: Tokens.spacing.extraSmall
                visible: tile.formatText !== ""
                color: Qt.rgba(Colours.palette.m3surfaceContainer.r, Colours.palette.m3surfaceContainer.g, Colours.palette.m3surfaceContainer.b, 0.85)
                radius: Tokens.rounding.small
                implicitWidth: fmtRow.implicitWidth + Tokens.padding.small * 2
                implicitHeight: fmtRow.implicitHeight + 2

                Row {
                    id: fmtRow
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        text: tile.formatIcon
                        fontStyle: Tokens.font.icon.small
                        color: Colours.palette.m3onSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: tile.formatText
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // FPS badge (top-right, videos only)
            StyledRect {
                z: 2
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: Tokens.spacing.extraSmall
                visible: tile.fpsText !== ""
                color: Qt.rgba(Colours.palette.m3surfaceContainer.r, Colours.palette.m3surfaceContainer.g, Colours.palette.m3surfaceContainer.b, 0.85)
                radius: Tokens.rounding.small
                implicitWidth: fpsRow.implicitWidth + Tokens.padding.small * 2
                implicitHeight: fpsRow.implicitHeight + 2

                Row {
                    id: fpsRow
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        text: "speed"
                        fontStyle: Tokens.font.icon.small
                        color: Colours.palette.m3onSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: tile.fpsText
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            StateLayer {
                radius: thumb.radius
                onClicked: tile.clicked()
            }
        }

        StyledText {
            id: lbl

            anchors.top: thumb.bottom
            anchors.topMargin: Tokens.spacing.small
            anchors.horizontalCenter: parent.horizontalCenter

            width: thumb.width - Tokens.padding.medium * 2
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle
            maximumLineCount: 1
            text: tile.wallpaperPath.split("/").pop()
            font: Tokens.font.body.small
            color: tile.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
        }
    }
}
