import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import ".." as Config
import "../services" as Services
import "../widgets" as Widgets

Scope {
    id: root

    property bool active: false
    property var targetMonitor: null
    property var bindings: []
    property string searchText: ""
    property string loadError: ""
    property bool loading: false
    property var previousToplevel: null

    readonly property var filteredBindings: {
        const query = normalize(searchText);
        const result = bindings.map(binding => formatBinding(binding));
        result.sort((a, b) => a.category.localeCompare(b.category)
            || a.action.localeCompare(b.action)
            || a.shortcut.localeCompare(b.shortcut));
        if (!query)
            return result;
        return result.filter(binding => normalize(
            `${binding.shortcut} ${binding.category} ${binding.action}`
        ).includes(query));
    }

    function normalize(value) {
        return (value ?? "").toString().normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "").toLocaleLowerCase().trim();
    }

    function modifierNames(mask) {
        const names = [];
        if (mask & (1 << 2)) names.push("Ctrl");
        if (mask & (1 << 6)) names.push("Super");
        if (mask & (1 << 0)) names.push("Shift");
        if (mask & (1 << 3)) names.push("Alt");
        if (mask & (1 << 1)) names.push("Caps");
        if (mask & (1 << 4)) names.push("Mod2");
        if (mask & (1 << 5)) names.push("Mod3");
        if (mask & (1 << 7)) names.push("Mod5");
        return names;
    }

    function displayKey(binding) {
        let key = (binding.key ?? "").toString();
        if (!key && binding.keycode)
            key = `Keycode ${binding.keycode}`;
        const substitutions = {
            "return": "Enter",
            "escape": "Esc",
            "tab": "Tab",
            "slash": "/",
            "keycode 49": "' / `",
            "left": "←",
            "right": "→",
            "up": "↑",
            "down": "↓",
            "mouse:272": "Mouse 1",
            "mouse:273": "Mouse 2",
            "mouse_up": "Scroll ↑",
            "mouse_down": "Scroll ↓",
            "xf86audioraisevolume": "Vol +",
            "xf86audiolowervolume": "Vol −",
            "xf86audiomute": "Mute",
            "xf86audiomicmute": "Mic Mute",
            "xf86monbrightnessup": "Brightness +",
            "xf86monbrightnessdown": "Brightness −",
            "xf86audionext": "Next Track",
            "xf86audioprev": "Prev Track",
            "xf86audioplay": "Play",
            "xf86audiopause": "Pause"
        };
        return (substitutions[key.toLowerCase()] ?? key) || "Unknown key";
    }

    function categoryFor(binding, description) {
        if (description.includes(":"))
            return description.slice(0, description.indexOf(":")).trim();

        const dispatcher = (binding.dispatcher ?? "").toString().toLowerCase();
        if (["workspace", "movetoworkspace", "togglespecialworkspace"].includes(dispatcher))
            return "Workspaces";
        if (["movefocus", "movewindow", "resizeactive", "fullscreen", "togglefloating",
                "togglesplit", "killactive", "closewindow", "pseudo"].includes(dispatcher))
            return "Windows";
        if (dispatcher === "exec") {
            const command = (binding.arg ?? "").toString().toLowerCase();
            if (command.includes("playerctl") || command.includes("volume")
                    || command.includes("brightness") || command.includes("wpctl"))
                return "Media and controls";
            if (command.includes("screenshot") || command.includes("wallpaper")
                    || command.includes("clipboard"))
                return "QuickShell";
            return "Apps and system";
        }
        return "System";
    }

    function actionFor(binding, description) {
        if (description)
            return description.includes(":")
                ? description.slice(description.indexOf(":") + 1).trim()
                : description;

        const dispatcher = (binding.dispatcher ?? "").toString().toLowerCase();
        const arg = (binding.arg ?? "").toString();
        const ipcAction = arg.match(/(?:qs|quickshell)\s+ipc\s+call\s+shell\s+([\w]+)/i);
        if (ipcAction) {
            const labels = {
                toggleLauncher: "Toggle launcher",
                toggleLogout: "Toggle session menu",
                toggleClipboardHistory: "Toggle clipboard history",
                screenshotRegion: "Capture a screen region",
                screenshotWindow: "Capture a window",
                toggleWallpaper: "Toggle wallpaper picker",
                toggleWallhaven: "Toggle Wallhaven",
                toggleNotificationCenter: "Toggle notifications",
                increaseVolume: "Increase volume",
                decreaseVolume: "Decrease volume",
                toggleMute: "Toggle audio mute",
                increaseMediaVolume: "Increase media volume",
                decreaseMediaVolume: "Decrease media volume",
                mediaPlayPause: "Play/pause media",
                mediaNext: "Next track",
                mediaPrevious: "Previous track",
                increaseBrightness: "Increase brightness",
                decreaseBrightness: "Decrease brightness",
                toggleKeybindCheatsheet: "Toggle shortcut cheatsheet",
                toggleSettings: "Open settings",
                toggleLeftSidebar: "Toggle AI assistant sidebar",
                toggleShortcutHub: "Toggle quick shortcuts",
                toggleVolumeMixer: "Toggle volume mixer",
                toggleDoNotDisturb: "Toggle Do Not Disturb",
                toggleColorMode: "Toggle light/dark mode",
                setColorScheme: "Set color scheme",
                setStyle: "Set visual style",
                cycleStyle: "Cycle visual style",
                toggleScreenRecording: "Start/stop screen recording",
                toggleBrowserChooser: "Toggle browser chooser",
                openBrowserChooser: "Choose a browser for a link",
                toggleGoogleDrive: "Toggle Google Drive accounts",
                toggleProfile: "Toggle a context profile",
                clearProfile: "Turn off the context profile",
                toggleCaffeine: "Keep awake on/off",
                toggleNightLight: "Night light on/off"
            };
            return labels[ipcAction[1]] ?? `QuickShell action: ${ipcAction[1]}`;
        }

        if (dispatcher === "exec") {
            const command = arg.replace(/^\s*(?:exec|exec-once)\s*/, "").trim();
            if (/^kitty(?:\s|$)/i.test(command)) return "Open terminal";
            if (/^dolphin(?:\s|$)/i.test(command)) return "Open file manager";
            if (/^firefox(?:\s|$)/i.test(command)) return "Open browser";
            if (/playerctl\s+next/i.test(command)) return "Next track";
            if (/playerctl\s+previous/i.test(command)) return "Previous track";
            if (/playerctl\s+play-pause/i.test(command)) return "Play/pause media";
            if (/playerctl\s+volume/i.test(command)) return "Adjust media volume";
            if (/wpctl\s+set-mute/i.test(command)) return "Toggle microphone mute";
            if (/wpctl\s+set-volume/i.test(command)) return "Adjust system volume";
            if (/brightness/i.test(command)) return "Adjust brightness";
            return `Run: ${command}`;
        }

        const dispatcherLabels = {
            movefocus: "Focus window",
            movewindow: "Move window",
            resizeactive: "Resize window",
            workspace: "Switch to workspace",
            movetoworkspace: "Move window to workspace",
            fullscreen: "Toggle fullscreen",
            togglefloating: "Toggle floating window",
            togglesplit: "Toggle split",
            killactive: "Close window",
            closewindow: "Close window",
            pseudo: "Toggle pseudo mode",
            exit: "Exit Hyprland"
        };
        const label = dispatcherLabels[dispatcher] ?? dispatcher;
        return arg ? `${label}: ${arg}` : label || "Compositor action";
    }

    function formatBinding(binding) {
        const description = (binding.description ?? "").toString().trim();
        const modifiers = modifierNames(Number(binding.modmask ?? 0));
        const key = displayKey(binding);
        if (key)
            modifiers.push(key);
        return {
            shortcut: modifiers.join(" + ") || key,
            category: categoryFor(binding, description),
            action: actionFor(binding, description)
        };
    }

    function toggle(monitor) {
        if (active) {
            close();
            return;
        }

        Services.WindowControl.closeOverlays();

        // Keep the compositor window that had keyboard focus before the
        // layer-shell panel takes it. Reopening during the short close delay
        // should keep the original target instead of remembering the panel.
        if (!restoreFocusTimer.running)
            previousToplevel = Hyprland.activeToplevel;
        restoreFocusTimer.stop();
        targetMonitor = monitor ?? Hyprland.focusedMonitor;
        searchText = "";
        loadError = "";
        bindings = [];
        loading = true;
        active = true;
        if (!bindingsProcess.running)
            bindingsProcess.running = true;
    }

    function close() {
        if (!active)
            return;
        active = false;
        targetMonitor = null;
        searchText = "";
        bindings = [];
        loading = false;
        restoreFocusTimer.restart();
    }

    function restorePreviousWindowFocus() {
        const toplevel = previousToplevel;
        previousToplevel = null;
        if (!toplevel || active)
            return;
        toplevel.wayland?.activate();
    }

    Connections {
        target: Services.WindowControl
        function onOverlaysClosed() {
            root.close();
        }
    }

    Timer {
        id: restoreFocusTimer
        interval: 80
        repeat: false
        onTriggered: root.restorePreviousWindowFocus()
    }

    Process {
        id: bindingsProcess
        command: ["hyprctl", "-j", "binds"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.active)
                    return;
                root.loading = false;
                try {
                    const parsed = JSON.parse(text);
                    root.bindings = parsed.filter(binding => binding.key || binding.keycode);
                    if (root.bindings.length === 0)
                        root.loadError = "Hyprland returned no shortcuts.";
                } catch (error) {
                    root.loadError = "Could not read Hyprland shortcuts.";
                    console.warn("[KeybindCheatsheet] Could not parse hyprctl binds:", error);
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            root.loading = false;
            if (exitCode !== 0 && root.active) {
                root.loadError = "Could not query Hyprland binds.";
                console.warn("[KeybindCheatsheet] hyprctl binds failed with code", exitCode);
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            Item {
                id: screenDelegate
                required property var modelData

                LazyLoader {
                    id: screenLoader
                    activeAsync: root.active
                        && Hyprland.monitorFor(screenDelegate.modelData) === root.targetMonitor

                    PanelWindow {
                        id: cheatsheetWindow
                        screen: screenDelegate.modelData
                        color: "transparent"
                        focusable: true
                        exclusionMode: ExclusionMode.Ignore
                        exclusiveZone: 0
                        WlrLayershell.layer: WlrLayer.Overlay
                        WlrLayershell.namespace: "quickshell:keybind-cheatsheet"
                        WlrLayershell.keyboardFocus: root.active
                            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

                        anchors {
                            top: true
                            bottom: true
                            left: true
                            right: true
                        }

                        Component.onCompleted: Qt.callLater(() => searchField.forceActiveFocus())

                        Widgets.FocusDismissBehavior {
                            window: cheatsheetWindow
                            dismissAction: () => root.close()
                        }

                        contentItem {
                            focus: root.active
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    root.close();
                                    event.accepted = true;
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.close()
                        }

                        Widgets.SurfaceCard {
                            id: card
                            anchors.centerIn: parent
                            width: Math.max(1, Math.min(parent.width - 32, 820))
                            height: Math.max(1, Math.min(parent.height - 32, 760))
                            z: 1
                            surfaceColor: Config.Theme.colBg
                            cornerRadius: Config.Theme.radiusFloating

                            Widgets.SurfaceShadow {}

                            MouseArea {
                                anchors.fill: parent
                                onClicked: mouse => mouse.accepted = true
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 20
                                spacing: Config.Theme.spaceMd
                                RowLayout {
                                    Layout.fillWidth: true

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            text: "Hyprland shortcuts"
                                            color: Config.Theme.colFg
                                            font.family: Config.Theme.fontFamilyDisplay
                                            font.pixelSize: Config.Theme.fontSizeLarge
                                            font.variableAxes: Config.Theme.fontAxesDisplay
                                            font.weight: Config.Theme.fontWeightStrong
                                        }

                                        Text {
                                            text: `${root.filteredBindings.length} shortcuts · Esc to close`
                                            color: Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }
                                    }

                                    Widgets.IconButton {
                                        iconName: "close"
                                        Accessible.name: "Close shortcut cheatsheet"
                                        onClicked: root.close()
                                    }
                                }

                                Widgets.ThemedTextField {
                                    id: searchField
                                    Layout.fillWidth: true
                                    placeholderText: "Search shortcut or action..."
                                    horizontalTextPadding: 10
                                    selectByMouse: true
                                    activeFocusOnTab: true

                                    onTextChanged: root.searchText = text
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Escape) {
                                            root.close();
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Down
                                                   && shortcutList.count > 0) {
                                            shortcutList.currentIndex = 0;
                                            shortcutList.forceActiveFocus();
                                            event.accepted = true;
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: Config.Theme.radiusCard
                                    color: Config.Theme.colPanel
                                    clip: true

                                    ListView {
                                        id: shortcutList
                                        anchors.fill: parent
                                        anchors.margins: Config.Theme.spaceSm
                                        clip: true
                                        spacing: 2
                                        model: root.filteredBindings
                                        activeFocusOnTab: true
                                        keyNavigationEnabled: true
                                        currentIndex: -1

                                        delegate: Item {
                                            required property var modelData
                                            required property int index
                                            width: shortcutList.width
                                            readonly property bool categoryHeader: index === 0
                                                || root.filteredBindings[index - 1]?.category
                                            !== modelData.category
                                            height: 52 + (categoryHeader ? 30 : 0)

                                            Text {
                                                visible: parent.categoryHeader
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.leftMargin: Config.Theme.spaceSm
                                                text: modelData.category
                                                color: Config.Theme.colHighlight
                                                font.family: Config.Theme.fontFamily
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                                font.weight: Config.Theme.fontWeightStrong
                                                verticalAlignment: Text.AlignVCenter
                                            }

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                height: 48
                                                radius: Config.Theme.radiusControl
                                                color: shortcutList.currentIndex === index
                                                    ? Config.Theme.selectionFill(Config.Theme.colHighlightContainer)
                                                    : rowMouse.containsMouse
                                                        ? Config.Theme.colSurface : "transparent"

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: Config.Theme.spaceMd
                                                    spacing: Config.Theme.spaceMd
                                                    Text {
                                                        Layout.minimumWidth: 0
                                                        Layout.preferredWidth: Math.min(250, shortcutList.width * 0.42)
                                                        text: modelData.shortcut
                                                        color: Config.Theme.onSelection(shortcutList.currentIndex === index
                                                            ? Config.Theme.colOnHighlightContainer
                                                            : Config.Theme.colFg, shortcutList.currentIndex === index)
                                                        font.family: Config.Theme.fontFamily
                                                        font.pixelSize: Config.Theme.fontSizeSmall
                                                        font.weight: Config.Theme.fontWeightStrong
                                                        elide: Text.ElideRight
                                                        verticalAlignment: Text.AlignVCenter
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.action
                                                        color: Config.Theme.onSelection(shortcutList.currentIndex === index
                                                            ? Config.Theme.colOnHighlightContainer
                                                            : Config.Theme.colTextSec, shortcutList.currentIndex === index)
                                                        font.family: Config.Theme.fontFamily
                                                        font.weight: Config.Theme.fontWeight
                                                        font.pixelSize: Config.Theme.fontSizeSmall
                                                        elide: Text.ElideRight
                                                        verticalAlignment: Text.AlignVCenter
                                                    }
                                                }

                                                MouseArea {
                                                    id: rowMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    onEntered: shortcutList.currentIndex = index
                                                    onClicked: shortcutList.forceActiveFocus()
                                                }
                                            }
                                        }

                                        ScrollBar.vertical: Widgets.ThemeScrollBar { policy: ScrollBar.AsNeeded }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        visible: root.loadError !== ""
                                            || root.loading
                                            || (root.bindings.length > 0
                                                && root.filteredBindings.length === 0)

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.loadError || (root.loading
                                                ? "Loading shortcuts..."
                                                : "No shortcuts match the search.")
                                            color: Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSize
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
