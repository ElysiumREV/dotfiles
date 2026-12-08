#!/usr/bin/env bash
# Reloads the Hyprland config when the power profile changes, so
# modules/power.lua can switch the visuals: "performance" has everything,
# balanced drops blur/shadows/transparency, power-saver also drops animations.
# Also makes apps with their own translucency opaque outside "performance",
# since without blur a see-through background is hard to read.
# Exits right away on machines without a battery (desktop).

ls /sys/class/power_supply/BAT* >/dev/null 2>&1 || exit 0

epp=/sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference
[[ -r $epp ]] || exit 0

# Same mapping as modules/power.lua
state() {
  case $(<"$epp") in
    power) echo saver ;;
    balance*) echo balanced ;;
    *) echo full ;;
  esac
}

last=$(state)

gdbus monitor --system --dest org.freedesktop.UPower.PowerProfiles | while read -r _; do
  # coalesce bursts of signals and give ppd time to write EPP
  while read -r -t 1 _; do :; done
  now=$(state)
  if [[ $now != "$last" ]]; then
    last=$now
    hyprctl reload config-only >/dev/null
  fi
done
