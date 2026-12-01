#!/usr/bin/env bash
# Applies a visual style (geometry, effects, fonts) outside Quickshell.
# The palette is not touched: it always comes from Matugen (apply_colors.sh).
# Called by services/StyleControl.qml when theme.style changes.
#
# Every integration is optional; a missing preset just keeps that program on
# its Material defaults and logs a warning.
#
# Usage: apply_style.sh <style-id>
set -u

XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE_FILE="$XDG_STATE_HOME/quickshell/style"
KITTY_DIR="$XDG_CONFIG_HOME/kitty"
VENCORD_DIR="$XDG_CONFIG_HOME/Vencord"
HYPR_STYLES="$XDG_CONFIG_HOME/hypr/styles"
DEFAULT=material

log()  { echo "[Style] $*"; }
warn() { echo "[Warning] $*" >&2; }

STYLE="${1:-}"
# Plain ids only: the id becomes part of file names below
if [[ ! "$STYLE" =~ ^[A-Za-z0-9_-]+$ ]]; then
    warn "Invalid style id '$STYLE'; using $DEFAULT."
    STYLE=$DEFAULT
fi

log "Applying style '$STYLE'..."

# 1. Shared state, read by Hyprland (hypr/modules/style.lua)
mkdir -p "$(dirname "$STATE_FILE")"
printf '%s\n' "$STYLE" > "$STATE_FILE"

# 2. Kitty: point current-style.conf at the preset (relative, atomic swap)
if [ -d "$KITTY_DIR/styles" ]; then
    preset="$STYLE"
    if [ ! -f "$KITTY_DIR/styles/$preset.conf" ]; then
        warn "No Kitty preset for '$STYLE'; using $DEFAULT."
        preset=$DEFAULT
    fi
    ln -sfn "styles/$preset.conf" "$KITTY_DIR/current-style.conf"
    # SIGUSR1 makes every kitty instance reload its config
    pkill -USR1 -x kitty >/dev/null 2>&1 || true
fi

# 3. Vencord: themes/style.css points at styles/<id>.css. Vencord watches its
#    themes directory, so an open Discord restyles itself without a restart.
if [ -d "$VENCORD_DIR/styles" ] && [ -d "$VENCORD_DIR/themes" ]; then
    preset="$STYLE"
    if [ ! -f "$VENCORD_DIR/styles/$preset.css" ]; then
        warn "No Vencord preset for '$STYLE'; using $DEFAULT."
        preset=$DEFAULT
    fi
    ln -sfn "../styles/$preset.css" "$VENCORD_DIR/themes/style.css"
fi

# 4. Hyprland re-reads the state file on reload
if [ ! -f "$HYPR_STYLES/$STYLE.lua" ]; then
    warn "No Hyprland preset for '$STYLE'; Hyprland falls back to $DEFAULT."
fi
if command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload config-only >/dev/null 2>&1 || warn "Hyprland reload failed."
fi

log "Done."
exit 0
