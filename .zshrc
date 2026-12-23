# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Linux terminals usually start non-login shells, which skip .zprofile
if [[ $OSTYPE == linux* && -z $ZPROFILE_LOADED && -f $HOME/.zprofile ]]; then
  source $HOME/.zprofile
fi

KEYTIMEOUT=100

export ZSH="$HOME/.zsh"
export ZSH_CUSTOM="$ZSH/custom"

# completion cache file path
export ZSH_COMPDUMP=$ZSH/cache/.zcompdump-$USER-$ZSH_VERSION

# ranger preview highlight style
export HIGHLIGHT_STYLE=dusk

# ranger open file with nvim
export VISUAL=nvim;
export EDITOR=nvim;

# ----- theme and styling ----- #
P10K_PATH="$HOME/.p10k.zsh"
# Check if the p10k.zsh file exists
if [[ -f $P10K_PATH ]]; then
    source $P10K_PATH
    ZSH_THEME="powerlevel10k/powerlevel10k"
else
    # Enable starship shell
    # eval "$(starship init zsh)"
    ZSH_THEME="awesomepanda"
fi

typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[suffix-alias]=fg=10,bold
ZSH_HIGHLIGHT_STYLES[precommand]=fg=10,bold
ZSH_HIGHLIGHT_STYLES[arg0]=fg=10,bold
ZSH_HIGHLIGHT_STYLES[reserved-word]=fg=10
ZSH_HIGHLIGHT_STYLES[double-quoted-argument]=fg=220
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]=fg=220
ZSH_HIGHLIGHT_STYLES[double-hyphen-option]=fg=226
ZSH_HIGHLIGHT_STYLES[single-hyphen-option]=fg=226

ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE=fg=12
ZSH_AUTOSUGGEST_STRATEGY=(history)
# ----------------------------- #

# ---- plugins ---- #
plugins=(
 aws
 git
 docker
 docker-compose
 kubectl
 python
 pyenv
 zsh-syntax-highlighting
 zsh-autosuggestions
 # zsh-vi-mode
)
# ----------------- #

source $ZSH/oh-my-zsh.sh

# Enable fzf shell
[ -f $HOME/.fzf.zsh ] && source $HOME/.fzf.zsh
export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border'
[ -f $HOME/.fzf/fzf-git.sh/fzf-git.sh ] && source $HOME/.fzf/fzf-git.sh/fzf-git.sh

# VS Code: open from terminal and link settings
if [[ $OSTYPE == darwin* ]]; then
  code () { VSCODE_CWD="$PWD" open -n -b "com.microsoft.VSCode" --args $* ;}
  VSCODE_USER_DIR="$HOME/Library/Application Support/Code/User"
else
  VSCODE_USER_DIR="$HOME/.config/Code/User"
fi
if [ -d "$VSCODE_USER_DIR" ]; then
  for _file in settings.json keybindings.json; do
    [ -L "$VSCODE_USER_DIR/$_file" ] || ln -s "$HOME/.config/vscode/$_file" "$VSCODE_USER_DIR/$_file"
  done
  unset _file
fi

# only show last dir in prompt
# function zsh_directory_name() {
#   emulate -L zsh
#   [[ $1 == d ]] || return
#   while [[ $2 != / ]]; do
#     if [[ -e $2/.git ]]; then
#       typeset -ga reply=(${2:t} $#2)
#       return
#     fi
#     2=${2:h}
#   done
#   return 1
# }

# aliases
alias vz="nvim ~/.zshrc"
alias sz="source ~/.zshrc"
alias nv="nvim"
# alias rr="pipx run --spec ranger-fm ranger"
alias rr="ranger"
alias rrzsh="f(){ rr --selectfile=$HOME/.zsh/.git };f"
alias rrconfig="f(){ rr --selectfile=$HOME/.config/ranger };f"
alias fb=$HOME/.scripts/fzfbookmarks.sh
(( $+commands[eza] )) && alias ls="eza --icons=always"
alias ta="tmux attach -t"
alias tl='tmux list-sessions'
alias tn='tmux new-session -s $(basename "$PWD")'
alias gitmergeconflicts="git mergetool --no-prompt --tool=vimdiff"
alias c="clear"

# private, machine-specific config (.zcustomaliases is the old name)
[ -f $HOME/.zcustomaliases ] && source $HOME/.zcustomaliases
[ -f $HOME/.zshcustom ] && source $HOME/.zshcustom

# claude session tagging for tmux-session-save/restore is handled by the
# SessionStart hook of the tmux-session-tag plugin (.claude/skills/tmux-session-tag),
# which records the exact session id for every start/resume/continue.

# Added by Antigravity CLI installer
export PATH="$HOME/.local/bin:$PATH"

# kimi-code
export PATH="$HOME/.kimi-code/bin:$PATH"
