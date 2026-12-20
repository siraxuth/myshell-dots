import QtQuick
import "../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.services

StyledText {
    property bool first

    Layout.fillWidth: true
    Layout.topMargin: first ? 0 : 20 - ((parent as ColumnLayout)?.spacing ?? 0)
    Layout.bottomMargin: Tokens.spacing.extraSmall
    Layout.leftMargin: 0

    color: Ui.ink
    font: Qt.font({ family: "Inter", pixelSize: Ui.heading, weight: Font.DemiBold })
    elide: Text.ElideRight
}
