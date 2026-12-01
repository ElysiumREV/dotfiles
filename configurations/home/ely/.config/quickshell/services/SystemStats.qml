pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import ".." as Config

Singleton {
    id: root

    property int cpuUsage: 0
    property int memoryUsage: 0
    property int swapUsage: 0
    property double memoryTotalKb: 0
    property double memoryAvailableKb: 0
    property double swapTotalKb: 0
    property double swapFreeKb: 0
    property double previousCpuTotal: 0
    property double previousCpuIdle: 0
    property var previousCoreStats: ({})
    property var cpuCores: []

    // GPU usage. amdgpu exposes gpu_busy_percent in sysfs (read like /proc, no
    // process); NVIDIA needs nvidia-smi. Detected once at startup, AMD first
    // (same priority as install.sh); with neither, gpuAvailable stays false and
    // the bar hides the GPU. gpu_busy_percent is instantaneous, not an average.
    property string gpuSource: ""   // "", "sysfs" or "nvidia"
    property string gpuBusyPath: ""
    readonly property bool gpuAvailable: gpuSource !== ""
    property int gpuUsage: 0
    property bool detailedViewActive: false

    function setDetailedViewActive(active) {
        if (detailedViewActive === active)
            return

        detailedViewActive = active
        if (active)
            sample()
    }

    // Reads /proc/stat, then /proc/meminfo, then parses both (no process spawned).
    property bool sampling: false
    function sample() {
        sampleGpu()
        if (sampling)
            return
        sampling = true
        statFile.reload()
    }

    function sampleGpu() {
        if (gpuSource === "sysfs")
            gpuFile.reload()
        else if (gpuSource === "nvidia" && !nvidiaQuery.running)
            nvidiaQuery.running = true
    }

    function setGpuUsage(value) {
        if (Number.isFinite(value))
            gpuUsage = Math.max(0, Math.min(100, Math.round(value)))
    }

    function parseStats(data) {
        const cpuLine = data.match(/^cpu\s+([^\n]+)/m)
        const totalMemoryMatch = data.match(/^MemTotal:\s+(\d+)/m)
        const availableMemoryMatch = data.match(/^MemAvailable:\s+(\d+)/m)
        const swapTotalMatch = data.match(/^SwapTotal:\s+(\d+)/m)
        const swapFreeMatch = data.match(/^SwapFree:\s+(\d+)/m)

        if (cpuLine) {
            const values = cpuLine[1].trim().split(/\s+/).slice(0, 8).map(Number)
            if (values.length >= 4 && values.every(Number.isFinite)) {
                const total = values.reduce((sum, value) => sum + value, 0)
                const idle = values[3] + (values[4] || 0)

                if (root.previousCpuTotal > 0 && total > root.previousCpuTotal) {
                    const totalDelta = total - root.previousCpuTotal
                    const idleDelta = idle - root.previousCpuIdle
                    root.cpuUsage = Math.max(0, Math.min(100,
                        Math.round(100 * (1 - idleDelta / totalDelta))))
                }

                root.previousCpuTotal = total
                root.previousCpuIdle = idle
            }
        }

        const nextCoreStats = ({})
        const nextCpuCores = []
        const lines = data.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const match = lines[i].match(/^cpu(\d+)\s+(.+)$/)
            if (!match)
                continue

            const id = Number(match[1])
            const values = match[2].trim().split(/\s+/).slice(0, 8).map(Number)
            if (values.length < 4 || !values.every(Number.isFinite))
                continue

            const total = values.reduce((sum, value) => sum + value, 0)
            const idle = values[3] + (values[4] || 0)
            const previous = root.previousCoreStats[id]
            let usage = 0

            if (previous && total > previous.total) {
                const totalDelta = total - previous.total
                const idleDelta = idle - previous.idle
                usage = Math.max(0, Math.min(100,
                    Math.round(100 * (1 - idleDelta / totalDelta))))
            }

            nextCoreStats[id] = { total: total, idle: idle }
            nextCpuCores.push({ id: id, usage: usage })
        }

        root.previousCoreStats = nextCoreStats
        root.cpuCores = nextCpuCores

        if (totalMemoryMatch && availableMemoryMatch) {
            const total = Number(totalMemoryMatch[1])
            const available = Number(availableMemoryMatch[1])
            if (total > 0 && Number.isFinite(available)) {
                root.memoryTotalKb = total
                root.memoryAvailableKb = available
                root.memoryUsage = Math.max(0, Math.min(100,
                    Math.round(100 * (total - available) / total)))
            }
        }

        if (swapTotalMatch && swapFreeMatch) {
            const total = Number(swapTotalMatch[1])
            const free = Number(swapFreeMatch[1])
            root.swapTotalKb = total
            root.swapFreeKb = free
            root.swapUsage = total > 0
                ? Math.max(0, Math.min(100, Math.round(100 * (total - free) / total)))
                : 0
        }
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        onLoaded: memFile.reload()
        onLoadFailed: root.sampling = false
    }

    FileView {
        id: memFile
        path: "/proc/meminfo"
        onLoaded: {
            root.parseStats(statFile.text() + "\n" + memFile.text())
            root.sampling = false
        }
        onLoadFailed: root.sampling = false
    }

    Process {
        id: gpuDetect
        running: true
        command: ["sh", "-c",
            "for f in /sys/class/drm/card*/device/gpu_busy_percent; do "
            + "[ -r \"$f\" ] && { echo \"sysfs $f\"; exit 0; }; done; "
            + "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits >/dev/null 2>&1 && echo nvidia"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.trim()
                if (found.startsWith("sysfs ")) {
                    root.gpuBusyPath = found.slice(6)
                    root.gpuSource = "sysfs"
                } else if (found === "nvidia") {
                    root.gpuSource = "nvidia"
                }
                root.sampleGpu()
            }
        }
    }

    FileView {
        id: gpuFile
        path: root.gpuBusyPath
        onLoaded: root.setGpuUsage(parseInt(text()))
    }

    Process {
        id: nvidiaQuery
        command: ["nvidia-smi", "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"]
        stdout: StdioCollector {
            // First GPU only
            onStreamFinished: root.setGpuUsage(parseInt(text.split("\n")[0]))
        }
    }

    Timer {
        interval: root.detailedViewActive ? 2000 : 15000
        // Only sample while something displays the numbers.
        running: Config.Preferences.bar.showSystemStatus || root.detailedViewActive
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }
}
