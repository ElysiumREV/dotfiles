pragma Singleton

import QtQuick
import Quickshell

// Icon names across the shell are Material Symbols names. Styles with
// iconStyle "nerd" draw them with the equivalent Nerd Font glyph (Material
// Design Icons set, in the text font); names without an entry keep Material
// Symbols, so a missing mapping never shows a bare word.
// Codepoints from nerd-fonts glyphnames.json (v3.5.1, same as the installed fonts).
//
// Usage on an icon Text:
//   text: Config.Icons.glyph(name)
//   font.family: Config.Icons.familyFor(text)
Singleton {
    id: root

    readonly property string materialFamily: "Material Symbols Rounded"
    readonly property bool nerd: Theme.iconStyle === "nerd"

    // Material Symbols name -> Nerd Font codepoint
    readonly property var nerdCodes: ({
        "add": 0xF0415, // md-plus
        "add_to_drive": 0xF02B6, // md-google_drive
        "apps": 0xF003B, // md-apps
        "arrow_downward": 0xF0045, // md-arrow_down
        "arrow_forward": 0xF0054, // md-arrow_right
        "auto_awesome": 0xF0674, // md-creation
        "balance": 0xF05D1, // md-scale_balance
        "battery": 0xF0079, // md-battery
        "battery_alert": 0xF0083, // md-battery_alert
        "battery_android_full": 0xF0079, // md-battery
        "battery_charging_full": 0xF0084, // md-battery_charging
        "battery_full": 0xF0079, // md-battery
        "battery_saver": 0xF1211, // md-battery_heart_variant
        "bedtime": 0xF0594, // md-weather_night
        "bluetooth": 0xF00AF, // md-bluetooth
        "bluetooth_connected": 0xF00B1, // md-bluetooth_connect
        "bluetooth_disabled": 0xF00B2, // md-bluetooth_off
        "bluetooth_searching": 0xF00B0, // md-bluetooth_audio
        "bolt": 0xF140B, // md-lightning_bolt
        "brightness_6": 0xF00DF, // md-brightness_6
        "brightness_high": 0xF00E0, // md-brightness_7
        "brightness_low": 0xF00DE, // md-brightness_5
        "brightness_medium": 0xF00DF, // md-brightness_6
        "calculate": 0xF00EC, // md-calculator
        "center_focus_strong": 0xF02F1, // md-image_filter_center_focus
        "check": 0xF012C, // md-check
        "check_circle": 0xF05E0, // md-check_circle
        "chevron_left": 0xF0141, // md-chevron_left
        "chevron_right": 0xF0142, // md-chevron_right
        "circle": 0xF0765, // md-circle
        "close": 0xF0156, // md-close
        "close_fullscreen": 0xF004C, // md-arrow_collapse
        "cloud": 0xF015F, // md-cloud
        "coffee": 0xF0176, // md-coffee
        "computer": 0xF0322, // md-laptop
        "content_copy": 0xF018F, // md-content_copy
        "content_paste": 0xF0192, // md-content_paste
        "contrast": 0xF0197, // md-contrast_circle
        "create_new_folder": 0xF0257, // md-folder_plus
        "delete_outline": 0xF09E7, // md-delete_outline
        "delete_sweep": 0xF05E9, // md-delete_sweep
        "desktop_windows": 0xF0379, // md-monitor
        "developer_board": 0xF0697, // md-developer_board
        "dns": 0xF01D6, // md-dns
        "eject": 0xF01EA, // md-eject
        "energy_savings_leaf": 0xF032A, // md-leaf
        "expand_less": 0xF0143, // md-chevron_up
        "expand_more": 0xF0140, // md-chevron_down
        "favorite": 0xF02D1, // md-heart
        "favorite_outline": 0xF02D5, // md-heart_outline (Nerd only: Material uses the FILL axis)
        "fiber_manual_record": 0xF044A, // md-record
        "folder_open": 0xF0770, // md-folder_open
        "health_and_safety": 0xF0565, // md-shield_check
        "key": 0xF0306, // md-key
        "lan": 0xF0317, // md-lan
        "link": 0xF0337, // md-link
        "link_off": 0xF0338, // md-link_off
        "lock": 0xF033E, // md-lock
        "lock_open": 0xF033F, // md-lock_open
        "logout": 0xF0343, // md-logout
        "memory": 0xF035B, // md-memory
        "mic": 0xF036C, // md-microphone
        "mic_off": 0xF036D, // md-microphone_off
        "mode_standby": 0xF0904, // md-power_sleep
        "monitoring": 0xF012A, // md-chart_line
        "music_note": 0xF0387, // md-music_note
        "network_wifi_1_bar": 0xF091F, // md-wifi_strength_1
        "network_wifi_2_bar": 0xF0922, // md-wifi_strength_2
        "network_wifi_3_bar": 0xF0925, // md-wifi_strength_3
        "notifications": 0xF009A, // md-bell
        "notifications_active": 0xF009E, // md-bell_ring
        "notifications_off": 0xF009B, // md-bell_off
        "open_in_full": 0xF004D, // md-arrow_expand
        "open_in_new": 0xF03CC, // md-open_in_new
        "pause": 0xF03E4, // md-pause
        "person_add": 0xF0014, // md-account_plus
        // Used as the CPU icon in the bar (SystemStatus), so it maps to a chip, not a calendar
        "planner_review": 0xF0EE0, // md-cpu_64_bit
        "play_arrow": 0xF040A, // md-play
        "power_settings_new": 0xF0425, // md-power
        "public": 0xF059F, // md-web
        "push_pin": 0xF0403, // md-pin
        "refresh": 0xF0450, // md-refresh
        "region": 0xF0489, // md-selection
        "repeat": 0xF0456, // md-repeat
        "repeat_one": 0xF0458, // md-repeat_once
        "restart_alt": 0xF0709, // md-restart
        "schedule": 0xF0150, // md-clock_outline
        "search": 0xF0349, // md-magnify
        "send": 0xF048A, // md-send
        "settings": 0xF0493, // md-cog
        "shuffle": 0xF049F, // md-shuffle_variant
        "signal_wifi_0_bar": 0xF092F, // md-wifi_strength_outline
        "signal_wifi_4_bar": 0xF0928, // md-wifi_strength_4
        "skip_next": 0xF04AD, // md-skip_next
        "skip_previous": 0xF04AE, // md-skip_previous
        "smart_toy": 0xF06A9, // md-robot
        "speed": 0xF04C5, // md-speedometer
        "sports_esports": 0xF0297, // md-gamepad_variant
        "stop": 0xF04DB, // md-stop
        "stop_circle": 0xF0666, // md-stop_circle_outline
        "swap_horiz": 0xF04E1, // md-swap_horizontal
        "sync": 0xF04E6, // md-sync
        "terminal": 0xF018D, // md-console
        "timer": 0xF051B, // md-timer_outline
        "travel_explore": 0xF059F, // md-web
        "tune": 0xF062E, // md-tune
        "videocam": 0xF0567, // md-video
        "volume_down": 0xF0580, // md-volume_medium
        "volume_off": 0xF0581, // md-volume_off
        "volume_up": 0xF057E, // md-volume_high
        "wallpaper": 0xF0E09, // md-wallpaper
        "web_asset": 0xF08C6, // md-application
        "wifi": 0xF05A9, // md-wifi
        "wifi_off": 0xF05AA, // md-wifi_off
        "window": 0xF05AF, // md-window_maximize
    })

    // Glyph to draw for a Material Symbols name under the active style.
    // Untyped on purpose: a typed string parameter turns undefined into "undefined".
    function glyph(name) {
        const code = root.nerd ? root.nerdCodes[name] : undefined;
        return code !== undefined ? String.fromCodePoint(code) : (name ?? "");
    }

    // Variable axes for an icon Text: Material Symbols' FILL axis draws the
    // solid glyph for active/selected icons when the style asks for it (M3).
    // Fonts without the axis (Nerd glyphs) ignore it.
    function axes(active) {
        return { "FILL": active && Theme.iconFillActive && !root.nerd ? 1 : 0 };
    }

    // Filled Material Symbols glyphs have overlapping contours that the
    // distance-field renderer fills even-odd (holes); FreeType draws them right.
    function renderType(active) {
        return active && Theme.iconFillActive && !root.nerd ? Text.NativeRendering : Text.QtRendering;
    }

    // Font for a Text whose text came from glyph(): Nerd glyphs live in the
    // Private Use Area and are drawn with the style's text font.
    function familyFor(text) {
        const code = text && text.length <= 2 ? text.codePointAt(0) : 0;
        return code >= 0xE000 ? Theme.fontFamily : root.materialFamily;
    }
}
