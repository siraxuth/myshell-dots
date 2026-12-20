pragma ComponentBehavior: Bound

import QtQuick
import "../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root
    title: "Calendar events"
    isSubPage: true
    property string dateText: Qt.formatDate(new Date(), "yyyy-MM-dd")
    property string titleText: ""
    property string timeText: ""
    property string descriptionText: ""
    property string errorText: ""

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap
        SectionHeader { first: true; text: "Add an event" }
        TextFieldRow { first: true; label: "Date (YYYY-MM-DD)"; value: root.dateText; placeholderText: "2026-12-31"; onValueEdited: v => root.dateText = v }
        TextFieldRow { label: "Title"; value: root.titleText; placeholderText: "Event title"; onValueEdited: v => root.titleText = v }
        TextFieldRow { label: "Time (optional)"; value: root.timeText; placeholderText: "14:30 or 2:30 pm"; onValueEdited: v => root.timeText = v }
        TextFieldRow { last: true; label: "Description"; value: root.descriptionText; placeholderText: "Reminder details"; onValueEdited: v => root.descriptionText = v }
        StyledText { visible: !!root.errorText; text: root.errorText; color: Colours.palette.m3error }
        RowLayout {
            Layout.fillWidth: true
            Button {
                text: "Save event"
                onClicked: {
                    const d = new Date(root.dateText + "T12:00:00");
                    if (!root.titleText.trim() || isNaN(d.getTime()) || Events.formatDateKey(d) !== root.dateText) {
                        root.errorText = "Enter a valid date and a non-empty title.";
                        return;
                    }
                    if (root.timeText && Events.parseTimeToMinutes(root.timeText) < 0) {
                        root.errorText = "Use a valid time such as 14:30 or 2:30 pm.";
                        return;
                    }
                    Events.addEvent(root.dateText, root.timeText, root.titleText, root.descriptionText, "");
                    root.titleText = ""; root.timeText = ""; root.descriptionText = ""; root.errorText = "";
                }
            }
        }
        SectionHeader { text: "Saved events & reminders" }
        StyledText { Layout.fillWidth: true; visible: !Events.loaded; text: "Loading saved events…" }
        Repeater {
            model: {
                const all = [];
                for (const k in Events.eventsData) for (const e of (Events.eventsData[k] ?? [])) all.push(e);
                return all.sort((a, b) => (a.date + (a.time ?? "")).localeCompare(b.date + (b.time ?? "")));
            }
            ConnectedRect {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: details.implicitHeight + Tokens.padding.large
                RowLayout {
                    id: details
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    ColumnLayout {
                        Layout.fillWidth: true
                        StyledText { text: modelData.title; font: Tokens.font.body.medium }
                        StyledText { text: modelData.date + (modelData.time ? " · " + modelData.time : "") + (modelData.description ? "\n" + modelData.description : ""); color: Colours.palette.m3onSurfaceVariant; wrapMode: Text.Wrap }
                    }
                    Button { text: "Delete"; onClicked: Events.deleteEvent(modelData.id) }
                }
            }
        }
        StyledText { Layout.fillWidth: true; visible: Events.loaded && Object.keys(Events.eventsData).length === 0; text: "No saved events yet."; color: Colours.palette.m3outline }
    }
}
