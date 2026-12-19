# ~/.zshrc - Quickshell Dots
# Rutas relativas a $HOME para que funcione en cualquier equipo.

# Binarios de usuario (fd/bat de Debian, lazygit, etc.)
if [ -d "$HOME/.local/bin" ]; then
    path=("$HOME/.local/bin" $path)
fi

# opencode (si está instalado en el perfil de usuario)
if [ -d "$HOME/.opencode/bin" ]; then
    path=("$HOME/.opencode/bin" $path)
fi

# herd-lite (PHP/Laravel)
if [ -d "$HOME/.config/herd-lite/bin" ]; then
    export PATH="$HOME/.config/herd-lite/bin:$PATH"
    export PHP_INI_SCAN_DIR="$HOME/.config/herd-lite/bin:$PHP_INI_SCAN_DIR"
fi

# DBeaver sin instalarlo permanentemente (solo si hay Nix)
if command -v nix-shell >/dev/null 2>&1; then
    alias dbv='nix-shell -p dbeaver-bin --run dbeaver'
fi

# Historial y edición
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt HIST_IGNORE_ALL_DUPS HIST_VERIFY SHARE_HISTORY
bindkey -e 2>/dev/null || true

# Oh My Zsh
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
plugins=(git)
[ -f "$ZSH/oh-my-zsh.sh" ] && source "$ZSH/oh-my-zsh.sh"

# Prompt básico si no hay framework (oh-my-zsh, starship, etc.)
if [ -z "$ZSH_THEME" ] && ! command -v starship >/dev/null 2>&1; then
    PROMPT='%F{blue}%n%f@%F{green}%m%f %F{cyan}%~%f %# '
fi

# Carga extras opcionales
if [ -f "$HOME/.zshrc.local" ]; then
    source "$HOME/.zshrc.local"
fi
