import QtQuick
import "../../../Style.js" as Ui
import Shadow.Config
import qs.ported.components
import qs.ported.services

ButtonBase {
    id: root

    property alias icon: label.text
    readonly property alias label: label

    Accessible.name: icon

    font: Tokens.font.icon.medium
    padding: type === IconButton.Text ? Tokens.padding.extraSmall / 2 : Tokens.padding.small

    activeColour: type === IconButton.Filled ? Ui.accent : "#b6b6b6"
    inactiveColour: {
        if (!isToggle && type === IconButton.Filled)
            return Ui.accent;
        return type === IconButton.Filled ? Ui.panel : Ui.hover;
    }
    activeOnColour: type === IconButton.Filled ? Ui.onAccent : type === IconButton.Tonal ? Ui.onAccent : Ui.accent
    inactiveOnColour: {
        if (!isToggle && type === IconButton.Filled)
            return Ui.onAccent;
        return type === IconButton.Tonal ? "#f6f5f4" : Colours.palette.m3onSurfaceVariant;
    }

    implicitWidth: implicitHeight
    implicitHeight: {
        // Ensure even size so icon is centered properly
        const h = label.implicitHeight + padding * 2;
        if (h % 2 !== 0)
            return h + 1;
        return h;
    }

    MaterialIcon {
        id: label

        anchors.centerIn: parent
        anchors.verticalCenterOffset: 1 // AHHHHHHH material symbols whyyyy
        color: root.onColour
        fontStyle: root.font
        fill: !root.isToggle || root.internalChecked ? 1 : 0

        Behavior on fill {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
