import QtQuick
import ".." as Config
import "../services" as Services
import "../widgets" as Widgets

// Clickable bar toggles (microphone mute, keep-awake, night light, active
// context profile). Kept in one module so Bar.qml can place them on the left
// (away from the quick-settings menu trigger) or inside device controls.
Row {
    id: root

    property bool groupHighlighted: false

    readonly property bool hasVisibleItems: micItem.visible
        || Services.Caffeine.active
        || Services.DisplayFilter.nightLight
        || Services.ContextProfiles.activeProfile !== null

    spacing: Config.Theme.moduleSpacing
    height: Config.Theme.moduleHeight

    Microphone {
        id: micItem
        groupHighlighted: root.groupHighlighted
        anchors.verticalCenter: parent.verticalCenter
    }

    // Keep awake is on (click or Enter/Space toggles it off).
    Item {
        id: caffeineItem
        visible: Services.Caffeine.active
        implicitWidth: visible ? caffeineIcon.implicitWidth : 0
        width: implicitWidth
        height: Config.Theme.moduleHeight
        anchors.verticalCenter: parent.verticalCenter
        activeFocusOnTab: visible
        Accessible.role: Accessible.Button
        Accessible.name: "Keep awake is on; turn it off"

        readonly property bool isHovered: caffeineMouse.containsMouse || activeFocus

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    || event.key === Qt.Key_Space) {
                Services.Caffeine.toggle();
                event.accepted = true;
            }
        }

        Text {
            id: caffeineIcon
            anchors.centerIn: parent
            text: Config.Icons.glyph("coffee")
            color: root.groupHighlighted
                ? Config.Theme.colOnHighlightContainer
                : (caffeineItem.isHovered ? Config.Theme.colFg : Config.Theme.colYellow)
            font.family: Config.Icons.familyFor(text)
            font.pixelSize: Config.Theme.iconSizeSm
        }

        MouseArea {
            id: caffeineMouse
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Services.Caffeine.toggle()
        }

        Widgets.HintToolTip {
            text: "Keep awake is on (click to turn off)"
            shown: caffeineMouse.containsMouse
        }
    }

    // Night light is on (click or Enter/Space toggles it off).
    Item {
        id: nightLightItem
        visible: Services.DisplayFilter.nightLight
        implicitWidth: visible ? nightLightIcon.implicitWidth : 0
        width: implicitWidth
        height: Config.Theme.moduleHeight
        anchors.verticalCenter: parent.verticalCenter
        activeFocusOnTab: visible
        Accessible.role: Accessible.Button
        Accessible.name: "Night Light is on ("
            + Services.DisplayFilter.temperature + " K); turn it off"

        readonly property bool isHovered: nightLightMouse.containsMouse || activeFocus

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    || event.key === Qt.Key_Space) {
                Services.DisplayFilter.toggleNightLight();
                event.accepted = true;
            }
        }

        Text {
            id: nightLightIcon
            anchors.centerIn: parent
            text: Config.Icons.glyph("bedtime")
            color: root.groupHighlighted
                ? Config.Theme.colOnHighlightContainer
                : (nightLightItem.isHovered ? Config.Theme.colFg : Config.Theme.colYellow)
            font.family: Config.Icons.familyFor(text)
            font.pixelSize: Config.Theme.iconSizeSm
        }

        MouseArea {
            id: nightLightMouse
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Services.DisplayFilter.toggleNightLight()
        }

        Widgets.HintToolTip {
            text: "Night Light (" + Services.DisplayFilter.temperature + " K) — click to turn off"
            shown: nightLightMouse.containsMouse
        }
    }

    // Active context profile (click or Enter/Space restores defaults).
    Item {
        id: profileItem
        visible: Services.ContextProfiles.activeProfile !== null
        implicitWidth: visible ? profileIcon.implicitWidth : 0
        width: implicitWidth
        height: Config.Theme.moduleHeight
        anchors.verticalCenter: parent.verticalCenter
        activeFocusOnTab: visible
        Accessible.role: Accessible.Button
        Accessible.name: (Services.ContextProfiles.activeProfile?.label || "Profile")
            + " profile is active; restore defaults"

        readonly property bool isHovered: profileMouse.containsMouse || activeFocus

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    || event.key === Qt.Key_Space) {
                Services.ContextProfiles.deactivate();
                event.accepted = true;
            }
        }

        Text {
            id: profileIcon
            anchors.centerIn: parent
            text: Config.Icons.glyph(Services.ContextProfiles.activeProfile?.icon || "tune")
            color: root.groupHighlighted
                ? Config.Theme.colOnHighlightContainer
                : (profileItem.isHovered ? Config.Theme.colFg : Config.Theme.colHighlight)
            font.family: Config.Icons.familyFor(text)
            font.pixelSize: Config.Theme.iconSizeSm
        }

        MouseArea {
            id: profileMouse
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Services.ContextProfiles.deactivate()
        }

        Widgets.HintToolTip {
            text: (Services.ContextProfiles.activeProfile?.label || "Profile")
                + " profile active (click to restore)"
            shown: profileMouse.containsMouse
        }
    }
}
