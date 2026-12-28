# ============================================================
# Zsh configuration (clean, no Oh-My-Zsh)
# Lives in ~/.config/zsh/.zshrc via ZDOTDIR
# ============================================================

# Only run interactive setup for interactive shells
[[ -o interactive ]] || return

# --- PATH & Environment ---
typeset -U path PATH
path=("$HOME/.local/bin" $path)

export EDITOR="nvim"
export VISUAL="nvim"

# Fallback for TTY/SSH sessions outside UWSM
if [[ -z "${SSH_AUTH_SOCK:-}" && -S "${XDG_RUNTIME_DIR:-/run/user/$UID}/ssh-agent.socket" ]]; then
    export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR:-/run/user/$UID}/ssh-agent.socket"
fi

# --- History (XDG state, keeps $HOME clean) ---
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
mkdir -p "${HISTFILE:h}"
HISTSIZE=50000
SAVEHIST=50000

setopt EXTENDED_HISTORY
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS
setopt HIST_VERIFY
setopt SHARE_HISTORY
setopt APPEND_HISTORY

# --- Shell Ergonomics ---
setopt AUTO_CD
setopt INTERACTIVE_COMMENTS
setopt COMPLETE_IN_WORD
setopt ALWAYS_TO_END
setopt NO_BEEP

# --- Completion System (cached in XDG cache for fast startup) ---
autoload -Uz compinit
_zsh_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
mkdir -p "$_zsh_cache_dir"
_zcompdump="$_zsh_cache_dir/zcompdump"

# Rebuild completion cache at most once every 24 hours (zero-fork builtin check)
zmodload -F zsh/stat b:zstat
zmodload zsh/datetime
if [[ -f "$_zcompdump" ]] && zstat -A _zcomp_mtime +mtime "$_zcompdump" \
    && (( EPOCHSECONDS - _zcomp_mtime[1] < 86400 )); then
    compinit -C -d "$_zcompdump"
else
    compinit -d "$_zcompdump"
fi
unset _zsh_cache_dir _zcompdump _zcomp_mtime

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}-- %d --%f'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"

# --- Keybindings (Emacs mode + Fish-like history prefix search) ---
bindkey -e

autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search

bindkey '^[[H' beginning-of-line        # Home
bindkey '^[[F' end-of-line              # End
bindkey '^[[1~' beginning-of-line       # Home (alt)
bindkey '^[[4~' end-of-line             # End (alt)
bindkey '^[[3~' delete-char             # Delete
bindkey '^[[1;5C' forward-word          # Ctrl+Right
bindkey '^[[1;5D' backward-word         # Ctrl+Left
bindkey '^H' backward-kill-word         # Ctrl+Backspace
bindkey '^[[3;5~' kill-word             # Ctrl+Delete

# Shift+Tab moves backwards in the completion menu
zmodload zsh/complist
bindkey -M menuselect '^[[Z' reverse-menu-complete

# --- Aliases ---
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --icons=auto'
    alias ll='eza -l --icons=auto'
    alias la='eza -la --icons=auto'
    alias lt='eza --tree --icons=auto'
fi

if command -v bat >/dev/null 2>&1; then
    alias cat='bat --paging=never'
    export MANPAGER="sh -c 'col -bx | bat -l man -p'"
    export MANROFFOPT="-c"
fi

alias gs='git status -sb'
alias gd='git diff'
alias gl='git log --oneline -n 20'
alias lg='lazygit'

# Dotfiles workflow
alias dots='cd ~/dotfiles'
alias dotup='~/dotfiles/install.sh -s'
alias dotbak='~/dotfiles/backup.sh'

# --- Functions ---
# warp-svc is disabled at boot (system/common/apply.sh); start it on demand.
warp-cli() {
    if ! systemctl is-active --quiet warp-svc.service; then
        systemctl start warp-svc.service || return 1
        local i
        for ((i = 1; i <= 20; i++)); do
            [[ -S /run/cloudflare-warp/warp_service ]] && break
            sleep 0.25
        done
    fi
    command warp-cli "$@"
}

# --- Tools ---
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init zsh)"
fi

if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi

if command -v fzf >/dev/null 2>&1; then
    export FZF_DEFAULT_OPTS='--color=16 --height=50% --layout=reverse --border=rounded --info=inline'
    if command -v fd >/dev/null 2>&1; then
        export FZF_DEFAULT_COMMAND='fd --type f --strip-cwd-prefix --hidden --follow --exclude .git'
        export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
        export FZF_ALT_C_COMMAND='fd --type d --strip-cwd-prefix --hidden --follow --exclude .git'
    fi
    if command -v bat >/dev/null 2>&1; then
        export FZF_CTRL_T_OPTS="--preview 'if [ -d {} ]; then eza --tree --level=2 --icons=always --color=always {} 2>/dev/null || ls -la {}; else bat --color=always --style=numbers --line-range=:200 {}; fi' --preview-window='right:55%:wrap'"
    fi
    if command -v eza >/dev/null 2>&1; then
        export FZF_ALT_C_OPTS="--preview 'eza --tree --level=2 --icons=always --color=always {}' --preview-window='right:50%'"
    fi
    [[ -f /usr/share/fzf/key-bindings.zsh ]] && source /usr/share/fzf/key-bindings.zsh
    [[ -f /usr/share/fzf/completion.zsh ]] && source /usr/share/fzf/completion.zsh
fi

[[ -f /usr/share/aur-scan/integration.zsh ]] && source /usr/share/aur-scan/integration.zsh

# --- Official Arch Plugins (loaded last) ---
if [[ -f /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    ZSH_AUTOSUGGEST_STRATEGY=(history completion)
    ZSH_AUTOSUGGEST_USE_ASYNC=1
    source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
fi

if [[ -f /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
    source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
