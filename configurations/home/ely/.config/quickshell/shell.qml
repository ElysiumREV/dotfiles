//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "widgets"
import "modules"
import "services" as Services
import "." as Config

ShellRoot {
    // Services that must run from startup (singletons are otherwise created on
    // first use): the clipboard watcher (history stays in memory), the DNS sync
    // that gives newly joined networks the default DNS, low battery alerts and
    // the hyprsunset night light/gamma.
    Component.onCompleted: {
        Services.ClipboardHistory.entries;
        Services.DnsControl.loaded;
        Services.BatteryAlerts.ready;
        Services.AutoPowerProfile.ready; // picks the power profile from charger/battery
        Services.DisplayFilter.available; // re-applies night light and gamma
        Services.StyleControl.ready; // carries theme.style to Hyprland and Kitty
    }

    IpcHandler {
        target: "shell"

        function toggleLauncher(): void { Services.WindowControl.toggleLauncher(); }
        function toggleKeybindCheatsheet(): void {
            keybindCheatsheet.toggle(Hyprland.focusedMonitor);
        }
        function toggleLogout(): void { Services.WindowControl.toggleLogout(); }
        // Called by scripts/browser-chooser.sh, the default handler for web links.
        function openBrowserChooser(url: string): void { Services.WindowControl.openBrowserChooser(url); }
        function toggleBrowserChooser(): void { Services.WindowControl.toggleBrowserChooser(); }
        // Called by ~/.config/hypr/scripts/gdrive.sh (Google Drive desktop entry).
        function toggleGoogleDrive(): void { Services.WindowControl.toggleGoogleDrive(); }
        function screenshotRegion(): void { screenshotSelector.open("region"); }
        function screenshotWindow(): void { screenshotSelector.open("window"); }
        function cancelScreenshot(): void { screenshotSelector.close(); }
        function toggleWallpaper(): void { Services.WindowControl.toggleWallpaper(); }
        function toggleWallhaven(): void { Services.WindowControl.toggleWallhaven(); }
        function toggleSettings(): void { Services.WindowControl.toggleSettings(); }
        function toggleLeftSidebar(): void { Services.WindowControl.toggleLeftSidebar(Hyprland.focusedMonitor); }
        function toggleClipboardHistory(): void {
            Services.WindowControl.toggleClipboardHistory(Hyprland.focusedMonitor);
        }
        function toggleNotificationCenter(): void {
            Services.Notifications.toggleCenter(Hyprland.focusedMonitor);
        }
        function toggleShortcutHub(): void {
            Services.Notifications.toggleCenter(Hyprland.focusedMonitor, "shortcuts");
        }
        function toggleVolumeMixer(): void {
            Services.Notifications.toggleCenter(Hyprland.focusedMonitor, "volume");
        }
        function toggleScreenRecording(): void {
            Services.ScreenRecorder.toggle();
        }
        // Visual styles registered in Theme.qml (material, terminal...).
        function setStyle(id: string): bool { return Services.StyleControl.setStyle(id); }
        function cycleStyle(): void { Services.StyleControl.cycle(); }
        function toggleColorMode(): void {
            Services.WallpaperManager.setColorMode(
                Config.Preferences.theme.mode === "light" ? "dark" : "light");
        }
        function setColorScheme(scheme: string): void {
            Services.WallpaperManager.setColorScheme(scheme);
        }
        // Context profiles: focus, gaming, battery (toggle; clearProfile restores).
        function toggleProfile(name: string): void {
            Services.ContextProfiles.toggle(name);
        }
        function clearProfile(): void {
            Services.ContextProfiles.deactivate();
        }
        function toggleCaffeine(): void {
            Services.Caffeine.toggle();
        }
        function toggleNightLight(): void {
            Services.DisplayFilter.toggleNightLight();
        }
        function toggleDoNotDisturb(): void {
            Services.Notifications.doNotDisturb = !Services.Notifications.doNotDisturb;
        }
        function syncBrightness(): void {
            Services.Brightness.readBrightness();
        }
        function increaseBrightness(): void {
            Services.Brightness.increaseBrightness();
        }
        function decreaseBrightness(): void {
            Services.Brightness.decreaseBrightness();
        }
        function increaseVolume(): void {
            Services.Volume.increaseVolume();
        }
        function decreaseVolume(): void {
            Services.Volume.decreaseVolume();
        }
        function toggleMute(): void {
            Services.Volume.toggleMute();
        }
        function increaseMediaVolume(): void {
            Services.Media.increaseVolume();
        }
        function decreaseMediaVolume(): void {
            Services.Media.decreaseVolume();
        }
        function mediaPlayPause(): void {
            Services.Media.togglePlayPause();
        }
        function mediaNext(): void {
            Services.Media.next();
        }
        function mediaPrevious(): void {
            Services.Media.previous();
        }
    }

    Bar {}
    KeybindCheatsheet { id: keybindCheatsheet }
    ScreenshotSelector { id: screenshotSelector }
    NotificationPopups {}
    SystemOSD {}
    LazyLoader {
        activeAsync: Services.WindowControl.logoutVisible

        WLogout {
            LogoutButton {
                command: "loginctl lock-session"
                keybind: Qt.Key_L
                text: "Lock"
                icon: "lock"
            }

            LogoutButton {
                command: "hyprshutdown --post-cmd 'uwsm stop'"
                keybind: Qt.Key_E
                text: "Logout"
                icon: "logout"
                danger: true
            }

            LogoutButton {
                command: "systemctl suspend"
                keybind: Qt.Key_U
                text: "Suspend"
                icon: "bedtime"
            }

            LogoutButton {
                command: "systemctl hibernate"
                keybind: Qt.Key_H
                text: "Hibernate"
                icon: "mode_standby"
            }

            LogoutButton {
                command: "hyprshutdown -t 'Shutting down...' --post-cmd 'shutdown -P 0'"
                keybind: Qt.Key_S
                text: "Shutdown"
                icon: "power_settings_new"
                danger: true
            }

            LogoutButton {
                command: "hyprshutdown -t 'Restarting...' --post-cmd 'reboot'"
                keybind: Qt.Key_R
                text: "Reboot"
                icon: "restart_alt"
                danger: true
            }
        }
    }
}
