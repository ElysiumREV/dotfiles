import Quickshell
import QtQuick
import QtQuick.Layouts
import ".." as Config
import "../services" as Services
import "../widgets" as Widgets
import "./PopupGeometry.js" as PopupGeometry

Item {
    id: root

    required property var targetScreen
    property real screenWidth: 0
    readonly property real popupWidth: PopupGeometry.widthForScreen(targetScreen, 380, 24)

    implicitHeight: Config.Theme.moduleHeight
    implicitWidth: rowLayout.implicitWidth
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Resource usage: CPU " + Services.SystemStats.cpuUsage
        + " percent, memory " + Services.SystemStats.memoryUsage + " percent"
        + (Services.SystemStats.gpuAvailable ? ", GPU " + Services.SystemStats.gpuUsage + " percent" : "")

    function togglePopup() {
        if (usagePopupLoader.activeAsync) {
            if (usagePopupLoader.item)
                usagePopupLoader.item.visible = false
            usagePopupLoader.activeAsync = false
        } else {
            usagePopupLoader.activeAsync = true
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.togglePopup()
            event.accepted = true
        }
    }

    function popupPosition(width) {
        const point = root.QsWindow.mapFromItem(root, (root.width - width) / 2, root.height)
        return {
            x: Math.max(0, Math.min(point.x, Math.max(0, root.screenWidth - width)))
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: rowLayout.implicitWidth + 8
        height: Config.Theme.moduleHeight - 4
        radius: Config.Theme.scaledRadius(height / 2)
        color: "transparent"
        border.width: root.activeFocus ? 1 : 0
        border.color: Config.Theme.colHighlight
    }

    // Style token: "ring" (icon inside a usage ring) or "text" (label + percent)
    readonly property bool textMode: Config.Theme.systemStatusStyle === "text"

    RowLayout {
        id: rowLayout
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.textMode ? 0 : 6

        RowLayout {
            spacing: 2

            Text {
                visible: root.textMode
                text: "CPU " // one monospace cell before the value
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
                color: Config.Theme.colHighlight
            }

            Widgets.CircularProgressIcon {
                visible: !root.textMode
                diameter: 26
                iconSize: Config.Theme.iconSizeXs
                iconName: "planner_review"
                progress: Services.SystemStats.cpuUsage / 100
                ringColor: Config.Theme.colHighlight
                iconColor: Config.Theme.colFg
            }

            Text {
                text: root.textMode
                    ? (Services.SystemStats.cpuUsage + "%").padEnd(4, " ") // fixed width on the right: close to the label, the bar does not jump
                    : Services.SystemStats.cpuUsage
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
                color: Config.Theme.colFg
            }
        }

        Text {
            visible: root.textMode
            text: "│ " // box-drawing bar, full cell height like tmux separators
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeSmall
            color: Config.Theme.colMuted
        }

        RowLayout {
            spacing: 2

            Text {
                visible: root.textMode
                text: "MEM " // one monospace cell before the value
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
                color: Config.Theme.colHighlight
            }

            Widgets.CircularProgressIcon {
                visible: !root.textMode
                diameter: 26
                iconSize: Config.Theme.iconSizeXs
                iconName: "memory"
                progress: Services.SystemStats.memoryUsage / 100
                ringColor: Config.Theme.colHighlight
                iconColor: Config.Theme.colFg
            }

            Text {
                text: root.textMode
                    ? (Services.SystemStats.memoryUsage + "%").padEnd(4, " ") // fixed width on the right: close to the label, the bar does not jump
                    : Services.SystemStats.memoryUsage
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
                color: Config.Theme.colFg
            }
        }

        // GPU: only when SystemStats found a source (amdgpu sysfs or nvidia-smi)
        Text {
            visible: root.textMode && Services.SystemStats.gpuAvailable
            text: "│ " // box-drawing bar, full cell height like tmux separators
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeSmall
            color: Config.Theme.colMuted
        }

        RowLayout {
            visible: Services.SystemStats.gpuAvailable
            spacing: 2

            Text {
                visible: root.textMode
                text: "GPU " // one monospace cell before the value
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
                color: Config.Theme.colHighlight
            }

            Widgets.CircularProgressIcon {
                visible: !root.textMode
                diameter: 26
                iconSize: Config.Theme.iconSizeXs
                iconName: "developer_board"
                progress: Services.SystemStats.gpuUsage / 100
                ringColor: Config.Theme.colHighlight
                iconColor: Config.Theme.colFg
            }

            Text {
                text: root.textMode
                    ? (Services.SystemStats.gpuUsage + "%").padEnd(4, " ") // fixed width on the right: close to the label, the bar does not jump
                    : Services.SystemStats.gpuUsage
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
                color: Config.Theme.colFg
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    LazyLoader {
        id: usagePopupLoader

        SystemUsagePopup {
            targetScreen: root.targetScreen
            positionProvider: root.popupPosition
        }

        onActiveChanged: if (active && item) item.openPopup()
    }

    Connections {
        target: usagePopupLoader.item
        function onVisibleChanged() {
            if (target && !target.visible)
                usagePopupLoader.activeAsync = false
        }
    }
}
