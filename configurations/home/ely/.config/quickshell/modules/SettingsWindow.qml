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

    function closeWindow() {
        Services.WindowControl.settingsVisible = false;
        Services.WindowControl.settingsMonitor = null;
    }

    function selectSection(index) {
        const clamped = Math.max(0, Math.min(index, sections.length - 1));
        activeSection = clamped;
        contentFlickable.contentY = 0;
    }

    function focusActiveNav() {
        const item = navRepeater.itemAt(activeSection);
        if (item)
            item.forceActiveFocus();
    }

    function handleGlobalKey(event) {
        if (event.key === Qt.Key_Escape) {
            closeWindow();
            event.accepted = true;
            return true;
        }
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_4) {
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
        contentFlickable.contentY = 0;
        Services.WallpaperManager.refreshSourceColors();
        Qt.callLater(() => {
            if (root.requestedVisible)
                root.focusActiveNav();
        });
    }

    Component.onCompleted: prepareWindow()
    onRequestedVisibleChanged: {
        if (requestedVisible)
            prepareWindow();
        else
            openPrepared = false;
    }

    contentItem {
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
                onClicked: mouse => mouse.accepted = true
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
                            text: "Ctrl+1-4 sections · ESC close"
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
                        }
                    }
                }
            }
        }
    }
}
