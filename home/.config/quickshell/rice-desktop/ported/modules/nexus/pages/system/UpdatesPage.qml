import QtQuick
import QtQuick.Layouts
import qs.ported.components
import qs.ported.modules.nexus.common
PageBase {
 title: "Local fork"
 ColumnLayout { anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; width: parent.cappedWidth
 StyledText { Layout.fillWidth: true; text: "Vela Shell is maintained locally. Automatic shell updates are disabled."; wrapMode: Text.WordWrap }
 }
}
