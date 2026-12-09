#!/usr/bin/env bash
# Generates the Matugen palette from a wallpaper and propagates it to applications.
# Matugen's config.toml only generates files; all hooks live here.
# Only Matugen is required; every integration is optional and, if missing or
# failing, just logs a warning without interrupting the others.
set -u

# Paths
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
DEFAULT_WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
KDE_CONFIG="$XDG_CONFIG_HOME/kde-material-you-colors/config.conf"
KDE_WRAPPER="$XDG_CONFIG_HOME/matugen/templates/kde/kde-material-you-colors-wrapper.sh"
GTK_RELOAD="$XDG_CONFIG_HOME/matugen/post-hook-scripts/gtk-themes-reload.sh"
COLORS_JSON="$XDG_STATE_HOME/quickshell/generated/colors.json"
# Usage: apply_colors.sh <wallpaper> [dark|light] [scheme] [contrast] [source-prefer] [source-index] [light-style]
MODE="${2:-${QS_COLOR_MODE:-dark}}"
SCHEME_ARG="${3:-}"
CONTRAST_ARG="${4:-${QS_CONTRAST:-0}}"
PREFER_ARG="${5:-${QS_SOURCE_PREFER:-dominant}}"
SOURCE_INDEX_ARG="${6:-${QS_SOURCE_INDEX:--1}}"
LIGHT_STYLE="${7:-${QS_LIGHT_STYLE:-paper}}"

log()  { echo "[Colors] $*"; }
warn() { echo "[Warning] $*" >&2; }
fail() { echo "[Error] $*" >&2; exit 1; }

# Runs an optional command; failures become warnings and never abort the script.
optional() {
    local label="$1"
    shift
    "$@" >/dev/null 2>&1 || warn "$label failed or is unavailable."
}

case "$MODE" in
    dark|light) ;;
    *) warn "Unknown color mode '$MODE'; using dark."; MODE=dark ;;
esac

log "Starting color update ($MODE)..."

# 1. Symlink to the current wallpaper
WALLPAPER_PATH="${1:-}"
if [ -z "$WALLPAPER_PATH" ] || [ ! -f "$WALLPAPER_PATH" ]; then
    fail "No valid wallpaper path provided."
fi

WALLPAPER_LINK="$DEFAULT_WALLPAPER_DIR/.current-wallpaper.png"
# Resolve symlinks so passing the current-wallpaper link itself (mode switch) never makes it point at itself.
WALLPAPER_PATH="$(readlink -f -- "$WALLPAPER_PATH")"

log "Updating wallpaper symlink..."
if ! mkdir -p "$DEFAULT_WALLPAPER_DIR" || ! ln -sfn "$WALLPAPER_PATH" "$WALLPAPER_LINK"; then
    fail "Could not update the wallpaper symlink."
fi

# 2. Matugen palette (the only required step)
command -v matugen >/dev/null 2>&1 || fail "Matugen is not installed."

# Resolve the color scheme variant once so Matugen and KDE always stay in sync.
resolve_scheme_type() {
    local raw="${1:-}"
    case "$raw" in
        0|scheme-content)     echo "scheme-content" ;;
        1|scheme-expressive)  echo "scheme-expressive" ;;
        2|scheme-fidelity)    echo "scheme-fidelity" ;;
        3|scheme-monochrome)  echo "scheme-monochrome" ;;
        4|scheme-neutral)     echo "scheme-neutral" ;;
        5|scheme-tonal-spot)  echo "scheme-tonal-spot" ;;
        6|scheme-vibrant)     echo "scheme-vibrant" ;;
        7|scheme-rainbow)     echo "scheme-rainbow" ;;
        8|scheme-fruit-salad) echo "scheme-fruit-salad" ;;
        scheme-smart)         echo "scheme-smart" ;;
        "")                   echo "scheme-tonal-spot" ;;
        *)
            warn "Unknown scheme variant '$raw'; using scheme-tonal-spot."
            echo "scheme-tonal-spot"
            ;;
    esac
}

RAW_SCHEME="${SCHEME_ARG:-${QS_COLOR_SCHEME:-}}"
if [ -z "$RAW_SCHEME" ] && [ -f "$KDE_CONFIG" ]; then
    RAW_SCHEME=$(grep -E '^[[:space:]]*scheme_variant[[:space:]]*=' "$KDE_CONFIG" | head -n 1 | awk -F= '{print $2}' | xargs)
fi
SCHEME_TYPE="$(resolve_scheme_type "$RAW_SCHEME")"

if [[ "$CONTRAST_ARG" =~ ^-?(0(\.[0-9]+)?|1(\.0+)?)$ ]]; then
    CONTRAST="$CONTRAST_ARG"
else
    warn "Invalid contrast '$CONTRAST_ARG'; using 0."
    CONTRAST="0"
fi

case "$LIGHT_STYLE" in
    paper|material) ;;
    *) warn "Unknown light style '$LIGHT_STYLE'; using paper."; LIGHT_STYLE="paper" ;;
esac

