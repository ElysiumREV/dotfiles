import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Widgets
import Quickshell.Wayland
import "../." as Config
import "../services" as Services
import "../modules/PopupGeometry.js" as PopupGeometry

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(
        screen => Hyprland.monitorFor(screen) === Hyprland.focusedMonitor
    ) ?? Quickshell.screens[0] ?? null

    // Popups shown, by notification id. A ListModel updated incrementally (not
    // a JS array) keeps the existing cards alive when another one arrives or
    // leaves, so their timers keep running and the list can animate entries,
    // exits and the cards moving up.
    ListModel { id: popupModel }
    // id -> notification object for the delegates; mutated in place on purpose
    // (no change signal), so a card keeps its object while it animates out.
    property var popupCache: ({})

    function syncPopups() {
        const wanted = Services.Notifications.doNotDisturb
            ? [] : Services.Notifications.popupNotifications.slice(-5);
        const ids = wanted.map(n => n.id);
        for (let i = popupModel.count - 1; i >= 0; --i) {
            if (!ids.includes(popupModel.get(i).nid))
                popupModel.remove(i);
        }
        // Drop objects of removed cards. A card fading out keeps the object it
        // already read (its binding has no reason to re-run).
        for (const key of Object.keys(root.popupCache)) {
            if (!ids.includes(Number(key)))
                delete root.popupCache[key];
        }
        for (const n of wanted) {
            let row = -1;
            for (let i = 0; i < popupModel.count; ++i) {
                if (popupModel.get(i).nid === n.id) { row = i; break; }
            }
            if (row < 0) {
                root.popupCache[n.id] = n;
                popupModel.append({ nid: n.id, rev: 0 });
            } else if (root.popupCache[n.id] !== n) {
                // Same id replaced by a new notification: refresh that card
                root.popupCache[n.id] = n;
                popupModel.setProperty(row, "rev", popupModel.get(row).rev + 1);
            }
        }
    }

    Connections {
        target: Services.Notifications
        function onPopupNotificationsChanged() { root.syncPopups(); }
        function onDoNotDisturbChanged() { root.syncPopups(); }
    }
    Component.onCompleted: syncPopups()

    LazyLoader {
        activeAsync: !Services.Notifications.doNotDisturb
            && !Services.Notifications.centerVisible
            && Services.Notifications.popupNotifications.length > 0

        PanelWindow {
            id: popupWindow

            screen: root.focusedScreen
            color: "transparent"
            visible: !Services.Notifications.doNotDisturb
                && !Services.Notifications.centerVisible
                && Services.Notifications.popupNotifications.length > 0
            implicitWidth: PopupGeometry.widthForScreen(root.focusedScreen, 360, 24)
            implicitHeight: PopupGeometry.heightForScreen(
                root.focusedScreen, popupList.contentHeight, Config.Theme.barHeight + 12, 16
            )
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.layer: WlrLayer.Overlay
            // Matches the Hyprland layer rule `^notifications$` (no_screen_share)
            // in hypr/modules/workspaces.lua, hiding popups from screen shares.
            WlrLayershell.namespace: "notifications"

            anchors {
                top: true
                right: true
            }

            margins {
                top: Config.Theme.barHeight + 12
                right: 16
            }

            ListView {
                id: popupList
                anchors.fill: parent
                clip: true
                spacing: Config.Theme.spaceSm
                boundsBehavior: Flickable.StopAtBounds
                // Popups are transient and limited to a few cards; no visible scrollbar
                // (the wheel still scrolls if a tiny screen clips the stack).
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }
                model: popupModel

                // New card slides in from the screen edge. The window is destroyed
                // while there are no popups, so the first card after that arrives
                // as the view's initial population: same entrance (a separate
                // Transition object: one can't run for populate and add at once).
                populate: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "x"
                            from: popupList.width
                            to: 0
                            duration: Config.Theme.motionEnter
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveSpatialDefault
                        }
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEnter
                        }
                    }
                }
                add: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "x"
                            from: popupList.width
                            to: 0
                            duration: Config.Theme.motionEnter
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveSpatialDefault
                        }
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEnter
                        }
                    }
                }
                // Removed without its own exit (clicked, closed by the app): fade
                remove: Transition {
                    NumberAnimation {
                        property: "opacity"
                        to: 0
                        duration: Config.Theme.motionExit
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveExit
                    }
                }
                // The cards below move up into the freed space
                displaced: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: Config.Theme.motionDefault
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveSpatialDefault
                    }
                }

                        delegate: Rectangle {
                            id: card
                            required property var nid
                            required property int rev
                            // Read once per revision: stays valid while the card animates out
                            readonly property var notification: { rev; return root.popupCache[nid] ?? null; }


                            // Timeout, dismiss and archive slide the card out to the
                            // screen edge first, then tell the service.
                            property bool leaving: false
                            function leave(action) {
                                if (leaving)
                                    return;
                                leaving = true;
                                exitAnimation.action = action;
                                exitAnimation.start();
                            }
                            ParallelAnimation {
                                id: exitAnimation
                                property var action: null
                                NumberAnimation {
                                    target: card
                                    property: "x"
                                    to: card.width
                                    duration: Config.Theme.motionExit
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Config.Theme.curveExit
                                }
                                NumberAnimation {
                                    target: card
                                    property: "opacity"
                                    to: 0
                                    duration: Config.Theme.motionExit
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Config.Theme.curveExit
                                }
                                onFinished: if (action) action()
                            }

                            readonly property string iconName: Services.Notifications.iconNameOf(notification)
                            readonly property string iconSource: Services.Notifications.iconSourceOf(notification)
                            readonly property string attachment: Services.Notifications.attachmentOf(notification)
                            readonly property string bodyText: notification?.body ?? ""
                            readonly property real rawExpireTimeout: notification?.expireTimeout ?? -1
                            property bool isAvatar: card.iconName === "" && card.attachment !== "" && card.bodyText === ""
                            readonly property int timeoutMs: rawExpireTimeout === 0 ? 0
                                : rawExpireTimeout < 0
                                    ? Math.max(1, Math.min(10, Config.Preferences.notifications.defaultTimeoutSeconds)) * 1000
                                    : Math.max(1, Math.round(rawExpireTimeout))
                            width: popupList.width
                            implicitHeight: cardContent.implicitHeight + 24
                            radius: Config.Theme.radiusCard
                            color: cardHover.hovered
                                ? Qt.tint(Config.Theme.colBg, Config.Theme.alpha(Config.Theme.colHighlight, 0.06))
                                : Config.Theme.colBg
                            border.width: Config.Theme.borderWidth
                            border.color: notification?.urgency === NotificationUrgency.Critical
                                ? Config.Theme.colRed
                                : Config.Theme.alpha(Config.Theme.colTextSec, 0.25)

                            // Hovering pauses the timeout; after the pointer leaves, the popup
                            // stays a little longer instead of resuming the full duration.
                            readonly property int hoverGraceMs: 3000
                            property bool wasHovered: false

                            Timer {
                                id: expireTimer
                                interval: card.wasHovered ? card.hoverGraceMs : card.timeoutMs
                                // Expiration must not depend on the layer window's visible
                                // state: it can briefly report false while being created or
                                // reconfigured, which would pause the timeout indefinitely.
                                running: card.timeoutMs > 0 && !cardHover.hovered
                                onTriggered: card.leave(() => Services.Notifications.expirePopup(card.nid))
                            }

                            HoverHandler {
                                id: cardHover
                                onHoveredChanged: if (!hovered) card.wasHovered = true
                            }

                            // Click the notification itself: default action / focus the app.
                            // Right or middle click dismisses it. Buttons on top keep their clicks.
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.LeftButton)
                                        Services.Notifications.activate(card.nid);
                                    else
                                        card.leave(() => Services.Notifications.dismiss(card.nid));
                                }
                            }

                            ColumnLayout {
                                id: cardContent
                                anchors.fill: parent
                                anchors.margins: Config.Theme.spaceMd
                                spacing: 7

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 9

                                    Rectangle {
                                        id: previewContainer
                                        Layout.preferredWidth: 30
                                        Layout.preferredHeight: 30
                                        radius: Config.Theme.radiusControl
                                        color: Config.Theme.alpha(Config.Theme.colHighlight, 0.14)
                                        // Show tiny icon only when we have a real appIcon or an avatar image.
                                        visible: card.iconName !== "" || isAvatar

                                        IconImage {
                                            anchors.centerIn: parent
                                            implicitSize: 19
                                            source: card.iconSource !== "" ? card.iconSource : (isAvatar ? card.attachment : "")
                                            asynchronous: true
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            // Placeholder when the app icon cannot be resolved and there is no avatar.
                                            visible: card.iconSource === "" && !isAvatar
                                            text: Config.Icons.glyph("notifications")
                                            color: Config.Theme.colHighlight
                                            font.family: Config.Icons.familyFor(text)
                                            font.pixelSize: Config.Theme.iconSizeSm
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: card.notification?.appName || "Notification"
                                            color: Config.Theme.colTextSec
                                            font.family: Config.Theme.fontFamily
                                            font.weight: Config.Theme.fontWeight
                                            font.pixelSize: Config.Theme.fontSizeCaption
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: card.notification?.summary || ""
                                            visible: text !== ""
                                            color: Config.Theme.colFg
                                            font.family: Config.Theme.fontFamily
                                            font.pixelSize: Config.Theme.fontSizeSmall
                                            font.weight: Config.Theme.fontWeightStrong
                                            elide: Text.ElideRight
                                        }
                                    }

                                    IconButton {
                                        iconName: "close"
                                        iconSize: Config.Theme.iconSizeSm
                                        buttonRadius: Config.Theme.scaledRadius(7)
                                        implicitWidth: Config.Theme.controlMinSize
                                        implicitHeight: Config.Theme.controlMinSize
                                        Accessible.name: "Archive notification from " + (card.notification?.appName || "Notification")
                                        onClicked: card.leave(() => Services.Notifications.archive(card.nid))
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: card.bodyText !== ""
                                    text: card.bodyText
                                    textFormat: Text.PlainText
                                    color: Config.Theme.colTextSec
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 5
                                    elide: Text.ElideRight
                                    font.family: Config.Theme.fontFamily
                                    font.weight: Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeSmall
                                }

                                Rectangle {
                                    id: attachmentBox
                                    property bool failed: false
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: visible ? 132 : 0
                                    visible: card.attachment !== "" && !isAvatar && !failed
                                    radius: Config.Theme.radiusControl
                                    clip: true
                                    color: Config.Theme.alpha(Config.Theme.colTextSec, 0.08)

                                    Image {
                                        anchors.fill: parent
                                        source: card.attachment
                                        sourceSize.width: 672
                                        sourceSize.height: 264
                                        asynchronous: true
                                        cache: false
                                        fillMode: Image.PreserveAspectFit
                                        // A broken attachment hides its own box, not the app icon.
                                        onSourceChanged: attachmentBox.failed = false
                                        onStatusChanged: {
                                            if (status === Image.Error)
                                                attachmentBox.failed = true;
                                        }
                                    }
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    readonly property var actionButtons: Services.Notifications.buttonActionsOf(card.notification)
                                    visible: actionButtons.length > 0

                                    Repeater {
                                        model: parent.actionButtons
                                        delegate: LabelButton {
                                            required property var modelData
                                            text: modelData?.text ?? ""
                                            Accessible.name: modelData?.text ?? ""
                                            implicitHeight: 27
                                            labelFontSize: 10
                                            contentHorizontalPadding: 9
                                            cornerRadius: Config.Theme.scaledRadius(7)
                                            idleTextColor: Config.Theme.colFg
                                            hoverTextColor: Config.Theme.colFg
                                            idleBackgroundColor: Config.Theme.alpha(Config.Theme.colTextSec, 0.12)
                                            hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.22)
                                            onClicked: if (modelData) modelData.invoke()
                                        }
                                    }
                                }
                            }
                        }
            }
        }
    }
}
