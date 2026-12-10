import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import "../." as Config
import "../services" as Services
import "../widgets" as Widgets

PanelWindow {
    id: root

    required property var targetScreen
    property bool keepVisible: false
    property string searchText: ""
    property int selectedIndex: 0
    property double nowMs: Date.now()
    readonly property var filteredEntries: {
        const query = searchText.trim().toLocaleLowerCase();
        return Services.ClipboardHistory.entries.filter(entry => {
            if (!query)
                return true;
            if (entry.kind === "image") {
                const haystack = ("image " + Services.ClipboardHistory.imageLabel(entry)).toLocaleLowerCase();
                return haystack.includes(query);
            }
            return entry.text.toLocaleLowerCase().includes(query);
        });
    }
    readonly property bool requestedVisible: Services.WindowControl.clipboardVisible
        && Hyprland.monitorFor(targetScreen) === Services.WindowControl.clipboardMonitor

    screen: targetScreen
    color: "transparent"
    visible: requestedVisible || keepVisible
    focusable: requestedVisible
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    // Matches the Hyprland layer rule `^(notifications|clipboard)$` (no_screen_share)
    // in hypr/modules/workspaces.lua, hiding copied items from screen shares.
    WlrLayershell.namespace: "clipboard"
    WlrLayershell.keyboardFocus: requestedVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }

    Widgets.FocusDismissBehavior {
        window: root
        active: root.requestedVisible
        dismissAction: () => root.closeMenu()
    }

    function closeMenu(): void {
        searchText = "";
        Services.WindowControl.closeOverlays();
    }

    function copyEntry(entry): void {
        Services.ClipboardHistory.copyEntry(entry);
        closeMenu();
    }

    // Removes the selected entry and keeps the selection on its neighbour.
    function removeSelected(): void {
        const entry = filteredEntries[selectedIndex];
        if (!entry)
            return;
        Services.ClipboardHistory.remove(entry.id);
        selectedIndex = Math.max(0, Math.min(selectedIndex, filteredEntries.length - 1));
    }

    function togglePinSelected(): void {
        const entry = filteredEntries[selectedIndex];
        if (!entry)
            return;
        const targetId = entry.id;
        Services.ClipboardHistory.togglePin(targetId);
        const nextIndex = filteredEntries.findIndex(item => item.id === targetId);
        selectedIndex = nextIndex >= 0
            ? nextIndex
            : Math.max(0, Math.min(selectedIndex, filteredEntries.length - 1));
        historyList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function lineCountOf(text): int {
        const trimmed = String(text || "").replace(/\r\n/g, "\n").replace(/\n+$/, "");
        if (!trimmed)
            return 0;
        return trimmed.split("\n").length;
    }

    function moveSelection(offset): void {
        if (filteredEntries.length === 0) {
            selectedIndex = 0;
            return;
        }
        selectedIndex = (selectedIndex + offset + filteredEntries.length) % filteredEntries.length;
        historyList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function syncRequestedVisibility() {
        if (requestedVisible) {
            searchText = "";
            nowMs = Date.now();
            Qt.callLater(() => {
                if (root.requestedVisible)
                    searchField.forceActiveFocus();
            });
        } else {
            searchText = "";
        }
    }

    Timer {
        interval: 15000
        repeat: true
        running: root.requestedVisible
        onTriggered: root.nowMs = Date.now()
    }

    Component.onCompleted: syncRequestedVisibility()
    onRequestedVisibleChanged: syncRequestedVisibility()

    Rectangle {
        anchors.fill: parent
        enabled: root.requestedVisible
        // Keep the desktop visible like the application launcher.
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            enabled: root.requestedVisible
            onClicked: root.closeMenu()
        }

        Rectangle {
            id: card
            Widgets.SurfaceShadow {}
            width: Math.max(1, Math.min(580, parent.width - 36))
            height: Math.max(1, Math.min(620, parent.height - 48))
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Math.max(0, Math.min(64, (parent.height - card.height) / 2))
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

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        text: Config.Icons.glyph("content_paste")
                        color: Config.Theme.colHighlight
                        font.family: Config.Icons.familyFor(text)
                        font.pixelSize: Config.Theme.iconSizeXl
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: "Clipboard history"
                            color: Config.Theme.colFg
                            font.family: Config.Theme.fontFamilyDisplay
                            font.pixelSize: Config.Theme.fontSizeLarge
                            font.variableAxes: Config.Theme.fontAxesDisplay
                            font.weight: Config.Theme.fontWeightStrong
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: Services.ClipboardHistory.entries.length > 0
                            text: {
                                const total = Services.ClipboardHistory.entries.length;
                                const pinned = Services.ClipboardHistory.pinnedCount;
                                return total + (total === 1 ? " item" : " items")
                                    + (pinned > 0 ? " · " + pinned + " pinned" : "");
                            }
                            color: Config.Theme.colTextSec
                            font.family: Config.Theme.fontFamily
                            font.weight: Config.Theme.fontWeight
                            font.pixelSize: Config.Theme.fontSizeCaption
                        }
                    }
                    Widgets.LabelButton {
                        id: clearButton
                        text: Services.ClipboardHistory.pinnedCount > 0 ? "Clear unpinned" : "Clear"
                        labelFontSize: Config.Theme.fontSizeSmall
                        idleTextColor: Config.Theme.colTextSec
                        hoverTextColor: Config.Theme.colOnHighlightContainer
                        disabledTextColor: Config.Theme.colMuted
                        hoverBackgroundColor: Config.Theme.colHighlightContainer
                        outlineOnFocus: true
                        activeFocusOnTab: true
                        Keys.onEscapePressed: root.closeMenu()
                        enabled: Services.ClipboardHistory.unpinnedCount > 0
                        onClicked: {
                            Services.ClipboardHistory.clear();
                            root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.filteredEntries.length - 1));
                            searchField.forceActiveFocus();
                        }
                    }
                    Widgets.IconButton {
                        id: closeButton
                        iconName: "close"
                        iconSize: Config.Theme.iconSizeMd
                        activeFocusOnTab: true
                        Keys.onEscapePressed: root.closeMenu()
                        onClicked: root.closeMenu()
                    }
                }

                Widgets.ThemedTextField {
                    id: searchField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    placeholderText: "Filter history..."
                    text: root.searchText
                    onTextChanged: {
                        root.searchText = text;
                        root.selectedIndex = 0;
                    }
                    fieldRadius: Config.Theme.radiusField
                    horizontalTextPadding: 14
                    selectByMouse: true
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape) {
                            root.closeMenu();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down) {
                            root.moveSelection(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            root.moveSelection(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            const entry = root.filteredEntries[root.selectedIndex];
                            if (entry)
                                root.copyEntry(entry);
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                            root.togglePinSelected();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier)) {
                            // Plain Delete keeps editing the search text.
                            root.removeSelected();
                            event.accepted = true;
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: Services.ClipboardHistory.entries.length === 0
                    text: "History appears here while QuickShell is running."
                    color: Config.Theme.colTextSec
                    font.family: Config.Theme.fontFamily
                    font.weight: Config.Theme.fontWeight
                    font.pixelSize: Config.Theme.fontSizeSmall
                    wrapMode: Text.WordWrap
                }

                ListView {
                    id: historyList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 7
                    model: root.filteredEntries
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: Widgets.ThemeScrollBar { }

                    delegate: ItemDelegate {
                        id: itemDelegate
                        required property var modelData
                        required property int index
                        readonly property bool isImage: modelData.kind === "image"
                        readonly property bool pinned: modelData.pinned === true
                        readonly property int lineCount: isImage ? 0 : root.lineCountOf(modelData.text)
                        width: historyList.width
                        height: isImage ? 92 : Math.max(66, contentRow.implicitHeight + 22)
                        padding: 11
                        highlighted: root.selectedIndex === index
                        activeFocusOnTab: true
                        onClicked: root.copyEntry(modelData)
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                root.closeMenu();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                                root.moveSelection(event.key === Qt.Key_Down ? 1 : -1);
                                const nextItem = historyList.itemAtIndex(root.selectedIndex);
                                if (nextItem)
                                    nextItem.forceActiveFocus();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_P) {
                                root.selectedIndex = index;
                                root.togglePinSelected();
                                Qt.callLater(() => historyList.itemAtIndex(root.selectedIndex)?.forceActiveFocus());
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Delete) {
                                root.selectedIndex = index;
                                root.removeSelected();
                                Qt.callLater(() => historyList.itemAtIndex(root.selectedIndex)?.forceActiveFocus());
                                event.accepted = true;
                            }
                        }
                        background: Rectangle {
                            radius: Config.Theme.radiusControl
                            color: itemDelegate.highlighted
                                ? Config.Theme.selectionFill(Config.Theme.alpha(Config.Theme.colHighlight, 0.13))
                                : itemDelegate.hovered || itemDelegate.activeFocus
                                ? Config.Theme.alpha(Config.Theme.colHighlight, 0.13)
                                : Config.Theme.alpha(Config.Theme.colTextSec, 0.08)
                            border.width: itemDelegate.activeFocus ? 1
                                : (itemDelegate.pinned ? 1 : 0)
                            border.color: itemDelegate.activeFocus
                                ? Config.Theme.colHighlight
                                : Config.Theme.alpha(Config.Theme.colHighlight, 0.4)
                        }

                        RowLayout {
                            id: contentRow
                            anchors {
                                left: parent.left
                                right: actionButtons.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: 12
                                rightMargin: Config.Theme.spaceXs
                            }
                            spacing: Config.Theme.spaceSm

                            ClippingRectangle {
                                visible: itemDelegate.isImage
                                Layout.preferredWidth: 112
                                Layout.preferredHeight: 70
                                radius: Config.Theme.radiusSmall
                                color: Config.Theme.colOsdBg

                                Image {
                                    anchors.fill: parent
                                    source: itemDelegate.isImage && itemDelegate.modelData.path
                                        ? "file://" + itemDelegate.modelData.path : ""
                                    sourceSize.width: 224
                                    sourceSize.height: 140
                                    asynchronous: true
                                    cache: false
                                    fillMode: Image.PreserveAspectCrop
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    id: preview
                                    Layout.fillWidth: true
                                    text: itemDelegate.isImage
                                        ? ("Image · " + Services.ClipboardHistory.imageLabel(itemDelegate.modelData))
                                        : itemDelegate.modelData.text.replace(/[\r\n\t]+/g, " ")
                                    color: Config.Theme.onSelection(Config.Theme.colFg, itemDelegate.highlighted)
                                    font.family: Config.Theme.fontFamily
                                    font.weight: itemDelegate.isImage ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeSmall
                                    wrapMode: Text.Wrap
                                    maximumLineCount: itemDelegate.isImage ? 2 : 3
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: (itemDelegate.pinned ? "Pinned · " : "")
                                        + Services.ClipboardHistory.formatRelativeTime(itemDelegate.modelData.timestamp, root.nowMs)
                                        + (itemDelegate.lineCount > 1 ? " · " + itemDelegate.lineCount + " lines" : "")
                                    color: Config.Theme.onSelection(
                                        itemDelegate.pinned ? Config.Theme.colHighlight : Config.Theme.colMuted,
                                        itemDelegate.highlighted
                                    )
                                    font.family: Config.Theme.fontFamily
                                    font.weight: itemDelegate.pinned ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeCaption
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Row {
                            id: actionButtons
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Widgets.IconButton {
                                visible: itemDelegate.pinned || itemDelegate.hovered
                                    || itemDelegate.highlighted || itemDelegate.activeFocus
                                    || hovered || activeFocus
                                iconName: "push_pin"
                                selected: itemDelegate.pinned
                                selectedIconColor: Config.Theme.onSelection(Config.Theme.colHighlight, itemDelegate.highlighted)
                                idleIconColor: Config.Theme.onSelection(Config.Theme.colTextSec, itemDelegate.highlighted)
                                iconSize: Config.Theme.iconSizeXs
                                implicitWidth: Config.Theme.controlMinSize
                                implicitHeight: Config.Theme.controlMinSize
                                focusPolicy: Qt.NoFocus
                                Accessible.name: itemDelegate.pinned ? "Unpin clipboard entry" : "Pin clipboard entry"
                                onClicked: {
                                    root.selectedIndex = itemDelegate.index;
                                    root.togglePinSelected();
                                }
                            }

                            Widgets.IconButton {
                                visible: itemDelegate.hovered || itemDelegate.highlighted || itemDelegate.activeFocus
                                    || hovered || activeFocus
                                iconName: "close"
                                idleIconColor: Config.Theme.onSelection(Config.Theme.colTextSec, itemDelegate.highlighted)
                                iconSize: Config.Theme.iconSizeXs
                                implicitWidth: Config.Theme.controlMinSize
                                implicitHeight: Config.Theme.controlMinSize
                                focusPolicy: Qt.NoFocus
                                Accessible.name: "Remove from clipboard history"
                                onClicked: {
                                    root.selectedIndex = itemDelegate.index;
                                    root.removeSelected();
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "↑ ↓ select · ↵ copy · Ctrl+P pin · Shift+Del remove · Esc close"
                    color: Config.Theme.colTextSec
                    font.family: Config.Theme.fontFamily
                    font.weight: Config.Theme.fontWeight
                    font.pixelSize: Config.Theme.fontSizeSmall
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }
}
