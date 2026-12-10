import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".." as Config
import "." as QsWidgets
import "../services" as QsServices

// Unified click-through OSD anchored top-center just below the bar.
// Shows sliders (volume, media volume, brightness) and state toggles
// (microphone mute, night light, caffeine, DND, context profiles, visual style)
// in a single card so events never overlap. Each service tracks its own initial
// readiness instead of blocking the OSD with a blind startup timer.
Scope {
    id: root

    property bool shouldShowOsd: false
    // Keeps the window alive while the card plays its exit animation.
    property bool windowActive: false

    property string osdTitle: ""
    property string osdIcon: "volume_up"
    property string osdValue: ""
    property string osdSubtitle: ""
    property real osdProgress: 0
    property bool osdShowProgress: true
    property bool osdMuted: false

    // Per-service baseline state so initial async reads never flash a fake OSD.
    property bool sinkSynced: false
    property int lastVolume: -1
    property bool lastMuted: false
    property bool sourceSynced: false
    property bool lastMicMuted: false
    property int lastBrightness: -1
    property bool prefsSynced: false
    property bool lastNightLight: false
    property string lastStyleId: Config.Theme.styleId

    Component.onCompleted: {
        if (QsServices.Volume.sinkReady) {
            lastVolume = QsServices.Volume.percentage;
            lastMuted = QsServices.Volume.effectivelyMuted;
            sinkSynced = true;
        }
        if (QsServices.Volume.sourceReady) {
            lastMicMuted = QsServices.Volume.microphoneMuted;
            sourceSynced = true;
        }
        if (QsServices.Brightness.initialized)
            lastBrightness = QsServices.Brightness.percentage;
        if (Config.Preferences.loaded) {
            lastNightLight = QsServices.DisplayFilter.nightLight;
            lastStyleId = Config.Theme.styleId;
            prefsSynced = true;
        }
    }

    Timer {
        id: hideTimer
        interval: 1200
        onTriggered: root.shouldShowOsd = false
    }

    function show(opts) {
        osdTitle = opts.title ?? "";
        osdIcon = opts.icon ?? "notifications";
        osdValue = opts.value ?? "";
        osdSubtitle = opts.subtitle ?? "";
        osdShowProgress = opts.showProgress === true;
        osdProgress = opts.progress ?? 0;
        osdMuted = opts.muted === true;
        hideTimer.interval = opts.duration ?? (osdShowProgress ? 1200 : 1600);
        shouldShowOsd = true;
        windowActive = true;
        hideTimer.restart();
    }

    function showVolume() {
        const pct = QsServices.Volume.percentage;
        const muted = QsServices.Volume.effectivelyMuted;
        lastVolume = pct;
        lastMuted = muted;
        sinkSynced = true;
        const icon = muted || pct <= 0 ? "volume_off"
            : (pct < 35 ? "volume_down" : "volume_up");
        show({
            title: "Volume",
            icon: icon,
            value: muted ? "Muted" : pct + "%",
            showProgress: true,
            progress: pct / 100,
            muted: muted
        });
    }

    function showBrightness(pct) {
        lastBrightness = pct;
        const icon = pct >= 66 ? "brightness_high"
            : (pct >= 33 ? "brightness_medium" : "brightness_low");
        show({
            title: "Brightness",
            icon: icon,
            value: pct + "%",
            showProgress: true,
            progress: pct / 100,
            muted: false
        });
    }

    Connections {
        target: Config.Preferences

        function onLoadedChanged() {
            if (Config.Preferences.loaded) {
                root.lastNightLight = QsServices.DisplayFilter.nightLight;
                root.lastStyleId = Config.Theme.styleId;
                root.prefsSynced = true;
            }
        }
    }

    // System volume & microphone mute
    Connections {
        target: QsServices.Volume

        function onSinkReadyChanged() {
            if (QsServices.Volume.sinkReady) {
                root.lastVolume = QsServices.Volume.percentage;
                root.lastMuted = QsServices.Volume.effectivelyMuted;
                root.sinkSynced = true;
            } else {
                root.sinkSynced = false;
            }
        }

        function onSourceReadyChanged() {
            if (QsServices.Volume.sourceReady) {
                root.lastMicMuted = QsServices.Volume.microphoneMuted;
                root.sourceSynced = true;
            } else {
                root.sourceSynced = false;
            }
        }

        function onUserVolumeAdjusted() {
            root.showVolume();
        }

        function onVolumeChanged() {
            if (!QsServices.Volume.sinkReady)
                return;
            if (!root.sinkSynced) {
                root.lastVolume = QsServices.Volume.percentage;
                root.lastMuted = QsServices.Volume.effectivelyMuted;
                root.sinkSynced = true;
                return;
            }
            if (QsServices.Volume.percentage !== root.lastVolume)
                root.showVolume();
        }

        function onMutedChanged() {
            if (!QsServices.Volume.sinkReady)
                return;
            if (!root.sinkSynced) {
                root.lastVolume = QsServices.Volume.percentage;
                root.lastMuted = QsServices.Volume.effectivelyMuted;
                root.sinkSynced = true;
                return;
            }
            if (QsServices.Volume.effectivelyMuted !== root.lastMuted)
                root.showVolume();
        }

        function onMicrophoneMutedChanged() {
            const muted = QsServices.Volume.microphoneMuted;
            if (!QsServices.Volume.sourceReady)
                return;
            if (!root.sourceSynced) {
                root.lastMicMuted = muted;
                root.sourceSynced = true;
                return;
            }
            if (muted === root.lastMicMuted)
                return;
            root.lastMicMuted = muted;
            root.show({
                title: "Microphone",
                icon: muted ? "mic_off" : "mic",
                value: muted ? "Muted" : "On",
                subtitle: muted ? "Audio input silenced" : "Audio input active",
                showProgress: false,
                muted: muted
            });
        }
    }

    // Per-track MPRIS volume (Shift+F2 / Shift+F3)
    Connections {
        target: QsServices.Media

        function onVolumeAdjusted(percent) {
            const muted = percent <= 0;
            root.show({
                title: QsServices.Media.displayName || "Media",
                icon: muted ? "volume_off" : "music_note",
                value: percent + "%",
                showProgress: true,
                progress: percent / 100,
                muted: muted
            });
        }
    }

    // Screen brightness
    Connections {
        target: QsServices.Brightness

        function onInitializedChanged() {
            if (QsServices.Brightness.initialized)
                root.lastBrightness = QsServices.Brightness.percentage;
        }

        function onBrightnessAdjusted(percent) {
            root.showBrightness(percent);
        }

        function onPercentageChanged() {
            const pct = QsServices.Brightness.percentage;
            if (!QsServices.Brightness.initialized) {
                root.lastBrightness = pct;
                return;
            }
            if (pct === root.lastBrightness)
                return;
            root.showBrightness(pct);
        }
    }

    // Caffeine (Keep awake)
    Connections {
        target: QsServices.Caffeine

        function onActiveChanged() {
            const active = QsServices.Caffeine.active;
            root.show({
                title: "Keep awake",
                icon: "coffee",
                value: active ? "On" : "Off",
                subtitle: active ? "Screen will stay awake" : "Normal idle timers",
                showProgress: false,
                muted: !active
            });
        }
    }

    // Night Light (hyprsunset)
    Connections {
        target: QsServices.DisplayFilter

        function onNightLightChanged() {
            const active = QsServices.DisplayFilter.nightLight;
            if (!root.prefsSynced) {
                root.lastNightLight = active;
                return;
            }
            if (active === root.lastNightLight)
                return;
            root.lastNightLight = active;
            root.show({
                title: "Night Light",
                icon: "bedtime",
                value: active ? "On" : "Off",
                subtitle: active ? QsServices.DisplayFilter.temperature + " K" : "Neutral display color",
                showProgress: false,
                muted: !active
            });
        }
    }

    // Do Not Disturb
    Connections {
        target: QsServices.Notifications

        function onDoNotDisturbChanged() {
            const dnd = QsServices.Notifications.doNotDisturb;
            root.show({
                title: "Do Not Disturb",
                icon: dnd ? "notifications_off" : "notifications_active",
                value: dnd ? "On" : "Off",
                subtitle: dnd ? "Notification popups silenced" : "Notification popups enabled",
                showProgress: false,
                muted: !dnd
            });
        }
    }

    // Context Profiles (Focus / Gaming / Battery)
    Connections {
        target: QsServices.ContextProfiles

        function onActiveChanged() {
            const id = QsServices.ContextProfiles.active;
            const prof = QsServices.ContextProfiles.activeProfile;
            if (prof) {
                root.show({
                    title: "Profile",
                    icon: prof.icon,
                    value: prof.label,
                    subtitle: QsServices.ContextProfiles.summary(id),
                    showProgress: false,
                    muted: false
                });
            } else {
                root.show({
                    title: "Profile",
                    icon: "tune",
                    value: "Default",
                    subtitle: "Restored previous settings",
                    showProgress: false,
                    muted: true
                });
            }
        }
    }

    // Visual Style (Material / Terminal)
    Connections {
        target: Config.Theme

        function onStyleIdChanged() {
            const id = Config.Theme.styleId;
            if (!root.prefsSynced) {
                root.lastStyleId = id;
                return;
            }
            if (id === root.lastStyleId)
                return;
            root.lastStyleId = id;
            root.show({
                title: "Visual Style",
                icon: "contrast",
                value: Config.Theme.style.displayName,
                subtitle: "Shell, Hyprland and Kitty updated",
                showProgress: false,
                muted: false
            });
        }
    }

    readonly property var focusedScreen: Quickshell.screens.find(
        screen => Hyprland.monitorFor(screen) === Hyprland.focusedMonitor
    ) ?? Quickshell.screens[0] ?? null

    LazyLoader {
        active: root.windowActive

        PanelWindow {
            screen: root.focusedScreen
            anchors.top: true
            margins.top: Config.Theme.barHeight + 12
            exclusiveZone: 0
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "osd"

            implicitHeight: Config.Theme.osdHeight
            implicitWidth: Config.Theme.osdWidth
            color: "transparent"

            mask: Region {}

            QsWidgets.OsdCard {
                anchors.fill: parent
                title: root.osdTitle
                iconName: root.osdIcon
                value: root.osdValue
                subtitle: root.osdSubtitle
                showProgress: root.osdShowProgress
                progress: root.osdProgress
                muted: root.osdMuted
                shown: root.shouldShowOsd
                onExitFinished: root.windowActive = false
            }
        }
    }
}
