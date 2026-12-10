pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property real brightness: 0
    property int maxValue: 1
    property bool supported: false
    property bool initialized: false
    signal brightnessAdjusted(int percent)

    readonly property int percentage: Math.round(brightness * 100)

    property string backlightPath: ""
    property string maxBrightnessPath: ""

    // Prevents an in-flight read from overwriting a change made by the UI.
    property bool settingBrightness: false

    Timer {
        id: settingTimer

        interval: 300
        repeat: false

        onTriggered: {
            root.settingBrightness = false
        }
    }

    Component.onCompleted: {
        detectBacklight()
    }

    function detectBacklight() {
        detectBacklightProcess.running = true
    }

    function readBrightness() {
        if (!supported || settingBrightness || !backlightPath)
            return

        brightnessFile.reload()
    }

    function setBrightness(value) {
        if (!supported)
            return

        // Keeps the value always between 0 and 1.
        value = Math.max(
            0,
            Math.min(1, value)
        )

        // The UI is updated immediately.
        brightness = value
        initialized = true

        // Ignores hardware reads started before the user's change.
        settingBrightness = true
        settingTimer.restart()

        // brightnessctl changes the hardware; exec accepts repeated slider updates.
        // round, not floor: 0.15 * 100 is 14.999… in floating point.
        const valuePercentNumber =
            Math.round(value * 100)
        brightnessAdjusted(valuePercentNumber)

        // Avoids leaving the screen completely black.
        const valuePercent =
            valuePercentNumber <= 0
            ? "1"
            : valuePercentNumber + "%"

        setBrightnessProcess.exec([
            "brightnessctl",
            "--class",
            "backlight",
            "s",
            valuePercent,
            "--quiet"
        ])
    }

    function increaseBrightness() {
        setBrightness(
            brightness + 0.05
        )
    }

    function decreaseBrightness() {
        setBrightness(
            brightness - 0.05
        )
    }

    // Detects the available backlight (prefers AMD/Intel before generic drivers).
    Process {
        id: detectBacklightProcess

        command: [
            "sh",
            "-c",
            "for p in /sys/class/backlight/amdgpu_bl1 /sys/class/backlight/amdgpu_bl* /sys/class/backlight/intel_backlight /sys/class/backlight/*; do if [ -d \"$p\" ] && [ -r \"$p/brightness\" ] && [ -r \"$p/max_brightness\" ]; then printf '%s\\n' \"$p\"; exit 0; fi; done; exit 1"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()

                if (!path)
                    return

                root.backlightPath =
                    path + "/brightness"

                root.maxBrightnessPath =
                    path + "/max_brightness"

                console.log(
                    "[Brightness] Using backlight:",
                    path
                )

                root.supported = true
            }
        }

        onExited: code => {
            if (code !== 0) {
                console.log(
                    "[Brightness] No valid backlight found"
                )

                root.supported = false
            }
        }
    }

    // Reads max_brightness without spawning cat.
    FileView {
        id: maxBrightnessFile
        path: root.maxBrightnessPath

        onLoaded: {
            const value = parseInt(text().trim())

            if (!isNaN(value) && value > 0)
                root.maxValue = value

            root.readBrightness()
        }
    }

    // Reads the current hardware value without spawning cat.
    FileView {
        id: brightnessFile
        path: root.backlightPath

        onLoaded: {
            const value = parseInt(text().trim())

            if (!isNaN(value) &&
                root.maxValue > 0 &&
                !root.settingBrightness) {

                root.brightness =
                    value / root.maxValue
            }
            root.initialized = true
        }
    }

    // Process used to change the brightness. It uses exec() instead of
    // running = true so consecutive calls during a slider drag actually run.
    Process {
        id: setBrightnessProcess
    }

}
