import QtQuick
import ".." as Config

Item {
    id: root

    height: Config.Theme.moduleHeight
    property real contentWidth: 0
    property bool interactive: false
    property bool selected: false
    property bool backgroundVisible: true
    property color backgroundColor: Config.Theme.colPanel
    property bool borderVisible: false
    readonly property bool hovered: hoverHandler.hovered
    readonly property bool highlighted: interactive && (hovered || activeFocus || selected)

    // Hidden groups stop reserving width in the Row and in anchor relations.
    width: visible ? contentWidth + 10 : 0
    // Grows/shrinks smoothly when its content changes size (track or window
    // title, a new workspace icon...) instead of making the bar jump. The
    // content is clipped to the pill while it catches up.
    clip: true
    Behavior on width {
        NumberAnimation {
            duration: Math.round(Config.Theme.motionFast * 1.3)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveEnter
        }
    }

    Rectangle {
        id: background
        anchors.fill: parent
        anchors.topMargin: (root.height - Config.Theme.moduleGroupHeight) / 2
        anchors.bottomMargin: (root.height - Config.Theme.moduleGroupHeight) / 2
        radius: Config.Theme.moduleGroupRadius
        visible: root.backgroundVisible || root.highlighted
        color: root.highlighted ? Config.Theme.colHighlightContainer : root.backgroundColor
        border.width: root.borderVisible && !root.highlighted ? Config.Theme.borderWidth : 0
        border.color: Config.Theme.alpha(Config.Theme.colBorderSubtle, 0.5)

        Behavior on color {
            ColorAnimation {
                duration: Config.Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Config.Theme.curveEffects
            }
        }
    }

    HoverHandler {
        id: hoverHandler
        enabled: root.interactive
    }
}
