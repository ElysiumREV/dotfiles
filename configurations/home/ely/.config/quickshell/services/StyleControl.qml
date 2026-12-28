pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".." as Config

// Carries the visual style (theme.style) and unified design overrides
// (borderWidth, rounding, gaps, shadows, blur, surfaceOpacity) outside
// Quickshell:
//   - Style changes run scripts/apply_style.sh (Hyprland, Kitty, Vencord, Zed, Hyprlock).
//   - Override changes write ~/.local/state/quickshell/overrides and trigger a
//     debounced `hyprctl reload config-only` (Hyprland merges them in modules/style.lua).
// Inside Quickshell both are reactive bindings in Theme.qml.
Singleton {
    id: root

    property bool ready: false
    readonly property var available: Object.keys(Config.Theme.styles)
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME")
                                        || Quickshell.env("HOME") + "/.local/state") + "/quickshell"
    readonly property string statePath: stateDir + "/style"
    readonly property string overridesPath: stateDir + "/overrides"

    // Effective style preset defaults (mirrors hypr/styles/*.lua and quickshell/styles/*.qml)
    // used by Settings sliders when an override is unset (-1 / "auto").
    readonly property var styleDefaults: Config.Theme.styleId === "terminal"
        ? ({
            borderWidth: 2,
            rounding: 0,
            gaps: 2,
            shadowEnabled: false,
            shadowSize: 25,
            blurEnabled: false,
            blurSize: 5,
            surfaceOpacity: 100
        })
        : ({
            borderWidth: 1,
            rounding: 10,
            gaps: 8,
            shadowEnabled: true,
            shadowSize: 25,
            blurEnabled: false,
            blurSize: 5,
            surfaceOpacity: 100
        })

    readonly property int effectiveBorderWidth: Config.Preferences.theme.borderWidth >= 0
        ? Config.Preferences.theme.borderWidth : styleDefaults.borderWidth
    readonly property int effectiveRounding: Config.Preferences.theme.rounding >= 0
        ? Config.Preferences.theme.rounding : styleDefaults.rounding
    readonly property int effectiveGaps: Config.Preferences.theme.gaps >= 0
        ? Config.Preferences.theme.gaps : styleDefaults.gaps
    readonly property bool effectiveShadowEnabled: Config.Preferences.theme.shadowMode === "auto"
        ? styleDefaults.shadowEnabled : (Config.Preferences.theme.shadowMode === "on")
    readonly property int effectiveShadowSize: Config.Preferences.theme.shadowSize >= 0
        ? Config.Preferences.theme.shadowSize : styleDefaults.shadowSize
    readonly property bool effectiveBlurEnabled: Config.Preferences.theme.blurMode === "auto"
        ? styleDefaults.blurEnabled : (Config.Preferences.theme.blurMode === "on")
    readonly property int effectiveBlurSize: Config.Preferences.theme.blurSize >= 0
        ? Config.Preferences.theme.blurSize : styleDefaults.blurSize
    readonly property int effectiveSurfaceOpacity: Config.Preferences.theme.surfaceOpacity >= 70
        ? Config.Preferences.theme.surfaceOpacity : styleDefaults.surfaceOpacity

    readonly property bool hasOverrides: Config.Preferences.theme.borderWidth >= 0
        || Config.Preferences.theme.rounding >= 0
        || Config.Preferences.theme.gaps >= 0
        || Config.Preferences.theme.shadowMode !== "auto"
        || Config.Preferences.theme.shadowSize >= 0
        || Config.Preferences.theme.blurMode !== "auto"
        || Config.Preferences.theme.blurSize >= 0
        || Config.Preferences.theme.surfaceOpacity >= 70

    // Serialized overrides text written to ~/.local/state/quickshell/overrides.
    readonly property string desiredOverridesText: [
        "border_size=" + Config.Preferences.theme.borderWidth,
        "rounding=" + Config.Preferences.theme.rounding,
        "gaps=" + Config.Preferences.theme.gaps,
        "shadow=" + Config.Preferences.theme.shadowMode,
        "shadow_range=" + Config.Preferences.theme.shadowSize,
        "blur=" + Config.Preferences.theme.blurMode,
        "blur_size=" + Config.Preferences.theme.blurSize,
        "surface_opacity=" + Config.Preferences.theme.surfaceOpacity
    ].join("\n") + "\n"

    // What the state files say (missing file = material / no overrides)
    property string appliedId: ""
    property bool stateRead: false
    property bool pending: false

    property string appliedOverrides: ""
    property bool overridesRead: false
    property bool pendingHyprReload: false

    function setStyle(id: string): bool {
        if (!Config.Theme.styles[id]) {
            console.warn(`[StyleControl] Unknown style "${id}". Available: ${available.join(", ")}`);
            return false;
        }
        Config.Preferences.theme.style = id;
        return true;
    }

    function cycle(): void {
        const next = (available.indexOf(Config.Theme.styleId) + 1) % available.length;
        setStyle(available[next]);
    }

    function resetOverrides(): void {
        const t = Config.Preferences.theme;
        t.borderWidth = -1;
        t.rounding = -1;
        t.gaps = -1;
        t.shadowMode = "auto";
        t.shadowSize = -1;
        t.blurMode = "auto";
        t.blurSize = -1;
        t.surfaceOpacity = -1;
    }

    function apply(): void {
        if (!Config.Preferences.loaded || !stateRead)
            return;
        const id = Config.Theme.styleId;
        if (id === appliedId)
            return;
        if (applyProcess.running) {
            pending = true;
            return;
        }
        appliedId = id;
        applyProcess.exec(["bash", Quickshell.shellPath("scripts/apply_style.sh"), id]);
    }

    function scheduleOverridesSync(): void {
        if (!Config.Preferences.loaded || !overridesRead)
            return;
        if (desiredOverridesText === appliedOverrides)
            return;
        overridesDebounce.restart();
    }

    function flushOverrides(): void {
        if (!Config.Preferences.loaded || !overridesRead)
            return;
        const payload = desiredOverridesText;
        if (payload === appliedOverrides)
            return;
        if (overridesSyncProcess.running) {
            pendingHyprReload = true;
            return;
        }
        appliedOverrides = payload;
        // Write atomically via bash (creates stateDir if missing) and reload Hyprland config.
        overridesSyncProcess.exec([
            "bash", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$3\" && (command -v hyprctl >/dev/null 2>&1 && hyprctl reload config-only >/dev/null 2>&1 || true)",
            "--", stateDir, payload, overridesPath
        ]);
    }

    Component.onCompleted: ready = true

    Connections {
        target: Config.Theme
        function onStyleIdChanged() { root.apply(); }
    }

    Connections {
        target: Config.Preferences
        function onLoadedChanged() {
            root.apply();
            root.scheduleOverridesSync();
        }
    }

    onDesiredOverridesTextChanged: scheduleOverridesSync()

    Timer {
        id: overridesDebounce
        interval: 150
        repeat: false
        onTriggered: root.flushOverrides()
    }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false
        onLoaded: {
            root.appliedId = text().trim() || "material";
            root.stateRead = true;
            root.apply();
        }
        onLoadFailed: error => {
            root.appliedId = "material";
            root.stateRead = true;
            root.apply();
        }
    }

    FileView {
        id: overridesFile
        path: root.overridesPath
        printErrors: false
        onLoaded: {
            root.appliedOverrides = text();
            root.overridesRead = true;
            root.scheduleOverridesSync();
        }
        onLoadFailed: error => {
            // Missing overrides file matches all-default sentinels: avoid reloading Hyprland on startup.
            root.appliedOverrides = root.hasOverrides ? "" : root.desiredOverridesText;
            root.overridesRead = true;
            root.scheduleOverridesSync();
        }
    }

    Process {
        id: applyProcess
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) console.warn(text.trim())
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn(`[StyleControl] apply_style.sh exited with ${exitCode}.`);
            if (root.pending) {
                root.pending = false;
                Qt.callLater(() => root.apply());
            }
        }
    }

    Process {
        id: overridesSyncProcess
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) console.warn(text.trim())
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn(`[StyleControl] overrides sync exited with ${exitCode}.`);
            if (root.pendingHyprReload) {
                root.pendingHyprReload = false;
                Qt.callLater(() => root.flushOverrides());
            }
        }
    }
}
