# claude-tmux-resurrect

How coding-agent (claude / codex) conversations are persisted across a
tmux-server restart, on top of [tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect).

tmux-resurrect restores window *layout* (sessions, windows, cwd, split panes)
after a restart, but it does **not** bring back the running agent process or its
conversation. These tools fill that gap: they snapshot each agent window's exact
session id and resume it into the restored window.

<img width="800" alt="claude-tmux-resurrect" src="https://github.com/user-attachments/assets/2619653d-89f0-4378-9052-b659b4abd9c3" />

## Keymaps

| Key | Action |
| --- | ------ |
| `prefix + C-s` | Save the layout (tmux-resurrect); the save hook also snapshots every running agent session |
| `prefix + C-r` | Restore the layout (tmux-resurrect); the restore hook then resumes each saved agent session in its window |
| `prefix + S` | Snapshot only the agent sessions, right now (the layout is not saved) |

All other tmux keymaps are in the [tmux README](README.md).

## The pieces

| Component | Role |
| --------- | ---- |
| `~/.config/tmux/tmux-session-save` | Snapshot every tagged pane whose agent is running → `sessions.tsv` |
| `~/.config/tmux/tmux-session-restore` | Resume each saved session into its window (fzf, or `--all`) |
| `~/.config/tmux/tmux-session-migrate` | Retro-tag sessions that were already running |
| `~/.config/tmux/tmux-agent-lib` | Helpers shared by the three scripts above |
| `.claude/skills/tmux-session-tag/` | Claude Code plugin: tags ad-hoc `claude` panes at launch |

Snapshot file: `${XDG_DATA_HOME:-~/.local/share}/tmux/tmux-worktree/sessions.tsv`
(`sessions.tsv.bak` is the last snapshot of the *previous* tmux server; saving again never
overwrites it). If no agents are running, a snapshot from before a restart is kept, so
saving before restoring doesn't lose it.

## How a pane gets tagged

Restore only works for panes carrying a `@wt_session` (the agent's session id)
and `@wt_agent` (`claude` / `codex`) tag. A pane is tagged in one of three ways:

1. **Worktree launcher** — `tmux-worktree`'s `open_window` generates a uuid,
   launches `claude --session-id <uuid>`, and tags the pane.
2. **Ad-hoc `claude`** — the `tmux-session-tag` plugin's `SessionStart` hook tags
   the current pane with `$CLAUDE_CODE_SESSION_ID` whenever claude starts, resumes,
   clears, or forks. It ships in the dotfiles under `.claude/skills/` and loads on
   every machine with zero per-machine setup (no `settings.json` edit, so nothing
   device-specific needs committing). A `SessionEnd` hook removes the tag again, and a
   claude started *by* another claude (e.g. `claude -p` in a script) never takes over
   the pane.
3. **Migration** — `tmux-session-migrate` retro-tags panes that were already
   running before any of this existed (see below).

claude writes its session file (`~/.claude/projects/<cwd-as-dashes>/<id>.jsonl`)
only after a conversation has real content, so a window that was opened but never
used has no transcript and can't be resumed — restore reports those as *skipped*.

## Manual save

Continuum is off, so a resurrect save only happens on `prefix + C-s` (which fires
the save hook below). `prefix + S` is the manual "snapshot now" for capturing
agents spawned since the last save — without it, a crash before the next
`prefix + C-s` loses them. The migration workflow also ends with `prefix + S`.

There is **no manual restore keybind**: restore is automatic via the
`post-restore-all` hook (below). The interactive `tmux-session-restore` (fzf
multi-select) still exists as a script if you ever want subset-restore — bind it
to a key to bring it back.

Restore matches saved rows to restored windows by `session_name + window_index +
pane_index` and directory
(not the window *name*, which the agent process rewrites to "claude"). That means
multiple agents in the **same directory** resume their *own* distinct
conversations — the case `claude --continue` alone can't handle. It also:

- re-tags each resumed pane so the next save round-trips,
- only types into a pane that sits at a shell; if the saved pane is gone or runs
  something else (e.g. nvim), the agent gets a new window instead,
- skips agents that are already open, and
- skips stale rows (no transcript on disk) and reports `restored N · skipped M`.

## Automatic save / restore (resurrect hooks)

The two scripts are wired into resurrect's own hooks in `tmux.conf`, so agent
sessions persist with **no extra keypress**:

```tmux
set -g @resurrect-hook-post-save-all 'tmux run-shell -b "~/.config/tmux/tmux-session-save >/dev/null 2>&1"'
set -g @resurrect-hook-post-restore-all 'tmux run-shell -b "~/.config/tmux/tmux-session-restore --all >/dev/null 2>&1"'
```

- `post-save-all` fires at the end of a resurrect save (`prefix + C-s`, or
  continuum-timed), refreshing `sessions.tsv` in the same action.
- `post-restore-all` fires **after** every pane/window is restored
  (`prefix + C-r`, or continuum on server start), so `tmux-session-restore --all`
  resumes each agent into the right, already-existing window. No `sleep`/poll
  heuristic is needed — the hook is the completion event.

Both run detached (`run-shell -b`) so they never block resurrect or glitch its
spinner. `--all` is the non-interactive form of `tmux-session-restore`: it
restores every saved row with no fzf.

**Idempotency:** a session whose id is already tagged on any pane is skipped, so
re-running it (e.g. a second resurrect restore) resumes nothing. codex panes have no id
and are recognised by their tag at the saved position. No sentinel file required.

If you enable `@continuum-restore 'on'`, resurrect auto-restores on tmux server
start, so agents come back on their own after a crash or reboot. Pair with
`@continuum-save 'on'` to keep the snapshot continuously fresh. (Neither is on by
default here.)

## Migrating already-running sessions

To tag claude sessions that were running before this landed — without reloading
your shell or respawning claude:

```
~/.config/tmux/tmux-session-migrate --dry-run   # show the plan
~/.config/tmux/tmux-session-migrate             # apply tags
```

Then `prefix + S` to persist them. The session of each pane is looked up in claude's own
record of running processes (`~/.claude/sessions/<pid>.json`). That is an internal file,
so if it is missing the script falls back to the most recent unused session of the pane's
directory and marks the line with `(guess)`: check those, they can be swapped when
several panes share a directory. Running it again is safe and corrects wrong tags.

## Limitations

- **claude**: exact per-window resume by id. **codex**: best-effort
  (`codex resume --last`), since codex can't choose its session id at launch.
- Only panes tagged with `@wt_session` are captured; an untagged session must be
  relaunched or retro-tagged via `tmux-session-migrate`.
- Terminal scrollback is only recovered if resurrect's
  `@resurrect-capture-pane-contents 'on'` is enabled (an orthogonal add-on).

## Tests

`~/.config/tmux/tests/` (bats) covers save backfill, restore targeting/stale
handling, the `--all` path and its reporting counts, migration, and the plugin
hook. `ps` and `tmux` are stubbed. Run with `bats ~/.config/tmux/tests/`; CI runs them on push/PR.
