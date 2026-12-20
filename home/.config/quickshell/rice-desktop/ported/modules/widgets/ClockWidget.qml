pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.services

Item {
    id: root

    property string variant: "digital"
    property bool bgVisible: true
    readonly property bool analog: ["analog", "materialAnalog", "lumen"].includes(variant)
    readonly property color accent: variant === "lumen" ? Colours.palette.m3tertiary : Colours.palette.m3primary
    readonly property string timeText: `${Time.hourStr}:${Time.minuteStr}${Config.dashboard.showClockSeconds ? `:${Time.format("ss")}` : ""}${Time.amPmStr ? ` ${Time.amPmStr}` : ""}`

    Canvas {
        id: face
        anchors.fill: parent
        visible: root.analog
        renderTarget: Canvas.Image
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const cx = width / 2;
            const cy = height / 2;
            const radius = Math.max(1, Math.min(width, height) * 0.43);
            ctx.save();
            ctx.beginPath();
            ctx.arc(cx, cy, radius, 0, Math.PI * 2);
            ctx.strokeStyle = root.accent.toString();
            ctx.lineWidth = Math.max(1, radius * 0.035);
            ctx.stroke();

            for (let i = 0; i < 60; i++) {
                const angle = i * Math.PI / 30 - Math.PI / 2;
                const major = i % 5 === 0;
                const outer = radius * 0.91;
                const inner = radius * (major ? 0.79 : 0.86);
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(angle) * inner, cy + Math.sin(angle) * inner);
                ctx.lineTo(cx + Math.cos(angle) * outer, cy + Math.sin(angle) * outer);
                ctx.strokeStyle = major ? Colours.palette.m3onSurface.toString() : Colours.palette.m3outline.toString();
                ctx.lineWidth = major ? Math.max(1.5, radius * 0.024) : Math.max(1, radius * 0.01);
                ctx.stroke();
            }

            function hand(angle, length, lineWidth, color) {
                ctx.beginPath();
                ctx.moveTo(cx - Math.cos(angle) * radius * 0.08, cy - Math.sin(angle) * radius * 0.08);
                ctx.lineTo(cx + Math.cos(angle) * length, cy + Math.sin(angle) * length);
                ctx.strokeStyle = color.toString();
                ctx.lineWidth = lineWidth;
                ctx.lineCap = "round";
                ctx.stroke();
            }
            const seconds = Time.seconds;
            const minutes = Time.minutes + seconds / 60;
            const hours = (Time.hours % 12) + minutes / 60;
            hand(hours * Math.PI / 6 - Math.PI / 2, radius * 0.48, Math.max(2.5, radius * 0.055), Colours.palette.m3onSurface);
            hand(minutes * Math.PI / 30 - Math.PI / 2, radius * 0.70, Math.max(1.8, radius * 0.035), root.accent);
            if (variant === "lumen")
                hand(seconds * Math.PI / 30 - Math.PI / 2, radius * 0.75, Math.max(1, radius * 0.012), Colours.palette.m3tertiary);
            ctx.beginPath();
            ctx.arc(cx, cy, Math.max(2, radius * 0.045), 0, Math.PI * 2);
            ctx.fillStyle = root.accent.toString();
            ctx.fill();
            ctx.restore();
        }

        Connections {
            target: Time
            function onSecondsChanged(): void { face.requestPaint(); }
        }
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.max(0, parent.width - Tokens.padding.large * 2)
        spacing: Tokens.spacing.extraSmall
        visible: !root.analog

        StyledText {
            Layout.fillWidth: true
            text: root.variant === "minimal" ? `${Time.hourStr}:${Time.minuteStr}` : root.timeText
            font: root.variant === "minimal" ? Tokens.font.title.large : Tokens.font.headline.large
            color: root.accent
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        StyledText {
            Layout.fillWidth: true
            visible: root.variant !== "minimal"
            text: Time.format("dddd, MMM d")
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }
}
