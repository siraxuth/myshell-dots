pragma ComponentBehavior: Bound

import QtQuick
import Shadow.Config
import qs.ported.services
import qs.ported.components
import qs.ported.modules.launcher.services

Item {
    id: root

    required property ScreenState screenState
    required property var panels

    readonly property bool shouldBeActive: screenState.launcher && Config.launcher.enabled

    readonly property var dock: ShellState.componentsFor(screenState.modelData)?.dockPanel
    readonly property bool floating: !!(dock?.visible || dock?.launcherBlur)
    readonly property bool blur: floating && dock.launcherBlur
    readonly property bool curved: !!(dock?.visible && dock.joined && dock.dc.launcherMode === "classic")
    readonly property bool fused: curved && dock.paintFrame
    readonly property real progress: Math.max(0, Math.min(1, 1 - offsetScale))
    readonly property real flare: curved ? Math.min(26, dock.sweep) : 0
    readonly property string launchEdge: floating && dock.visible ? dock.edge : "bottom"
    readonly property bool sideDock: launchEdge === "left" || launchEdge === "right"
    readonly property real clearance: floating ? (dock.visible ? dock.depth + (curved ? -panels.borderThickness - 1 : 14) : 14) : 0
    readonly property real launchGap: floating ? clearance - (curved ? 0 : 24) * offsetScale : 0
    readonly property real maxHeight: {
        let max = parent.height + Tokens.padding.extraLarge - clearance - (floating ? 36 : 0);
        if (screenState.dashboard)
            max -= panels.dashboard.nonAnimHeight;
        return max;
    }

    readonly property real slideOffset: (-implicitHeight - 5) * offsetScale
    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive)
            implicitHeight = Qt.binding(() => content.implicitHeight);
        else
            implicitHeight = implicitHeight; // Break binding during close anim
    }

    visible: offsetScale < 1
    anchors.bottomMargin: floating ? launchGap : slideOffset
    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth || 630 // Hard coded fallback for first open
    // Reveal from the dock edge, keeping the search field clear of its icons.
    width: implicitWidth * (curved && sideDock ? progress : 1)
    height: implicitHeight * (curved && !sideDock ? progress : 1)
    clip: fused
    opacity: curved ? 1 : progress

    Component.onCompleted: Qt.callLater(() => Apps) // Load apps on init

    Behavior on offsetScale {
        NumberAnimation {
            duration: root.shouldBeActive ? 265 : 195
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.shouldBeActive ? [0.20, 0.72, 0.22, 1, 1, 1] : [0.42, 0, 0.65, 1, 1, 1]
        }
    }

    Rectangle {
        visible: root.floating && !root.curved
        anchors.fill: parent
        radius: 24
        color: root.dock?.linked ? root.dock.glassColor : Qt.alpha(Colours.palette.m3surface, root.blur ? 0.79 : 1)
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3onSurface, 0.14)
    }
    // Draw in bottom-edge coordinates, then rotate to the current output edge.
    Canvas {
        visible: root.curved && !root.fused
        anchors.centerIn: parent
        width: root.width + (root.sideDock ? 0 : 2 * root.flare)
        height: root.height + (root.sideDock ? 2 * root.flare : 0)
        readonly property color tone: root.dock?.linked ? root.dock.glassColor : Qt.alpha(root.dock?.baseTone ?? Colours.palette.m3surface, root.blur ? 0.79 : 1)
        readonly property string edge: root.launchEdge
        onToneChanged: requestPaint()
        onVisibleChanged: requestPaint()
        onEdgeChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const w = root.sideDock ? height : width
            const h = root.sideDock ? width : height
            const f = root.flare
            const r = Math.min(28, h / 3, (w - 2*f) / 3)
            if (r <= 0) return
            if (edge === "top") { c.translate(0,height); c.scale(1,-1) }
            if (edge === "left") { c.translate(width,0); c.rotate(Math.PI/2) }
            if (edge === "right") { c.translate(0,height); c.rotate(-Math.PI/2) }
            c.beginPath()
            c.moveTo(0,h)
            c.arcTo(f,h,f,h-f,f)
            c.lineTo(f,r)
            c.arcTo(f,0,f+r,0,r)
            c.lineTo(w-f-r,0)
            c.arcTo(w-f,0,w-f,r,r)
            c.lineTo(w-f,h-f)
            c.arcTo(w-f,h,w,h,f)
            c.closePath()
            c.fillStyle = tone
            c.fill()
        }
    }
    Loader {
        id: content

        x: root.launchEdge === "left" ? 0 : root.launchEdge === "right" ? root.width - width : (root.width - width) / 2
        y: root.launchEdge === "bottom" ? root.height - height : 0
        opacity: root.curved ? root.progress * root.progress * (3 - 2 * root.progress) : 1

        active: root.shouldBeActive || root.visible

        sourceComponent: Content {
            screenState: root.screenState
            panels: root.panels
            maxHeight: root.maxHeight
        }
    }
}
