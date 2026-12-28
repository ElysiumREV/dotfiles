import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import ".." as Config
import "../services" as Services

// Hover card under the bar Bluetooth (and Do Not Disturb) indicator: adapter
// state, connected devices with battery levels when reported by BlueZ, paired
// count, and DND state.
PopupWindow {
    id: root

    required property Item anchorItem

    readonly property var bt: Services.BluetoothControl
    readonly property bool enabled: bt.enabled
    readonly property bool blocked: bt.blocked
    readonly property var connectedDevices: (Bluetooth.devices?.values ?? []).filter(d => d && d.connected)
    readonly property int pairedCount: (bt.adapter?.devices?.values ?? []).filter(d => d && d.paired).length

    readonly property string statusTag: {
        if (blocked)
            return "Blocked";
        if (!enabled)
            return "Off";
        if (connectedDevices.length > 0)
            return connectedDevices.length + " connected";
        return "On";
    }

    component InfoRow: RowLayout {
        id: infoRow
        required property string icon
        required property string label
        property string trailing: ""
        property color iconColor: Config.Theme.colHighlight
        Layout.fillWidth: true
        spacing: Config.Theme.spaceSm
        visible: label !== ""

        Text {
            text: Config.Icons.glyph(infoRow.icon)
            color: infoRow.iconColor
            font.family: Config.Icons.familyFor(text)
            font.pixelSize: Config.Theme.iconSizeXs
        }

        Text {
            Layout.fillWidth: true
            text: infoRow.label
            color: Config.Theme.colFg
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeSmall
            elide: Text.ElideRight
        }

        Text {
            visible: infoRow.trailing !== ""
            text: infoRow.trailing
            color: Config.Theme.colTextSec
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeightStrong
            font.pixelSize: Config.Theme.fontSizeSmall
        }
    }

    anchor.item: anchorItem
    anchor.rect.x: anchorItem.width / 2
    anchor.rect.y: anchorItem.height
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 6

    implicitWidth: 248
    implicitHeight: content.implicitHeight + 2 * Config.Theme.spaceMd
    color: "transparent"

    onVisibleChanged: if (visible) popupEnter.restart()
    ParallelAnimation {
        id: popupEnter
        NumberAnimation {
            target: root.contentItem
            property: "opacity"
            from: 0
            to: 1
            duration: Config.Theme.motionFast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveEnter
        }
        NumberAnimation {
            target: root.contentItem
            property: "scale"
            from: 0.94
            to: 1
            duration: Math.round(Config.Theme.motionFast * 1.3)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveEnter
        }
    }
    Component.onCompleted: contentItem.transformOrigin = Item.Top

    Rectangle {
        anchors.fill: parent
        radius: Config.Theme.radiusCard
        color: Config.Theme.colSurfaceRaised
        border.width: Config.Theme.borderWidth
        border.color: Config.Theme.colBorderSubtle
    }

    ColumnLayout {
        id: content

        anchors.fill: parent
        anchors.margins: Config.Theme.spaceMd
        spacing: Config.Theme.spaceSm

        RowLayout {
            Layout.fillWidth: true
            spacing: Config.Theme.spaceSm

            Text {
                text: Config.Icons.glyph(root.enabled ? "bluetooth" : "bluetooth_disabled")
                color: root.connectedDevices.length > 0 ? Config.Theme.colHighlight : Config.Theme.colMuted
                font.family: Config.Icons.familyFor(text)
                font.pixelSize: Config.Theme.iconSizeXl
            }

            Text {
                Layout.fillWidth: true
                text: "Bluetooth"
                color: Config.Theme.colFg
                font.family: Config.Theme.fontFamilyDisplay
                font.pixelSize: Config.Theme.fontSize
                font.variableAxes: Config.Theme.fontAxesDisplay
                font.weight: Config.Theme.fontWeightStrong
            }

            Text {
                text: root.statusTag
                color: Config.Theme.colTextSec
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
            }
        }

        Repeater {
            model: root.connectedDevices.slice(0, 4)

            delegate: InfoRow {
                required property var modelData
                readonly property string batText: root.bt.batteryLabel(modelData.address)
                icon: "bluetooth_connected"
                label: root.bt.displayName(modelData)
                trailing: batText
            }
        }

        InfoRow {
            icon: "bluetooth"
            label: root.enabled && root.connectedDevices.length === 0
                ? (root.pairedCount > 0 ? root.pairedCount + " paired device(s)" : "No devices connected")
                : ""
            iconColor: Config.Theme.colMuted
        }

        InfoRow {
            icon: "notifications_off"
            label: Services.Notifications.doNotDisturb ? "Do Not Disturb is on" : ""
        }

        Text {
            Layout.fillWidth: true
            text: "Click for Bluetooth controls"
            color: Config.Theme.colMuted
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeCaption
        }
    }
}
