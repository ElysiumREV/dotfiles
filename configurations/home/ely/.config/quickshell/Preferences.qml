pragma Singleton

import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property alias bar: settingsAdapter.bar
    property alias launcher: settingsAdapter.launcher
    property alias wallpaper: settingsAdapter.wallpaper
    property alias notifications: settingsAdapter.notifications
    property alias theme: settingsAdapter.theme
    property alias recorder: settingsAdapter.recorder
    property alias dns: settingsAdapter.dns
    property alias display: settingsAdapter.display
    property alias ai: settingsAdapter.ai
    // True once settings.json was read (values are the defaults before that).
    property bool loaded: false

    FileView {
        id: settingsFile
        path: Quickshell.shellPath("settings.json")
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: root.loaded = true
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter()
            root.loaded = true
        }

        JsonAdapter {
            id: settingsAdapter

            property JsonObject bar: JsonObject {
                // "full" (edge-to-edge bar with screen corners) or "notch"
                // (docked center island with floating corner pills).
                property string layout: "full"
                property bool showAiButton: true
                property string quickActionsPosition: "right"
                property bool showFocusedApp: true
                property bool showDate: true
                property bool showTray: true
                property bool showDeviceIndicators: true
                property bool showSystemStatus: true
                property bool showMedia: true
            }

            property JsonObject launcher: JsonObject {
                property bool prioritizeUsage: true
            }

            property JsonObject wallpaper: JsonObject {
                property string directory: ""
            }

            property JsonObject notifications: JsonObject {
                property int defaultTimeoutSeconds: 3
            }

            property JsonObject recorder: JsonObject {
                // Both go through the portal (respects no_screen_share rules).
                // "screen" remembers the monitor picked the first time;
                // "window" asks the picker on every recording.
                property string captureMode: "screen"
                // "" = no microphone, "default_input" or a PipeWire source name.
                property string microphone: ""
                property bool systemAudio: true
                // Empty = ~/Videos
                property string directory: ""
            }

            property JsonObject dns: JsonObject {
                // DNS for every network: "auto" (the network's own), a provider id
                // from DnsControl.providers, or "custom" with the servers below.
                property string defaultMode: "auto"
                property string defaultIpv4: ""
                property string defaultIpv6: ""
                // Per-network exceptions are kept by DnsControl in the state
                // directory (dns-overrides.json), out of this backed-up file.
            }

            property JsonObject display: JsonObject {
                // hyprsunset: night light and its warmth (K), and gamma (%, also
                // the way to dim a desktop monitor that has no backlight).
                property bool nightLight: false
                property int temperature: 4000
                property int gamma: 100
            }

            property JsonObject ai: JsonObject {
                // "auto" picks the best available backend (Ollama -> API key -> CLI).
                // Explicit values: ollama, agy, claude, codex, gemini_cli, opencode,
                // gemini_api, openai, openrouter, anthropic, custom.
                property string provider: "auto"
                // Empty uses the backend's default (or first detected Ollama model).
                property string model: ""
                property string ollamaUrl: "http://127.0.0.1:11434"
                property string customBaseUrl: ""
                property string systemPrompt: ""
            }

            property JsonObject theme: JsonObject {
                // "dark" (default) or "light"; applied by scripts/apply_colors.sh
                property string mode: "dark"
                // Light mode surface style: "paper" (dimmed e-ink) or "material" (stock M3)
                property string lightStyle: "paper"
                // Matugen scheme type (scheme-tonal-spot, scheme-vibrant, ...).
                property string scheme: "scheme-tonal-spot"
                // Source color selection rule for new wallpapers:
                // "dominant" (--source-color-index 0) or --prefer value.
                property string sourcePrefer: "dominant"
                // Explicit swatch index (0..4) for the current wallpaper; -1 uses sourcePrefer.
                property int sourceColorIndex: -1
                // Matugen contrast (-1.0 to 1.0; 0.0 = standard, 0.5 = medium, 1.0 = high).
                property real contrast: 0.0
                // Visual style id registered in Theme.qml (styles/*.qml); the
                // palette still comes from Matugen. Unknown ids fall back to material.
                property string style: "material"
                // Unified design overrides synced across Quickshell and Hyprland.
                // -1 / "auto" inherits the active visual style's default.
                property int borderWidth: -1
                property int rounding: -1
                property int gaps: -1
                property string shadowMode: "auto"
                property int shadowSize: -1
                property string blurMode: "auto"
                property int blurSize: -1
                property int surfaceOpacity: -1
            }
        }
    }
}
