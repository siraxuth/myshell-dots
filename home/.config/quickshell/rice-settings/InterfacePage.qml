import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.ported.services as Services
import QtQuick.Effects
import Shadow.Config
import qs.ported.utils as Utils
import "Style.js" as Ui

Item {
    id: page
    property var ctl

    property string output: ""
    readonly property bool custom: !!output && !!ctl.dst.dockDisplays?.[output]
    function hidden(name) {
        return Services.BarPositionPrefs.hidesBar(name) || (!!name && Utils.Strings.testRegexList(GlobalConfig.bar.excludedScreens, name))
    }
    function mode(name) {
        const enabled = Services.BarPositionPrefs.dockFor(name).enabled
        return hidden(name) ? (enabled ? "dock" : "none") : (enabled ? "both" : "taskbar")
    }
    function modeLabel(name) {
        return ({dock:"Dock",taskbar:"Taskbar",both:"Both",none:"Neither"})[mode(name)]
    }
    function setMode(value) {
        if (!output) return
        if (value === "both" || value === "taskbar") {
            const rules = GlobalConfig.bar.excludedScreens
            if (rules.includes(output)) GlobalConfig.bar.excludedScreens = rules.filter(r => r !== output)
        }
        Services.BarPositionPrefs.editDisplay(output,"mode",value)
    }
    function dv(k, d) {
        const c = page.ctl.dst.dockDisplays?.[output] ?? page.ctl.dst.dock
        return c && c[k] !== undefined ? c[k] : d
    }
    readonly property bool joined: dv("layout","floating") === "joined"
    readonly property bool standalone: dv("hideTaskbar",false)
    readonly property bool swapped: dv("swapSides",false)
    function change(key,value) {
        if (output) Services.BarPositionPrefs.editDisplay(output,"dock",key,value)
        else ctl.dset("dock",key,typeof value === "boolean" ? (value ? "on" : "off") : value)
    }
    readonly property string edge: dv("position","bottom")
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property string appScope: dv("appScope","workspace")
    readonly property var pins: dv("pinnedApps",[])
    readonly property bool matched: joined && dv("matchEdge",true)
    readonly property var previewApps: {
        const result = []
        const ids = new Set()
        function add(key) {
            const app = DesktopEntries.heuristicLookup(key)
            if (app && !ids.has(app.id)) { result.push(app); ids.add(app.id) }
        }
        if (dv("showPins",true) || appScope === "pins") for (const key of pins) add(key)
        if (appScope !== "pins" && visible) {
            const mon = Services.Hypr.monitorFor(output ? (Quickshell.screens.find(s=>s.name === output) ?? Quickshell.screens[0]) : page.Window.window?.screen ? Quickshell.screens.find(s=>s.name === page.Window.window.screen.name) ?? Quickshell.screens[0] : Quickshell.screens[0])
            for (const c of Services.Hypr.toplevels.values) {
                if (appScope === "workspace" && c.workspace?.id !== mon?.activeWorkspace?.id) continue
                if (appScope === "monitor" && c.workspace?.monitor !== mon) continue
                if (c.wayland?.appId) add(c.wayland.appId)
            }
        }
        return result.slice(0,5)
    }
    function pinApp(key,remove) {
        if (output) Services.BarPositionPrefs.editDisplay(output,remove ? "dock-unpin" : "dock-pin",key)
        else Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desktop-set",remove ? "dock-unpin" : "dock-pin",key])
        pinSearch.text = ""
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 24
        anchors.topMargin: 6
        contentWidth: width
        contentHeight: col.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Behavior on contentY {
            enabled: !flick.dragging && !flick.flicking
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(e) {
                const max = Math.max(0, flick.contentHeight - flick.height)
                flick.contentY = Math.max(0, Math.min(max, flick.contentY - e.angleDelta.y * Prefs.wheel))
            }
        }

        Column {
            id: col
            width: flick.width
            spacing: 10

            Flow {
                id: outputs
                width: parent.width
                spacing: 10
                readonly property int columns: Math.max(1, Math.min(Quickshell.screens.length + 1, Math.floor((width+10)/212)))
                Repeater {
                    model: [""].concat(Quickshell.screens.map(s => s.name))
                    delegate: Rectangle {
                        id: tile
                        required property string modelData
                        readonly property bool selected: page.output === modelData
                        readonly property var prefs: page.ctl.dst.dockDisplays?.[modelData] ?? page.ctl.dst.dock ?? {}
                        readonly property bool shared: !modelData || !page.ctl.dst.dockDisplays?.[modelData]
                        readonly property string barEdge: Services.BarPositionPrefs.positionFor(modelData)
                        readonly property bool showBar: !page.hidden(modelData)
                        width: Math.floor((outputs.width - 10*(outputs.columns-1))/outputs.columns)
                        height: 88
                        radius: 14
                        color: selected ? "#372e49" : selectMouse.containsMouse ? Ui.hover : Ui.panel
                        border.color: selected ? Ui.accent : Ui.line
                        Rectangle {
                            id: monitor
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            width: 58; height: 39; radius: 6; color: "#191920"; border.color: "#736983"
                            Repeater {
                                model: [tile.barEdge, tile.prefs.position || "bottom"]
                                delegate: Rectangle {
                                    required property int index
                                    required property string modelData
                                    readonly property bool horizontal: modelData === "top" || modelData === "bottom"
                                    readonly property int inset: index && tile.showBar && tile.barEdge === modelData ? 8 : 3
                                    visible: index ? !!tile.prefs.enabled : tile.showBar
                                    width: horizontal ? (index ? 26 : 52) : 4
                                    height: horizontal ? 4 : (index ? 18 : 33)
                                    x: horizontal ? (monitor.width-width)/2 : modelData === "left" ? inset : monitor.width-width-inset
                                    y: !horizontal ? (monitor.height-height)/2 : modelData === "top" ? inset : monitor.height-height-inset
                                    radius: 2
                                    color: index ? Ui.accent : "#8ee0ca"
                                }
                            }
                        }
                        Column {
                            x: 88; width: parent.width - 96; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                            T { width: parent.width; elide: Text.ElideRight; text: tile.modelData || "Shared defaults"; font.pixelSize: 15; font.weight: Font.DemiBold }
                            T { width: parent.width; elide: Text.ElideRight; color: Ui.muted; font.pixelSize: 12
                                text: !tile.modelData ? "New and linked displays" : (tile.shared ? "Linked" : "Custom") + " · " + page.modeLabel(tile.modelData)
                            }
                        }
                        MouseArea {
                            id: selectMouse
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { page.output = tile.modelData; pinSearch.text = "" }
                        }
                    }
                }
            }
            SettingRow {
                visible: !!page.output
                label: page.output + (page.custom ? "  ·  Custom" : "  ·  Linked")
                desc: page.custom ? "Only this display changes. Reset restores shared Dock and taskbar placement." : "Changing a Dock setting creates a separate profile for this display."
                reserved: 182
                Btn {
                    anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                    text: "Use shared settings"
                    visible: page.custom || Services.BarPositionPrefs.hasOverride(page.output)
                    onClicked: {
                        Services.BarPositionPrefs.editDisplay(page.output,"reset")
                        Services.BarPositionPrefs.clearOverride(page.output)
                    }
                }
            }
            SegRow {
                visible: !!page.output
                label: "Show on this display"
                desc: "Choose which panels stay on " + page.output
                options: [{label:"Dock",value:"dock"},{label:"Taskbar",value:"taskbar"},{label:"Both",value:"both"},{label:"Neither",value:"none"}]
                current: page.mode(page.output)
                onChosen: value => page.setMode(value)
            }
            SegRow {
                visible: !!page.output && !page.hidden(page.output)
                label: "Taskbar position"
                desc: "Independent of the Dock edge"
                options: [{label:"Shared",value:"shared"},{label:"Bottom",value:"bottom"},{label:"Top",value:"top"},{label:"Left",value:"left"},{label:"Right",value:"right"}]
                current: Services.BarPositionPrefs.hasOverride(page.output) ? Services.BarPositionPrefs.positionFor(page.output) : "shared"
                onChosen: value => {
                    if (value === "shared") Services.BarPositionPrefs.clearOverride(page.output)
                    else Services.BarPositionPrefs.setPosition(value,page.output)
                }
            }
            Rectangle {
                visible: page.dv("enabled",false)
                width: parent.width
                height: 210
                radius: Ui.radius
                border.color: Ui.line
                gradient: Gradient {
                    GradientStop { position: 0; color: "#343344" }
                    GradientStop { position: 1; color: "#21212c" }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - (page.vertical ? 150 : 80)
                    height: page.vertical ? 150 : 108
                    anchors.verticalCenterOffset: page.vertical ? 0 : page.edge === "top" ? 24 : -24
                    anchors.horizontalCenterOffset: page.vertical ? (page.edge === "left" ? 24 : -24) : 0
                    radius: 12
                    color: "#12ffffff"
                    border.color: "#15ffffff"
                    Row {
                        x: 14; y: 12; spacing: 5
                        Repeater { model: 3; Rectangle { width: 6; height: 6; radius: 3; color: "#55ffffff" } }
                    }
                    Column {
                        x: 14; y: 36; spacing: 9
                        Repeater { model: [0.34,0.7,0.53]; Rectangle { width: (col.width-180)*modelData; height: 6; radius: 3; color: "#22ffffff" } }
                    }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    id: sample
                    anchors.horizontalCenterOffset: page.vertical ? (page.edge === "left" ? -1 : 1)*(parent.width/2-width/2-(page.joined ? 0 : 14)) : 0
                    anchors.verticalCenterOffset: page.vertical ? 0 : (page.edge === "top" ? -1 : 1)*(parent.height/2-height/2-(page.joined ? 0 : 12))
                    width: icons.implicitWidth + 16 + (page.joined && !page.vertical ? 44 : 0)
                    height: icons.implicitHeight + 16 + (page.joined && page.vertical ? 24 : 0)
                    radius: 14
                    opacity: page.dv("enabled",false) ? 1 : .4
                    readonly property color shade: page.dv("background",true) ? Qt.alpha(Services.Colours.palette.m3surface,glass.linked ? Number(glass.prefs.opacity ?? .70) : page.matched ? 1 : Number(page.dv("opacity",.78))) : "transparent"
                    color: page.joined ? "transparent" : shade
                    border.color: !page.joined && page.dv("background",true) ? "#25ffffff" : "transparent"
                    DockCurve {
                        anchors.fill: parent
                        visible: page.joined
                        fill: sample.shade
                        edge: page.edge
                        sweep: page.vertical ? 9 : Number(page.dv("curve",30))*.55
                    }
                    Grid {
                        id: icons
                        anchors.centerIn: parent
                        columns: page.vertical ? 1 : 8
                        spacing: 6
                        T { visible: page.dv("appsButton",true); width: 24; height: 24; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: ""; font.pixelSize: 15 }
                        Repeater {
                            model: page.previewApps.slice(0,page.vertical ? 2 : 5)
                            Image {
                                width: 24; height: 24; sourceSize: Qt.size(48,48)
                                source: modelData.icon === "discord" ? "file:///opt/Discord/discord.png" : Quickshell.iconPath(modelData.icon,"application-x-executable")
                                layer.enabled: page.dv("tint",false)
                                layer.effect: MultiEffect { colorization: 1; colorizationColor: "#e4e4e7" }
                            }
                        }
                        T { visible: page.dv("pinButton",true); width: 24; height: 24; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: ""; color: page.dv("hover",true) ? Ui.muted : Ui.accent }
                    }
                }
                Repeater {
                    model: page.standalone && !page.vertical && col.width > 510 ? 2 : 0
                    delegate: DockCurve {
                        readonly property bool spaces: (index === 0) !== page.swapped
                        visible: spaces ? page.dv("workspaces",true) : page.dv("tray",true) || page.dv("clock",true)
                        width: 112; height: 32
                        x: index === 0 ? 0 : parent.width-width
                        y: page.edge === "top" ? 0 : parent.height-height
                        edge: page.edge; sweep: 12; fill: sample.shade; opacity: sample.opacity
                        T {
                            anchors.centerIn: parent
                            font.pixelSize: 11
                            text: parent.spaces ? "1   2   3   4" : (page.dv("tray",true) ? "●  ●   " : "") + (page.dv("clock",true) ? "12:30" : "")
                        }
                    }
                }
            }

            ToggleRow {
                visible: !page.output
                label: "Enable Dock"
                desc: "Switch apps, open Launcher and control media from the dock."
                checked: page.dv("enabled", false) === true
                onToggled: function(v) { page.change("enabled",v) }
            }
            SegRow {
                label: "Dock shape"
                desc: "Join the dock to a free screen edge or leave a gap around it."
                options: [{label:"Curved edge",value:"joined"},{label:"Floating",value:"floating"}]
                current: page.dv("layout","floating")
                onChosen: v => page.change("layout",v)
            }
            ToggleRow {
                visible: !page.output
                label: "Dock only"
                desc: "Hide the taskbar while the dock is enabled. Your taskbar layout is saved."
                checked: page.standalone
                onToggled: v => page.change("hideTaskbar",v)
            }
            SliderRow {
                visible: page.joined
                label: "Curve width"
                desc: "How far each end sweeps into the screen edge"
                from: 12; to: 54; step: 2; unit: " px"
                value: Number(page.dv("curve",30))
                onCommitted: v => page.change("curve",Math.round(v))
            }
            SegRow {
                label: "Dock position"
                desc: "Which screen edge the dock sits on"
                options: [{ label: "Bottom", value: "bottom" }, { label: "Top", value: "top" }, { label: "Left", value: "left" }, { label: "Right", value: "right" }]
                current: page.dv("position", "bottom")
                onChosen: function(x) { page.change("position",x) }
            }
            SectionTitle { text: "Launcher and Dashboard" }
            SegRow {
                label: "Launcher"
                desc: "Rise from the curved dock or leave a gap above it."
                options: [{label:"Floating",value:"floating"},{label:"Curved",value:"classic"}]
                current: page.dv("launcherMode","floating")
                onChosen: v => page.change("launcherMode",v)
            }
            ToggleRow {
                visible: !glass.linked
                label: "Launcher blur"
                desc: "Blur behind the floating launcher on this display"
                checked: page.dv("launcherBlur",false)
                onToggled: v => page.change("launcherBlur",v)
            }
            ToggleRow {
                label: "Keep dock with Dashboard"
                desc: "Show both panels at the same time"
                checked: page.dv("keepDashboard",true)
                onToggled: v => page.change("keepDashboard",v)
            }
            SectionTitle { text: "Apps on the dock" }
            SegRow {
                label: "Show apps"
                desc: "Choose which windows appear on each display."
                options: [{label:"Workspace",value:"workspace"},{label:"Screen",value:"monitor"},{label:"All",value:"all"},{label:"Pins only",value:"pins"}]
                current: page.appScope
                onChosen: v => page.change("appScope",v)
            }
            ToggleRow {
                visible: page.appScope !== "pins"
                label: "Include pinned apps"
                desc: "Keep shortcuts visible even when the app is closed."
                checked: page.dv("showPins",true)
                onToggled: v => page.change("showPins",v)
            }
            SectionTitle {
                text: "Pinned apps"
                sub: "Right-click an app in the dock to pin or unpin it. You can also search installed apps here."
            }
            Field {
                id: pinSearch
                width: parent.width
                placeholder: "Find an app to pin"
                onAccepted: if (matches.count) page.pinApp(matches.itemAt(0).modelData.id,false)
            }
            Repeater {
                id: matches
                model: pinSearch.text.trim() ? DesktopEntries.applications.values.filter(a=>!page.pins.includes(a.id) && (a.name+" "+a.id).toLowerCase().includes(pinSearch.text.trim().toLowerCase())).slice(0,5) : []
                delegate: SettingRow {
                    required property var modelData
                    id: result
                    label: modelData.name
                    desc: modelData.id
                    reserved: 155
                    Btn {
                        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                        text: "Pin"; primary: true
                        onClicked: page.pinApp(result.modelData.id,false)
                    }
                }
            }
            T { visible: pinSearch.text.trim().length > 0 && matches.count === 0; text: "No unpinned apps found"; color: Ui.muted }
            Repeater {
                model: page.pins
                delegate: SettingRow {
                    id: pinnedRow
                    required property string modelData
                    label: DesktopEntries.heuristicLookup(modelData)?.name || modelData
                    desc: modelData
                    reserved: 155
                    Btn {
                        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                        text: "Unpin"; onClicked: page.pinApp(pinnedRow.modelData,true)
                    }
                }
            }
            SectionTitle { text: "Dock controls" }
            ToggleRow {
                label: "Wi-Fi"
                desc: "Show wireless networks and connection controls"
                checked: page.dv("wifi",true); onToggled: v => page.change("wifi",v)
            }
            ToggleRow {
                label: "Bluetooth"
                desc: "Show paired devices and discovery controls"
                checked: page.dv("bluetooth",true); onToggled: v => page.change("bluetooth",v)
            }
            ToggleRow {
                label: "Battery"
                desc: "Show charge level and power profiles"
                checked: page.dv("battery",true); onToggled: v => page.change("battery",v)
            }
            ToggleRow {
                label: "Keyboard language"
                desc: "Show the current layout and click to switch languages"
                checked: page.dv("language",true); onToggled: v => page.change("language",v)
            }
            ToggleRow {
                label: "Volume control"
                desc: "Hover for devices, scroll for volume or right-click to mute"
                checked: page.dv("volume",true); onToggled: v => page.change("volume",v)
            }
            SectionTitle { visible: page.standalone; text: "Corner controls" }
            SegRow {
                visible: page.standalone
                label: "Workspace side"
                desc: "The clock and tray move to the opposite side."
                options: [{label:page.vertical ? "Top" : "Left",value:"start"},{label:page.vertical ? "Bottom" : "Right",value:"end"}]
                current: page.swapped ? "end" : "start"
                onChosen: v => page.change("swapSides",v==="end")
            }
            ToggleRow {
                visible: page.standalone; label: "Workspaces"; desc: "Click a number or scroll to switch desktops"
                checked: page.dv("workspaces",true); onToggled: v => page.change("workspaces",v)
            }
            ToggleRow {
                visible: page.standalone; label: "System tray"; desc: "Hover for app menus or right-click for the native menu"
                checked: page.dv("tray",true); onToggled: v => page.change("tray",v)
            }
            ToggleRow {
                visible: page.standalone; label: "Clock"; desc: "Click the time to open Dashboard"
                checked: page.dv("clock",true); onToggled: v => page.change("clock",v)
            }
            ToggleRow {
                visible: page.standalone && !page.vertical && page.dv("clock",true)
                label: "Show date"; desc: "Display the date below the time"
                checked: page.dv("date",true); onToggled: v => page.change("date",v)
            }
            SectionTitle { text: "Appearance and behavior" }
            SharedGlass { id: glass; ctl: page.ctl }
            ToggleRow {
                label: "Background"
                desc: "Draw a panel behind the icons"
                checked: page.dv("background", true) === true
                onToggled: function(v) { page.change("background",v) }
            }
            ToggleRow {
                visible: !glass.linked && page.joined && page.dv("background",true)
                label: "Match screen border"
                desc: "Use the solid border color for the dock and both corners."
                checked: page.dv("matchEdge",true)
                onToggled: v => page.change("matchEdge",v)
            }
            SliderRow {
                visible: !glass.linked && !page.matched && page.dv("background",true)
                label: "Opacity"
                desc: "Lower is more see-through"
                from: 0.2; to: 1.0; step: 0.02; decimals: 2
                value: Number(page.dv("opacity", 0.78))
                onCommitted: function(x) { page.change("opacity",Number(x.toFixed(2))) }
            }
            ToggleRow {
                visible: !glass.linked && !page.matched && page.dv("background",true)
                label: "Blur on all displays"
                desc: "Shared compositor effect for transparent docks"
                checked: page.ctl.dst.dock?.blur !== false
                onToggled: function(v) { page.ctl.dset("dock", "blur", v ? "on" : "off") }
            }
            ToggleRow {
                label: "Hover to reveal"
                desc: "Off reserves space so the dock never covers tiled windows."
                checked: page.dv("hover", true) === true
                onToggled: function(v) { page.change("hover",v) }
            }
            ToggleRow {
                label: "Pinned on startup"
                desc: "Start with the dock held open"
                checked: page.dv("pinnedStartup", false) === true
                onToggled: function(v) { page.change("pinnedStartup",v) }
            }

            T { kind: "title"; text: "Buttons"; font.pixelSize: 16; font.bold: true; topPadding: 8 }

            ToggleRow {
                label: "Media player"
                desc: "Hover for controls or click the cover to open the player"
                checked: page.dv("media", true) === true
                onToggled: function(v) { page.change("media",v) }
            }
            ToggleRow {
                label: "Now playing text"
                desc: "Show the song title and artist on wide horizontal docks"
                checked: page.dv("nowText", true) === true
                onToggled: function(v) { page.change("nowText",v) }
            }
            ToggleRow {
                label: "Show pin button"
                desc: "Switch between auto-hide and always visible"
                checked: page.dv("pinButton", true) === true
                onToggled: function(v) { page.change("pinButton",v) }
            }
            ToggleRow {
                label: "Show apps button"
                desc: "Button that opens the app launcher"
                checked: page.dv("appsButton", true) === true
                onToggled: function(v) { page.change("appsButton",v) }
            }
            ToggleRow {
                label: "Tint app icons"
                desc: "Paint icons in a single neutral tone"
                checked: page.dv("tint", false) === true
                onToggled: function(v) { page.change("tint",v) }
            }

            T {
                width: parent.width
                topPadding: 14
                text: "Click an app to cycle through its windows. Middle-click to open a new one."
                color: Ui.muted
                font.pixelSize: 12
            }
        }
    }
}
