import ".." as Config
import "../services" as Services
import "../widgets" as Widgets
import "./archmenu" as ArchParts
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var targetScreen
    property bool keepVisible: false
    property int activeSection: 0
    property bool openPrepared: false

    readonly property var sections: [
        {
            id: "appearance",
            label: "Appearance",
            icon: "contrast",
            subtitle: "Visual style, light/dark mode and Matugen color generation."
        },
        {
            id: "bar",
            label: "Bar",
            icon: "web_asset",
            subtitle: "Choose which modules are visible in the top bar."
        },
        {
            id: "shell",
            label: "Shell",
            icon: "tune",
            subtitle: "Application launcher ranking and notification timing."
        },
        {
            id: "network",
            label: "Network",
            icon: "dns",
            subtitle: "Default DNS servers and per-network overrides."
        },
        {
            id: "ai",
            label: "AI",
            icon: "auto_awesome",
            subtitle: "Local Ollama, installed CLIs, and API backends for the left sidebar."
        }
    ]

    readonly property bool requestedVisible: Services.WindowControl.settingsVisible
        && Hyprland.monitorFor(targetScreen) === Services.WindowControl.settingsMonitor

    color: "transparent"
    screen: targetScreen
    visible: requestedVisible || keepVisible
    focusable: requestedVisible
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: requestedVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Widgets.FocusDismissBehavior {
        window: root
        active: root.requestedVisible
        dismissAction: () => root.closeWindow()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function commitPendingFields() {
        if (typeof modelField !== "undefined" && modelField)
            Services.AiChat.selectModel(modelField.text);
        if (typeof systemPromptField !== "undefined" && systemPromptField) {
            const prompt = systemPromptField.text.trim();
            if (Config.Preferences.ai.systemPrompt !== prompt)
                Config.Preferences.ai.systemPrompt = prompt;
        }
        if (typeof ollamaUrlField !== "undefined" && ollamaUrlField) {
            const url = ollamaUrlField.text.trim() || "http://127.0.0.1:11434";
            if (Config.Preferences.ai.ollamaUrl !== url) {
                Config.Preferences.ai.ollamaUrl = url;
                Services.AiChat.refreshDetection();
            }
        }
        if (typeof customBaseUrlField !== "undefined" && customBaseUrlField) {
            const baseUrl = customBaseUrlField.text.trim();
            if (Config.Preferences.ai.customBaseUrl !== baseUrl)
                Config.Preferences.ai.customBaseUrl = baseUrl;
        }
    }

    function closeWindow() {
        commitPendingFields();
        Services.WindowControl.settingsVisible = false;
        Services.WindowControl.settingsMonitor = null;
    }

    function selectSection(index) {
        commitPendingFields();
        const clamped = Math.max(0, Math.min(index, sections.length - 1));
        activeSection = clamped;
        contentFlickable.contentY = 0;
        if (sections[clamped] && sections[clamped].id === "ai" && !Services.AiChat.detectedOnce)
            Services.AiChat.refreshDetection();
    }

    function focusActiveNav() {
        const item = navRepeater.itemAt(activeSection);
        if (item)
            item.forceActiveFocus();
        else
            root.contentItem.forceActiveFocus();
    }

    function handleGlobalKey(event) {
        if (event.key === Qt.Key_Escape) {
            closeWindow();
            event.accepted = true;
            return true;
        }
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
            selectSection(event.key - Qt.Key_1);
            focusActiveNav();
            event.accepted = true;
            return true;
        }
        return false;
    }

    function handleNavKey(event, index) {
        if (handleGlobalKey(event))
            return;
        if (event.key === Qt.Key_Up) {
            const next = (index - 1 + sections.length) % sections.length;
            selectSection(next);
            const item = navRepeater.itemAt(next);
            if (item)
                item.forceActiveFocus();
            event.accepted = true;
        } else if (event.key === Qt.Key_Down) {
            const next = (index + 1) % sections.length;
            selectSection(next);
            const item = navRepeater.itemAt(next);
            if (item)
                item.forceActiveFocus();
            event.accepted = true;
        }
    }

    function prepareWindow() {
        if (!requestedVisible || openPrepared)
            return;
        openPrepared = true;
        const req = Services.WindowControl.settingsRequestedSection;
        if (req) {
            for (let i = 0; i < sections.length; i++) {
                if (sections[i].id === req) {
                    activeSection = i;
                    break;
                }
            }
            Services.WindowControl.settingsRequestedSection = "";
        }
        if (sections[activeSection] && sections[activeSection].id === "ai")
            Services.AiChat.refreshDetection();
        contentFlickable.contentY = 0;
        Services.WallpaperManager.refreshSourceColors();
        Qt.callLater(() => {
            if (root.requestedVisible)
                root.focusActiveNav();
        });
    }

    Component.onCompleted: prepareWindow()
    onRequestedVisibleChanged: {
        if (requestedVisible) {
            prepareWindow();
        } else {
            commitPendingFields();
            openPrepared = false;
        }
    }

    contentItem {
        focus: root.requestedVisible
        Keys.onPressed: event => root.handleGlobalKey(event)
    }

    component SettingCard: Rectangle {
        default property alias content: cardColumn.data
        property int cardPadding: Config.Theme.spaceMd

        Layout.fillWidth: true
        implicitHeight: cardColumn.implicitHeight + cardPadding * 2
        radius: Config.Theme.radiusCard
        color: Config.Theme.colSurface
        border.width: Config.Theme.borderWidth
        border.color: Config.Theme.alpha(Config.Theme.colBorderSubtle, Config.Theme.cardOutlineOpacity)

        ColumnLayout {
            id: cardColumn
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: parent.cardPadding
            }
            spacing: Config.Theme.spaceSm
        }
    }

    Rectangle {
        anchors.fill: parent
        enabled: root.requestedVisible
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            enabled: root.requestedVisible
            onClicked: root.closeWindow()
        }

        Rectangle {
            id: panel
            Widgets.SurfaceShadow {}

            width: Math.max(1, Math.min(880, parent.width - 48))
            height: Math.max(1, Math.min(640, parent.height - 96))
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Math.max(0, Math.min(64, (parent.height - panel.height) / 2))
            }
            radius: Config.Theme.radiusFloating
            color: Config.Theme.colBg
            border.width: Config.Theme.borderWidth
            border.color: Config.Theme.alpha(Config.Theme.colTextSec, 0.28)
            opacity: root.requestedVisible ? 1 : 0
            scale: root.requestedVisible ? 1 : 0.96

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
                onClicked: mouse => {
                    root.contentItem.forceActiveFocus();
                    mouse.accepted = true;
                }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Left navigation rail
                Rectangle {
                    Layout.preferredWidth: 210
                    Layout.fillHeight: true
                    radius: Config.Theme.radiusFloating
                    color: Config.Theme.colPanel

                    // Square off the right edge where the rail meets the content area
                    Rectangle {
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            right: parent.right
                        }
                        width: Config.Theme.radiusFloating
                        color: parent.color
                    }

                    // Right divider
                    Rectangle {
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            right: parent.right
                        }
                        width: 1
                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: Config.Theme.spaceSm

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: Config.Theme.spaceSm
                            spacing: 10

                            Text {
                                text: Config.Icons.glyph("settings")
                                font.family: Config.Icons.familyFor(text)
                                font.pixelSize: Config.Theme.iconSizeLg
                                color: Config.Theme.colHighlight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Settings"
                                color: Config.Theme.colFg
                                font.family: Config.Theme.fontFamilyDisplay
                                font.pixelSize: Config.Theme.fontSizeLarge
                                font.variableAxes: Config.Theme.fontAxesDisplay
                                font.weight: Config.Theme.fontWeightStrong
                            }
                        }

                        Repeater {
                            id: navRepeater
                            model: root.sections

                            delegate: Button {
                                id: navButton
                                required property var modelData
                                required property int index
                                readonly property bool selected: root.activeSection === index

                                Layout.fillWidth: true
                                implicitHeight: 40
                                activeFocusOnTab: true
                                Accessible.name: modelData.label

                                Keys.onReturnPressed: event => { clicked(); event.accepted = true; }
                                Keys.onEnterPressed: event => { clicked(); event.accepted = true; }
                                Keys.onPressed: event => root.handleNavKey(event, index)
                                onClicked: root.selectSection(index)

                                contentItem: RowLayout {
                                    spacing: 10
                                    Text {
                                        text: Config.Icons.glyph(navButton.modelData.icon)
                                        font.family: Config.Icons.familyFor(text)
                                        font.pixelSize: Config.Theme.iconSizeMd
                                        font.variableAxes: Config.Icons.axes(navButton.selected)
                                        renderType: Config.Icons.renderType(navButton.selected)
                                        color: navButton.selected
                                            ? Config.Theme.colOnHighlightContainer
                                            : (navButton.hovered ? Config.Theme.colFg : Config.Theme.colTextSec)
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: navButton.modelData.label
                                        color: navButton.selected
                                            ? Config.Theme.colOnHighlightContainer
                                            : (navButton.hovered ? Config.Theme.colFg : Config.Theme.colTextSec)
                                        font.family: Config.Theme.fontFamily
                                        font.pixelSize: Config.Theme.fontSize
                                        font.weight: navButton.selected
                                            ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
                                        elide: Text.ElideRight
                                    }
                                }

                                background: Rectangle {
                                    radius: Config.Theme.buttonRadius(height, Config.Theme.radiusControl, navButton.down)
                                    color: navButton.selected
                                        ? Config.Theme.colHighlightContainer
                                        : (navButton.hovered
                                            ? Config.Theme.alpha(Config.Theme.colHighlight, Config.Theme.stateHoverOpacity)
                                            : "transparent")
                                    border.width: navButton.activeFocus ? 1 : 0
                                    border.color: Config.Theme.colHighlight

                                    Widgets.PressRipple { control: navButton }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Live palette operation status
                        Rectangle {
                            Layout.fillWidth: true
                            visible: Services.WallpaperManager.busy
                            implicitHeight: busyLabel.implicitHeight + 14
                            radius: Config.Theme.radiusControl
                            color: Config.Theme.alpha(Config.Theme.colHighlight, 0.14)

                            Text {
                                id: busyLabel
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                    margins: 8
                                }
                                text: Services.WallpaperManager.status || "Updating palette…"
                                color: Config.Theme.colHighlight
                                font.family: Config.Theme.fontFamily
                                font.weight: Config.Theme.fontWeightStrong
                                font.pixelSize: Config.Theme.fontSizeCaption
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Ctrl+1-5 sections · ESC close"
                            color: Config.Theme.colMuted
                            font.family: Config.Theme.fontFamily
                            font.weight: Config.Theme.fontWeight
                            font.pixelSize: Config.Theme.fontSizeCaption
                            elide: Text.ElideRight
                        }
                    }
                }

                // Right content area
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 20
                    spacing: Config.Theme.spaceMd

                    // Section header + close button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Config.Theme.spaceSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: root.sections[root.activeSection].label
                                color: Config.Theme.colFg
                                font.family: Config.Theme.fontFamilyDisplay
                                font.pixelSize: Config.Theme.fontSizeLarge
                                font.variableAxes: Config.Theme.fontAxesDisplay
                                font.weight: Config.Theme.fontWeightStrong
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.sections[root.activeSection].subtitle
                                color: Config.Theme.colTextSec
                                font.family: Config.Theme.fontFamily
                                font.weight: Config.Theme.fontWeight
                                font.pixelSize: Config.Theme.fontSizeSmall
                                elide: Text.ElideRight
                            }
                        }

                        Widgets.IconButton {
                            iconName: "close"
                            implicitWidth: 34
                            implicitHeight: 34
                            Accessible.name: "Close settings"
                            ToolTip.text: "Close (ESC)"
                            ToolTip.visible: hovered
                            onClicked: root.closeWindow()
                        }
                    }

                    Flickable {
                        id: contentFlickable
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: sectionContent.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: Widgets.ThemeScrollBar {}

                        ColumnLayout {
                            id: sectionContent
                            width: contentFlickable.width
                            spacing: 0

                            // 0: Appearance
                            ColumnLayout {
                                visible: root.activeSection === 0
                                Layout.fillWidth: true
                                spacing: Config.Theme.spaceMd

                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        spacing: Config.Theme.spaceSm

                                        HoverHandler { id: styleHover }

                                        Widgets.HintToolTip {
                                            text: "Changes shapes, fonts and animations of the shell, Hyprland windows and Kitty. Colors keep following the wallpaper."
                                            shown: styleHover.hovered
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Visual style"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSize
                                            }
                                            Text {
                                                text: "Shapes, fonts and motion across shell, Hyprland and Kitty"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.ThemedComboBox {
                                            Layout.preferredWidth: 160
                                            Layout.preferredHeight: 34
                                            popupAbove: false
                                            model: Services.StyleControl.available.map(id => Config.Theme.styles[id].displayName)
                                            currentIndex: Services.StyleControl.available.indexOf(Config.Theme.styleId)
                                            Accessible.name: "Visual style"
                                            onActivated: index => Services.StyleControl.setStyle(Services.StyleControl.available[index])
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 1
                                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "Light mode"
                                        accessibleLabel: "Use the light color scheme instead of the dark one"
                                        enabled: !Services.WallpaperManager.busy
                                        checked: Config.Preferences.theme.mode === "light"
                                        hint: "Regenerates the Matugen palette from the current wallpaper in light mode, for the shell, terminal and GTK/KDE apps."
                                        onToggled: Services.WallpaperManager.setColorMode(checked ? "light" : "dark")
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: Config.Preferences.theme.mode === "light"
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Light surface style"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSize
                                            }
                                            Text {
                                                text: Services.WallpaperManager.currentLightStyle === "paper"
                                                    ? "Warm, dimmed e-ink paper tones"
                                                    : "Standard bright Material You light surfaces"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Repeater {
                                            model: Services.WallpaperManager.lightStyles
                                            delegate: Widgets.LabelButton {
                                                required property var modelData
                                                readonly property bool active: Services.WallpaperManager.currentLightStyle === modelData.id
                                                text: modelData.label
                                                enabled: !Services.WallpaperManager.busy
                                                contentHorizontalPadding: 12
                                                contentVerticalPadding: 6
                                                outlineOnFocus: true
                                                idleBackgroundColor: active ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                                hoverBackgroundColor: Config.Theme.colHighlightContainer
                                                idleTextColor: active ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                                hoverTextColor: Config.Theme.colOnHighlightContainer
                                                onClicked: Services.WallpaperManager.setLightStyle(modelData.id)
                                            }
                                        }
                                    }
                                }

                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Layout & effects"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSize
                                            }
                                            Text {
                                                text: "Applied live across both Quickshell and Hyprland windows."
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.LabelButton {
                                            text: "Reset"
                                            enabled: Services.StyleControl.hasOverrides
                                            opacity: enabled ? 1.0 : 0.45
                                            contentHorizontalPadding: 12
                                            contentVerticalPadding: 6
                                            outlineOnFocus: true
                                            idleBackgroundColor: Config.Theme.colPanel
                                            hoverBackgroundColor: Config.Theme.colHighlightContainer
                                            idleTextColor: Config.Theme.colTextSec
                                            hoverTextColor: Config.Theme.colOnHighlightContainer
                                            onClicked: Services.StyleControl.resetOverrides()
                                        }
                                    }

                                    // Border width (0..4 px)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Border width"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Window borders, popups, OSDs and panel outlines"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.ThemedSlider {
                                            Layout.preferredWidth: 140
                                            from: 0
                                            to: 4
                                            stepSize: 1
                                            snapMode: Slider.SnapAlways
                                            value: Services.StyleControl.effectiveBorderWidth
                                            Accessible.name: "Border width"
                                            onMoved: Config.Preferences.theme.borderWidth = Math.round(value)
                                        }

                                        Text {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            text: Services.StyleControl.effectiveBorderWidth + " px"
                                            color: Config.Preferences.theme.borderWidth >= 0 ? Config.Theme.colHighlight : Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }
                                    }

                                    // Corner radius (0..24 px)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Corner rounding"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Window corners, bar screen corners, cards and popups"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.ThemedSlider {
                                            Layout.preferredWidth: 140
                                            from: 0
                                            to: 24
                                            stepSize: 1
                                            snapMode: Slider.SnapAlways
                                            value: Services.StyleControl.effectiveRounding
                                            Accessible.name: "Corner rounding"
                                            onMoved: Config.Preferences.theme.rounding = Math.round(value)
                                        }

                                        Text {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            text: Services.StyleControl.effectiveRounding + " px"
                                            color: Config.Preferences.theme.rounding >= 0 ? Config.Theme.colHighlight : Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }
                                    }

                                    // Window gaps (0..24 px)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Window gaps"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Spacing between tiled Hyprland windows and screen edges"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.ThemedSlider {
                                            Layout.preferredWidth: 140
                                            from: 0
                                            to: 24
                                            stepSize: 1
                                            snapMode: Slider.SnapAlways
                                            value: Services.StyleControl.effectiveGaps
                                            Accessible.name: "Window gaps"
                                            onMoved: Config.Preferences.theme.gaps = Math.round(value)
                                        }

                                        Text {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            text: Services.StyleControl.effectiveGaps + " px"
                                            color: Config.Preferences.theme.gaps >= 0 ? Config.Theme.colHighlight : Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }
                                    }

                                    // Surface opacity (70..100%)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Surface opacity"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Shell surfaces and unfocused windows (pairs with blur)"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.ThemedSlider {
                                            Layout.preferredWidth: 140
                                            from: 70
                                            to: 100
                                            stepSize: 2
                                            snapMode: Slider.SnapAlways
                                            value: Services.StyleControl.effectiveSurfaceOpacity
                                            Accessible.name: "Surface opacity"
                                            onMoved: Config.Preferences.theme.surfaceOpacity = Math.round(value)
                                        }

                                        Text {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            text: Services.StyleControl.effectiveSurfaceOpacity + "%"
                                            color: Config.Preferences.theme.surfaceOpacity >= 70 ? Config.Theme.colHighlight : Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: Config.Theme.spaceXs
                                        implicitHeight: 1
                                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                                    }

                                    // Shadows (Auto / On / Off) + size
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Shadows"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Drop shadows under Hyprland windows and floating overlays"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Repeater {
                                            model: [
                                                { label: "Auto", value: "auto" },
                                                { label: "On", value: "on" },
                                                { label: "Off", value: "off" }
                                            ]
                                            delegate: Widgets.LabelButton {
                                                required property var modelData
                                                readonly property bool active: Config.Preferences.theme.shadowMode === modelData.value
                                                text: modelData.label
                                                contentHorizontalPadding: 10
                                                contentVerticalPadding: 6
                                                outlineOnFocus: true
                                                idleBackgroundColor: active ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                                hoverBackgroundColor: Config.Theme.colHighlightContainer
                                                idleTextColor: active ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                                hoverTextColor: Config.Theme.colOnHighlightContainer
                                                onClicked: Config.Preferences.theme.shadowMode = modelData.value
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: Services.StyleControl.effectiveShadowEnabled
                                        spacing: Config.Theme.spaceSm

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Shadow spread"
                                            color: Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }

                                        Widgets.ThemedSlider {
                                            Layout.preferredWidth: 140
                                            from: 8
                                            to: 48
                                            stepSize: 2
                                            snapMode: Slider.SnapAlways
                                            value: Services.StyleControl.effectiveShadowSize
                                            Accessible.name: "Shadow spread"
                                            onMoved: Config.Preferences.theme.shadowSize = Math.round(value)
                                        }

                                        Text {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            text: Services.StyleControl.effectiveShadowSize + " px"
                                            color: Config.Preferences.theme.shadowSize >= 0 ? Config.Theme.colHighlight : Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }
                                    }

                                    // Blur (Auto / On / Off) + strength
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Background blur"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: Services.StyleControl.effectiveBlurEnabled && Services.StyleControl.effectiveSurfaceOpacity >= 100
                                                    ? "Lower surface opacity below 100% to see frosted blur on shell panels"
                                                    : "Compositor blur behind translucent windows and Quickshell layers"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Repeater {
                                            model: [
                                                { label: "Auto", value: "auto" },
                                                { label: "On", value: "on" },
                                                { label: "Off", value: "off" }
                                            ]
                                            delegate: Widgets.LabelButton {
                                                required property var modelData
                                                readonly property bool active: Config.Preferences.theme.blurMode === modelData.value
                                                text: modelData.label
                                                contentHorizontalPadding: 10
                                                contentVerticalPadding: 6
                                                outlineOnFocus: true
                                                idleBackgroundColor: active ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                                hoverBackgroundColor: Config.Theme.colHighlightContainer
                                                idleTextColor: active ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                                hoverTextColor: Config.Theme.colOnHighlightContainer
                                                onClicked: Config.Preferences.theme.blurMode = modelData.value
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: Services.StyleControl.effectiveBlurEnabled
                                        spacing: Config.Theme.spaceSm

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Blur strength"
                                            color: Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }

                                        Widgets.ThemedSlider {
                                            Layout.preferredWidth: 140
                                            from: 2
                                            to: 14
                                            stepSize: 1
                                            snapMode: Slider.SnapAlways
                                            value: Services.StyleControl.effectiveBlurSize
                                            Accessible.name: "Blur strength"
                                            onMoved: Config.Preferences.theme.blurSize = Math.round(value)
                                        }

                                        Text {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            text: String(Services.StyleControl.effectiveBlurSize)
                                            color: Config.Preferences.theme.blurSize >= 0 ? Config.Theme.colHighlight : Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                        }
                                    }
                                }

                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Matugen color scheme"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSize
                                            }
                                            Text {
                                                text: "Controls how tones are derived from your wallpaper (synced with KDE/Qt)."
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        // Live palette preview swatches (including harmonized semantic hues)
                                        Row {
                                            spacing: 4
                                            Repeater {
                                                model: [
                                                    Config.Colors.md3.primary,
                                                    Config.Colors.md3.secondary,
                                                    Config.Colors.md3.tertiary,
                                                    Config.Colors.md3.green,
                                                    Config.Colors.md3.yellow,
                                                    Config.Colors.md3.blue,
                                                    Config.Colors.md3.error
                                                ]
                                                delegate: Rectangle {
                                                    required property color modelData
                                                    width: 14
                                                    height: 14
                                                    radius: Config.Theme.scaledRadius(7)
                                                    color: modelData
                                                    border.width: 1
                                                    border.color: Config.Theme.alpha(Config.Theme.colFg, 0.2)
                                                }
                                            }
                                        }

                                        Widgets.IconButton {
                                            iconName: "refresh"
                                            implicitWidth: 32
                                            implicitHeight: 32
                                            enabled: !Services.WallpaperManager.busy
                                            Accessible.name: "Regenerate palette from current wallpaper"
                                            ToolTip.text: "Regenerate palette"
                                            ToolTip.visible: hovered
                                            onClicked: Services.WallpaperManager.reapplyColors()
                                        }
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        columnSpacing: Config.Theme.spaceSm
                                        rowSpacing: Config.Theme.spaceSm

                                        Repeater {
                                            model: Services.WallpaperManager.colorSchemes

                                            delegate: Button {
                                                id: schemeCard
                                                required property var modelData
                                                readonly property bool selected: Services.WallpaperManager.currentScheme === modelData.id

                                                Layout.fillWidth: true
                                                implicitHeight: 56
                                                enabled: !Services.WallpaperManager.busy
                                                opacity: enabled ? 1 : 0.6
                                                activeFocusOnTab: true
                                                Accessible.name: modelData.label + ": " + modelData.description

                                                Keys.onReturnPressed: event => { clicked(); event.accepted = true; }
                                                Keys.onEnterPressed: event => { clicked(); event.accepted = true; }
                                                onClicked: Services.WallpaperManager.setColorScheme(modelData.id)

                                                contentItem: ColumnLayout {
                                                    spacing: 2
                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: schemeCard.modelData.label
                                                            color: schemeCard.selected
                                                                ? Config.Theme.colOnHighlightContainer
                                                                : Config.Theme.colFg
                                                            font.family: Config.Theme.fontFamily
                                                            font.pixelSize: Config.Theme.fontSizeSmall
                                                            font.weight: Config.Theme.fontWeightStrong
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            visible: schemeCard.selected
                                                            text: Config.Icons.glyph("check_circle")
                                                            font.family: Config.Icons.familyFor(text)
                                                            font.pixelSize: Config.Theme.iconSizeSm
                                                            font.variableAxes: Config.Icons.axes(true)
                                                            renderType: Config.Icons.renderType(true)
                                                            color: Config.Theme.colOnHighlightContainer
                                                        }
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: schemeCard.modelData.description
                                                        color: schemeCard.selected
                                                            ? Config.Theme.alpha(Config.Theme.colOnHighlightContainer, 0.82)
                                                            : Config.Theme.colTextSec
                                                        font.family: Config.Theme.fontFamily
                                                        font.weight: Config.Theme.fontWeight
                                                        font.pixelSize: Config.Theme.fontSizeCaption
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                leftPadding: 12
                                                rightPadding: 12
                                                topPadding: 8
                                                bottomPadding: 8

                                                background: Rectangle {
                                                    radius: Config.Theme.radiusControl
                                                    color: schemeCard.selected
                                                        ? Config.Theme.colHighlightContainer
                                                        : (schemeCard.hovered
                                                            ? Config.Theme.alpha(Config.Theme.colHighlight, Config.Theme.stateHoverOpacity)
                                                            : Config.Theme.colPanel)
                                                    border.width: (schemeCard.selected || schemeCard.activeFocus) ? 1 : Config.Theme.borderWidth
                                                    border.color: (schemeCard.selected || schemeCard.activeFocus)
                                                        ? Config.Theme.colHighlight
                                                        : Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.5)

                                                    Widgets.PressRipple { control: schemeCard }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: Config.Theme.spaceXs
                                        implicitHeight: 1
                                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Source color"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "How Matugen picks the base color when a wallpaper changes"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.ThemedComboBox {
                                            Layout.preferredWidth: 160
                                            Layout.preferredHeight: 34
                                            popupAbove: false
                                            enabled: !Services.WallpaperManager.busy
                                            model: Services.WallpaperManager.sourcePreferences.map(item => item.label)
                                            currentIndex: {
                                                const cur = Services.WallpaperManager.currentPrefer;
                                                const idx = Services.WallpaperManager.sourcePreferences.findIndex(item => item.id === cur);
                                                return idx >= 0 ? idx : 0;
                                            }
                                            Accessible.name: "Source color preference"
                                            onActivated: index => Services.WallpaperManager.setSourcePrefer(
                                                Services.WallpaperManager.sourcePreferences[index].id)
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: Services.WallpaperManager.sourceColors.length > 0
                                        spacing: Config.Theme.spaceSm

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Extracted from current wallpaper"
                                            color: Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSizeCaption
                                        }

                                        Repeater {
                                            model: Services.WallpaperManager.sourceColors
                                            delegate: Button {
                                                id: swatchButton
                                                required property string modelData
                                                required property int index
                                                readonly property bool active: Services.WallpaperManager.currentSourceIndex === index
                                                    || (Services.WallpaperManager.currentSourceIndex < 0
                                                        && String(Config.Colors.md3.source_color).toLowerCase() === modelData.toLowerCase())

                                                implicitWidth: 28
                                                implicitHeight: 28
                                                enabled: !Services.WallpaperManager.busy
                                                activeFocusOnTab: true
                                                Accessible.name: "Use wallpaper color " + modelData
                                                ToolTip.text: modelData + (active ? " (active)" : "")
                                                ToolTip.visible: hovered

                                                Keys.onReturnPressed: event => { clicked(); event.accepted = true; }
                                                Keys.onEnterPressed: event => { clicked(); event.accepted = true; }
                                                onClicked: Services.WallpaperManager.setSourceColorIndex(index)

                                                contentItem: Item {}
                                                background: Rectangle {
                                                    radius: Config.Theme.scaledRadius(14)
                                                    color: swatchButton.modelData
                                                    border.width: (swatchButton.active || swatchButton.activeFocus || swatchButton.hovered) ? 2 : 1
                                                    border.color: (swatchButton.active || swatchButton.activeFocus)
                                                        ? Config.Theme.colFg
                                                        : Config.Theme.alpha(Config.Theme.colFg, 0.3)
                                                    scale: swatchButton.hovered ? 1.1 : 1.0
                                                    Behavior on scale {
                                                        NumberAnimation {
                                                            duration: Config.Theme.motionFast
                                                            easing.type: Easing.BezierSpline
                                                            easing.bezierCurve: Config.Theme.curveSpatialFast
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: Config.Theme.spaceXs
                                        implicitHeight: 1
                                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Contrast"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Boosts contrast of text, borders and accent tones"
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Repeater {
                                            model: Services.WallpaperManager.contrastOptions
                                            delegate: Widgets.LabelButton {
                                                required property var modelData
                                                readonly property bool active: Math.abs(Services.WallpaperManager.currentContrast - modelData.value) < 0.05
                                                text: modelData.label
                                                enabled: !Services.WallpaperManager.busy
                                                contentHorizontalPadding: 12
                                                contentVerticalPadding: 6
                                                outlineOnFocus: true
                                                idleBackgroundColor: active ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                                hoverBackgroundColor: Config.Theme.colHighlightContainer
                                                idleTextColor: active ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                                hoverTextColor: Config.Theme.colOnHighlightContainer
                                                onClicked: Services.WallpaperManager.setContrast(modelData.value)
                                            }
                                        }
                                    }
                                }
                            }

                            // 1: Bar
                            ColumnLayout {
                                visible: root.activeSection === 1
                                Layout.fillWidth: true
                                spacing: Config.Theme.spaceMd

                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Bar layout"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Edge-to-edge bar or docked center notch with floating corner pills."
                                                color: Config.Theme.colTextSec
                                                wrapMode: Text.WordWrap
                                                Layout.fillWidth: true
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Repeater {
                                            model: [
                                                { label: "Full", value: "full" },
                                                { label: "Notch", value: "notch" }
                                            ]
                                            delegate: Widgets.LabelButton {
                                                required property var modelData
                                                readonly property bool active: (Config.Preferences.bar.layout || "full") === modelData.value
                                                text: modelData.label
                                                contentHorizontalPadding: 12
                                                contentVerticalPadding: 6
                                                outlineOnFocus: true
                                                idleBackgroundColor: active ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                                hoverBackgroundColor: Config.Theme.colHighlightContainer
                                                idleTextColor: active ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                                hoverTextColor: Config.Theme.colOnHighlightContainer
                                                onClicked: Config.Preferences.bar.layout = modelData.value
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: Config.Theme.spaceXs
                                        implicitHeight: 1
                                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "AI sidebar button"
                                        accessibleLabel: "Show the AI assistant sidebar button in the bar"
                                        checked: Config.Preferences.bar.showAiButton
                                        hint: "Shows a discrete sparkle button on the left of the bar to toggle the AI sidebar (Super+Shift+A works either way)."
                                        onToggled: Config.Preferences.bar.showAiButton = checked
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "Focused application"
                                        accessibleLabel: "Show the focused application in the bar"
                                        checked: Config.Preferences.bar.showFocusedApp
                                        hint: "Shows the title of the focused window on the left of the bar."
                                        onToggled: Config.Preferences.bar.showFocusedApp = checked
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "Date in bar"
                                        accessibleLabel: "Show the date in the bar"
                                        checked: Config.Preferences.bar.showDate
                                        hint: "Adds the date next to the clock. Clicking the clock opens the calendar either way."
                                        onToggled: Config.Preferences.bar.showDate = checked
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "System tray"
                                        accessibleLabel: "Show system tray icons in the bar"
                                        checked: Config.Preferences.bar.showTray
                                        hint: "Shows tray icons from background apps (Discord, Steam...) in the bar."
                                        onToggled: Config.Preferences.bar.showTray = checked
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "Device controls"
                                        accessibleLabel: "Show volume, battery, Wi-Fi, Bluetooth and Do Not Disturb in the bar"
                                        checked: Config.Preferences.bar.showDeviceIndicators
                                        hint: "Shows the volume, battery, Wi-Fi, Bluetooth and Do Not Disturb indicators. Clicking them opens the matching panel."
                                        onToggled: Config.Preferences.bar.showDeviceIndicators = checked
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "System status"
                                        accessibleLabel: "Show CPU and memory indicators in the bar"
                                        checked: Config.Preferences.bar.showSystemStatus
                                        hint: "Shows CPU and memory usage in the bar. Clicking opens the system usage details."
                                        onToggled: Config.Preferences.bar.showSystemStatus = checked
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "Media"
                                        accessibleLabel: "Show the media player in the bar"
                                        checked: Config.Preferences.bar.showMedia
                                        hint: "Shows the current song and playback controls while a player is active."
                                        onToggled: Config.Preferences.bar.showMedia = checked
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: Config.Theme.spaceXs
                                        implicitHeight: 1
                                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Quick actions position"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                            }
                                            Text {
                                                text: "Where clickable toggles (microphone, caffeine, night light, active profile, recording) appear in the bar."
                                                color: Config.Theme.colTextSec
                                                wrapMode: Text.WordWrap
                                                Layout.fillWidth: true
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Repeater {
                                            model: [
                                                { label: "Left", value: "left" },
                                                { label: "Right", value: "right" }
                                            ]
                                            delegate: Widgets.LabelButton {
                                                required property var modelData
                                                readonly property bool active: (Config.Preferences.bar.quickActionsPosition || "right") === modelData.value
                                                text: modelData.label
                                                contentHorizontalPadding: 12
                                                contentVerticalPadding: 6
                                                outlineOnFocus: true
                                                idleBackgroundColor: active ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                                hoverBackgroundColor: Config.Theme.colHighlightContainer
                                                idleTextColor: active ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                                hoverTextColor: Config.Theme.colOnHighlightContainer
                                                onClicked: Config.Preferences.bar.quickActionsPosition = modelData.value
                                            }
                                        }
                                    }
                                }
                            }

                            // 2: Shell
                            ColumnLayout {
                                visible: root.activeSection === 2
                                Layout.fillWidth: true
                                spacing: Config.Theme.spaceMd

                                SettingCard {
                                    Text {
                                        text: "Launcher"
                                        color: Config.Theme.colFg
                                        font.family: Config.Theme.fontFamily
                                        font.weight: Config.Theme.fontWeightStrong
                                        font.pixelSize: Config.Theme.fontSize
                                    }

                                    Widgets.PreferenceSwitch {
                                        Layout.fillWidth: true
                                        text: "Prioritize used apps"
                                        accessibleLabel: "Prioritize recently used applications when launcher results tie"
                                        checked: Config.Preferences.launcher.prioritizeUsage
                                        hint: "When launcher results match equally well, apps you open more often come first. Off: alphabetical order."
                                        onToggled: Config.Preferences.launcher.prioritizeUsage = checked
                                    }
                                }

                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        HoverHandler { id: durationHover }

                                        Widgets.HintToolTip {
                                            text: "How long notification pop-ups stay on screen. Apps that set their own duration keep it."
                                            shown: durationHover.hovered || durationSlider.hovered
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Default notification duration"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSize
                                            }
                                            Text {
                                                text: "Applies when notifications do not set their own timeout."
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Text {
                                            text: Config.Preferences.notifications.defaultTimeoutSeconds + " s"
                                            color: Config.Theme.colHighlight
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSize
                                        }
                                    }

                                    Widgets.ThemedSlider {
                                        id: durationSlider
                                        Layout.fillWidth: true
                                        from: 1
                                        to: 10
                                        stepSize: 1
                                        value: Config.Preferences.notifications.defaultTimeoutSeconds
                                        Accessible.name: "Default notification duration in seconds"
                                        onMoved: {
                                            Config.Preferences.notifications.defaultTimeoutSeconds = Math.round(value);
                                            value = Qt.binding(() => Config.Preferences.notifications.defaultTimeoutSeconds);
                                        }
                                    }
                                }
                            }

                            // 3: Network
                            ColumnLayout {
                                visible: root.activeSection === 3
                                Layout.fillWidth: true
                                spacing: Config.Theme.spaceMd

                                SettingCard {
                                    ArchParts.DnsSection {
                                        showDivider: false
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: Services.DnsControl.activeUuid === ""
                                        text: "No active network connection detected."
                                        color: Config.Theme.colTextSec
                                        font.family: Config.Theme.fontFamily
                                        font.weight: Config.Theme.fontWeight
                                        font.pixelSize: Config.Theme.fontSizeSmall
                                    }
                                }
                            }

                            // 4: AI
                            ColumnLayout {
                                id: aiSection
                                visible: root.activeSection === 4
                                Layout.fillWidth: true
                                spacing: Config.Theme.spaceMd

                                readonly property var allProviderEntries: {
                                    const list = [{
                                        id: "auto",
                                        label: "Auto (Ollama → API → CLI)"
                                    }];
                                    for (let i = 0; i < Services.AiChat.providers.length; i++) {
                                        const p = Services.AiChat.providers[i];
                                        list.push({
                                            id: p.id,
                                            label: p.label + " — " + p.detail
                                        });
                                    }
                                    return list;
                                }

                                readonly property var apiKeyProviders: [
                                    { id: "gemini_api", label: "Gemini API (Google AI Studio)" },
                                    { id: "openai", label: "OpenAI API" },
                                    { id: "openrouter", label: "OpenRouter" },
                                    { id: "anthropic", label: "Anthropic API" },
                                    { id: "custom", label: "Custom OpenAI-compatible API" }
                                ]

                                property int selectedApiKeyIndex: 0
                                readonly property string selectedApiKeyProvider: apiKeyProviders[selectedApiKeyIndex]?.id || "gemini_api"
                                readonly property var availableModels: Services.AiChat.suggestedModelsFor(Services.AiChat.effectiveProvider)

                                // Card 1: Active backend, model & system prompt
                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "Active backend"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSize
                                            }
                                            Text {
                                                text: "Resolved: " + Services.AiChat.activeDisplayLabel
                                                color: Services.AiChat.effectiveProvider
                                                    ? Config.Theme.colHighlight : Config.Theme.colYellow
                                                font.family: Config.Theme.fontFamily
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }

                                        Widgets.LabelButton {
                                            text: Services.AiChat.detecting ? "Scanning..." : "Refresh"
                                            enabled: !Services.AiChat.detecting
                                            contentHorizontalPadding: 12
                                            contentVerticalPadding: 6
                                            outlineOnFocus: true
                                            idleBackgroundColor: Config.Theme.colPanel
                                            hoverBackgroundColor: Config.Theme.colHighlightContainer
                                            idleTextColor: Config.Theme.colTextSec
                                            hoverTextColor: Config.Theme.colOnHighlightContainer
                                            onClicked: Services.AiChat.refreshDetection()
                                        }
                                    }

                                    Widgets.ThemedComboBox {
                                        Layout.fillWidth: true
                                        implicitHeight: 36
                                        popupAbove: false
                                        model: aiSection.allProviderEntries.map(e => e.label)
                                        currentIndex: {
                                            const cur = Services.AiChat.configuredProvider;
                                            for (let i = 0; i < aiSection.allProviderEntries.length; i++) {
                                                if (aiSection.allProviderEntries[i].id === cur)
                                                    return i;
                                            }
                                            return 0;
                                        }
                                        onActivated: index => {
                                            if (index >= 0 && index < aiSection.allProviderEntries.length)
                                                Services.AiChat.selectProvider(aiSection.allProviderEntries[index].id);
                                        }
                                    }

                                    Text {
                                        Layout.topMargin: Config.Theme.spaceXs
                                        text: aiSection.availableModels.length > 0
                                            ? ("Model (" + aiSection.availableModels.length + " available)")
                                            : "Model override (leave blank for backend default)"
                                        color: Config.Theme.colTextSec
                                        font.family: Config.Theme.fontFamily
                                        font.pixelSize: Config.Theme.fontSizeCaption
                                    }

                                    Widgets.ThemedComboBox {
                                        id: settingsModelCombo
                                        visible: aiSection.availableModels.length > 0
                                        Layout.fillWidth: true
                                        implicitHeight: 36
                                        popupAbove: false
                                        popupMaxHeight: 260
                                        model: ["Backend default"].concat(aiSection.availableModels)
                                        currentIndex: {
                                            const chosen = String(Config.Preferences.ai.model || "").trim();
                                            if (!chosen)
                                                return 0;
                                            const idx = aiSection.availableModels.indexOf(chosen);
                                            return idx >= 0 ? (idx + 1) : 0;
                                        }
                                        onActivated: index => {
                                            if (index <= 0)
                                                Services.AiChat.selectModel("");
                                            else if (index - 1 < aiSection.availableModels.length)
                                                Services.AiChat.selectModel(aiSection.availableModels[index - 1]);
                                        }
                                    }

                                    Widgets.ThemedTextField {
                                        id: modelField
                                        Layout.fillWidth: true
                                        implicitHeight: 36
                                        placeholderText: aiSection.availableModels.length > 0
                                            ? "Or type a custom model ID..."
                                            : (Services.AiChat.activeModelName || "Default model")
                                        text: Config.Preferences.ai.model
                                        onEditingFinished: Services.AiChat.selectModel(text)
                                    }

                                    Text {
                                        Layout.topMargin: Config.Theme.spaceXs
                                        text: "System prompt (optional)"
                                        color: Config.Theme.colTextSec
                                        font.family: Config.Theme.fontFamily
                                        font.pixelSize: Config.Theme.fontSizeCaption
                                    }

                                    Widgets.ThemedTextField {
                                        id: systemPromptField
                                        Layout.fillWidth: true
                                        implicitHeight: 36
                                        placeholderText: "e.g. Answer concisely in Portuguese."
                                        text: Config.Preferences.ai.systemPrompt
                                        onEditingFinished: Config.Preferences.ai.systemPrompt = text.trim()
                                    }
                                }

                                // Card 2: Local Ollama & Installed CLIs
                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Local Ollama & Installed CLIs"
                                            color: Config.Theme.colFg
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeightStrong
                                            font.pixelSize: Config.Theme.fontSize
                                        }

                                        Rectangle {
                                            implicitHeight: 22
                                            implicitWidth: ollamaBadge.implicitWidth + 14
                                            radius: Config.Theme.scaledRadius(11)
                                            color: Services.AiChat.ollamaRunning
                                                ? Config.Theme.alpha(Config.Theme.colGreen, 0.18)
                                                : Config.Theme.alpha(Config.Theme.colTextSec, 0.14)

                                            Text {
                                                id: ollamaBadge
                                                anchors.centerIn: parent
                                                text: Services.AiChat.ollamaRunning
                                                    ? ("Ollama online (" + Services.AiChat.ollamaModels.length + ")")
                                                    : "Ollama offline"
                                                color: Services.AiChat.ollamaRunning
                                                    ? Config.Theme.colGreen : Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        Widgets.ThemedTextField {
                                            id: ollamaUrlField
                                            Layout.fillWidth: true
                                            implicitHeight: 34
                                            placeholderText: "http://127.0.0.1:11434"
                                            text: Config.Preferences.ai.ollamaUrl
                                            onEditingFinished: {
                                                Config.Preferences.ai.ollamaUrl = text.trim() || "http://127.0.0.1:11434";
                                                Services.AiChat.refreshDetection();
                                            }
                                        }

                                        Widgets.LabelButton {
                                            text: "Use Ollama"
                                            enabled: Services.AiChat.ollamaRunning && Services.AiChat.ollamaModels.length > 0
                                            contentHorizontalPadding: 12
                                            contentVerticalPadding: 6
                                            idleBackgroundColor: Services.AiChat.configuredProvider === "ollama"
                                                ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                            hoverBackgroundColor: Config.Theme.colHighlightContainer
                                            idleTextColor: Services.AiChat.configuredProvider === "ollama"
                                                ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                            hoverTextColor: Config.Theme.colOnHighlightContainer
                                            onClicked: Services.AiChat.selectProvider("ollama")
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: Config.Theme.spaceXs
                                        implicitHeight: 1
                                        color: Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.4)
                                    }

                                    Repeater {
                                        model: Services.AiChat.detectedClis
                                        delegate: RowLayout {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            spacing: Config.Theme.spaceSm

                                            Text {
                                                text: Config.Icons.glyph("terminal")
                                                font.family: Config.Icons.familyFor(text)
                                                font.pixelSize: Config.Theme.iconSizeSm
                                                color: modelData.available ? Config.Theme.colHighlight : Config.Theme.colMuted
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0
                                                Text {
                                                    text: modelData.name
                                                    color: modelData.available ? Config.Theme.colFg : Config.Theme.colTextSec
                                                    font.family: Config.Theme.fontFamily
                                                    font.weight: Config.Theme.fontWeightStrong
                                                    font.pixelSize: Config.Theme.fontSizeSmall
                                                }
                                                Text {
                                                    text: modelData.available ? modelData.path : ("Command '" + modelData.binary + "' not found")
                                                    color: Config.Theme.colTextSec
                                                    font.family: Config.Theme.fontFamily
                                                    font.pixelSize: Config.Theme.fontSizeCaption
                                                    elide: Text.ElideMiddle
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            Widgets.LabelButton {
                                                text: Services.AiChat.configuredProvider === modelData.id ? "Active" : "Use"
                                                enabled: Boolean(modelData.available)
                                                contentHorizontalPadding: 10
                                                contentVerticalPadding: 5
                                                idleBackgroundColor: Services.AiChat.configuredProvider === modelData.id
                                                    ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                                hoverBackgroundColor: Config.Theme.colHighlightContainer
                                                idleTextColor: Services.AiChat.configuredProvider === modelData.id
                                                    ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                                hoverTextColor: Config.Theme.colOnHighlightContainer
                                                onClicked: Services.AiChat.selectProvider(modelData.id)
                                            }
                                        }
                                    }
                                }

                                // Card 3: API Keys & Custom Endpoint
                                SettingCard {
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        Text {
                                            text: Config.Icons.glyph("key")
                                            font.family: Config.Icons.familyFor(text)
                                            font.pixelSize: Config.Theme.iconSizeSm
                                            color: Config.Theme.colHighlight
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: "API Keys"
                                                color: Config.Theme.colFg
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeightStrong
                                                font.pixelSize: Config.Theme.fontSize
                                            }
                                            Text {
                                                text: "Stored locally in ~/.local/share/quickshell/ai_secrets.json (chmod 600, never backed up to git)."
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                                wrapMode: Text.WordWrap
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        Widgets.ThemedComboBox {
                                            Layout.fillWidth: true
                                            implicitHeight: 36
                                            popupAbove: false
                                            model: aiSection.apiKeyProviders.map(p => {
                                                const has = Boolean(Services.AiChat.apiKeysConfigured[p.id]);
                                                return p.label + (has ? " ✓" : "");
                                            })
                                            currentIndex: aiSection.selectedApiKeyIndex
                                            onActivated: index => {
                                                aiSection.selectedApiKeyIndex = index;
                                                apiKeyInput.text = "";
                                            }
                                        }

                                        Widgets.LabelButton {
                                            text: Services.AiChat.configuredProvider === aiSection.selectedApiKeyProvider
                                                ? "Active" : "Use"
                                            enabled: Services.AiChat.isProviderAvailable(aiSection.selectedApiKeyProvider)
                                            contentHorizontalPadding: 12
                                            contentVerticalPadding: 6
                                            idleBackgroundColor: Services.AiChat.configuredProvider === aiSection.selectedApiKeyProvider
                                                ? Config.Theme.colHighlightContainer : Config.Theme.colPanel
                                            hoverBackgroundColor: Config.Theme.colHighlightContainer
                                            idleTextColor: Services.AiChat.configuredProvider === aiSection.selectedApiKeyProvider
                                                ? Config.Theme.colOnHighlightContainer : Config.Theme.colTextSec
                                            hoverTextColor: Config.Theme.colOnHighlightContainer
                                            onClicked: Services.AiChat.selectProvider(aiSection.selectedApiKeyProvider)
                                        }
                                    }

                                    Widgets.ThemedTextField {
                                        id: customBaseUrlField
                                        visible: aiSection.selectedApiKeyProvider === "custom"
                                        Layout.fillWidth: true
                                        implicitHeight: 36
                                        placeholderText: "Custom Base URL (e.g. https://api.groq.com/openai/v1)"
                                        text: Config.Preferences.ai.customBaseUrl
                                        onEditingFinished: Config.Preferences.ai.customBaseUrl = text.trim()
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Config.Theme.spaceSm

                                        Widgets.ThemedTextField {
                                            id: apiKeyInput
                                            Layout.fillWidth: true
                                            implicitHeight: 36
                                            echoMode: TextInput.Password
                                            placeholderText: Services.AiChat.apiKeysConfigured[aiSection.selectedApiKeyProvider]
                                                ? "Key saved (paste new key to replace)"
                                                : "Paste API key..."
                                            onAccepted: {
                                                if (text.trim()) {
                                                    Services.AiChat.saveApiKey(aiSection.selectedApiKeyProvider, text);
                                                    text = "";
                                                }
                                            }
                                        }

                                        Widgets.LabelButton {
                                            text: "Save"
                                            enabled: !Services.AiChat.savingSecret && apiKeyInput.text.trim().length > 0
                                            contentHorizontalPadding: 12
                                            contentVerticalPadding: 6
                                            idleBackgroundColor: Config.Theme.colHighlightContainer
                                            hoverBackgroundColor: Config.Theme.colHighlight
                                            idleTextColor: Config.Theme.colOnHighlightContainer
                                            hoverTextColor: Config.Theme.colOnHighlight
                                            onClicked: {
                                                Services.AiChat.saveApiKey(aiSection.selectedApiKeyProvider, apiKeyInput.text);
                                                apiKeyInput.text = "";
                                            }
                                        }

                                        Widgets.LabelButton {
                                            text: "Clear"
                                            enabled: !Services.AiChat.savingSecret
                                                && Boolean(Services.AiChat.apiKeysConfigured[aiSection.selectedApiKeyProvider])
                                            contentHorizontalPadding: 10
                                            contentVerticalPadding: 6
                                            idleBackgroundColor: Config.Theme.colPanel
                                            hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colRed, 0.2)
                                            idleTextColor: Config.Theme.colTextSec
                                            hoverTextColor: Config.Theme.colRed
                                            onClicked: Services.AiChat.saveApiKey(aiSection.selectedApiKeyProvider, "")
                                        }
                                    }

                                    Text {
                                        visible: Services.AiChat.secretNotice !== ""
                                        text: Services.AiChat.secretNotice
                                        color: Config.Theme.colHighlight
                                        font.family: Config.Theme.fontFamily
                                        font.pixelSize: Config.Theme.fontSizeCaption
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
