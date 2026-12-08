import "../.." as Config
import "../../services" as Services
import "../../widgets" as Widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

ColumnLayout {
    required property var menu
    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: Config.Theme.spaceSm

    Text {
        Layout.fillWidth: true
        text: "Quick shortcuts"
        color: Config.Theme.colFg
        font.family: Config.Theme.fontFamily
        font.pixelSize: Config.Theme.fontSize
        font.weight: Config.Theme.fontWeightStrong
    }

    Text {
        Layout.fillWidth: true
        text: "System and Quickshell actions. Keyboard shortcuts are defined in Hyprland."
        color: Config.Theme.colTextSec
        font.family: Config.Theme.fontFamily
        font.weight: Config.Theme.fontWeight
        font.pixelSize: Config.Theme.fontSizeSmall
        wrapMode: Text.WordWrap
    }

    // Context profiles (services/ContextProfiles.qml): toggles that change
    // Do Not Disturb, power profile and brightness together.
    Text {
        Layout.fillWidth: true
        Layout.topMargin: Config.Theme.spaceXs
        text: "Profiles"
        color: Config.Theme.colFg
        font.family: Config.Theme.fontFamily
        font.pixelSize: Config.Theme.fontSizeSmall
        font.weight: Config.Theme.fontWeightStrong
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Config.Theme.spaceXs

        Repeater {
            model: Services.ContextProfiles.profiles

            delegate: Widgets.SegmentedTabButton {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.label
                iconName: modelData.icon
                selected: Services.ContextProfiles.active === modelData.id
                Accessible.name: (selected ? "Turn off " : "Turn on ") + modelData.label + " profile: "
                    + Services.ContextProfiles.summary(modelData.id)
                onClicked: Services.ContextProfiles.toggle(modelData.id)
            }
        }
    }

    Text {
        Layout.fillWidth: true
        text: Services.ContextProfiles.activeProfile
            ? Services.ContextProfiles.activeProfile.label + ": "
                + Services.ContextProfiles.summary(Services.ContextProfiles.active)
                + ". Click it again to restore your previous settings."
            : "Each profile changes several settings at once; turning it off restores them."
        color: Config.Theme.colTextSec
        wrapMode: Text.Wrap
        font.family: Config.Theme.fontFamily
        font.weight: Config.Theme.fontWeight
        font.pixelSize: Config.Theme.fontSizeCaption
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        rowSpacing: Config.Theme.spaceSm
        columnSpacing: Config.Theme.spaceSm

        Widgets.ActionButton {
            Layout.fillWidth: true
            label: "Lock screen"
            iconName: "lock"
            Accessible.name: label
            onClicked: {
                Services.Notifications.closeCenter();
                Quickshell.execDetached(["loginctl", "lock-session"]);
            }
        }

        Widgets.ActionButton {
            Layout.fillWidth: true
            label: "Session"
            iconName: "power_settings_new"
            Accessible.name: "Open session actions"
            onClicked: {
                Services.Notifications.closeCenter();
                Services.WindowControl.toggleLogout();
            }
        }

        Widgets.ActionButton {
            Layout.fillWidth: true
            label: "Launcher"
            iconName: "apps"
            Accessible.name: "Open launcher"
            onClicked: {
                Services.Notifications.closeCenter();
                Services.WindowControl.toggleLauncher();
            }
        }

        Widgets.ActionButton {
            Layout.fillWidth: true
            label: "Clipboard"
            iconName: "content_paste"
            Accessible.name: "Open clipboard history"
            onClicked: {
                Services.Notifications.closeCenter();
                Services.WindowControl.toggleClipboardHistory(Hyprland.focusedMonitor);
            }
        }

        Widgets.ActionButton {
            Layout.fillWidth: true
            Layout.columnSpan: 2
            label: "Configure audio"
            iconName: "tune"
            Accessible.name: "Open pavucontrol"
            onClicked: {
                Services.Notifications.closeCenter();
                Quickshell.execDetached(["pavucontrol"]);
            }
        }
    }

    RecorderCard {}

    Item { Layout.fillHeight: true }
}
