import QtQuick
import "../../../Style.js" as Ui
import Shadow.Config
import qs.ported.components
import qs.ported.services

ButtonBase {
    id: root

    property alias text: label.text
    readonly property alias label: label

    Accessible.name: text

    horizontalPadding: Tokens.padding.medium
    verticalPadding: Tokens.padding.small

    activeColour: type === TextButton.Filled ? Ui.accent : "#b6b6b6"
    inactiveColour: {
        if (!isToggle && type === TextButton.Filled)
            return Ui.accent;
        return type === TextButton.Filled ? Ui.panel : Ui.hover;
    }
    activeOnColour: {
        if (type === TextButton.Text)
            return Ui.accent;
        return type === TextButton.Filled ? Ui.onAccent : Ui.onAccent;
    }
    inactiveOnColour: {
        if (!isToggle && type === TextButton.Filled)
            return Ui.onAccent;
        if (type === TextButton.Text)
            return Ui.accent;
        return type === TextButton.Filled ? Colours.palette.m3onSurface : "#f6f5f4";
    }

    implicitWidth: label.implicitWidth + horizontalPadding * 2
    implicitHeight: label.implicitHeight + verticalPadding * 2

    StyledText {
        id: label

        anchors.centerIn: parent
        color: root.onColour
        font: root.font
    }
}
