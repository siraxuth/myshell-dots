pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Shadow.Config

Singleton {
    id: root

    // CPU properties
    property string cpuName: ""
    property real cpuPerc
    property real cpuTemp

    // GPU properties
    readonly property string gpuType: normalizedGpuType(GlobalConfig.services.gpuType)
    property string autoGpuType: "NONE"
    property string gpuName: ""
    property real gpuPerc
    property real gpuTemp
    property bool gpuMetricsAvailable
    property bool gpuPollFailed
    property string gpuMetricsError: ""

    function normalizedGpuType(value: var): string {
        const choices = ["AUTO", "NVIDIA", "GENERIC", "NONE"];
        if (typeof value === "string") {
            const name = value.trim().toUpperCase();
            if (!name || name === "AUTO")
                return autoGpuType;
            return choices.includes(name) ? name : autoGpuType;
        }
        const index = Number(value);
        const name = Number.isInteger(index) ? choices[index] : "";
        return !name || name === "AUTO" ? autoGpuType : name;
    }

    onGpuTypeChanged: {
        // Restart detection after auto-detection settles so the command uses the final GPU type.
        gpuNameDetect.running = false;
        Qt.callLater(() => gpuNameDetect.running = true);
    }

    // Memory properties
    property real memUsed
    property real memTotal
    readonly property real memPerc: memTotal > 0 ? memUsed / memTotal : 0

    // Storage properties (aggregated)
    readonly property real storagePerc: {
        let totalUsed = 0;
        let totalSize = 0;
        for (const disk of disks) {
            totalUsed += disk.used;
            totalSize += disk.total;
        }
        return totalSize > 0 ? totalUsed / totalSize : 0;
    }

    // Individual disks: Array of { mount, used, total, free, perc }
    property var disks: []

    property real lastCpuIdle
    property real lastCpuTotal

    property int refCount

    onRefCountChanged: {
        if (root.refCount > 0 && root.gpuPollFailed && root.gpuType === "NVIDIA")
            gpuRetry.restart();
    }

    function cleanCpuName(name: string): string {
        return name.replace(/\(R\)|\(TM\)|CPU|\d+(?:th|nd|rd|st) Gen |Core |Processor/gi, "").replace(/\s+/g, " ").trim();
    }

    function cleanGpuName(name: string): string {
        return name.replace(/\(R\)|\(TM\)|Graphics/gi, "").replace(/\s+/g, " ").trim();
    }

    function temperaturesFromSensorBlock(block: string): var {
        const temperatures = [];

        for (const line of block.split("\n")) {
            const match = line.match(/^[^:]+:\s+\+?(-?[0-9]+(?:\.[0-9]+)?)(?:°| )C/);
            if (!match)
                continue;

            const temperature = parseFloat(match[1]);
            // Discard disconnected/broken sensors without hiding legitimate laptop temperatures.
            if (Number.isFinite(temperature) && temperature >= 0 && temperature <= 125)
                temperatures.push(temperature);
        }

        return temperatures;
    }

    function average(values: var): real {
        if (values.length === 0)
            return 0;

        return values.reduce((sum, value) => sum + value, 0) / values.length;
    }

    function cpuTemperatureFromSensors(output: string): real {
        const blocks = output.trim().split(/\n\s*\n/);

        // DAMX averages all readings exposed by the CPU hwmon device instead of
        // showing only the hottest package/control reading.
        for (const block of blocks) {
            const chip = block.split("\n", 1)[0].toLowerCase();
            if (!/(^|[-_])(coretemp|k10temp|zenpower|cpu_thermal|x86_pkg_temp)([-_]|$)/.test(chip))
                continue;

            const temperatures = root.temperaturesFromSensorBlock(block);
            if (temperatures.length > 0)
                return root.average(temperatures);
        }

        // Keep the former behaviour as a fallback for uncommon sensor drivers.
        const fallback = output.match(/(?:Package id [0-9]+|Tdie|Tctl):\s+\+?(-?[0-9]+(?:\.[0-9]+)?)(?:°| )C/);
        return fallback ? parseFloat(fallback[1]) : 0;
    }

    function gpuTemperatureFromSensors(output: string): real {
        const blocks = output.trim().split(/\n\s*\n/);

        for (const block of blocks) {
            const chip = block.split("\n", 1)[0].toLowerCase();
            // Only accept a DRM GPU sensor. The previous PCI-wide parser could
            // accidentally report a Wi-Fi or NVMe temperature as the GPU value.
            if (!/(^|[-_])(amdgpu|radeon|nouveau|nvidia|nvidia_gpu|i915|xe)([-_]|$)/.test(chip))
                continue;

            const temperatures = root.temperaturesFromSensorBlock(block);
            if (temperatures.length > 0)
                return root.average(temperatures);
        }

        return 0;
    }

    function formatKib(kib: real): var {
        const mib = 1024;
        const gib = 1024 ** 2;
        const tib = 1024 ** 3;

        if (kib >= tib)
            return {
                value: kib / tib,
                unit: "TiB"
            };
        if (kib >= gib)
            return {
                value: kib / gib,
                unit: "GiB"
            };
        if (kib >= mib)
            return {
                value: kib / mib,
                unit: "MiB"
            };
        return {
            value: kib,
            unit: "KiB"
        };
    }

    Timer {
        running: root.refCount > 0
        interval: Math.max(5000, GlobalConfig.dashboard.resourceUpdateInterval)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload();
            meminfo.reload();
            if (root.gpuType === "GENERIC" || (root.gpuType === "NVIDIA" && !root.gpuPollFailed))
                gpuUsage.running = true;
        }
    }

    // Sensors and lsblk spawn external processes and change slowly; sample them
    // less often than CPU, memory and GPU counters.
    Timer {
        running: root.refCount > 0
        interval: 30000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            storage.running = true;
            sensors.running = true;
        }
    }

    // One-time CPU info detection (name)
    FileView {
        id: cpuinfoInit

        path: "/proc/cpuinfo"
        onLoaded: {
            const nameMatch = text().match(/model name\s*:\s*(.+)/);
            if (nameMatch)
                root.cpuName = root.cleanCpuName(nameMatch[1]);
        }
    }

    FileView {
        id: stat

        path: "/proc/stat"
        onLoaded: {
            const data = text().match(/^cpu\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/);
            if (data) {
                const stats = data.slice(1).map(n => parseInt(n, 10));
                const total = stats.reduce((a, b) => a + b, 0);
                const idle = stats[3] + (stats[4] ?? 0);

                const totalDiff = total - root.lastCpuTotal;
                const idleDiff = idle - root.lastCpuIdle;
                root.cpuPerc = totalDiff > 0 ? (1 - idleDiff / totalDiff) : 0;

                root.lastCpuTotal = total;
                root.lastCpuIdle = idle;
            }
        }
    }

    FileView {
        id: meminfo

        path: "/proc/meminfo"
        onLoaded: {
            const data = text();
            root.memTotal = parseInt(data.match(/MemTotal: *(\d+)/)[1], 10) || 1;
            root.memUsed = (root.memTotal - parseInt(data.match(/MemAvailable: *(\d+)/)[1], 10)) || 0;
        }
    }

    Process {
        id: storage

        // Get physical disks with aggregated usage from their partitions
        // -J triggers JSON output. -b triggers bytes.
        command: ["lsblk", "-J", "-b", "-o", "NAME,SIZE,TYPE,FSUSED,FSSIZE,MOUNTPOINT"]

        stdout: StdioCollector {
            onStreamFinished: {
                const data = JSON.parse(text);
                const diskList = [];
                const seenDevices = new Set();

                // Helper to recursively sum usage from children (partitions, crypt, lvm)
                const aggregateUsage = dev => {
                    let used = 0;
                    let size = 0;
                    let isRoot = dev.mountpoint === "/" || (dev.mountpoints && dev.mountpoints.includes("/"));

                    if (!seenDevices.has(dev.name)) {
                        // lsblk returns null for empty/unformatted partitions, which parses to 0 here
                        used = parseInt(dev.fsused) || 0;
                        size = parseInt(dev.fssize) || 0;
                        seenDevices.add(dev.name);
                    }

                    if (dev.children) {
                        for (const child of dev.children) {
                            const stats = aggregateUsage(child);
                            used += stats.used;
                            size += stats.size;
                            if (stats.isRoot)
                                isRoot = true;
                        }
                    }
                    return {
                        used,
                        size,
                        isRoot
                    };
                };

                for (const dev of data.blockdevices) {
                    // Only process physical disks at the top level
                    if (dev.type === "disk" && !dev.name.startsWith("zram")) {
                        const stats = aggregateUsage(dev);

                        if (stats.size === 0) {
                            continue;
                        }

                        const total = stats.size;
                        const used = stats.used;

                        diskList.push({
                            mount: dev.name,
                            used: used / 1024      // KiB
                            ,
                            total: total / 1024    // KiB
                            ,
                            free: (total - used) / 1024,
                            perc: total > 0 ? used / total : 0,
                            hasRoot: stats.isRoot
                        });
                    }
                }

                // Sort by putting the disk with root first, then sort the rest alphabetically
                root.disks = diskList.sort((a, b) => {
                    if (a.hasRoot && !b.hasRoot)
                        return -1;
                    if (!a.hasRoot && b.hasRoot)
                        return 1;
                    return a.mount.localeCompare(b.mount);
                });
            }
        }
    }

    // GPU name detection (one-time)
    Process {
        id: gpuNameDetect

        running: true
        command: root.gpuType === "NVIDIA"
            ? ["sh", "-c", "nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null || lspci 2>/dev/null | grep -i -E '(VGA|3D controller|Display controller).*NVIDIA' | head -1"]
            : root.gpuType === "INTEL"
                ? ["sh", "-c", "lspci 2>/dev/null | grep -i -E '(VGA|3D controller|Display controller).*Intel' | head -1"]
                : ["sh", "-c", "glxinfo -B 2>/dev/null | grep 'Device:' | cut -d':' -f2 | cut -d'(' -f1 || lspci 2>/dev/null | grep -i -E '(VGA|3D controller|Display controller)' | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const output = text.trim();
                if (!output)
                    return;

                // lspci includes a class code like [0300] before the device name.
                // Select the model label instead of accidentally reporting that code.
                const labels = output.match(/\[(?:GeForce|Quadro|RTX|GTX|UHD|Iris|Arc|Radeon|RX)[^\]]*\]/i);
                const nvidiaModel = output.match(/NVIDIA Corporation\s+(.+?)(?:\s+\(rev|$)/i);
                const intelModel = output.match(/Intel Corporation\s+(.+?)(?:\s+\(rev|$)/i);
                const amdModel = output.match(/(?:AMD\/ATI|Advanced Micro Devices(?:, Inc\.)?)\s+(.+?)(?:\s+\(rev|$)/i);
                const model = labels ? labels[0].slice(1, -1) : nvidiaModel ? nvidiaModel[1] : intelModel ? intelModel[1] : amdModel ? amdModel[1] : output;
                root.gpuName = root.cleanGpuName(model.replace(/\s+\[[0-9a-f]{4}:[0-9a-f]{4}\]$/i, ""));
            }
        }
    }

    Process {
        id: gpuTypeCheck

        running: !GlobalConfig.services.gpuType
        command: ["sh", "-c", "if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then echo NVIDIA; elif ls /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | grep -q .; then echo GENERIC; else found_nvidia=0; found_intel=0; for card in /sys/class/drm/card[0-9]*; do [ -r \"$card/device/vendor\" ] || continue; vendor=$(cat \"$card/device/vendor\"); [ \"$vendor\" = 0x10de ] && found_nvidia=1; [ \"$vendor\" = 0x8086 ] && found_intel=1; done; if [ \"$found_nvidia\" = 1 ]; then echo NVIDIA; elif [ \"$found_intel\" = 1 ]; then echo INTEL; else echo NONE; fi; fi"]
        stdout: StdioCollector {
            onStreamFinished: root.autoGpuType = text.trim()
        }
    }

    Process {
        id: gpuUsage

        command: root.gpuType === "GENERIC" ? ["sh", "-c", "cat /sys/class/drm/card*/device/gpu_busy_percent"] : root.gpuType === "NVIDIA" ? ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu", "--format=csv,noheader,nounits"] : ["echo"]
        stderr: StdioCollector {
            onStreamFinished: {
                const message = text.toLowerCase();
                if (message.includes("driver/library version mismatch"))
                    root.gpuMetricsError = qsTr("Restart after updating the NVIDIA driver");
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.gpuType === "GENERIC") {
                    const percs = text.trim().split("\n").map(value => parseInt(value, 10)).filter(value => Number.isFinite(value));
                    root.gpuPerc = percs.length > 0 ? Math.min(1, Math.max(0, root.average(percs) / 100)) : 0;
                    root.gpuMetricsAvailable = percs.length > 0;
                } else if (root.gpuType === "NVIDIA") {
                    const [usage, temp] = text.trim().split(",");
                    const usageValue = parseInt(usage, 10);
                    const temperatureValue = parseInt(temp, 10);
                    root.gpuPerc = Number.isFinite(usageValue) ? Math.min(1, Math.max(0, usageValue / 100)) : 0;
                    root.gpuTemp = Number.isFinite(temperatureValue) ? temperatureValue : 0;
                    root.gpuMetricsAvailable = Number.isFinite(usageValue);
                    if (root.gpuMetricsAvailable) {
                        root.gpuMetricsError = "";
                        root.gpuPollFailed = false;
                        gpuRetry.stop();
                    }
                } else {
                    root.gpuPerc = 0;
                    root.gpuTemp = 0;
                    root.gpuMetricsAvailable = false;
                }
            }
        }
        onExited: (code, status) => {
            if (root.gpuType === "NVIDIA" && (code !== 0 || !root.gpuMetricsAvailable)) {
                root.gpuMetricsAvailable = false;
                root.gpuPollFailed = true;
                if (!root.gpuMetricsError)
                    root.gpuMetricsError = qsTr("NVIDIA driver metrics unavailable");
                gpuRetry.restart();
            }
        }
    }

    Timer {
        id: gpuRetry

        interval: 30000
        repeat: false
        onTriggered: {
            if (root.refCount > 0 && root.gpuType === "NVIDIA")
                gpuUsage.running = true;
        }
    }

    Process {
        id: sensors

        command: ["sensors"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                root.cpuTemp = root.cpuTemperatureFromSensors(text);

                if (root.gpuType === "NVIDIA" && root.gpuTemp <= 0)
                    root.gpuTemp = root.gpuTemperatureFromSensors(text);

                if (root.gpuType !== "GENERIC")
                    return;

                root.gpuTemp = root.gpuTemperatureFromSensors(text);
            }
        }
    }
}
