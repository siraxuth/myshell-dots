function parseMonitorEvent(line) {
    const raw = String(line || "").trim();
    if (!raw.startsWith("UDEV "))
        return null;

    const actionMatch = raw.match(/\s(add|remove)\s/);
    const pathMatch = raw.match(/(\/devices\/[^\s]+)/);
    if (!actionMatch || !pathMatch)
        return null;

    return {
        action: actionMatch[1],
        path: pathMatch[1],
        line: raw
    };
}

function parseProperties(output) {
    const properties = ({});
    String(output || "").split("\n").forEach(line => {
        const separator = line.indexOf("=");
        if (separator > 0)
            properties[line.slice(0, separator)] = line.slice(separator + 1).trim();
    });
    return properties;
}

function classifyDevice(properties) {
    const text = Object.keys(properties || {}).map(key => `${key}=${properties[key]}`).join(" ").toLowerCase();
    if (text.includes("keyboard"))
        return "Keyboard";
    if (text.includes("mouse") || text.includes("pointer") || text.includes("touchpad"))
        return "Mouse";
    if (text.includes("storage") || text.includes("block") || text.includes("disk"))
        return "Storage";
    if (text.includes("audio") || text.includes("sound"))
        return "Audio";
    if (text.includes("video") || text.includes("camera"))
        return "Video";
    if (["gamepad", "joystick", "xbox", "dualshock", "playstation", "joy-con", "bda nsw"].some(token => text.includes(token)))
        return "Gamepad";
    if (["phone", "mtp", "android", "iphone", "midi"].some(token => text.includes(token)))
        return "Phone";
    if (text.includes("hid") || text.includes("input"))
        return "HID";
    return "USB";
}

function deviceName(properties, path) {
    const props = properties || {};
    const vendor = String(props.ID_VENDOR_FROM_DATABASE || props.ID_VENDOR || "").trim();
    const model = String(props.ID_MODEL_FROM_DATABASE || props.ID_MODEL || "").trim();
    const name = `${vendor} ${model}`.trim();
    if (name.length > 0)
        return name;
    const address = String(path || "").match(/[0-9]+-[0-9]+(?:\.[0-9]+)*/);
    return address ? address[0] : "USB Device";
}

function bestKnownPath(path, known) {
    return Object.prototype.hasOwnProperty.call(known || {}, path) ? path : "";
}

function processEvent(line, properties, timestamp, currentState, debounceMs) {
    const parsed = parseMonitorEvent(line);
    const state = currentState || {};
    const known = Object.assign({}, state.known || {});
    const lastEvents = Object.assign({}, state.lastEvents || {});
    const unchanged = {
        known: known,
        lastEvents: lastEvents
    };

    if (!parsed)
        return { event: null, device: null, state: unchanged };

    const now = Number(timestamp);
    const windowMs = Math.max(0, Number(debounceMs) || 0);

    if (parsed.action === "add") {
        if (!properties || properties.DEVTYPE !== "usb_device" || known[parsed.path])
            return { event: null, device: null, state: unchanged };

        const eventKey = `add:${parsed.path}`;
        if (Object.prototype.hasOwnProperty.call(lastEvents, eventKey) && now - lastEvents[eventKey] < windowMs)
            return { event: null, device: null, state: unchanged };

        const device = {
            name: deviceName(properties, parsed.path),
            type: classifyDevice(properties),
            path: parsed.path
        };
        known[parsed.path] = device;
        lastEvents[eventKey] = now;
        return {
            event: "connected",
            device: device,
            state: { known: known, lastEvents: lastEvents }
        };
    }

    const matchedPath = bestKnownPath(parsed.path, known);
    if (!matchedPath)
        return { event: null, device: null, state: unchanged };

    const eventKey = `remove:${matchedPath}`;
    if (Object.prototype.hasOwnProperty.call(lastEvents, eventKey) && now - lastEvents[eventKey] < windowMs)
        return { event: null, device: null, state: unchanged };

    const device = known[matchedPath];
    delete known[matchedPath];
    lastEvents[eventKey] = now;
    return {
        event: "disconnected",
        device: device,
        state: { known: known, lastEvents: lastEvents }
    };
}
