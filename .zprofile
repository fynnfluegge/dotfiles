# This only gets loaded on Login-Shell
# .zshenv -> .zprofile -> .zshrc

export XDG_CONFIG_HOME="$HOME/.config"

# Lets .zshrc know this file was already loaded
export ZPROFILE_LOADED=1

# Homebrew (Apple Silicon, or Linux if installed)
for _brew in /opt/homebrew/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
  [ -x "$_brew" ] && eval "$("$_brew" shellenv)" && break
done
unset _brew

# Docker Desktop CLIs (after Homebrew, so these win over its docker-compose/kubectl)
export PATH="$HOME/.docker/bin:$PATH"

# Suggested by error message:
# Found pyenv, but it is badly configured (missing pyenv shims in $PATH). pyenv might not
# work correctly for non-interactive shells (for example, when run from a script).
export PYENV_ROOT="$HOME/.pyenv"
# Only exists when installed via pyenv.run (Linux), Homebrew links pyenv itself
[ -d "$PYENV_ROOT/bin" ] && export PATH="$PYENV_ROOT/bin:$PATH"
if command -v pyenv >/dev/null; then
  eval "$(pyenv init -)"
  eval "$(pyenv virtualenv-init - 2>/dev/null)"
fi

# Load NVM
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh" # This loads nvm

[ -d "$HOMEBREW_PREFIX/opt/llvm/bin" ] && export PATH="$HOMEBREW_PREFIX/opt/llvm/bin:$PATH"

[ -f "$HOME/.cargo/env" ] && source "$HOME/.cargo/env"

# Conda / mamba (makes the commands available without activating base)
[ -f "$HOME/miniforge3/etc/profile.d/conda.sh" ] && . "$HOME/miniforge3/etc/profile.d/conda.sh"
[ -f "$HOME/miniforge3/etc/profile.d/mamba.sh" ] && . "$HOME/miniforge3/etc/profile.d/mamba.sh"

# Luarocks
export PATH=$PATH:~/.luarocks/bin

# User-installed CLIs (pipx, uv, claude, antigravity, ...)
export PATH="$HOME/.local/bin:$PATH"
