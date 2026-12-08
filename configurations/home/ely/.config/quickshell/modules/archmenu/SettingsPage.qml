import "../.." as Config
import "../../services" as Services
import "../../widgets" as Widgets
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    required property var menu
    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: Config.Theme.spaceSm

    Text {
        Layout.fillWidth: true
        text: "Settings"
        color: Config.Theme.colFg
        font.family: Config.Theme.fontFamily
        font.pixelSize: Config.Theme.fontSize
        font.weight: Config.Theme.fontWeightStrong
    }

    Text {
        Layout.fillWidth: true
        text: "Customize the bar, appearance, launcher, notifications and DNS. Changes are saved automatically. Hover an option for details."
        color: Config.Theme.colTextSec
        wrapMode: Text.Wrap
        font.family: Config.Theme.fontFamily
        font.weight: Config.Theme.fontWeight
        font.pixelSize: Config.Theme.fontSizeSmall
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "Focused application"
        accessibleLabel: "Show the focused application in the bar"
        checked: Config.Preferences.bar.showFocusedApp
        hint: "Shows the title of the focused window in the middle of the bar."
        onToggled: Config.Preferences.bar.showFocusedApp = checked
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "Date in bar"
        accessibleLabel: "Show the date in the bar"
        checked: Config.Preferences.bar.showDate
        hint: "Adds the date next to the clock. Clicking the clock opens the calendar either way."
        onToggled: Config.Preferences.bar.showDate = checked
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "System tray"
        accessibleLabel: "Show system tray icons in the bar"
        checked: Config.Preferences.bar.showTray
        hint: "Shows tray icons from background apps (Discord, Steam...) in the bar."
        onToggled: Config.Preferences.bar.showTray = checked
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "Device controls"
        accessibleLabel: "Show volume, battery, Wi-Fi, Bluetooth and Do Not Disturb in the bar"
        checked: Config.Preferences.bar.showDeviceIndicators
        hint: "Shows the volume, battery, Wi-Fi, Bluetooth and Do Not Disturb indicators. Clicking them opens the matching panel."
        onToggled: Config.Preferences.bar.showDeviceIndicators = checked
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "System status"
        accessibleLabel: "Show CPU and memory indicators in the bar"
        checked: Config.Preferences.bar.showSystemStatus
        hint: "Shows CPU and memory usage in the bar. Clicking opens the system usage details."
        onToggled: Config.Preferences.bar.showSystemStatus = checked
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "Media"
        accessibleLabel: "Show the media player in the bar"
        checked: Config.Preferences.bar.showMedia
        hint: "Shows the current song and playback controls while a player is active."
        onToggled: Config.Preferences.bar.showMedia = checked
    }

    // Visual style (Theme.qml registry). The palette stays Matugen's; the
    // style changes shapes, fonts and motion here, in Hyprland and in Kitty.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 42
        spacing: Config.Theme.spaceSm

        HoverHandler { id: styleHover }

        Widgets.HintToolTip {
            text: "Changes shapes, fonts and animations of the shell, Hyprland windows and Kitty. Colors keep following the wallpaper."
            shown: styleHover.hovered
        }

        Text {
            Layout.fillWidth: true
            text: "Visual style"
            color: Config.Theme.colFg
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSize
        }

        Widgets.ThemedComboBox {
            Layout.preferredWidth: 150
            Layout.preferredHeight: 34
            popupAbove: false
            model: Services.StyleControl.available.map(id => Config.Theme.styles[id].displayName)
            currentIndex: Services.StyleControl.available.indexOf(Config.Theme.styleId)
            Accessible.name: "Visual style"
            onActivated: index => Services.StyleControl.setStyle(Services.StyleControl.available[index])
        }
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "Light mode"
        accessibleLabel: "Use the light color scheme instead of the dark one"
        enabled: !Services.WallpaperManager.busy
        checked: Config.Preferences.theme.mode === "light"
        hint: "Regenerates the Matugen palette from the current wallpaper in light mode, for the shell, terminal and GTK/KDE apps. Takes a few seconds."
        onToggled: Services.WallpaperManager.setColorMode(checked ? "light" : "dark")
    }

    Widgets.PreferenceSwitch {
        Layout.fillWidth: true
        text: "Prioritize used apps"
        accessibleLabel: "Prioritize recently used applications when launcher results tie"
        checked: Config.Preferences.launcher.prioritizeUsage
        hint: "When launcher results match equally well, apps you open more often come first. Off: alphabetical order."
        onToggled: Config.Preferences.launcher.prioritizeUsage = checked
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Config.Theme.spaceSm

        HoverHandler { id: durationHover }

        Widgets.HintToolTip {
            text: "How long notification pop-ups stay on screen. Apps that set their own duration keep it."
            shown: durationHover.hovered || durationSlider.hovered
        }

        Text {
            Layout.fillWidth: true
            text: "Default notification duration"
            color: Config.Theme.colFg
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSize
        }

        Text {
            text: Config.Preferences.notifications.defaultTimeoutSeconds + " s"
            color: Config.Theme.colTextSec
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeSmall
        }
    }

    Widgets.ThemedSlider {
        id: durationSlider
        Layout.fillWidth: true
        from: 1
        to: 10
        stepSize: 1
        value: Config.Preferences.notifications.defaultTimeoutSeconds
        Accessible.name: "Default notification duration in seconds"
        onMoved: {
            Config.Preferences.notifications.defaultTimeoutSeconds = Math.round(value);
            value = Qt.binding(() => Config.Preferences.notifications.defaultTimeoutSeconds);
        }
    }

    // DNS for the main connection, Wi-Fi or wired (the Wi-Fi panel only shows it on Wi-Fi).
    DnsSection {
        Layout.topMargin: Config.Theme.spaceSm
    }
}
