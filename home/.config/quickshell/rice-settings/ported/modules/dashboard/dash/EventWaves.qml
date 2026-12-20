pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Shadow.Config
import qs.ported.services

Shape {
    id: root

    required property MonthGrid grid
    readonly property var eventData: Events.eventsData
    readonly property string rangePath: buildPath()

    function buildPath(): string {
        const _events = root.eventData;
        const ranges = Events.getRangesForMonth(root.grid.year, root.grid.month);
        if (!ranges.length || !root.grid.contentItem?.children)
            return "";

        const cells = [];
        const children = root.grid.contentItem.children;
        for (let i = 0; i < children.length; ++i) {
            const cell = children[i];
            if (!cell.model?.date || cell.dotCenterY === undefined)
                continue;
            const key = Events.formatDateKey(cell.model.date);
            const left = cell.mapToItem(root, 0, cell.dotCenterY);
            const center = cell.mapToItem(root, cell.width / 2, cell.dotCenterY);
            const right = cell.mapToItem(root, cell.width, cell.dotCenterY);
            cells.push({
                key: key,
                row: Math.round(cell.y),
                leftX: left.x,
                centerX: center.x,
                rightX: right.x,
                y: center.y
            });
        }
        cells.sort((a, b) => a.key.localeCompare(b.key));
        if (!cells.length)
            return "";

        let result = "";
        for (const range of ranges) {
            if (!range.startDate || !range.endDate || range.startDate >= range.endDate)
                continue;
            const covered = cells.filter(cell => cell.key >= range.startDate && cell.key <= range.endDate);
            if (covered.length < 2)
                continue;

            const rows = [];
            for (const cell of covered) {
                let row = rows[rows.length - 1];
                if (!row || row[0].row !== cell.row) {
                    row = [];
                    rows.push(row);
                }
                row.push(cell);
            }

            for (const row of rows) {
                if (!row.length)
                    continue;
                const first = row[0];
                const last = row[row.length - 1];
                const points = [];
                if (first.key > range.startDate)
                    points.push({ x: first.leftX, y: first.y });
                for (const cell of row)
                    points.push({ x: cell.centerX, y: cell.y });
                if (last.key < range.endDate)
                    points.push({ x: last.rightX, y: last.y });
                if (points.length < 2)
                    continue;

                result += `M ${points[0].x.toFixed(2)} ${points[0].y.toFixed(2)} `;
                for (let i = 0; i < points.length - 1; ++i) {
                    const from = points[i];
                    const to = points[i + 1];
                    const bend = i % 2 === 0 ? -2.5 : 2.5;
                    const cx = (from.x + to.x) / 2;
                    const cy = (from.y + to.y) / 2 + bend;
                    result += `Q ${cx.toFixed(2)} ${cy.toFixed(2)} ${to.x.toFixed(2)} ${to.y.toFixed(2)} `;
                }
            }
        }
        return result;
    }

    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    asynchronous: true
    visible: rangePath.length > 0

    ShapePath {
        strokeWidth: 2
        strokeColor: Colours.palette.m3tertiary
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin

        PathSvg { path: root.rangePath }
    }
}
