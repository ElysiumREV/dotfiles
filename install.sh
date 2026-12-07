#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Dotfiles Installer
#
# Suportado:
#   - Arch Linux
#   - CachyOS (e outras distros baseadas em Arch)
#
# Usa:
#   - pacman
#   - paru/AUR
#   - multilib
# ============================================================

# ------------------------------------------------------------
# Cores
# ------------------------------------------------------------

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------

info() {
  echo -e "${CYAN}${BOLD}==> ${RESET}${BOLD}$*${RESET}"
}

success() {
  echo -e "${GREEN}${BOLD}  ✓ ${RESET}$*"
}

warn() {
  echo -e "${YELLOW}${BOLD}  ! ${RESET}$*"
}

die() {
  echo -e "${RED}${BOLD}  ✗ ERROR: ${RESET}$*"
  exit 1
}

# ------------------------------------------------------------
# Verificações básicas
# ------------------------------------------------------------

[[ $EUID -eq 0 ]] && die \
  "Não rode o script com sudo ou como root.
O script cuida dessa parte pedindo sudo quando necessário."

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

WARNINGS=()

HAS_GPU_AMD=0
HAS_GPU_NVIDIA=0
HAS_GPU_INTEL=0
PACMAN_DB_SYNCED=0

TEMP_PATHS=()
SUDO_KEEPALIVE_PID=""

cleanup_on_exit() {
  if [[ -n "$SUDO_KEEPALIVE_PID" ]]; then
    kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    wait "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
  fi

  local path
  for path in "${TEMP_PATHS[@]}"; do
    [[ -n "$path" ]] && rm -rf -- "$path"
  done
}

register_temp() {
  TEMP_PATHS+=("$1")
}

start_sudo_keepalive() {
  [[ -n "$SUDO_KEEPALIVE_PID" ]] && return 0

  info "Validando permissão sudo..."
  sudo -v

  (
    while kill -0 "$$" 2>/dev/null; do
      sleep 60
      sudo -n true 2>/dev/null || exit 0
    done
  ) &
  SUDO_KEEPALIVE_PID=$!
}

trap cleanup_on_exit EXIT

# ------------------------------------------------------------
# Verificação da distribuição
# ------------------------------------------------------------

check_distro() {
  if [[ ! -f /etc/os-release ]]; then
    die "Não foi possível identificar a distribuição."
  fi

  . /etc/os-release

  case "$ID" in
  arch | cachyos) ;;
  *)
    if [[ "${ID_LIKE:-}" != *arch* ]]; then
      die "Distribuição não suportada: ${PRETTY_NAME:-$ID}"
    fi
    ;;
  esac

  echo
  success "Arch-based detectado: ${PRETTY_NAME:-$ID}"
  echo
}

# ============================================================
# PACOTES (pacman)
#
# Organizados por função. PACMAN_PKGS = o que as configs
# precisam para funcionar. PACMAN_APPS = apps do dia a dia
# que entram na instalação padrão.
# ============================================================

