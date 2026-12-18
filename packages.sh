# shellcheck shell=bash
# shellcheck disable=SC2034
# ============================================================
# Listas de pacotes do dotfiles installer (sourced por install.sh)
#
# Organizados por função:
#   PACMAN_PKGS          = o que as configs precisam para funcionar
#   PACMAN_APPS          = apps do dia a dia (instalação padrão)
#   OPTIONAL_GAMING_PKGS = grupo opcional (pergunta antes de instalar)
#   AMD_PKGS/INTEL_PKGS  = stacks gráficos conforme GPU detectada
#   AUR_PKGS             = pacotes do AUR (via paru)
# ============================================================

PKGS_BASE=(
  git
  openssh
  base-devel
  curl
  pciutils
  flatpak
  xdg-user-dirs
  gvfs
  gvfs-mtp
  gnome-keyring
  zsh
  zsh-autosuggestions
  zsh-syntax-highlighting
  zsh-completions
  zoxide
  fzf
  bat
  starship
  neovim
  vim
  kitty
  fastfetch
  btop
  eza
  zip
  unzip
  unrar
  7zip
  python
  python-pipx
  fuse3
  fuse2
  uwsm
)

# Sessão Hyprland e componentes chamados pelas configs
PKGS_SESSION=(
  hyprland
  quickshell
  hypridle
  hyprlock
  hyprsunset
  hyprpicker
  hyprpolkitagent
  hyprshutdown
  awww
  matugen
  udiskie
  brightnessctl
  grim
  imagemagick
  wl-clipboard
  cliphist
  hyprshot
  gpu-screen-recorder
  playerctl
  libnotify
)

# Serviços de sistema que o Quickshell consulta
PKGS_SYSTEM=(
  networkmanager
  wpa_supplicant
  network-manager-applet
  bluez
  bluez-utils
  blueman
  upower
  power-profiles-daemon
  pacman-contrib # checkupdates e paccache.timer (limpeza semanal do cache do pacman)
  udisks2
  ufw
  cups
  cups-pk-helper
  nss-mdns
  system-config-printer
  android-tools
  unixodbc
)

# Áudio. noise-suppression-for-voice fornece o librnnoise_ladspa.so
# exigido por pipewire.conf.d/99-input-denoising.conf
PKGS_AUDIO=(
  pipewire
  pipewire-pulse
  pipewire-alsa
  wireplumber
  rtkit
  gst-plugin-pipewire
  gst-plugins-base-libs
  pavucontrol
  noise-suppression-for-voice
)

# Portais, Wayland para Qt e tema. O hyprland-portals.conf usa
# hyprland + gtk (padrão) e kde (FileChooser), então os três
# portais precisam estar instalados.
PKGS_THEME=(
  xdg-desktop-portal-hyprland
  xdg-desktop-portal-gtk
  xdg-desktop-portal-kde
  qt5-wayland
  qt6-wayland
  qt5ct
  qt6ct
  kvantum
  kvantum-qt5
  adw-gtk-theme
  nwg-look
  papirus-icon-theme
  kconfig # kreadconfig6: Quickshell reads the icon theme from kdeglobals at startup
  dconf
  gsettings-desktop-schemas
)

PKGS_FONTS=(
  ttf-jetbrains-mono-nerd
  ttf-iosevkaterm-nerd # terminal style: Nerd Font icons take exactly one cell
  ttf-material-symbols-variable
  noto-fonts
  noto-fonts-emoji
  noto-fonts-cjk
  noto-fonts-extra
  ttf-liberation
)

# Dolphin e integração (thumbnails, arquivos compactados, etc.)
PKGS_FILES=(
  dolphin
  dolphin-plugins
  ark
  ffmpegthumbs
  ffmpegthumbnailer
  kdegraphics-thumbnailers
  kio-admin
  kde-cli-tools
  purpose
  kimageformats
  libappimage # thumbnails de AppImage no Dolphin (plugin do kio-extras)
  qt6-imageformats
  rclone # Google Drive: ~/.config/hypr/scripts/gdrive.sh (login na primeira vez)
  jq     # gdrive.sh
  psmisc # fuser, usado pelo gdrive.sh
)

# Ferramentas de desenvolvimento esperadas pelo Neovim (LazyVim, Telescope,
# Treesitter e Mason). git, curl, unzip e base-devel já vêm de PKGS_BASE.
PKGS_DEV=(
  ripgrep
  fd
  lazygit
  git-delta
  tree-sitter-cli
  nodejs
  npm
  shellcheck # lint dos scripts bash dos dotfiles
)

PACMAN_PKGS=(
  "${PKGS_BASE[@]}"
  "${PKGS_SESSION[@]}"
  "${PKGS_SYSTEM[@]}"
  "${PKGS_AUDIO[@]}"
  "${PKGS_THEME[@]}"
  "${PKGS_FONTS[@]}"
  "${PKGS_FILES[@]}"
  "${PKGS_DEV[@]}"
)

# Aplicativos do dia a dia (instalação padrão)
PACMAN_APPS=(
  firefox
  kate
  zed
  qbittorrent
  syncthing
  bitwarden
  partitionmanager
  discord
  telegram-desktop
  mpd
  mpv
  vlc
  imv
)

# Grupo opcional (pergunta antes de instalar)
OPTIONAL_GAMING_PKGS=(
  steam
  gamescope
  mangohud
  lib32-mangohud
  gamemode
  lib32-gamemode
  umu-launcher
  protontricks
  winetricks
  lutris
  goverlay
  ocl-icd
  lib32-ocl-icd
  vulkan-tools
  glfw
  openal
  libva
  giflib
  mpg123
  alsa-plugins
  lib32-alsa-plugins
  lib32-libva
  lib32-libjpeg-turbo
  lib32-gtk3
)

# Stacks gráficos (AMD / Intel)
AMD_PKGS=(
  mesa
  vulkan-radeon
)

INTEL_PKGS=(
  mesa
  vulkan-intel
)

# AUR
AUR_PKGS=(
  aur-scanner
  helium-browser-bin # work/study browser (Chrome policies kept in system/common/etc/chrome-policies)
  breeze-plus
  darkly-bin
  kde-material-you-colors
  otf-departure-mono # terminal style: pixel display font (clock, panel titles)
  spotifast-bin
  zapfast-bin
)
