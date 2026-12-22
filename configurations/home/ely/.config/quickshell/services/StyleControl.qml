pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".." as Config

// Carries the visual style chosen in settings.json (theme.style) outside
// Quickshell: scripts/apply_style.sh updates Hyprland and Kitty. Inside
// Quickshell the switch is just a binding (Theme.qml), so nothing runs here.
//
// The last applied id is kept in ~/.local/state/quickshell/style (also read by
// Hyprland). The script only runs when it differs from the active style, so
// starting the shell does not reload Hyprland.
Singleton {
    id: root

    property bool ready: false
    readonly property var available: Object.keys(Config.Theme.styles)
    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME")
                                         || Quickshell.env("HOME") + "/.local/state") + "/quickshell/style"

    // What the state file says (missing file = material, like Hyprland)
    property string appliedId: ""
    property bool stateRead: false
    property bool pending: false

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

    Component.onCompleted: ready = true

    Connections {
        target: Config.Theme
        function onStyleIdChanged() { root.apply(); }
    }

    Connections {
        target: Config.Preferences
        function onLoadedChanged() { root.apply(); }
    }

    FileView {
        id: stateFile
        path: root.statePath
        // A missing file is the normal first run (handled in onLoadFailed)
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
}
