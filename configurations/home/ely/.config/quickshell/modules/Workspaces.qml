import Quickshell
import Quickshell.Hyprland
import QtQuick
import ".." as Config
import "../widgets" as Widgets
import "." as QsModules

Item {
    id: root

    property int workspaceCount: 10
    property real buttonSize: 26
    property real spacing: 4
    // Style token: "fill" (shape behind the icon) or "underline" (line below it)
    readonly property bool underline: Config.Theme.workspaceIndicator === "underline"
    readonly property real underlineThickness: 3
    readonly property real underlineGap: 2
    // Set to true to show urgency alerts on workspaces.
    property bool showUrgencyAlerts: false
    // Shared by all buttons so a swipe that crosses buttons keeps its progress.
    readonly property var wheelSteps: Widgets.WheelAccumulator {}

    readonly property var monitor:
        Hyprland.monitorFor(root.QsWindow.window?.screen)

    // Matches Hyprland's modules/monitor_workspaces.lua ordering:
    // primary monitor (DP-1 / eDP-1) gets index 0 (workspaces 1..10),
    // additional monitors get 11..20, 21..30, etc.
    readonly property int monitorIndex: {
        const current = root.monitor;
        if (!current || !current.name)
            return 0;
        const primary = { "DP-1": true, "eDP-1": true };
        const mons = (Hyprland.monitors.values ?? []).filter(m => m && m.name);
        mons.sort((a, b) => {
            const ap = primary[a.name] ? 0 : 1;
            const bp = primary[b.name] ? 0 : 1;
            if (ap !== bp)
                return ap - bp;
            const aid = Number(a.id ?? 999);
            const bid = Number(b.id ?? 999);
            if (aid !== bid)
                return aid - bid;
            return String(a.name).localeCompare(String(b.name));
        });
        const idx = mons.findIndex(m => m.name === current.name);
        return idx >= 0 ? idx : 0;
    }

    readonly property int workspaceOffset: monitorIndex * workspaceCount

    readonly property int activeIndex: {
        const id = monitor?.activeWorkspace?.id ?? -1;
        const local = id - workspaceOffset;
        return local >= 1 && local <= workspaceCount ? local - 1 : -1;
    }

    implicitWidth: strip.width
    implicitHeight: Config.Theme.moduleHeight

    Item {
        id: strip
        anchors.centerIn: parent

        width: root.workspaceCount * root.buttonSize
               + (root.workspaceCount - 1) * root.spacing
        height: root.buttonSize

        Rectangle {
            id: activeIndicator
            z: 1
            // Do not highlight workspace 1 when the current workspace is
            // outside the fixed 1–workspaceCount range shown below.
            visible: root.activeIndex >= 0

            x: root.activeIndex * (root.buttonSize + root.spacing)
            y: root.underline ? root.buttonSize + root.underlineGap : 0

            width: root.buttonSize
            height: root.underline ? root.underlineThickness : root.buttonSize
            radius: root.underline ? 0 : Config.Theme.scaledRadius(width / 2)
            color: Config.Theme.colHighlight

            Behavior on x {
                NumberAnimation {
                    duration: Config.Theme.motionDefault
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Config.Theme.curveSpatialDefault
                }
            }
        }

        Repeater {
            model: root.workspaceCount

            delegate: Item {
                id: workspaceItem

                required property int index
                readonly property int localSlot: index + 1
                readonly property int workspaceId: root.workspaceOffset + localSlot

                // `workspace` will be null when the workspace has not been created yet.
                readonly property var workspace:
                    Hyprland.workspaces.values.find(
                        item => item.id === workspaceId
                    )

                // Simple choice: the last window in the list represents the workspace.
                readonly property var toplevels:
                    workspace?.toplevels.values ?? []

                readonly property var mainToplevel:
                    toplevels.length > 0
                    ? toplevels[toplevels.length - 1]
                    : null

                readonly property string appId:
                    mainToplevel?.wayland?.appId ?? ""

                readonly property bool occupied: toplevels.length > 0
                readonly property bool active:
                    root.activeIndex === index
                readonly property bool showUrgency:
                    root.showUrgencyAlerts
                    && (workspace?.urgent ?? false)
                    && !(workspace?.focused ?? false)
                property var previewToplevel: null

                x: index * (root.buttonSize + root.spacing)
                y: 0
                width: root.buttonSize
                height: root.buttonSize
                z: 2

                // Layer 2: subtle background for an occupied workspace
                // (style token; the terminal style shows only the icon).
                Rectangle {
                    visible: Config.Theme.workspaceOccupiedBackground
                    anchors.centerIn: parent
                    width: root.buttonSize
                    height: root.buttonSize
                    radius: Config.Theme.scaledRadius(width / 2)
                    color: Config.Theme.colTextSec
                    opacity: workspaceItem.occupied
                             && !workspaceItem.active ? 0.13 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEffects
                        }
                    }
                }

                // Layer 3: hover.
                Rectangle {
                    anchors.centerIn: parent
                    width: root.buttonSize
                    height: root.buttonSize
                    radius: Config.Theme.scaledRadius(width / 2)
                    color: Config.Theme.colText
                    opacity: mouseArea.containsMouse
                             && !workspaceItem.active ? 0.10 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEffects
                        }
                    }
                }

                // Layer 4: main application icon.
                Image {
                    id: appIcon
                    anchors.centerIn: parent
                    width: 22
                    height: 22
                    sourceSize.width: width * 2
                    sourceSize.height: height * 2
                    asynchronous: true
                    smooth: true

                    // The fallback avoids a broken icon for apps without a desktop entry.
                    source: workspaceItem.appId
                        ? Quickshell.iconPath(
                            workspaceItem.appId,
                            "application-x-executable"
                        )
                        : ""

                    opacity: workspaceItem.occupied ? 1 : 0
                    scale: workspaceItem.active ? 1 : 0.82

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEffects
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveSpatialFast
                        }
                    }
                }

                // Shows a Roman numeral only if the workspace is empty.
                Text {
                    anchors.centerIn: parent
                    visible: !workspaceItem.occupied
                    text: root.toRoman(workspaceItem.localSlot)
                    // On the filled marker the numeral needs the background color;
                    // with an underline it is drawn on the bar, so it takes the accent.
                    color: workspaceItem.active
                           ? (root.underline ? Config.Theme.colHighlight : Config.Theme.colOnHighlight)
                           : Config.Theme.colDisabled
                    font {
                        family: Config.Theme.fontFamily
                        pixelSize: Config.Theme.fontSizeSmall
                        weight: Config.Theme.fontWeightStrong
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEffects
                        }
                    }
                }

                Rectangle {
                    id: urgencyFlash
                    anchors.centerIn: parent
                    width: root.buttonSize - 2
                    height: root.buttonSize - 2
                    radius: Config.Theme.scaledRadius(width / 2)
                    color: "transparent"
                    border.width: 2
                    border.color: Config.Theme.colRed
                    opacity: 0
                    z: 10
                }

                SequentialAnimation {
                    running: workspaceItem.showUrgency
                    loops: Animation.Infinite

                    NumberAnimation {
                        target: urgencyFlash
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: 180
                    }
                    PauseAnimation { duration: 420 }
                    NumberAnimation {
                        target: urgencyFlash
                        property: "opacity"
                        to: 0
                        duration: 300
                    }
                    PauseAnimation { duration: 300 }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        // Also creates/focuses a workspace that does not exist yet.
                        Hyprland.dispatch(
                            Hyprland.usingLua
                            ? `hl.dsp.focus({ workspace = ${workspaceItem.workspaceId} })`
                            : "workspace " + workspaceItem.workspaceId
                        )
                    }

                    onWheel: event => {
                        // Scrolling down moves forward; whole steps only (see WheelAccumulator).
                        const steps = root.wheelSteps.feed(event.angleDelta.y);
                        if (steps === 0)
                            return;
                        const curSlot = (root.monitor?.activeWorkspace?.id ?? (root.workspaceOffset + 1))
                            - root.workspaceOffset;
                        const delta = steps < 0 ? Math.abs(steps) : -Math.abs(steps);
                        const nextSlot = Math.max(1, Math.min(root.workspaceCount, curSlot + delta));
                        const targetId = root.workspaceOffset + nextSlot;
                        Hyprland.dispatch(Hyprland.usingLua
                            ? `hl.dsp.focus({ workspace = ${targetId} })`
                            : "workspace " + targetId);
                    }
                }

                HoverHandler {
                    id: workspacePreviewHover
                    onHoveredChanged: {
                        if (hovered) {
                            if (workspaceItem.occupied && workspaceItem.mainToplevel?.wayland)
                                workspacePreviewDelay.restart();
                        } else {
                            workspacePreviewDelay.stop();
                            workspaceItem.previewToplevel = null;
                            workspacePreviewLoader.activeAsync = false;
                        }
                    }
                }

                Timer {
                    id: workspacePreviewDelay
                    interval: 450
                    repeat: false
                    onTriggered: {
                        const handle = workspaceItem.mainToplevel?.wayland;
                        if (!handle) return;

                        workspaceItem.previewToplevel = handle;
                        workspacePreviewLoader.activeAsync = true;
                    }
                }

                LazyLoader {
                    id: workspacePreviewLoader
                    activeAsync: false

                    QsModules.WindowPreview {
                        targetScreen: root.QsWindow.window?.screen
                        sourceToplevel: workspaceItem.previewToplevel
                        popupX: {
                            const target = root.QsWindow.window?.screen;
                            const origin = workspaceItem.QsWindow.mapFromItem(
                                workspaceItem, 0, 0
                            );
                            return Math.max(0, Math.min(
                                origin.x + workspaceItem.width / 2 - implicitWidth / 2,
                                (target?.width ?? implicitWidth) - implicitWidth
                            ));
                        }
                    }
                }
            }
        }
    }

    function toRoman(num) {
        const values = [
            "", "I", "II", "III", "IV",
            "V", "VI", "VII", "VIII", "IX", "X"
        ];
        return values[num] ?? num;
    }
}
