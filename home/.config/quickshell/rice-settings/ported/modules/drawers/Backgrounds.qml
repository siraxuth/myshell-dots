import QtQuick
import QtQuick.Shapes
import qs.ported.config
import qs.ported.modules.dashboard as Dashboard
import qs.ported.modules.launcher as Launcher
import qs.ported.modules.notifications as Notifications
import qs.ported.modules.osd as Osd
import qs.ported.modules.session as Session
import qs.ported.modules.sidebar as Sidebar
import qs.ported.modules.utilities as Utilities
import qs.ported.modules.bar.popouts as BarPopouts

Shape {
    id: root

    required property Panels panels
    required property Item bar
    required property real borderThickness
    required property real borderRounding

    anchors.fill: parent
    anchors.margins: root.borderThickness
    anchors.leftMargin: bar.implicitWidth
    preferredRendererType: Shape.CurveRenderer

    Osd.Background {
        wrapper: root.panels.osd // qmllint disable incompatible-type
        rounding: Config.border.rounding

        startX: root.width - root.panels.session.width - root.panels.sidebar.width
        startY: (root.height - wrapper.height) / 2 - rounding
    }

    Notifications.Background {
        wrapper: root.panels.notifications // qmllint disable incompatible-type
        sidebar: sidebar
        rounding: Config.border.rounding

        startX: root.width
        startY: 0
    }

    Session.Background {
        wrapper: root.panels.session // qmllint disable incompatible-type

        startX: root.width - root.panels.sidebar.width
        startY: (root.height - wrapper.height) / 2 - rounding
    }

    Launcher.Background {
        wrapper: root.panels.launcher // qmllint disable incompatible-type

        startX: (root.width - wrapper.width) / 2 - rounding
        startY: root.height
    }

    Dashboard.Background {
        wrapper: root.panels.dashboard // qmllint disable incompatible-type

        startX: (root.width - wrapper.width) / 2 - rounding
        startY: 0
    }

    BarPopouts.Background {
        wrapper: root.panels.popouts // qmllint disable incompatible-type
        invertBottomRounding: wrapper.y + wrapper.height + 1 >= root.height

        startX: wrapper.x
        startY: wrapper.y - rounding * sideRounding
    }

    Utilities.Background {
        wrapper: root.panels.utilities // qmllint disable incompatible-type
        sidebar: sidebar
        rounding: root.borderRounding

        startX: root.width
        startY: root.height
    }

    Sidebar.Background {
        id: sidebar

        wrapper: root.panels.sidebar // qmllint disable incompatible-type
        panels: root.panels
        rounding: root.borderRounding

        startX: root.width
        startY: root.panels.notifications.height
    }
}
