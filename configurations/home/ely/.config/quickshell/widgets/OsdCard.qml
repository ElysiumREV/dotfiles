import QtQuick
import QtQuick.Layouts
import ".." as Config

Rectangle {
    id: root

    required property string title
    required property string iconName
    required property string value
    property string subtitle: ""
    property bool showProgress: true
    property real progress: 0
    property bool muted: false
    // false plays the exit; exitFinished() then lets the owner drop the window
    property bool shown: true
    signal exitFinished()

    // Starts hidden and reveals itself once created, so it also animates in
    property bool revealed: false
    readonly property bool onScreen: revealed && shown
    Component.onCompleted: revealed = true

    // Scale without overshoot: the window is exactly the card's size, so
    // anything above 1 would be cut at its edges
    opacity: onScreen ? 1 : 0
    scale: onScreen ? 1 : 0.88
    Behavior on opacity {
        NumberAnimation {
            duration: root.onScreen ? Config.Theme.motionFast : Config.Theme.motionExit
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.onScreen ? Config.Theme.curveEnter : Config.Theme.curveExit
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: root.onScreen ? Config.Theme.motionEnter : Config.Theme.motionExit
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.onScreen ? Config.Theme.curveEnter : Config.Theme.curveExit
        }
    }
    onOpacityChanged: if (opacity === 0 && revealed && !shown) exitFinished()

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
            Layout.alignment: Qt.AlignVCenter
            spacing: root.showProgress ? Config.Theme.spaceSm : 2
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
                    font.family: Config.Theme.fontFamilyDisplay
                    font.pixelSize: root.value.length <= 6
                        ? Config.Theme.fontSizeLarge : Config.Theme.fontSize + 3
                    font.variableAxes: Config.Theme.fontAxesDisplay
                    font.weight: Config.Theme.fontWeightStrong
                }
            }

            Text {
                Layout.fillWidth: true
                visible: !root.showProgress && root.subtitle !== ""
                text: root.subtitle
                color: Config.Theme.colMuted
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeCaption
                elide: Text.ElideRight
            }

            Rectangle {
                id: progressTrack
                visible: root.showProgress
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
