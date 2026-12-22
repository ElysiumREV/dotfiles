import ".." as Config
import "../services" as Services
import "../widgets" as Widgets
import "./AiMarkdown.js" as AiMarkdown
import "./PopupGeometry.js" as PopupGeometry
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
    property real enterProgress: 0
    property bool openPrepared: false
    property string activeTab: "ai"

    // Extensible tab registry: the tab strip appears automatically once a
    // second tab is added to the left sidebar.
    readonly property var tabs: [
        { id: "ai", label: "AI", icon: "auto_awesome" }
    ]

    readonly property bool requestedVisible: Services.WindowControl.leftSidebarVisible
        && Hyprland.monitorFor(targetScreen) === Services.WindowControl.leftSidebarMonitor

    readonly property var quickProviders: Services.AiChat.quickProviders
    readonly property var activeModels: Services.AiChat.suggestedModelsFor(Services.AiChat.effectiveProvider)
    readonly property string monoFont: Config.Theme.styleId === "terminal"
        ? Config.Theme.fontFamily : "JetBrainsMono Nerd Font"

    readonly property int compactWidth: PopupGeometry.widthForScreen(targetScreen, 450, 24)
    readonly property int expandedWidth: PopupGeometry.widthForScreen(
        targetScreen,
        Math.min(720, Math.round((targetScreen?.width ?? 1280) * 0.48)),
        24
    )

    readonly property var markdownTheme: ({
        accent: Config.Theme.colHighlight.toString(),
        muted: Config.Theme.colTextSec.toString(),
        codeBg: Config.Theme.colBg.toString(),
        codeFg: Config.Theme.colHighlight.toString(),
        monoFont: monoFont
    })

    function closeSidebar() {
        Services.WindowControl.leftSidebarVisible = false;
        Services.WindowControl.leftSidebarMonitor = null;
    }

    function openAiSettings() {
        Services.WindowControl.openSettings(Hyprland.monitorFor(targetScreen), "ai");
    }

    function sendCurrentPrompt() {
        if (Services.AiChat.streaming) {
            Services.AiChat.stopGeneration();
            return;
        }
        const text = promptInput.text;
        if (!text.trim())
            return;
        if (Services.AiChat.sendMessage(text)) {
            promptInput.text = "";
            Qt.callLater(() => scrollToBottom(true));
        }
    }

    function appendClipboardToPrompt() {
        const clip = Services.AiChat.latestClipboardText();
        if (!clip)
            return;
        const current = promptInput.text;
        promptInput.text = current.trim() ? (current + "\n\n" + clip) : clip;
        promptInput.cursorPosition = promptInput.text.length;
        promptInput.forceActiveFocus();
    }

    function runClipboardStarter(prefix) {
        const clip = Services.AiChat.latestClipboardText();
        if (!clip) {
            promptInput.text = prefix + "\n\n";
            promptInput.cursorPosition = promptInput.text.length;
            promptInput.forceActiveFocus();
            return;
        }
        if (Services.AiChat.sendMessage(prefix + "\n\n" + clip))
            Qt.callLater(() => scrollToBottom(true));
    }

    function scrollToBottom(force) {
        if (!chatFlick || Services.AiChat.messageCount === 0)
            return;
        const maxY = chatFlick.maxContentY;
        if (force || (maxY - chatFlick.contentY) < 280)
            chatFlick.contentY = maxY;
    }

    function prepareOpen() {
        if (!requestedVisible || openPrepared)
            return;
        openPrepared = true;
        enterProgress = 0;
        openAnimation.restart();
        if (!Services.AiChat.detectedOnce)
            Services.AiChat.refreshDetection();
        Qt.callLater(() => {
            if (root.requestedVisible) {
                promptInput.forceActiveFocus();
                scrollToBottom(true);
            }
        });
    }

    Component.onCompleted: prepareOpen()
    onRequestedVisibleChanged: {
        if (requestedVisible) {
            prepareOpen();
        } else {
            openPrepared = false;
            enterProgress = 0;
        }
    }

    NumberAnimation {
        id: openAnimation
        target: root
        property: "enterProgress"
        from: 0
        to: 1
        duration: Config.Theme.motionEnter
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Config.Theme.curveEnter
    }

    color: "transparent"
    screen: targetScreen
    visible: requestedVisible || keepVisible
    focusable: requestedVisible
    implicitWidth: Services.AiChat.sidebarExpanded ? expandedWidth : compactWidth
    implicitHeight: Math.max(1, (targetScreen?.height ?? 720) - Config.Theme.barHeight - 24)
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: requestedVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Config.Theme.motionDefault
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveSpatialDefault
        }
    }

    anchors {
        top: true
        left: true
        bottom: true
    }

    margins {
        top: Config.Theme.barHeight + 8
        left: 8
        bottom: 8
    }

    Widgets.FocusDismissBehavior {
        window: root
        active: root.requestedVisible
        dismissAction: () => root.closeSidebar()
    }

    contentItem {
        focus: root.requestedVisible
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.closeSidebar();
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_L) {
                Services.AiChat.clearConversation();
                event.accepted = true;
            }
        }
    }

    Widgets.SurfaceCard {
        id: cardSurface
        anchors.fill: parent
        opacity: root.requestedVisible ? root.enterProgress : 0
        transform: Translate { x: (1 - root.enterProgress) * -18 }
        surfaceColor: Config.Theme.colPanel
        cornerRadius: Config.Theme.radiusPanel
        outlineOpacity: 0.72

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Config.Theme.spaceLg
            spacing: Config.Theme.spaceMd

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: Config.Theme.spaceXs

                Rectangle {
                    width: 34
                    height: 34
                    radius: Config.Theme.radiusControl
                    color: Config.Theme.alpha(Config.Theme.colHighlight, 0.16)

                    Text {
                        id: headerSparkleIcon
                        anchors.centerIn: parent
                        text: Config.Icons.glyph("auto_awesome")
                        font.family: Config.Icons.familyFor(text)
                        font.pixelSize: Config.Theme.iconSizeMd
                        font.variableAxes: Config.Icons.axes(true)
                        renderType: Config.Icons.renderType(true)
                        color: Config.Theme.colHighlight

                        SequentialAnimation on opacity {
                            running: Services.AiChat.streaming
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.45; to: 1.0; duration: 600; easing.type: Easing.InOutQuad }
                            NumberAnimation { from: 1.0; to: 0.45; duration: 600; easing.type: Easing.InOutQuad }
                            onStopped: headerSparkleIcon.opacity = 1.0
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: "AI Assistant"
                        color: Config.Theme.colFg
                        font.family: Config.Theme.fontFamilyDisplay
                        font.weight: Config.Theme.fontWeightStrong
                        font.pixelSize: Config.Theme.fontSize
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Services.AiChat.streaming
                            ? ("Responding · " + Services.AiChat.activeDisplayLabel)
                            : Services.AiChat.activeDisplayLabel
                        color: Services.AiChat.effectiveProvider
                            ? Config.Theme.colTextSec : Config.Theme.colYellow
                        font.family: Config.Theme.fontFamily
                        font.weight: Config.Theme.fontWeight
                        font.pixelSize: Config.Theme.fontSizeCaption
                        elide: Text.ElideRight
                    }
                }

                Widgets.IconButton {
                    id: expandBtn
                    iconName: Services.AiChat.sidebarExpanded ? "close_fullscreen" : "open_in_full"
                    implicitWidth: 30
                    implicitHeight: 30
                    selected: Services.AiChat.sidebarExpanded
                    Accessible.name: Services.AiChat.sidebarExpanded ? "Compact width" : "Expand width"
                    onClicked: Services.AiChat.sidebarExpanded = !Services.AiChat.sidebarExpanded
                    Widgets.HintToolTip {
                        text: Services.AiChat.sidebarExpanded ? "Compact width" : "Expand width"
                        shown: expandBtn.hovered
                    }
                }

                Widgets.IconButton {
                    id: refreshBtn
                    iconName: "refresh"
                    implicitWidth: 30
                    implicitHeight: 30
                    enabled: !Services.AiChat.detecting
                    Accessible.name: "Refresh detected AI backends"
                    onClicked: Services.AiChat.refreshDetection()
                    Widgets.HintToolTip {
                        text: "Refresh Ollama & installed CLIs"
                        shown: refreshBtn.hovered
                    }
                }

                Widgets.IconButton {
                    id: clearBtn
                    iconName: "delete_sweep"
                    implicitWidth: 30
                    implicitHeight: 30
                    enabled: Services.AiChat.messageCount > 0 || Services.AiChat.lastError !== ""
                    Accessible.name: "Clear conversation"
                    onClicked: Services.AiChat.clearConversation()
                    Widgets.HintToolTip {
                        text: "New conversation (Ctrl+L)"
                        shown: clearBtn.hovered
                    }
                }

                Widgets.IconButton {
                    id: settingsBtn
                    iconName: "settings"
                    implicitWidth: 30
                    implicitHeight: 30
                    Accessible.name: "Open AI settings"
                    onClicked: root.openAiSettings()
                    Widgets.HintToolTip {
                        text: "Configure backends & API keys"
                        shown: settingsBtn.hovered
                    }
                }

                Widgets.IconButton {
                    id: closeBtn
                    iconName: "close"
                    implicitWidth: 30
                    implicitHeight: 30
                    Accessible.name: "Close sidebar"
                    onClicked: root.closeSidebar()
                }
            }

            // Extensible tab bar (hidden while only AI tab exists)
            RowLayout {
                visible: root.tabs.length > 1
                Layout.fillWidth: true
                spacing: Config.Theme.spaceXs

                Repeater {
                    model: root.tabs
                    delegate: Widgets.SegmentedTabButton {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.label
                        iconName: modelData.icon
                        selected: root.activeTab === modelData.id
                        onClicked: root.activeTab = modelData.id
                    }
                }
            }

            // Quick provider & model switcher
            RowLayout {
                Layout.fillWidth: true
                spacing: Config.Theme.spaceSm

                Widgets.ThemedComboBox {
                    id: providerCombo
                    Layout.fillWidth: true
                    implicitHeight: 34
                    popupAbove: false
                    emptyText: "Select backend"
                    model: root.quickProviders.map(p => p.label)
                    currentIndex: {
                        const cur = Services.AiChat.configuredProvider;
                        for (let i = 0; i < root.quickProviders.length; i++) {
                            if (root.quickProviders[i].id === cur)
                                return i;
                        }
                        return 0;
                    }
                    onActivated: index => {
                        if (index >= 0 && index < root.quickProviders.length)
                            Services.AiChat.selectProvider(root.quickProviders[index].id);
                    }
                }

                Widgets.ThemedComboBox {
                    id: modelCombo
                    visible: root.activeModels.length > 0
                    Layout.fillWidth: true
                    implicitHeight: 34
                    popupAbove: false
                    popupMaxHeight: 260
                    emptyText: "Default model"
                    model: ["Default"].concat(root.activeModels)
                    currentIndex: {
                        const chosen = String(Config.Preferences.ai.model || "").trim();
                        if (!chosen)
                            return 0;
                        const idx = root.activeModels.indexOf(chosen);
                        return idx >= 0 ? (idx + 1) : 0;
                    }
                    onActivated: index => {
                        if (index <= 0)
                            Services.AiChat.selectModel("");
                        else if (index - 1 < root.activeModels.length)
                            Services.AiChat.selectModel(root.activeModels[index - 1]);
                    }
                }
            }

            // Subtle divider
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.45)
            }

            // Conversation viewport
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Empty state
                ColumnLayout {
                    visible: Services.AiChat.messageCount === 0
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Config.Theme.spaceSm
                        rightMargin: Config.Theme.spaceSm
                    }
                    spacing: Config.Theme.spaceMd

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 52
                        height: 52
                        radius: Config.Theme.scaledRadius(26)
                        color: Config.Theme.alpha(Config.Theme.colHighlight, 0.14)

                        Text {
                            anchors.centerIn: parent
                            text: Config.Icons.glyph("auto_awesome")
                            font.family: Config.Icons.familyFor(text)
                            font.pixelSize: 26
                            font.variableAxes: Config.Icons.axes(true)
                            renderType: Config.Icons.renderType(true)
                            color: Config.Theme.colHighlight
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: Services.AiChat.effectiveProvider
                            ? "Ask anything, fast"
                            : "No AI backend configured yet"
                        color: Config.Theme.colFg
                        font.family: Config.Theme.fontFamilyDisplay
                        font.weight: Config.Theme.fontWeightStrong
                        font.pixelSize: Config.Theme.fontSizeLarge
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: Services.AiChat.effectiveProvider
                            ? ("Using " + Services.AiChat.activeDisplayLabel + ". Switch providers above or configure API keys & Ollama in Settings.")
                            : "Start Ollama locally, install a CLI (agy, claude, codex, gemini, opencode), or add an API key in Settings."
                        color: Config.Theme.colTextSec
                        font.family: Config.Theme.fontFamily
                        font.weight: Config.Theme.fontWeight
                        font.pixelSize: Config.Theme.fontSizeSmall
                    }

                    Widgets.LabelButton {
                        visible: !Services.AiChat.effectiveProvider
                        Layout.alignment: Qt.AlignHCenter
                        text: "Open AI Settings"
                        contentHorizontalPadding: 14
                        contentVerticalPadding: 8
                        idleBackgroundColor: Config.Theme.colHighlightContainer
                        hoverBackgroundColor: Config.Theme.colHighlight
                        idleTextColor: Config.Theme.colOnHighlightContainer
                        hoverTextColor: Config.Theme.colOnHighlight
                        onClicked: root.openAiSettings()
                    }

                    ColumnLayout {
                        visible: Boolean(Services.AiChat.effectiveProvider)
                        Layout.fillWidth: true
                        Layout.topMargin: Config.Theme.spaceSm
                        spacing: Config.Theme.spaceXs

                        Repeater {
                            model: [
                                {
                                    label: "Explain what's in my clipboard",
                                    prefix: "Explain the following concisely:"
                                },
                                {
                                    label: "Translate clipboard to English",
                                    prefix: "Translate the following to natural English:"
                                },
                                {
                                    label: "Summarize clipboard",
                                    prefix: "Summarize the key points of the following:"
                                }
                            ]

                            delegate: Button {
                                id: starterChip
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 38
                                onClicked: root.runClipboardStarter(modelData.prefix)

                                contentItem: RowLayout {
                                    spacing: Config.Theme.spaceSm
                                    Text {
                                        text: Config.Icons.glyph("content_paste")
                                        font.family: Config.Icons.familyFor(text)
                                        font.pixelSize: Config.Theme.iconSizeSm
                                        color: Config.Theme.colHighlight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: starterChip.modelData.label
                                        color: starterChip.hovered ? Config.Theme.colFg : Config.Theme.colTextSec
                                        font.family: Config.Theme.fontFamily
                                        font.weight: Config.Theme.fontWeight
                                        font.pixelSize: Config.Theme.fontSizeSmall
                                        elide: Text.ElideRight
                                    }
                                }

                                background: Rectangle {
                                    radius: Config.Theme.radiusControl
                                    color: starterChip.hovered
                                        ? Config.Theme.alpha(Config.Theme.colHighlight, 0.14)
                                        : Config.Theme.colSurface
                                    border.width: Config.Theme.borderWidth
                                    border.color: Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.55)
                                }
                            }
                        }
                    }
                }

                // Messages viewport (Flickable + Column + Repeater gives exact contentHeight
                // for variable-height markdown/code bubbles, preventing scrollbar jumps and
                // keeping the scroll-to-bottom button accurate to the pixel).
                Flickable {
                    id: chatFlick
                    visible: Services.AiChat.messageCount > 0
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: chatColumn.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick

                    readonly property real maxContentY: Math.max(0, contentHeight - height)
                    readonly property bool showScrollDown: maxContentY > 24 && (maxContentY - contentY) > 24

                    ScrollBar.vertical: Widgets.ThemeScrollBar {
                        policy: ScrollBar.AsNeeded
                    }

                    onContentHeightChanged: {
                        if (Services.AiChat.streaming)
                            Qt.callLater(() => root.scrollToBottom(false));
                    }

                    Column {
                        id: chatColumn
                        width: chatFlick.width - 10
                        topPadding: 4
                        bottomPadding: 8
                        spacing: Config.Theme.spaceMd

                        Repeater {
                            id: chatRepeater
                            model: Services.AiChat.messagesModel
                            onCountChanged: Qt.callLater(() => root.scrollToBottom(true))

                            delegate: Item {
                                id: msgRow
                                required property int index
                                required property string role
                                required property string content
                                required property bool error
                                required property string provider
                                required property string timestamp

                                readonly property bool isUser: role === "user"
                                readonly property bool isLastMessage: index === Services.AiChat.messageCount - 1
                                readonly property bool isStreamingThis: !isUser
                                    && Services.AiChat.streaming
                                    && index === Services.AiChat.activeAssistantIndex
                                readonly property var segments: (!isUser && !error)
                                    ? AiMarkdown.parseSegments(content, root.markdownTheme)
                                    : []

                                width: chatColumn.width
                                implicitHeight: isUser ? userContainer.implicitHeight : assistantCard.implicitHeight

                        // --- User message pill (right-aligned) ---
                        ColumnLayout {
                            id: userContainer
                            visible: msgRow.isUser
                            anchors.right: parent.right
                            width: Math.min(msgRow.width * 0.86, Math.max(96, userBody.implicitWidth + 32))
                            spacing: 3

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: userBody.implicitHeight + 22
                                radius: Config.Theme.radiusCard
                                color: Config.Theme.colHighlightContainer

                                TextEdit {
                                    id: userBody
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 14
                                        rightMargin: 14
                                    }
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: TextEdit.Wrap
                                    textFormat: TextEdit.PlainText
                                    text: msgRow.content
                                    color: Config.Theme.colOnHighlightContainer
                                    selectionColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.35)
                                    selectedTextColor: Config.Theme.colOnHighlightContainer
                                    font.family: Config.Theme.fontFamily
                                    font.weight: Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSize
                                }
                            }

                            Text {
                                visible: msgRow.timestamp !== ""
                                Layout.alignment: Qt.AlignRight
                                Layout.rightMargin: 4
                                text: msgRow.timestamp
                                color: Config.Theme.colMuted
                                font.family: Config.Theme.fontFamily
                                font.pixelSize: Config.Theme.fontSizeCaption - 1
                            }
                        }

                        // --- Assistant response card (open editorial layout + code cards) ---
                        Rectangle {
                            id: assistantCard
                            visible: !msgRow.isUser
                            width: msgRow.width
                            implicitHeight: assistantCol.implicitHeight + 26
                            radius: Config.Theme.radiusCard
                            color: msgRow.error
                                ? Config.Theme.alpha(Config.Theme.colRed, 0.12)
                                : Config.Theme.alpha(Config.Theme.colSurface, 0.85)
                            border.width: Config.Theme.borderWidth
                            border.color: msgRow.error
                                ? Config.Theme.alpha(Config.Theme.colRed, 0.45)
                                : Config.Theme.alpha(Config.Theme.colBorderSubtle, Config.Theme.cardOutlineOpacity * 0.8)

                            // Subtle left accent hairline
                            Rectangle {
                                anchors {
                                    left: parent.left
                                    top: parent.top
                                    bottom: parent.bottom
                                    leftMargin: 1
                                    topMargin: 10
                                    bottomMargin: 10
                                }
                                width: 3
                                radius: Config.Theme.scaledRadius(2)
                                color: msgRow.error
                                    ? Config.Theme.colRed
                                    : Config.Theme.alpha(Config.Theme.colHighlight, msgRow.isStreamingThis ? 0.95 : 0.55)
                            }

                            ColumnLayout {
                                id: assistantCol
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    topMargin: 12
                                    bottomMargin: 14
                                    leftMargin: 16
                                    rightMargin: 14
                                }
                                spacing: Config.Theme.spaceSm

                                // Assistant header: badge + timestamp + actions
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Config.Theme.spaceXs

                                    Text {
                                        text: Config.Icons.glyph("auto_awesome")
                                        font.family: Config.Icons.familyFor(text)
                                        font.pixelSize: 14
                                        color: msgRow.error ? Config.Theme.colRed : Config.Theme.colHighlight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: (msgRow.provider || "Assistant")
                                            + (msgRow.timestamp ? (" · " + msgRow.timestamp) : "")
                                        color: msgRow.error ? Config.Theme.colRed : Config.Theme.colTextSec
                                        font.family: Config.Theme.fontFamily
                                        font.weight: Config.Theme.fontWeightStrong
                                        font.pixelSize: Config.Theme.fontSizeCaption
                                        elide: Text.ElideRight
                                    }

                                    Widgets.IconButton {
                                        id: regenBtn
                                        visible: msgRow.isLastMessage && !Services.AiChat.streaming
                                        iconName: "refresh"
                                        iconSize: 15
                                        implicitWidth: 26
                                        implicitHeight: 26
                                        Accessible.name: "Regenerate response"
                                        onClicked: Services.AiChat.regenerateLast()
                                        Widgets.HintToolTip {
                                            text: "Regenerate response"
                                            shown: regenBtn.hovered
                                        }
                                    }

                                    Widgets.IconButton {
                                        id: copyMsgBtn
                                        property bool copied: false
                                        visible: !msgRow.isStreamingThis && msgRow.content.length > 0
                                        iconName: copied ? "check" : "content_copy"
                                        iconSize: 14
                                        implicitWidth: 26
                                        implicitHeight: 26
                                        selected: copied
                                        Accessible.name: "Copy full response"
                                        onClicked: {
                                            Services.AiChat.copyText(msgRow.content);
                                            copied = true;
                                            copiedReset.restart();
                                        }
                                        Widgets.HintToolTip {
                                            text: copyMsgBtn.copied ? "Copied!" : "Copy full response"
                                            shown: copyMsgBtn.hovered
                                        }

                                        Timer {
                                            id: copiedReset
                                            interval: 1500
                                            onTriggered: copyMsgBtn.copied = false
                                        }
                                    }
                                }

                                // Animated 3-dot wave before first token arrives
                                Row {
                                    visible: msgRow.isStreamingThis && msgRow.content.length === 0
                                    spacing: 6
                                    padding: 4

                                    Repeater {
                                        model: 3
                                        delegate: Rectangle {
                                            id: dot
                                            required property int index
                                            width: 7
                                            height: 7
                                            radius: Config.Theme.scaledRadius(4)
                                            color: Config.Theme.colHighlight
                                            opacity: 0.35

                                            SequentialAnimation {
                                                running: msgRow.isStreamingThis && msgRow.content.length === 0
                                                loops: Animation.Infinite
                                                PauseAnimation { duration: dot.index * 160 }
                                                ParallelAnimation {
                                                    NumberAnimation { target: dot; property: "opacity"; to: 1.0; duration: 320; easing.type: Easing.InOutQuad }
                                                    NumberAnimation { target: dot; property: "scale"; to: 1.25; duration: 320; easing.type: Easing.InOutQuad }
                                                }
                                                ParallelAnimation {
                                                    NumberAnimation { target: dot; property: "opacity"; to: 0.3; duration: 320; easing.type: Easing.InOutQuad }
                                                    NumberAnimation { target: dot; property: "scale"; to: 1.0; duration: 320; easing.type: Easing.InOutQuad }
                                                }
                                                PauseAnimation { duration: (2 - dot.index) * 160 }
                                            }
                                        }
                                    }
                                }

                                // Error body
                                TextEdit {
                                    visible: msgRow.error && msgRow.content.length > 0
                                    Layout.fillWidth: true
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: TextEdit.Wrap
                                    textFormat: TextEdit.PlainText
                                    text: msgRow.content
                                    color: Config.Theme.colRed
                                    font.family: Config.Theme.fontFamily
                                    font.pixelSize: Config.Theme.fontSizeSmall
                                }

                                // Segmented Markdown + Code Block Cards
                                Repeater {
                                    model: (!msgRow.error && !msgRow.isUser) ? msgRow.segments : []

                                    delegate: Item {
                                        id: segItem
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: modelData.kind === "code"
                                            ? codeCard.implicitHeight
                                            : richBody.implicitHeight

                                        // Rich Markdown text segment (selectable + clickable links)
                                        TextEdit {
                                            id: richBody
                                            visible: segItem.modelData.kind === "text"
                                            width: parent.width
                                            readOnly: true
                                            selectByMouse: true
                                            wrapMode: TextEdit.Wrap
                                            textFormat: TextEdit.RichText
                                            text: segItem.modelData.kind === "text" ? segItem.modelData.html : ""
                                            color: Config.Theme.colFg
                                            selectionColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.35)
                                            selectedTextColor: Config.Theme.colFg
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSize

                                            HoverHandler {
                                                cursorShape: richBody.hoveredLink !== ""
                                                    ? Qt.PointingHandCursor
                                                    : Qt.IBeamCursor
                                            }

                                            TapHandler {
                                                acceptedButtons: Qt.LeftButton
                                                onTapped: eventPoint => {
                                                    const url = richBody.linkAt(
                                                        eventPoint.position.x,
                                                        eventPoint.position.y
                                                    );
                                                    if (url)
                                                        Services.AiChat.openUrl(url);
                                                }
                                            }
                                        }

                                        // Dedicated Code Block Card
                                        Rectangle {
                                            id: codeCard
                                            visible: segItem.modelData.kind === "code"
                                            width: parent.width
                                            implicitHeight: codeHeader.implicitHeight + codeFlick.implicitHeight + 18
                                            radius: Config.Theme.radiusControl
                                            color: Config.Theme.colBg
                                            border.width: Config.Theme.borderWidth
                                            border.color: Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.65)
                                            clip: true

                                            // Language header + Copy button
                                            Rectangle {
                                                id: codeHeader
                                                anchors {
                                                    top: parent.top
                                                    left: parent.left
                                                    right: parent.right
                                                }
                                                implicitHeight: 30
                                                color: Config.Theme.alpha(Config.Theme.colSurface, 0.7)

                                                RowLayout {
                                                    anchors {
                                                        fill: parent
                                                        leftMargin: 10
                                                        rightMargin: 6
                                                    }
                                                    spacing: Config.Theme.spaceXs

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: segItem.modelData.kind === "code"
                                                            ? segItem.modelData.lang : ""
                                                        color: Config.Theme.colTextSec
                                                        font.family: root.monoFont
                                                        font.weight: Config.Theme.fontWeightStrong
                                                        font.pixelSize: Config.Theme.fontSizeCaption
                                                        elide: Text.ElideRight
                                                    }

                                                    Widgets.IconButton {
                                                        id: copyCodeBtn
                                                        property bool copied: false
                                                        iconName: copied ? "check" : "content_copy"
                                                        iconSize: 13
                                                        implicitWidth: 24
                                                        implicitHeight: 24
                                                        selected: copied
                                                        Accessible.name: "Copy code block"
                                                        onClicked: {
                                                            if (segItem.modelData.kind === "code") {
                                                                Services.AiChat.copyText(segItem.modelData.code);
                                                                copied = true;
                                                                codeCopiedTimer.restart();
                                                            }
                                                        }
                                                        Widgets.HintToolTip {
                                                            text: copyCodeBtn.copied ? "Copied!" : "Copy code"
                                                            shown: copyCodeBtn.hovered
                                                        }
                                                        Timer {
                                                            id: codeCopiedTimer
                                                            interval: 1500
                                                            onTriggered: copyCodeBtn.copied = false
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    anchors {
                                                        left: parent.left
                                                        right: parent.right
                                                        bottom: parent.bottom
                                                    }
                                                    height: 1
                                                    color: Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.4)
                                                }
                                            }

                                            // Horizontally scrollable monospace code area
                                            Flickable {
                                                id: codeFlick
                                                anchors {
                                                    top: codeHeader.bottom
                                                    left: parent.left
                                                    right: parent.right
                                                    topMargin: 8
                                                    leftMargin: 10
                                                    rightMargin: 10
                                                }
                                                implicitHeight: codeEdit.implicitHeight + 2
                                                contentWidth: Math.max(width, codeEdit.implicitWidth + 8)
                                                contentHeight: codeEdit.implicitHeight
                                                flickableDirection: Flickable.HorizontalFlick
                                                boundsBehavior: Flickable.StopAtBounds
                                                clip: true

                                                TextEdit {
                                                    id: codeEdit
                                                    width: Math.max(codeFlick.width, implicitWidth)
                                                    readOnly: true
                                                    selectByMouse: true
                                                    wrapMode: TextEdit.NoWrap
                                                    textFormat: TextEdit.PlainText
                                                    text: segItem.modelData.kind === "code"
                                                        ? segItem.modelData.code : ""
                                                    color: Config.Theme.colFg
                                                    selectionColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.35)
                                                    selectedTextColor: Config.Theme.colFg
                                                    font.family: root.monoFont
                                                    font.pixelSize: Config.Theme.fontSizeSmall
                                                }
                                            }
                                        }
                                    }
                                }

                                // Subtle streaming pulse footer while generating text
                                Row {
                                    visible: msgRow.isStreamingThis && msgRow.content.length > 0
                                    spacing: 6

                                    Rectangle {
                                        width: 6
                                        height: 6
                                        radius: Config.Theme.scaledRadius(3)
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Config.Theme.colHighlight

                                        SequentialAnimation on opacity {
                                            running: msgRow.isStreamingThis && msgRow.content.length > 0
                                            loops: Animation.Infinite
                                            NumberAnimation { from: 0.3; to: 1.0; duration: 480; easing.type: Easing.InOutQuad }
                                            NumberAnimation { from: 1.0; to: 0.3; duration: 480; easing.type: Easing.InOutQuad }
                                        }
                                    }

                                    Text {
                                        text: "Generating..."
                                        color: Config.Theme.colMuted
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

                // Floating "scroll to bottom" button
                Rectangle {
                    id: scrollDownFab
                    visible: Services.AiChat.messageCount > 0 && chatFlick.showScrollDown
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                        rightMargin: 12
                        bottomMargin: 8
                    }
                    width: 34
                    height: 34
                    radius: Config.Theme.scaledRadius(17)
                    color: Config.Theme.colPanel
                    border.width: Config.Theme.borderWidth
                    border.color: Config.Theme.alpha(Config.Theme.colHighlight, 0.45)

                    Widgets.IconButton {
                        anchors.centerIn: parent
                        iconName: "arrow_downward"
                        iconSize: 16
                        implicitWidth: 32
                        implicitHeight: 32
                        buttonRadius: Config.Theme.scaledRadius(16)
                        idleIconColor: Config.Theme.colHighlight
                        Accessible.name: "Scroll to latest message"
                        onClicked: root.scrollToBottom(true)
                    }
                }
            }

            // Inline error bar (shown whenever sending failed before creating a bubble)
            Rectangle {
                visible: Services.AiChat.lastError !== "" && !Services.AiChat.lastErrorInBubble
                Layout.fillWidth: true
                implicitHeight: errLabel.implicitHeight + 16
                radius: Config.Theme.radiusControl
                color: Config.Theme.alpha(Config.Theme.colRed, 0.14)
                border.width: Config.Theme.borderWidth
                border.color: Config.Theme.alpha(Config.Theme.colRed, 0.5)

                Text {
                    id: errLabel
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        margins: 8
                    }
                    text: Services.AiChat.lastError
                    color: Config.Theme.colRed
                    wrapMode: Text.WordWrap
                    font.family: Config.Theme.fontFamily
                    font.pixelSize: Config.Theme.fontSizeCaption
                }
            }

            // Prompt composer
            Rectangle {
                id: composerBox
                Layout.fillWidth: true
                implicitHeight: Math.min(148, Math.max(48, promptScroll.implicitHeight)) + 44
                radius: Config.Theme.radiusCard
                color: Config.Theme.colSurface
                border.width: promptInput.activeFocus ? 1.5 : Config.Theme.borderWidth
                border.color: promptInput.activeFocus
                    ? Config.Theme.colHighlight
                    : Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.6)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 4

                    ScrollView {
                        id: promptScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        implicitHeight: Math.min(112, Math.max(32, promptInput.implicitHeight))
                        clip: true
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                        ScrollBar.vertical: Widgets.ThemeScrollBar {
                            policy: ScrollBar.AsNeeded
                        }

                        TextArea {
                            id: promptInput
                            width: promptScroll.availableWidth
                            wrapMode: TextEdit.Wrap
                            placeholderText: "Message AI... (Enter to send, Shift+Enter for newline)"
                            color: Config.Theme.colFg
                            placeholderTextColor: Config.Theme.colMuted
                            selectionColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.35)
                            selectedTextColor: Config.Theme.colFg
                            font.family: Config.Theme.fontFamily
                            font.weight: Config.Theme.fontWeight
                            font.pixelSize: Config.Theme.fontSize
                            padding: 4
                            background: null

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    root.closeSidebar();
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_L) {
                                    Services.AiChat.clearConversation();
                                    event.accepted = true;
                                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                        && !(event.modifiers & Qt.ShiftModifier)) {
                                    root.sendCurrentPrompt();
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Config.Theme.spaceXs

                        Widgets.IconButton {
                            id: pasteClipBtn
                            iconName: "content_paste"
                            implicitWidth: 30
                            implicitHeight: 30
                            enabled: Services.AiChat.latestClipboardText() !== ""
                            Accessible.name: "Insert latest clipboard text"
                            onClicked: root.appendClipboardToPrompt()
                            Widgets.HintToolTip {
                                text: "Insert latest clipboard text"
                                shown: pasteClipBtn.hovered
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: Services.AiChat.cliSessionId
                                ? "Session active"
                                : (Services.AiChat.streaming ? "Streaming..." : "Shift+Enter for newline")
                            color: Config.Theme.colMuted
                            font.family: Config.Theme.fontFamily
                            font.pixelSize: Config.Theme.fontSizeCaption
                            elide: Text.ElideRight
                        }

                        Widgets.IconButton {
                            id: sendBtn
                            iconName: Services.AiChat.streaming ? "stop_circle" : "send"
                            implicitWidth: 32
                            implicitHeight: 32
                            prominent: true
                            filled: true
                            enabled: Services.AiChat.streaming || promptInput.text.trim().length > 0
                            idleIconColor: Services.AiChat.streaming
                                ? Config.Theme.colRed : Config.Theme.colHighlight
                            Accessible.name: Services.AiChat.streaming ? "Stop generation" : "Send message"
                            onClicked: root.sendCurrentPrompt()
                            Widgets.HintToolTip {
                                text: Services.AiChat.streaming ? "Stop generation" : "Send (Enter)"
                                shown: sendBtn.hovered
                            }
                        }
                    }
                }
            }
        }
    }
}