PKGS_BASE=(
  git
  base-devel
  curl
  pciutils
  flatpak
  xdg-user-dirs
  gvfs
  gvfs-mtp
  gnome-keyring
  fish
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

OPTIONAL_SELECTED_PKGS=()

# ------------------------------------------------------------
# Stacks gráficos (AMD / Intel)
# ------------------------------------------------------------

AMD_PKGS=(
  mesa
  vulkan-radeon
)

INTEL_PKGS=(
  mesa
  vulkan-intel
)

# ------------------------------------------------------------
# AUR
# ------------------------------------------------------------

AUR_PKGS=(
  aur-scanner
  google-chrome # work/study browser; policies in system/common/etc/chrome-policies
  breeze-plus
  darkly-bin
  kde-material-you-colors
  otf-departure-mono # terminal style: pixel display font (clock, panel titles)
  spotifast-bin
  zapfast-bin
)

# ============================================================
# MULTILIB
# ============================================================

enable_multilib() {
  if grep -Eq '^[[:space:]]*\[multilib\][[:space:]]*$' /etc/pacman.conf; then
    success "Multilib já está habilitado."
    return 0
  fi

  info "Habilitando o repositório multilib..."

  if ! grep -Eq '^[[:space:]]*#\[multilib\][[:space:]]*$' /etc/pacman.conf; then
    die "A seção [multilib] não foi encontrada em /etc/pacman.conf."
  fi

  # Descomenta apenas #[multilib] e a linha #Include imediatamente seguinte,
  # sem tocar em #[core-testing], #[extra-testing] ou #[multilib-testing].
  sudo sed -i -E \
    '/^[[:space:]]*#\[multilib\][[:space:]]*$/ { s/^[[:space:]]*#//; n; s/^[[:space:]]*#(Include[[:space:]]*=)/\1/; }' \
    /etc/pacman.conf

  success "Multilib habilitado."
}

# ============================================================
# PACMAN
# ============================================================

validate_pacman_packages() {
  local packages=("$@")

  [[ ${#packages[@]} -eq 0 ]] && return 0

  local err_out
  if err_out=$(LC_ALL=C pacman -Si "${packages[@]}" 2>&1 >/dev/null); then
    success "Todos os pacotes Arch foram encontrados."
    return 0
  fi

  local missing=() pkg
  mapfile -t missing < <(
    sed -nE "s/^error: package '([^']+)' was not found$/\1/p" <<<"$err_out"
  )

  echo
  warn "Pacotes não encontrados nos repositórios habilitados:"

  if [[ ${#missing[@]} -gt 0 ]]; then
    for pkg in "${missing[@]}"; do
      echo -e "  ${RED}•${RESET} $pkg"
    done
  else
    echo "$err_out"
  fi

  echo
  die "Existem pacotes Arch indisponíveis."
}

install_paru() {
  if command -v paru &>/dev/null; then
    success "paru já está instalado."
    return 0
  fi

  # No CachyOS (e alguns repositórios custom), paru já existe direto no pacman.
  if pacman -Si paru &>/dev/null; then
    info "Instalando paru pelo repositório..."
    sudo pacman -S --noconfirm --needed paru
    success "paru instalado."
    return 0
  fi

  info "Instalando paru (paru-bin do AUR)..."

  local tmp
  tmp=$(mktemp -d)
  register_temp "$tmp"

  if git clone https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin" \
    && (cd "$tmp/paru-bin" && makepkg -si --noconfirm); then
    rm -rf "$tmp"
    success "paru-bin instalado."
    return 0
  fi

  warn "paru-bin falhou; tentando compilar paru a partir do código-fonte..."
  git clone https://aur.archlinux.org/paru.git "$tmp/paru"

  (
    cd "$tmp/paru"
    makepkg -si --noconfirm
  )

  rm -rf "$tmp"

  success "paru instalado."
}

sync_system_once() {
  info "Atualizando o sistema e sincronizando os repositórios uma vez..."
  sudo pacman -Syu --noconfirm
  PACMAN_DB_SYNCED=1
}

install_arch_system_packages() {
  if [[ "$PACMAN_DB_SYNCED" != "1" ]]; then
    die "As bases do Pacman ainda não foram sincronizadas com atualização completa."
  fi

  local all_pkgs=("${PACMAN_PKGS[@]}" "${PACMAN_APPS[@]}")

  validate_pacman_packages "${all_pkgs[@]}"

  info "Instalando pacotes Arch..."

  sudo pacman -S --noconfirm --needed "${all_pkgs[@]}"

  success "Pacotes Arch instalados."
}

install_optional_group() {
  local group_name="$1"
  local group_variable="$2"
  local -n group_packages="$group_variable"
  local missing=() response

  [[ ${#group_packages[@]} -eq 0 ]] && return 0

  mapfile -t missing < <(pacman -T "${group_packages[@]}" || true)

  if [[ ${#missing[@]} -eq 0 ]]; then
    success "${group_name} já está instalado."
    return 0
  fi

  echo
  echo -e "${YELLOW}${BOLD}${group_name} (faltando ${#missing[@]}):${RESET}"
  printf '  %s\n' "${missing[@]}"
  read -rp "Instalar este grupo? [y/N] " response

  if [[ "${response,,}" == "y" ]]; then
    OPTIONAL_SELECTED_PKGS+=("${missing[@]}")
  else
    info "Grupo opcional ignorado: ${group_name}."
  fi
}

install_optional_arch_packages() {
  install_optional_group "Jogos (Steam, Proton, ferramentas)" OPTIONAL_GAMING_PKGS

  if [[ ${#OPTIONAL_SELECTED_PKGS[@]} -eq 0 ]]; then
    return
  fi

  validate_pacman_packages "${OPTIONAL_SELECTED_PKGS[@]}"
  sudo pacman -S --noconfirm --needed "${OPTIONAL_SELECTED_PKGS[@]}"
  success "Grupos opcionais instalados."
}

# ============================================================
# FLATPAK E SERVIÇOS
# ============================================================

configure_flatpak() {
  info "Configurando Flathub para o usuário atual..."
  flatpak remote-add --if-not-exists --user flathub \
    https://flathub.org/repo/flathub.flatpakrepo
  success "Flatpak pronto para instalar aplicativos do Flathub."
}

ensure_system_service() {
  local unit="$1"

  if systemctl is-enabled --quiet "$unit" && systemctl is-active --quiet "$unit"; then
    success "$unit já está habilitado e ativo."
    return 0
  fi

  info "Ativando serviço essencial: $unit..."
  if sudo systemctl enable --now "$unit"; then
    success "$unit habilitado e ativo."
  else
    WARNINGS+=("Não foi possível habilitar/iniciar $unit.")
    warn "Não foi possível habilitar/iniciar $unit; confira manualmente."
  fi
}

ensure_user_service() {
  local unit="$1"

  if systemctl --user is-enabled --quiet "$unit" && systemctl --user is-active --quiet "$unit"; then
    success "Serviço de usuário $unit já está habilitado e ativo."
    return 0
  fi

  info "Ativando serviço de usuário: $unit..."
  if systemctl --user enable --now "$unit"; then
    success "$unit habilitado e ativo para o usuário."
  else
    WARNINGS+=("Não foi possível habilitar/iniciar o serviço de usuário $unit.")
    warn "Não foi possível habilitar/iniciar $unit; confira manualmente."
  fi
}

ensure_essential_services() {
  ensure_system_service NetworkManager.service
  ensure_system_service bluetooth.service
  ensure_system_service upower.service
  ensure_system_service cups.socket

  ensure_user_service pipewire.socket
  ensure_user_service pipewire-pulse.socket
  ensure_user_service wireplumber.service

  # Agente de polkit: janela de senha quando um app pede permissão de admin
  # (Partition Manager, kio-admin no Dolphin...). Só habilita, sem --now:
  # ele precisa da sessão gráfica e sobe com o graphical-session.target.
  if systemctl --user is-enabled --quiet hyprpolkitagent.service; then
    success "hyprpolkitagent já está habilitado."
  elif systemctl --user enable hyprpolkitagent.service; then
    success "hyprpolkitagent habilitado (sobe no próximo login)."
  else
    WARNINGS+=("Não foi possível habilitar o hyprpolkitagent. Rode: systemctl --user enable hyprpolkitagent.service")
    warn "Não foi possível habilitar o hyprpolkitagent; confira manualmente."
  fi

  # ufw é instalado mas não é ativado automaticamente
  # (mexe no firewall). Para ativar: sudo systemctl enable --now ufw && sudo ufw enable
}

# Ajustes de sistema (system/):
#   common  -> sempre: serviços sob demanda (CUPS/Avahi/VPNs)
#   laptop  -> com bateria: runtime PM, sysctl, ações do ppd
#   desktop -> sem bateria: sched-ext, ananicy-cpp, gamemode, sysctl
run_system_tweaks() {
  local name="$1" label="$2"

  info "Aplicando ajustes de $label..."
  if "$DOTFILES_DIR/system/$name/apply.sh"; then
    success "Ajustes de $label aplicados."
  else
    WARNINGS+=("Falha ao aplicar system/$name/apply.sh.")
    warn "Falha ao aplicar os ajustes de $label; rode system/$name/apply.sh manualmente."
  fi
}

setup_system_tweaks() {
  run_system_tweaks common "serviços sob demanda"
  if ls /sys/class/power_supply/BAT* >/dev/null 2>&1; then
    run_system_tweaks laptop "bateria (notebook)"
  else
    run_system_tweaks desktop "desempenho (desktop)"
  fi
}

# ============================================================
# AUR
# ============================================================

install_extra_packages() {
  if [[ ${#AUR_PKGS[@]} -eq 0 ]]; then
    return
  fi

  local missing_aur=() pkg
  mapfile -t missing_aur < <(pacman -T "${AUR_PKGS[@]}" || true)

  if [[ ${#missing_aur[@]} -eq 0 ]]; then
    success "Todos os pacotes AUR já estão instalados."
    return 0
  fi

  echo
  echo -e "${YELLOW}${BOLD}Pacotes AUR pendentes (${#missing_aur[@]}):${RESET}"

  for pkg in "${missing_aur[@]}"; do
    echo -e "  ${CYAN}•${RESET} $pkg"
  done

  echo
  echo -e "${BOLD}Deseja instalar os pacotes AUR agora? [y/N]${RESET}"
  read -r response

  if [[ "${response,,}" != "y" ]]; then
    WARNINGS+=(
      "Pacotes AUR não instalados. Rode manualmente: paru -S ${missing_aur[*]}"
    )

    warn "Pacotes AUR ignorados."
    return
  fi

  install_paru
  info "Instalando pacotes AUR..."

  if ! paru -S --needed "${missing_aur[@]}"; then
    WARNINGS+=(
      "Falha ao instalar um ou mais pacotes AUR. Rode manualmente: paru -S ${missing_aur[*]}"
    )

    warn "Falha na instalação de pacotes AUR."
    return
  fi

  success "Pacotes AUR instalados."
}

# ============================================================
# PYWALFOX (tema do Firefox via matugen)
#
# Instalação recomendada pelo projeto: pipx + `pywalfox install`.
# O add-on do Firefox precisa ser instalado manualmente.
# ============================================================

install_pywalfox() {
  local pywalfox_bin="$HOME/.local/bin/pywalfox"
  local manifest="$HOME/.mozilla/native-messaging-hosts/pywalfox.json"
  local newly_installed=0

  if ! command -v pipx &>/dev/null; then
    warn "pipx não encontrado; Pywalfox ignorado."
    WARNINGS+=("Pywalfox não instalado (pipx ausente). Rode: pipx install pywalfox && pywalfox install")
    return 0
  fi

  if awk '$1 == "pywalfox" { found = 1 } END { exit !found }' < <(pipx list --short 2>/dev/null || true); then
    if [[ -x "$pywalfox_bin" \
      && "$(readlink -f /usr/local/bin/pywalfox 2>/dev/null || true)" == "$(readlink -f "$pywalfox_bin")" \
      && -f "$manifest" ]]; then
      success "Pywalfox já está instalado e registrado."
      return 0
    fi
    success "Pywalfox já está instalado; conferindo registro do host nativo..."
  else
    info "Instalando Pywalfox com pipx..."
    if ! pipx install pywalfox; then
      warn "Falha ao instalar o Pywalfox com pipx."
      WARNINGS+=("Falha ao instalar o Pywalfox. Rode: pipx install pywalfox && pywalfox install")
      return 0
    fi
    newly_installed=1
  fi

  if [[ ! -x "$pywalfox_bin" ]]; then
    warn "$pywalfox_bin não encontrado após a instalação."
    WARNINGS+=("Pywalfox: executável não encontrado em $pywalfox_bin.")
    return 0
  fi

  # O Firefox chama o host nativo como `pywalfox`, pelo PATH. A sessão do
  # Hyprland normalmente não inclui ~/.local/bin, então expomos o comando
  # em /usr/local/bin (que está sempre no PATH).
  if [[ "$(readlink -f /usr/local/bin/pywalfox 2>/dev/null || true)" != "$(readlink -f "$pywalfox_bin")" ]]; then
    if ! sudo ln -sf "$pywalfox_bin" /usr/local/bin/pywalfox; then
      WARNINGS+=("Não foi possível criar /usr/local/bin/pywalfox; o Firefox pode não achar o host nativo.")
    fi
  fi

  if "$pywalfox_bin" install; then
    success "Host nativo do Pywalfox registrado."
  else
    warn "Falha ao registrar o host nativo do Pywalfox."
    WARNINGS+=("Pywalfox: rode manualmente: pywalfox install")
  fi

  if ((newly_installed == 1)); then
    WARNINGS+=("Pywalfox: instale o add-on no Firefox (https://addons.mozilla.org/firefox/addon/pywalfox/) e reinicie o navegador.")
  fi
}

# ============================================================
# GPU
# ============================================================

detect_gpu() {
  info "Detectando GPU..."

  local gpu_info
  HAS_GPU_AMD=0
  HAS_GPU_NVIDIA=0
  HAS_GPU_INTEL=0

  if ! command -v lspci &>/dev/null; then
    warn "lspci não está disponível. Não foi possível detectar a GPU."
    return
  fi

  gpu_info=$(
    lspci |
      grep -Ei \
        'VGA compatible controller|3D controller|Display controller' ||
      true
  )

  if [[ -z "$gpu_info" ]]; then
    warn "Nenhuma GPU PCI foi detectada."
    return
  fi

  echo
  echo -e "${BOLD}GPUs detectadas:${RESET}"
  echo "$gpu_info"
  echo

  # Detecta cada fabricante independentemente para cobrir sistemas híbridos.
  # \b evita falsos positivos como "ATI" dentro de "Corporation".
  if grep -qiE '\b(AMD|ATI)\b' <<<"$gpu_info"; then
    HAS_GPU_AMD=1
    success "GPU AMD detectada."
  fi
  if grep -qiE '\bNVIDIA\b' <<<"$gpu_info"; then
    HAS_GPU_NVIDIA=1
    success "GPU NVIDIA detectada."
  fi
  if grep -qiE '\bIntel\b' <<<"$gpu_info"; then
    HAS_GPU_INTEL=1
    success "GPU Intel detectada."
  fi

  if ((HAS_GPU_AMD == 0 && HAS_GPU_NVIDIA == 0 && HAS_GPU_INTEL == 0)); then
    warn "Fabricante da GPU não identificado."
  fi
}

# Acrescenta ao grupo de jogos as libs 32-bit das GPUs detectadas.
add_gpu_lib32_to_gaming() {
  if ((HAS_GPU_AMD == 1 || HAS_GPU_INTEL == 1)); then
    OPTIONAL_GAMING_PKGS+=(lib32-mesa)
  fi
  if ((HAS_GPU_AMD == 1)); then
    OPTIONAL_GAMING_PKGS+=(lib32-vulkan-radeon)
  fi
  if ((HAS_GPU_INTEL == 1)); then
    OPTIONAL_GAMING_PKGS+=(lib32-vulkan-intel)
  fi
  if ((HAS_GPU_NVIDIA == 1)); then
    OPTIONAL_GAMING_PKGS+=(lib32-nvidia-utils)
  fi
}

install_gpu_drivers() {
  local gpu_pkgs=()

  if ((HAS_GPU_AMD == 1)); then
    gpu_pkgs+=("${AMD_PKGS[@]}")
  fi
  if ((HAS_GPU_INTEL == 1)); then
    gpu_pkgs+=("${INTEL_PKGS[@]}")
  fi

  if [[ ${#gpu_pkgs[@]} -gt 0 ]]; then
    info "Instalando stack gráfico (Mesa/Vulkan)..."
    sudo pacman -S --noconfirm --needed "${gpu_pkgs[@]}"
    success "Stack gráfico instalado."
  fi

  if ((HAS_GPU_NVIDIA == 1)); then
    warn "GPU NVIDIA detectada: drivers NVIDIA não são instalados automaticamente."
    warn "Configure o driver NVIDIA conforme sua necessidade."
    WARNINGS+=("GPU NVIDIA: instale e configure o driver manualmente.")
  fi

  if ((HAS_GPU_AMD == 0 && HAS_GPU_NVIDIA == 0 && HAS_GPU_INTEL == 0)); then
    warn "Não foi possível determinar a GPU."
    warn "Nenhum driver específico será instalado."
  fi
}

# ============================================================
# Ly (Display Manager)
# ============================================================

install_ly_if_needed() {
  local current_dm_service=""
  local other_dm=0

  if [[ -L /etc/systemd/system/display-manager.service ]]; then
    current_dm_service=$(
      basename \
        "$(readlink -f /etc/systemd/system/display-manager.service)" \
        .service
    )
    if [[ -n "$current_dm_service" && "$current_dm_service" != "ly" && "$current_dm_service" != ly@* ]]; then
      other_dm=1
    fi
  fi

  local getty_tty1_enabled=0
  if systemctl is-enabled --quiet getty@tty1.service 2>/dev/null; then
    getty_tty1_enabled=1
  fi

  if pacman -Qq ly &>/dev/null \
    && systemctl is-enabled --quiet ly@tty1.service 2>/dev/null \
    && ((other_dm == 0 && getty_tty1_enabled == 0)); then
    success "Ly já está instalado e habilitado (ly@tty1.service)."
    return 0
  fi

  # Instala o Ly antes de mexer no DM atual: se a instalação falhar,
  # o sistema continua com o login que já funcionava.
  if ! pacman -Qq ly &>/dev/null; then
    info "Instalando Ly..."
    # Tenta o repositório oficial primeiro; cai para o AUR se necessário.
    if ! sudo pacman -S --noconfirm --needed ly 2>/dev/null; then
      install_paru
      if ! paru -S --noconfirm --needed ly; then
        die "Falha ao instalar o Ly. Nenhuma alteração foi feita no display manager atual."
      fi
    fi
  fi

  # Só depois do Ly instalado desabilita o DM anterior.
  if ((other_dm == 1)); then
    info "Display manager atual detectado: $current_dm_service"
    warn "Desabilitando o display manager atual ($current_dm_service) para os próximos boots..."
    # Sem --now: o usuário pode estar nessa sessão.
    sudo systemctl disable "${current_dm_service}.service" || true
  fi

  # ly@tty1.service declara Conflicts=getty@tty1.service.
  # Desabilita só o tty1; os demais TTYs (tty2..tty6) continuam acessíveis.
  if ((getty_tty1_enabled == 1)); then
    info "Desabilitando getty@tty1.service (sem --now)..."
    sudo systemctl disable getty@tty1.service || true
  fi

  info "Habilitando Ly em tty1..."
  sudo systemctl enable ly@tty1.service

  if ((other_dm == 1)); then
    success "Ly habilitado em tty1 ($current_dm_service desabilitado; já pode desinstalá-lo)."
  else
    success "Ly habilitado em tty1."
  fi
}

# ============================================================
# DOTFILES
# ============================================================

MAX_DOTFILES_BACKUPS=5
BACKUP_RUN_DIR=""
BACKUP_RUN_COUNT=0

# Retorna 0 (verdadeiro) se origem e destino diferem (conteúdo, tipo ou alvo de symlink).
files_differ() {
  local src="$1"
  local dst="$2"

  if [[ -L "$src" || -L "$dst" ]]; then
    [[ -L "$src" && -L "$dst" ]] || return 0
    [[ "$(readlink "$src")" != "$(readlink "$dst")" ]]
    return $?
  fi

  [[ -f "$src" && -f "$dst" ]] || return 0

  ! cmp -s "$src" "$dst"
}

backup_dotfile_conflicts() {
  local source_root="$1"
  local target_root="$2"
  local source_file relative destination backup_rel backup_base
  local group_count=0

  [[ -d "$source_root" ]] || return 0

  while IFS= read -r -d '' source_file; do
    relative="${source_file#"$source_root"/}"
    destination="$target_root/$relative"

    if [[ -e "$destination" || -L "$destination" ]] && files_differ "$source_file" "$destination"; then
      if [[ -z "$BACKUP_RUN_DIR" ]]; then
        backup_base="$HOME/.local/share/dotfiles-backups"
        mkdir -p "$backup_base"
        BACKUP_RUN_DIR="$(mktemp -d "$backup_base/backup-$(date +%Y%m%d-%H%M%S)-XXXXXX")"
      fi

      if ((group_count == 0)); then
        info "Arquivos modificados em $target_root (salvando backup antes da cópia):"
      fi

      # Preserva o caminho relativo ao $HOME para todos os blocos caberem na mesma pasta.
      backup_rel="${destination#"$HOME"/}"
      echo "  $relative"
      mkdir -p "$BACKUP_RUN_DIR/$(dirname "$backup_rel")"
      cp -a "$destination" "$BACKUP_RUN_DIR/$backup_rel"
      group_count=$((group_count + 1))
      BACKUP_RUN_COUNT=$((BACKUP_RUN_COUNT + 1))
    fi
  done < <(find "$source_root" \( -type f -o -type l \) -print0)
}

# Mantém apenas os $MAX_DOTFILES_BACKUPS backups mais recentes em ~/.local/share/dotfiles-backups.
prune_old_backups() {
  local backup_base="$HOME/.local/share/dotfiles-backups"
  local backups=() dir removed=0

  [[ -d "$backup_base" ]] || return 0

  while IFS= read -r -d '' dir; do
    backups+=("$dir")
  done < <(find "$backup_base" -mindepth 1 -maxdepth 1 -type d -name 'backup-*' -print0 | LC_ALL=C sort -rz)

  if ((${#backups[@]} > MAX_DOTFILES_BACKUPS)); then
    local i
    for ((i = MAX_DOTFILES_BACKUPS; i < ${#backups[@]}; i++)); do
      rm -rf -- "${backups[i]}"
      removed=$((removed + 1))
    done
    info "Limpeza de backups: $removed backup(s) antigo(s) removido(s) (mantendo os $MAX_DOTFILES_BACKUPS mais recentes)."
  fi
}

# Substitui /home/ely pelo $HOME real nos arquivos copiados
# (quickshell/settings.json, gtk-3.0/bookmarks, atalhos .desktop, etc.).
fix_hardcoded_paths() {
  local source_dir="$1"
  local target_dir="$2"
  local file relative target
  local updated=0

  [[ "$HOME" == "/home/ely" ]] && return 0
  [[ -d "$source_dir" && -d "$target_dir" ]] || return 0

  while IFS= read -r -d '' file; do
    relative="${file#"$source_dir"/}"
    target="$target_dir/$relative"
    # Nunca roda sed -i em symlink (isso substituiria o link por arquivo comum).
    [[ -L "$target" || ! -f "$target" ]] && continue
    sed -i "s|/home/ely|$HOME|g" "$target"
    updated=$((updated + 1))
  done < <(grep -rlIZ '/home/ely' "$source_dir" 2>/dev/null || true)

  if ((updated > 0)); then
    success "Caminhos /home/ely ajustados para $HOME em $target_dir ($updated arquivo(s))."
  fi
}

copy_dotfiles() {
  info "Copiando dotfiles..."

  local DOTFILES_SOURCE="$DOTFILES_DIR/configurations/home/ely"
  BACKUP_RUN_DIR=""
  BACKUP_RUN_COUNT=0

  # .config
  if [[ -d "$DOTFILES_SOURCE/.config" ]]; then
    mkdir -p "$HOME/.config"

    # Guarda o settings.json local antes da cópia para preservar preferências
    # da máquina (dark/light, estilo material/terminal, barras, etc.).
    local local_qs_settings=""
    if [[ -f "$HOME/.config/quickshell/settings.json" ]]; then
      local_qs_settings=$(mktemp)
      register_temp "$local_qs_settings"
      cp "$HOME/.config/quickshell/settings.json" "$local_qs_settings"
    fi

    backup_dotfile_conflicts "$DOTFILES_SOURCE/.config" "$HOME/.config"

    cp -a --remove-destination "$DOTFILES_SOURCE/.config/." "$HOME/.config/"
    fix_hardcoded_paths "$DOTFILES_SOURCE/.config" "$HOME/.config"

    if [[ -n "$local_qs_settings" ]]; then
      local dst_qs_settings="$HOME/.config/quickshell/settings.json"
      if [[ -f "$dst_qs_settings" ]] && command -v jq >/dev/null 2>&1; then
        if jq -e 'type == "object"' "$local_qs_settings" >/dev/null 2>&1; then
          local merged_qs_settings
          merged_qs_settings=$(mktemp)
          register_temp "$merged_qs_settings"
          if jq --indent 4 -s '.[0] * .[1]' "$dst_qs_settings" "$local_qs_settings" >"$merged_qs_settings"; then
            mv "$merged_qs_settings" "$dst_qs_settings"
            success "Preferências locais do Quickshell preservadas (merge com padrões do repo)."
          else
            rm -f "$merged_qs_settings"
            cp "$local_qs_settings" "$dst_qs_settings"
            warn "Merge de settings.json falhou; versão local mantida."
          fi
        else
          warn "settings.json local inválido; usando o padrão do repositório (cópia salva no backup)."
        fi
      else
        cp "$local_qs_settings" "$dst_qs_settings"
        success "Preferências locais do Quickshell preservadas."
      fi
      rm -f "$local_qs_settings"
    fi

    success ".config copiado para $HOME."
  else
    warn ".config não encontrado em: $DOTFILES_SOURCE"
  fi

  # Temas de cursor (XCursor-Pro-Dark e a versão hyprcursor)
  if [[ -d "$DOTFILES_SOURCE/.local/share/icons" ]]; then
    mkdir -p "$HOME/.local/share/icons"
    backup_dotfile_conflicts "$DOTFILES_SOURCE/.local/share/icons" "$HOME/.local/share/icons"

    cp -a --remove-destination "$DOTFILES_SOURCE/.local/share/icons/." "$HOME/.local/share/icons/"

    success "Temas de cursor copiados."
  else
    warn "Temas de cursor não encontrados em: $DOTFILES_SOURCE/.local/share/icons"
  fi

  # Fontes que não vêm de pacote (ex.: OpenMono, baixada da release oficial
  # em github.com/anomalyco/openmono; só os estilos usados, para não inchar o repo)
  if [[ -d "$DOTFILES_SOURCE/.local/share/fonts" ]]; then
    mkdir -p "$HOME/.local/share/fonts"
    backup_dotfile_conflicts "$DOTFILES_SOURCE/.local/share/fonts" "$HOME/.local/share/fonts"

    cp -a --remove-destination "$DOTFILES_SOURCE/.local/share/fonts/." "$HOME/.local/share/fonts/"
    fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
    success "Fontes locais copiadas."
  fi

  # Atalhos .desktop próprios (ex.: browser-chooser, o navegador padrão que
  # pergunta qual navegador abre o link). Exec usa caminho absoluto.
  if [[ -d "$DOTFILES_SOURCE/.local/share/applications" ]]; then
    mkdir -p "$HOME/.local/share/applications"
    backup_dotfile_conflicts "$DOTFILES_SOURCE/.local/share/applications" "$HOME/.local/share/applications"

    cp -a --remove-destination "$DOTFILES_SOURCE/.local/share/applications/." "$HOME/.local/share/applications/"
    fix_hardcoded_paths "$DOTFILES_SOURCE/.local/share/applications" "$HOME/.local/share/applications"
    update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
    success "Atalhos .desktop copiados."
  fi

  # Estado de apps que vale manter (ex.: dolphinstaterc guarda o tamanho da
  # janela; sem ele o Dolphin abre em 280x280 e espreme a barra lateral)
  if [[ -d "$DOTFILES_SOURCE/.local/state" ]]; then
    mkdir -p "$HOME/.local/state"
    backup_dotfile_conflicts "$DOTFILES_SOURCE/.local/state" "$HOME/.local/state"

    cp -a --remove-destination "$DOTFILES_SOURCE/.local/state/." "$HOME/.local/state/"

    success "Estado de apps copiado."
  fi

  # Pictures
  if [[ -d "$DOTFILES_SOURCE/Pictures" ]]; then
    mkdir -p "$HOME/Pictures"
    backup_dotfile_conflicts "$DOTFILES_SOURCE/Pictures" "$HOME/Pictures"

    cp -a --remove-destination "$DOTFILES_SOURCE/Pictures/." "$HOME/Pictures/"

    success "Pictures copiado."
  else
    warn "Pictures não encontrado."
  fi

  if [[ -d "$DOTFILES_SOURCE/.config/systemd/user" ]]; then
    systemctl --user daemon-reload 2>/dev/null || true
  fi

  if ((BACKUP_RUN_COUNT > 0)); then
    success "$BACKUP_RUN_COUNT arquivo(s) salvo(s) em $BACKUP_RUN_DIR antes da cópia."
  fi

  prune_old_backups
}

# Lê uma chave de .theme em ~/.config/quickshell/settings.json (ex.: mode, style).
read_quickshell_theme_value() {
  local key="$1"
  local settings_file="$HOME/.config/quickshell/settings.json"
  local value=""

  [[ -f "$settings_file" ]] || return 0

  if command -v jq >/dev/null 2>&1; then
    value=$(jq -r --arg key "$key" '.theme[$key] // empty' "$settings_file" 2>/dev/null || true)
  else
    value=$(grep -oE "\"$key\"[[:space:]]*:[[:space:]]*\"[^\"]+\"" "$settings_file" 2>/dev/null |
      sed -E 's/.*"([^"]+)"$/\1/' | head -1 || true)
  fi

  printf '%s' "$value"
}

# Gera as cores pela primeira vez com o wallpaper inicial (ou regenera a partir
# do wallpaper em uso em re-execuções) e reaplica o estilo visual salvo.
seed_wallpaper() {
  local wall_dir="$HOME/Pictures/Wallpapers"
  local current="$wall_dir/.current-wallpaper.png"
  local seed="$wall_dir/wallhaven-pomle9.jpg"
  local apply_colors="$HOME/.config/quickshell/scripts/apply_colors.sh"
  local apply_style="$HOME/.config/quickshell/scripts/apply_style.sh"
  local state_style_file="$HOME/.local/state/quickshell/style"
  local mode style

  mode="$(read_quickshell_theme_value mode)"
  [[ "$mode" == "dark" || "$mode" == "light" ]] || mode="dark"

  style="$(read_quickshell_theme_value style)"
  if [[ -z "$style" && -f "$state_style_file" ]]; then
    style="$(tr -d '[:space:]' <"$state_style_file")"
  fi
  style="${style:-material}"

  # Re-run em máquina já configurada: copy_dotfiles restaurou os arquivos de
  # cor (backup.exclude) do repo, então regenera a partir do wallpaper em uso
  # mantendo o modo (dark/light) salvo na máquina.
  if [[ -f "$current" ]]; then
    if [[ -x "$apply_colors" ]]; then
      info "Regenerando cores a partir do wallpaper atual (modo: $mode)..."
      "$apply_colors" "$current" "$mode" >/dev/null ||
        WARNINGS+=("apply_colors.sh falhou; troque o wallpaper pelo Quickshell (SUPER+W).")
    fi
    success "Wallpaper atual já existe."
  elif [[ ! -f "$seed" ]]; then
    warn "Wallpaper inicial não encontrado: $seed"
  elif [[ ! -x "$apply_colors" ]]; then
    warn "apply_colors.sh não encontrado em $apply_colors."
    WARNINGS+=("Cores iniciais não geradas. Escolha um wallpaper pelo Quickshell (SUPER+W).")
  else
    info "Gerando cores iniciais com o wallpaper padrão (modo: $mode)..."
    if "$apply_colors" "$seed" "$mode"; then
      success "Cores geradas."
    else
      WARNINGS+=("apply_colors.sh terminou com erro; confira se o matugen está instalado.")
    fi
  fi

  # Reaplica o estilo visual salvo (material/terminal) para restaurar os
  # symlinks de Kitty, Hyprlock, Vencord e linhas gerenciadas do Zed que
  # copy_dotfiles acabou de trazer do repo.
  if [[ -x "$apply_style" ]]; then
    info "Aplicando estilo visual ($style)..."
    if "$apply_style" "$style" >/dev/null; then
      success "Estilo '$style' aplicado."
    else
      WARNINGS+=("apply_style.sh falhou ao aplicar o estilo '$style'.")
    fi
  fi
}

# ============================================================
# NEOVIM
# ============================================================

# Baixa os plugins do Neovim durante a instalação, nas versões do
# lazy-lock.json. Sem isso o download acontece na primeira abertura do nvim;
# se for interrompido, sobra uma pasta lazy.nvim vazia e a config inteira
# quebra ("module 'lazy' not found"). O lazy.lua também se recupera disso,
# mas aqui o erro aparece no resumo da instalação em vez de no editor.
setup_neovim() {
  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
  local lazy_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy"
  local state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
  local lock="$config_dir/lazy-lock.json"
  local stamp_file="$state_dir/nvim-lazy-lock.sha256"
  local lock_hash=""

  command -v nvim >/dev/null 2>&1 || return 0
  [[ -f "$config_dir/init.lua" ]] || return 0

  if [[ -f "$lock" ]]; then
    lock_hash=$(sha256sum "$lock" | awk '{print $1}')
  fi

  if [[ -f "$lazy_dir/lazy.nvim/lua/lazy/init.lua" && -d "$lazy_dir/LazyVim/lua/lazyvim" ]] \
    && [[ -n "$lock_hash" && -f "$stamp_file" && "$(<"$stamp_file")" == "$lock_hash" ]]; then
    success "Plugins do Neovim já estão sincronizados com lazy-lock.json."
    return 0
  fi

  info "Instalando plugins do Neovim (pode levar alguns minutos)..."

  local log lock_backup=""
  log=$(mktemp)
  register_temp "$log"

  # Na primeira abertura o lazy instala os plugins que faltam na versão mais
  # nova e reescreve o lazy-lock.json; um restore depois disso só confirma as
  # versões novas. Por isso: guarda o lock, deixa a primeira abertura instalar,
  # devolve o lock e aí o restore volta tudo para as versões fixadas.
  if [[ -f "$lock" ]]; then
    lock_backup=$(mktemp)
    register_temp "$lock_backup"
    cp "$lock" "$lock_backup"
  fi

  timeout 600 nvim --headless +qa >"$log" 2>&1 || true

  if [[ -n "$lock_backup" ]]; then
    cp "$lock_backup" "$lock"
    rm -f "$lock_backup"
    timeout 600 nvim --headless "+Lazy! restore" +qa >>"$log" 2>&1 || true
  fi

  if [[ -f "$lazy_dir/lazy.nvim/lua/lazy/init.lua" && -d "$lazy_dir/LazyVim/lua/lazyvim" ]]; then
    if [[ -n "$lock_hash" ]]; then
      mkdir -p "$state_dir"
      printf '%s\n' "$lock_hash" >"$stamp_file"
    fi
    success "Plugins do Neovim instalados."
  else
    warn "Falha ao instalar os plugins do Neovim. Últimas linhas do log:"
    tail -n 15 "$log" | sed 's/\x1b\[[0-9;]*m//g'
    echo
    WARNINGS+=("Plugins do Neovim não instalados. Abra o nvim com internet e rode :Lazy restore")
  fi

  rm -f "$log"
}

# ============================================================
# FISH
# ============================================================

setup_fish() {
  info "Configurando Fish como shell padrão..."

  local fish_path current_shell user_name

  user_name="$(id -un)"
  fish_path="$(command -v fish || true)"

  if [[ -z "$fish_path" || ! -x "$fish_path" ]]; then
    warn "Fish não foi encontrado ou não é executável."
    return 1
  fi

  # Garante que o Fish esteja listado como shell válido.
  if ! grep -Fxq "$fish_path" /etc/shells; then
    info "Adicionando Fish a /etc/shells..."
    echo "$fish_path" | sudo tee -a /etc/shells >/dev/null
  fi

  current_shell="$(getent passwd "$user_name" | cut -d: -f7)"

  if [[ "$current_shell" != "$fish_path" ]]; then
    info "Alterando shell padrão para Fish..."

    if ! sudo usermod --shell "$fish_path" "$user_name"; then
      die "Não foi possível definir o Fish como shell padrão."
    fi

    success "Fish definido como shell padrão."
  else
    success "Fish já é o shell padrão."
  fi
}

# ============================================================
# Fluxo de instalação
# ============================================================

install_dependencies() {
  info "Iniciando instalação para Arch/CachyOS..."

  start_sudo_keepalive
  enable_multilib
  sync_system_once
  install_arch_system_packages

  detect_gpu
  add_gpu_lib32_to_gaming

  install_optional_arch_packages
  install_gpu_drivers
  install_ly_if_needed
  install_extra_packages

  configure_flatpak
  ensure_essential_services
  setup_system_tweaks

  install_pywalfox
}

# Nome/e-mail do git não vêm no repo (quem usar estes dotfiles faria commits
# com a identidade de outra pessoa). Pergunta só se ainda não estiver
# configurado, e grava em ~/.gitconfig, fora do backup; ~/.config/git/config
# fica só com as opções compartilhadas.
setup_git_identity() {
  command -v git >/dev/null 2>&1 || return 0

  local name email
  name="$(git config --global user.name || true)"
  email="$(git config --global user.email || true)"

  if [[ -n "$name" && -n "$email" ]]; then
    success "Identidade do git já configurada ($name)."
    return 0
  fi

  info "Configurando a identidade do git (usada nos commits)."
  [[ -n "$name" ]] || read -rp "Nome: " name
  [[ -n "$email" ]] || read -rp "E-mail: " email

  if [[ -z "$name" || -z "$email" ]]; then
    WARNINGS+=("Identidade do git não configurada. Rode: git config --file ~/.gitconfig user.name \"Seu Nome\" && git config --file ~/.gitconfig user.email voce@exemplo.com")
    warn "Nome ou e-mail vazio; identidade do git não configurada."
    return 0
  fi

  git config --file "$HOME/.gitconfig" user.name "$name"
  git config --file "$HOME/.gitconfig" user.email "$email"
  success "Identidade do git salva em ~/.gitconfig."
}

update_configuration() {
  copy_dotfiles
  seed_wallpaper
  setup_neovim
  setup_git_identity

  setup_fish

  if command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload 2>/dev/null || true
  fi
}

full_install() {
  install_dependencies
  update_configuration
}

# ============================================================
# Main
# ============================================================

main() {
  check_distro

  echo
  echo -e "${BOLD}Dotfiles Installer${RESET}"
  echo
  echo "1) Instalação Completa"
  echo "2) Instalar dependências"
  echo "3) Atualizar configuração"
  echo "0) Sair"
  echo

  read -rp "Escolha uma opção: " option

  case "$option" in
  1) full_install ;;
  2) install_dependencies ;;
  3) update_configuration ;;
  0) exit 0 ;;
  *) die "Opção inválida." ;;
  esac

  echo
  success "Concluído."

  if [[ ${#WARNINGS[@]} -gt 0 ]]; then
    echo
    warn "Pendências:"

    for w in "${WARNINGS[@]}"; do
      echo " • $w"
    done
  fi
}

main "$@"
