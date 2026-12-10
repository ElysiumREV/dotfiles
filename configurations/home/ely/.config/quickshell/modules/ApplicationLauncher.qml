import ".." as Config
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import "../services" as Services
import "../widgets" as Widgets
import "./Calculator.js" as Calculator

PanelWindow {
    id: root

    required property var targetScreen
    property bool keepVisible: false
    property var indexedApplications: []
    property int selectedIndex: 0
    property string searchText: ""
    property string appliedSearchText: ""
    property bool keyboardNavigationActive: false
    readonly property bool requestedVisible: Services.WindowControl.launcherVisible
        && Hyprland.monitorFor(targetScreen) === Services.WindowControl.launcherMonitor

    color: "transparent"
    screen: targetScreen
    visible: requestedVisible || keepVisible
    focusable: requestedVisible
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: requestedVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Widgets.FocusDismissBehavior {
        window: root
        active: root.requestedVisible
        dismissAction: () => root.closeLauncher()
    }

    function refreshApplications() {
        const entries = DesktopEntries.applications.values ?? [];
        const applications = entries.filter(entry => !entry.noDisplay && entry.name)
            .sort((a, b) => a.name.localeCompare(b.name));
        root.indexedApplications = applications.map(entry => ({
            entry: entry,
            id: entry.id || entry.name,
            name: root.normalizeSearchText(entry.name),
            genericName: root.normalizeSearchText(entry.genericName),
            comment: root.normalizeSearchText(entry.comment),
            keywords: (entry.keywords ?? []).map(keyword => root.normalizeSearchText(keyword))
        }));
    }

    function normalizeSearchText(value) {
        return (value ?? "").toString().normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "").toLocaleLowerCase().trim();
    }

    function scoreField(field, token, weight) {
        if (!field)
            return 0;
        if (field === token)
            return weight + 120;
        if (field.startsWith(token))
            return weight + 100;
        if (field.split(/[\s._-]+/).some(word => word.startsWith(token)))
            return weight + 80;

        const position = field.indexOf(token);
        if (position >= 0)
            return weight + 60 - Math.min(position, 40);

        // Subsequence matching tolerates small gaps, e.g. "ffx" -> "Firefox".
        let cursor = 0;
        let gaps = 0;
        for (const character of token) {
            const next = field.indexOf(character, cursor);
            if (next < 0)
                return 0;
            gaps += next - cursor;
            cursor = next + 1;
        }
        return weight + Math.max(1, 30 - gaps);
    }

    // Special modes:
    //   ": action"  -> quick shell actions (command palette)
    //   "> command" -> run a shell command
    //   math expr   -> calculator ("2+2*3", "15% * 80", "sqrt(2)")
    readonly property string trimmedSearch: searchText.replace(/^\s+/, "")
    readonly property bool paletteMode: trimmedSearch.startsWith(":")
    readonly property string paletteQuery: paletteMode ? normalizeSearchText(trimmedSearch.slice(1)) : ""
    readonly property bool commandMode: trimmedSearch.startsWith(">")
    readonly property string commandText: commandMode ? trimmedSearch.slice(1).trim() : ""
    readonly property var calcValue: (commandMode || paletteMode) ? null : Calculator.evaluate(searchText)
    readonly property string calcText: calcValue === null ? "" : Calculator.format(calcValue)
    readonly property string specialKind: commandMode ? "command" : (calcValue !== null ? "calc" : "")
    property bool specialSelected: false
    onSpecialKindChanged: specialSelected = specialKind !== ""

    readonly property var paletteCommands: [
        {
            cmd: "settings",
            title: "Open Settings",
            description: "Appearance, bar, shell and network preferences",
            icon: "settings",
            keywords: "preferences config theme matugen",
            run: monitor => Services.WindowControl.openSettings(monitor)
        },
        {
            cmd: "dark",
            title: "Dark mode",
            description: Config.Preferences.theme.mode === "dark" ? "Currently active" : "Switch Matugen palette to dark mode",
            icon: "bedtime",
            keywords: "theme color mode night",
            run: () => Services.WallpaperManager.setColorMode("dark")
        },
        {
            cmd: "light",
            title: "Light mode",
            description: Config.Preferences.theme.mode === "light" ? "Currently active" : "Switch Matugen palette to light mode",
            icon: "brightness_high",
            keywords: "theme color mode day paper",
            run: () => Services.WallpaperManager.setColorMode("light")
        },
        {
            cmd: "style",
            title: "Cycle visual style",
            description: "Current: " + Config.Theme.style.displayName + " (Material / Terminal)",
            icon: "contrast",
            keywords: "material terminal theme appearance",
            run: () => Services.StyleControl.cycle()
        },
        {
            cmd: "material",
            title: "Material style",
            description: Config.Theme.styleId === "material" ? "Currently active" : "Switch visual style to Material",
            icon: "contrast",
            keywords: "style theme rounded",
            run: () => Services.StyleControl.setStyle("material")
        },
        {
            cmd: "terminal",
            title: "Terminal style",
            description: Config.Theme.styleId === "terminal" ? "Currently active" : "Switch visual style to Terminal",
            icon: "terminal",
            keywords: "style theme tui square",
            run: () => Services.StyleControl.setStyle("terminal")
        },
        {
            cmd: "wallpaper",
            title: "Choose wallpaper",
            description: "Pick from local wallpapers folder",
            icon: "wallpaper",
            keywords: "background image picker",
            run: monitor => Services.WindowControl.openWallpaper(monitor)
        },
        {
            cmd: "wallhaven",
            title: "Search Wallhaven",
            description: "Browse and download wallpapers online",
            icon: "travel_explore",
            keywords: "background online download",
            run: monitor => Services.WindowControl.openWallhaven(monitor)
        },
        {
            cmd: "caffeine",
            title: "Toggle Keep awake",
            description: Services.Caffeine.active ? "Currently On (click/Enter to turn off)" : "Prevent dimming, lock and suspend",
            icon: "coffee",
            keywords: "awake idle inhibitor",
            run: () => Services.Caffeine.toggle()
        },
        {
            cmd: "night",
            title: "Toggle Night Light",
            description: Services.DisplayFilter.nightLight
                ? "Currently On (" + Services.DisplayFilter.temperature + " K)"
                : "Warm display color temperature (" + Services.DisplayFilter.temperature + " K)",
            icon: "bedtime",
            keywords: "sunset warm blue light hyprsunset",
            run: () => Services.DisplayFilter.toggleNightLight()
        },
        {
            cmd: "dnd",
            title: "Toggle Do Not Disturb",
            description: Services.Notifications.doNotDisturb ? "Currently On (popups silenced)" : "Silence notification popups",
            icon: "notifications_off",
            keywords: "notifications mute quiet",
            run: () => { Services.Notifications.doNotDisturb = !Services.Notifications.doNotDisturb; }
        },
        {
            cmd: "focus",
            title: "Focus profile",
            description: Services.ContextProfiles.active === "focus" ? "Currently active (turn off)" : Services.ContextProfiles.summary("focus"),
            icon: "center_focus_strong",
            keywords: "profile work study dnd",
            run: () => Services.ContextProfiles.toggle("focus")
        },
        {
            cmd: "gaming",
            title: "Gaming profile",
            description: Services.ContextProfiles.active === "gaming" ? "Currently active (turn off)" : Services.ContextProfiles.summary("gaming"),
            icon: "sports_esports",
            keywords: "profile performance game",
            run: () => Services.ContextProfiles.toggle("gaming")
        },
        {
            cmd: "battery",
            title: "Battery profile",
            description: Services.ContextProfiles.active === "battery" ? "Currently active (turn off)" : Services.ContextProfiles.summary("battery"),
            icon: "battery_saver",
            keywords: "profile power saver eco",
            run: () => Services.ContextProfiles.toggle("battery")
        },
        {
            cmd: "record",
            title: "Toggle screen recording",
            description: Services.ScreenRecorder.recording ? "Stop active recording" : "Start recording screen or window",
            icon: "videocam",
            keywords: "screen video capture",
            run: () => Services.ScreenRecorder.toggle()
        },
        {
            cmd: "clipboard",
            title: "Clipboard history",
            description: "Browse recently copied items",
            icon: "content_paste",
            keywords: "copy paste history",
            run: monitor => Services.WindowControl.toggleClipboardHistory(monitor)
        },
        {
            cmd: "mixer",
            title: "Volume mixer",
            description: "Open per-application audio controls",
            icon: "volume_up",
            keywords: "audio sound pipewire",
            run: monitor => Services.Notifications.toggleCenter(monitor, "volume")
        },
        {
            cmd: "shortcuts",
            title: "Shortcut hub",
            description: "Open quick shortcuts and profiles tab",
            icon: "bolt",
            keywords: "hub quick actions",
            run: monitor => Services.Notifications.toggleCenter(monitor, "shortcuts")
        },
        {
            cmd: "reload",
            title: "Reload Hyprland",
            description: "Run hyprctl reload config-only",
            icon: "refresh",
            keywords: "hyprland config refresh",
            run: () => Quickshell.execDetached(["hyprctl", "reload", "config-only"])
        },
        {
            cmd: "lock",
            title: "Lock screen",
            description: "Lock the current session via loginctl",
            icon: "lock",
            keywords: "hyprlock session",
            run: () => Quickshell.execDetached(["loginctl", "lock-session"])
        },
        {
            cmd: "logout",
            title: "Power & session menu",
            description: "Lock, logout, suspend, reboot or shutdown",
            icon: "power_settings_new",
            keywords: "shutdown reboot suspend poweroff wlogout",
            run: () => Services.WindowControl.toggleLogout()
        }
    ]

    readonly property var filteredPaletteCommands: {
        if (!root.paletteMode)
            return [];
        const tokens = root.paletteQuery.split(/\s+/).filter(Boolean);
        if (tokens.length === 0)
            return root.paletteCommands;
        const ranked = [];
        for (const item of root.paletteCommands) {
            const cmdNorm = root.normalizeSearchText(item.cmd);
            const titleNorm = root.normalizeSearchText(item.title);
            const descNorm = root.normalizeSearchText(item.description);
            const kwNorm = root.normalizeSearchText(item.keywords);
            let relevance = 0;
            let matches = true;
            for (const token of tokens) {
                const best = Math.max(
                    root.scoreField(cmdNorm, token, 600),
                    root.scoreField(titleNorm, token, 450),
                    root.scoreField(kwNorm, token, 250),
                    root.scoreField(descNorm, token, 120)
                );
                if (best === 0) {
                    matches = false;
                    break;
                }
                relevance += best;
            }
            if (matches)
                ranked.push({ item: item, relevance: relevance });
        }
        ranked.sort((a, b) => b.relevance - a.relevance);
        return ranked.map(entry => entry.item);
    }

    readonly property var activeResults: root.paletteMode ? root.filteredPaletteCommands : root.filteredApplications

    function runPaletteSelected() {
        const item = filteredPaletteCommands[selectedIndex];
        if (!item)
            return;
        const monitor = Hyprland.monitorFor(targetScreen);
        closeLauncher();
        if (typeof item.run === "function")
            item.run(monitor);
    }

    function runSpecial(inTerminal) {
        if (specialKind === "calc") {
            Quickshell.clipboardText = calcText;
            closeLauncher();
        } else if (specialKind === "command" && commandText !== "") {
            const command = commandText;
            closeLauncher();
            if (inTerminal) {
                // kitty keeps the window open after the command (--hold).
                Quickshell.execDetached(["kitty", "--hold", "sh", "-c", command]);
            } else {
                // Runs in the background; a failure is reported with its last output lines.
                Quickshell.execDetached(["sh", "-c",
                    'out=$(sh -c "$1" 2>&1) || notify-send -a Launcher -i dialog-error "Command failed: $1" "$(printf %s "$out" | tail -n 3)"',
                    "launcher-command", command]);
            }
        }
    }

    readonly property var filteredApplications: {
        if (root.commandMode || root.paletteMode)
            return [];
        // Depend on usage changes only while usage-based ordering is enabled.
        const prioritizeUsage = Config.Preferences.launcher.prioritizeUsage;
        const usageRevision = prioritizeUsage ? Services.ApplicationUsage.revision : 0;
        const tokens = root.normalizeSearchText(root.appliedSearchText).split(/\s+/).filter(Boolean);
        const ranked = [];

        for (const item of root.indexedApplications) {
            let relevance = 0;
            let matches = true;

            for (const token of tokens) {
                let best = Math.max(
                    root.scoreField(item.name, token, 500),
                    root.scoreField(item.genericName, token, 300),
                    root.scoreField(item.comment, token, 150)
                );
                for (const keyword of item.keywords)
                    best = Math.max(best, root.scoreField(keyword, token, 250));
                if (best === 0) {
                    matches = false;
                    break;
                }
                relevance += best;
            }

            if (!matches)
                continue;
            ranked.push({
                entry: item.entry,
                name: item.name,
                relevance: relevance,
                usageCount: prioritizeUsage ? Services.ApplicationUsage.countFor(item.id) : 0,
                lastUsed: prioritizeUsage ? Services.ApplicationUsage.lastUsedFor(item.id) : 0
            });
        }

        ranked.sort((a, b) => {
            if (a.relevance !== b.relevance)
                return b.relevance - a.relevance;
            if (a.usageCount !== b.usageCount)
                return b.usageCount - a.usageCount;
            if (a.lastUsed !== b.lastUsed)
                return b.lastUsed - a.lastUsed;
            return a.name.localeCompare(b.name);
        });
        return ranked.map(item => item.entry);
    }

    function openLauncher() {
        refreshApplications();
        searchText = "";
        appliedSearchText = "";
        selectedIndex = 0;
        keyboardNavigationActive = true;
        Services.WindowControl.openLauncher(Hyprland.monitorFor(targetScreen));
    }

    function closeLauncher() {
        searchDebounce.stop();
        searchText = "";
        appliedSearchText = "";
        selectedIndex = 0;
        keyboardNavigationActive = false;
        Services.WindowControl.launcherVisible = false;
        Services.WindowControl.launcherMonitor = null;
    }

    function syncRequestedVisibility() {
        if (requestedVisible) {
            keyboardNavigationActive = true;
            Qt.callLater(() => {
                if (root.requestedVisible)
                    searchField.forceActiveFocus();
            });
        } else {
            searchDebounce.stop();
            searchText = "";
            appliedSearchText = "";
            selectedIndex = 0;
            keyboardNavigationActive = false;
        }
    }

    onRequestedVisibleChanged: syncRequestedVisibility()

    Timer {
        id: searchDebounce
        interval: 80
        repeat: false
        onTriggered: {
            root.appliedSearchText = root.searchText;
            root.selectedIndex = 0;
        }
    }

    function launchSelected() {
        if (paletteMode) {
            runPaletteSelected();
            return;
        }
        // Enter pressed right after typing: apply the pending query first,
        // otherwise the results of the previous query would be launched.
        if (searchDebounce.running) {
            searchDebounce.stop();
            appliedSearchText = searchText;
        }
        const entry = filteredApplications[selectedIndex];
        if (!entry)
            return;
        Services.ApplicationUsage.record(entry.id || entry.name);
        closeLauncher();
        entry.execute();
    }

    Component.onCompleted: {
        refreshApplications();
        syncRequestedVisibility();
    }
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { root.refreshApplications(); }
    }

    Rectangle {
        anchors.fill: parent
        enabled: root.requestedVisible
        // The end-4 overview leaves the desktop visible and presents search as
        // a floating surface. A full-screen translucent scrim made compositor
        // blur behind this layer much more noticeable than the launcher itself.
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            enabled: root.requestedVisible
            onClicked: root.closeLauncher()
        }

        Rectangle {
            id: card
            Widgets.SurfaceShadow {}
            width: Math.max(1, Math.min(560, parent.width - 40))
            height: Math.max(1, Math.min(560, parent.height - 64))
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: Math.max(0, Math.min(64, (parent.height - card.height) / 2))
            }
            radius: Config.Theme.radiusFloating
            color: Config.Theme.colBg
            opacity: root.requestedVisible ? 1 : 0
            scale: root.requestedVisible ? 1 : 0.96
            border.width: Config.Theme.borderWidth
            border.color: Config.Theme.alpha(Config.Theme.colTextSec, 0.28)

            Behavior on opacity {
                NumberAnimation {
                    duration: Config.Theme.motionEnter
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Config.Theme.curveEnter
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Config.Theme.motionEnter
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Config.Theme.curveSpatialDefault
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.requestedVisible
                onClicked: mouse => mouse.accepted = true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: Config.Icons.glyph(root.paletteMode ? "bolt" : "apps")
                        font.family: Config.Icons.familyFor(text)
                        font.pixelSize: Config.Theme.iconSizeXl
                        color: Config.Theme.colHighlight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.paletteMode ? "Quick Commands" : "Applications"
                        color: Config.Theme.colFg
                        font.family: Config.Theme.fontFamilyDisplay
                        font.pixelSize: Config.Theme.fontSizeLarge
                        font.variableAxes: Config.Theme.fontAxesDisplay
                        font.weight: Config.Theme.fontWeightStrong
                    }
                    Text {
                        text: "ESC"
                        color: Config.Theme.colTextSec
                        font.family: Config.Theme.fontFamily
                        font.weight: Config.Theme.fontWeight
                        font.pixelSize: Config.Theme.fontSizeSmall
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    radius: Config.Theme.radiusField
                    color: Config.Theme.fieldFill(0.10)
                    border.width: searchField.activeFocus ? 1 : 0
                    border.color: Config.Theme.colHighlight

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            text: Config.Icons.glyph("search")
                            font.family: Config.Icons.familyFor(text)
                            font.pixelSize: Config.Theme.iconSizeMd
                            color: Config.Theme.colTextSec
                        }
                        Widgets.ThemedTextField {
                            id: searchField
                            Layout.fillWidth: true
                            text: root.searchText
                            onTextChanged: {
                                root.searchText = text;
                                // Typing puts the selection back on the calculator/command result.
                                root.specialSelected = root.specialKind !== "";
                                root.selectedIndex = 0;
                                searchDebounce.restart();
                            }
                            onTextEdited: {
                                root.keyboardNavigationActive = true;
                                root.selectedIndex = 0;
                                Qt.callLater(() => {
                                    if (root.requestedVisible && searchField.activeFocus)
                                        appList.positionViewAtIndex(0, ListView.Beginning);
                                });
                            }
                            onActiveFocusChanged: {
                                root.keyboardNavigationActive = activeFocus;
                            }
                            placeholderText: "Search apps, :actions, >shell, or math…"
                            flat: true
                            horizontalTextPadding: 6
                            selectByMouse: true

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    root.closeLauncher();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Down) {
                                    root.keyboardNavigationActive = true;
                                    if (root.specialSelected) {
                                        // From the special result into the applications.
                                        if (root.activeResults.length > 0) {
                                            root.specialSelected = false;
                                            root.selectedIndex = 0;
                                        }
                                    } else {
                                        root.selectedIndex = Math.min(root.selectedIndex + 1,
                                            Math.max(0, root.activeResults.length - 1));
                                    }
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Up) {
                                    root.keyboardNavigationActive = true;
                                    if (!root.specialSelected && root.selectedIndex === 0 && root.specialKind !== "")
                                        root.specialSelected = true;
                                    else
                                        root.selectedIndex = Math.max(0, root.selectedIndex - 1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    if (root.specialSelected)
                                        root.runSpecial((event.modifiers & Qt.ShiftModifier) !== 0);
                                    else
                                        root.launchSelected();
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }

                // Calculator result or "> command"
                Rectangle {
                    Layout.fillWidth: true
                    visible: root.specialKind !== ""
                    implicitHeight: 56
                    radius: Config.Theme.radiusCard
                    color: root.specialSelected
                        ? Config.Theme.selectionFill(Config.Theme.alpha(Config.Theme.colHighlight, 0.16))
                        : (specialMouse.containsMouse ? Config.Theme.alpha(Config.Theme.colTextSec, 0.08) : "transparent")
                    border.width: Config.Theme.borderWidth
                    border.color: root.specialSelected
                        ? Config.Theme.alpha(Config.Theme.colHighlight, 0.5)
                        : Config.Theme.alpha(Config.Theme.colTextSec, 0.18)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Config.Theme.spaceMd
                        anchors.rightMargin: 14
                        spacing: Config.Theme.spaceMd

                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: Config.Theme.radiusControl
                            color: Config.Theme.colHighlightContainer

                            Text {
                                anchors.centerIn: parent
                                text: Config.Icons.glyph(root.specialKind === "command" ? "terminal" : "calculate")
                                color: Config.Theme.colOnHighlightContainer
                                font.family: Config.Icons.familyFor(text)
                                font.pixelSize: Config.Theme.iconSizeMd
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: root.specialKind === "command"
                                    ? (root.commandText !== "" ? root.commandText : "Type a command after >")
                                    : "= " + root.calcText
                                color: Config.Theme.onSelection(Config.Theme.colFg, root.specialSelected)
                                font.family: Config.Theme.fontFamily
                                font.pixelSize: root.specialKind === "calc" ? Config.Theme.fontSizeLarge : Config.Theme.fontSize
                                font.weight: (root.specialKind === "calc") ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.specialKind === "command"
                                    ? "↵ run in the background     ⇧↵ run in a terminal"
                                    : "↵ copy the result"
                                color: Config.Theme.onSelection(Config.Theme.colTextSec, root.specialSelected)
                                font.family: Config.Theme.fontFamily
                                font.weight: Config.Theme.fontWeight
                                font.pixelSize: Config.Theme.fontSizeSmall
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: specialMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.runSpecial(false)
                    }
                }

                ListView {
                    id: appList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.activeResults
                    currentIndex: root.selectedIndex
                    spacing: Config.Theme.spaceXs
                    onCurrentIndexChanged: {
                        if (root.keyboardNavigationActive && currentIndex >= 0)
                            positionViewAtIndex(currentIndex, ListView.Contain);
                    }
                    // One selection highlight that slides between rows (same
                    // motion as the ArchMenu tab indicator); the rows themselves
                    // stay transparent when selected
                    highlightFollowsCurrentItem: false
                    highlight: Rectangle {
                        width: appList.width
                        height: appList.currentItem?.height ?? 0
                        y: appList.currentItem?.y ?? 0
                        radius: Config.Theme.radiusCard
                        visible: appList.currentItem !== null && !root.specialSelected
                        color: Config.Theme.selectionFill(Config.Theme.alpha(Config.Theme.colHighlight, 0.16))

                        Behavior on y {
                            NumberAnimation {
                                duration: Math.round(Config.Theme.motionFast * 1.3)
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Config.Theme.curveEnter
                            }
                        }
                    }
                    ScrollBar.vertical: Widgets.ThemeScrollBar { }

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: appList.width
                        height: 56
                        radius: Config.Theme.radiusCard
                        readonly property bool rowSelected: index === root.selectedIndex && !root.specialSelected
                        color: rowSelected
                               ? "transparent"
                               : rowMouse.containsMouse
                                 ? Config.Theme.alpha(Config.Theme.colTextSec, 0.08)
                                 : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Config.Theme.spaceMd
                            anchors.rightMargin: 14
                            spacing: Config.Theme.spaceMd

                            IconImage {
                                visible: !root.paletteMode
                                implicitSize: 32
                                source: (!root.paletteMode && modelData.icon) ? "image://icon/" + modelData.icon : ""
                                asynchronous: true
                            }

                            Rectangle {
                                visible: root.paletteMode
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: Config.Theme.radiusControl
                                color: Config.Theme.colHighlightContainer

                                Text {
                                    anchors.centerIn: parent
                                    text: root.paletteMode ? Config.Icons.glyph(modelData.icon || "bolt") : ""
                                    color: Config.Theme.colOnHighlightContainer
                                    font.family: Config.Icons.familyFor(text)
                                    font.pixelSize: Config.Theme.iconSizeMd
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: root.paletteMode
                                        ? (":" + modelData.cmd + "  ·  " + modelData.title)
                                        : modelData.name
                                    color: Config.Theme.onSelection(Config.Theme.colFg, rowSelected)
                                    font.family: Config.Theme.fontFamily
                                    font.weight: root.paletteMode ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSize
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: root.paletteMode
                                        ? (modelData.description || "")
                                        : (modelData.genericName || modelData.comment || "Application")
                                    color: Config.Theme.onSelection(Config.Theme.colTextSec, rowSelected)
                                    font.family: Config.Theme.fontFamily
                                    font.weight: Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeSmall
                                    elide: Text.ElideRight
                                }
                            }
                            Text {
                                text: Config.Icons.glyph("arrow_forward")
                                font.family: Config.Icons.familyFor(text)
                                font.pixelSize: Config.Theme.iconSizeSm
                                color: Config.Theme.onSelection(Config.Theme.colTextSec, rowSelected)
                                visible: index === root.selectedIndex && !root.specialSelected
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: {
                                if (!root.keyboardNavigationActive)
                                    root.selectedIndex = index;
                            }
                            onClicked: {
                                root.selectedIndex = index;
                                root.launchSelected();
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: appList.count === 0 && root.specialKind === ""
                        text: root.paletteMode ? "No matching commands" : "No applications found"
                        color: Config.Theme.colTextSec
                        font.family: Config.Theme.fontFamily
                        font.weight: Config.Theme.fontWeight
                        font.pixelSize: Config.Theme.fontSize
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: ": actions     > shell     = math     ↑ ↓ navigate     ↵ run     ESC close"
                    color: Config.Theme.colMuted
                    font.family: Config.Theme.fontFamily
                    font.weight: Config.Theme.fontWeight
                    font.pixelSize: Config.Theme.fontSizeSmall
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }
}
