#!/usr/bin/env python3
"""Turns Matugen's light scheme into an e-ink/paper look.

Reads the JSON from `matugen ... --dry-run -j hex`, replaces the surface/text
roles with a warm, dimmed paper-and-ink ladder and mutes the accent colors,
then writes JSON that `matugen json` renders into every template.

Usage: paper_light.py <in.json> <out.json>
"""
import colorsys
import json
import sys

# Paper and ink. Lightest surface sits well below pure white, like an e-reader.
PAPER = {
    "surface_container_lowest": "#efebe3",
    "surface_bright": "#ebe7de",
    "surface": "#e8e4da",
    "background": "#e8e4da",
    "surface_container_low": "#e2ded4",
    "surface_container": "#dcd8cd",
    "surface_container_high": "#d6d2c7",
    "surface_container_highest": "#d0ccc1",
    "surface_dim": "#cbc7bc",
    "surface_variant": "#d8d4c9",
    "on_surface": "#2b2924",
    "on_background": "#2b2924",
    "on_surface_variant": "#4d4a43",
    "outline": "#7b776e",
    "outline_variant": "#bdb8ad",
    "inverse_surface": "#34322d",
    "inverse_on_surface": "#ece8df",
    # Text on solid accent buttons: paper instead of pure white.
    "on_primary": "#efebe3",
    "on_secondary": "#efebe3",
    "on_tertiary": "#efebe3",
    "on_error": "#efebe3",
    "on_green": "#efebe3",
    "on_yellow": "#efebe3",
    "on_blue": "#efebe3",
    "on_cyan": "#efebe3",
    "on_magenta": "#efebe3",
}

# Accent roles keep the wallpaper's hue but lose most of their saturation.
ACCENT_PREFIXES = ("primary", "secondary", "tertiary", "on_primary",
                   "on_secondary", "on_tertiary", "inverse_primary",
                   "surface_tint")
SATURATION = 0.45  # fraction of the original saturation kept
# Light accent fills (containers, fixed) are capped near the paper's lightness so they
# read as ink-tinted paper instead of glowing brighter than the background.
FILL_MAX_LIGHTNESS = 0.80
FILL_SATURATION = 0.30


def is_fill(name: str) -> bool:
    return not name.startswith("on_") and name.endswith(("_container", "_fixed", "_fixed_dim"))


def mute(hex_color: str, max_lightness: float = 1.0, saturation: float = SATURATION) -> str:
    r, g, b = (int(hex_color[i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    r, g, b = colorsys.hls_to_rgb(h, min(l, max_lightness), s * saturation)
    return "#{:02x}{:02x}{:02x}".format(*(round(c * 255) for c in (r, g, b)))


def set_color(entry: dict, value: str) -> None:
    for variant in ("light", "default"):
        if variant in entry:
            entry[variant]["color"] = value


def main() -> None:
    src, dst = sys.argv[1], sys.argv[2]
    with open(src) as f:
        data = json.load(f)

    colors = data["colors"]
    for name, entry in colors.items():
        if name in PAPER:
            set_color(entry, PAPER[name])
        elif name.startswith(ACCENT_PREFIXES):
            original = entry.get("light", entry["default"])["color"]
            if is_fill(name):
                set_color(entry, mute(original, FILL_MAX_LIGHTNESS, FILL_SATURATION))
            else:
                set_color(entry, mute(original))

    with open(dst, "w") as f:
        json.dump(data, f)


if __name__ == "__main__":
    main()
