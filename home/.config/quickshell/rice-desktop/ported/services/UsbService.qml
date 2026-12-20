import QtQuick
import Quickshell.Io
import "UsbEventParser.js" as UsbEventParser

Item {
    id: root

    property bool monitorEnabled: true
    property int debounceMs: 250
    property var known: ({})
    property var lastEvents: ({})
    property var pendingLookups: []
    property var pendingPathSet: ({})
    property var pendingRemovals: ({})
    property string currentLookupPath: ""

    signal deviceConnected(var device)
    signal deviceDisconnected(var device)

    function currentState(): var {
        return {
            known: root.known,
            lastEvents: root.lastEvents
        };
    }

    function handleSyntheticEvent(line: string, properties: var, timestamp: double): var {
        const result = UsbEventParser.processEvent(line, properties, timestamp, root.currentState(), root.debounceMs);
        root.known = result.state.known;
        root.lastEvents = result.state.lastEvents;

        if (result.event === "connected")
            root.deviceConnected(result.device);
        else if (result.event === "disconnected")
            root.deviceDisconnected(result.device);

        return result;
    }

    function enqueueLookup(path: string): void {
        if (!root.monitorEnabled || root.known[path] || root.pendingPathSet[path])
            return;

        const paths = Object.assign({}, root.pendingPathSet);
        paths[path] = true;
        root.pendingPathSet = paths;
        root.pendingLookups = root.pendingLookups.concat([path]);
        root.processNextLookup();
    }

    function processNextLookup(): void {
        if (!root.monitorEnabled || lookup.running || root.currentLookupPath.length > 0 || root.pendingLookups.length === 0)
            return;

        const queue = root.pendingLookups.slice();
        root.currentLookupPath = queue.shift();
        root.pendingLookups = queue;
        lookup.command = ["udevadm", "info", "--query=property", "--path", root.currentLookupPath];
        lookup.running = true;
    }

    function cancelPendingLookups(path: string): void {
        const queued = root.pendingLookups.filter(candidate => candidate !== path);
        const pathSet = Object.assign({}, root.pendingPathSet);
        if (path !== root.currentLookupPath)
            delete pathSet[path];
        root.pendingLookups = queued;
        root.pendingPathSet = pathSet;

        if (root.currentLookupPath === path) {
            const removed = Object.assign({}, root.pendingRemovals);
            removed[root.currentLookupPath] = true;
            root.pendingRemovals = removed;
        }
    }

    function finishLookup(output: string): void {
        const path = root.currentLookupPath;
        if (!path)
            return;

        const properties = UsbEventParser.parseProperties(output);
        const removedBeforeLookup = Object.prototype.hasOwnProperty.call(root.pendingRemovals, path);
        if (!removedBeforeLookup)
            root.handleSyntheticEvent(`UDEV add ${path}`, properties, Date.now());

        const pathSet = Object.assign({}, root.pendingPathSet);
        delete pathSet[path];
        root.pendingPathSet = pathSet;

        const pendingRemovals = Object.assign({}, root.pendingRemovals);
        delete pendingRemovals[path];
        root.pendingRemovals = pendingRemovals;
        root.currentLookupPath = "";
        Qt.callLater(() => root.processNextLookup());
    }

    function handleMonitorLine(line: string): void {
        const event = UsbEventParser.parseMonitorEvent(line);
        if (!event)
            return;

        if (event.action === "add") {
            root.enqueueLookup(event.path);
            return;
        }

        root.handleSyntheticEvent(event.line, ({}), Date.now());
        root.cancelPendingLookups(event.path);
    }

    function resetForTest(): void {
        root.known = ({});
        root.lastEvents = ({});
        root.pendingLookups = [];
        root.pendingPathSet = ({});
        root.pendingRemovals = ({});
        root.currentLookupPath = "";
    }

    Process {
        id: monitor

        command: ["udevadm", "monitor", "--udev", "--subsystem-match=usb"]
        running: root.monitorEnabled

        stdout: SplitParser {
            onRead: data => root.handleMonitorLine(data)
        }
    }

    Process {
        id: lookup

        running: false

        stdout: StdioCollector {
            onStreamFinished: root.finishLookup(text)
        }
    }
}
