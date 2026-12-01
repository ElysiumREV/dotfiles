import QtQuick
import ".." as Config

Rectangle {
    id: root

    property color surfaceColor: Config.Theme.colSurface
    property color outlineColor: Config.Theme.colBorderSubtle
    property real outlineOpacity: Config.Theme.cardOutlineOpacity
    property int cornerRadius: Config.Theme.radiusCard
    property bool outlined: true

    radius: cornerRadius
    color: surfaceColor
    border.width: outlined ? Config.Theme.borderWidth : 0
    border.color: Qt.rgba(outlineColor.r, outlineColor.g, outlineColor.b, outlineOpacity)
}
