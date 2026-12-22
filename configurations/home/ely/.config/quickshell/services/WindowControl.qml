pragma Singleton

import Quickshell
import Quickshell.Hyprland

Singleton {
    property bool launcherVisible: false
    property var launcherMonitor: null
    property bool logoutVisible: false
    // Monitor that shows the session card; the other monitors are only dimmed.
    property var logoutMonitor: null
    property bool wallpaperVisible: false
    property var wallpaperMonitor: null
    property bool wallhavenVisible: false
    property var wallhavenMonitor: null
    property bool clipboardVisible: false
    property var clipboardMonitor: null
    property bool browserChooserVisible: false
    property var browserChooserMonitor: null
    property string browserChooserUrl: ""
    property bool googleDriveVisible: false
    property var googleDriveMonitor: null
    property bool settingsVisible: false
    property var settingsMonitor: null
    property string settingsRequestedSection: ""
    property bool leftSidebarVisible: false
    property var leftSidebarMonitor: null

    signal overlaysClosed()

    function closeOverlays(keepNotificationCenter): void {
        launcherVisible = false;
        launcherMonitor = null;
        logoutVisible = false;
        logoutMonitor = null;
        wallpaperVisible = false;
        wallpaperMonitor = null;
        wallhavenVisible = false;
        wallhavenMonitor = null;
        clipboardVisible = false;
        clipboardMonitor = null;
        browserChooserVisible = false;
        browserChooserMonitor = null;
        googleDriveVisible = false;
        googleDriveMonitor = null;
        settingsVisible = false;
        settingsMonitor = null;
        leftSidebarVisible = false;
        leftSidebarMonitor = null;
        if (!keepNotificationCenter)
            Notifications.closeCenter();
        overlaysClosed();
    }

    function openLauncher(monitor): void {
        closeOverlays();
        launcherMonitor = monitor;
        launcherVisible = true;
    }

    function toggleLauncher(): void {
        if (launcherVisible) {
            closeOverlays();
        } else {
            openLauncher(Hyprland.focusedMonitor);
        }
    }

    function toggleLogout(): void {
        if (logoutVisible) {
            closeOverlays();
        } else {
            closeOverlays();
            logoutMonitor = Hyprland.focusedMonitor;
            logoutVisible = true;
        }
    }

    function openWallpaper(monitor): void {
        closeOverlays();
        wallpaperMonitor = monitor;
        wallpaperVisible = true;
    }

    function toggleWallpaper(): void {
        if (wallpaperVisible) {
            closeOverlays();
        } else {
            openWallpaper(Hyprland.focusedMonitor);
        }
    }

    function openWallhaven(monitor): void {
        closeOverlays();
        wallhavenMonitor = monitor;
        wallhavenVisible = true;
    }

    function toggleWallhaven(): void {
        if (wallhavenVisible) {
            closeOverlays();
        } else {
            openWallhaven(Hyprland.focusedMonitor);
        }
    }

    // url = "" opens a new browser window instead of a link.
    function openBrowserChooser(url): void {
        closeOverlays();
        browserChooserUrl = url ?? "";
        browserChooserMonitor = Hyprland.focusedMonitor;
        browserChooserVisible = true;
    }

    function toggleBrowserChooser(): void {
        if (browserChooserVisible)
            closeOverlays();
        else
            openBrowserChooser("");
    }

    // Google Drive account chooser (hypr/scripts/gdrive.sh).
    function toggleGoogleDrive(): void {
        if (googleDriveVisible) {
            closeOverlays();
        } else {
            closeOverlays();
            googleDriveMonitor = Hyprland.focusedMonitor;
            googleDriveVisible = true;
        }
    }

    function toggleClipboardHistory(monitor): void {
        if (clipboardVisible && clipboardMonitor === monitor) {
            closeOverlays();
            return;
        }
        closeOverlays();
        clipboardMonitor = monitor;
        clipboardVisible = true;
    }

    function openSettings(monitor, section): void {
        closeOverlays();
        settingsRequestedSection = section ? String(section) : "";
        settingsMonitor = monitor;
        settingsVisible = true;
    }

    function toggleSettings(): void {
        if (settingsVisible) {
            closeOverlays();
        } else {
            openSettings(Hyprland.focusedMonitor, "");
        }
    }

    function openLeftSidebar(monitor): void {
        closeOverlays();
        leftSidebarMonitor = monitor || Hyprland.focusedMonitor;
        leftSidebarVisible = true;
    }

    function toggleLeftSidebar(monitor): void {
        const target = monitor || Hyprland.focusedMonitor;
        if (leftSidebarVisible && leftSidebarMonitor === target) {
            closeOverlays();
        } else {
            openLeftSidebar(target);
        }
    }
}
