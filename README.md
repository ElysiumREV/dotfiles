# Elysium's dotfiles for Hyprland

### These dotfiles are specifically made for my use and i use github just for backup purpose, i don't guarantee they'll work for you out of the box and i don't intend to.

### Quick install

On a fresh Arch Linux / CachyOS install (installs `git` if missing, clones to `~/dotfiles`, and launches `install.sh`):

```bash
curl -fsSL https://raw.githubusercontent.com/ElysiumREV/dotfiles/main/bootstrap.sh | bash
```

Pass any `install.sh` flag through `bash -s --`:

```bash
# Full install directly (skipping the menu)
curl -fsSL https://raw.githubusercontent.com/ElysiumREV/dotfiles/main/bootstrap.sh | bash -s -- -f

# Pull configs, check missing packages, and upgrade pacman + AUR (aur-scan) + Flatpak
./install.sh -s
```

### Features
<ul>
<li> Hyprland – Wayland compositor (Lua config), per-monitor workspaces, hypridle, hyprlock and uwsm
<li> Quickshell – bar, launcher, notifications, quick-settings panel (Wi-Fi, Bluetooth, mixer, battery), multi-backend AI chat sidebar, clipboard history, screenshots, screen recording (gpu-screen-recorder), wallpaper picker and Wallhaven search
<li> Matugen – Material 3 colors generated from the wallpaper and applied to Quickshell, Hyprland, hyprlock, GTK/Qt, Kitty, Neovim, Zed, btop/bat (via ANSI) and more
<li> Kitty + Zsh – GPU terminal emulator with custom color schemes and a clean XDG Zsh setup (Starship, zoxide, fzf previews, eza, bat, delta)
<li> Neovim – Configured with lazy.nvim and plugins
<li> Media &amp; tools – Configured mpv (Vulkan/gpu-next), imv, btop, bat and Git with delta
</ul>

### How it works

- `bootstrap.sh` is a curl-able entry point for fresh Arch/CachyOS systems (installs `git` if missing, clones to `~/dotfiles`, and launches `install.sh`).
- `configurations/` mirrors the files listed in `backup.conf` (paths relative to `$HOME`). Run `./backup.sh` to copy the current system files into it; generated files (see `backup.exclude`) keep their last committed version unless you pass `--all`.
- `install.sh` handles full installs (`-f`), dependency installs (`-d`), config-only updates (`-u`), and full sync &amp; upgrade (`-s`: configs + missing packages + `pacman` + `aur-scan`-gated AUR + Flatpak + `.pacnew` check). Only Arch/CachyOS is supported.
- `system/` holds root-owned tweaks (`/etc` files): `system/common/apply.sh` plus `system/desktop/apply.sh` or `system/laptop/apply.sh` depending on the machine.
- Changing the wallpaper in Quickshell (`SUPER+W`) runs `~/.config/quickshell/scripts/apply_colors.sh`: Matugen only generates the color files, and that script reloads every application.
- The Quickshell UI, logs and code comments are in English. Its design notes live in `configurations/home/ely/.config/quickshell/DIARIO_DO_QUICKSHELL.md` (Portuguese).
- After changing the Quickshell config, check `qs log` for QML errors. `~/.config/quickshell/scripts/smoke-test.sh` does a full pass (opens every panel), but it takes over the desktop while it runs.

### License

#### Most part of the installer script was vibecoded so it's your responsibility to understand what it does and modify it as needed, as said before, i don't guarantee it'll work for you out of the box.

These dotfiles are free to use, modify, and share. Wallpapers may have different copyrights, i got all the wallpapers from wallhaven.cc — check before redistribution.

My dotfiles are heavily inspired and by some very cool shell setup i've seen like the [Caelestia Shell](https://github.com/caelestia-dots/shell) and [end-4](https://github.com/end-4/dots-hyprland), i find those two specially really beautiful and cool so i tried to make some features i've seen on them.
