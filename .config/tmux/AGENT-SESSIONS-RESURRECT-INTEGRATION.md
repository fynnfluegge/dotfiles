# Auto-save/restore agent sessions via tmux-resurrect hooks

**Status: implemented.** Agent (claude/codex) session save and restore now ride
on tmux-resurrect's own save/restore, so they survive a tmux-server restart with
no extra keypress. The manual `prefix + S` (`tmux-session-save`) / `prefix + P`
(`tmux-session-restore`) binds stay as an escape hatch and for the migration
workflow.

## What it does

- When resurrect **saves** (`prefix + C-s`, or continuum-timed if enabled), agent
  sessions are snapshotted into `sessions.tsv` in the same action.
- When resurrect **restores** (`prefix + C-r`, or continuum on server start),
  agent sessions are resumed into the restored windows automatically.

## Why this is clean

The hard parts were already solved and shipped on this branch before the hooks
were wired up:

- `tmux-session-save` is a standalone, idempotent snapshot (writes
  `${XDG_DATA_HOME:-~/.local/share}/tmux/tmux-worktree/sessions.tsv`, keeps a
  `.bak`). It backfills empty **and** stale `@wt_session` tags from the newest
  transcript for the pane's cwd, and skips panes with no transcript on disk.
- `tmux-session-restore` matches saved rows to resurrect-restored windows by
  `session_name + window_index` (not window name, which the agent rewrites to
  "claude"), reuses those windows instead of spawning duplicates, has a `CLAIMED`
  guard so two rows never resume into the same pane, and skips stale claude
  sessions (no transcript → not resumed, reported as skipped).
- Panes are tagged with `@wt_agent` / `@wt_session` at launch (worktree
  `open_window`, and the `tmux-session-tag` Claude Code plugin's `SessionStart`
  hook for ad-hoc `claude` panes) and retroactively by `tmux-session-migrate`.

So the integration was mostly "call these scripts from the right hook," plus a
non-interactive restore mode for the hook to call.

## The resurrect hooks (verified against the installed version)

The installed tmux-resurrect (`~/.config/tmux/plugins/tmux-resurrect/`) fires
these hooks (prefix `@resurrect-hook-`):

| hook | fired from | when |
| --- | --- | --- |
| `pre-restore-all` | `restore.sh` | before any tmux state is altered |
| `pre-restore-pane-processes` | `restore.sh` | before running processes are restored |
| `post-restore-all` | `restore.sh` (end) | **after every pane/window is restored** |
| `post-save-layout` | `save.sh` | after the layout file is written (`$1` = file) |
| `post-save-all` | `save.sh` (end) | end of save, before the spinner clears |

The earlier version of this plan assumed resurrect had **no** post-restore hook
and proposed a `sleep 3` heuristic scheduled from `pre-restore-all`. That turned
out to be wrong: `post-restore-all` exists (fires after `restore_all_panes` in
`restore.sh`), so we hook that directly — no sleep, no polling, no race.

## Implementation

### `tmux.conf` (near the resurrect plugin block)

```tmux
set -g @resurrect-hook-post-save-all 'tmux run-shell -b "~/.config/tmux/tmux-session-save >/dev/null 2>&1"'
set -g @resurrect-hook-post-restore-all 'tmux run-shell -b "~/.config/tmux/tmux-session-restore --all >/dev/null 2>&1"'
```

`run-shell -b` backgrounds each so they never block resurrect or glitch its
spinner. Output is redirected because the scripts also print a tmux
`display-message`.

### `tmux-session-restore --all` (non-interactive mode)

The per-row restore loop and the reporting were factored out of the fzf branch
into `restore_rows()` (reads rows on stdin). Two callers:

- `main()` — the interactive `prefix + P` path: builds the fzf menu, pipes the
  selection into `restore_rows`.
- `restore_all()` — the hook path (`--all` / `-a`): feeds **every** row of
  `sessions.tsv` into `restore_rows`, no fzf.

The entrypoint dispatches: `--all|-a → restore_all`, anything else → `main`.
(The whole file is guarded by `if [ "${BASH_SOURCE[0]}" = "$0" ]` so the bats
tests can source it and call the functions directly.)

### Idempotency / double-restore guard

No extra sentinel was needed. `restore_one` only targets panes whose
`@wt_session` is **empty** (`$4==""` in the `list-panes` match) and guards
already-`CLAIMED` panes, so:

- running restore a second time resumes nothing (every pane is now tagged), and
- a pane that still carries a stale tag is never *reused* — the row falls through
  to a fresh `new-window`, so the session is still restored, just not on top of a
  mismatched pane.

Covered by the bats tests `restore_all does not re-resume a pane that already
carries a session id` and the targeting tests.

## Continuum interaction

- `@continuum-restore 'on'` → resurrect auto-restores on tmux server start, so
  `post-restore-all` fires automatically on boot and agents come back on their
  own after a crash/reboot. This is the headline win.
- `@continuum-save 'on'` → `post-save-all` keeps `sessions.tsv` continuously
  fresh, so an auto-restore always has a recent snapshot.

Neither continuum option is enabled by default in this config; enable both for
fully hands-off persistence. Tradeoff: a `claude --resume` runs for every tagged
window on each restore.

## Verification

1. **Save hook:** open 2-3 agent windows, `prefix + C-s` → `sessions.tsv` is
   refreshed (mtime + rows), no spinner glitch.
2. **Restore hook:** `tmux kill-server`; start tmux; `prefix + C-r` → after the
   layout restores, agents auto-resume into their windows; two same-dir windows
   resume *different* sessions.
3. **No double-resume:** `prefix + C-r` twice → the second run resumes nothing,
   no stray empty windows.
4. **Stale:** delete one `<id>.jsonl` → auto-restore skips that row, others
   resume.
5. **Manual path intact:** `prefix + P` still shows the fzf selector.

Unit coverage: `tests/test_session_restore.bats` exercises `restore_all` across
the live / stale / no-file / already-tagged cases with a stubbed tmux.

## Limitations

- claude = exact per-window resume; codex = best-effort (`resume --last`), since
  codex can't choose its session id at launch.
- Only sessions tagged with `@wt_session` are saved/restored; a session started
  before the tagging mechanism existed must be relaunched (or retro-tagged via
  `tmux-session-migrate`) to be captured.
- Terminal scrollback is only recovered if resurrect's
  `@resurrect-capture-pane-contents 'on'` is enabled (orthogonal add-on).
