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
GPU_DETECTED=0
PACMAN_DB_SYNCED=0

START_SECONDS=0
NEEDS_REBOOT=0

CHOICES_COLLECTED=0
INSTALL_AUR=0
PENDING_AUR_PKGS=()
PREFILLED_GIT_NAME=""
PREFILLED_GIT_EMAIL=""
REMOVE_ORPHANS_CHOICE=""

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
# PACOTES (carregados de packages.sh)
# ============================================================

[[ -f "$DOTFILES_DIR/packages.sh" ]] || die "Arquivo de pacotes não encontrado: $DOTFILES_DIR/packages.sh"
# shellcheck source=packages.sh
source "$DOTFILES_DIR/packages.sh"

OPTIONAL_SELECTED_PKGS=()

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

configure_pacman_and_makepkg() {
  local pacman_changed=0

  if ! grep -Eq '^[[:space:]]*Color([[:space:]]|$)' /etc/pacman.conf; then
    if grep -Eq '^[[:space:]]*#[[:space:]]*Color([[:space:]]|$)' /etc/pacman.conf; then
      sudo sed -i -E 's/^[[:space:]]*#[[:space:]]*(Color)([[:space:]]|$)/\1\2/' /etc/pacman.conf
    else
      sudo sed -i -E '/^[[:space:]]*\[options\][[:space:]]*$/a Color' /etc/pacman.conf
    fi
    pacman_changed=1
  fi

  local current_pd=""
  current_pd=$(
    sed -nE 's/^[[:space:]]*ParallelDownloads[[:space:]]*=[[:space:]]*([0-9]+).*/\1/p' /etc/pacman.conf | head -n1
  )

  if [[ -z "$current_pd" ]]; then
    if grep -Eq '^[[:space:]]*#[[:space:]]*ParallelDownloads[[:space:]]*=' /etc/pacman.conf; then
      sudo sed -i -E 's/^[[:space:]]*#[[:space:]]*ParallelDownloads[[:space:]]*=.*/ParallelDownloads = 10/' /etc/pacman.conf
    else
      sudo sed -i -E '/^[[:space:]]*\[options\][[:space:]]*$/a ParallelDownloads = 10' /etc/pacman.conf
    fi
    pacman_changed=1
  elif ((current_pd < 10)); then
    sudo sed -i -E 's/^[[:space:]]*ParallelDownloads[[:space:]]*=.*/ParallelDownloads = 10/' /etc/pacman.conf
    pacman_changed=1
  fi

  if ((pacman_changed == 1)); then
    success "Pacman configurado (Color + ParallelDownloads = 10)."
  else
    success "Pacman já configurado (Color + ParallelDownloads >= 10)."
  fi

  local makepkg_dropin="/etc/makepkg.conf.d/99-parallel.conf"
  if [[ -f "$makepkg_dropin" ]] && grep -Eq '^[[:space:]]*MAKEFLAGS=' "$makepkg_dropin"; then
    success "makepkg paralelo já configurado ($makepkg_dropin)."
  else
    # shellcheck disable=SC2016
    printf 'MAKEFLAGS="-j$(nproc)"\n' | sudo install -Dm644 /dev/stdin "$makepkg_dropin"
    success "makepkg configurado para compilação paralela ($makepkg_dropin)."
  fi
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

collect_install_choices() {
  local include_git="${1:-0}"

  info "Configurando opções da instalação (todas as perguntas agora)..."

  detect_gpu
  add_gpu_lib32_to_gaming

  OPTIONAL_SELECTED_PKGS=()
  install_optional_group "Jogos (Steam, Proton, ferramentas)" OPTIONAL_GAMING_PKGS

  INSTALL_AUR=0
  PENDING_AUR_PKGS=()
  if [[ ${#AUR_PKGS[@]} -gt 0 ]]; then
    mapfile -t PENDING_AUR_PKGS < <(pacman -T "${AUR_PKGS[@]}" || true)
    if [[ ${#PENDING_AUR_PKGS[@]} -eq 0 ]]; then
      success "Todos os pacotes AUR já estão instalados."
    else
      local pkg response
      echo
      echo -e "${YELLOW}${BOLD}Pacotes AUR pendentes (${#PENDING_AUR_PKGS[@]}):${RESET}"
      for pkg in "${PENDING_AUR_PKGS[@]}"; do
        echo -e "  ${CYAN}•${RESET} $pkg"
      done
      echo
      read -rp "Instalar pacotes AUR (com verificação aur-scan)? [y/N] " response
      if [[ "${response,,}" == "y" ]]; then
        INSTALL_AUR=1
      else
        info "Pacotes AUR serão ignorados."
      fi
    fi
  fi

  PREFILLED_GIT_NAME=""
  PREFILLED_GIT_EMAIL=""
  REMOVE_ORPHANS_CHOICE=""
  if ((include_git == 1)); then
    local cur_name="" cur_email=""
    if command -v git >/dev/null 2>&1; then
      cur_name="$(git config --global user.name || true)"
      cur_email="$(git config --global user.email || true)"
    fi
    if [[ -n "$cur_name" && -n "$cur_email" ]]; then
      success "Identidade do git já configurada ($cur_name)."
    else
      echo
      info "Identidade do git (usada nos commits; deixe vazio para pular):"
      if [[ -n "$cur_name" ]]; then
        PREFILLED_GIT_NAME="$cur_name"
      else
        read -rp "  Nome: " PREFILLED_GIT_NAME
      fi
      if [[ -n "$cur_email" ]]; then
        PREFILLED_GIT_EMAIL="$cur_email"
      else
        read -rp "  E-mail: " PREFILLED_GIT_EMAIL
      fi
    fi

    local pending_orphans=() orphan_rel orphan_resp
    mapfile -t pending_orphans < <(collect_orphan_dotfiles "$DOTFILES_DIR/configurations/home/ely")
    if [[ ${#pending_orphans[@]} -gt 0 ]]; then
      echo
      warn "Arquivo(s) órfão(s) encontrado(s) (existem no \$HOME, mas não estão mais no repositório):"
      for orphan_rel in "${pending_orphans[@]}"; do
        echo "  ~/$orphan_rel"
      done
      echo
      read -rp "Remover esses ${#pending_orphans[@]} arquivo(s) (serão salvos no backup antes)? [y/N] " orphan_resp
      if [[ "${orphan_resp,,}" == "y" ]]; then
        REMOVE_ORPHANS_CHOICE="yes"
      else
        REMOVE_ORPHANS_CHOICE="no"
      fi
    fi
  fi

  local machine_type="Desktop"
  if ls /sys/class/power_supply/BAT* >/dev/null 2>&1; then
    machine_type="Notebook"
  fi

  local gpu_labels=()
  ((HAS_GPU_AMD == 1)) && gpu_labels+=("AMD")
  ((HAS_GPU_INTEL == 1)) && gpu_labels+=("Intel")
  ((HAS_GPU_NVIDIA == 1)) && gpu_labels+=("NVIDIA")
  local gpu_summary="não identificada"
  [[ ${#gpu_labels[@]} -gt 0 ]] && gpu_summary="${gpu_labels[*]}"

  echo
  info "Resumo da instalação:"
  echo -e "  ${CYAN}•${RESET} Perfil: ${BOLD}${machine_type}${RESET} | GPU: ${BOLD}${gpu_summary}${RESET}"
  echo -e "  ${CYAN}•${RESET} Jogos (Steam/Proton): $( ((${#OPTIONAL_SELECTED_PKGS[@]} > 0)) && echo "${#OPTIONAL_SELECTED_PKGS[@]} pacote(s)" || echo "já instalado ou ignorado" )"
  echo -e "  ${CYAN}•${RESET} AUR: $( ((INSTALL_AUR == 1)) && echo "${#PENDING_AUR_PKGS[@]} pacote(s) via aur-scan" || echo "já instalado ou ignorado" )"
  if ((include_git == 1)) && [[ -n "$PREFILLED_GIT_NAME" && -n "$PREFILLED_GIT_EMAIL" ]]; then
    echo -e "  ${CYAN}•${RESET} Git: ${PREFILLED_GIT_NAME} <${PREFILLED_GIT_EMAIL}>"
  fi
  echo

  CHOICES_COLLECTED=1
}

install_all_official_packages() {
  if [[ "$PACMAN_DB_SYNCED" != "1" ]]; then
    die "As bases do Pacman ainda não foram sincronizadas com atualização completa."
  fi

  local candidates=(
    "${PACMAN_PKGS[@]}"
    "${PACMAN_APPS[@]}"
    "${OPTIONAL_SELECTED_PKGS[@]}"
  )

  if ((HAS_GPU_AMD == 1)); then
    candidates+=("${AMD_PKGS[@]}")
  fi
  if ((HAS_GPU_INTEL == 1)); then
    candidates+=("${INTEL_PKGS[@]}")
  fi

  if ! pacman -Qq ly >/dev/null 2>&1 && pacman -Si ly >/dev/null 2>&1; then
    candidates+=(ly)
  fi

  if ! command -v paru >/dev/null 2>&1 && pacman -Si paru >/dev/null 2>&1; then
    candidates+=(paru)
  fi

  # Inclui pacotes de desktop no mesmo batch para evitar transações extras no apply.sh.
  if ! ls /sys/class/power_supply/BAT* >/dev/null 2>&1; then
    local desktop_pkg
    for desktop_pkg in scx-scheds scx-tools ananicy-cpp cachyos-ananicy-rules; do
      if pacman -Si "$desktop_pkg" >/dev/null 2>&1; then
        candidates+=("$desktop_pkg")
      fi
    done
  fi

  local batch_pkgs=() pkg
  local -A seen=()
  for pkg in "${candidates[@]}"; do
    [[ -n "$pkg" && -z "${seen[$pkg]:-}" ]] || continue
    seen["$pkg"]=1
    batch_pkgs+=("$pkg")
  done

  validate_pacman_packages "${batch_pkgs[@]}"

  info "Instalando todos os pacotes oficiais em lote (${#batch_pkgs[@]} pacotes)..."
  sudo pacman -S --noconfirm --needed "${batch_pkgs[@]}"
  success "Pacotes oficiais instalados."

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
  ensure_system_service paccache.timer

  ensure_user_service pipewire.socket
  ensure_user_service pipewire-pulse.socket
  ensure_user_service wireplumber.service
  ensure_user_service ssh-agent.socket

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
  NEEDS_REBOOT=1
}

# ============================================================
# AUR
# ============================================================

install_extra_packages() {
  if [[ ${#AUR_PKGS[@]} -eq 0 ]]; then
    return
  fi

  local missing_aur=() pkg response

  if ((CHOICES_COLLECTED == 1)); then
    missing_aur=("${PENDING_AUR_PKGS[@]}")
    if [[ ${#missing_aur[@]} -eq 0 ]]; then
      success "Todos os pacotes AUR já estão instalados."
      return 0
    fi
    if ((INSTALL_AUR != 1)); then
      WARNINGS+=(
        "Pacotes AUR não instalados. Rode manualmente: paru -S ${missing_aur[*]}"
      )
      warn "Pacotes AUR ignorados."
      return 0
    fi
  else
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
    read -rp "Deseja instalar os pacotes AUR agora (via aur-scan)? [y/N] " response

    if [[ "${response,,}" != "y" ]]; then
      WARNINGS+=(
        "Pacotes AUR não instalados. Rode manualmente: paru -S ${missing_aur[*]}"
      )

      warn "Pacotes AUR ignorados."
      return 0
    fi
  fi

  install_paru

  # Bootstrap do aur-scanner primeiro para validar os demais pacotes AUR sem interação.
  if ! command -v aur-scan >/dev/null 2>&1; then
    info "Instalando aur-scanner para verificar pacotes AUR..."
    if ! paru -S --needed --noconfirm --skipreview aur-scanner; then
      warn "Não foi possível instalar o aur-scanner; instalação automática do AUR pulada por segurança."
      WARNINGS+=(
        "Falha ao instalar aur-scanner. Instale os pacotes AUR manualmente: paru -S ${missing_aur[*]}"
      )
      return 0
    fi
    success "aur-scanner instalado."
  fi

  local remaining_aur=()
  for pkg in "${missing_aur[@]}"; do
    [[ "$pkg" == "aur-scanner" ]] && continue
    remaining_aur+=("$pkg")
  done

  if [[ ${#remaining_aur[@]} -eq 0 ]]; then
    success "Pacotes AUR instalados."
    return 0
  fi

  local gate="${AUR_SCAN_GATE:-high}"
  info "Instalando pacotes AUR (${#remaining_aur[@]}) com aur-scan (gate: $gate)..."

  if aur-scan install --gate "$gate" --noconfirm "${remaining_aur[@]}"; then
    success "Pacotes AUR verificados pelo aur-scan e instalados."
  else
    warn "aur-scan encontrou alertas ou falhou ao instalar pacotes AUR."
    WARNINGS+=(
      "Falha ou bloqueio do aur-scan nos pacotes AUR. Revise e instale manualmente: paru -S ${remaining_aur[*]}"
    )
  fi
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
  local symlink_ok=0

  if ! command -v pipx &>/dev/null; then
    warn "pipx não encontrado; Pywalfox ignorado."
    WARNINGS+=("Pywalfox não instalado (pipx ausente). Rode: pipx install pywalfox && pywalfox install")
    return 0
  fi

  if [[ -x "$pywalfox_bin" \
    && "$(readlink -f /usr/local/bin/pywalfox 2>/dev/null || true)" == "$(readlink -f "$pywalfox_bin")" ]]; then
    symlink_ok=1
  fi

  if awk '$1 == "pywalfox" { found = 1 } END { exit !found }' < <(pipx list --short 2>/dev/null || true); then
    if ((symlink_ok == 1)) && [[ -f "$manifest" ]]; then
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
    symlink_ok=0
  fi

  if [[ ! -x "$pywalfox_bin" ]]; then
    warn "$pywalfox_bin não encontrado após a instalação."
    WARNINGS+=("Pywalfox: executável não encontrado em $pywalfox_bin.")
    return 0
  fi

  # O Firefox chama o host nativo como `pywalfox`, pelo PATH. A sessão do
  # Hyprland normalmente não inclui ~/.local/bin, então expomos o comando
  # em /usr/local/bin (que está sempre no PATH).
  if ((symlink_ok == 0)); then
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
  ((GPU_DETECTED == 1)) && return 0

  info "Detectando GPU..."

  local gpu_info=""
  HAS_GPU_AMD=0
  HAS_GPU_NVIDIA=0
  HAS_GPU_INTEL=0

  if command -v lspci &>/dev/null; then
    gpu_info=$(
      lspci |
        grep -Ei \
          'VGA compatible controller|3D controller|Display controller' ||
        true
    )

    if [[ -n "$gpu_info" ]]; then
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
    fi
  else
    # Fallback via sysfs quando lspci (pciutils) ainda não foi instalado.
    local vendor_file vendor
    for vendor_file in /sys/class/drm/card*/device/vendor; do
      [[ -r "$vendor_file" ]] || continue
      vendor="$(<"$vendor_file")"
      case "$vendor" in
      0x1002) HAS_GPU_AMD=1 ;;
      0x10de) HAS_GPU_NVIDIA=1 ;;
      0x8086) HAS_GPU_INTEL=1 ;;
      esac
    done
    ((HAS_GPU_AMD == 1)) && success "GPU AMD detectada (sysfs)."
    ((HAS_GPU_NVIDIA == 1)) && success "GPU NVIDIA detectada (sysfs)."
    ((HAS_GPU_INTEL == 1)) && success "GPU Intel detectada (sysfs)."
  fi

  if ((HAS_GPU_AMD == 0 && HAS_GPU_NVIDIA == 0 && HAS_GPU_INTEL == 0)); then
    warn "Fabricante da GPU não identificado."
  fi

  GPU_DETECTED=1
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
  NEEDS_REBOOT=1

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

# Pastas 100% gerenciadas pelo repositório (caminhos relativos ao $HOME).
# Arquivos extras presentes nessas pastas no $HOME e ausentes no repo são
# oferecidos para remoção (com backup prévio) ao atualizar as configs.
MANAGED_DOTFILE_DIRS=(
  .config/hypr
  .config/uwsm
  .config/fastfetch
  .config/nvim
  .config/kitty
  .config/quickshell
  .config/pipewire/pipewire.conf.d
  .config/matugen
  .config/zsh
  .config/fontconfig
  .config/kde-material-you-colors
  .config/Vencord/styles
  .config/zed/styles
  .config/xdg-desktop-portal
)

# Arquivos gerados em runtime dentro das pastas gerenciadas (mesmos do .gitignore)
# que nunca devem ser tratados como órfãos.
is_orphan_ignored() {
  local rel_home="$1"
  case "$rel_home" in
  .config/kitty/power-*.conf | .config/quickshell/scripts/__pycache__/* | *.pyc)
    return 0
    ;;
  esac
  return 1
}

ensure_backup_run_dir() {
  if [[ -z "$BACKUP_RUN_DIR" ]]; then
    local backup_base="$HOME/.local/share/dotfiles-backups"
    mkdir -p "$backup_base"
    BACKUP_RUN_DIR="$(mktemp -d "$backup_base/backup-$(date +%Y%m%d-%H%M%S)-XXXXXX")"
  fi
}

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
  local source_file relative destination backup_rel
  local group_count=0

  [[ -d "$source_root" ]] || return 0

  while IFS= read -r -d '' source_file; do
    relative="${source_file#"$source_root"/}"
    destination="$target_root/$relative"

    if [[ -e "$destination" || -L "$destination" ]] && files_differ "$source_file" "$destination"; then
      ensure_backup_run_dir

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

# Lista arquivos órfãos (um por linha, caminho relativo ao $HOME) dentro das
# pastas gerenciadas que existem no $HOME mas não existem mais no repositório.
collect_orphan_dotfiles() {
  local source_home="$1"
  local dir src_dir dst_dir dst_file rel_in_dir rel_home

  for dir in "${MANAGED_DOTFILE_DIRS[@]}"; do
    src_dir="$source_home/$dir"
    dst_dir="$HOME/$dir"

    [[ -d "$src_dir" && -d "$dst_dir" ]] || continue

    while IFS= read -r -d '' dst_file; do
      rel_in_dir="${dst_file#"$dst_dir"/}"
      rel_home="$dir/$rel_in_dir"

      if is_orphan_ignored "$rel_home"; then
        continue
      fi

      if [[ ! -e "$src_dir/$rel_in_dir" && ! -L "$src_dir/$rel_in_dir" ]]; then
        printf '%s\n' "$rel_home"
      fi
    done < <(find "$dst_dir" \( -type f -o -type l \) -print0 | LC_ALL=C sort -z)
  done
}

# Detecta arquivos que sobraram no $HOME dentro das pastas gerenciadas após
# terem sido removidos/renomeados no repositório (evita que voltem no backup.sh).
clean_orphan_dotfiles() {
  local source_home="$1"
  local dir dst_dir rel_home
  local orphans=()

  mapfile -t orphans < <(collect_orphan_dotfiles "$source_home")

  [[ ${#orphans[@]} -eq 0 ]] && return 0

  if [[ "$REMOVE_ORPHANS_CHOICE" == "no" ]]; then
    info "Arquivos órfãos mantidos."
    return 0
  elif [[ "$REMOVE_ORPHANS_CHOICE" != "yes" ]]; then
    echo
    warn "Arquivo(s) órfão(s) encontrado(s) (existem no \$HOME, mas não estão mais no repositório):"
    for rel_home in "${orphans[@]}"; do
      echo "  ~/$rel_home"
    done

    local response
    echo
    read -rp "Remover esses ${#orphans[@]} arquivo(s) (serão salvos no backup antes)? [y/N] " response

    if [[ "${response,,}" != "y" ]]; then
      info "Arquivos órfãos mantidos."
      return 0
    fi
  fi

  for rel_home in "${orphans[@]}"; do
    ensure_backup_run_dir
    mkdir -p "$BACKUP_RUN_DIR/$(dirname "$rel_home")"
    cp -a "$HOME/$rel_home" "$BACKUP_RUN_DIR/$rel_home"
    rm -f -- "$HOME/$rel_home"
    BACKUP_RUN_COUNT=$((BACKUP_RUN_COUNT + 1))
  done

  # Remove subdiretórios vazios deixados pelos órfãos dentro das pastas gerenciadas.
  for dir in "${MANAGED_DOTFILE_DIRS[@]}"; do
    dst_dir="$HOME/$dir"
    [[ -d "$dst_dir" ]] || continue
    find "$dst_dir" -mindepth 1 -type d -empty -delete 2>/dev/null || true
  done

  success "${#orphans[@]} arquivo(s) órfão(s) removido(s) (cópia salva no backup)."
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

# Copia uma subárvore de dotfiles fazendo backup de conflitos antes.
# Uso: copy_dotfile_tree <src> <dst> <mensagem_ok> [mensagem_ausente]
copy_dotfile_tree() {
  local src="$1" dst="$2" ok_msg="$3" missing_msg="${4:-}"

  if [[ ! -d "$src" ]]; then
    [[ -n "$missing_msg" ]] && warn "$missing_msg"
    return 1
  fi

  mkdir -p "$dst"
  backup_dotfile_conflicts "$src" "$dst"
  cp -a --remove-destination "$src/." "$dst/"
  success "$ok_msg"
  return 0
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
  copy_dotfile_tree \
    "$DOTFILES_SOURCE/.local/share/icons" \
    "$HOME/.local/share/icons" \
    "Temas de cursor copiados." \
    "Temas de cursor não encontrados em: $DOTFILES_SOURCE/.local/share/icons" || true

  # Fontes que não vêm de pacote (ex.: Google Sans Flex, usada no estilo Material)
  if copy_dotfile_tree \
    "$DOTFILES_SOURCE/.local/share/fonts" \
    "$HOME/.local/share/fonts" \
    "Fontes locais copiadas."; then
    fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
  fi

  # Atalhos .desktop próprios (ex.: browser-chooser, o navegador padrão que
  # pergunta qual navegador abre o link). Exec usa caminho absoluto.
  if copy_dotfile_tree \
    "$DOTFILES_SOURCE/.local/share/applications" \
    "$HOME/.local/share/applications" \
    "Atalhos .desktop copiados."; then
    fix_hardcoded_paths "$DOTFILES_SOURCE/.local/share/applications" "$HOME/.local/share/applications"
    update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  fi

  # Estado de apps que vale manter (ex.: dolphinstaterc guarda o tamanho da
  # janela; sem ele o Dolphin abre em 280x280 e espreme a barra lateral)
  if copy_dotfile_tree \
    "$DOTFILES_SOURCE/.local/state" \
    "$HOME/.local/state" \
    "Estado de apps copiado."; then
    fix_hardcoded_paths "$DOTFILES_SOURCE/.local/state" "$HOME/.local/state"
  fi

  # Pictures
  copy_dotfile_tree \
    "$DOTFILES_SOURCE/Pictures" \
    "$HOME/Pictures" \
    "Pictures copiado." \
    "Pictures não encontrado." || true

  clean_orphan_dotfiles "$DOTFILES_SOURCE"

  if [[ -d "$DOTFILES_SOURCE/.config/systemd/user" ]]; then
    systemctl --user daemon-reload 2>/dev/null || true
  fi

  if ((BACKUP_RUN_COUNT > 0)); then
    success "$BACKUP_RUN_COUNT arquivo(s) salvo(s) em $BACKUP_RUN_DIR."
  fi

  prune_old_backups
}

# Lê uma chave de .theme em ~/.config/quickshell/settings.json (ex.: mode, scheme, contrast).
read_quickshell_theme_value() {
  local key="$1"
  local settings_file="$HOME/.config/quickshell/settings.json"
  local value=""

  [[ -f "$settings_file" ]] || return 0

  if command -v jq >/dev/null 2>&1; then
    value=$(jq -r --arg key "$key" '.theme[$key] | if . == null then empty else tostring end' "$settings_file" 2>/dev/null || true)
  else
    value=$(grep -oE "\"$key\"[[:space:]]*:[[:space:]]*(\"[^\"]+\"|-?[0-9]+(\.[0-9]+)?)" "$settings_file" 2>/dev/null |
      sed -E 's/^[^:]+:[[:space:]]*"?([^"]+)"?$/\1/' | head -1 || true)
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
  local mode style scheme contrast source_prefer source_index light_style

  mode="$(read_quickshell_theme_value mode)"
  [[ "$mode" == "dark" || "$mode" == "light" ]] || mode="dark"

  scheme="$(read_quickshell_theme_value scheme)"
  scheme="${scheme:-scheme-tonal-spot}"

  contrast="$(read_quickshell_theme_value contrast)"
  contrast="${contrast:-0}"

  source_prefer="$(read_quickshell_theme_value sourcePrefer)"
  source_prefer="${source_prefer:-dominant}"

  source_index="$(read_quickshell_theme_value sourceColorIndex)"
  source_index="${source_index:--1}"

  light_style="$(read_quickshell_theme_value lightStyle)"
  [[ "$light_style" == "paper" || "$light_style" == "material" ]] || light_style="paper"

  style="$(read_quickshell_theme_value style)"
  if [[ -z "$style" && -f "$state_style_file" ]]; then
    style="$(tr -d '[:space:]' <"$state_style_file")"
  fi
  style="${style:-material}"

  local color_args=("$mode" "$scheme" "$contrast" "$source_prefer" "$source_index" "$light_style")

  # Re-run em máquina já configurada: copy_dotfiles restaurou os arquivos de
  # cor (backup.exclude) do repo, então regenera a partir do wallpaper em uso
  # mantendo o modo, esquema e opções do Matugen salvos na máquina.
  if [[ -f "$current" ]]; then
    if [[ -x "$apply_colors" ]]; then
      info "Regenerando cores a partir do wallpaper atual (modo: $mode, esquema: $scheme)..."
      "$apply_colors" "$current" "${color_args[@]}" >/dev/null ||
        WARNINGS+=("apply_colors.sh falhou; troque o wallpaper pelo Quickshell (SUPER+W).")
    fi
    success "Wallpaper atual já existe."
  elif [[ ! -f "$seed" ]]; then
    warn "Wallpaper inicial não encontrado: $seed"
  elif [[ ! -x "$apply_colors" ]]; then
    warn "apply_colors.sh não encontrado em $apply_colors."
    WARNINGS+=("Cores iniciais não geradas. Escolha um wallpaper pelo Quickshell (SUPER+W).")
  else
    info "Gerando cores iniciais com o wallpaper padrão (modo: $mode, esquema: $scheme)..."
    if "$apply_colors" "$seed" "${color_args[@]}"; then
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
# ZSH
# ============================================================

setup_zsh() {
  info "Configurando Zsh como shell padrão..."

  local zsh_path current_shell user_name zshenv_file zshenv_line

  # Garante ~/.zshenv apontando ZDOTDIR para ~/.config/zsh mesmo fora do UWSM (TTY/SSH).
  zshenv_file="$HOME/.zshenv"
  # shellcheck disable=SC2016
  zshenv_line='export ZDOTDIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"'
  if [[ ! -f "$zshenv_file" ]] || ! grep -Fq 'ZDOTDIR=' "$zshenv_file"; then
    printf '%s\n' "$zshenv_line" >>"$zshenv_file"
    success "ZDOTDIR configurado em ~/.zshenv."
  fi

  user_name="$(id -un)"
  if [[ -x /usr/bin/zsh ]]; then
    zsh_path="/usr/bin/zsh"
  else
    zsh_path="$(command -v zsh || true)"
  fi

  if [[ -z "$zsh_path" || ! -x "$zsh_path" ]]; then
    warn "Zsh não foi encontrado ou não é executável."
    WARNINGS+=("Zsh não encontrado; instale o pacote zsh e defina-o como shell padrão.")
    return 0
  fi

  # Garante que o Zsh esteja listado como shell válido.
  if ! grep -Fxq "$zsh_path" /etc/shells; then
    info "Adicionando Zsh a /etc/shells..."
    echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null
  fi

  current_shell="$(getent passwd "$user_name" | cut -d: -f7)"

  if [[ "$current_shell" != "$zsh_path" ]]; then
    info "Alterando shell padrão para Zsh..."

    if ! sudo usermod --shell "$zsh_path" "$user_name"; then
      die "Não foi possível definir o Zsh como shell padrão."
    fi

    NEEDS_REBOOT=1
    success "Zsh definido como shell padrão."
  else
    success "Zsh já é o shell padrão."
  fi
}

# ============================================================
# Fluxo de instalação
# ============================================================

install_dependencies() {
  info "Iniciando instalação para Arch/CachyOS..."

  if ((CHOICES_COLLECTED == 0)); then
    collect_install_choices 0
  fi

  start_sudo_keepalive
  enable_multilib
  configure_pacman_and_makepkg
  sync_system_once
  install_all_official_packages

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

  if ((CHOICES_COLLECTED == 1)); then
    [[ -n "$name" ]] || name="$PREFILLED_GIT_NAME"
    [[ -n "$email" ]] || email="$PREFILLED_GIT_EMAIL"
  else
    info "Configurando a identidade do git (usada nos commits)."
    [[ -n "$name" ]] || read -rp "Nome: " name
    [[ -n "$email" ]] || read -rp "E-mail: " email
  fi

  if [[ -z "$name" || -z "$email" ]]; then
    WARNINGS+=("Identidade do git não configurada. Rode: git config --file ~/.gitconfig user.name \"Seu Nome\" && git config --file ~/.gitconfig user.email voce@exemplo.com")
    warn "Nome ou e-mail vazio; identidade do git não configurada."
    return 0
  fi

  git config --file "$HOME/.gitconfig" user.name "$name"
  git config --file "$HOME/.gitconfig" user.email "$email"
  success "Identidade do git salva em ~/.gitconfig."
}

# Garante AddKeysToAgent yes em ~/.ssh/config (sem tocar em chaves existentes)
# para digitar a passphrase da chave SSH só uma vez por sessão.
setup_ssh_agent() {
  local ssh_dir="$HOME/.ssh"
  local ssh_cfg="$ssh_dir/config"

  mkdir -p "$ssh_dir"
  chmod 700 "$ssh_dir"

  if [[ -f "$ssh_cfg" ]] && grep -Eiq '^[[:space:]]*AddKeysToAgent[[:space:]]+' "$ssh_cfg"; then
    success "SSH AddKeysToAgent já configurado em ~/.ssh/config."
  else
    local prefix=""
    [[ -s "$ssh_cfg" ]] && prefix=$'\n'
    printf '%sHost *\n  AddKeysToAgent yes\n' "$prefix" >>"$ssh_cfg"
    chmod 600 "$ssh_cfg"
    success "AddKeysToAgent configurado em ~/.ssh/config."
  fi

  ensure_user_service ssh-agent.socket
}

update_configuration() {
  copy_dotfiles
  seed_wallpaper
  setup_neovim
  setup_git_identity
  setup_ssh_agent

  setup_zsh

  if command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload config-only 2>/dev/null || true
  fi
}

full_install() {
  collect_install_choices 1
  install_dependencies
  update_configuration
}

# Atualiza configurações, verifica pacotes faltantes do packages.sh (perguntando
# se quer instalar) e atualiza o sistema completo: pacman, AUR (com gate do
# aur-scan; se houver alerta, recusa o AUR e avisa no resumo) e Flatpak.
update_aur_with_scan() {
  local extra_aur=("$@")
  local pending_aur=() aur_targets=() pkg
  local -A seen=()

  if command -v paru >/dev/null 2>&1; then
    info "Verificando atualizações pendentes do AUR..."
    mapfile -t pending_aur < <(paru -Quaq 2>/dev/null || true)
  elif [[ ${#extra_aur[@]} -eq 0 ]]; then
    warn "paru não encontrado; não foi possível verificar atualizações do AUR."
    WARNINGS+=("paru não encontrado; atualizações do AUR não foram verificadas.")
    return 0
  fi

  for pkg in "${pending_aur[@]}" "${extra_aur[@]}"; do
    [[ -n "$pkg" && -z "${seen[$pkg]:-}" ]] || continue
    seen["$pkg"]=1
    aur_targets+=("$pkg")
  done

  if [[ ${#aur_targets[@]} -eq 0 ]]; then
    success "Pacotes AUR já estão atualizados."
    return 0
  fi

  local gate="${AUR_SCAN_GATE:-high}"

  if ! command -v aur-scan >/dev/null 2>&1; then
    warn "aur-scan não encontrado; atualização automática do AUR pulada por segurança."
    WARNINGS+=("AUR pulado (aur-scan ausente) para: ${aur_targets[*]}. Atualize manualmente com: paru -Sua")
    return 0
  fi

  echo
  info "Escaneando e atualizando pacotes AUR (${#aur_targets[@]}) com aur-scan (gate: $gate)..."
  for pkg in "${aur_targets[@]}"; do
    echo -e "  ${CYAN}•${RESET} $pkg"
  done

  # aur-scan install baixa, escaneia exatamente os bytes que serão compilados
  # (incluindo dependências AUR) e bloqueia o build se houver alerta >= gate.
  if aur-scan install --gate "$gate" --noconfirm "${aur_targets[@]}"; then
    success "Pacotes AUR verificados pelo aur-scan e atualizados."
  else
    warn "aur-scan encontrou alertas ou falhou no AUR; atualização do AUR recusada. Seguindo para o Flatpak..."
    WARNINGS+=("AUR pulado (alerta/bloqueio do aur-scan para: ${aur_targets[*]}). Revise e atualize manualmente com: paru -Sua")
  fi
}

update_flatpak_packages() {
  if ! command -v flatpak >/dev/null 2>&1; then
    return 0
  fi

  local installed_apps
  installed_apps="$(flatpak list --app --columns=application 2>/dev/null || true)"
  if [[ -z "$installed_apps" ]]; then
    success "Nenhum aplicativo Flatpak instalado."
    return 0
  fi

  info "Atualizando aplicativos Flatpak..."
  if flatpak update -y; then
    success "Flatpak atualizado."
  else
    warn "Falha ao atualizar aplicativos Flatpak."
    WARNINGS+=("Falha ao atualizar Flatpaks. Rode manualmente: flatpak update")
  fi
}

check_pacnew_files() {
  command -v pacdiff >/dev/null 2>&1 || return 0

  local pacfiles=()
  mapfile -t pacfiles < <(pacdiff -o 2>/dev/null || true)

  if [[ ${#pacfiles[@]} -eq 0 ]]; then
    success "Nenhum arquivo .pacnew/.pacsave pendente."
    return 0
  fi

  warn "Arquivos .pacnew/.pacsave encontrados (${#pacfiles[@]}):"
  local f
  for f in "${pacfiles[@]}"; do
    echo -e "  ${YELLOW}•${RESET} $f"
  done
  WARNINGS+=("${#pacfiles[@]} arquivo(s) .pacnew/.pacsave pendente(s): revise com 'sudo pacdiff'.")
}

pull_repo_if_clean() {
  [[ "${DOTFILES_SYNC_PULLED:-0}" == "1" ]] && return 0
  command -v git >/dev/null 2>&1 || return 0
  [[ -d "$DOTFILES_DIR/.git" ]] || return 0

  local dirty
  dirty="$(git -C "$DOTFILES_DIR" status --porcelain 2>/dev/null || true)"
  if [[ -n "$dirty" ]]; then
    warn "Repositório tem alterações locais; pulando git pull automático."
    return 0
  fi

  local old_head new_head
  old_head="$(git -C "$DOTFILES_DIR" rev-parse HEAD 2>/dev/null || true)"

  info "Atualizando repositório de dotfiles (git pull --ff-only)..."
  if git -C "$DOTFILES_DIR" pull --ff-only; then
    new_head="$(git -C "$DOTFILES_DIR" rev-parse HEAD 2>/dev/null || true)"
    if [[ -n "$old_head" && -n "$new_head" && "$old_head" != "$new_head" ]]; then
      success "Repositório atualizado; recarregando install.sh com a nova versão..."
      export DOTFILES_SYNC_PULLED=1
      exec "$DOTFILES_DIR/install.sh" --sync
    fi
    success "Repositório já está atualizado."
  else
    warn "Não foi possível atualizar o repositório (sem rede ou histórico divergente); seguindo com a cópia local."
    WARNINGS+=("git pull falhou em $DOTFILES_DIR; verifique manualmente.")
  fi
}

sync_and_upgrade() {
  pull_repo_if_clean

  local all_official=("${PACMAN_PKGS[@]}" "${PACMAN_APPS[@]}")
  local missing_official=() missing_aur=()
  local selected_official=() selected_aur=()
  local pkg response

  mapfile -t missing_official < <(pacman -T "${all_official[@]}" || true)
  if [[ ${#AUR_PKGS[@]} -gt 0 ]]; then
    mapfile -t missing_aur < <(pacman -T "${AUR_PKGS[@]}" || true)
  fi

  if [[ ${#missing_official[@]} -eq 0 && ${#missing_aur[@]} -eq 0 ]]; then
    success "Todos os pacotes do packages.sh já estão instalados."
  else
    echo
    if [[ ${#missing_official[@]} -gt 0 ]]; then
      echo -e "${YELLOW}${BOLD}Pacotes oficiais faltando (${#missing_official[@]}):${RESET}"
      for pkg in "${missing_official[@]}"; do
        echo -e "  ${CYAN}•${RESET} $pkg"
      done
    fi
    if [[ ${#missing_aur[@]} -gt 0 ]]; then
      echo -e "${YELLOW}${BOLD}Pacotes AUR faltando (${#missing_aur[@]}):${RESET}"
      for pkg in "${missing_aur[@]}"; do
        echo -e "  ${CYAN}•${RESET} $pkg"
      done
    fi

    echo
    read -rp "Instalar os pacotes faltantes listados acima? [y/N] " response
    if [[ "${response,,}" == "y" ]]; then
      selected_official=("${missing_official[@]}")
      selected_aur=("${missing_aur[@]}")
    else
      info "Pacotes faltantes ignorados."
    fi
  fi

  start_sudo_keepalive
  configure_pacman_and_makepkg
  sync_system_once

  if [[ ${#selected_official[@]} -gt 0 ]]; then
    validate_pacman_packages "${selected_official[@]}"
    info "Instalando pacotes oficiais faltantes..."
    sudo pacman -S --noconfirm --needed "${selected_official[@]}"
    success "Pacotes oficiais faltantes instalados."
  fi

  ensure_essential_services
  run_system_tweaks common "serviços sob demanda e políticas"
  update_aur_with_scan "${selected_aur[@]}"

  # Roda update_configuration depois de instalar pacotes faltantes para que
  # ferramentas recém-adicionadas (matugen, jq, zsh, nvim...) já existam.
  update_configuration

  update_flatpak_packages
  check_pacnew_files
}

# ============================================================
# Main
# ============================================================

usage() {
  cat <<EOF
Uso: ./install.sh [opção]

Sem argumentos, abre o menu interativo.

Opções:
  -f, --full      Instalação completa (dependências + dotfiles)
  -d, --deps      Apenas instalar dependências e ajustes de sistema
  -u, --update    Apenas atualizar dotfiles/configurações
  -s, --sync      Atualizar configs, checar pacotes faltantes e atualizar sistema (pacman + AUR/aur-scan + Flatpak)
  -h, --help      Mostra esta ajuda
EOF
}

main() {
  local action=""

  if (($# > 1)); then
    die "Informe no máximo uma opção. Use --help para ver o uso."
  fi

  case "${1:-}" in
  -h | --help)
    usage
    return 0
    ;;
  -f | --full) action="full" ;;
  -d | --deps) action="deps" ;;
  -u | --update) action="update" ;;
  -s | --sync) action="sync" ;;
  "") ;;
  *)
    die "Opção inválida: $1 (use --help para ver as opções)."
    ;;
  esac

  check_distro

  if [[ -z "$action" ]]; then
    echo
    echo -e "${BOLD}Dotfiles Installer${RESET}"
    echo
    echo "1) Instalação Completa"
    echo "2) Instalar dependências"
    echo "3) Atualizar configuração"
    echo "4) Sincronizar configs e atualizar sistema"
    echo "0) Sair"
    echo

    local option
    read -rp "Escolha uma opção: " option

    case "$option" in
    1) action="full" ;;
    2) action="deps" ;;
    3) action="update" ;;
    4) action="sync" ;;
    0) exit 0 ;;
    *) die "Opção inválida." ;;
    esac
  fi

  START_SECONDS=$SECONDS

  case "$action" in
  full) full_install ;;
  deps) install_dependencies ;;
  update) update_configuration ;;
  sync) sync_and_upgrade ;;
  esac

  local elapsed=$((SECONDS - START_SECONDS))
  local elapsed_fmt
  if ((elapsed >= 60)); then
    elapsed_fmt="$((elapsed / 60))m $((elapsed % 60))s"
  else
    elapsed_fmt="${elapsed}s"
  fi

  echo
  success "Concluído em ${elapsed_fmt}."

  if ((NEEDS_REBOOT == 1)); then
    echo
    info "Reinicie o sistema (ou faça logout/login) para aplicar display manager, shell padrão e ajustes de sistema."
  fi

  if [[ ${#WARNINGS[@]} -gt 0 ]]; then
    echo
    warn "Pendências:"

    for w in "${WARNINGS[@]}"; do
      echo " • $w"
    done
  fi
}

main "$@"
