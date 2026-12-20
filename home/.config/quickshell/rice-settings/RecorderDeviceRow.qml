import QtQuick
import QtQuick.Controls

SettingRow {
    id: row
    property var entries: []
    property string selected: ""
    signal picked(string value)
    reserved: 300
    ComboBox {
        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
        width: Math.min(280, row.width * 0.45)
        model: row.entries
        textRole: "label"; valueRole: "value"
        currentIndex: { for (let i=0;i<row.entries.length;i++) if (row.entries[i].value===row.selected) return i; return 0; }
        onActivated: row.picked(currentValue)
    }
}
