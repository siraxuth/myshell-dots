import QtQuick
import "../../../../Style.js" as Ui
import Shadow.Config
import qs.ported.components
import qs.ported.services

StyledRect {
    property bool first
    property bool last

    color: Ui.panel
    border.width: 1
    border.color: Ui.line
    topLeftRadius: Ui.radius
    topRightRadius: Ui.radius
    bottomLeftRadius: Ui.radius
    bottomRightRadius: Ui.radius
}
