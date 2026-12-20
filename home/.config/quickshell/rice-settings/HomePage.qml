import Quickshell
import Quickshell.Io
import QtQuick
import "Style.js" as Ui
import Quickshell.Widgets

Item {
    id: page
    property var ctl
    // the "Make it yours" cards (the Settings tour points at them)
    property alias quickArea: quick

    property date now: new Date()
    function greeting() {
        const h = now.getHours()
        return h < 5 ? "Good night" : (h < 12 ? "Good morning" : (h < 18 ? "Good afternoon" : "Good evening"))
    }
    // Light mode (rice-effects lite): for slower computers
    property bool lite: false
    function setLite(on) {
        lite = on
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-effects\" lite \"$1\"", "_", on ? "on" : "off"])
        page.ctl.status = "Light mode " + (on ? "on" : "off")
    }
    Process {
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-effects\" state"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.lite = JSON.parse(text).lite === true } catch (e) { } } }
    }

    // Profiles: the power mode of this computer (power-profiles-daemon). Only the modes this computer has are shown.
    property string profile: ""
    property var profiles: []
    function readProfile() { if (!profProc.running) profProc.running = true }
    function setProfile(k) {
        profile = k
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-services\" profile \"$1\"", "_", k])
        profSoon.restart()
        page.ctl.status = "Profile: " + k.replace("power-saver", "Power saver").replace("balanced", "Balanced").replace("performance", "Performance")
    }
    Timer { id: profSoon; interval: 900; onTriggered: page.readProfile() }
    Process {
        id: profProc
        command: ["bash", "-c", "command -v powerprofilesctl >/dev/null || exit 0; /usr/bin/python3 /usr/bin/powerprofilesctl list 2>/dev/null | grep -oE '^[* ] *(power-saver|balanced|performance):' | tr -d '*: '; echo CUR; /usr/bin/python3 /usr/bin/powerprofilesctl get 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("CUR")
                page.profiles = parts[0].split("\n").map(function(x) { return x.trim() }).filter(function(x) { return x.length > 0 })
                page.profile = parts.length > 1 ? parts[1].trim() : ""
            }
        }
    }

    Timer { interval: 60000; running: page.visible; repeat: true; onTriggered: page.now = new Date() }
    onVisibleChanged: if (visible) { now = new Date(); readProfile() }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: col.implicitHeight + 60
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
            x: Ui.gutter
            y: 12
            width: flick.width - 2 * Ui.gutter
            spacing: Ui.gap
            ClippingRectangle {
                width: parent.width
                height: Math.min(235, width * 0.235)
                radius: 18
                color: Ui.panel
                Image { anchors.fill: parent; source: "Fuji.png"; asynchronous: true; sourceSize.width: 1440; fillMode: Image.PreserveAspectCrop }
                Rectangle { anchors.fill: parent
                    gradient: Gradient { orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#a51c1434" }
                        GradientStop { position: 0.7; color: "transparent" }
                    }
                }
                Column { x: Ui.gutter; anchors.bottom: parent.bottom; anchors.bottomMargin: 26; spacing: 4
                    T { kind: "title"; text: page.greeting(); font.pixelSize: 36; font.bold: true }
                    T { text: Qt.formatDate(page.now,"dddd, d MMMM yyyy"); font.pixelSize: 18 }
                }
            }
            SectionTitle { text: "Quick access" }
            Grid {
                id: quick
                width: parent.width
                columns: width >= 740 ? 3 : 2
                spacing: Ui.gap
                Repeater {
                    model: [8,16,6,18,19,17]
                    delegate: Rectangle {
                        width: Math.floor((quick.width - (quick.columns - 1) * Ui.gap) / quick.columns)
                        height: Ui.row
                        radius: Ui.radius
                        color: hit.containsMouse || activeFocus ? Ui.hover : Ui.panel
                        border.color: hit.containsMouse || activeFocus ? Ui.accent : Ui.line
                        activeFocusOnTab: true
                        Keys.onReturnPressed: page.ctl.page = modelData
                        Behavior on color { ColorAnimation { duration: Ui.motion } }
                        Image { x: 20; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; source: "icons/" + page.ctl.sidebarIcons[modelData] + ".svg"; sourceSize.width: 56; sourceSize.height: 56 }
                        T { x: 64; width: parent.width - 94; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: page.ctl.pages[modelData].name; font.pixelSize: 17; font.weight: Font.Medium }
                        T { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: "›"; font.pixelSize: 26; color: Ui.accent }
                        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.ctl.page = modelData }
                    }
                }
            }
            SectionTitle { text: "Energy" }
            SettingRow {
                label: "Power profile"
                desc: page.profiles.length ? "Adjust performance and battery use" : "Power profiles unavailable"
                reserved: profileButtons.width + 28
                Seg { id: profileButtons; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                    options: ["power-saver","balanced","performance"].filter(k => page.profiles.includes(k)).map(k => ({value:k,label: k === "power-saver" ? "Saver" : k === "balanced" ? "Balanced" : "Performance"}))
                    current: page.profile
                    onChosen: v => page.setProfile(v)
                }
            }
            ToggleRow { label: "Reduce effects"; desc: "Limit blur and animation to reduce graphics work"; checked: page.lite; onToggled: v => page.setLite(v) }
            ToggleRow { label: "Auto-hide widgets"; desc: page.lite ? "Enabled while effects are reduced" : "Pause desktop widgets behind tiled windows"; checked: page.ctl.dst.autoHide === true || page.lite; enabled: !page.lite; onToggled: v => page.ctl.setAutoHide(v) }
            SectionTitle { text: "Visual effects" }
            ToggleRow { label: "Falling stars"; desc: "Decorate Settings while plugged in"; checked: page.ctl.stars; onToggled: v => page.ctl.setStars(v) }

            ToggleRow {
                label: "Window blur"
                desc: "Blur behind notifications and translucent windows"
                checked: page.ctl.hv["decoration.blur.enabled"] !== false
                onToggled: function(v) { page.ctl.hset("decoration.blur.enabled", v) }
            }
            ToggleRow {
                label: "Animations"
                desc: "Windows and workspaces move smoothly. Off is the lightest"
                checked: page.ctl.ha.enabled !== false
                onToggled: function(v) { page.ctl.setAnim("enabled", v) }
            }

            SectionTitle { text: "Scrolling"; sub: "How fast pages move. Try it in the box." }

            SliderRow {
                label: "Settings scroll speed"
                desc: "Wheel and touchpad scrolling in this window"
                from: 0.3; to: 3; step: 0.05; decimals: 2; unit: "x"
                value: Prefs.scroll
                onCommitted: function(v) { Prefs.setScroll(v) }
            }
            // a small place to feel the speed
            Rectangle {
                width: parent.width
                height: 128
                radius: 12
                color: "#141414"
                border.width: 1
                border.color: "#1f1f1f"
                Column {
                    x: 16; y: 14
                    width: 190
                    spacing: 4
                    T { text: "Try it"; font.pixelSize: 14 }
                    T { kind: "reading"; text: "Scroll in the box. The speed above changes how far one notch goes."; color: "#8a8a8a"; font.pixelSize: 11; width: parent.width; wrapMode: Text.WordWrap }
                }
                Rectangle {
                    x: 226; y: 12
                    width: parent.width - 226 - 14
                    height: parent.height - 24
                    radius: 9
                    color: "#0e0e0f"
                    border.width: 1
                    border.color: "#1c1c1e"
                    clip: true
                    Flickable {
                        id: tryFlick
                        anchors.fill: parent
                        anchors.margins: 1
                        contentWidth: width
                        contentHeight: tryCol.height + 12
                        boundsBehavior: Flickable.StopAtBounds
                        Behavior on contentY { enabled: !tryFlick.dragging && !tryFlick.flicking; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: function(e) {
                                const max = Math.max(0, tryFlick.contentHeight - tryFlick.height)
                                tryFlick.contentY = Math.max(0, Math.min(max, tryFlick.contentY - e.angleDelta.y * Prefs.wheel))
                            }
                        }
                        Column {
                            id: tryCol
                            x: 10; y: 6
                            width: parent.width - 28
                            Repeater {
                                model: 40
                                delegate: Rectangle {
                                    width: tryCol.width; height: 26; radius: 6
                                    color: index % 2 === 0 ? Qt.rgba(1, 1, 1, 0.035) : "transparent"
                                    T { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "Line " + (index + 1); font.pixelSize: 12; color: "#9a9aa2" }
                                }
                            }
                        }
                    }
                    // where you are
                    Rectangle {
                        x: parent.width - 6; width: 3; radius: 1.5
                        y: 4 + (parent.height - 8 - height) * (tryFlick.contentHeight > tryFlick.height ? tryFlick.contentY / (tryFlick.contentHeight - tryFlick.height) : 0)
                        height: Math.max(16, (parent.height - 8) * tryFlick.height / Math.max(1, tryFlick.contentHeight))
                        color: "#5a5a60"
                    }
                }
            }

            SectionTitle { text: "Mouse & touchpad"; sub: "System-wide, for every app." }

            SliderRow {
                label: "Mouse wheel speed"
                desc: "How far one notch scrolls, everywhere"
                from: 0.2; to: 3; step: 0.1; decimals: 1; unit: "x"
                value: page.ctl.hv["input.scroll_factor"] !== undefined ? page.ctl.hv["input.scroll_factor"] : 1
                onCommitted: function(v) { page.ctl.hset("input.scroll_factor", Math.round(v * 10) / 10) }
            }
            SliderRow {
                label: "Touchpad scroll speed"
                desc: "Two-finger scrolling, everywhere"
                from: 0.2; to: 3; step: 0.1; decimals: 1; unit: "x"
                value: page.ctl.hv["input.touchpad.scroll_factor"] !== undefined ? page.ctl.hv["input.touchpad.scroll_factor"] : 1
                onCommitted: function(v) { page.ctl.hset("input.touchpad.scroll_factor", Math.round(v * 10) / 10) }
            }
            ToggleRow {
                label: "Natural scrolling"
                desc: "Touchpad: content follows your fingers, like a phone"
                checked: page.ctl.hv["input.touchpad.natural_scroll"] === true
                onToggled: function(v) { page.ctl.hset("input.touchpad.natural_scroll", v) }
            }
            ToggleRow {
                label: "Tap to click"
                desc: "Touchpad: a light tap is a click"
                checked: page.ctl.hv["input.touchpad.tap_to_click"] !== false
                onToggled: function(v) { page.ctl.hset("input.touchpad.tap_to_click", v) }
            }
            SliderRow {
                label: "Pointer speed"
                desc: "How fast the cursor moves"
                from: -1; to: 1; step: 0.05; decimals: 2
                value: page.ctl.hv["input.sensitivity"] !== undefined ? page.ctl.hv["input.sensitivity"] : 0
                onCommitted: function(v) { page.ctl.hset("input.sensitivity", Math.round(v * 20) / 20) }
            }
        }
    }
}
