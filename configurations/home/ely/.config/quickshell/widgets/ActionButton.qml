import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".." as Config

Button {
    id: root

    // Qt only activates buttons with Space; make Enter behave like a click too.
    Keys.onReturnPressed: event => { root.clicked(); event.accepted = true; }
    Keys.onEnterPressed: event => { root.clicked(); event.accepted = true; }

    required property string label
    required property string iconName
    property bool emphasized: false

    implicitWidth: actionRow.implicitWidth + 24
    implicitHeight: 38
    opacity: enabled ? 1 : 0.45
    activeFocusOnTab: true

    // Button stretches contentItem to its full width, so center the row inside a
    // wrapper instead of letting the layout spread the icon and label apart.
    contentItem: Item {
        implicitWidth: actionRow.implicitWidth
        implicitHeight: actionRow.implicitHeight

        RowLayout {
            id: actionRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: Config.Icons.glyph(root.iconName)
                color: root.emphasized || root.hovered || root.activeFocus
                    ? Config.Theme.colOnHighlightContainer : Config.Theme.colFg
                font.family: Config.Icons.familyFor(text)
                font.pixelSize: Config.Theme.iconSizeSm
            }

            Text {
                text: root.label
                color: root.emphasized || root.hovered || root.activeFocus
                    ? Config.Theme.colOnHighlightContainer : Config.Theme.colFg
                font.family: Config.Theme.fontFamily
                font.pixelSize: Config.Theme.fontSizeSmall
                font.weight: (root.emphasized) ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
            }
        }
    }

    background: Rectangle {
        radius: Config.Theme.buttonRadius(height, Config.Theme.radiusControl, root.down)
        color: root.emphasized || root.hovered || root.activeFocus
            ? Config.Theme.colHighlightContainer : Config.Theme.colSurface
        border.width: root.activeFocus ? 1 : 0
        border.color: Config.Theme.colHighlight

        Behavior on radius {
            NumberAnimation {
                duration: Config.Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Config.Theme.curveSpatialFast
            }
        }

        PressRipple { control: root }
    }
}
