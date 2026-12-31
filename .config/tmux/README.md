# tmux

A vi-style tmux setup with a Catppuccin theme, a searchable shortcuts popup, git
worktree windows for running coding agents in parallel, and
**[claude-tmux-resurrect](https://github.com/fynnfluegge/claude-tmux-resurrect)**, which brings running Claude
conversations back after a tmux restart.

The prefix is the tmux default, `Ctrl-b`: `prefix + c` means press `Ctrl-b`, let go,
then press `c`. Keys marked *no prefix* work directly. Forgot a binding? `prefix + ?`
shows a cheat sheet of all of them, and `prefix + h` opens a searchable list of the
common ones and runs the one you pick.

## Files

| File | What it does |
| ---- | ------------ |
| `tmux.conf` | Options, keymaps and plugins |
| `tmux-shortcuts` | Shortcuts popup (`prefix + h`) |
| `tmux-session-finder` | Session finder popup (`prefix + f`) |
| `tmux-worktree` | Worktree windows (`prefix + w`, `g`, `X`) |
| `tests/` | bats tests for the scripts, see [tests/README.md](tests/README.md) |

## Plugins

[tpm](https://github.com/tmux-plugins/tpm) manages the plugins. `tmux.conf` clones and
runs it on the first start, so there's nothing to install by hand.

| Plugin | Used for |
| ------ | -------- |
| [tmux-sensible](https://github.com/tmux-plugins/tmux-sensible) | Sensible default options |
| [vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator) | `Ctrl-h/j/k/l` moves between tmux panes and Neovim splits alike |
| [catppuccin-tmux](https://github.com/dreamsofcode-io/catppuccin-tmux) | Theme (mocha) and status bar |
| [tmux-yank](https://github.com/tmux-plugins/tmux-yank) | Copying to the system clipboard |
| [tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect) | Saving and restoring sessions, windows and panes |
| [claude-tmux-resurrect](https://github.com/fynnfluegge/claude-tmux-resurrect) | Bringing running Claude and Codex sessions back with them |
| [tmux-cheatsheet](https://github.com/james1236/tmux-cheatsheet) | Cheat sheet of all key bindings on `prefix + ?` (needs Python 3.6+) |

## Keymaps

### Help and config

| Key | Action |
| --- | ------ |
| `prefix + h` | Shortcuts popup: search the common bindings and run one |
| `prefix + ?` | Cheat sheet of every key binding, grouped by category (tmux-cheatsheet). `m` shows or hides the rarer keys, `l` switches to a single list, any other key closes it |
| `prefix + Alt-?` | tmux's built-in list of key bindings |
| `prefix + :` | tmux command prompt |
| `prefix + r` | Reload `tmux.conf` (`prefix + R` from tmux-sensible does the same) |
| `prefix + I` | Install the plugins listed in `tmux.conf` (tpm) |
| `prefix + U` | Update plugins (tpm) |
| `prefix + Alt-u` | Remove plugins that are no longer in `tmux.conf` (tpm) |

To give a new key a label and section in the cheat sheet, bind it with a note:
`bind-key -N 'Worktrees: switch worktree' g …`. Keys without one get a generated label.

### Sessions

| Key | Action |
| --- | ------ |
| `prefix + f` | Session finder popup: fuzzy-search sessions, with a preview of their windows |
| `prefix + L` | Toggle to the last used session |
| `prefix + s` | tmux's session tree (expand a session to see its windows) |
| `prefix + (` / `prefix + )` | Previous / next session |
| `prefix + $` | Rename the session |
| `prefix + d` | Detach |

Closing the last window of a session switches you to another session instead of
leaving tmux (`detach-on-destroy off`).

### Windows

| Key | Action |
| --- | ------ |
| `prefix + c` | New window |
| `prefix + ,` | Rename the window |
| `prefix + &` | Close the window |
| `prefix + 1` … `9` | Go to window 1 … 9 |
| `prefix + n` / `prefix + p` | Next / previous window (also `prefix + Ctrl-n` / `Ctrl-p`) |
| `Shift-→` / `Shift-←` | Next / previous window, *no prefix* |
| `Alt-L` / `Alt-H` (Alt-Shift-l / h) | Next / previous window, *no prefix* |

Windows are numbered from 1 and renumber themselves when one closes. The tab of the
current window shows the window's name, not its folder.

### Panes

| Key | Action |
| --- | ------ |
| `prefix + \|` | Split side by side, in the current folder |
| `prefix + \` | Split top and bottom, in the current folder |
| `Ctrl-h/j/k/l` | Go to the pane left / below / above / right, *no prefix*. In Neovim it moves between splits and on into tmux panes (vim-tmux-navigator) |
| `Ctrl-\` | Go back to the previous pane, *no prefix* |
| `Alt-←/↓/↑/→` | Go to the pane in that direction, *no prefix* |
| `prefix + j/k/l` | Go to the pane below / above / right (`prefix + h` opens the shortcuts popup instead) |
| `prefix + z` | Zoom the pane to the whole window, and back |
| `prefix + x` | Close the pane |
| `prefix + o` / `prefix + ;` | Next pane / the pane you were in before |
| `prefix + q` | Show pane numbers |
| `prefix + {` / `prefix + }` | Swap the pane with the previous / next one |

The mouse is on: click a pane or tab to select it, drag a border to resize, scroll to
go back in the output.

### Copy mode (vi keys)

| Key | Action |
| --- | ------ |
| `prefix + [` | Enter copy mode: move, scroll and search (`/`, `?`) with vi keys |
| `v` | Start a selection |
| `Ctrl-v` | Switch between line and rectangle selection |
| `y` | Copy the selection and leave copy mode |
| `Y` | Copy the selection and paste it at the prompt (tmux-yank) |
| `prefix + ]` | Paste |
| `prefix + y` | Copy the text on the command line to the clipboard (tmux-yank) |
| `prefix + Y` | Copy the pane's current folder to the clipboard (tmux-yank) |

Selecting text with the mouse copies it to the clipboard too.

### Worktrees and coding agents

Each git worktree gets its own window, with a coding agent (claude or codex) on the
left and a shell on the right. That way several agents work on the same repo in
parallel without touching each other's files.

| Key | Action |
| --- | ------ |
| `prefix + w` | New worktree in its own window, with an agent running in it |
| `prefix + g` | Go to a worktree's window, or open one for a worktree that has none |
| `prefix + X` | Remove the current worktree and close its window (asks first) |

`prefix + w` replaces tmux's default window tree; `prefix + s` still shows the tree,
with each session's windows.

**New worktree (`prefix + w`)** always creates a new worktree. The branch you pick or
type is the *base* to branch from, never a worktree to jump to (that's `prefix + g`):

- **Enter** on a branch creates a new branch off it with a unique name (`main` →
  `main-a1b2`), so creating several worktrees from `main` never collides.
- **Ctrl-n** creates a branch named exactly as you typed. You then pick the branch it
  starts from; the default branch comes first.
- A remote branch other than the default one (for example a PR branch) is checked out
  under its real name, tracking the remote.
- Then pick the agent (`claude`, `codex` or a plain shell) and name the window (empty
  keeps the branch name). The agent can't rename the window. Esc at any step cancels.

**Switch (`prefix + g`)** lists the worktrees with a preview. If a worktree has no
window, it opens one and asks what to start: `claude --continue` and
`codex resume --last` pick up the agent's last conversation in that folder.

**Remove (`prefix + X`)** shows a menu that warns about what would be lost:
uncommitted changes, submodules, and commits that are only on this branch. The branch
itself is kept; commits on no branch are kept on a new `rescue-…` branch. Uncommitted
changes are only deleted if you choose "Discard changes and remove worktree". A locked
worktree is never removed.

**Where worktrees go:** next to the repo, in `<repo>.worktrees/<branch>` (slashes in
the branch name become dashes). Set `TMUX_WT_ROOT` to use
`$TMUX_WT_ROOT/<repo>/<branch>` instead.

**`node_modules`:** a new worktree uses the packages installed in the main checkout, so
there is nothing to install first. The folder itself is real, and each package in it is a
link. This includes subfolders and monorepos, where the repo's own packages lead to the
worktree's code.

- Installing or removing packages in a worktree (npm, pnpm, yarn) doesn't change the main
  checkout. yarn 1 can fail on the first try; run it again.
- Updating packages in the main checkout updates them for its worktrees too. The same goes
  for anything that writes into an installed package, in either place.
- Two tools have trouble with linked packages: React Native without Expo can't bundle
  them, and Vite's dev server doesn't serve files from them, such as fonts (its builds are
  fine). Give those repos a copy instead, with this `.worktree-setup`. It takes about 20
  seconds for 80,000 files:

  ```sh
  #!/bin/sh
  rm -rf node_modules # only deletes the links
  # -c (macOS only) shares the disk space with the original; on Linux use cp -R
  cp -cR "$TMUX_WT_MAIN/node_modules" node_modules
  ```

**Optional files in the repo root:**

- `.worktreeinclude`: gitignored files to copy into each new worktree, one git pathspec
  per line (for example `apps/web/.env*`). Without the file, `.env*` is copied.
- `.worktree-setup`: an executable that runs in the new window's shell pane, for
  example to run `pod install`. It runs after `node_modules` were linked, and
  `$TMUX_WT_MAIN` points to the main checkout.

**Environment:** `TMUX_WT_AGENTS` sets the agents to offer (default `claude,codex`);
`TMUX_WT_AGENT` always starts that agent and skips the picker (`shell` for none).

### Save and restore, with Claude sessions

| Key | Action |
| --- | ------ |
| `prefix + Ctrl-s` | Save all sessions, windows and panes (tmux-resurrect), plus the running agent sessions |
| `prefix + Ctrl-r` | Restore them after a tmux restart, and resume each agent's conversation in its own window |
| `prefix + S` | Save only the agent sessions, right now |

tmux-resurrect only brings back the layout. claude-tmux-resurrect hooks into its save
and restore so every Claude conversation comes back too, in the right session and
window, even when several agents work in the same folder. Nothing is saved
automatically: press `prefix + Ctrl-s` before you quit tmux or restart your machine.

For how panes are tagged, how restore finds the right window, moving sessions that were
already running, and the limitations, see
**[claude-tmux-resurrect](https://github.com/fynnfluegge/claude-tmux-resurrect)**.

## Other settings

- True colour in terminals that report `xterm*`.
- Each window fits the largest terminal attached to it (`window-size largest`,
  `aggressive-resize`), so windows restored by tmux-resurrect don't keep a stale size.
- tmux 3.8 changed some default styles. The config keeps popups and menus on the
  terminal's background and removes the underline from the current window's tab.

## Tests

The scripts have bats tests in [`tests/`](tests/README.md), with `tmux` and `ps`
stubbed so they never touch a real tmux server. Run them with
`bats ~/.config/tmux/tests/`. CI runs them whenever a push or pull request changes
the tmux files.
