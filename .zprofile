# This only gets loaded on Login-Shell
# .zshenv -> .zprofile -> .zshrc

export XDG_CONFIG_HOME="$HOME/.config"

# Homebrew (native arm64 prefix; /usr/local is the old Rosetta install)
eval "$(/opt/homebrew/bin/brew shellenv)"

# Docker Desktop CLIs (after Homebrew, so these win over its docker-compose/kubectl)
export PATH="$HOME/.docker/bin:$PATH"

# Suggested by error message:
# Found pyenv, but it is badly configured (missing pyenv shims in $PATH). pyenv might not
# work correctly for non-interactive shells (for example, when run from a script).
export PYENV_ROOT="$HOME/.pyenv"
eval "$(pyenv init -)"
eval "$(pyenv virtualenv-init -)"

# Load NVM
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh" # This loads nvm

export PATH="/opt/homebrew/opt/llvm/bin:$PATH"

[ -f "$HOME/.cargo/env" ] && source "$HOME/.cargo/env"

# Conda / mamba (makes the commands available without activating base)
[ -f "$HOME/miniforge3/etc/profile.d/conda.sh" ] && . "$HOME/miniforge3/etc/profile.d/conda.sh"
[ -f "$HOME/miniforge3/etc/profile.d/mamba.sh" ] && . "$HOME/miniforge3/etc/profile.d/mamba.sh"

# Luarocks
export PATH=$PATH:~/.luarocks/bin

# User-installed CLIs (pipx, uv, claude, antigravity, ...)
export PATH="$HOME/.local/bin:$PATH"
