import QtQuick
import QtQuick.Layouts
import ".." as Config

Rectangle {
    id: root

    required property string title
    required property string iconName
    required property string value
    property real progress: 0
    property bool muted: false

    radius: Config.Theme.radiusOsd
    color: Config.Theme.colOsdBg
    border.width: Config.Theme.osdBorderWidth
    border.color: Config.Theme.colOsdBorder

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: Config.Theme.osdSpacing

        Rectangle {
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            Layout.alignment: Qt.AlignVCenter
            radius: Config.Theme.radiusPanel
            color: root.muted ? Config.Colors.md3.surface_container_highest
                              : Config.Colors.md3.primary_container

            Text {
                anchors.centerIn: parent
                text: Config.Icons.glyph(root.iconName)
                color: root.muted ? Config.Colors.md3.on_surface_variant
                                  : Config.Colors.md3.on_primary_container
                font.family: Config.Icons.familyFor(text)
                font.pixelSize: Config.Theme.osdIconSize
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Config.Theme.spaceSm
            RowLayout {
                Layout.fillWidth: true
                spacing: Config.Theme.spaceSm
                Text {
                    Layout.fillWidth: true
                    text: root.title
                    color: Config.Theme.colTextSec
                    font.family: Config.Theme.fontFamily
                    font.weight: Config.Theme.fontWeight
                    font.pixelSize: Config.Theme.fontSizeSmall
                    elide: Text.ElideRight
                }

                Text {
                    text: root.value
                    color: root.muted ? Config.Theme.colTextSec : Config.Theme.colFg
                    font.family: Config.Theme.fontFamily
                    font.pixelSize: Config.Theme.fontSizeLarge
                    font.variableAxes: Config.Theme.fontAxesDisplay
                    font.weight: Font.DemiBold
                }
            }

            Rectangle {
                id: progressTrack
                Layout.fillWidth: true
                Layout.preferredHeight: Config.Theme.osdBarHeight
                radius: Config.Theme.osdBarRadius
                color: Config.Colors.md3.surface_container_highest
                clip: true

                Rectangle {
                    height: parent.height
                    width: parent.width * Math.max(0, Math.min(1, root.progress))
                    radius: parent.radius
                    color: root.muted ? Config.Theme.colOsdMuted : Config.Theme.colHighlight

                    Behavior on width {
                        NumberAnimation {
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveSpatialFast
                        }
                    }
                }
            }
        }
    }
}
