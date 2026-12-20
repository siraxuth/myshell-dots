import "center"
import QtQuick
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services

ColumnLayout {
    id: root

    required property var lock
    readonly property real centerScale: Math.min(1, (lock.screen?.height ?? 1440) / 1440)
    readonly property int centerWidth: Tokens.sizes.lock.centerWidth * centerScale

    Layout.preferredWidth: centerWidth
    Layout.fillWidth: false
    Layout.fillHeight: true

    spacing: Tokens.spacing.largeIncreased

    Clock {
        visible: !LockLook.managed
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Tokens.padding.large
        centerScale: root.centerScale
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: root.centerWidth
        Layout.topMargin: Tokens.padding.large
        visible: LockLook.managed
        readonly property string styleName: LockLook.get("clock", "big")
        readonly property bool h24: LockLook.get("clock_24h", true)
        text: Time.format((styleName === "stacked" ? "hh\nmm" : "hh:mm") + (h24 ? "" : " AP"))
        horizontalAlignment: Text.AlignHCenter
        font.family: LockLook.clockFont || Tokens.font.headline.large.family
        font.pixelSize: Math.round(root.centerScale * (styleName === "minimal" ? 52 : styleName === "stacked" ? 75 : 92))
        font.weight: Font.DemiBold
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 24
        color: LockLook.get("accent_clock", false) ? Colours.palette.m3primary : Colours.palette.m3onSurface
    }
    StyledText {
        visible: LockLook.get("date", true)
        Layout.alignment: Qt.AlignHCenter
        text: Time.format("dddd • d MMM").toUpperCase()
        color: Colours.palette.m3onSurface
        font: Tokens.font.title.builders.medium.weight(Font.DemiBold).build()
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: root.centerWidth
        elide: Text.ElideRight
        visible: LockLook.get("greeting", false)
        text: (Time.hours < 5 ? "Good night" : Time.hours < 12 ? "Good morning" : Time.hours < 18 ? "Good afternoon" : "Good evening") + ", " + LockLook.user
        font: Tokens.font.body.medium
    }
    ProfilePic {
        visible: LockLook.get("avatar", true)
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Tokens.spacing.extraExtraLarge * root.centerScale
        Layout.bottomMargin: Tokens.spacing.extraLarge * root.centerScale
        centerWidth: LockLook.managed ? Math.round(root.centerWidth * 0.64) : root.centerWidth
    }

    PasswordInput {
        Layout.alignment: Qt.AlignHCenter
        centerScale: Math.max(0.8, root.centerScale)
        centerWidth: root.centerWidth
        lock: root.lock
    }

    IconTextButton {
        Layout.alignment: Qt.AlignHCenter
        visible: Hypr.canSwitchKbLayout
        type: IconTextButton.Tonal
        icon: "keyboard"
        text: qsTr("Layout · %1").arg(Hypr.kbLayout.toUpperCase())
        Accessible.name: qsTr("Switch keyboard layout. Current layout: %1").arg(Hypr.kbLayoutFull)
        onClicked: Hypr.cycleKbLayout()
    }

    IconTextButton {
        Layout.alignment: Qt.AlignHCenter
        visible: LockLook.get("power", false)
        type: IconTextButton.Tonal
        icon: "power_settings_new"
        text: root.lock.lock.powerMenuRequested ? "Unlock to open power menu" : "Power menu"
        onClicked: root.lock.lock.powerMenuRequested = !root.lock.lock.powerMenuRequested
    }
    StateMessage {
        Layout.fillWidth: true
        pam: root.lock.pam
    }
}
