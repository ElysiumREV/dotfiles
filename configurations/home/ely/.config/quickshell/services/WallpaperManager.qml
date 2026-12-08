pragma Singleton

import Quickshell
import Quickshell.Io
import ".." as Config

Singleton {
    id: root

    readonly property string defaultDirectory: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    readonly property string wallpaperDirectory: {
        const raw = Config.Preferences.wallpaper.directory.trim();
        if (!raw)
            return defaultDirectory;
        if (raw === "~")
            return Quickshell.env("HOME");
        if (raw.startsWith("~/"))
            return Quickshell.env("HOME") + raw.slice(1);
        return raw;
    }
    property bool busy: false
    property string status: ""
    property string pendingPath: ""
    property string pendingMode: ""
    property bool colorOnlyOperation: false
    property string failureMessage: ""

    signal operationFinished(string path, bool success)

    function apply(path) {
        if (busy || !path)
            return;
        pendingPath = path;
        pendingMode = Config.Preferences.theme.mode;
        colorOnlyOperation = false;
        failureMessage = "Failed to change the wallpaper. Check that the swww/awww daemon is running.";
        busy = true;
        switchWallpaper();
    }

    // Regenerates the palette for the current wallpaper (used when the color mode changes).
    function reapplyColors(targetMode) {
        if (busy)
            return;
        pendingPath = defaultDirectory + "/.current-wallpaper.png";
        pendingMode = targetMode || Config.Preferences.theme.mode;
        colorOnlyOperation = true;
        failureMessage = "Could not apply the color mode.";
        busy = true;
        status = "Applying colors…";
        applyColorsProcess.exec([
                                    "bash",
                                    Quickshell.shellPath("scripts/apply_colors.sh"),
                                    pendingPath,
                                    pendingMode
                                ]);
    }

    function setColorMode(mode) {
        if (busy || (mode !== "dark" && mode !== "light"))
            return;
        reapplyColors(mode);
    }

    function downloadAndApply(wallpaper) {
        if (busy || !wallpaper?.id || !wallpaper?.path)
            return;

        const extension = wallpaper.path.split(/[?#]/)[0].split(".").pop().toLowerCase();
        const safeExtension = ["jpg", "jpeg", "png", "webp", "avif", "bmp"].includes(extension)
              ? extension : "jpg";
        const safeId = wallpaper.id.toString().replace(/[^a-zA-Z0-9_-]/g, "");
        if (!safeId)
            return;

        pendingPath = wallpaperDirectory + "/wallhaven-" + safeId + "." + safeExtension;
        pendingMode = Config.Preferences.theme.mode;
        colorOnlyOperation = false;
        failureMessage = "Failed to download the wallpaper from Wallhaven.";
        busy = true;
        status = "Downloading wallpaper…";
        downloadProcess.exec([
                                 "sh", "-c",
                                 "mkdir -p \"$2\" && exec curl -fL --retry 2 --connect-timeout 15 --max-time 180 --output \"$3\" \"$1\"",
                                 "wallhaven-download", wallpaper.path, wallpaperDirectory, pendingPath
                             ]);
    }

    function switchWallpaper() {
        status = "Applying wallpaper…";
        wallpaperProcess.exec([
                                  "sh", "-c",
                                  `if command -v swww >/dev/null 2>&1; then
exec swww img "$1" --transition-type random --transition-fps 60
else
exec awww img "$1" --transition-type random --transition-fps 60
fi`,
                                  "wallpaper-switch", pendingPath
                              ]);
    }

    function finish(success, message) {
        status = message;
        busy = false;
        operationFinished(pendingPath, success);
    }

    Process {
        id: downloadProcess
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.finish(false, root.failureMessage);
                return;
            }
            root.switchWallpaper();
        }
    }

    Process {
        id: wallpaperProcess
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.finish(false, root.failureMessage);
                return;
            }
            applyColorsProcess.exec([
                                    "bash",
                                    Quickshell.shellPath("scripts/apply_colors.sh"),
                                    root.pendingPath,
                                    root.pendingMode || Config.Preferences.theme.mode
                                ]);
        }
    }

    Process {
        id: applyColorsProcess
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                if (root.colorOnlyOperation && (root.pendingMode === "dark" || root.pendingMode === "light"))
                    Config.Preferences.theme.mode = root.pendingMode;
                root.finish(true, root.colorOnlyOperation
                            ? "Color mode updated."
                            : "Wallpaper and palette updated.");
            } else {
                root.finish(false, root.colorOnlyOperation
                            ? root.failureMessage
                            : "Wallpaper changed, but Matugen color generation failed.");
            }
        }
    }
}
