pragma ComponentBehavior: Bound

import QtQuick
import "../../.." as Shadow
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Shadow.Blobs
import Shadow.Config
import qs.ported.components
import qs.ported.components.containers
import qs.ported.services
import qs.ported.utils
import qs.ported.modules.bar

StyledWindow {
    id: root

    // Stays fixed when the compositor moves this window off a removed output.
    required property ShellScreen output
    readonly property var dockPanel: ShellState.componentsFor(screen)?.dockPanel
    readonly property alias shadowDashboard: shadowDashboard
    readonly property alias shadowHotCorner: shadowHotCorner
    readonly property alias bar: bar
    readonly property alias interactionWrapper: interactions

    readonly property ScreenState screenState: ShellState.forScreen(screen)

    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property bool hasSpecialWorkspace: (monitor?.lastIpcObject.specialWorkspace?.name.length ?? 0) > 0
    readonly property bool hasFullscreenOnNormalWs: monitor?.activeWorkspace?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) ?? false
    readonly property bool hasFullscreen: {
        if (hasSpecialWorkspace) {
            const specialName = monitor?.lastIpcObject.specialWorkspace?.name;
            if (!specialName)
                return false;
            const specialWs = Hypr.workspaces.values.find(ws => ws.name === specialName);
            return specialWs?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) ?? false;
        }
        return hasFullscreenOnNormalWs;
    }

    property real fsTransitionProg: hasFullscreen ? 1 : 0
    readonly property real sdfBorderOffset: 2 * fsTransitionProg // SDFs joins are not exact, so offset by 2px to ensure nothing shows
    readonly property real borderThickness: contentItem.Config.border.thickness * (1 - fsTransitionProg)
    readonly property real borderRounding: contentItem.Config.border.rounding * (1 - fsTransitionProg)
    readonly property real borderLayoutThickness: hasFullscreen ? 0 : contentItem.Config.border.thickness

    readonly property bool notificationBackdropActive: NotificationPanelState.visible && NotificationPanelState.monitorName === root.screen.name
    property color surfaceColour: Colours.tPalette.m3surface

    readonly property int dragMaskPadding: {
        if (focusGrab.active || panels.popouts.isDetached)
            return 0;

        if (monitor?.lastIpcObject.specialWorkspace?.name || monitor?.activeWorkspace?.lastIpcObject.windows > 0)
            return 0;

        const thresholds = [];
        for (const panel of ["dashboard", "launcher", "session", "sidebar"])
            if (contentItem.Config[panel].enabled)
                thresholds.push(contentItem.Config[panel].dragThreshold);
        return Math.max(...thresholds);
    }

    onHasFullscreenChanged: {
        screenState.launcher = false;
        screenState.session = false;
        screenState.dashboard = false;
        screenState.liveWallpaper = false;
        screenState.capture = false;
        panels.popouts.close();
    }

    name: "drawers"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: (shadowHotCorner.open && hasFullscreen) || (fsTransitionProg > 0 && (contentItem.Config.general.showOverFullscreen || screenState.capture)) || (hasSpecialWorkspace && hasFullscreenOnNormalWs) ? WlrLayer.Overlay : WlrLayer.Top
    // >>> shadow-notes: lets the dashboard take keyboard focus so you can type in Notes >>>
    // original: WlrLayershell.keyboardFocus: shadowDashboard.open || screenState.launcher || screenState.session ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.keyboardFocus: shadowDashboard.open || shadowHotCorner.open || screenState.launcher || screenState.session || screenState.dashboard || screenState.liveWallpaper || screenState.capture ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // <<< shadow-notes <<<

    mask: notificationBackdropActive || shadowDashboard.open || shadowDashboard.t > 0.02 ? dashboardRegion : (hasFullscreen && !screenState.capture ? emptyRegion : regions)

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    Behavior on fsTransitionProg {
        Anim {}
    }

    Behavior on surfaceColour {
        CAnim {}
    }

    readonly property bool linked: dockPanel?.linked ?? false
    readonly property bool glassBlur: linked && dockPanel.glassBlur && dockPanel.glassOpacity < 1
    readonly property bool frameBlur: glassBlur && !hasFullscreen
    readonly property bool dashboardBlur: linked ? glassBlur : shadowDashboard.cfg.blur === true
    readonly property bool blurDashboard: shadowDashboard.visible && shadowDashboard.t > 0.01 && dashboardBlur
    readonly property bool blurCapture: panels.capture.visible && dashboardBlur
    readonly property bool blurLauncher: panels.launcher.blur && panels.launcher.visible
    BackgroundEffect.blurRegion: frameBlur || blurDashboard || blurCapture || blurLauncher ? glassRegion : null

    // Use the same inner outline for the shader and the compositor, including the taskbar.
    readonly property real frameLeft: BarPosition.isLeft(bar.position) ? bar.implicitWidth : borderThickness
    readonly property real frameRight: BarPosition.isRight(bar.position) ? bar.implicitWidth : borderThickness
    readonly property real frameTop: BarPosition.isTop(bar.position) ? bar.implicitHeight : borderThickness
    readonly property real frameBottom: BarPosition.isBottom(bar.position) ? bar.implicitHeight : borderThickness
    Region {
        id: glassRegion
        width: root.frameBlur ? root.width : 0
        height: root.frameBlur ? root.height : 0
        Region {
            intersection: Intersection.Subtract
            x: Math.ceil(root.frameLeft)
            y: Math.ceil(root.frameTop)
            width: Math.max(0, root.width - x - Math.ceil(root.frameRight))
            height: Math.max(0, root.height - y - Math.ceil(root.frameBottom))
            radius: Math.ceil(root.borderRounding)
        }
        Region {
            readonly property rect box: root.frameBlur ? root.dockPanel.middleBox : Qt.rect(0,0,0,0)
            x: box.x; y: box.y; width: box.width; height: box.height
        }
        Region {
            readonly property rect box: root.frameBlur ? root.dockPanel.startBox : Qt.rect(0,0,0,0)
            x: box.x; y: box.y; width: box.width; height: box.height
        }
        Region {
            readonly property rect box: root.frameBlur ? root.dockPanel.endBox : Qt.rect(0,0,0,0)
            x: box.x; y: box.y; width: box.width; height: box.height
        }
        DrawerBlur { win: root; bounds: cornerBase.surface }
        DrawerBlur { win: root; bounds: panels.osdRect }
        DrawerBlur { win: root; bounds: panels.dashboardRect }
        DrawerBlur { win: root; bounds: panels.captureRect; blur: root.blurCapture }
        DrawerBlur { win: root; bounds: panels.utilitiesRect }
        DrawerBlur { win: root; bounds: panels.sidebarRect }
        DrawerBlur { win: root; bounds: panels.popoutsRect }
        DrawerBlur { win: root; bounds: panels.sessionRect }
        DrawerBlur { win: root; bounds: panels.notificationsRect }
        DrawerBlur { win: root; bounds: panels.exposedRect(panels.liveWallpaper) }
        Region {
            readonly property rect bounds: panels.launcherRect
            x: Math.round(bounds.x)
            y: Math.round(bounds.y)
            width: root.blurLauncher ? Math.round(bounds.width) : 0
            height: root.blurLauncher ? Math.round(bounds.height) : 0
        }
        Region {
            readonly property rect bounds: shadowDashboard.joinedRect
            x: Math.round(bounds.x)
            y: Math.round(bounds.y)
            width: root.blurDashboard ? Math.round(bounds.width) : 0
            height: root.blurDashboard ? Math.round(bounds.height) : 0
        }
    }
    Region { id: dashboardRegion; item: root.contentItem }

    Shadow.DashboardContent {
        id: shadowDashboard
        enabled: !root.screenState.liveWallpaper && !root.screenState.capture
        visible: cfg.enabled === true && !root.screenState.capture
        onEnabledChanged: if (!enabled && open) close()
        screenName: root.screen.name
        parent: root.contentItem
        readonly property bool nextToDock: !!(root.dockPanel?.visible && root.dockPanel.keepDashboard && root.dockPanel.edge === pos)
        dockOnly: bar.dockOnly
        sharesDockEdge: !!(root.dockPanel?.visible && root.dockPanel.edge === pos && !root.dockPanel.besideTaskbar)
        overDock: nextToDock && root.dockPanel.sensorHovered
        taskbarEdge: nextToDock ? pos : bar.position
        taskbarThickness: nextToDock ? root.dockPanel.depth + (root.dockPanel.joined ? 0 : 12) : bar.isHorizontal ? bar.implicitHeight : bar.implicitWidth
        sharedSurface: root.linked
        seamColor: root.linked ? root.dockPanel.glassColor : root.surfaceColour
        seamThickness: root.borderThickness
        z: 100
    }

    Shadow.HotCorner {
        id: shadowHotCorner
        soundHovered: panels.soundHovered
        parent: root.contentItem
        screenName: root.screen.name
        motionScale: GlobalConfig.appearance.anim.durations.scale
        edgeLeft: root.dockPanel?.visible && root.dockPanel.edge === "left" && root.dockPanel.standalone ? root.dockPanel.depth + (root.dockPanel.joined ? 0 : 12) : BarPosition.isLeft(bar.position) ? bar.implicitWidth : root.borderThickness
        edgeRight: root.dockPanel?.visible && root.dockPanel.edge === "right" && root.dockPanel.standalone ? root.dockPanel.depth + (root.dockPanel.joined ? 0 : 12) : BarPosition.isRight(bar.position) ? bar.implicitWidth : root.borderThickness
        edgeTop: root.dockPanel?.visible && root.dockPanel.edge === "top" && root.dockPanel.standalone ? root.dockPanel.depth + (root.dockPanel.joined ? 0 : 12) : BarPosition.isTop(bar.position) ? bar.implicitHeight : root.borderThickness
        edgeBottom: root.dockPanel?.visible && root.dockPanel.edge === "bottom" && root.dockPanel.standalone ? root.dockPanel.depth + (root.dockPanel.joined ? 0 : 12) : BarPosition.isBottom(bar.position) ? bar.implicitHeight : root.borderThickness
        available: !root.screenState.liveWallpaper && !root.notificationBackdropActive && !shadowDashboard.open && !root.screenState.session && !root.screenState.capture && !root.screenState.launcher
        z: 99
    }

    Region {
        id: emptyRegion

        readonly property rect bounds: panels.notificationsRect

        x: bounds.x
        y: bounds.y
        width: bounds.width
        height: bounds.height

        Region {
            readonly property rect bounds: panels.osdRect

            x: bounds.x
            y: bounds.y
            width: bounds.width
            height: bounds.height
        }
    }

    Regions {
        id: regions

        bar: bar
        panels: panels
        win: root
    }

    HyprlandFocusGrab {
        id: focusGrab

        active: {
            if (shadowDashboard.open) return true;
            const s = root.screenState;
            const conf = root.contentItem.Config;
            if ((s.launcher && conf.launcher.enabled) || (s.session && conf.session.enabled) || (s.sidebar && conf.sidebar.enabled) || s.capture)
                return true;
            if (!conf.dashboard.showOnHover && s.dashboard && conf.dashboard.enabled)
                return true;
            if (s.liveWallpaper)
                return true;
            if (panels.popouts.currentName.startsWith("traymenu") && (panels.popouts.current as StackView)?.depth > 1)
                return true;
            return false;
        }
        windows: root.dockPanel?.visible && ((panels.launcher.floating && root.screenState.launcher) || (shadowDashboard.open && root.dockPanel.keepDashboard)) ? [root, root.dockPanel] : [root]
        onCleared: {
            shadowDashboard.close();
            root.screenState.launcher = false;
            root.screenState.session = false;
            root.screenState.sidebar = false;
            root.screenState.dashboard = false;
            root.screenState.liveWallpaper = false;
            root.screenState.capture = false;
            panels.popouts.hasCurrent = false;
            bar.closeTray();
        }
    }

    MouseArea {
        anchors.fill: parent
        visible: root.notificationBackdropActive
        onClicked: Quickshell.execDetached([Quickshell.env("HOME")+"/.local/bin/shadow-notifications", "close"])
    }

    StyledRect {
        anchors.fill: parent
        opacity: root.notificationBackdropActive || (root.screenState.session && Config.session.enabled) || panels.popouts.detachedMode !== "" ? 0.5 : 0
        color: Colours.palette.m3scrim

        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }

    Item {
        anchors.fill: parent
        // The SDF shader outputs its own antialiasing alpha. Fade the background only.
        opacity: root.linked ? root.dockPanel.glassOpacity : 1
        // Composite the overlapping shapes before applying translucent color once.
        layer.enabled: root.linked && opacity < 1

        BlobGroup {
            id: blobGroup

            color: root.surfaceColour
            smoothing: root.contentItem.Config.border.smoothing
        }

        BlobInvertedRect {
            anchors.fill: parent
            anchors.margins: -50 // Make border thicker to smooth out bulge from closed drawers
            group: blobGroup
            radius: root.borderRounding
            borderLeft: root.frameLeft - anchors.margins - root.sdfBorderOffset
            borderRight: root.frameRight - anchors.margins - root.sdfBorderOffset
            borderTop: root.frameTop - anchors.margins - root.sdfBorderOffset
            borderBottom: root.frameBottom - anchors.margins - root.sdfBorderOffset
        }

        BlobRect {
            group: blobGroup
            deformScale: 0
            readonly property rect box: root.dockPanel?.middleBox ?? Qt.rect(0,0,0,0)
            x: box.x; y: box.y
            implicitWidth: box.width; implicitHeight: box.height
            radius: Math.min(26, root.dockPanel?.sweep ?? 22)
        }
        BlobRect {
            group: blobGroup
            deformScale: 0
            readonly property rect box: cornerBase.coversWing && !shadowHotCorner.atRight ? Qt.rect(0,0,0,0) : root.dockPanel?.startBox ?? Qt.rect(0,0,0,0)
            x: box.x; y: box.y
            implicitWidth: box.width; implicitHeight: box.height
            radius: 20
        }
        BlobRect {
            group: blobGroup
            deformScale: 0
            readonly property rect box: cornerBase.coversWing && shadowHotCorner.atRight ? Qt.rect(0,0,0,0) : root.dockPanel?.endBox ?? Qt.rect(0,0,0,0)
            x: box.x; y: box.y
            implicitWidth: box.width; implicitHeight: box.height
            radius: 20
        }
        BlobRect {
            id: cornerBase
            group: blobGroup
            deformScale: 0
            readonly property rect box: shadowHotCorner.joinedRect
            // Extend the material behind the edge, leaving content and input above the dock.
            readonly property bool dockAtBase: !!root.dockPanel?.paintFrame && root.dockPanel.edge === (shadowHotCorner.atBottom ? "bottom" : "top")
            readonly property rect wing: !dockAtBase ? Qt.rect(0,0,0,0) : shadowHotCorner.atRight ? root.dockPanel.endBox : root.dockPanel.startBox
            // A wing narrower than the panel cannot support its outer curve.
            readonly property bool meetsWing: wing.width > 0 && (shadowHotCorner.atRight ? wing.left <= box.left - 42 : wing.right >= box.right + 42)
            readonly property bool coversWing: box.height > 0 && wing.width > 0 && !meetsWing
            readonly property real extension: dockAtBase ? root.dockPanel.depth : root.borderThickness
            readonly property real baseInset: meetsWing ? (shadowHotCorner.atBottom ? root.height - wing.top : wing.bottom) : root.borderThickness
            readonly property rect surface: {
                if (box.height <= 0) return box
                const left = coversWing ? Math.min(box.left, wing.left) : box.left
                const right = coversWing ? Math.max(box.right, wing.right) : box.right
                return Qt.rect(left, box.y - (shadowHotCorner.atBottom ? 0 : extension), right - left, box.height + extension)
            }
            x: surface.x; y: surface.y
            implicitWidth: surface.width
            implicitHeight: surface.height
            radius: Math.min(root.borderRounding, surface.height / 2)
        }

        // A concave shoulder runs tangent to both the panel and its supporting edge.
        Shape {
            id: shoulder
            readonly property rect box: cornerBase.surface
            readonly property real reach: Math.min(42, box.height / 3) * shadowHotCorner.t
            visible: reach > 0 && !root.hasFullscreen
            width: reach + 30
            height: reach + cornerBase.baseInset
            x: shadowHotCorner.atRight ? box.x - reach : box.right - 30
            y: shadowHotCorner.atBottom ? box.bottom - height : box.y
            transform: Scale {
                origin.x: shoulder.width / 2
                origin.y: shoulder.height / 2
                xScale: shadowHotCorner.atRight ? 1 : -1
                yScale: shadowHotCorner.atBottom ? 1 : -1
            }
            ShapePath {
                fillColor: root.surfaceColour
                strokeWidth: -1
                startX: 0; startY: shoulder.reach
                PathCubic {
                    control1X: shoulder.reach * 0.72; control1Y: shoulder.reach
                    control2X: shoulder.reach; control2Y: shoulder.reach * 0.72
                    x: shoulder.reach; y: 0
                }
                PathLine { x: shoulder.width; y: 0 }
                PathLine { x: shoulder.width; y: shoulder.height }
                PathLine { x: shoulder.reach; y: shoulder.height }
                PathLine { x: shoulder.reach; y: shoulder.reach }
                PathLine { x: 0; y: shoulder.reach }
            }
        }

        PanelBg {
            id: dashBg

            panel: panels.dashboard
            deformAmount: 0.1
        }

        PanelBg {
            id: captureBg

            panel: panels.capture
            implicitWidth: root.linked ? panel.width : 0
            implicitHeight: root.linked ? panel.height : 0
            deformAmount: 0.1
        }

        PanelBg {
            id: liveWallpaperBg

            panel: panels.liveWallpaper
            deformAmount: 0.1
        }

        PanelBg {
            id: launcherBg

            panel: panels.launcher
            // Merge into the same SDF as the dock, behind the icon row.
            readonly property bool fused: panels.launcher.fused && panel.visible
            readonly property real overlap: fused ? 28 : 0
            x: geometry.x - (panels.launcher.launchEdge === "left" ? overlap : 0)
            y: geometry.y - (panels.launcher.launchEdge === "top" ? overlap : 0)
            implicitWidth: fused ? panel.width + (panels.launcher.sideDock ? overlap : 0) : panels.launcher.floating ? 0 : panel.width
            implicitHeight: fused ? panel.height + (panels.launcher.sideDock ? 0 : overlap) : panels.launcher.floating ? 0 : panel.height
            deformAmount: panels.launcher.floating ? 0 : 0.1
        }

        PanelBg {
            id: sessionBg

            panel: panels.session
            deformAmount: 0.2
        }

        PanelBg {
            id: sidebarBg

            readonly property real joinRadius: Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius

            panel: panels.sidebar
            deformAmount: 0.03
            implicitHeight: panel.height * (1 / rawDeformMatrix.m22) + 2
            exclude: panels.sidebar.offsetScale > 0.08 ? [] : [utilsBg]
            topLeftRadius: !panels.barOnRight && panels.barOnBottom ? joinRadius : radius
            bottomLeftRadius: !panels.barOnRight && !panels.barOnBottom ? joinRadius : radius
            topRightRadius: panels.barOnRight && panels.barOnBottom ? joinRadius : radius
            bottomRightRadius: panels.barOnRight && !panels.barOnBottom ? joinRadius : radius
        }

        PanelBg {
            id: osdBg

            panel: panels.osd
            deformAmount: 0.25
        }

        PanelBg {
            id: notifsBg

            panel: panels.notifications
        }

        PanelBg {
            id: utilsBg

            panel: panels.utilities
            deformAmount: panels.sidebar.visible ? 0.1 : 0.15
            exclude: panels.sidebar.offsetScale > 0.08 ? [] : [sidebarBg]
            topLeftRadius: !panels.barOnRight && !panels.barOnBottom ? sidebarBg.joinRadius : radius
            bottomLeftRadius: !panels.barOnRight && panels.barOnBottom ? sidebarBg.joinRadius : radius
            topRightRadius: panels.barOnRight && !panels.barOnBottom ? sidebarBg.joinRadius : radius
            bottomRightRadius: panels.barOnRight && panels.barOnBottom ? sidebarBg.joinRadius : radius
        }

        PanelBg {
            id: popoutBg

            readonly property bool barLeft: BarPosition.isLeft(bar.position)
            readonly property bool barRight: BarPosition.isRight(bar.position)
            readonly property bool barTop: BarPosition.isTop(bar.position)
            readonly property bool barBottom: BarPosition.isBottom(bar.position)
            property real extraScale: panels.popouts.isDetached ? 0 : 0.15

            panel: panels.popoutsWrapper
            deformAmount: panels.popouts.isDetached ? 0.05 : panels.popouts.hasCurrent ? 0.15 : 0.1

            x: geometry.x - (barLeft ? panels.popoutsWrapper.width * extraScale : 0)
            y: geometry.y - (barTop ? panels.popoutsWrapper.height * extraScale : 0)
            implicitWidth: panels.popoutsWrapper.width * (1 + (barLeft || barRight ? extraScale : 0))
            implicitHeight: panels.popoutsWrapper.height * (1 + (barTop || barBottom ? extraScale : 0))

            Behavior on extraScale {
                Anim {}
            }
        }
    }

    Interactions {
        id: interactions

        screen: root.screen
        popouts: panels.popouts
        screenState: root.screenState
        panels: panels
        bar: bar
        borderThickness: root.borderLayoutThickness
        fullscreen: root.hasFullscreen

        Panels {
            id: panels
            hotCorner: shadowHotCorner

            screen: root.screen
            screenState: root.screenState
            bar: bar
            borderThickness: root.borderThickness

            utilities.horizontalStretch: (sidebarBg.rawDeformMatrix.m11 - 1) / 2 + 1
            utilities.deformMatrix: utilsBg.rawDeformMatrix

            capture.surfaceColor: root.linked ? "transparent" : shadowDashboard.p.bg
            captureTransform: captureTransformMatrix
            dashboardTransform: dashTransform
            launcherTransform: launchTransform
            sessionTransform: sessTransform
            sidebarTransform: sideTransform
            osdTransform: volumeTransform
            notificationsTransform: notifsTransform
            utilitiesTransform: utilsTransform

            dashboard.transform: Matrix4x4 {
                id: dashTransform

                matrix: dashBg.deformMatrix
            }
            capture.transform: Matrix4x4 {
                id: captureTransformMatrix
                matrix: captureBg.deformMatrix
            }
            liveWallpaper.transform: Matrix4x4 {
                matrix: liveWallpaperBg.deformMatrix
            }
            launcher.transform: Matrix4x4 {
                id: launchTransform

                matrix: launcherBg.deformMatrix
            }
            session.transform: Matrix4x4 {
                id: sessTransform

                matrix: sessionBg.deformMatrix
            }
            sidebar.transform: Matrix4x4 {
                id: sideTransform

                matrix: sidebarBg.deformMatrix
            }
            osd.transform: Matrix4x4 {
                id: volumeTransform

                matrix: osdBg.deformMatrix
            }
            notifications.transform: Matrix4x4 {
                id: notifsTransform

                matrix: notifsBg.deformMatrix
            }
            utilities.transform: Matrix4x4 {
                id: utilsTransform

                matrix: utilsBg.deformMatrix
            }
            popouts.transform: Matrix4x4 {
                matrix: popoutBg.deformMatrix
            }
        }

        BarWrapper {
            id: bar

            // Direct positioning avoids opposing anchors constraining an edge switch.
            x: BarPosition.isRight(bar.position) ? parent.width - width : 0
            y: BarPosition.isBottom(bar.position) ? parent.height - height : 0
            screen: root.screen
            screenState: root.screenState
            popouts: panels.popouts
            dashboardHitRect: panels.dashboardHitRect

            fullscreen: root.hasFullscreen
        }
    }

    ShellState.ComponentRef {
        screen: root.output
        slot: "rootWindow"
        component: root
    }

    ShellState.ComponentRef {
        screen: root.output
        slot: "interactionWrapper"
        component: interactions
    }

    ShellState.ComponentRef {
        screen: root.output
        slot: "bar"
        component: bar
    }

    ShellState.ComponentRef {
        screen: root.output
        slot: "panels"
        component: panels
    }

    component PanelBg: BlobRect {
        required property Item panel
        readonly property rect geometry: panels.panelGeometry(panel)
        property real deformAmount: 0.15

        group: blobGroup
        x: geometry.x
        y: geometry.y
        implicitWidth: panel.width
        implicitHeight: panel.height
        radius: Tokens.rounding.extraLarge
        deformScale: (deformAmount * Config.appearance.deformScale) / 10000
    }
}
