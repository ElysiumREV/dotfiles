import "../.." as Config
import "../../services" as Services
import "../../widgets" as Widgets
import "../ListSync.js" as ListSync
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Networking

Rectangle {
    id: wifiPanel
    required property var menu

    // Network rows mirror the list incrementally (see ListSync.js), so a scan
    // update adds/moves rows instead of rebuilding them all
    ListModel { id: networkModel }
    property var networkCache: ({})
    readonly property var shownNetworks: Services.WifiControl.showAll
        ? Services.WifiControl.networks
        : Services.WifiControl.networks.slice(0, menu.wifiInitialVisibleCount)
    onShownNetworksChanged: ListSync.sync(networkModel, networkCache, shownNetworks, network => network.name)
    Component.onCompleted: ListSync.sync(networkModel, networkCache, shownNetworks, network => network.name)

    function wifiSignalIcon(signal) {
        if (signal >= 80)
            return "signal_wifi_4_bar";
        if (signal >= 60)
            return "network_wifi_3_bar";
        if (signal >= 35)
            return "network_wifi_2_bar";
        if (signal > 0)
            return "network_wifi_1_bar";
        return "signal_wifi_0_bar";
    }

    function wifiSecurityIcon(security) {
        return security === WifiSecurityType.Open ? "lock_open" : "lock";
    }

    function focusPassword() {
        wifiPasswordField.forceActiveFocus();
    }
    // Expands from the tile instead of popping in: height grows from 0 with
    // the content clipped, then shrinks back before hiding
    readonly property bool open: Services.WifiControl.expanded || Services.WifiControl.showPassword
    property real reveal: open ? 1 : 0
    Behavior on reveal {
        NumberAnimation {
            duration: wifiPanel.open ? Config.Theme.motionDefault : Config.Theme.motionExit
            easing.type: Easing.BezierSpline
            easing.bezierCurve: wifiPanel.open ? Config.Theme.curveSpatialDefault : Config.Theme.curveExit
        }
    }
    visible: reveal > 0
    clip: true
    opacity: Math.min(1, reveal * 1.5)
    Layout.preferredHeight: Math.max(0, wifiColumn.implicitHeight + 20) * reveal
    Layout.fillWidth: true
    implicitHeight: wifiColumn.implicitHeight + 20
    radius: Config.Theme.radiusControl
    color: wifiHover.hovered ? Config.Theme.alpha(Config.Theme.colTextSec, 0.18) : Config.Theme.alpha(Config.Theme.colTextSec, 0.1)

    HoverHandler { id: wifiHover }

    ColumnLayout {
        id: wifiColumn

        spacing: Config.Theme.spaceSm
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 10
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: wifiHeader.implicitHeight

            RowLayout {
                id: wifiHeader
                anchors.fill: parent

                Text {
                    text: Config.Icons.glyph(Services.WifiControl.enabled ? "wifi" : "wifi_off")
                    color: Services.WifiControl.enabled ? Config.Theme.colHighlight : Config.Theme.colMuted

                    font {
                        family: Config.Icons.familyFor(text)
                        variableAxes: Config.Icons.axes(Services.WifiControl.enabled)
                        pixelSize: Config.Theme.iconSizeLg
                    }
                    renderType: Config.Icons.renderType(Services.WifiControl.enabled)

                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: "Wi-Fi"
                        color: Config.Theme.colFg

                        font {
                            family: Config.Theme.fontFamily
                            pixelSize: Config.Theme.fontSize
                            bold: true
                        }

                    }

                    Text {
                        Layout.fillWidth: true
                        text: Services.WifiControl.enabled ? Services.WifiControl.name : "Disabled"
                        color: Config.Theme.colMuted
                        elide: Text.ElideRight

                        font {
                            family: Config.Theme.fontFamily
                            weight: Config.Theme.fontWeight
                            pixelSize: Config.Theme.fontSizeSmall
                        }

                    }

                }

                Text {
                    text: Config.Icons.glyph(Services.WifiControl.enabled ? (Services.WifiControl.expanded ? "expand_less" : "expand_more") : "")
                    color: Config.Theme.colMuted

                    font {
                        family: Config.Icons.familyFor(text)
                        pixelSize: Config.Theme.iconSizeMd
                    }

                }

                Rectangle {
                    id: wifiToggle
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 22
                    radius: Config.Theme.scaledRadius(height / 2)
                    color: Services.WifiControl.enabled ? Config.Theme.alpha(Config.Theme.colHighlight, 0.45) : Config.Theme.alpha(Config.Theme.colTextSec, 0.35)

                    Rectangle {
                        x: Services.WifiControl.enabled ? parent.width - width - 3 : 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        radius: Config.Theme.scaledRadius(height / 2)
                        color: Services.WifiControl.enabled ? Config.Theme.colHighlight : Config.Theme.colFg
                        Behavior on x { NumberAnimation { duration: 140 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Services.WifiControl.toggle()
                    }
                }

            }

            MouseArea {
                anchors.fill: parent
                z: -1
                cursorShape: Qt.PointingHandCursor
                onClicked: Services.WifiControl.toggleExpanded()
            }
        }

        // Wi-Fi network list
        ColumnLayout {
            Layout.fillWidth: true
            visible: Services.WifiControl.expanded && Services.WifiControl.enabled
            spacing: Config.Theme.spaceXs
            Repeater {
                model: Services.WifiControl.networks
                delegate: Item {
                    required property var modelData
                    width: 0
                    height: 0

                    Connections {
                        target: modelData
                        function onConnectionFailed(reason) {
                            Services.WifiControl.handleConnectionFailure(modelData, reason);
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Config.Theme.alpha(Config.Theme.colTextSec, 0.2)
            }

            Flickable {
                id: wifiFlickable

                Layout.fillWidth: true
                implicitHeight: Math.min(wifiNetworkColumn.implicitHeight, menu.wifiMaxHeight)
                contentWidth: width
                contentHeight: wifiNetworkColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                ScrollBar.vertical: Widgets.ThemeScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                Text {
                    anchors.centerIn: parent
                    visible: Services.WifiControl.networks.length === 0
                    text: Services.WifiControl.device?.scannerEnabled ? "Scanning for networks…" : "No networks found"
                    color: Config.Theme.colMuted
                    font.family: Config.Theme.fontFamily
                    font.weight: Config.Theme.fontWeight
                    font.pixelSize: Config.Theme.fontSizeSmall
                }

                Column {
                    id: wifiNetworkColumn

                    width: wifiFlickable.width
                    spacing: Config.Theme.spaceXs

                    // Rows arriving from a scan fade in; the others slide to
                    // their new place when the order changes (signal, connect)
                    add: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEnter
                        }
                    }
                    move: Transition {
                        NumberAnimation {
                            property: "y"
                            duration: Math.round(Config.Theme.motionFast * 1.3)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEnter
                        }
                    }

                    Repeater {
                        model: networkModel

                        delegate: Rectangle {
                            required property string key
                            required property int rev
                            readonly property var modelData: { rev; return wifiPanel.networkCache[key]; }

                            width: wifiNetworkColumn.width
                            height: 42
                            radius: Config.Theme.radiusControl
                            activeFocusOnTab: !modelData.stateChanging
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.name
                                + (modelData.connected ? ", connected" : ", Wi-Fi network")
                            color: activeFocus
                                ? Config.Theme.alpha(Config.Theme.colHighlight, Config.Theme.stateSelectedOpacity)
                                : (wifiNetworkMouse.containsMouse
                                    ? Config.Theme.alpha(Config.Theme.colTextSec, Config.Theme.stateHoverOpacity)
                                    : "transparent")
                            border.width: activeFocus ? 1 : 0
                            border.color: Config.Theme.colHighlight

                            onActiveFocusChanged: {
                                if (activeFocus)
                                    menu.revealNetworkRow(this, wifiFlickable);
                            }

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                        || event.key === Qt.Key_Space) {
                                    if (modelData.connected && !modelData.stateChanging)
                                        modelData.disconnect();
                                    else if (!modelData.stateChanging)
                                        Services.WifiControl.connect(modelData);
                                    event.accepted = true;
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: Config.Theme.spaceSm
                                Text {
                                    text: Config.Icons.glyph(modelData.stateChanging ? "sync"
                                        : (modelData.connected ? "check_circle" : wifiSignalIcon(Math.round((modelData.signalStrength ?? 0) * 100))))
                                    color: modelData.connected ? Config.Theme.colHighlight : Config.Theme.colFg

                                    font {
                                        family: Config.Icons.familyFor(text)
                                        variableAxes: Config.Icons.axes(modelData.connected)
                                        pixelSize: Config.Theme.iconSizeSm
                                    }
                                    renderType: Config.Icons.renderType(modelData.connected)

                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    color: Config.Theme.colFg
                                    elide: Text.ElideRight

                                    font {
                                        family: Config.Theme.fontFamily
                                        weight: Config.Theme.fontWeight
                                        pixelSize: Config.Theme.fontSizeSmall
                                    }

                                }

                                Text {
                                    text: Config.Icons.glyph(wifiSecurityIcon(modelData.security))
                                    visible: modelData.security !== WifiSecurityType.Open
                                    color: Config.Theme.colMuted
                                    font.family: Config.Icons.familyFor(text)
                                    font.pixelSize: Config.Theme.iconSizeXs
                                }

                                Text {
                                    text: Math.round((modelData.signalStrength ?? 0) * 100) + "%"
                                    color: Config.Theme.colMuted
                                    font.family: Config.Theme.fontFamily
                                    font.weight: Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeCaption
                                }

                                Text {
                                    text: modelData.known ? "Saved" : ""
                                    color: Config.Theme.colMuted
                                    font.family: Config.Theme.fontFamily
                                    font.weight: Config.Theme.fontWeight
                                    font.pixelSize: Config.Theme.fontSizeCaption
                                }

                            }

                            MouseArea {
                                id: wifiNetworkMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !modelData.stateChanging
                                cursorShape: modelData.stateChanging ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.connected && !modelData.stateChanging)
                                        modelData.disconnect();
                                    else if (!modelData.stateChanging)
                                        Services.WifiControl.connect(modelData);

                                }
                            }

                        }

                    }

                }

            }

            Widgets.ActionButton {
                Layout.fillWidth: true
                visible: Services.WifiControl.networks.length > menu.wifiInitialVisibleCount
                label: Services.WifiControl.showAll ? "Show less" : "Show all networks"
                iconName: Services.WifiControl.showAll ? "expand_less" : "expand_more"
                Accessible.name: Services.WifiControl.showAll ? "Show fewer Wi-Fi networks" : "Show all Wi-Fi networks"
                onClicked: {
                    Services.WifiControl.showAll = !Services.WifiControl.showAll;
                    if (!Services.WifiControl.showAll)
                        wifiFlickable.contentY = 0;
                }
            }

            Widgets.ActionButton {
                Layout.fillWidth: true
                label: "Refresh networks"
                iconName: "refresh"
                Accessible.name: "Refresh Wi-Fi networks"
                onClicked: Services.WifiControl.refreshNetworks()
            }

            Text {
                Layout.fillWidth: true
                visible: Services.WifiControl.errorText !== ""
                text: Services.WifiControl.errorText
                color: Config.Theme.colRed
                wrapMode: Text.Wrap
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeCaption
            }

            // DNS (see DnsSection.qml); also in the Settings tab, which covers wired.
            DnsSection {
                visible: Services.WifiControl.activeNetwork !== null
                    && Services.DnsControl.activeUuid !== ""
                    && Services.DnsControl.connectionType === "wifi"
            }

            // Wi-Fi password dialog
            Rectangle {
                Layout.fillWidth: true
                visible: Services.WifiControl.showPassword
                implicitHeight: passwordColumn.implicitHeight + 14
                radius: Config.Theme.radiusControl
                color: Config.Theme.alpha(Config.Theme.colTextSec, 0.1)

                ColumnLayout {
                    id: passwordColumn

                    spacing: 6

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 7
                    }

                    Text {
                        text: "Password for " + Services.WifiControl.pendingSsid
                        color: Config.Theme.colFg

                        font {
                            family: Config.Theme.fontFamily
                            pixelSize: Config.Theme.fontSizeCaption
                            bold: true
                        }

                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Widgets.ThemedTextField {
                            id: wifiPasswordField

                            Layout.fillWidth: true
                            placeholderText: "Password"
                            echoMode: TextInput.Password
                            horizontalTextPadding: 6
                            text: Services.WifiControl.password
                            onTextChanged: Services.WifiControl.password = text
                            Keys.onReturnPressed: Services.WifiControl.connectSecured()

                            font {
                                pixelSize: Config.Theme.fontSizeCaption
                            }

                            background: Rectangle {
                                radius: Config.Theme.radiusSmall
                                color: Config.Theme.alpha(Config.Theme.colTextSec, 0.14)
                                border.width: Config.Theme.borderWidth
                                border.color: Config.Theme.alpha(Config.Theme.colTextSec, 0.25)
                            }

                        }

                        Widgets.IconButton {
                            iconName: "arrow_forward"
                            implicitWidth: Config.Theme.controlMinSize
                            implicitHeight: Config.Theme.controlMinSize
                            Accessible.name: "Connect to Wi-Fi network " + Services.WifiControl.pendingSsid
                            onClicked: Services.WifiControl.connectSecured()
                        }

                    }

                    Widgets.LabelButton {
                        Layout.alignment: Qt.AlignLeft
                        text: "Cancel"
                        labelFontSize: Config.Theme.fontSizeCaption
                        cornerRadius: Config.Theme.radiusSmall
                        outlineOnFocus: true
                        idleTextColor: Config.Theme.colMuted
                        hoverTextColor: Config.Theme.colHighlight
                        hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colTextSec, 0.12)
                        Accessible.name: "Cancel Wi-Fi connection"
                        onClicked: Services.WifiControl.cancelPassword()
                    }

                }

            }

        }

    }

}
