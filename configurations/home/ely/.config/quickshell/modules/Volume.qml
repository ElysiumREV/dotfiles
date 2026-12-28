import QtQuick
import QtQuick.Layouts
import Quickshell
import ".." as Config
import "../widgets" as Widgets
import "../services" as QsServices

Item {
    id: root

    property bool groupHighlighted: false
    signal requestMenu()

    readonly property var volume: QsServices.Volume
    readonly property bool isHovered: mouseArea.containsMouse || root.activeFocus
    readonly property int percentage: volume?.percentage ?? 0
    readonly property bool muted: volume?.effectivelyMuted ?? true
    readonly property string icon: {
        if (muted || percentage <= 0)
            return "volume_off";
        if (percentage < 35)
            return "volume_down";
        return "volume_up";
    }

    // Hover/focus summary card. Hidden on click or while the Arch Menu is open.
    property bool summarySuppressed: false
    readonly property bool summaryWanted: !summarySuppressed
        && !QsServices.Notifications.centerVisible
        && (mouseArea.containsMouse || activeFocus)
    onSummaryWantedChanged: {
        if (summaryWanted)
            summaryDelay.restart();
        else {
            summaryDelay.stop();
            summaryLoader.active = false;
        }
    }

    Timer {
        id: summaryDelay
        interval: 400
        onTriggered: summaryLoader.active = root.summaryWanted
    }

    LazyLoader {
        id: summaryLoader

        VolumeSummaryPopup {
            anchorItem: root
            visible: true
        }
    }

    implicitWidth: volumeRow.implicitWidth
    implicitHeight: Config.Theme.moduleHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Audio controls, " + percentage + (muted ? " percent, muted" : " percent")

    onActiveFocusChanged: if (!activeFocus) summarySuppressed = false
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            summarySuppressed = true;
            root.requestMenu()
            event.accepted = true
        }
    }

    RowLayout {
        id: volumeRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: Config.Theme.moduleTightSpacing

        Text {
            id: volumeText
            Layout.alignment: Qt.AlignVCenter
            text: root.percentage + "%"
            font.family: Config.Theme.fontFamily
            font.pixelSize: Config.Theme.fontSizeSmall
            font.weight: Config.Theme.fontWeight
            color: root.groupHighlighted ? Config.Theme.colOnHighlightContainer : Config.Theme.colFg
            visible: !root.muted
            verticalAlignment: Text.AlignVCenter
        }

        Text {
            id: volumeIcon
            Layout.alignment: Qt.AlignVCenter
            text: Config.Icons.glyph(root.icon)
            font.family: Config.Icons.familyFor(text)
            font.pixelSize: Config.Theme.iconSizeSm
            verticalAlignment: Text.AlignVCenter

            color: {
                if (root.groupHighlighted) return Config.Theme.colOnHighlightContainer
                if (root.percentage <= 0) return Config.Theme.colDisabled
                if (root.muted) return Config.Theme.colDisabled
                if (root.isHovered) return Config.Theme.colHighlight
                if (root.percentage >= 75) return Config.Theme.colYellow
                return Config.Theme.colFg
            }
        }
    }

    Widgets.WheelAccumulator { id: wheelSteps }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onExited: root.summarySuppressed = false
        onClicked: {
            root.summarySuppressed = true;
            root.requestMenu();
        }

        onWheel: wheel => {
            const steps = wheelSteps.feed(wheel.angleDelta.y)
            if (steps !== 0)
                volume.setVolume(volume.volume + steps * 0.05)
        }
    }
}
