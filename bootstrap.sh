#!/usr/bin/env bash
# Bootstrap one-liner for a fresh Arch/CachyOS install:
#   curl -fsSL https://raw.githubusercontent.com/ElysiumREV/dotfiles/main/bootstrap.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/ElysiumREV/dotfiles/main/bootstrap.sh | bash -s -- -f

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

info()    { echo -e "${CYAN}${BOLD}==> ${RESET}${BOLD}$*${RESET}"; }
success() { echo -e "${GREEN}${BOLD}  ✓ ${RESET}$*"; }
warn()    { echo -e "${YELLOW}${BOLD}  ! ${RESET}$*"; }
die()     { echo -e "${RED}${BOLD}  ✗ ERROR: ${RESET}$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] && die "Não rode o bootstrap como root/sudo."
[[ -f /etc/os-release ]] || die "Não foi possível identificar a distribuição."

# shellcheck source=/dev/null
. /etc/os-release
case "${ID:-}" in
  arch | cachyos) ;;
  *)
    [[ "${ID_LIKE:-}" == *arch* ]] || die "Distribuição não suportada: ${PRETTY_NAME:-${ID:-desconhecida}}"
    ;;
esac

REPO_URL="${DOTFILES_REPO:-https://github.com/ElysiumREV/dotfiles.git}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"

if ! command -v git >/dev/null 2>&1; then
  info "Instalando git..."
  if [[ -r /dev/tty ]]; then
    # shellcheck disable=SC2024
    sudo pacman -Sy --noconfirm --needed git </dev/tty
  else
    sudo pacman -Sy --noconfirm --needed git
  fi
  success "git instalado."
fi

if [[ -d "$DOTFILES_DIR/.git" ]]; then
  info "Repositório já existe em $DOTFILES_DIR; atualizando..."
  if git -C "$DOTFILES_DIR" pull --ff-only; then
    success "Repositório atualizado."
  else
    warn "Não foi possível atualizar automaticamente (working tree modificada ou divergente); usando cópia local."
  fi
elif [[ -e "$DOTFILES_DIR" ]]; then
  die "$DOTFILES_DIR já existe mas não é um repositório git."
else
  info "Clonando dotfiles em $DOTFILES_DIR..."
  git clone "$REPO_URL" "$DOTFILES_DIR"
  success "Dotfiles clonados."
fi

info "Iniciando install.sh..."
if [[ -r /dev/tty ]]; then
  exec "$DOTFILES_DIR/install.sh" "$@" </dev/tty
else
  exec "$DOTFILES_DIR/install.sh" "$@"
fi
