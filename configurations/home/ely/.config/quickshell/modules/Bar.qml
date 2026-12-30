import "." as QsModules
import "../." as Config
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Wayland
import "../services" as Services
import "../widgets" as Widgets

Variants {
    model: Quickshell.screens

    delegate: Component {
        Item {
            // Screen bottom corners
            // This is a separate window because the bar's PanelWindow
            // only covers the top region of the screen.
            // It is transparent and only holds the two RoundCorner items.

            required property var modelData
            readonly property int adaptiveLayout: modelData.width <= Config.Theme.barMinimalWidthThreshold
                ? 2
                : (modelData.width <= Config.Theme.barCompactWidthThreshold ? 1 : 0)

            // Top bar
            PanelWindow {
                id: root

                readonly property string targetLayout: Config.Preferences.bar.layout === "notch" ? "notch" : "full"
                property string activeLayout: targetLayout
                readonly property bool notchLayout: activeLayout === "notch"

                // Startup & two-phase layout-switch animation progress (0 = offscreen, 1 = settled).
                property bool entranceTriggered: false
                property real fullBarEnter: 0
                property real centerEnter: 0
                property real sidesEnter: 0

                function playEntrance() {
                    entranceTriggered = true;
                    exitAnim.stop();
                    entranceAnim.stop();
                    fullBarEnter = 0;
                    centerEnter = 0;
                    sidesEnter = 0;
                    entranceAnim.start();
                }

                function transitionToTargetLayout() {
                    if (!entranceTriggered) {
                        activeLayout = targetLayout;
                        playEntrance();
                        return;
                    }
                    if (activeLayout === targetLayout) {
                        if (exitAnim.running) {
                            exitAnim.stop();
                            entranceAnim.start();
                        }
                        return;
                    }
                    entranceAnim.stop();
                    exitAnim.restart();
                }

                onTargetLayoutChanged: {
                    if (entranceTriggered)
                        transitionToTargetLayout();
                    else
                        activeLayout = targetLayout;
                }

                Connections {
                    target: Config.Preferences
                    function onLoadedChanged() {
                        if (Config.Preferences.loaded && !root.entranceTriggered) {
                            root.activeLayout = root.targetLayout;
                            Qt.callLater(root.playEntrance);
                        }
                    }
                }

                ParallelAnimation {
                    id: exitAnim

                    NumberAnimation {
                        target: root
                        property: "fullBarEnter"
                        to: 0
                        duration: Math.round(Config.Theme.motionExit * 1.3)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveExit
                    }

                    NumberAnimation {
                        target: root
                        property: "sidesEnter"
                        to: 0
                        duration: Math.round(Config.Theme.motionExit * 1.2)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveExit
                    }

                    SequentialAnimation {
                        PauseAnimation { duration: Math.round(Config.Theme.motionFast * 0.2) }
                        NumberAnimation {
                            target: root
                            property: "centerEnter"
                            to: 0
                            duration: Math.round(Config.Theme.motionExit * 1.25)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveExit
                        }
                    }

                    onFinished: {
                        root.activeLayout = root.targetLayout;
                        Qt.callLater(root.playEntrance);
                    }
                }

                ParallelAnimation {
                    id: entranceAnim

                    NumberAnimation {
                        target: root
                        property: "fullBarEnter"
                        from: 0
                        to: 1
                        duration: Math.round(Config.Theme.motionEnter * 1.45)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveEnter
                    }

                    NumberAnimation {
                        target: root
                        property: "centerEnter"
                        from: 0
                        to: 1
                        duration: Math.round(Config.Theme.motionEnter * 1.45)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveEnter
                    }

                    SequentialAnimation {
                        PauseAnimation { duration: Math.round(Config.Theme.motionFast * 0.5) }
                        NumberAnimation {
                            target: root
                            property: "sidesEnter"
                            from: 0
                            to: 1
                            duration: Math.round(Config.Theme.motionEnter * 1.5)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEnter
                        }
                    }
                }

                // "Keep awake" (Services.Caffeine): a visible window holds the inhibitor.
                IdleInhibitor {
                    window: root
                    enabled: Services.Caffeine.active
                }

                Component.onCompleted: {
                    Services.GlobalFocusGrab.addPersistent(root);
                    if (Config.Preferences.loaded && !entranceTriggered) {
                        activeLayout = targetLayout;
                        Qt.callLater(playEntrance);
                    }
                }
                Component.onDestruction: Services.GlobalFocusGrab.removePersistent(root)

                screen: modelData
                margins.top: Config.Theme.barInset
                margins.left: Config.Theme.barInset
                margins.right: Config.Theme.barInset
                margins.bottom: Config.Theme.barInset
                implicitHeight: root.notchLayout
                    ? (Config.Theme.moduleGroupHeight + 4)
                    : (Config.Theme.barHeight + Config.Theme.screenRadius)
                color: "transparent"
                exclusionMode: ExclusionMode.Normal
                exclusiveZone: root.notchLayout
                    ? (Config.Theme.moduleGroupHeight + 4)
                    : Config.Theme.barHeight
                WlrLayershell.layer: WlrLayer.Bottom

                anchors {
                    top: true
                    left: true
                    right: true
                }

                Item {
                    id: barMask

                    height: root.notchLayout
                        ? (Config.Theme.moduleGroupHeight + 4)
                        : Config.Theme.barHeight

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Config.Theme.screenRadius
                        color: "transparent"
                    }

                }

                // Bar surface
                Rectangle {
                    id: barSurface

                    height: root.notchLayout
                        ? (Config.Theme.moduleGroupHeight + 4)
                        : Config.Theme.barHeight
                    radius: Config.Theme.barRadius
                    color: root.notchLayout ? "transparent" : Config.Theme.colBg
                    opacity: root.notchLayout ? 1.0 : root.fullBarEnter
                    clip: true

                    transform: Translate {
                        y: root.notchLayout ? 0 : -(1 - root.fullBarEnter) * Config.Theme.barHeight
                    }

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                    }

                    Item {
                        id: barContent
                        anchors.fill: parent
                        anchors.leftMargin: root.notchLayout
                            ? (adaptiveLayout === 2
                                ? Math.min(8, Services.StyleControl.effectiveGaps * 2)
                                : (Services.StyleControl.effectiveGaps * 2))
                            : Config.Theme.barContentMargin
                        anchors.rightMargin: root.notchLayout
                            ? (adaptiveLayout === 2
                                ? Math.min(8, Services.StyleControl.effectiveGaps * 2)
                                : (Services.StyleControl.effectiveGaps * 2))
                            : Config.Theme.barContentMargin

                        readonly property bool notchLayout: root.notchLayout
                        readonly property color pillBg: notchLayout ? Config.Theme.colBg : Config.Theme.colPanel
                        readonly property int notchPadding: adaptiveLayout === 2 ? 6 : 10
                        readonly property int notchHeight: Config.Theme.moduleGroupHeight + 4
                        readonly property int notchRadius: Math.round(Config.Theme.scaledRadius(10))
                        readonly property real centerSlideY: notchLayout
                            ? -(1 - root.centerEnter) * (notchHeight + 8)
                            : 0
                        readonly property real centerOpacity: notchLayout ? root.centerEnter : 1.0
                        readonly property real leftSlideOffset: Math.min(
                            180,
                            Math.max(80, leftModulesRow.width + anchors.leftMargin + 40)
                        )
                        readonly property real rightSlideOffset: Math.min(
                            180,
                            Math.max(80, rightModulesRow.width + anchors.rightMargin + 24)
                        )
                        readonly property real leftSlideX: notchLayout
                            ? -(1 - root.sidesEnter) * leftSlideOffset
                            : 0
                        readonly property real rightSlideX: notchLayout
                            ? (1 - root.sidesEnter) * rightSlideOffset
                            : 0
                        readonly property real sidesOpacity: notchLayout ? root.sidesEnter : 1.0
                        readonly property real centerLeftEdge: mediaGroup.x
                        readonly property real centerRightEdge: clockGroup.x + clockGroup.width
                        readonly property real centerClearanceX: notchLayout
                            ? (centerLeftEdge - notchPadding)
                            : centerLeftEdge
                        readonly property bool quickActionsOnLeft: Config.Preferences.bar.quickActionsPosition === "left"
                        readonly property real leftOccupiedWidth: leftModulesRow.width > 0
                            ? (leftModulesRow.width + Config.Theme.moduleSpacing)
                            : 0

                        // Docked center tab (visible in "notch" layout): tracks center module
                        // edges directly (ModuleGroup width & spacers already animate smoothly,
                        // avoiding double-animation lag behind Clock/Media).
                        Rectangle {
                            id: centerNotch
                            visible: barContent.notchLayout
                            z: -1
                            anchors.top: parent.top
                            anchors.topMargin: -Config.Theme.borderWidth
                            height: barContent.notchHeight + Config.Theme.borderWidth
                            x: barContent.centerLeftEdge - barContent.notchPadding
                            width: Math.max(0, (barContent.centerRightEdge - barContent.centerLeftEdge) + barContent.notchPadding * 2)
                            topLeftRadius: 0
                            topRightRadius: 0
                            bottomLeftRadius: barContent.notchRadius
                            bottomRightRadius: barContent.notchRadius
                            color: Config.Theme.colBg
                            opacity: barContent.centerOpacity
                            border.width: Config.Theme.borderWidth
                            border.color: Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.5)

                            transform: Translate { y: barContent.centerSlideY }
                        }

                        Widgets.PopupLoadState {
                            id: launcherPopupState
                            requested: Services.WindowControl.launcherVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.launcherMonitor
                        }

                        Widgets.PopupLoadState {
                            id: browserChooserPopupState
                            requested: Services.WindowControl.browserChooserVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.browserChooserMonitor
                        }

                        Widgets.PopupLoadState {
                            id: googleDrivePopupState
                            requested: Services.WindowControl.googleDriveVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.googleDriveMonitor
                        }

                        Widgets.PopupLoadState {
                            id: clipboardPopupState
                            requested: Services.WindowControl.clipboardVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.clipboardMonitor
                        }

                        Widgets.PopupLoadState {
                            id: wallpaperPopupState
                            requested: Services.WindowControl.wallpaperVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.wallpaperMonitor
                        }

                        Widgets.PopupLoadState {
                            id: wallhavenPopupState
                            requested: Services.WindowControl.wallhavenVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.wallhavenMonitor
                        }

                        Widgets.PopupLoadState {
                            id: settingsPopupState
                            requested: Services.WindowControl.settingsVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.settingsMonitor
                        }

                        Widgets.PopupLoadState {
                            id: leftSidebarPopupState
                            requested: Services.WindowControl.leftSidebarVisible
                                && Hyprland.monitorFor(modelData) === Services.WindowControl.leftSidebarMonitor
                        }

                        // Left modules (AI toggle, optional quick actions, recording indicator)
                        Row {
                            id: leftModulesRow
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: barContent.notchLayout ? 2 : 0
                            height: barSurface.height
                            spacing: Config.Theme.moduleSpacing
                            opacity: barContent.sidesOpacity
                            transform: Translate { x: barContent.leftSlideX }

                            QsModules.ModuleGroup {
                                id: aiSidebarGroup

                                readonly property bool sidebarOpen: Services.WindowControl.leftSidebarVisible
                                    && Services.WindowControl.leftSidebarMonitor === Hyprland.monitorFor(modelData)

                                shown: Config.Preferences.bar.showAiButton
                                verticalSlide: barContent.notchLayout
                                interactive: true
                                backgroundVisible: barContent.notchLayout
                                backgroundColor: barContent.pillBg
                                borderVisible: barContent.notchLayout
                                selected: sidebarOpen
                                contentWidth: aiSidebarIcon.implicitWidth + (barContent.notchLayout ? 10 : 6)
                                anchors.verticalCenter: parent.verticalCenter
                                Accessible.role: Accessible.Button
                                Accessible.name: "Toggle AI assistant sidebar"
                                activeFocusOnTab: true

                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                            || event.key === Qt.Key_Space) {
                                        Services.WindowControl.toggleLeftSidebar(Hyprland.monitorFor(modelData));
                                        event.accepted = true;
                                    }
                                }

                                MouseArea {
                                    id: aiSidebarMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.WindowControl.toggleLeftSidebar(Hyprland.monitorFor(modelData))
                                }

                                Widgets.HintToolTip {
                                    text: Services.AiChat.streaming
                                        ? "AI Assistant (responding...)"
                                        : "AI Assistant (Super+Shift+A)"
                                    shown: aiSidebarMouse.containsMouse
                                }

                                Text {
                                    id: aiSidebarIcon
                                    anchors.centerIn: parent
                                    text: Config.Icons.glyph("auto_awesome")
                                    font.family: Config.Icons.familyFor(text)
                                    font.pixelSize: Config.Theme.iconSizeSm
                                    font.variableAxes: Config.Icons.axes(aiSidebarGroup.sidebarOpen || Services.AiChat.streaming)
                                    renderType: Config.Icons.renderType(aiSidebarGroup.sidebarOpen || Services.AiChat.streaming)
                                    color: (aiSidebarGroup.sidebarOpen || Services.AiChat.streaming || aiSidebarGroup.highlighted)
                                        ? Config.Theme.colHighlight
                                        : Config.Theme.colTextSec

                                    SequentialAnimation on opacity {
                                        running: Services.AiChat.streaming && !aiSidebarGroup.sidebarOpen
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 0.45; to: 1.0; duration: 700; easing.type: Easing.InOutQuad }
                                        NumberAnimation { from: 1.0; to: 0.45; duration: 700; easing.type: Easing.InOutQuad }
                                        onStopped: aiSidebarIcon.opacity = 1.0
                                    }
                                }
                            }

                            QsModules.ModuleGroup {
                                id: leftQuickActionsGroup
                                shown: barContent.quickActionsOnLeft && leftQuickActions.hasVisibleItems
                                verticalSlide: barContent.notchLayout
                                backgroundVisible: true
                                backgroundColor: barContent.pillBg
                                borderVisible: barContent.notchLayout
                                contentWidth: leftQuickActions.implicitWidth + 6
                                anchors.verticalCenter: parent.verticalCenter

                                QsModules.QuickActions {
                                    id: leftQuickActions
                                    anchors.centerIn: parent
                                }
                            }

                            QsModules.ModuleGroup {
                                id: leftRecordingGroup
                                contentWidth: leftRecordingIndicator.implicitWidth
                                shown: barContent.quickActionsOnLeft && Services.ScreenRecorder.recording
                                verticalSlide: barContent.notchLayout
                                interactive: true
                                backgroundColor: barContent.pillBg
                                borderVisible: barContent.notchLayout
                                anchors.verticalCenter: parent.verticalCenter

                                QsModules.RecordingIndicator {
                                    id: leftRecordingIndicator
                                    anchors.centerIn: parent
                                    groupHighlighted: leftRecordingGroup.highlighted
                                }
                            }
                        }

                        QsModules.ModuleGroup {
                            id: focusedAppGroup

                            shown: Config.Preferences.bar.showFocusedApp && adaptiveLayout < 2
                            verticalSlide: barContent.notchLayout
                            backgroundVisible: barContent.notchLayout
                            backgroundColor: barContent.pillBg
                            borderVisible: barContent.notchLayout
                            baseOpacity: barContent.sidesOpacity
                            extraTranslateX: barContent.leftSlideX
                            anchors.left: leftModulesRow.width > 0 ? leftModulesRow.right : parent.left
                            anchors.leftMargin: leftModulesRow.width > 0 ? Config.Theme.moduleSpacing : 0
                            anchors.verticalCenter: leftModulesRow.verticalCenter
                            // Fits the whole title; only elides past the cap or
                            // when it would run into the media group / center notch.
                            contentWidth: Math.max(0, Math.min(
                                focusedAppTitle.implicitWidth + (barContent.notchLayout ? 8 : 0),
                                adaptiveLayout === 0 ? 480 : 240,
                                barContent.centerClearanceX
                                    - barContent.leftOccupiedWidth
                                    - Config.Theme.moduleSpacing - 12
                            ))
                        }

                        Text {
                            id: focusedAppTitle

                            visible: focusedAppGroup.visible
                            opacity: barContent.sidesOpacity * focusedAppGroup.revealProgress
                            transform: Translate {
                                x: barContent.leftSlideX
                                y: focusedAppGroup.revealSlideY
                            }
                            // ModuleGroup adds 10px to contentWidth (5 per side);
                            // notch mode adds 4px extra padding inside the pill.
                            anchors.left: focusedAppGroup.left
                            anchors.leftMargin: barContent.notchLayout ? 9 : 5
                            anchors.right: focusedAppGroup.right
                            anchors.rightMargin: barContent.notchLayout ? 9 : 5
                            anchors.verticalCenter: focusedAppGroup.verticalCenter
                            text: Hyprland.activeToplevel?.title || "Desktop"
                            color: Config.Theme.colFg
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                            font.family: Config.Theme.fontFamily
                            font.weight: Config.Theme.fontWeight
                            font.pixelSize: Config.Theme.fontSizeSmall
                        }

                        // On-demand menus
                        LazyLoader {
                            activeAsync: launcherPopupState.active

                            QsModules.ApplicationLauncher {
                                targetScreen: modelData
                                keepVisible: launcherPopupState.active
                            }
                        }

                        LazyLoader {
                            activeAsync: browserChooserPopupState.active

                            QsModules.BrowserChooser {
                                targetScreen: modelData
                                keepVisible: browserChooserPopupState.active
                            }
                        }

                        LazyLoader {
                            activeAsync: googleDrivePopupState.active

                            QsModules.GoogleDriveChooser {
                                targetScreen: modelData
                                keepVisible: googleDrivePopupState.active
                            }
                        }

                        LazyLoader {
                            activeAsync: clipboardPopupState.active

                            QsModules.ClipboardHistoryMenu {
                                targetScreen: modelData
                                keepVisible: clipboardPopupState.active
                            }
                        }

                        LazyLoader {
                            activeAsync: wallpaperPopupState.active

                            Widgets.Wallpaper {
                                targetScreen: modelData
                                keepVisible: wallpaperPopupState.active
                            }
                        }

                        LazyLoader {
                            activeAsync: wallhavenPopupState.active

                            Widgets.Wallhaven {
                                targetScreen: modelData
                                keepVisible: wallhavenPopupState.active
                            }
                        }

                        LazyLoader {
                            activeAsync: settingsPopupState.active

                            QsModules.SettingsWindow {
                                targetScreen: modelData
                                keepVisible: settingsPopupState.active
                            }
                        }

                        LazyLoader {
                            activeAsync: leftSidebarPopupState.active

                            QsModules.LeftSidebar {
                                targetScreen: modelData
                                keepVisible: leftSidebarPopupState.active
                            }
                        }

                        LazyLoader {
                            id: archMenuLoader
                            activeAsync: Services.Notifications.centerVisible
                                && Services.Notifications.centerMonitor === Hyprland.monitorFor(modelData)

                            ArchMenu {
                                targetScreen: modelData
                                positionProvider: (popupWidth) => {
                                    const position = deviceGroup.QsWindow.mapFromItem(
                                        deviceGroup, 0, 0
                                    );
                                    const desiredRight = modelData.width
                                        - (position.x + deviceGroup.width);
                                    const maxRight = Math.max(0, modelData.width - popupWidth);
                                    return { "right": Math.max(0, Math.min(desiredRight, maxRight)) };
                                }
                            }

                            onActiveChanged: if (active && item) item.openMenu()
                        }

                        // Right modules
                        Row {
                            id: rightModulesRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: barContent.notchLayout ? 2 : 0
                            height: barSurface.height
                            spacing: Config.Theme.moduleSpacing
                            opacity: barContent.sidesOpacity
                            transform: Translate { x: barContent.rightSlideX }

                            QsModules.ModuleGroup {
                                id: recordingGroup
                                contentWidth: recordingIndicator.implicitWidth
                                shown: !barContent.quickActionsOnLeft && Services.ScreenRecorder.recording
                                verticalSlide: barContent.notchLayout
                                interactive: true
                                backgroundColor: barContent.pillBg
                                borderVisible: barContent.notchLayout
                                anchors.verticalCenter: parent.verticalCenter

                                QsModules.RecordingIndicator {
                                    id: recordingIndicator
                                    anchors.centerIn: parent
                                    groupHighlighted: recordingGroup.highlighted
                                }
                            }

                            QsModules.ModuleGroup {
                                id: rightQuickActionsGroup
                                shown: !barContent.quickActionsOnLeft && rightQuickActions.hasVisibleItems
                                verticalSlide: barContent.notchLayout
                                backgroundVisible: true
                                backgroundColor: barContent.pillBg
                                borderVisible: barContent.notchLayout
                                contentWidth: rightQuickActions.implicitWidth + 6
                                anchors.verticalCenter: parent.verticalCenter

                                QsModules.QuickActions {
                                    id: rightQuickActions
                                    anchors.centerIn: parent
                                }
                            }

                            QsModules.ModuleGroup {
                                id: trayGroup
                                shown: Config.Preferences.bar.showTray && trayItemRow.implicitWidth > 0
                                verticalSlide: barContent.notchLayout
                                backgroundVisible: barContent.notchLayout
                                backgroundColor: barContent.pillBg
                                borderVisible: barContent.notchLayout
                                contentWidth: trayItemRow.implicitWidth + (barContent.notchLayout ? 6 : 0)
                                anchors.verticalCenter: parent.verticalCenter

                                QsModules.Tray {
                                    id: trayItemRow
                                    anchors.centerIn: parent
                                }
                            }

                            QsModules.ModuleGroup {
                                id: deviceGroup
                                contentWidth: deviceIndicators.implicitWidth + (barContent.notchLayout ? 8 : 0)
                                shown: Config.Preferences.bar.showDeviceIndicators
                                verticalSlide: barContent.notchLayout
                                interactive: true
                                backgroundVisible: barContent.notchLayout
                                backgroundColor: barContent.pillBg
                                borderVisible: barContent.notchLayout
                                selected: Services.Notifications.centerVisible
                                    && Services.Notifications.centerMonitor === Hyprland.monitorFor(modelData)
                                anchors.verticalCenter: parent.verticalCenter
                                Accessible.role: Accessible.Button
                                Accessible.name: "Open quick controls and notifications"
                                activeFocusOnTab: true

                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                            || event.key === Qt.Key_Space) {
                                        Services.Notifications.toggleCenter(Hyprland.monitorFor(modelData));
                                        event.accepted = true;
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    z: 0
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Notifications.toggleCenter(Hyprland.monitorFor(modelData))
                                }

                                Row {
                                    id: deviceIndicators

                                    anchors.centerIn: parent
                                    spacing: Config.Theme.moduleSpacing

                                    QsModules.Volume {
                                        id: volumeItem
                                        groupHighlighted: deviceGroup.highlighted

                                        anchors.verticalCenter: parent.verticalCenter
                                        onRequestMenu: {
                                            Services.Notifications.toggleCenter(Hyprland.monitorFor(modelData), "volume");
                                        }
                                    }

                                    QsModules.Battery {
                                        id: batteryItem
                                        groupHighlighted: deviceGroup.highlighted
                                        anchors.verticalCenter: parent.verticalCenter
                                        onRequestMenu: Services.Notifications.toggleCenter(
                                            Hyprland.monitorFor(modelData), "battery"
                                        )
                                    }

                                    Item {
                                        id: networkIndicator
                                        width: 18
                                        height: Config.Theme.moduleHeight
                                        Accessible.role: Accessible.StaticText
                                        Accessible.name: wiredConnected
                                            ? "Wired connection" + (connectedWifi ? ", Wi-Fi also connected to " + connectedWifi.name : "")
                                            : (!Networking.wifiEnabled ? "Wi-Fi off"
                                               : (connectedWifi ? "Wi-Fi connected to " + connectedWifi.name : "Wi-Fi disconnected"))

                                        readonly property var connectedWifi: Services.WifiControl.activeNetwork
                                        // A connected cable wins: it is normally the main connection
                                        // (lower route metric), even with Wi-Fi also connected.
                                        readonly property bool wiredConnected: Networking.devices.values
                                            .some(device => device.type === DeviceType.Wired && device.connected)
                                        readonly property string iconName: {
                                            if (wiredConnected)
                                                return "lan";
                                            if (!Networking.wifiEnabled)
                                                return "wifi_off";
                                            if (!connectedWifi)
                                                return "signal_wifi_0_bar";
                                            const signal = Math.round((connectedWifi.signalStrength ?? 0) * 100);
                                            if (signal >= 75) return "wifi";
                                            if (signal >= 50) return "network_wifi_3_bar";
                                            if (signal >= 25) return "network_wifi_2_bar";
                                            return "network_wifi_1_bar";
                                        }

                                        property bool summarySuppressed: false
                                        readonly property bool summaryWanted: !summarySuppressed
                                            && !Services.Notifications.centerVisible
                                            && networkMouse.containsMouse
                                        onSummaryWantedChanged: {
                                            if (summaryWanted)
                                                networkSummaryDelay.restart();
                                            else {
                                                networkSummaryDelay.stop();
                                                networkSummaryLoader.active = false;
                                            }
                                        }

                                        Timer {
                                            id: networkSummaryDelay
                                            interval: 400
                                            onTriggered: networkSummaryLoader.active = networkIndicator.summaryWanted
                                        }

                                        LazyLoader {
                                            id: networkSummaryLoader

                                            QsModules.NetworkSummaryPopup {
                                                anchorItem: networkIndicator
                                                wiredConnected: networkIndicator.wiredConnected
                                                connectedWifi: networkIndicator.connectedWifi
                                                iconName: networkIndicator.iconName
                                                visible: true
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: Config.Icons.glyph(networkIndicator.iconName)
                                            color: deviceGroup.highlighted ? Config.Theme.colOnHighlightContainer
                                                : (networkIndicator.wiredConnected || networkIndicator.connectedWifi
                                                    ? Config.Theme.colHighlight : Config.Theme.colMuted)
                                            font.family: Config.Icons.familyFor(text)
                                            font.pixelSize: Config.Theme.iconSizeSm
                                        }

                                        MouseArea {
                                            id: networkMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onExited: networkIndicator.summarySuppressed = false
                                            onClicked: {
                                                networkIndicator.summarySuppressed = true;
                                                Services.Notifications.toggleCenter(Hyprland.monitorFor(modelData));
                                            }
                                        }
                                    }

                                    Item {
                                        id: bluetoothIndicator
                                        width: 18 + (Services.Notifications.doNotDisturb
                                            ? 18 + Config.Theme.moduleSpacing : 0)
                                        height: Config.Theme.moduleHeight
                                        readonly property var connectedDevice: Bluetooth.devices.values.find(device => device.connected) ?? null
                                        Accessible.role: Accessible.StaticText
                                        Accessible.name: (connectedDevice
                                            ? "Bluetooth connected to " + (connectedDevice.name || "device")
                                            : (Bluetooth.defaultAdapter?.enabled ? "Bluetooth on, not connected" : "Bluetooth off"))
                                            + (Services.Notifications.doNotDisturb ? "; Do Not Disturb on" : "")

                                        property bool summarySuppressed: false
                                        readonly property bool summaryWanted: !summarySuppressed
                                            && !Services.Notifications.centerVisible
                                            && bluetoothMouse.containsMouse
                                        onSummaryWantedChanged: {
                                            if (summaryWanted)
                                                bluetoothSummaryDelay.restart();
                                            else {
                                                bluetoothSummaryDelay.stop();
                                                bluetoothSummaryLoader.active = false;
                                            }
                                        }

                                        Timer {
                                            id: bluetoothSummaryDelay
                                            interval: 400
                                            onTriggered: bluetoothSummaryLoader.active = bluetoothIndicator.summaryWanted
                                        }

                                        LazyLoader {
                                            id: bluetoothSummaryLoader

                                            QsModules.BluetoothSummaryPopup {
                                                anchorItem: bluetoothIndicator
                                                visible: true
                                            }
                                        }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: Config.Icons.glyph(Bluetooth.defaultAdapter?.enabled ? "bluetooth" : "bluetooth_disabled")
                                            color: deviceGroup.highlighted ? Config.Theme.colOnHighlightContainer
                                                : (bluetoothIndicator.connectedDevice
                                                    ? Config.Theme.colHighlight : Config.Theme.colMuted)
                                            font.family: Config.Icons.familyFor(text)
                                            font.pixelSize: Config.Theme.iconSizeSm
                                        }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 18 + Config.Theme.moduleSpacing
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: Services.Notifications.doNotDisturb
                                            text: Config.Icons.glyph("notifications_off")
                                            color: deviceGroup.highlighted ? Config.Theme.colOnHighlightContainer
                                                : Config.Theme.colHighlight
                                            font.family: Config.Icons.familyFor(text)
                                            font.pixelSize: Config.Theme.iconSizeSm
                                            Accessible.ignored: true
                                        }

                                        MouseArea {
                                            id: bluetoothMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onExited: bluetoothIndicator.summarySuppressed = false
                                            onClicked: {
                                                bluetoothIndicator.summarySuppressed = true;
                                                Services.Notifications.toggleCenter(Hyprland.monitorFor(modelData));
                                            }
                                        }
                                    }
                                }

                            }

                        }

                        // Workspaces
                        QsModules.ModuleGroup {
                            id: workspaceGroup

                            backgroundVisible: !barContent.notchLayout
                            baseOpacity: barContent.centerOpacity
                            extraTranslateY: barContent.centerSlideY
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            contentWidth: workspaces.implicitWidth

                            QsModules.Workspaces {
                                id: workspaces
                                buttonSize: adaptiveLayout === 0 ? 26 : (adaptiveLayout === 1 ? 24 : 22)
                                spacing: adaptiveLayout === 2 ? 2 : 4

                                anchors.centerIn: parent
                            }

                        }

                        QsModules.ModuleGroup {
                            id: clockGroup
                            backgroundVisible: !barContent.notchLayout
                            baseOpacity: barContent.centerOpacity
                            extraTranslateY: barContent.centerSlideY
                            anchors.left: workspaceGroup.right
                            anchors.leftMargin: Config.Theme.moduleSpacing
                            anchors.verticalCenter: workspaceGroup.verticalCenter
                            contentWidth: clock.implicitWidth

                            QsModules.Clock {
                                id: clock
                                targetScreen: modelData
                                screenWidth: modelData.width
                                showDate: Config.Preferences.bar.showDate && adaptiveLayout < 2
                                anchors.centerIn: parent
                            }
                        }

                        // MEDIA
                        QsModules.ModuleGroup {
                            id: mediaGroup
                            shown: Config.Preferences.bar.showMedia && adaptiveLayout === 0
                            verticalSlide: barContent.notchLayout
                            backgroundVisible: !barContent.notchLayout
                            baseOpacity: barContent.centerOpacity
                            extraTranslateY: barContent.centerSlideY

                            property real rightSpacer: layoutExpanded ? Config.Theme.moduleSpacing : 0
                            Behavior on rightSpacer {
                                enabled: mediaGroup.initialized
                                NumberAnimation {
                                    duration: Math.round(Config.Theme.motionFast * 1.2)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Config.Theme.curveEnter
                                }
                            }

                            anchors.right: systemStatusGroup.left
                            anchors.rightMargin: rightSpacer
                            anchors.verticalCenter: workspaceGroup.verticalCenter
                            contentWidth: media.implicitWidth

                            QsModules.Media {
                                id: media

                                targetScreen: modelData
                                anchors.centerIn: parent
                                screenWidth: modelData.width
                            }

                        }

                        // System status
                        QsModules.ModuleGroup {
                            id: systemStatusGroup
                            shown: Config.Preferences.bar.showSystemStatus && adaptiveLayout < 2
                            verticalSlide: barContent.notchLayout
                            backgroundVisible: !barContent.notchLayout
                            baseOpacity: barContent.centerOpacity
                            extraTranslateY: barContent.centerSlideY

                            property real rightSpacer: layoutExpanded ? Config.Theme.moduleSpacing : 0
                            Behavior on rightSpacer {
                                enabled: systemStatusGroup.initialized
                                NumberAnimation {
                                    duration: Math.round(Config.Theme.motionFast * 1.2)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Config.Theme.curveEnter
                                }
                            }

                            anchors.right: workspaceGroup.left
                            anchors.rightMargin: rightSpacer
                            anchors.verticalCenter: workspaceGroup.verticalCenter
                            contentWidth: systemStatus.implicitWidth

                            QsModules.SystemStatus {
                                id: systemStatus

                                targetScreen: modelData
                                anchors.centerIn: parent
                                screenWidth: modelData.width
                            }

                        }

                    }

                }

                // Bar corners (only in edge-to-edge "full" layout)
                QsModules.RoundCorner {
                    id: topLeftCorner

                    visible: !root.notchLayout
                    implicitSize: Config.Theme.screenRadius
                    color: Config.Theme.colBg
                    opacity: root.fullBarEnter
                    corner: QsModules.RoundCorner.CornerEnum.TopLeft

                    transform: Translate {
                        y: -(1 - root.fullBarEnter) * Config.Theme.barHeight
                    }

                    anchors {
                        left: parent.left
                        top: barSurface.bottom
                    }

                }

                QsModules.RoundCorner {
                    id: topRightCorner

                    visible: !root.notchLayout
                    implicitSize: Config.Theme.screenRadius
                    color: Config.Theme.colBg
                    opacity: root.fullBarEnter
                    corner: QsModules.RoundCorner.CornerEnum.TopRight

                    transform: Translate {
                        y: -(1 - root.fullBarEnter) * Config.Theme.barHeight
                    }

                    anchors {
                        right: parent.right
                        top: barSurface.bottom
                    }

                }

                // Bar mask.
                mask: Region {
                    item: barMask
                }

            }

            PanelWindow {
                id: bottomLeftCornerWindow

                screen: modelData
                visible: !root.notchLayout && Config.Theme.screenRadius > 0
                implicitWidth: Math.max(1, Config.Theme.screenRadius)
                implicitHeight: Math.max(1, Config.Theme.screenRadius)
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0
                WlrLayershell.layer: WlrLayer.Bottom

                anchors {
                    left: true
                    bottom: true
                }

                QsModules.RoundCorner {
                    id: bottomLeftCorner

                    anchors.fill: parent
                    implicitSize: Config.Theme.screenRadius
                    color: Config.Theme.colBg
                    corner: QsModules.RoundCorner.CornerEnum.BottomLeft
                }

                mask: Region {
                    item: bottomLeftCorner
                }

            }

            PanelWindow {
                id: bottomRightCornerWindow

                screen: modelData
                visible: !root.notchLayout && Config.Theme.screenRadius > 0
                implicitWidth: Math.max(1, Config.Theme.screenRadius)
                implicitHeight: Math.max(1, Config.Theme.screenRadius)
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0
                WlrLayershell.layer: WlrLayer.Bottom

                anchors {
                    right: true
                    bottom: true
                }

                QsModules.RoundCorner {
                    id: bottomRightCorner

                    anchors.fill: parent
                    implicitSize: Config.Theme.screenRadius
                    color: Config.Theme.colBg
                    corner: QsModules.RoundCorner.CornerEnum.BottomRight
                }

                mask: Region {
                    item: bottomRightCorner
                }

            }

        }

    }

}
