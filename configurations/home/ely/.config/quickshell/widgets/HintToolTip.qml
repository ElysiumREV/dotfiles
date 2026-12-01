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
