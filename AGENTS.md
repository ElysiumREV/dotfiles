# Dotfiles Agent Guidelines

This repository manages Arch Linux / CachyOS dotfiles for Hyprland, Quickshell, Matugen, Kitty, Zsh, Neovim, browsers, and system tweaks.

## Language & Style
- **Responses to the user:** Always reply in **Portuguese** (concise and direct).
- **Quickshell UI, logs, and code comments:** Keep in **English**.
- **Shell scripts (`install.sh`, `bootstrap.sh`, `packages.sh`, `system/*/apply.sh`):** Keep user-facing messages and comments in **Portuguese** (matching existing scripts); `backup.sh` uses English.
- **Canonical Quickshell journal:** [DIARIO_DO_QUICKSHELL.md](./DIARIO_DO_QUICKSHELL.md) (in Portuguese). Always read **Estado atual** and **Decisões e preferências persistentes** before major Quickshell work, and **update it** whenever a Quickshell feature, layout, or visual decision changes.

## Repository Layout
- `configurations/home/ely/` — Mirrors `$HOME` paths listed in `backup.conf`. Generated Matugen files in `backup.exclude` are restored from `HEAD` by `backup.sh` unless `--all` is passed.
- `install.sh` — Arch/CachyOS installer (`-f` full, `-d` deps, `-u` update configs, `-s` sync & upgrade with `aur-scan` gate, `system/common/apply.sh`, Flatpak, and `pacdiff -o`).
- `bootstrap.sh` — Curl-able entry point for fresh systems (`curl -fsSL https://raw.githubusercontent.com/ElysiumREV/dotfiles/main/bootstrap.sh | bash`).
- `packages.sh` — Categorized official (`PACMAN_PKGS`, `PACMAN_APPS`, `OPTIONAL_GAMING_PKGS`, GPU stacks) and minimal `AUR_PKGS` lists. Prefer official repos over AUR.
- `backup.sh` — Copies `backup.conf` entries from `$HOME` into `configurations/` with atomic swap, `--dry-run`, and `.gitignore` checks.
- `system/` — Root-owned `/etc` configs (`common/` browser policies, polkit, pacman hooks, on-demand services; `desktop/` and `laptop/` tweaks).

## Live Sync & Validation
- When editing files under `configurations/home/ely/.config/quickshell/`, copy modified files into `/home/ely/.config/quickshell/` (without overwriting live `settings.json` unless requested) and check `qs log -t 15` for QML errors (`Configuration Loaded`, no `TypeError`/`ReferenceError`/binding loops).
- Note: Creating a brand-new `.qml` type or `qmldir` entry may require restarting Quickshell if hot reload reports `is not a type`.
- Validate shell scripts with `bash -n` and `shellcheck -x` (matching `.github/workflows/lint.yml`), Python helpers with `python3 -m py_compile`, JSON policies with `jq empty`, and Hyprland Lua configs with `luac -p` (plus `hyprctl reload config-only` / `hyprctl configerrors` when syncing to `~/.config/hypr/`).
- Hyprland 0.57+ uses native Lua: `hyprctl dispatch` expects Lua expressions like `hl.dsp.focus({ workspace = N })`.

## Git Workflow
- **Always commit directly on `main`** (never create feature branches).
- **Never add `Co-Authored-By`** or AI attribution lines to commit messages.
- **Group commits into complete deliveries** (do not commit after every tiny tweak; only commit when a meaningful milestone is done or requested) to conserve `ggshield` hook quota.
- **Never run `git push` automatically** unless the user explicitly asks for it.
- Do not make unsolicited edits when the user asks exploratory, planning, or comparison questions—explain options first.
