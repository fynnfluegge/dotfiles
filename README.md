<div align="center">
  
# A zenful dev environment with tools for 10x productivity
  
<img width="640" src="https://github.com/fynnfluegge/zendevenv/assets/16321871/4ea2ecb5-d186-4b54-bef3-879b40fc7587">
  
[![Publish Docker image](https://github.com/fynnfluegge/zenbox/actions/workflows/publish-docker-image.yml/badge.svg)](https://github.com/fynnfluegge/zenbox/actions/workflows/publish-docker-image.yml)
  
</div>

## Preinstalled tools

- [tmux](https://github.com/tmux/tmux)
  - [tpm](https://github.com/tmux-plugins/tpm)
  - [tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect)
  - [tmux-vim-navigator](https://github.com/christoomey/vim-tmux-navigator)
  - [tmux-yank](https://github.com/tmux-plugins/tmux-yank)
- [neovim](https://github.com/neovim/neovim)
  - [nvim.config](https://github.com/fynnfluegge/nvim.config)
- [oh-my-zsh](https://github.com/ohmyzsh/ohmyzsh)
- [nvm](https://github.com/nvm-sh/nvm) with npm and Node 20
- [cargo](https://github.com/rust-lang/cargo) with latest Rust
- [pyenv](https://github.com/pyenv/pyenv) with Python 3.12
- [pyenv-virtualenv](https://github.com/pyenv/pyenv-virtualenv)
- [conda-miniforge](https://github.com/conda-forge/miniforge)
- [poetry](https://github.com/python-poetry/poetry)
- [fzf](https://github.com/junegunn/fzf)
- [ranger](https://github.com/ranger/ranger)
- [delta](https://github.com/dandavison/delta)
- [eza](https://github.com/eza-community/eza)
- [zoxide](https://github.com/ajeetdsouza/zoxide)
- [tldr](https://github.com/tldr-pages/tldr)
- [lazygit](https://github.com/jesseduffield/lazygit)
- [lazydocker](https://github.com/jesseduffield/lazydocker)

## tmux worktree & agent sessions

A set of tmux tools for running coding agents (claude / codex) in parallel on git
worktrees, and for persisting those agent sessions across a tmux-server restart. Scripts
live in `~/.config/tmux/`; keybindings use the tmux `prefix`.

### Worktree windows

Spin up / tear down git worktrees, each in its own tmux window with an agent running in it.

| Key          | Action                                                                 |
| ------------ | ---------------------------------------------------------------------- |
| `prefix + w` | Create a new worktree + window (pick a base branch, name it, launch an agent) |
| `prefix + W` | Same as `w`, plus a prompt field passed to the agent as a CLI argument |
| `prefix + g` | Switch to / open an existing worktree's window                         |
| `prefix + X` | Remove the current worktree (async: window closes first, with confirm) |

- `w` / `W` **always create a fresh worktree** — the branch you pick or type is a *base* to
  branch from, never a jump target (use `g` to reopen an existing worktree):
  - **Enter** on a highlighted branch → a new branch off it with a unique name
    (`main` → `main-a1b2`), so repeated "new from main" never collides.
  - **ctrl-n** → a new branch named exactly as you typed (off the default base).
  - The repo's default branch (`main`/`master`, even if it only exists as `origin/main`) is
    always treated as a base and gets a unique name; a non-default **remote** branch is
    checked out tracking its remote (pull down a PR branch) with its real name.
- After picking the agent you're asked for a **tmux window name** (empty = the branch name);
  the name is locked so the agent process can't overwrite it.
- Worktrees are stored under `TMUX_WT_ROOT` (e.g. `~/workspace/.worktrees/<repo>/<branch>`).
  `TMUX_WT_MAIN` is exposed to `.worktree-setup` so it can symlink `node_modules` etc. from
  the main checkout.

### Session switching

| Key          | Action                                        |
| ------------ | --------------------------------------------- |
| `prefix + f` | Session finder popup (switch between sessions) |
| `prefix + L` | Toggle to the last-used session (back-and-forth) |

### Agent-session save / restore

tmux-resurrect restores window *layout* after a server restart, but not the running agent
conversations. These tools snapshot each agent window's exact session id and resume it.

| Key          | Action                                                      |
| ------------ | ---------------------------------------------------------- |
| `prefix + S` | Save a snapshot of every tagged agent window               |
| `prefix + P` | Restore agent sessions (fzf multi-select, all preselected) |

- Each agent pane is tagged at launch with its session id (`claude --session-id <uuid>`),
  via the worktree launcher and the `claude` shell wrapper (`~/.config/zsh/claude-wrapper.zsh`).
- Restore matches saved rows to restored windows by `session_name + window_index`, so
  multiple agents in the **same directory** resume their *own* distinct conversations.
- Snapshot file: `${XDG_DATA_HOME:-~/.local/share}/tmux/tmux-worktree/sessions.tsv`.

### Migrating already-running sessions

To tag claude sessions that were already running before this landed — without reloading your
shell or respawning claude:

```
~/.config/tmux/tmux-session-migrate --dry-run   # show the plan
~/.config/tmux/tmux-session-migrate             # apply tags
```

Then `prefix + S` to persist them. It assigns each pane the most recent session file for its
cwd (recency-paired when several panes share a directory) and is idempotent.

> Planned: wiring save/restore into tmux-resurrect's hooks for fully automatic persistence —
> see [`AGENT-SESSIONS-RESURRECT-INTEGRATION.md`](.config/tmux/AGENT-SESSIONS-RESURRECT-INTEGRATION.md).

All keybindings are listed in the `prefix + h` shortcuts popup.

## Run dev environment with docker

#### Download docker image

```
docker image pull fynnfluegge/zenbox:latest
```

#### Build docker image from source

```
git clone https://github.com/fynnfluegge/zenbox
cd zenbox && docker build -t fynnfluegge/zenbox:latest .
```

#### Start docker container

```
docker run --privileged -it -p 2375:2375 --name zenbox fynnfluegge/zenbox:latest
```

#### Reconnect to docker container

```
docker restart zenbox && docker attach zenbox
```

#### FAQ

##### How to hold a key and have it repeat in VSCode?

```
defaults write com.microsoft.VSCode ApplePressAndHoldEnabled -bool false
```
