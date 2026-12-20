import QtQuick
import "Style.js" as Ui

Text {
    property string kind: "body"
    color: Ui.ink
    font.family: Fonts.family(kind)
    font.pixelSize: 14
}
