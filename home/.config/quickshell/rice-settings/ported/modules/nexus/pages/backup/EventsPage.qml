pragma ComponentBehavior: Bound

import QtQuick
import "../../../../../Style.js" as Ui
import QtQuick.Layouts
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.components.controls
import qs.ported.services
import qs.ported.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Calendar events")
    isSubPage: true

    property string editingId: ""
    property string pendingDeleteId: ""
    property string startDate: Events.formatDateKey(new Date())
    property string endDate: ""
    property string eventTime: ""
    property string eventTitle: ""
    property string eventDescription: ""
    property string formError: ""

    readonly property var allEvents: {
        const entries = [];
        for (const key in Events.eventsData) {
            const list = Events.eventsData[key];
            if (Array.isArray(list))
                entries.push(...list);
        }
        return entries.sort((a, b) => `${a.date} ${a.time || ""}`.localeCompare(`${b.date} ${b.time || ""}`));
    }

    function validDate(value: string): bool {
        const key = Events.formatDateKey(value);
        if (!key)
            return false;
        const parsed = new Date(`${key}T12:00:00`);
        return !isNaN(parsed.getTime()) && Events.formatDateKey(parsed) === key;
    }

    function validTime(value: string): bool {
        return !value.trim() || Events.parseTimeToMinutes(value.trim()) >= 0;
    }

    function clearForm(): void {
        editingId = "";
        startDate = Events.formatDateKey(new Date());
        endDate = "";
        eventTime = "";
        eventTitle = "";
        eventDescription = "";
        formError = "";
    }

    function editEvent(event: var): void {
        editingId = String(event.id ?? "");
        startDate = String(event.date ?? "");
        endDate = String(event.endDate ?? "");
        eventTime = String(event.time ?? "");
        eventTitle = String(event.title ?? "");
        eventDescription = String(event.description ?? "");
        pendingDeleteId = "";
        formError = "";
    }

    function saveEvent(): void {
        formError = "";
        if (!Events.loaded || Events.loadFailed) {
            formError = Tr.tr("Saved events are unavailable. Reload the page before editing.");
            return;
        }
        if (!eventTitle.trim()) {
            formError = Tr.tr("Enter an event title.");
            return;
        }
        if (!validDate(startDate) || (endDate.trim() && !validDate(endDate))) {
            formError = Tr.tr("Enter a valid date in YYYY-MM-DD format.");
            return;
        }
        if (!validTime(eventTime)) {
            formError = Tr.tr("Enter a valid time, such as 09:30 or 9:30 AM.");
            return;
        }
        if (editingId)
            Events.updateEvent(editingId, eventTime.trim(), eventTitle.trim(), eventDescription.trim(), startDate.trim(), endDate.trim());
        else
            Events.addEvent(startDate.trim(), eventTime.trim(), eventTitle.trim(), eventDescription.trim(), endDate.trim());
        clearForm();
    }

    function removeEvent(id: string): void {
        if (!Events.loaded || Events.loadFailed || !id)
            return;
        Events.deleteEvent(id);
        pendingDeleteId = "";
        if (editingId === id)
            clearForm();
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Ui.gap

        SectionHeader {
            first: true
            text: Tr.tr("Add or edit an event")
        }
        InfoRow {
            first: true
            label: Events.loaded ? Tr.tr("Changes are saved automatically") : Tr.tr("Loading saved events…")
            subtext: Events.loadFailed ? Tr.tr("The event file could not be read; editing is disabled to protect existing data.") : Tr.tr("Events support a date range, optional time, title, and description. Calendar reminders use the saved event data.")
        }
        TextFieldRow {
            label: Tr.tr("Start date")
            subtext: Tr.tr("YYYY-MM-DD")
            value: root.startDate
            placeholderText: "2026-10-11"
            maximumLength: 10
            smallField: true
            onValueEdited: value => root.startDate = value
        }
        TextFieldRow {
            label: Tr.tr("End date")
            subtext: Tr.tr("Optional; leave blank for one day")
            value: root.endDate
            placeholderText: Tr.tr("Optional")
            maximumLength: 10
            smallField: true
            onValueEdited: value => root.endDate = value
        }
        TextFieldRow {
            label: Tr.tr("Time")
            subtext: Tr.tr("Optional · 24-hour or AM/PM")
            value: root.eventTime
            placeholderText: "09:30"
            maximumLength: 32
            smallField: true
            onValueEdited: value => root.eventTime = value
        }
        TextFieldRow {
            label: Tr.tr("Title")
            value: root.eventTitle
            placeholderText: Tr.tr("Event title")
            maximumLength: 200
            onValueEdited: value => root.eventTitle = value
        }
        TextFieldRow {
            last: true
            label: Tr.tr("Description")
            subtext: Tr.tr("Optional · up to 2000 characters")
            value: root.eventDescription
            placeholderText: Tr.tr("Add a note")
            maximumLength: 2000
            onValueEdited: value => root.eventDescription = value
        }

        RowLayout {
            Layout.fillWidth: true
            StyledText {
                Layout.fillWidth: true
                visible: !!root.formError
                text: root.formError
                color: Colours.palette.m3error
                wrapMode: Text.Wrap
            }
            TextButton {
                text: Tr.tr("Clear")
                type: TextButton.Tonal
                onClicked: root.clearForm()
            }
            TextButton {
                text: root.editingId ? Tr.tr("Save changes") : Tr.tr("Add event")
                type: TextButton.Filled
                enabled: Events.loaded && !Events.loadFailed
                onClicked: root.saveEvent()
            }
        }

        SectionHeader { text: Tr.tr("Saved events") }
        ConnectedRect {
            Layout.fillWidth: true
            visible: !!root.pendingDeleteId
            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    text: Tr.tr("Delete this event permanently?")
                    color: Colours.palette.m3error
                }
                TextButton {
                    text: Tr.tr("Cancel")
                    type: TextButton.Tonal
                    onClicked: root.pendingDeleteId = ""
                }
                TextButton {
                    text: Tr.tr("Delete")
                    type: TextButton.Filled
                    onClicked: root.removeEvent(root.pendingDeleteId)
                }
            }
        }
        Repeater {
            model: root.allEvents
            delegate: ConnectedRect {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: eventRow.implicitHeight + Tokens.padding.large
                RowLayout {
                    id: eventRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Tokens.padding.large
                    spacing: Tokens.spacing.medium
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.extraSmall
                        StyledText {
                            Layout.fillWidth: true
                            text: modelData.title || Tr.tr("Untitled event")
                            font: Tokens.font.body.large
                            elide: Text.ElideRight
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: `${modelData.date}${modelData.endDate ? ` – ${modelData.endDate}` : ""}${modelData.time ? ` · ${modelData.time}` : ""}`
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.label.small
                        }
                        StyledText {
                            Layout.fillWidth: true
                            visible: !!modelData.description
                            text: modelData.description ?? ""
                            color: Colours.palette.m3onSurfaceVariant
                            wrapMode: Text.WordWrap
                        }
                    }
                    IconButton {
                        icon: "edit"
                        Accessible.name: Tr.tr("Edit event")
                        onClicked: root.editEvent(modelData)
                    }
                    IconButton {
                        icon: "delete"
                        Accessible.name: Tr.tr("Delete event")
                        onClicked: root.pendingDeleteId = String(modelData.id ?? "")
                    }
                }
            }
        }
        StyledText {
            Layout.fillWidth: true
            visible: Events.loaded && !Events.loadFailed && root.allEvents.length === 0
            text: Tr.tr("No saved events yet.")
            color: Colours.palette.m3onSurfaceVariant
        }
    }
}
