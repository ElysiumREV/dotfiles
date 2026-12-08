#!/bin/sh

# GTK applications load their CSS when they start. Updating the preference
# makes newly started GTK/libadwaita applications use the selected variant.
mode="${1:-dark}"
case "$mode" in
    light|dark) ;;
    *) mode=dark ;;
esac

if command -v gsettings >/dev/null 2>&1; then
    # GTK3 (adw-gtk3) and GTK4/libadwaita share this preference. Clearing
    # first also forces already-running GTK3 settings daemons to notice it.
    gsettings set org.gnome.desktop.interface gtk-theme "" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme "adw-gtk3-${mode}" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface color-scheme "prefer-${mode}" 2>/dev/null || true
fi

gtk3_ini="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/settings.ini"
if [ -f "$gtk3_ini" ]; then
    prefer_dark=1
    [ "$mode" = "light" ] && prefer_dark=0
    sed -i \
        -e "s|^gtk-theme-name=adw-gtk3-.*|gtk-theme-name=adw-gtk3-${mode}|" \
        -e "s|^gtk-application-prefer-dark-theme=.*|gtk-application-prefer-dark-theme=${prefer_dark}|" \
        "$gtk3_ini"
fi
