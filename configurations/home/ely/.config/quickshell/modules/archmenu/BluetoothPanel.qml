import "../.." as Config
import "../../services" as Services
import "../../widgets" as Widgets
import "../ListSync.js" as ListSync
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: bluetoothPanel
    required property var menu

    // Device rows mirror the list incrementally (see ListSync.js), so a device
    // appearing or connecting adds/moves rows instead of rebuilding them all
    ListModel { id: deviceModel }
    property var deviceCache: ({})
    readonly property var shownDevices: Services.BluetoothControl.devices
    onShownDevicesChanged: ListSync.sync(deviceModel, deviceCache, shownDevices, device => device.address)
    Component.onCompleted: ListSync.sync(deviceModel, deviceCache, shownDevices, device => device.address)
    // Expands from the tile instead of popping in: height grows from 0 with
    // the content clipped, then shrinks back before hiding
    readonly property bool open: Services.BluetoothControl.expanded
    property real reveal: open ? 1 : 0
    Behavior on reveal {
        NumberAnimation {
            duration: bluetoothPanel.open ? Config.Theme.motionDefault : Config.Theme.motionExit
            easing.type: Easing.BezierSpline
            easing.bezierCurve: bluetoothPanel.open ? Config.Theme.curveSpatialDefault : Config.Theme.curveExit
        }
    }
    visible: reveal > 0
    clip: true
    opacity: Math.min(1, reveal * 1.5)
    Layout.preferredHeight: Math.max(0, bluetoothColumn.implicitHeight + 20) * reveal
    Layout.fillWidth: true
    implicitHeight: bluetoothColumn.implicitHeight + 20
    radius: Config.Theme.radiusControl
    color: bluetoothHover.hovered ? Config.Theme.alpha(Config.Theme.colTextSec, 0.18) : Config.Theme.alpha(Config.Theme.colTextSec, 0.1)

    HoverHandler { id: bluetoothHover }

    ColumnLayout {
        id: bluetoothColumn

        spacing: Config.Theme.spaceSm
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 10
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: bluetoothHeader.implicitHeight

            RowLayout {
                id: bluetoothHeader
                anchors.fill: parent

                Text {
                    text: Config.Icons.glyph("bluetooth")
                    color: Services.BluetoothControl.enabled ? Config.Theme.colHighlight : Config.Theme.colMuted

                    font {
                        family: Config.Icons.familyFor(text)
                        variableAxes: Config.Icons.axes(Services.BluetoothControl.enabled)
                        pixelSize: Config.Theme.iconSizeLg
                    }
                    renderType: Config.Icons.renderType(Services.BluetoothControl.enabled)

                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: "Bluetooth"
                        color: Config.Theme.colFg

                        font {
                            family: Config.Theme.fontFamily
                            pixelSize: Config.Theme.fontSize
                            bold: true
                        }

                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (Services.BluetoothControl.powerBusy)
                                return Services.BluetoothControl.powerTarget ? "Turning on…" : "Turning off…";
                            if (!Services.BluetoothControl.enabled)
                                return Services.BluetoothControl.blocked ? "Blocked by the system" : "Disabled";

                            if (Services.BluetoothControl.connectedCount > 0)
                                return Services.BluetoothControl.connectedCount + " connected";

                            return "No connected devices";
                        }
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
                    text: Config.Icons.glyph(Services.BluetoothControl.enabled ? (Services.BluetoothControl.expanded ? "expand_less" : "expand_more") : "")
                    color: Config.Theme.colMuted

                    font {
                        family: Config.Icons.familyFor(text)
                        pixelSize: Config.Theme.iconSizeMd
                    }

                }

                Rectangle {
                    id: bluetoothToggle
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 22
                    radius: Config.Theme.scaledRadius(height / 2)
                    color: Services.BluetoothControl.enabled ? Config.Theme.alpha(Config.Theme.colHighlight, 0.45) : Config.Theme.alpha(Config.Theme.colTextSec, 0.35)

                    Rectangle {
                        x: Services.BluetoothControl.enabled ? parent.width - width - 3 : 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        radius: Config.Theme.scaledRadius(height / 2)
                        color: Services.BluetoothControl.enabled ? Config.Theme.colHighlight : Config.Theme.colFg
                        Behavior on x { NumberAnimation { duration: 140 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Services.BluetoothControl.toggle()
                    }
                }

            }

            MouseArea {
                anchors.fill: parent
                z: -1
                cursorShape: Qt.PointingHandCursor
                onClicked: Services.BluetoothControl.toggleExpanded()
            }
        }

        // Power and rfkill errors happen while the device list below is hidden.
        Text {
            Layout.fillWidth: true
            visible: !Services.BluetoothControl.enabled && Services.BluetoothControl.actionMessage !== ""
            text: Services.BluetoothControl.actionMessage
            color: Config.Theme.colRed
            wrapMode: Text.Wrap
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeCaption
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: Services.BluetoothControl.expanded && Services.BluetoothControl.enabled
            spacing: Config.Theme.spaceXs
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Config.Theme.alpha(Config.Theme.colTextSec, 0.2)
            }

            Text {
                Layout.fillWidth: true
                visible: Services.BluetoothPairingAgent.status !== ""
                text: Services.BluetoothPairingAgent.status
                color: Services.BluetoothPairingAgent.ready ? Config.Theme.colMuted : Config.Theme.colYellow
                wrapMode: Text.Wrap
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeCaption
            }

            Rectangle {
                Layout.fillWidth: true
                visible: Services.BluetoothPairingAgent.promptType !== ""
                implicitHeight: bluetoothAgentPrompt.implicitHeight + 16
                radius: Config.Theme.radiusControl
                color: Config.Theme.alpha(Config.Theme.colHighlight, 0.12)

                ColumnLayout {
                    id: bluetoothAgentPrompt
                    anchors.fill: parent
                    anchors.margins: Config.Theme.spaceSm
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: Services.BluetoothPairingAgent.promptText
                        color: Config.Theme.colFg
                        wrapMode: Text.Wrap
                        font.family: Config.Theme.fontFamily
                        font.weight: Config.Theme.fontWeight
                        font.pixelSize: Config.Theme.fontSizeCaption
                    }

                    Widgets.ThemedTextField {
                        id: bluetoothPinInput
                        Layout.fillWidth: true
                        visible: Services.BluetoothPairingAgent.promptType === "pin"
                        placeholderText: "PIN or code"
                        horizontalTextPadding: 6
                        inputMethodHints: Qt.ImhDigitsOnly
                        font.pixelSize: Config.Theme.fontSizeCaption
                        onVisibleChanged: if (visible) forceActiveFocus()
                        Keys.onReturnPressed: {
                            Services.BluetoothPairingAgent.answerPrompt(text);
                            text = "";
                        }
                        background: Rectangle {
                            radius: Config.Theme.radiusSmall
                            color: Config.Theme.alpha(Config.Theme.colTextSec, 0.14)
                            border.width: Config.Theme.borderWidth
                            border.color: Config.Theme.alpha(Config.Theme.colTextSec, 0.25)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Config.Theme.spaceSm
                        Item { Layout.fillWidth: true }

                        Widgets.LabelButton {
                            text: Services.BluetoothPairingAgent.promptType === "display" ? "OK" : "Decline"
                            labelFontSize: Config.Theme.fontSizeCaption
                            cornerRadius: Config.Theme.radiusSmall
                            outlineOnFocus: true
                            idleTextColor: Config.Theme.colMuted
                            hoverTextColor: Config.Theme.colFg
                            hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colTextSec, 0.12)
                            Accessible.name: text === "OK" ? "Accept Bluetooth confirmation" : "Decline Bluetooth pairing"
                            onClicked: Services.BluetoothPairingAgent.cancelPrompt()
                        }

                        Widgets.LabelButton {
                            visible: Services.BluetoothPairingAgent.promptType === "confirm"
                            text: "Confirm"
                            labelFontSize: Config.Theme.fontSizeCaption
                            cornerRadius: Config.Theme.radiusSmall
                            outlineOnFocus: true
                            idleTextColor: Config.Theme.colHighlight
                            hoverTextColor: Config.Theme.colHighlight
                            hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.14)
                            Accessible.name: "Confirm Bluetooth pairing"
                            onClicked: Services.BluetoothPairingAgent.answerPrompt("yes")
                        }

                        Widgets.LabelButton {
                            visible: Services.BluetoothPairingAgent.promptType === "pin"
                            text: "Send"
                            labelFontSize: Config.Theme.fontSizeCaption
                            cornerRadius: Config.Theme.radiusSmall
                            outlineOnFocus: true
                            idleTextColor: Config.Theme.colHighlight
                            hoverTextColor: Config.Theme.colHighlight
                            hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colHighlight, 0.14)
                            Accessible.name: "Send Bluetooth code"
                            onClicked: {
                                Services.BluetoothPairingAgent.answerPrompt(bluetoothPinInput.text);
                                bluetoothPinInput.text = "";
                            }
                        }
                    }
                }
            }

            Text {
                visible: Services.BluetoothControl.devices.length === 0
                Layout.fillWidth: true
                text: Services.BluetoothControl.scanning ? "Searching for devices…" : "No known devices"
                color: Config.Theme.colMuted
                horizontalAlignment: Text.AlignHCenter
                topPadding: 8
                bottomPadding: 8
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeCaption
            }

            Flickable {
                id: bluetoothDevicesFlickable
                Layout.fillWidth: true
                visible: Services.BluetoothControl.devices.length > 0
                implicitHeight: Math.min(bluetoothDeviceRows.implicitHeight, menu.bluetoothMaxHeight)
                contentWidth: width
                contentHeight: bluetoothDeviceRows.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                ScrollBar.vertical: Widgets.ThemeScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                Column {
                    id: bluetoothDeviceRows
                    width: bluetoothDevicesFlickable.width
                    spacing: 2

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
                        model: deviceModel

                        delegate: Rectangle {
                            id: bluetoothDeviceDelegate
                            required property string key
                            required property int rev
                            readonly property var modelData: { rev; return bluetoothPanel.deviceCache[key]; }

                            width: bluetoothDeviceRows.width
                            implicitHeight: Math.max(46, bluetoothDeviceRow.implicitHeight + 14)
                            height: implicitHeight
                            radius: Config.Theme.radiusControl
                            activeFocusOnTab: Services.BluetoothControl.busyAddress !== modelData.address
                            Accessible.role: Accessible.Button
                            Accessible.name: Services.BluetoothControl.displayName(modelData)
                                + (Services.BluetoothControl.isConnected(modelData.address)
                                   ? ", connected" : ", Bluetooth device")
                            color: activeFocus
                                ? Config.Theme.alpha(Config.Theme.colHighlight, Config.Theme.stateSelectedOpacity)
                                : (bluetoothDeviceMouse.containsMouse || bluetoothForgetMouse.containsMouse
                                    ? Config.Theme.alpha(Config.Theme.colTextSec, Config.Theme.stateHoverOpacity)
                                    : "transparent")
                            border.width: activeFocus ? 1 : 0
                            border.color: Config.Theme.colHighlight

                            onActiveFocusChanged: {
                                if (activeFocus)
                                    menu.revealNetworkRow(this, bluetoothDevicesFlickable);
                            }

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                        || event.key === Qt.Key_Space) {
                                    if (Services.BluetoothControl.isConnected(modelData.address))
                                        Services.BluetoothControl.disconnectDevice(modelData.address);
                                    else if (modelData.paired)
                                        Services.BluetoothControl.connectDevice(modelData.address);
                                    else
                                        Services.BluetoothControl.pairDevice(modelData.address);
                                    event.accepted = true;
                                }
                            }

                            RowLayout {
                                id: bluetoothDeviceRow
                                z: 1
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: Config.Theme.spaceSm
                                Text {
                                    text: Config.Icons.glyph(Services.BluetoothControl.isConnected(modelData.address) ? "bluetooth_connected" : "bluetooth")
                                    color: Services.BluetoothControl.isConnected(modelData.address) ? Config.Theme.colHighlight : Config.Theme.colFg

                                    font {
                                        family: Config.Icons.familyFor(text)
                                        variableAxes: Config.Icons.axes(Services.BluetoothControl.isConnected(modelData.address))
                                        pixelSize: Config.Theme.iconSizeSm
                                    }
                                    renderType: Config.Icons.renderType(Services.BluetoothControl.isConnected(modelData.address))

                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: Services.BluetoothControl.displayName(modelData)
                                        color: Config.Theme.colFg
                                        elide: Text.ElideRight

                                        font {
                                            family: Config.Theme.fontFamily
                                            weight: Config.Theme.fontWeight
                                            pixelSize: Config.Theme.fontSizeSmall
                                        }

                                    }

                                    Text {
                                        text: Services.BluetoothControl.busyAddress === modelData.address
                                            ? (Services.BluetoothControl.busyAction === "pair" ? "Pairing…"
                                               : Services.BluetoothControl.busyAction === "connect" ? "Connecting…"
                                               : Services.BluetoothControl.busyAction === "disconnect" ? "Disconnecting…" : "Removing…")
                                            : (Services.BluetoothControl.isConnected(modelData.address) ? "Connected" : (modelData.paired ? "Paired" : "Available to pair"))
                                        color: Services.BluetoothControl.isConnected(modelData.address) || Services.BluetoothControl.busyAddress === modelData.address
                                            ? Config.Theme.colHighlight : Config.Theme.colMuted

                                        font {
                                            family: Config.Theme.fontFamily
                                            weight: Config.Theme.fontWeight
                                            pixelSize: Config.Theme.fontSizeCaption
                                        }

                                    }

                                    Text {
                                        visible: Services.BluetoothControl.batteryLabel(modelData.address) !== ""
                                        text: "Battery " + Services.BluetoothControl.batteryLabel(modelData.address)
                                        color: Config.Theme.colMuted
                                        font.family: Config.Theme.fontFamily
                                        font.weight: Config.Theme.fontWeight
                                        font.pixelSize: Config.Theme.fontSizeCaption
                                    }

                                }

                                Text {
                                    id: bluetoothForgetIcon
                                    text: Config.Icons.glyph("delete_outline")
                                    visible: modelData.paired && (bluetoothDeviceDelegate.activeFocus
                                        || bluetoothDeviceMouse.containsMouse || bluetoothForgetMouse.containsMouse
                                        || activeFocus)
                                    color: activeFocus || bluetoothForgetMouse.containsMouse
                                        ? Config.Theme.colRed : Config.Theme.colMuted
                                    font.family: Config.Icons.familyFor(text)
                                    font.pixelSize: Config.Theme.iconSizeSm
                                    activeFocusOnTab: modelData.paired
                                    Accessible.role: Accessible.Button
                                    Accessible.name: "Forget Bluetooth device " + Services.BluetoothControl.displayName(modelData)
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                                || event.key === Qt.Key_Space) {
                                            Services.BluetoothControl.forgetDevice(modelData.address);
                                            event.accepted = true;
                                        }
                                    }

                                    MouseArea {
                                        id: bluetoothForgetMouse
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Services.BluetoothControl.forgetDevice(modelData.address)
                                    }
                                }

                                Text {
                                    text: Config.Icons.glyph(Services.BluetoothControl.busyAddress === modelData.address ? "sync"
                                        : (Services.BluetoothControl.isConnected(modelData.address) ? "link_off" : "link"))
                                    color: Config.Theme.colMuted

                                    font {
                                        family: Config.Icons.familyFor(text)
                                        pixelSize: Config.Theme.iconSizeSm
                                    }

                                }

                            }

                            MouseArea {
                                id: bluetoothDeviceMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (Services.BluetoothControl.isConnected(modelData.address))
                                        Services.BluetoothControl.disconnectDevice(modelData.address);
                                    else if (modelData.paired)
                                        Services.BluetoothControl.connectDevice(modelData.address);
                                    else
                                        Services.BluetoothControl.pairDevice(modelData.address);
                                }
                            }

                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                visible: Services.BluetoothControl.pendingForgetAddress !== ""
                implicitHeight: visible ? forgetConfirmation.implicitHeight + 16 : 0
                radius: Config.Theme.radiusControl
                color: Config.Theme.alpha(Config.Theme.colRed, 0.14)

                ColumnLayout {
                    id: forgetConfirmation
                    anchors.fill: parent
                    anchors.margins: Config.Theme.spaceSm
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: "Forget “" + Services.BluetoothControl.deviceName(Services.BluetoothControl.pendingForgetAddress) + "”?"
                        color: Config.Theme.colFg
                        wrapMode: Text.Wrap
                        font.family: Config.Theme.fontFamily
                        font.weight: Config.Theme.fontWeight
                        font.pixelSize: Config.Theme.fontSizeCaption
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Config.Theme.spaceSm
                        Item { Layout.fillWidth: true }

                        Widgets.LabelButton {
                            text: "Cancel"
                            labelFontSize: Config.Theme.fontSizeCaption
                            cornerRadius: Config.Theme.radiusSmall
                            outlineOnFocus: true
                            idleTextColor: Config.Theme.colMuted
                            hoverTextColor: Config.Theme.colFg
                            hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colTextSec, 0.12)
                            Accessible.name: "Cancel removing Bluetooth device"
                            onClicked: Services.BluetoothControl.pendingForgetAddress = ""
                        }

                        Widgets.LabelButton {
                            text: "Forget"
                            labelFontSize: Config.Theme.fontSizeCaption
                            cornerRadius: Config.Theme.radiusSmall
                            outlineOnFocus: true
                            idleTextColor: Config.Theme.colRed
                            hoverTextColor: Config.Theme.colRed
                            hoverBackgroundColor: Config.Theme.alpha(Config.Theme.colRed, 0.14)
                            Accessible.name: "Confirm removing Bluetooth device"
                            onClicked: Services.BluetoothControl.confirmForget()
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: Services.BluetoothControl.actionMessage !== ""
                text: Services.BluetoothControl.actionMessage
                color: Config.Theme.colRed
                wrapMode: Text.Wrap
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeCaption
            }

            Widgets.ActionButton {
                Layout.fillWidth: true
                label: Services.BluetoothControl.scanning ? "Scanning…" : "Scan for devices"
                iconName: Services.BluetoothControl.scanning ? "sync" : "bluetooth_searching"
                Accessible.name: Services.BluetoothControl.scanning ? "Stop Bluetooth scan" : "Scan for Bluetooth devices"
                onClicked: {
                    if (Services.BluetoothControl.scanning)
                        Services.BluetoothControl.stopScan();
                    else
                        Services.BluetoothControl.startScan();
                }
            }

        }

    }

}
