import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import ".." as Config
import "../services" as Services

// Hover card under the bar network indicator: wired / Wi-Fi state, signal bar,
// secondary connection when both are active, and active DNS mode.
PopupWindow {
    id: root

    required property Item anchorItem
    required property bool wiredConnected
    required property var connectedWifi
    required property string iconName

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property int signalPercent: connectedWifi
        ? Math.round(Math.max(0, Math.min(1, connectedWifi.signalStrength ?? 0)) * 100)
        : 0
    readonly property bool isConnected: wiredConnected || connectedWifi !== null
    readonly property color accentColor: {
        if (!isConnected)
            return Config.Theme.colMuted;
        if (!wiredConnected && signalPercent < 30)
            return Config.Theme.colYellow;
        return Config.Theme.colHighlight;
    }
    readonly property string headlineText: {
        if (wiredConnected)
            return "Ethernet";
        if (!wifiEnabled)
            return "Wi-Fi off";
        if (connectedWifi)
            return connectedWifi.name || "Wi-Fi";
        return "Disconnected";
    }
    readonly property string statusTag: {
        if (wiredConnected)
            return "Wired";
        if (!wifiEnabled)
            return "Disabled";
        if (connectedWifi)
            return signalPercent + "%";
        return "Offline";
    }
    readonly property string dnsText: {
        if (!isConnected || Services.DnsControl.activeUuid === "")
            return "";
        return "DNS: " + Services.DnsControl.label(Services.DnsControl.activeSpec.mode);
    }

    component InfoRow: RowLayout {
        id: infoRow
        required property string icon
        required property string label
        Layout.fillWidth: true
        spacing: Config.Theme.spaceSm
        visible: label !== ""

        Text {
            text: Config.Icons.glyph(infoRow.icon)
            color: Config.Theme.colHighlight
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
                text: Config.Icons.glyph(root.iconName)
                color: root.accentColor
                font.family: Config.Icons.familyFor(text)
                font.pixelSize: Config.Theme.iconSizeXl
            }

            Text {
                Layout.fillWidth: true
                text: root.headlineText
                color: Config.Theme.colFg
                font.family: Config.Theme.fontFamilyDisplay
                font.pixelSize: Config.Theme.fontSize
                font.variableAxes: Config.Theme.fontAxesDisplay
                font.weight: Config.Theme.fontWeightStrong
                elide: Text.ElideRight
            }

            Text {
                text: root.statusTag
                color: Config.Theme.colTextSec
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
            }
        }

        // Signal strength bar (when on Wi-Fi)
        Rectangle {
            visible: !root.wiredConnected && root.connectedWifi !== null
            Layout.fillWidth: true
            implicitHeight: 6
            radius: Config.Theme.scaledRadius(3)
            color: Config.Theme.alpha(Config.Theme.colTextSec, 0.18)

            Rectangle {
                width: parent.width * root.signalPercent / 100
                height: parent.height
                radius: parent.radius
                color: root.accentColor
            }
        }

        InfoRow {
            icon: "wifi"
            label: root.wiredConnected && root.connectedWifi
                ? "Wi-Fi also connected: " + root.connectedWifi.name + " (" + root.signalPercent + "%)"
                : ""
        }

        InfoRow {
            icon: "dns"
            label: root.dnsText
        }

        InfoRow {
            icon: "wifi"
            label: !root.isConnected && root.wifiEnabled
                ? (Services.WifiControl.networks.length + " network(s) in range")
                : ""
        }

        Text {
            Layout.fillWidth: true
            text: "Click for network controls"
            color: Config.Theme.colMuted
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeCaption
        }
    }
}
