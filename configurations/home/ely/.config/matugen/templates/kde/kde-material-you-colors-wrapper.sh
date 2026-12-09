#!/usr/bin/env bash

XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

COLOR_FILE="$XDG_STATE_HOME/quickshell/generated/color.txt"
if [[ ! -r "$COLOR_FILE" ]]; then
  echo "Color file not found: $COLOR_FILE" >&2
  exit 1
fi
color=$(tr -d '\r\n' <"$COLOR_FILE")
if [[ -z "$color" ]]; then
  echo "Color file is empty: $COLOR_FILE" >&2
  exit 1
fi

# QS_COLOR_MODE (set by apply_colors.sh) wins over the gsettings preference.
if [[ -n "${QS_COLOR_MODE:-}" ]]; then
  current_mode="prefer-${QS_COLOR_MODE}"
else
  current_mode=$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | tr -d "'")
fi
if [[ "$current_mode" == "prefer-dark" ]]; then
  mode_flag="-d"
else
  mode_flag="-l"
fi

scheme_variant_str=""
while [[ $# -gt 0 ]]; do
  case "$1" in
  --scheme-variant)
    if [[ $# -lt 2 ]]; then
      echo "Missing value for --scheme-variant" >&2
      exit 1
    fi
    scheme_variant_str="$2"
    shift 2
    ;;
  *)
    shift
    ;;
  esac
done

# Se a variante já for um número (0-8), usamos ela direto
if [[ "$scheme_variant_str" =~ ^[0-8]$ ]]; then
  sv_num="$scheme_variant_str"
else
  # Caso contrário, mapeamos o nome para o número
  case "$scheme_variant_str" in
  scheme-content) sv_num=0 ;;
  scheme-expressive) sv_num=1 ;;
  scheme-fidelity) sv_num=2 ;;
  scheme-monochrome) sv_num=3 ;;
  scheme-neutral) sv_num=4 ;;
  scheme-tonal-spot) sv_num=5 ;;
  scheme-vibrant) sv_num=6 ;;
  scheme-rainbow) sv_num=7 ;;
  scheme-fruit-salad) sv_num=8 ;;
  ""|scheme-smart) sv_num=5 ;;
  *)
    echo "Unknown scheme variant: $scheme_variant_str" >&2
    exit 1
    ;;
  esac
fi

LOG="$XDG_STATE_HOME/kde-material-you-colors.log"
setsid -f kde-material-you-colors "$mode_flag" --color "$color" -sv "$sv_num" >"$LOG" 2>&1 </dev/null