if [[ "$SOURCE_INDEX_ARG" =~ ^[0-4]$ ]]; then
    SOURCE_ARGS=(--source-color-index "$SOURCE_INDEX_ARG")
else
    case "$PREFER_ARG" in
        saturation|lightness|darkness|less-saturation|value)
            SOURCE_ARGS=(--prefer "$PREFER_ARG")
            ;;
        dominant|"")
            SOURCE_ARGS=(--source-color-index 0)
            ;;
        *)
            warn "Unknown source preference '$PREFER_ARG'; using dominant."
            SOURCE_ARGS=(--source-color-index 0)
            ;;
    esac
fi

run_matugen_image() {
    if matugen image "$WALLPAPER_LINK" --mode "$MODE" --type "$SCHEME_TYPE" \
        --contrast "$CONTRAST" "${SOURCE_ARGS[@]}" "$@"; then
        return 0
    fi
    if [ "${SOURCE_ARGS[0]}" = "--source-color-index" ] && [ "${SOURCE_ARGS[1]}" != "0" ]; then
        warn "Source color index ${SOURCE_ARGS[1]} unavailable for this wallpaper; falling back to 0."
        matugen image "$WALLPAPER_LINK" --mode "$MODE" --type "$SCHEME_TYPE" \
            --contrast "$CONTRAST" --source-color-index 0 "$@"
        return $?
    fi
    return 1
}

log "Generating palette with Matugen ($MODE, $SCHEME_TYPE, contrast=$CONTRAST)..."
# Light mode defaults to a dimmed paper/e-ink look (lightStyle=material for stock Material You):
# dump the scheme, repaint it with paper_light.py, then render the templates from the edited JSON.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PAPER_SCRIPT="$SCRIPT_DIR/paper_light.py"
paper_light() {
    local raw edited ok=1
    raw="$(mktemp)" edited="$(mktemp)"
    run_matugen_image --dry-run -j hex >"$raw" 2>/dev/null \
        && python3 "$PAPER_SCRIPT" "$raw" "$edited" \
        && matugen json "$edited" --mode light \
        && ok=0
    rm -f "$raw" "$edited"
    return $ok
}
if [ "$MODE" = light ] && [ "$LIGHT_STYLE" = paper ] && [ -f "$PAPER_SCRIPT" ] \
    && command -v python3 >/dev/null 2>&1 && paper_light; then
    log "Applied paper light style."
else
    [ "$MODE" = light ] && [ "$LIGHT_STYLE" = paper ] && warn "Paper style failed; using stock light scheme."
    run_matugen_image || fail "Matugen failed to generate colors."
fi

# Forces Quickshell to reload the colors
[ -f "$COLORS_JSON" ] && touch "$COLORS_JSON"

# 3. Kitty theme
KITTY_THEME="$XDG_CONFIG_HOME/kitty/themes/Matugen.conf"
if [ -f "$KITTY_THEME" ]; then
    log "Syncing Kitty theme..."
    optional "Copying the Kitty theme" cp "$KITTY_THEME" "$XDG_CONFIG_HOME/kitty/current-theme.conf"
fi

# 4. GTK color-scheme preference. This must happen before the KDE wrapper, which
# reads it to pick the dark/light variant (running it after lags one switch behind).
if [ -f "$GTK_RELOAD" ]; then
    optional "GTK reload" sh "$GTK_RELOAD" "$MODE"
fi

# 5. KDE/Qt via kde-material-you-colors (optional)
if [ -f "$KDE_WRAPPER" ]; then
    log "Applying colors to KDE/Qt (variant: $SCHEME_TYPE)..."
    QS_COLOR_MODE="$MODE" bash "$KDE_WRAPPER" --scheme-variant "$SCHEME_TYPE" \
        || warn "KDE wrapper exited with an error."
else
    warn "kde-material-you-colors wrapper not found; skipping KDE/Qt."
fi

# 6. Reloading applications
log "Updating applications..."

# Hyprland reads ~/.config/hypr/modules/colors.lua on reload.
if command -v hyprctl >/dev/null 2>&1; then
    optional "Hyprland color reload" hyprctl reload config-only
fi

if [ -f "$KITTY_THEME" ] && command -v pkill >/dev/null 2>&1; then
    pkill -USR1 -x kitty >/dev/null 2>&1 || true
fi

# Neovim reloads its theme on SIGUSR1; -x avoids matching other processes.
if command -v pkill >/dev/null 2>&1; then
    pkill -SIGUSR1 -x nvim >/dev/null 2>&1 || true
fi

if command -v pywalfox >/dev/null 2>&1; then
    # Pywalfox keeps its own dark/light setting, so Firefox stays dark unless told otherwise.
    ( optional "Pywalfox mode" pywalfox "$MODE"; optional "Pywalfox update" pywalfox update ) &
fi

if command -v spotifast >/dev/null 2>&1; then
    optional "Spotifast theme reload" spotifast reload-themes &
fi

if command -v zapfast >/dev/null 2>&1; then
    optional "Zapfast theme reload" zapfast reload-themes &
fi

wait
log "Done."
exit 0
