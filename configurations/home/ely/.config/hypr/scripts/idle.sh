#!/usr/bin/env bash
# Helper for hypridle.conf so the laptop can use shorter timeouts on battery.
#
#   idle.sh <when> <action>
#     when:   battery  -> only runs on a laptop that is unplugged
#             default  -> runs on the desktop, or on the laptop while plugged in
#             always   -> no check (used by the resume actions)
#     action: dim | undim | kbd-off | kbd-on | lock | screen-off | screen-on | suspend
#
# dim/kbd-off write a state file, and undim/kbd-on only restore when it exists,
# so resuming never restores a stale brightness saved by an earlier cycle.

when=$1
action=$2
state=${XDG_RUNTIME_DIR:-/tmp}/hypridle

on_battery() {
  local ps has_battery=0
  for ps in /sys/class/power_supply/*; do
    [[ -r $ps/type ]] || continue
    case $(<"$ps/type") in
    Mains)
      [[ -r $ps/online && $(<"$ps/online") == 1 ]] && return 1
      ;;
    Battery)
      has_battery=1
      ;;
    esac
  done
  ((has_battery == 1))
}

kbd_backlight_dev() {
  local dev
  for dev in /sys/class/leds/*kbd_backlight*; do
    [[ -d $dev ]] && { basename "$dev"; return 0; }
  done
  return 1
}

case $when in
battery) on_battery || exit 0 ;;
default) on_battery && exit 0 ;;
always) ;;
*) echo "idle.sh: unknown condition '$when'" >&2; exit 2 ;;
esac

mkdir -p "$state"

case $action in
dim)
  [[ -e $state/dimmed ]] && exit 0
  brightnessctl -c backlight info >/dev/null 2>&1 || exit 0
  cur=$(brightnessctl -c backlight get 2>/dev/null || echo 0)
  max=$(brightnessctl -c backlight max 2>/dev/null || echo 0)
  # Only dim if current brightness is above 10% (never brighten on idle).
  if ((max > 0 && cur * 10 > max)); then
    brightnessctl -c backlight -s set 10% >/dev/null && touch "$state/dimmed"
  fi
  ;;
undim)
  [[ -e $state/dimmed ]] && brightnessctl -c backlight -r >/dev/null
  rm -f "$state/dimmed"
  ;;
kbd-off)
  [[ -e $state/kbd ]] && exit 0
  kbd_dev=$(kbd_backlight_dev) || exit 0
  brightnessctl -sd "$kbd_dev" set 0 >/dev/null && touch "$state/kbd"
  ;;
kbd-on)
  if [[ -e $state/kbd ]]; then
    kbd_dev=$(kbd_backlight_dev) && brightnessctl -rd "$kbd_dev" >/dev/null
  fi
  rm -f "$state/kbd"
  ;;
lock) pidof hyprlock >/dev/null || loginctl lock-session ;;
screen-off)
  [[ -e $state/dpms ]] && exit 0
  hyprctl dispatch 'hl.dsp.dpms({ action = "disable" })' >/dev/null && touch "$state/dpms"
  ;;
screen-on)
  [[ -e $state/dpms ]] && hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })' >/dev/null
  rm -f "$state/dpms"
  ;;
suspend) systemctl suspend ;;
*) echo "idle.sh: unknown action '$action'" >&2; exit 2 ;;
esac
