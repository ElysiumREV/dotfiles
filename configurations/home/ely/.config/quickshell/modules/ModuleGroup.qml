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

    // Two-phase animated show/hide so pills are never horizontally clipped mid-flight:
    //   Hide: slide up / fade out at full width -> collapse width once invisible.
    //   Show: expand width to make room -> slide down / fade in cleanly.
    property bool shown: true
    property bool verticalSlide: false
    property real baseOpacity: 1.0
    property real extraTranslateX: 0
    property real extraTranslateY: 0

    // Plain stateful properties (initialized once in Component.onCompleted, NEVER
    // declaratively bound to `shown` so QML never snaps them before animations run).
    property bool initialized: false
    property bool layoutExpanded: true
    property real revealProgress: 1.0
    readonly property real revealSlideY: verticalSlide ? -(1 - revealProgress) * 26 : 0
    readonly property bool hovered: hoverHandler.hovered
    readonly property bool highlighted: interactive && (hovered || activeFocus || selected)

    Component.onCompleted: {
        layoutExpanded = shown;
        revealProgress = shown ? 1.0 : 0.0;
        initialized = true;
    }

    onShownChanged: {
        if (!initialized) {
            layoutExpanded = shown;
            revealProgress = shown ? 1.0 : 0.0;
            return;
        }
        hideAnim.stop();
        showAnim.stop();
        if (shown) {
            layoutExpanded = true;
            showAnim.start();
        } else {
            hideAnim.start();
        }
    }

    SequentialAnimation {
        id: showAnim
        PauseAnimation { duration: 100 }
        NumberAnimation {
            target: root
            property: "revealProgress"
            to: 1.0
            duration: Math.round(Config.Theme.motionFast * 1.3)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveEnter
        }
    }

    SequentialAnimation {
        id: hideAnim
        NumberAnimation {
            target: root
            property: "revealProgress"
            to: 0.0
            duration: Math.round(Config.Theme.motionExit * 1.1)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveExit
        }
        ScriptAction {
            script: if (!root.shown) root.layoutExpanded = false;
        }
    }

    visible: layoutExpanded || width > 0.5 || revealProgress > 0.01
    opacity: baseOpacity * revealProgress

    transform: Translate {
        x: root.extraTranslateX
        y: root.extraTranslateY + root.revealSlideY
    }

    // Width follows layoutExpanded (stays full width while exiting; opens first when entering).
    width: layoutExpanded ? contentWidth + 10 : 0
    clip: true
    Behavior on width {
        enabled: root.initialized
        NumberAnimation {
            duration: Math.round(Config.Theme.motionFast * 1.2)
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
        enabled: root.interactive && root.shown
    }
}
