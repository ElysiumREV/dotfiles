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
    readonly property var colorSchemes: [
        { id: "scheme-tonal-spot", label: "Tonal Spot", description: "Balanced Material You palette" },
        { id: "scheme-vibrant", label: "Vibrant", description: "Higher saturation accents and highlights" },
        { id: "scheme-expressive", label: "Expressive", description: "Bold hue pairings from the wallpaper" },
        { id: "scheme-fidelity", label: "Fidelity", description: "Stays close to the wallpaper source color" },
        { id: "scheme-content", label: "Content", description: "Rich accents tuned to the image mood" },
        { id: "scheme-neutral", label: "Neutral", description: "Subtle low-chroma tint for calm surfaces" },
        { id: "scheme-monochrome", label: "Monochrome", description: "Pure grayscale surfaces and accents" },
        { id: "scheme-smart", label: "Smart", description: "Matugen picks the best scheme per image" }
    ]
    readonly property var sourcePreferences: [
        { id: "dominant", label: "Most dominant" },
        { id: "saturation", label: "Most vibrant" },
        { id: "lightness", label: "Lightest" },
        { id: "darkness", label: "Darkest" },
        { id: "less-saturation", label: "Most muted" }
    ]
    readonly property var contrastOptions: [
        { value: 0.0, label: "Standard" },
        { value: 0.5, label: "Medium" },
        { value: 1.0, label: "High" }
    ]
    readonly property var lightStyles: [
        { id: "paper", label: "Paper", description: "Warm, dimmed e-ink surfaces" },
        { id: "material", label: "Material", description: "Standard bright Material You" }
    ]
    property var sourceColors: []
    property bool busy: false
    property string status: ""
    property string pendingPath: ""
    property string pendingMode: ""
    property string pendingScheme: ""
    property real pendingContrast: 0.0
    property string pendingPrefer: "dominant"
    property int pendingSourceIndex: -1
    property string pendingLightStyle: "paper"
    property bool colorOnlyOperation: false
    property string failureMessage: ""

    signal operationFinished(string path, bool success)

    function isValidScheme(scheme) {
        for (let i = 0; i < colorSchemes.length; i++) {
            if (colorSchemes[i].id === scheme)
                return true;
        }
        return false;
    }

    function isValidPrefer(prefer) {
        for (let i = 0; i < sourcePreferences.length; i++) {
            if (sourcePreferences[i].id === prefer)
                return true;
        }
        return false;
    }

    function isValidLightStyle(style) {
        return style === "paper" || style === "material";
    }

    function clampContrast(value) {
        const num = Number(value);
        if (!Number.isFinite(num))
            return 0.0;
        return Math.max(-1.0, Math.min(1.0, Math.round(num * 10) / 10));
    }

    readonly property string currentScheme: isValidScheme(Config.Preferences.theme.scheme)
        ? Config.Preferences.theme.scheme : "scheme-tonal-spot"
    readonly property string currentPrefer: isValidPrefer(Config.Preferences.theme.sourcePrefer)
        ? Config.Preferences.theme.sourcePrefer : "dominant"
    readonly property string currentLightStyle: isValidLightStyle(Config.Preferences.theme.lightStyle)
        ? Config.Preferences.theme.lightStyle : "paper"
    readonly property real currentContrast: clampContrast(Config.Preferences.theme.contrast)
    readonly property int currentSourceIndex: {
        const idx = Config.Preferences.theme.sourceColorIndex;
        return (idx >= 0 && idx <= 4) ? idx : -1;
    }

    function activeScheme() {
        return currentScheme;
    }

    function applyColorsCommand(path, mode, scheme, contrast, prefer, sourceIndex, lightStyle) {
        return [
            "bash",
            Quickshell.shellPath("scripts/apply_colors.sh"),
            path,
            mode,
            scheme,
            String(clampContrast(contrast)),
            prefer,
            String(sourceIndex),
            lightStyle
        ];
    }

    function refreshSourceColors() {
        if (sourceColorsProcess.running)
            return;
        sourceColorsProcess.exec([
            "matugen", "image", defaultDirectory + "/.current-wallpaper.png",
            "--show-source-colors", "--dry-run"
        ]);
    }

    function apply(path) {
        if (busy || !path)
            return;
        pendingPath = path;
        pendingMode = Config.Preferences.theme.mode;
        pendingScheme = currentScheme;
        pendingContrast = currentContrast;
        pendingPrefer = currentPrefer;
        // New wallpaper always starts from the user's selection rule.
        pendingSourceIndex = -1;
        pendingLightStyle = currentLightStyle;
        colorOnlyOperation = false;
        failureMessage = "Failed to change the wallpaper. Check that the swww/awww daemon is running.";
        busy = true;
        switchWallpaper();
    }

    // Regenerates the palette for the current wallpaper with optional overrides.
    function reapplyColors(overrides) {
        if (busy)
            return;
        const opts = overrides || {};
        pendingPath = defaultDirectory + "/.current-wallpaper.png";
        pendingMode = (opts.mode === "dark" || opts.mode === "light")
            ? opts.mode : Config.Preferences.theme.mode;
        pendingScheme = isValidScheme(opts.scheme) ? opts.scheme : currentScheme;
        pendingContrast = opts.contrast !== undefined ? clampContrast(opts.contrast) : currentContrast;
        pendingPrefer = isValidPrefer(opts.prefer) ? opts.prefer : currentPrefer;
        pendingSourceIndex = opts.sourceIndex !== undefined ? opts.sourceIndex : currentSourceIndex;
        pendingLightStyle = isValidLightStyle(opts.lightStyle) ? opts.lightStyle : currentLightStyle;
        colorOnlyOperation = true;
        failureMessage = "Could not update the color palette.";
        busy = true;
        status = "Applying colors…";
        applyColorsProcess.exec(applyColorsCommand(
            pendingPath, pendingMode, pendingScheme, pendingContrast,
            pendingPrefer, pendingSourceIndex, pendingLightStyle
        ));
    }

    function setColorMode(mode) {
        if (busy || (mode !== "dark" && mode !== "light"))
            return;
        reapplyColors({ mode: mode });
    }

    function setColorScheme(scheme) {
        if (busy || !isValidScheme(scheme))
            return;
        reapplyColors({ scheme: scheme });
    }

    function setLightStyle(style) {
        if (busy || !isValidLightStyle(style))
            return;
        reapplyColors({ lightStyle: style });
    }

    function setContrast(value) {
        if (busy)
            return;
        reapplyColors({ contrast: clampContrast(value) });
    }

    function setSourcePrefer(prefer) {
        if (busy || !isValidPrefer(prefer))
            return;
        reapplyColors({ prefer: prefer, sourceIndex: -1 });
    }

    function setSourceColorIndex(index) {
        if (busy || index < 0 || index > 4)
            return;
        reapplyColors({ sourceIndex: index });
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
        pendingScheme = currentScheme;
        pendingContrast = currentContrast;
        pendingPrefer = currentPrefer;
        pendingSourceIndex = -1;
        pendingLightStyle = currentLightStyle;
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
            applyColorsProcess.exec(root.applyColorsCommand(
                root.pendingPath,
                root.pendingMode || Config.Preferences.theme.mode,
                root.pendingScheme || root.currentScheme,
                root.pendingContrast,
                root.pendingPrefer || root.currentPrefer,
                root.pendingSourceIndex,
                root.pendingLightStyle || root.currentLightStyle
            ));
        }
    }

    Process {
        id: applyColorsProcess
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                if (root.colorOnlyOperation) {
                    if (root.pendingMode === "dark" || root.pendingMode === "light")
                        Config.Preferences.theme.mode = root.pendingMode;
                    if (root.isValidScheme(root.pendingScheme))
                        Config.Preferences.theme.scheme = root.pendingScheme;
                    Config.Preferences.theme.contrast = root.clampContrast(root.pendingContrast);
                    if (root.isValidPrefer(root.pendingPrefer))
                        Config.Preferences.theme.sourcePrefer = root.pendingPrefer;
                    Config.Preferences.theme.sourceColorIndex = root.pendingSourceIndex;
                    if (root.isValidLightStyle(root.pendingLightStyle))
                        Config.Preferences.theme.lightStyle = root.pendingLightStyle;
                } else {
                    Config.Preferences.theme.sourceColorIndex = -1;
                    root.refreshSourceColors();
                }
                root.finish(true, root.colorOnlyOperation
                            ? "Palette updated."
                            : "Wallpaper and palette updated.");
            } else {
                root.finish(false, root.colorOnlyOperation
                            ? root.failureMessage
                            : "Wallpaper changed, but Matugen color generation failed.");
            }
        }
    }

    Process {
        id: sourceColorsProcess
        stdout: StdioCollector { id: sourceColorsOutput }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.sourceColors = [];
                return;
            }
            const lines = String(sourceColorsOutput.text || "").split("\n")
                .map(line => line.trim())
                .filter(line => /^#[0-9a-fA-F]{6}$/.test(line));
            root.sourceColors = lines.slice(0, 5);
        }
    }
}
