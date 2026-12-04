import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".." as Config

Button {
    id: root

    // Qt only activates buttons with Space; make Enter behave like a click too.
    Keys.onReturnPressed: event => { root.clicked(); event.accepted = true; }
    Keys.onEnterPressed: event => { root.clicked(); event.accepted = true; }

    property string iconName: ""
    property bool selected: false
    // Off when the row draws one shared indicator that slides between tabs
    property bool showIndicator: true

    implicitHeight: 38

    contentItem: RowLayout {
        spacing: Config.Theme.spaceXs

        Text {
            text: Config.Icons.glyph(root.iconName)
            color: root.selected || root.activeFocus || root.hovered
                ? Config.Theme.colHighlight : Config.Theme.colTextSec
            font.family: Config.Icons.familyFor(text)
            font.pixelSize: Config.Theme.iconSizeSm
            font.variableAxes: Config.Icons.axes(root.selected)
            renderType: Config.Icons.renderType(root.selected)
        }

        Text {
            Layout.fillWidth: true
            text: root.text
            color: root.selected || root.activeFocus || root.hovered
                ? Config.Theme.colFg : Config.Theme.colTextSec
            font.family: Config.Theme.fontFamily
            font.pixelSize: Config.Theme.fontSizeSmall
            font.weight: (root.selected) ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
            verticalAlignment: Text.AlignVCenter

            Behavior on color {
                ColorAnimation {
                    duration: Config.Theme.motionFast
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Config.Theme.curveEffects
                }
            }
        }
    }

    background: Rectangle {
        radius: Config.Theme.radiusControl

        PressRipple { control: root }
        color: root.selected
            ? Config.Theme.alpha(Config.Theme.colHighlight, Config.Theme.stateSelectedOpacity)
            : (root.hovered || root.activeFocus
                ? Config.Theme.alpha(Config.Theme.colHighlight, Config.Theme.stateHoverOpacity)
                : "transparent")

        Rectangle {
            visible: root.selected && root.showIndicator
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width * 0.58
            height: 2
            radius: Config.Theme.scaledRadius(1)
            color: Config.Theme.colHighlight

            Behavior on width {
                NumberAnimation {
                    duration: Config.Theme.motionDefault
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Config.Theme.curveSpatialDefault
                }
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: Config.Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Config.Theme.curveEffects
            }
        }
    }
}
