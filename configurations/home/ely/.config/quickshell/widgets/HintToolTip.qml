import QtQuick
import QtQuick.Controls
import ".." as Config

// Themed hover hint that only appears after the pointer rests on the control,
// so moving across a list of options does not flash tooltips.
// Usage (declared inside the control it describes):
//   Widgets.HintToolTip { text: "What this option does"; shown: parent.hovered }
ToolTip {
    id: root

    property bool shown: false
    readonly property int maxTextWidth: 280

    visible: shown && text !== ""
    delay: 2000
    padding: Config.Theme.spaceSm
    contentWidth: Math.min(hintText.implicitWidth, maxTextWidth)

    // Fades and grows in from its center; fades out
    enter: Transition {
        ParallelAnimation {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: Config.Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Config.Theme.curveEnter
            }
            NumberAnimation {
                property: "scale"
                from: 0.94
                to: 1
                duration: Math.round(Config.Theme.motionFast * 1.3)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Config.Theme.curveEnter
            }
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "opacity"
            to: 0
            duration: Config.Theme.motionExit
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveExit
        }
    }

    contentItem: Text {
        id: hintText
        text: root.text
        color: Config.Theme.colFg
        wrapMode: Text.Wrap
        font.family: Config.Theme.fontFamily
        font.weight: Config.Theme.fontWeight
        font.pixelSize: Config.Theme.fontSizeSmall
    }

    background: Rectangle {
        radius: Config.Theme.radiusSmall
        color: Config.Theme.colSurfaceRaised
        border.width: Config.Theme.borderWidth
        border.color: Config.Theme.colBorderSubtle
    }
}
