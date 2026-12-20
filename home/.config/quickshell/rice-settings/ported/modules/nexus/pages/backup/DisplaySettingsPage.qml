pragma ComponentBehavior: Bound

import QtQuick
import "../../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Displays & workspaces")
    isSubPage: true

    readonly property var monitors: Displays.monitors
    readonly property var primary: monitors.find(m => m.name === primaryName) ?? monitors.find(m => m.focused) ?? monitors[0] ?? null
    property string primaryName: ""
    property string selectedName: ""
    property string referenceName: ""
    readonly property int snapDistance: 80

    property string arrangeMode: "extend"
    property var positions: ({})
    property var chosenModes: ({})
    property real factor: 0.1
    property real originX: 0
    property real originY: 0
    property int revision: 0

    function normalizedMode(mode: var): string {
        return String(mode ?? "").replace(/Hz$/, "");
    }

    function modeResolution(mode: string): string {
        const match = normalizedMode(mode).match(/^(\d+x\d+)@([\d.]+)$/);
        return match ? match[1] : "";
    }

    function modeRate(mode: string): real {
        const match = normalizedMode(mode).match(/@(\d+(?:\.\d+)?)$/);
        return match ? Number(match[1]) : 0;
    }

    function currentMode(monitor: var): string {
        const saved = chosenModes[monitor.name]?.mode;
        if (saved)
            return saved;
        if (Number(monitor.width) > 0 && Number(monitor.height) > 0)
            return `${monitor.width}x${monitor.height}@${Number(monitor.refreshRate || 60).toFixed(2)}`;
        return normalizedMode(monitor.availableModes?.[0] ?? "");
    }

    function currentScale(monitor: var): real {
        return Number(chosenModes[monitor.name]?.scale ?? monitor.scale ?? 1);
    }

    function resolutionOptions(monitor: var): var {
        const modes = monitor.availableModes ?? [];
        return [...new Set(modes.map(mode => modeResolution(mode)).filter(Boolean))].sort((a, b) => {
            const [aw, ah] = a.split("x").map(Number);
            const [bw, bh] = b.split("x").map(Number);
            return bw * bh - aw * ah || bw - aw;
        });
    }

    function rateOptions(monitor: var): var {
        const resolution = modeResolution(currentMode(monitor));
        return (monitor.availableModes ?? []).map(mode => normalizedMode(mode))
            .filter(mode => modeResolution(mode) === resolution)
            .sort((a, b) => modeRate(b) - modeRate(a));
    }

    function currentTransform(monitor: var): int {
        return Number(chosenModes[monitor.name]?.transform ?? monitor.transform ?? 0);
    }

    function setTransform(name: string, transform: int): void {
        const next = Object.assign({}, chosenModes);
        next[name] = Object.assign({}, next[name] ?? {}, { transform });
        chosenModes = next;
        positions = repairPositions(positions);
        revision++;
        recomputeFit();
    }

    function lineFor(monitor: var, x: int, y: int, mirror: string): string {
        return `monitor=${monitor.name},${currentMode(monitor)},${x}x${y},${currentScale(monitor)},transform,${currentTransform(monitor)}`
            + (mirror ? `,mirror,${mirror}` : "");
    }

    function stackDisplays(vertical: bool): void {
        const next = {};
        let offset = 0;
        for (const monitor of monitors) {
            next[monitor.name] = vertical ? { x: 0, y: offset } : { x: offset, y: 0 };
            const size = effectiveSize(monitor);
            offset += vertical ? size.height : size.width;
        }
        positions = next;
        revision++;
        recomputeFit();
    }

    function effectiveSize(monitor: var): var {
        const match = modeResolution(currentMode(monitor)).match(/^(\d+)x(\d+)$/);
        const scale = currentScale(monitor) || 1;
        const w = match ? Number(match[1]) : monitor.width;
        const h = match ? Number(match[2]) : monitor.height;
        const rotated = currentTransform(monitor) % 2 === 1;
        return { width: Math.round((rotated ? h : w) / scale),
                 height: Math.round((rotated ? w : h) / scale) };
    }

    function validScaleForMode(mode: string, scale: real): bool {
        const match = modeResolution(mode).match(/^(\d+)x(\d+)$/);
        if (!match || !Number.isFinite(scale) || scale <= 0)
            return false;
        return Math.abs(Number(match[1]) / scale - Math.round(Number(match[1]) / scale)) < 0.001
            && Math.abs(Number(match[2]) / scale - Math.round(Number(match[2]) / scale)) < 0.001;
    }

    function validScale(monitor: var, scale: real): bool {
        return validScaleForMode(currentMode(monitor), scale);
    }

    function overlaps(a: var, b: var): bool {
        return a.x < b.x + b.width && a.x + a.width > b.x
            && a.y < b.y + b.height && a.y + a.height > b.y;
    }

    function openPosition(monitor: var, x: real, y: real, occupied: var): var {
        const size = effectiveSize(monitor);
        const xs = [Math.round(x)];
        const ys = [Math.round(y)];
        for (const other of occupied) {
            xs.push(other.x - size.width, other.x + other.width);
            ys.push(other.y - size.height, other.y + other.height);
        }

        let best = null;
        let bestDistance = Infinity;
        for (const candidateX of xs) {
            for (const candidateY of ys) {
                const rect = { x: candidateX, y: candidateY, width: size.width, height: size.height };
                if (occupied.some(other => overlaps(rect, other)))
                    continue;
                const distance = (candidateX - x) ** 2 + (candidateY - y) ** 2;
                if (distance < bestDistance) {
                    best = { x: candidateX, y: candidateY };
                    bestDistance = distance;
                }
            }
        }
        return best ?? { x: Math.round(x), y: Math.round(y) };
    }

    function repairPositions(source: var): var {
        const repaired = {};
        const occupied = [];
        for (const monitor of monitors) {
            const requested = source[monitor.name] ?? { x: 0, y: 0 };
            const p = openPosition(monitor, requested.x, requested.y, occupied);
            const size = effectiveSize(monitor);
            repaired[monitor.name] = p;
            occupied.push({ x: p.x, y: p.y, width: size.width, height: size.height });
        }
        return repaired;
    }

    function placeOther(direction: string): void {
        const other = monitors.find(m => m.name === selectedName);
        const reference = monitors.find(m => m.name === referenceName);
        if (!other || !reference || other.name === reference.name)
            return;
        const origin = positions[reference.name] ?? { x: 0, y: 0 };
        const primarySize = effectiveSize(reference);
        const otherSize = effectiveSize(other);
        let x = origin.x;
        let y = origin.y;
        if (direction === "above" || direction === "below") {
            x += Math.round((primarySize.width - otherSize.width) / 2);
            y += direction === "above" ? -otherSize.height : primarySize.height;
        } else {
            x += direction === "left" ? -otherSize.width : primarySize.width;
            y += Math.round((primarySize.height - otherSize.height) / 2);
        }
        const next = Object.assign({}, positions);
        const occupied = monitors.filter(m => m.name !== other.name).map(m => {
            const pos = positions[m.name] ?? { x: 0, y: 0 };
            const size = effectiveSize(m);
            return { x: pos.x, y: pos.y, width: size.width, height: size.height };
        });
        next[other.name] = openPosition(other, x, y, occupied);
        positions = next;
        revision++;
        recomputeFit();
    }

    function initializeLayout(): void {
        const nextPositions = {};
        const nextModes = {};
        for (const monitor of monitors) {
            nextPositions[monitor.name] = { x: Number(monitor.x || 0), y: Number(monitor.y || 0) };
            nextModes[monitor.name] = {
                mode: Number(monitor.width) > 0 && Number(monitor.height) > 0
                    ? `${monitor.width}x${monitor.height}@${Number(monitor.refreshRate || 60).toFixed(2)}`
                    : normalizedMode(monitor.availableModes?.[0] ?? ""),
                transform: Number(monitor.transform || 0),
                scale: Number(monitor.scale || 1)
            };
        }
        if (!monitors.some(m => m.name === primaryName))
            primaryName = (monitors.find(m => m.focused) ?? monitors[0])?.name ?? "";
        if (!monitors.some(m => m.name === referenceName))
            referenceName = primaryName;
        if (!monitors.some(m => m.name === selectedName) || selectedName === referenceName)
            selectedName = monitors.find(m => m.name !== referenceName)?.name ?? primaryName;
        chosenModes = nextModes;
        positions = repairPositions(nextPositions);
        recomputeFit();
        revision++;
    }

    function recomputeFit(): void {
        if (!monitors.length || canvas.width <= 48 || canvas.height <= 48)
            return;
        let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
        for (const monitor of monitors) {
            const p = positions[monitor.name] ?? { x: Number(monitor.x || 0), y: Number(monitor.y || 0) };
            const size = effectiveSize(monitor);
            minX = Math.min(minX, p.x);
            minY = Math.min(minY, p.y);
            maxX = Math.max(maxX, p.x + size.width);
            maxY = Math.max(maxY, p.y + size.height);
        }
        const spanX = Math.max(1, maxX - minX);
        const spanY = Math.max(1, maxY - minY);
        factor = Math.max(0.001, Math.min((canvas.width - 48) / spanX, (canvas.height - 48) / spanY));
        originX = minX - (canvas.width / factor - spanX) / 2;
        originY = minY - (canvas.height / factor - spanY) / 2;
    }

    function snapPosition(name: string, x: real, y: real): var {
        const monitor = monitors.find(m => m.name === name);
        if (!monitor)
            return { x: Math.round(x), y: Math.round(y) };
        const size = effectiveSize(monitor);
        let nextX = x, nextY = y;
        let distanceX = snapDistance + 1;
        let distanceY = snapDistance + 1;
        const occupied = [];
        for (const other of monitors) {
            if (other.name === name)
                continue;
            const p = positions[other.name];
            if (!p)
                continue;
            const otherSize = effectiveSize(other);
            occupied.push({ x: p.x, y: p.y, width: otherSize.width, height: otherSize.height });
            if (y < p.y + otherSize.height && y + size.height > p.y) {
                for (const edge of [p.x - size.width, p.x + otherSize.width]) {
                    const distance = Math.abs(x - edge);
                    if (distance < distanceX) {
                        nextX = edge;
                        distanceX = distance;
                    }
                }
            }
            if (x < p.x + otherSize.width && x + size.width > p.x) {
                for (const edge of [p.y - size.height, p.y + otherSize.height]) {
                    const distance = Math.abs(y - edge);
                    if (distance < distanceY) {
                        nextY = edge;
                        distanceY = distance;
                    }
                }
            }
        }
        return openPosition(monitor, nextX, nextY, occupied);
    }

    function setMode(name: string, mode: string): void {
        const next = Object.assign({}, chosenModes);
        const selectedMode = normalizedMode(mode);
        const scale = Number(next[name]?.scale ?? 1);
        next[name] = Object.assign({}, next[name] ?? {}, {
            mode: selectedMode,
            scale: validScaleForMode(selectedMode, scale) ? scale : 1
        });
        chosenModes = next;
        positions = repairPositions(positions);
        revision++;
        recomputeFit();
    }

    function setScale(name: string, scale: real): void {
        const monitor = monitors.find(m => m.name === name);
        if (!monitor || !validScale(monitor, scale))
            return;
        const next = Object.assign({}, chosenModes);
        next[name] = Object.assign({}, next[name] ?? {}, { scale: scale });
        chosenModes = next;
        positions = repairPositions(positions);
        revision++;
        recomputeFit();
    }

    function moveMonitor(name: string, x: real, y: real): void {
        const next = Object.assign({}, positions);
        next[name] = snapPosition(name, x, y);
        positions = next;
        revision++;
        recomputeFit();
    }

    function buildLines(): var {
        if (!primary)
            return [];
        const safeName = /^[A-Za-z0-9_.:-]+$/;
        if (monitors.some(m => !safeName.test(String(m.name))))
            return [];
        if (monitors.some(m => (arrangeMode !== "single" || m.name === primary.name)
                && !/^\d+x\d+@\d+(?:\.\d+)?$/.test(currentMode(m))))
            return [];
        if (monitors.some(m => (arrangeMode !== "single" || m.name === primary.name)
                && !validScale(m, currentScale(m))))
            return [];
        const others = monitors.filter(m => m.name !== primary.name);
        const lines = [];
        if (arrangeMode === "single") {
            lines.push(lineFor(primary, 0, 0, ""));
            for (const monitor of others)
                lines.push(`monitor=${monitor.name},disable`);
        } else if (arrangeMode === "mirror") {
            lines.push(lineFor(primary, 0, 0, ""));
            for (const monitor of others)
                lines.push(lineFor(monitor, 0, 0, primary.name));
        } else {
            const rectangles = monitors.map(m => {
                const p = positions[m.name] ?? { x: Number(m.x || 0), y: Number(m.y || 0) };
                const size = effectiveSize(m);
                return { x: p.x, y: p.y, width: size.width, height: size.height };
            });
            if (rectangles.some((rect, index) => rectangles.slice(index + 1).some(other => overlaps(rect, other))))
                return [];
            let minX = Infinity, minY = Infinity;
            for (const monitor of monitors) {
                const p = positions[monitor.name] ?? { x: Number(monitor.x || 0), y: Number(monitor.y || 0) };
                minX = Math.min(minX, p.x);
                minY = Math.min(minY, p.y);
            }
            for (const monitor of monitors) {
                const p = positions[monitor.name] ?? { x: Number(monitor.x || 0), y: Number(monitor.y || 0) };
                lines.push(lineFor(monitor, Math.round(p.x - minX), Math.round(p.y - minY), ""));
            }
        }
        return lines;
    }

    function applyArrangement(): void {
        const lines = buildLines();
        if (!lines.length)
            return;
        Displays.applyLines(lines);
    }

    Component.onCompleted: Qt.callLater(initializeLayout)

    ColumnLayout {
        Connections {
            target: Displays
            function onMonitorsChanged(): void { root.initializeLayout(); }
        }

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap

        SectionHeader { first: true; text: Tr.tr("Arrangement") }
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            Repeater {
                model: [
                    { id: "extend", label: Tr.tr("Extend"), icon: "open_in_full" },
                    { id: "mirror", label: Tr.tr("Mirror"), icon: "join_inner" },
                    { id: "single", label: Tr.tr("Single display"), icon: "stay_primary_landscape" }
                ]
                delegate: IconTextButton {
                    required property var modelData
                    text: modelData.label
                    icon: modelData.icon
                    type: root.arrangeMode === modelData.id ? IconTextButton.Filled : IconTextButton.Tonal
                    enabled: root.monitors.length > 0
                    onClicked: root.arrangeMode = modelData.id
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: root.monitors.length
                ? Tr.tr("Arrange three or more displays by dragging. Each display can have its own orientation, resolution and scale.")
                : Tr.tr("No monitors were reported by Hyprland.")
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.WordWrap
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.arrangeMode === "extend" && root.monitors.length > 1
            spacing: Tokens.spacing.small
            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small
                TextButton { text: Tr.tr("Arrange horizontally"); type: TextButton.Tonal; onClicked: root.stackDisplays(false) }
                TextButton { text: Tr.tr("Arrange vertically"); type: TextButton.Tonal; onClicked: root.stackDisplays(true) }
            }
            StyledText { text: Tr.tr("Move display"); font: Tokens.font.label.medium }
            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small
                Repeater {
                    model: root.monitors
                    delegate: TextButton {
                        required property var modelData
                        text: modelData.name
                        type: root.selectedName === modelData.name ? TextButton.Filled : TextButton.Tonal
                        onClicked: {
                            root.selectedName = modelData.name;
                            if (root.referenceName === modelData.name)
                                root.referenceName = root.monitors.find(m => m.name !== modelData.name)?.name ?? "";
                        }
                    }
                }
            }
            StyledText { text: Tr.tr("Relative to"); font: Tokens.font.label.medium }
            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small
                Repeater {
                    model: root.monitors.filter(m => m.name !== root.selectedName)
                    delegate: TextButton {
                        required property var modelData
                        text: modelData.name
                        type: root.referenceName === modelData.name ? TextButton.Filled : TextButton.Tonal
                        onClicked: root.referenceName = modelData.name
                    }
                }
            }
            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small
                Repeater {
                    model: [ { id: "above", label: Tr.tr("Above") }, { id: "below", label: Tr.tr("Below") },
                             { id: "left", label: Tr.tr("Left") }, { id: "right", label: Tr.tr("Right") } ]
                    delegate: TextButton {
                        required property var modelData
                        text: modelData.label
                        type: TextButton.Tonal
                        onClicked: root.placeOther(modelData.id)
                    }
                }
            }
        }

        StyledRect {
            id: canvas
            visible: root.arrangeMode === "extend" && root.monitors.length > 0
            Layout.fillWidth: true
            implicitHeight: 260
            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainer
            clip: true
            onWidthChanged: root.recomputeFit()
            onHeightChanged: root.recomputeFit()

            Repeater {
                model: root.monitors
                delegate: StyledRect {
                    id: monitorTile
                    required property var modelData
                    readonly property var size: root.effectiveSize(modelData)
                    readonly property bool primaryMonitor: root.primaryName === modelData.name
                    width: Math.max(34, size.width * root.factor)
                    height: Math.max(24, size.height * root.factor)
                    radius: Tokens.rounding.medium
                    color: primaryMonitor ? Colours.palette.m3primaryContainer : Colours.palette.m3secondaryContainer
                    border.width: 1
                    border.color: primaryMonitor ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
                    z: dragArea.drag.active ? 2 : 1

                    function place(): void {
                        const p = root.positions[modelData.name] ?? { x: Number(modelData.x || 0), y: Number(modelData.y || 0) };
                        x = (p.x - root.originX) * root.factor;
                        y = (p.y - root.originY) * root.factor;
                    }
                    Component.onCompleted: place()
                    Connections {
                        target: root
                        function onRevisionChanged(): void { if (!dragArea.drag.active) monitorTile.place(); }
                        function onFactorChanged(): void { if (!dragArea.drag.active) monitorTile.place(); }
                        function onOriginXChanged(): void { if (!dragArea.drag.active) monitorTile.place(); }
                        function onOriginYChanged(): void { if (!dragArea.drag.active) monitorTile.place(); }
                    }
                    StyledText {
                        anchors.centerIn: parent
                        width: parent.width - Tokens.padding.small
                        text: `${monitorTile.modelData.name}${monitorTile.primaryMonitor ? " ★" : ""}\n${monitorTile.size.width} × ${monitorTile.size.height}\n↑ ${[0, 90, 180, 270][root.currentTransform(monitorTile.modelData) % 4]}°`
                        horizontalAlignment: Text.AlignHCenter
                        color: monitorTile.primaryMonitor ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSecondaryContainer
                        font: Tokens.font.label.small
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: dragArea
                        anchors.fill: parent
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        drag.target: monitorTile
                        drag.threshold: 0
                        onPressed: {
                            root.selectedName = monitorTile.modelData.name;
                            if (root.referenceName === root.selectedName)
                                root.referenceName = root.monitors.find(m => m.name !== root.selectedName)?.name ?? "";
                        }
                        onReleased: {
                            const x = monitorTile.x / root.factor + root.originX;
                            const y = monitorTile.y / root.factor + root.originY;
                            root.moveMonitor(monitorTile.modelData.name, x, y);
                            monitorTile.place();
                        }
                    }
                }
            }
        }

        SectionHeader { text: Tr.tr("Resolution, refresh rate & scale") }
        Repeater {
            model: root.monitors
            delegate: ConnectedRect {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: monitorControls.implicitHeight + Tokens.padding.large
                ColumnLayout {
                    id: monitorControls
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Tokens.padding.large
                    spacing: Tokens.spacing.small
                    StyledText {
                        text: `${modelData.name}${root.primaryName === modelData.name ? " ★" : ""}`
                        font: Tokens.font.title.small
                    }
                    StyledText {
                        text: `${modelData.width} × ${modelData.height} · ${Number(modelData.refreshRate || 0).toFixed(2)} Hz`
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                    }
                    TextButton {
                        text: root.primaryName === monitorControls.parent.modelData.name ? Tr.tr("Primary display") : Tr.tr("Use as primary")
                        type: root.primaryName === monitorControls.parent.modelData.name ? TextButton.Filled : TextButton.Tonal
                        onClicked: root.primaryName = monitorControls.parent.modelData.name
                    }
                    StyledText {
                        text: Tr.tr("Primary is used for mirroring and single-display mode.")
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                    }
                    StyledText { text: Tr.tr("Orientation"); color: Colours.palette.m3onSurfaceVariant; font: Tokens.font.label.medium }
                    Flow {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small
                        Repeater {
                            model: [
                                { value: 0, label: Tr.tr("Landscape · 0°") },
                                { value: 1, label: Tr.tr("Portrait · 90°") },
                                { value: 2, label: Tr.tr("Upside down · 180°") },
                                { value: 3, label: Tr.tr("Portrait · 270°") },
                                { value: 4, label: Tr.tr("Flipped · 0°") },
                                { value: 5, label: Tr.tr("Flipped · 90°") },
                                { value: 6, label: Tr.tr("Flipped · 180°") },
                                { value: 7, label: Tr.tr("Flipped · 270°") }
                            ]
                            delegate: TextButton {
                                required property var modelData
                                text: modelData.label
                                type: root.currentTransform(monitorControls.parent.modelData) === modelData.value ? TextButton.Filled : TextButton.Tonal
                                onClicked: root.setTransform(monitorControls.parent.modelData.name, modelData.value)
                            }
                        }
                    }
                    StyledText { text: Tr.tr("Scale"); color: Colours.palette.m3onSurfaceVariant; font: Tokens.font.label.medium }
                    Flow {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small
                        Repeater {
                            model: [1.0, 1.25, 1.5, 1.75, 2.0].filter(scale => root.validScale(monitorControls.parent.modelData, scale))
                            delegate: TextButton {
                                required property real modelData
                                text: `×${modelData}`
                                type: Math.abs(root.currentScale(monitorControls.parent.modelData) - modelData) < 0.01 ? TextButton.Filled : TextButton.Tonal
                                onClicked: root.setScale(monitorControls.parent.modelData.name, modelData)
                            }
                        }
                    }
                    StyledText { text: Tr.tr("Resolution"); color: Colours.palette.m3onSurfaceVariant; font: Tokens.font.label.medium }
                    Flow {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small
                        Repeater {
                            model: root.resolutionOptions(monitorControls.parent.modelData)
                            delegate: TextButton {
                                required property string modelData
                                text: modelData.replace("x", " × ")
                                type: root.modeResolution(root.currentMode(monitorControls.parent.modelData)) === modelData ? TextButton.Filled : TextButton.Tonal
                                onClicked: {
                                    const modes = (monitorControls.parent.modelData.availableModes ?? []).map(mode => root.normalizedMode(mode))
                                        .filter(mode => root.modeResolution(mode) === modelData)
                                        .sort((a, b) => root.modeRate(b) - root.modeRate(a));
                                    if (modes.length)
                                        root.setMode(monitorControls.parent.modelData.name, modes[0]);
                                }
                            }
                        }
                    }
                    StyledText { text: Tr.tr("Refresh rate"); color: Colours.palette.m3onSurfaceVariant; font: Tokens.font.label.medium }
                    Flow {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small
                        Repeater {
                            model: root.rateOptions(monitorControls.parent.modelData)
                            delegate: TextButton {
                                required property string modelData
                                text: `${root.modeRate(modelData).toFixed(2)} Hz`
                                type: root.currentMode(monitorControls.parent.modelData) === modelData ? TextButton.Filled : TextButton.Tonal
                                onClicked: root.setMode(monitorControls.parent.modelData.name, modelData)
                            }
                        }
                    }
                }
            }
        }

        SectionHeader { text: Tr.tr("Workspace behavior") }
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            TextButton {
                text: Tr.tr("Separate per monitor")
                type: WorkspacePrefs.mode === "separate" ? TextButton.Filled : TextButton.Tonal
                onClicked: WorkspacePrefs.setMode("separate")
            }
            TextButton {
                text: Tr.tr("Shared")
                type: WorkspacePrefs.mode === "shared" ? TextButton.Filled : TextButton.Tonal
                onClicked: WorkspacePrefs.setMode("shared")
            }
        }
        InfoRow {
            first: true
            last: true
            label: Tr.tr("Apply display changes")
            subtext: Tr.tr("Choose your arrangement and orientation, then apply. A backup of your previous layout is kept.")
        }
        RowLayout {
            Layout.fillWidth: true
            StyledText {
                Layout.fillWidth: true
                visible: !!Displays.error
                text: Displays.error
                color: Colours.palette.m3error
                wrapMode: Text.Wrap
            }
            TextButton {
                text: Tr.tr("Reset")
                type: TextButton.Tonal
                enabled: root.monitors.length > 0 && !Displays.applying
                onClicked: root.initializeLayout()
            }
            DialogRowButton {
                Layout.fillWidth: false
                Layout.preferredWidth: implicitWidth
                triggerAsButton: true
                rootParent: root.flickable
                icon: "display_settings"
                label: Displays.applying ? Tr.tr("Applying…") : Tr.tr("Apply")
                header: Tr.tr("Apply monitor layout?")
                acceptLabel: Tr.tr("Apply")
                prominentAccept: true
                acceptAllowed: root.buildLines().length > 0 && !Displays.applying
                enabled: root.buildLines().length > 0 && !Displays.applying
                opacity: enabled ? 1 : 0.5
                openWidth: Math.max(1, Math.min(root.flickable.width - Tokens.padding.large * 2, 420))
                openHeight: Math.min(240, root.flickable.height * 0.8)
                content: Component {
                    StyledText {
                        Layout.fillWidth: true
                        text: Tr.tr("The selected layout takes effect now and is saved for the next login. A timestamped backup of the previous layout is kept.")
                        color: Colours.palette.m3onSurfaceVariant
                        wrapMode: Text.WordWrap
                    }
                }
                onAccepted: root.applyArrangement()
            }
        }
        StyledText {
            Layout.fillWidth: true
            visible: !!Displays.message && !Displays.error
            text: Displays.message
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.WordWrap
        }
    }
}
