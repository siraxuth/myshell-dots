//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QS_DROP_EXPENSIVE_FONTS=1
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
//@ pragma DefaultEnv QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import "modules"
import "modules/drawers"
import "modules/background"
import "modules/areapicker"
import "modules/lock"
import "modules/widgets"
import "modules/emoji"
import "modules/spotlight"
import QtQuick
import Quickshell
import qs.ported.services
import "services"

ShellRoot {
    id: root

    settings.watchFiles: false

    Binding {
        target: ShellState
        property: "shellRoot"
        value: root
    }

    GSFLoader {}
    ServiceLoader {}

    UsbService {
        id: usbService
    }

    UsbToast {
        usbService: usbService
    }

    Background {}
    WidgetDesktop {}
    Drawers {}
    AreaPicker {}
    WidgetEditor {}
    WidgetLayoutManager {}
    EmojiPicker {}
    Spotlight {}
    Lock {
        id: lock
    }

    Shortcuts {}
    BatteryMonitor {}
    IdleMonitors {
        lock: lock
    }
}
