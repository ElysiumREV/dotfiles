import QtQuick
import QtQuick.Controls
import ".." as Config

Switch {
    id: root

    // Qt only toggles switches with Space; make Enter work too.
    Keys.onReturnPressed: event => { root.toggle(); root.toggled(); event.accepted = true; }
    Keys.onEnterPressed: event => { root.toggle(); root.toggled(); event.accepted = true; }

    property string accessibleLabel: text
    // Longer explanation shown after hovering for a moment (empty = none).
    property string hint: ""

    implicitHeight: 42
    Accessible.name: accessibleLabel

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    HintToolTip {
        text: root.hint
        shown: root.hovered
    }

    contentItem: Text {
        text: root.text
        color: Config.Theme.colFg
        font.family: Config.Theme.fontFamily
        font.weight: Config.Theme.fontWeight
        font.pixelSize: Config.Theme.fontSize
        verticalAlignment: Text.AlignVCenter
        leftPadding: 0
        rightPadding: root.indicator.width + root.spacing
    }

    indicator: Rectangle {
        x: root.width - width
        y: root.height / 2 - height / 2
        implicitWidth: 42
        implicitHeight: 24
        radius: Config.Theme.scaledRadius(height / 2)
        color: root.checked ? Config.Theme.colHighlight : Config.Theme.colSurface
        border.width: root.activeFocus ? 2 : (root.checked ? 0 : 1)
        border.color: root.activeFocus ? Config.Theme.colFg : Config.Theme.colBorder

        Rectangle {
            x: root.checked ? parent.width - width - 3 : 3
            y: 3
            width: 18
            height: 18
            radius: Config.Theme.scaledRadius(height / 2)
            color: root.checked ? Config.Theme.colOnHighlight : Config.Theme.colTextSec
            Behavior on x { NumberAnimation { duration: Config.Theme.motionFast } }
        }
    }
}
