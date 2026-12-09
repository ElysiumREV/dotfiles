import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Notifications
import Quickshell.Widgets
import "../." as Config
import "../services" as Services
import "../widgets" as Widgets

Item {
    id: root

    readonly property var notificationService: Services.Notifications
    property bool panelActive: false
    property bool showHeader: true
    // Expanded groups by app name. The groups model is rebuilt on every new
    // notification, so the state cannot live in the delegates.
    property var expandedApps: ({})

    // Keyboard navigation: Up/Down walk the group headers and cards (items marked
    // with notificationNavStop) in focus-chain order, without wrapping around.
    function moveFocus(from, forward) {
        const start = from.mapToItem(historyList.contentItem, 0, 0).y;
        let item = from;
        for (let i = 0; i < 400; i++) {
            item = item.nextItemInFocusChain(forward);
            if (!item || item === from)
                return false;
            if (item.notificationNavStop !== true)
                continue;
            const y = item.mapToItem(historyList.contentItem, 0, 0).y;
            if (forward ? y <= start : y >= start)
                return false; // wrapped around
            item.forceActiveFocus();
            return true;
        }
        return false;
    }

    // Scrolls the list so a focused header/card is fully visible.
    function reveal(item) {
        const y = item.mapToItem(historyList.contentItem, 0, 0).y;
        const maxY = Math.max(0, historyList.contentHeight - historyList.height);
        if (y < historyList.contentY)
            historyList.contentY = Math.max(0, y);
        else if (y + item.height > historyList.contentY + historyList.height)
            historyList.contentY = Math.min(maxY, y + item.height - historyList.height);
    }

    function toggleGroup(appName) {
        const next = Object.assign({}, expandedApps);
        if (next[appName])
            delete next[appName];
        else
            next[appName] = true;
        expandedApps = next;
    }
    implicitWidth: 382
    implicitHeight: centerContent.implicitHeight
    focus: panelActive

    onPanelActiveChanged: {
        if (panelActive) {
            notificationService.markAllRead();
            Qt.callLater(() => historyList.forceActiveFocus());
        }
    }

    ColumnLayout {
        id: centerContent
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: Config.Theme.spaceSm
            visible: root.showHeader

            Text {
                text: Config.Icons.glyph("notifications")
                color: Config.Theme.colHighlight
                font.family: Config.Icons.familyFor(text)
                font.pixelSize: Config.Theme.iconSizeLg
            }

            Text {
                Layout.fillWidth: true
                text: "Notifications"
                color: Config.Theme.colFg
                font.family: Config.Theme.fontFamilyDisplay
                font.pixelSize: Config.Theme.fontSizeLarge
                font.variableAxes: Config.Theme.fontAxesDisplay
                font.weight: Config.Theme.fontWeightStrong
            }

            Widgets.IconButton {
                Accessible.name: notificationService.doNotDisturb
                    ? "Turn off Do Not Disturb" : "Turn on Do Not Disturb"
                iconName: notificationService.doNotDisturb ? "notifications_off" : "notifications_active"
                selected: notificationService.doNotDisturb
                onClicked: notificationService.doNotDisturb = !notificationService.doNotDisturb
            }

            Widgets.IconButton {
                Accessible.name: "Close notification center"
                iconName: "close"
                onClicked: notificationService.closeCenter()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Config.Theme.spaceSm
            Text {
                Layout.fillWidth: true
                text: notificationService.doNotDisturb ? "Do Not Disturb on" : "Recent alerts"
                color: Config.Theme.colTextSec
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
            }

            Widgets.LabelButton {
                visible: notificationService.history.length > 0
                Accessible.name: "Clear all notifications"
                text: "Clear all"
                labelFontSize: 10
                labelAlignment: Text.AlignRight
                idleTextColor: Config.Theme.colMuted
                hoverTextColor: Config.Theme.colHighlight
                hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.12)
                cornerRadius: Config.Theme.radiusSmall
                onClicked: notificationService.clearHistory()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Config.Theme.alpha(Config.Theme.colTextSec, 0.2)
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: notificationService.historyGroups.length > 0 ? 300 : 48

            Text {
                anchors.centerIn: parent
                visible: notificationService.historyGroups.length === 0
                text: "No recent notifications"
                color: Config.Theme.colMuted
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
            }

            ListView {
                id: historyList
                anchors.fill: parent
                visible: notificationService.historyGroups.length > 0
                clip: true
                spacing: Config.Theme.spaceSm
                boundsBehavior: Flickable.StopAtBounds
                activeFocusOnTab: true
                keyNavigationEnabled: false
                model: notificationService.historyGroups
                // From the list itself, Down/Tab enters the first group header.
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Down) {
                        root.moveFocus(historyList, true);
                        event.accepted = true;
                    }
                }
                add: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            properties: "opacity"
                            from: 0
                            to: 1
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEnter
                        }
                        NumberAnimation {
                            properties: "scale"
                            from: 0.96
                            to: 1
                            duration: Config.Theme.motionDefault
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveSpatialFast
                        }
                    }
                }
                remove: Transition {
                    NumberAnimation {
                        properties: "opacity"
                        to: 0
                        duration: Config.Theme.motionExit
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveExit
                    }
                }
                displaced: Transition {
                    NumberAnimation {
                        properties: "y"
                        duration: Config.Theme.motionFast
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveSpatialDefault
                    }
                }
                ScrollBar.vertical: Widgets.ThemeScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                delegate: Item {
                    id: groupDelegate
                    required property var modelData
                    width: ListView.view.width
                    implicitHeight: groupColumn.implicitHeight
                    height: implicitHeight
                    readonly property bool expanded: root.expandedApps[modelData.appName] === true
                    Behavior on implicitHeight {
                        NumberAnimation {
                            duration: Config.Theme.motionDefault
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveSpatialDefault
                        }
                    }

                    Column {
                        id: groupColumn
                        width: parent.width
                        spacing: Config.Theme.spaceXs
                        Button {
                            id: groupButton
                            width: parent.width
                            implicitHeight: 30
                            Accessible.name: groupDelegate.modelData.appName + ", "
                                + groupDelegate.modelData.notifications.length + " notifications. "
                                + (groupDelegate.expanded ? "Collapse group" : "Expand group")
                            onClicked: root.toggleGroup(groupDelegate.modelData.appName)
                            readonly property bool notificationNavStop: true
                            onActiveFocusChanged: if (activeFocus) root.reveal(groupButton)
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                                    root.moveFocus(groupButton, event.key === Qt.Key_Down);
                                } else if (event.key === Qt.Key_Right && !groupDelegate.expanded
                                        || event.key === Qt.Key_Left && groupDelegate.expanded) {
                                    root.toggleGroup(groupDelegate.modelData.appName);
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.toggleGroup(groupDelegate.modelData.appName);
                                } else {
                                    return;
                                }
                                event.accepted = true;
                            }

                            contentItem: RowLayout {
                                spacing: Config.Theme.spaceSm

                                IconImage {
                                    Layout.preferredWidth: 19
                                    Layout.preferredHeight: 19
                                    source: Services.Notifications.iconSourceOf({ appIcon: groupDelegate.modelData.appIcon })
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: groupDelegate.modelData.appName
                                    color: Config.Theme.colTextSec
                                    font.family: Config.Theme.fontFamily
                                    font.weight: Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeCaption
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: groupDelegate.modelData.notifications.length > 1
                                        ? String(groupDelegate.modelData.notifications.length) : ""
                                    color: Config.Theme.colMuted
                                    font.family: Config.Theme.fontFamily
                                    font.weight: Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeCaption
                                }

                                Text {
                                    text: Config.Icons.glyph(groupDelegate.expanded ? "expand_less" : "expand_more")
                                    color: groupButton.activeFocus || groupButton.hovered
                                        ? Config.Theme.colHighlight : Config.Theme.colMuted
                                    font.family: Config.Icons.familyFor(text)
                                    font.pixelSize: Config.Theme.iconSizeSm
                                }
                            }
                            background: Rectangle {
                                radius: Config.Theme.radiusControl
                                color: groupButton.activeFocus || groupButton.hovered
                                    ? Config.Theme.alpha(Config.Theme.colHighlight, 0.10) : "transparent"
                            }
                        }

                        Repeater {
                            model: groupDelegate.expanded
                                ? groupDelegate.modelData.notifications
                                : groupDelegate.modelData.notifications.slice(0, 1)

                            delegate: Widgets.SurfaceCard {
                                id: notificationCard
                                required property var modelData

                                width: groupColumn.width
                                implicitHeight: notificationCardContent.implicitHeight + 20
                                height: implicitHeight
                                surfaceColor: cardHover.hovered || activeFocus
                                    ? Config.Theme.colSurfaceRaised : Config.Theme.colSurface
                                outlined: activeFocus || modelData.urgency === NotificationUrgency.Critical
                                outlineColor: activeFocus ? Config.Theme.colHighlight : Config.Theme.colRed
                                outlineOpacity: activeFocus ? 1 : 0.36

                                readonly property bool notificationNavStop: true
                                activeFocusOnTab: true
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.appName + ": " + modelData.summary
                                    + (modelData.body !== "" ? ". " + modelData.body : "")
                                onActiveFocusChanged: if (activeFocus) root.reveal(notificationCard)
                                // Enter/Space open it, Delete removes it, Up/Down move between items.
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                                        root.moveFocus(notificationCard, event.key === Qt.Key_Down);
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                            || event.key === Qt.Key_Space) {
                                        notificationService.activate(notificationCard.modelData.id);
                                    } else if (event.key === Qt.Key_Delete) {
                                        // Keep the keyboard in the list: focus a neighbour first.
                                        const id = notificationCard.modelData.id;
                                        if (!root.moveFocus(notificationCard, true))
                                            root.moveFocus(notificationCard, false);
                                        notificationService.dismiss(id);
                                    } else {
                                        return;
                                    }
                                    event.accepted = true;
                                }

                                HoverHandler { id: cardHover }

                                // Click the notification: run its default action or bring the
                                // app forward (the panel closes). Buttons on top keep their clicks.
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notificationService.activate(notificationCard.modelData.id)
                                }

                                RowLayout {
                                    id: notificationCardContent
                                    anchors.fill: parent
                                    anchors.margins: Config.Theme.spaceSm
                                    spacing: 9

                                    IconImage {
                                        Layout.alignment: Qt.AlignTop
                                        implicitSize: 23
                                        source: Services.Notifications.iconSourceOf({ appIcon: modelData.appIcon })
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Rectangle {
                                                Layout.preferredWidth: 6
                                                Layout.preferredHeight: 6
                                                radius: Config.Theme.scaledRadius(3)
                                                color: Config.Theme.colHighlight
                                                visible: modelData.unread
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.appName
                                                color: Config.Theme.colTextSec
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeSmall
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: new Date(modelData.timestamp).toLocaleTimeString(Qt.locale(), "HH:mm")
                                                color: Config.Theme.colMuted
                                                font.family: Config.Theme.fontFamily
                                                font.weight: Config.Theme.fontWeight
                                                font.pixelSize: Config.Theme.fontSizeCaption
                                            }

                                            Widgets.IconButton {
                                                iconName: "close"
                                                iconSize: Config.Theme.iconSizeXs
                                                buttonRadius: Config.Theme.radiusSmall
                                                implicitWidth: Config.Theme.controlMinSize
                                                implicitHeight: Config.Theme.controlMinSize
                                                Accessible.name: "Dismiss notification from " + modelData.appName
                                                onClicked: notificationService.dismiss(modelData.id)
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: text !== ""
                                            text: modelData.summary
                                            color: Config.Theme.colFg
                                            font.family: Config.Theme.fontFamily
                                            font.pixelSize: Config.Theme.fontSize
                                            font.weight: Config.Theme.fontWeightStrong
                                            wrapMode: Text.Wrap
                                            textFormat: Text.PlainText
                                            maximumLineCount: groupDelegate.expanded ? 3 : 2
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: text !== ""
                                            text: modelData.body
                                            color: Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                            wrapMode: Text.Wrap
                                            textFormat: Text.PlainText
                                            maximumLineCount: groupDelegate.expanded ? 5 : 2
                                            elide: Text.ElideRight
                                        }

                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: 5
                                            visible: modelData.active && modelData.notification
                                                && notificationService.buttonActionsOf(modelData.notification).length > 0

                                            Repeater {
                                                model: modelData.active
                                                    ? notificationService.buttonActionsOf(modelData.notification) : []

                                                delegate: Widgets.LabelButton {
                                                    required property var modelData
                                                    text: modelData.text
                                                    Accessible.name: modelData.text
                                                    implicitHeight: 25
                                                    labelFontSize: 9
                                                    contentHorizontalPadding: 8
                                                    cornerRadius: Config.Theme.radiusSmall
                                                    idleTextColor: Config.Theme.colFg
                                                    hoverTextColor: Config.Theme.colFg
                                                    idleBackgroundColor: Config.Theme.alpha(Config.Theme.colTextSec, 0.12)
                                                    hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.2)
                                                    onClicked: modelData.invoke()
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
    }

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            notificationService.closeCenter();
            event.accepted = true;
        }
    }
}
