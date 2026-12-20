pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import M3Shapes
import Shadow.Config
import qs.ported.components
import qs.ported.components.controls
import qs.ported.components.effects
import qs.ported.services

CustomMouseArea {
    id: root

    required property ScreenState screenState

    property date currentDate: screenState.dashboardDate
    readonly property int currMonth: currentDate.getMonth()
    readonly property int currYear: currentDate.getFullYear()
    readonly property int nonAnimCurrMonth: screenState.dashboardDate.getMonth()
    readonly property int nonAnimCurrYear: screenState.dashboardDate.getFullYear()

    readonly property int animDirection: screenState.dashboardDate > currentDate ? -1 : 1
    property string selectedDateKey: ""
    property string rangeEndDateKey: ""
    property bool rangeSelectionPending: false
    property date dragStartDate: new Date()
    property real dragStartX: 0
    property real dragStartY: 0
    property bool dateDragInProgress: false
    property bool suppressClickAfterDrag: false
    readonly property var monthNames: [qsTr("Jan"), qsTr("Feb"), qsTr("Mar"), qsTr("Apr"), qsTr("May"), qsTr("Jun"), qsTr("Jul"), qsTr("Aug"), qsTr("Sep"), qsTr("Oct"), qsTr("Nov"), qsTr("Dec")]
    readonly property var weekdayNames: [qsTr("Sun"), qsTr("Mon"), qsTr("Tue"), qsTr("Wed"), qsTr("Thu"), qsTr("Fri"), qsTr("Sat")]
    property bool addingEvent: false
    property string editingId: ""
    property string formStartDate: ""
    property string formEndDate: ""
    property string formError: ""
    property var lastDeletedEvent: null
    property var lastDeletedRangeChanges: []

    readonly property bool eventFormOpen: root.addingEvent || root.editingId !== ""
    readonly property var selectedRangeEvents: {
        const _events = Events.eventsData;
        const endKey = root.rangeEndDateKey || root.selectedDateKey;
        return root.selectedDateKey ? Events.getEventsInRange(root.selectedDateKey, endKey) : [];
    }

    function setDashboardMonth(year: int, month: int, day: int): void {
        const lastDay = new Date(year, month + 1, 0).getDate();
        const selectedDay = Math.max(1, Math.min(day, lastDay));
        root.screenState.dashboardDate = new Date(year, month, 1);
        if (root.selectedDateKey) {
            root.selectedDateKey = `${year}-${String(month + 1).padStart(2, "0")}-${String(selectedDay).padStart(2, "0")}`;
            root.rangeEndDateKey = root.selectedDateKey;
        } else {
            root.rangeEndDateKey = "";
        }
        root.rangeSelectionPending = false;
    }

    function navigateMonth(delta: int): void {
        const target = new Date(root.nonAnimCurrYear, root.nonAnimCurrMonth + delta, 1);
        const selected = root.dateKeyParts(root.selectedDateKey);
        const day = selected ? selected.day : root.screenState.dashboardDate.getDate();
        root.setDashboardMonth(target.getFullYear(), target.getMonth(), day);
    }

    function goToday(): void {
        const today = new Date();
        root.screenState.dashboardDate = new Date(today.getFullYear(), today.getMonth(), 1);
        root.selectedDateKey = Events.formatDateKey(today);
        root.rangeEndDateKey = root.selectedDateKey;
        root.rangeSelectionPending = false;
    }

    function dateKeyParts(dateKey: string): var {
        if (!Events.isValidDateKey(dateKey))
            return null;
        const parts = dateKey.split("-").map(Number);
        return { year: parts[0], month: parts[1], day: parts[2] };
    }

    function formatEventHeader(dateKey: string): string {
        const parts = root.dateKeyParts(dateKey);
        if (!parts)
            return dateKey;
        const weekday = new Date(Date.UTC(parts.year, parts.month - 1, parts.day)).getUTCDay();
        return `${root.weekdayNames[weekday]}, ${root.monthNames[parts.month - 1]} ${parts.day}`;
    }

    function selectedRangeHeader(): string {
        if (!root.selectedDateKey)
            return qsTr("Events");
        const otherKey = root.rangeEndDateKey || root.selectedDateKey;
        const start = root.selectedDateKey < otherKey ? root.selectedDateKey : otherKey;
        const end = root.selectedDateKey < otherKey ? otherKey : root.selectedDateKey;
        if (start === end)
            return qsTr("Events · %1").arg(root.formatEventHeader(start));
        return qsTr("Events · %1 → %2").arg(root.formatEventDate(start)).arg(root.formatEventDate(end));
    }

    function dateAtPos(fromItem: Item, mx: real, my: real): var {
        if (!grid || !grid.contentItem || !grid.contentItem.children)
            return null;
        const point = fromItem.mapToItem(grid.contentItem, mx, my);
        const children = grid.contentItem.children;
        for (let i = 0; i < children.length; ++i) {
            const cell = children[i];
            if (!cell.model || !cell.model.date)
                continue;
            if (point.x >= cell.x && point.x < cell.x + cell.width && point.y >= cell.y && point.y < cell.y + cell.height)
                return cell.model.date;
        }
        return null;
    }

    function finishDateDrag(endDate: var): void {
        if (!root.dateDragInProgress)
            return;
        const firstKey = Events.formatDateKey(root.dragStartDate);
        const lastKey = endDate ? Events.formatDateKey(endDate) : (root.rangeEndDateKey || firstKey);
        if (!Events.isValidDateKey(firstKey) || !Events.isValidDateKey(lastKey))
            return;

        root.selectedDateKey = firstKey < lastKey ? firstKey : lastKey;
        root.rangeEndDateKey = firstKey < lastKey ? lastKey : firstKey;
        root.rangeSelectionPending = false;
        if (root.eventFormOpen) {
            root.formStartDate = root.selectedDateKey;
            root.formEndDate = root.selectedDateKey === root.rangeEndDateKey ? "" : root.rangeEndDateKey;
        }
        const endParts = root.dateKeyParts(root.rangeEndDateKey);
        if (endParts && (endParts.month - 1 !== root.currMonth || endParts.year !== root.currYear))
            root.screenState.dashboardDate = new Date(endParts.year, endParts.month - 1, 1);
        root.suppressClickAfterDrag = true;
        dragClickResetTimer.restart();
    }

    function selectDate(date: var): void {
        if (!date)
            return;
        const key = Events.formatDateKey(date);
        const selected = root.dateKeyParts(key);
        if (!selected)
            return;
        if (selected.month - 1 !== root.currMonth || selected.year !== root.currYear)
            root.screenState.dashboardDate = new Date(selected.year, selected.month - 1, 1);

        if (!root.eventFormOpen && (root.selectedDateKey === key || root.rangeEndDateKey === key)) {
            root.selectedDateKey = "";
            root.rangeEndDateKey = "";
            root.rangeSelectionPending = false;
            root.formError = "";
            return;
        }

        if (!root.rangeSelectionPending || !root.selectedDateKey) {
            root.selectedDateKey = key;
            root.rangeEndDateKey = key;
            root.rangeSelectionPending = true;
            if (root.eventFormOpen) {
                root.formStartDate = key;
                root.formEndDate = "";
            }
        } else {
            const firstDateKey = root.selectedDateKey;
            if (key < firstDateKey) {
                root.selectedDateKey = key;
                root.rangeEndDateKey = firstDateKey;
                if (root.eventFormOpen) {
                    root.formStartDate = key;
                    root.formEndDate = firstDateKey;
                }
            } else {
                root.rangeEndDateKey = key;
                if (root.eventFormOpen)
                    root.formEndDate = key;
            }
            root.rangeSelectionPending = false;
        }
        root.formError = "";
    }

    function startAdd(): void {
        if (!root.selectedDateKey) {
            root.formError = qsTr("Choose a date first.");
            return;
        }
        if (!Events.canMutate()) {
            root.formError = qsTr("Events are unavailable until the calendar data is loaded.");
            return;
        }
        root.addingEvent = true;
        root.editingId = "";
        root.formStartDate = root.selectedDateKey;
        root.formEndDate = root.selectedDateKey === root.rangeEndDateKey ? "" : root.rangeEndDateKey;
        root.formError = "";
        titleField.text = "";
        timeField.text = "";
        descriptionField.text = "";
        Qt.callLater(() => titleField.forceActiveFocus());
    }

    function startEdit(event: var): void {
        if (!event || !Events.canMutate())
            return;
        const startKey = Events.formatDateKey(event.date);
        const start = root.dateKeyParts(startKey);
        if (!start)
            return;
        root.selectedDateKey = startKey;
        root.rangeEndDateKey = event.endDate ? Events.formatDateKey(event.endDate) : startKey;
        root.rangeSelectionPending = false;
        root.formStartDate = startKey;
        root.formEndDate = event.endDate ? root.rangeEndDateKey : "";
        root.addingEvent = false;
        root.editingId = String(event.id);
        root.formError = "";
        titleField.text = event.title ?? "";
        timeField.text = event.time ?? "";
        descriptionField.text = event.description ?? "";
        if (start.month - 1 !== root.currMonth || start.year !== root.currYear)
            root.screenState.dashboardDate = new Date(start.year, start.month - 1, 1);
        Qt.callLater(() => titleField.forceActiveFocus());
    }

    function cancelEventForm(): void {
        root.addingEvent = false;
        root.editingId = "";
        root.formStartDate = "";
        root.formEndDate = "";
        root.formError = "";
    }

    function saveEvent(): void {
        const title = titleField.text.trim();
        const time = timeField.text.trim();
        let start = root.formStartDate || root.selectedDateKey;
        let end = root.formEndDate;
        if (!Events.canMutate()) {
            root.formError = qsTr("Events cannot be saved right now.");
            return;
        }
        if (!title) {
            root.formError = qsTr("Add an event title first.");
            titleField.forceActiveFocus();
            return;
        }
        if (!Events.isValidDateKey(start) || (end && !Events.isValidDateKey(end))) {
            root.formError = qsTr("Choose valid start and end dates.");
            return;
        }
        if (time && Events.parseTimeToMinutes(time) < 0) {
            root.formError = qsTr("Enter a valid time, such as 14:30 or 2:30 PM.");
            timeField.forceActiveFocus();
            return;
        }

        if (end && end < start) {
            const firstDateKey = start;
            start = end;
            end = firstDateKey;
        }
        const startParts = root.dateKeyParts(start);
        if (root.addingEvent)
            Events.addEvent(start, time, title, descriptionField.text.trim(), end);
        else
            Events.updateEvent(root.editingId, time, title, descriptionField.text.trim(), start, end);

        root.selectedDateKey = start;
        root.rangeEndDateKey = end || start;
        root.rangeSelectionPending = false;
        root.screenState.dashboardDate = new Date(startParts.year, startParts.month - 1, 1);
        root.cancelEventForm();
    }

    function removeEvent(event: var): void {
        if (!event || !Events.canMutate())
            return;
        root.lastDeletedEvent = event;
        root.lastDeletedRangeChanges = [];
        undoDeleteTimer.restart();
        Events.deleteEvent(event.id);
    }

    function deleteSelectedDates(): void {
        if (!root.selectedDateKey || root.eventFormOpen || !Events.canMutate())
            return;
        const endKey = root.rangeEndDateKey || root.selectedDateKey;
        const changes = Events.deleteEventsInRange(root.selectedDateKey, endKey);
        if (!changes || changes.length === 0)
            return;
        root.lastDeletedEvent = null;
        root.lastDeletedRangeChanges = changes;
        undoDeleteTimer.restart();
    }

    function undoDelete(): void {
        if (root.lastDeletedRangeChanges.length > 0)
            Events.restoreDateRangeDeletion(root.lastDeletedRangeChanges);
        else if (root.lastDeletedEvent)
            Events.restoreEvent(root.lastDeletedEvent);
        else
            return;
        root.lastDeletedEvent = null;
        root.lastDeletedRangeChanges = [];
        undoDeleteTimer.stop();
    }

    function formatEventDate(dateKey: string): string {
        const parts = root.dateKeyParts(dateKey);
        return parts ? `${root.monthNames[parts.month - 1]} ${parts.day}` : dateKey;
    }

    property real animTranslate
    property real animOpacity: 1

    function onWheel(event: WheelEvent): void {
        if (event.angleDelta.y > 0)
            root.navigateMonth(-1);
        else if (event.angleDelta.y < 0)
            root.navigateMonth(1);
    }

    anchors.left: parent.left
    anchors.right: parent.right
    implicitHeight: inner.implicitHeight + inner.anchors.margins * 2

    acceptedButtons: Qt.MiddleButton
    onClicked: root.goToday()

    Timer {
        id: undoDeleteTimer
        interval: 5000
        onTriggered: {
            root.lastDeletedEvent = null;
            root.lastDeletedRangeChanges = [];
        }
    }

    Timer {
        id: dragClickResetTimer
        interval: 100
        onTriggered: root.suppressClickAfterDrag = false
    }

    Behavior on currentDate {
        SequentialAnimation {
            ParallelAnimation {
                Anim {
                    target: root
                    property: "animTranslate"
                    to: root.Tokens.padding.extraLarge * root.animDirection
                    type: Anim.FastSpatial
                }
                Anim {
                    target: root
                    property: "animOpacity"
                    to: 0
                    type: Anim.FastEffects
                }
            }
            PropertyAction {
                target: root
                property: "animTranslate"
                value: root.Tokens.padding.extraLarge * -root.animDirection
            }
            PropertyAction {}
            ParallelAnimation {
                Anim {
                    target: root
                    property: "animTranslate"
                    to: 0
                    type: Anim.DefaultSpatial
                }
                Anim {
                    target: root
                    property: "animOpacity"
                    to: 1
                    type: Anim.DefaultEffects
                }
            }
        }
    }

    ColumnLayout {
        id: inner

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.extraSmall

        RowLayout {
            id: monthNavigationRow

            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            IconButton {
                isRound: true
                icon: "chevron_left"
                type: IconButton.Text
                font: Tokens.font.icon.builders.small.weight(Font.Bold).build()
                padding: Tokens.padding.small
                onClicked: root.navigateMonth(-1)
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                implicitWidth: monthYearDisplay.implicitWidth + Tokens.padding.large * 2
                implicitHeight: monthYearDisplay.implicitHeight + Tokens.padding.extraSmall * 2

                StateLayer {
                    color: Colours.palette.m3primary
                    radius: pressed ? Tokens.rounding.small : height / 2
                    disabled: {
                        const now = new Date();
                        return root.nonAnimCurrMonth === now.getMonth() && root.nonAnimCurrYear === now.getFullYear();
                    }
                    onClicked: root.goToday()

                    Behavior on radius {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }

                StyledText {
                    id: monthYearDisplay

                    opacity: root.animOpacity
                    transform: Translate {
                        x: root.animTranslate
                    }

                    anchors.centerIn: parent
                    text: grid.title
                    color: Colours.palette.m3primary
                    font: Tokens.font.title.builders.small.capitalisation(Font.Capitalize).build()
                }
            }

            IconButton {
                isRound: true
                icon: "chevron_right"
                type: IconButton.Text
                font: Tokens.font.icon.builders.small.weight(Font.Bold).build()
                padding: Tokens.padding.small
                onClicked: root.navigateMonth(1)
            }
        }

        DayOfWeekRow {
            id: daysRow

            Layout.fillWidth: true
            locale: grid.locale

            delegate: StyledText {
                required property var model

                horizontalAlignment: Text.AlignHCenter
                text: model.shortName
                font: Tokens.font.body.builders.small.weight(Font.Medium).build()
                color: (model.day === 6 || model.day === 7 || model.day === 0) ? Colours.palette.m3tertiary : Colours.palette.m3onSurface
            }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: grid.implicitHeight

            opacity: root.animOpacity
            transform: Translate {
                x: root.animTranslate
            }

            EventWaves {
                anchors.fill: parent
                grid: grid
                z: 0
            }

            MonthGrid {
                id: grid
                z: 1

                month: root.currMonth
                year: root.currYear

                anchors.fill: parent

                spacing: 3
                locale: Qt.locale()

                delegate: Item {
                    id: dayItem

                    required property var model
                    readonly property bool hasEvents: Events.hasEvents(Events.formatDateKey(dayItem.model.date))
                    readonly property string dateKey: Events.formatDateKey(dayItem.model.date)
                    readonly property bool isSelected: dayItem.dateKey === root.selectedDateKey || dayItem.dateKey === root.rangeEndDateKey
                    readonly property bool isInSelectedRange: {
                        const start = root.selectedDateKey;
                        const end = root.rangeEndDateKey;
                        return start !== end && dayItem.dateKey >= (start < end ? start : end) && dayItem.dateKey <= (start < end ? end : start);
                    }
                    readonly property real dotCenterY: text.y + text.height + 3

                    implicitWidth: implicitHeight
                    implicitHeight: text.implicitHeight + Tokens.padding.small + 6

                    StyledRect {
                        anchors.fill: parent
                        visible: dayItem.isSelected || dayItem.isInSelectedRange
                        radius: Tokens.rounding.full
                        color: dayItem.isSelected ? Colours.palette.m3primaryContainer : Colours.palette.m3secondaryContainer
                        opacity: dayItem.isSelected ? 1 : 0.45
                    }

                    StyledText {
                        id: text

                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: dayItem.hasEvents ? -2 : 0

                        horizontalAlignment: Text.AlignHCenter
                        text: grid.locale.toString(dayItem.model.day)
                        color: {
                            if (dayItem.isSelected)
                                return Colours.palette.m3primary;
                            const dayOfWeek = dayItem.model.date.getDay();
                            if (dayOfWeek === 0 || dayOfWeek === 6)
                                return Colours.palette.m3tertiary;

                            return Colours.palette.m3onSurfaceVariant;
                        }
                        opacity: dayItem.model.today || dayItem.model.month === grid.month ? 1 : 0.4
                        font: Tokens.font.body.small
                    }

                    // Scheduled Event Dot Indicator
                    StyledRect {
                        visible: dayItem.hasEvents
                        anchors.top: text.bottom
                        anchors.topMargin: 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 4
                        height: 4
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3primary
                        opacity: dayItem.model.month === grid.month ? 1 : 0.4
                    }

                    MouseArea {
                        id: dayMouseArea

                        anchors.fill: parent
                        z: 2
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor

                        onPressed: mouse => {
                            root.dragStartDate = dayItem.model.date;
                            root.dragStartX = mouse.x;
                            root.dragStartY = mouse.y;
                            root.dateDragInProgress = false;
                        }

                        onPositionChanged: mouse => {
                            if (!pressed)
                                return;
                            const dx = mouse.x - root.dragStartX;
                            const dy = mouse.y - root.dragStartY;
                            if (!root.dateDragInProgress && dx * dx + dy * dy >= 36) {
                                root.dateDragInProgress = true;
                                root.selectedDateKey = Events.formatDateKey(root.dragStartDate);
                                root.rangeEndDateKey = root.selectedDateKey;
                                root.rangeSelectionPending = false;
                                root.formError = "";
                            }
                            if (!root.dateDragInProgress)
                                return;
                            const date = root.dateAtPos(dayMouseArea, mouse.x, mouse.y);
                            if (!date)
                                return;
                            const key = Events.formatDateKey(date);
                            if (!Events.isValidDateKey(key))
                                return;
                            root.rangeEndDateKey = key;
                            if (root.eventFormOpen) {
                                const startKey = Events.formatDateKey(root.dragStartDate);
                                root.formStartDate = startKey < key ? startKey : key;
                                root.formEndDate = startKey === key ? "" : (startKey < key ? key : startKey);
                            }
                        }

                        onReleased: mouse => {
                            if (root.dateDragInProgress)
                                root.finishDateDrag(root.dateAtPos(dayMouseArea, mouse.x, mouse.y));
                            root.dateDragInProgress = false;
                        }

                        onCanceled: root.dateDragInProgress = false

                        onClicked: {
                            if (root.suppressClickAfterDrag) {
                                root.suppressClickAfterDrag = false;
                                dragClickResetTimer.stop();
                                return;
                            }
                            root.selectDate(dayItem.model.date);
                        }
                    }
                }
            }

            MaterialShape {
                id: todayIndicator
                z: 3

                readonly property Item todayItem: {
                    const _m = grid.month;
                    const _y = grid.year;
                    if (!grid.contentItem || !grid.contentItem.children)
                        return null;
                    return grid.contentItem.children.find(c => c.model && c.model.month === _m && c.model.today) ?? null;
                }

                x: todayItem ? todayItem.x + (todayItem.width - implicitWidth) / 2 : 0
                y: todayItem ? todayItem.y - Tokens.padding.extraSmall - 1 : 0

                implicitSize: todayItem ? Math.max(todayItem.implicitWidth, todayItem.implicitHeight) + Tokens.padding.extraSmall * 2 : 0
                shape: MaterialShape.Sunny

                clip: true
                color: Colours.palette.m3primary

                opacity: todayItem ? 1 : 0

                Colouriser {
                    x: -todayIndicator.x
                    y: -todayIndicator.y

                    width: grid.width
                    height: grid.height

                    source: grid
                    sourceColor: Colours.palette.m3onSurface
                    colorizationColor: Colours.palette.m3primary
                    brightness: 0
                }
            }
        }

        ColumnLayout {
            id: eventsPanel

            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    text: root.selectedRangeHeader()
                    font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                    color: Colours.palette.m3primary
                    elide: Text.ElideRight
                }
                IconButton {
                    icon: "delete"
                    Accessible.name: qsTr("Delete events on selected dates")
                    type: IconButton.Text
                    inactiveOnColour: Colours.palette.m3error
                    enabled: Events.canMutate() && root.selectedRangeEvents.length > 0 && !root.eventFormOpen
                    onClicked: root.deleteSelectedDates()
                }
                IconButton {
                    icon: "add"
                    Accessible.name: qsTr("Add event")
                    type: IconButton.Tonal
                    enabled: Events.canMutate() && Boolean(root.selectedDateKey) && !root.eventFormOpen
                    onClicked: root.startAdd()
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: Boolean(root.selectedDateKey) && !root.eventFormOpen && root.selectedRangeEvents.length === 0
                text: qsTr("No events on selected dates.")
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }

            Flickable {
                Layout.fillWidth: true
                visible: !root.eventFormOpen && root.selectedRangeEvents.length > 0
                implicitHeight: Math.min(eventRows.implicitHeight, 120)
                contentHeight: eventRows.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: eventRows
                    width: parent.width
                    spacing: Tokens.spacing.extraSmall

                    Repeater {
                        model: root.selectedRangeEvents
                        delegate: ColumnLayout {
                            id: eventRow
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 1

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Tokens.spacing.extraSmall

                                StyledText {
                                    Layout.fillWidth: true
                                    text: `${eventRow.modelData.time ? `${eventRow.modelData.time} · ` : ""}${eventRow.modelData.title}`
                                    font: Tokens.font.body.builders.small.weight(Font.Medium).build()
                                    color: Colours.palette.m3onSurface
                                    elide: Text.ElideRight
                                }
                                IconButton {
                                    icon: "edit"
                                    Accessible.name: qsTr("Edit %1").arg(eventRow.modelData.title)
                                    type: IconButton.Text
                                    enabled: Events.canMutate()
                                    onClicked: root.startEdit(eventRow.modelData)
                                }
                                IconButton {
                                    icon: "delete"
                                    Accessible.name: qsTr("Delete %1").arg(eventRow.modelData.title)
                                    type: IconButton.Text
                                    inactiveOnColour: Colours.palette.m3error
                                    enabled: Events.canMutate()
                                    onClicked: root.removeEvent(eventRow.modelData)
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                visible: Boolean(eventRow.modelData.endDate && eventRow.modelData.endDate > eventRow.modelData.date)
                                text: visible ? `${root.formatEventDate(eventRow.modelData.date)} → ${root.formatEventDate(eventRow.modelData.endDate)}` : ""
                                font: Tokens.font.label.small
                                color: Colours.palette.m3tertiary
                                elide: Text.ElideRight
                            }
                            StyledText {
                                Layout.fillWidth: true
                                visible: Boolean(eventRow.modelData.description)
                                text: eventRow.modelData.description ?? ""
                                font: Tokens.font.body.small
                                color: Colours.palette.m3onSurfaceVariant
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.eventFormOpen
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    Layout.fillWidth: true
                    text: root.formEndDate ? `${root.formatEventDate(root.formStartDate)} → ${root.formatEventDate(root.formEndDate)}` : root.formatEventDate(root.formStartDate)
                    font: Tokens.font.label.small
                    color: Colours.palette.m3tertiary
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    StyledTextField {
                        id: titleField
                        Layout.fillWidth: true
                        placeholderText: qsTr("Event title")
                        onTextEdited: root.formError = ""
                        onAccepted: root.saveEvent()
                    }
                    StyledTextField {
                        id: timeField
                        Layout.preferredWidth: 120
                        placeholderText: qsTr("Time")
                        onTextEdited: root.formError = ""
                        onAccepted: root.saveEvent()
                    }
                }
                StyledTextField {
                    id: descriptionField
                    Layout.fillWidth: true
                    placeholderText: qsTr("Description (optional)")
                    onTextEdited: root.formError = ""
                    onAccepted: root.saveEvent()
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: root.formError.length > 0
                    text: root.formError
                    font: Tokens.font.label.small
                    color: Colours.palette.m3error
                    wrapMode: Text.Wrap
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    TextButton {
                        text: qsTr("Cancel")
                        type: TextButton.Text
                        onClicked: root.cancelEventForm()
                    }
                    TextButton {
                        text: qsTr("Save")
                        type: TextButton.Filled
                        enabled: Events.canMutate() && titleField.text.trim().length > 0
                        onClicked: root.saveEvent()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.lastDeletedEvent !== null || root.lastDeletedRangeChanges.length > 0
                StyledText {
                    Layout.fillWidth: true
                    text: root.lastDeletedRangeChanges.length > 0 ? qsTr("Events on selected dates deleted") : qsTr("Event deleted")
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                }
                TextButton {
                    text: qsTr("Undo")
                    type: TextButton.Text
                    onClicked: root.undoDelete()
                }
                IconButton {
                    icon: "close"
                    Accessible.name: qsTr("Dismiss undo")
                    type: IconButton.Text
                    onClicked: {
                        undoDeleteTimer.stop();
                        root.lastDeletedEvent = null;
                        root.lastDeletedRangeChanges = [];
                    }
                }
            }
        }
    }
}
