.pragma library

function formatDateKey(date) {
    if (!(date instanceof Date) || isNaN(date.getTime()))
        return "";
    return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
}

function isValidDateKey(value) {
    if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value))
        return false;
    const date = new Date(`${value}T12:00:00`);
    return !isNaN(date.getTime()) && formatDateKey(date) === value;
}

function normalizedRange(startDateKey, endDateKey) {
    if (!isValidDateKey(startDateKey) || !isValidDateKey(endDateKey))
        return null;
    return startDateKey <= endDateKey ? { start: startDateKey, end: endDateKey } : { start: endDateKey, end: startDateKey };
}

function shiftDateKey(dateKey, days) {
    const date = new Date(`${dateKey}T12:00:00`);
    date.setDate(date.getDate() + days);
    return formatDateKey(date);
}

function eventEndDate(event) {
    if (event && isValidDateKey(event.endDate) && event.endDate >= event.date)
        return event.endDate;
    return event?.date ?? "";
}

function eventsOverlappingRange(data, startDateKey, endDateKey) {
    const range = normalizedRange(startDateKey, endDateKey);
    if (!range || !data || typeof data !== "object")
        return [];

    const events = [];
    const seenIds = new Set();
    for (const storageKey in data) {
        const list = data[storageKey];
        if (!Array.isArray(list))
            continue;
        for (const event of list) {
            if (!event || !isValidDateKey(event.date))
                continue;
            const end = eventEndDate(event);
            if (event.date > range.end || end < range.start)
                continue;
            const id = event.id ? String(event.id) : "";
            if (id && seenIds.has(id))
                continue;
            if (id)
                seenIds.add(id);
            events.push(event);
        }
    }
    return events;
}

function storeEvent(data, key, event) {
    if (!Array.isArray(data[key]))
        data[key] = [];
    data[key].push(event);
}

function makeSegment(event, startDateKey, endDateKey, id) {
    const segment = Object.assign({}, event, { date: startDateKey });
    if (id)
        segment.id = id;
    if (endDateKey > startDateKey)
        segment.endDate = endDateKey;
    else
        delete segment.endDate;
    return segment;
}

function deleteDateRange(data, startDateKey, endDateKey, idFactory) {
    const range = normalizedRange(startDateKey, endDateKey);
    if (!range || !data || typeof data !== "object")
        return { eventsData: data ?? {}, changes: [] };

    const updated = {};
    const changes = [];
    let splitIndex = 0;
    const makeId = typeof idFactory === "function" ? idFactory : () => `evt_split_${Date.now()}_${splitIndex++}`;

    for (const storageKey in data) {
        const list = data[storageKey];
        if (!Array.isArray(list)) {
            updated[storageKey] = list;
            continue;
        }

        for (let eventIndex = 0; eventIndex < list.length; ++eventIndex) {
            const event = list[eventIndex];
            if (!event || !isValidDateKey(event.date)) {
                storeEvent(updated, storageKey, event);
                continue;
            }

            const eventStart = event.date;
            const eventEnd = eventEndDate(event);
            if (eventEnd < range.start || eventStart > range.end) {
                storeEvent(updated, storageKey, event);
                continue;
            }

            const hasLeft = eventStart < range.start;
            const hasRight = eventEnd > range.end;
            const change = { original: Object.assign({}, event), replacementIds: [], storageKey: storageKey, originalIndex: eventIndex };
            changes.push(change);

            if (hasLeft) {
                const leftEnd = shiftDateKey(range.start, -1);
                if (eventStart <= leftEnd) {
                    const left = makeSegment(event, eventStart, leftEnd, event.id);
                    storeEvent(updated, left.date, left);
                    if (left.id)
                        change.replacementIds.push(String(left.id));
                }
            }

            if (hasRight) {
                const rightStart = shiftDateKey(range.end, 1);
                if (rightStart <= eventEnd) {
                    const rightId = hasLeft ? String(makeId()) : event.id;
                    const right = makeSegment(event, rightStart, eventEnd, rightId);
                    storeEvent(updated, right.date, right);
                    if (right.id)
                        change.replacementIds.push(String(right.id));
                }
            }
        }
    }

    return { eventsData: updated, changes: changes };
}

function restoreDateRangeDeletion(data, changes) {
    const updated = {};
    const replacementIds = new Set();
    if (Array.isArray(changes)) {
        for (const change of changes) {
            for (const id of (change?.replacementIds ?? [])) {
                if (id)
                    replacementIds.add(String(id));
            }
        }
    }

    for (const storageKey in (data ?? {})) {
        const list = data[storageKey];
        if (!Array.isArray(list)) {
            updated[storageKey] = list;
            continue;
        }
        for (const event of list) {
            if (event?.id && replacementIds.has(String(event.id)))
                continue;
            storeEvent(updated, storageKey, event);
        }
    }

    if (!Array.isArray(changes))
        return updated;

    for (const change of changes) {
        const original = change?.original;
        if (!original || !isValidDateKey(original.date))
            continue;
        let alreadyPresent = false;
        for (const key in updated) {
            const list = updated[key];
            if (Array.isArray(list) && list.some(event => event?.id === original.id)) {
                alreadyPresent = true;
                break;
            }
        }
        if (!alreadyPresent) {
            const storageKey = change.storageKey || original.date;
            if (!Array.isArray(updated[storageKey]))
                updated[storageKey] = [];
            const originalIndex = typeof change.originalIndex === "number" ? Math.max(0, Math.min(change.originalIndex, updated[storageKey].length)) : updated[storageKey].length;
            updated[storageKey].splice(originalIndex, 0, Object.assign({}, original));
        }
    }
    return updated;
}
