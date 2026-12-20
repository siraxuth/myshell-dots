.pragma library

function layouts(value) {
    return String(value || "").split(",").map(function (part) { return part.trim(); }).filter(Boolean);
}

function eventLayout(data) {
    var text = String(data || "");
    var comma = text.indexOf(",");
    if (comma < 1) return null;
    var keyboard = text.slice(0, comma).trim();
    var name = text.slice(comma + 1).trim();
    return keyboard && name ? { keyboard: keyboard, name: name } : null;
}

function activeName(event, keyboardName, snapshotName) {
    return event && (!keyboardName || event.keyboard === keyboardName) ? event.name : String(snapshotName || "");
}

function namedCode(name, map) {
    if (map && map.has(name)) return map.get(name);
    if (/^Thai(?:\s|\(|$)/i.test(name)) return "th";
    if (/^English\s*\(US(?:\s*[,)]|$)/i.test(name)) return "us";
    return "";
}

function activeIndex(name, codes, snapshotIndex, map) {
    var code = namedCode(name, map);
    var index = Number(snapshotIndex);
    var validIndex = snapshotIndex !== null && snapshotIndex !== undefined
        && Number.isInteger(index) && index >= 0 && index < codes.length;
    // An event names the newly active layout. An immediate devices reply may
    // still contain the previous index; it must not override that event.
    if (code) {
        if (validIndex && codes[index] === code) return index;
        return codes.indexOf(code);
    }
    return validIndex ? index : -1;
}

function activeCode(name, codes, snapshotIndex, map) {
    var code = namedCode(name, map);
    if (code) return code;
    var index = activeIndex(name, codes, snapshotIndex, map);
    return index >= 0 ? codes[index] : "??";
}
