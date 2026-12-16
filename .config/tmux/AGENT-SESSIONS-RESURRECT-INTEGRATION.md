# Plan: auto-save/restore agent sessions via tmux-resurrect hooks

## Goal

Today agent (claude/codex) session save and restore are **manual**: `prefix + S`
(`tmux-session-save`) and `prefix + P` (`tmux-session-restore`). tmux-resurrect saves and
restores the window layout automatically on `prefix + C-s` / `prefix + C-r` (and, if
`@continuum-save` is on, periodically), but it does **not** know about agent sessions.

This plan wires the two existing scripts into resurrect's hooks so that:

- when resurrect saves, agent sessions are snapshotted in the same action, and
- when resurrect restores, agent sessions are resumed into the restored windows —

with no extra keypress. The manual `prefix + S` / `prefix + P` binds stay as an escape
hatch and for the migration workflow.

## Why this is clean to add

The hard parts are already solved and shipped on this branch:

- `tmux-session-save` is a standalone, idempotent snapshot (writes
  `${XDG_DATA_HOME:-~/.local/share}/tmux/tmux-worktree/sessions.tsv`, keeps a `.bak`).
- `tmux-session-restore` already **matches saved rows to resurrect-restored windows** by
  `session_name + window_index` (not window name, which the agent rewrites to "claude"),
  reuses those windows instead of spawning duplicates, and has a `CLAIMED` guard so two
  rows never resume into the same pane. It also skips stale claude sessions.
- Panes are tagged with `@wt_agent` / `@wt_session` at launch (worktree `open_window`,
  the `claude` wrapper) and retroactively by `tmux-session-migrate`.

So integration is mostly "call these scripts from the right hook at the right moment,"
plus making restore non-interactive when driven by a hook.

## The four resurrect hooks (verified)

From `tmux-resurrect/docs/hooks.md`:

1. `@resurrect-hook-post-save-layout` — after sessions/panes/windows saved; state file as `$1`.
2. `@resurrect-hook-post-save-all` — end of save, right before the spinner turns off.
3. `@resurrect-hook-pre-restore-all` — before any tmux state is altered.
4. `@resurrect-hook-pre-restore-pane-processes` — before running processes are restored.

Resurrect has **no post-restore-all hook**, which is the crux of the restore timing problem
below.

## Design

### Save side (straightforward)

Hook `tmux-session-save` onto `@resurrect-hook-post-save-all` in `tmux.conf`:

```tmux
set -g @resurrect-hook-post-save-all '~/.config/tmux/tmux-session-save >/dev/null 2>&1'
```

Every resurrect save (manual `C-s` or continuum-timed) now also refreshes
`sessions.tsv`. No script change needed — `tmux-session-save` already prints to a tmux
message, which is harmless; redirect its stdout so it doesn't interfere with the spinner.

### Restore side (needs care — timing + non-interactive)

Two problems:

1. **No post-restore hook exists.** The only restore hooks fire *before* windows/processes
   are restored. We must resume agents *after* resurrect has recreated the windows,
   otherwise `tmux-session-restore`'s window matching finds nothing and creates its own.

2. **`tmux-session-restore` is interactive** (fzf multi-select). A hook can't block on fzf.

Recommended approach — **deferred self-scheduling from `pre-restore-all`**:

- Add a non-interactive mode to `tmux-session-restore`, e.g. `tmux-session-restore --all`
  (or an env flag `WT_RESTORE_NONINTERACTIVE=1`) that skips fzf and restores **every** row
  in `sessions.tsv` (the fzf default is already "all selected", so factor the restore loop
  out of the fzf branch and call it directly).
- From `@resurrect-hook-pre-restore-all`, schedule the non-interactive restore to run a few
  seconds later, after resurrect finishes, via a detached waiter:

  ```tmux
  set -g @resurrect-hook-pre-restore-all \
    'tmux run-shell -b "sleep 3 && ~/.config/tmux/tmux-session-restore --all >/dev/null 2>&1"'
  ```

  `run-shell -b` backgrounds it so it doesn't block resurrect; the `sleep` lets resurrect
  finish recreating windows/panes first. Because restore matches on
  `session_name + window_index` and only targets panes with an empty `@wt_session`, running
  it after the layout exists means it resumes into the right windows.

  A fixed `sleep` is a heuristic. A more robust variant polls for resurrect completion
  (e.g. until the expected window count from the state file is present, or until
  `@resurrect-restoring` — if resurrect sets such a marker — clears) before resuming. Decide
  at implementation time; start with the sleep and harden if races appear with large layouts.

### Idempotency / double-restore guard

`tmux-session-restore` already only resumes into panes whose `@wt_session` is empty and
guards claimed panes, so re-running it is close to safe. For the hook path, also guard
against resuming the same session twice across a save→restore→manual-restore sequence. Two
options:

- have `--all` skip rows whose target pane already carries the matching `@wt_session`, or
- write a one-shot sentinel (e.g. touch `$SAVE_DIR/.restored` keyed by resurrect state file
  mtime) so an accidental second hook firing is a no-op.

## Config / continuum interaction

- If `@continuum-restore 'on'` is set, resurrect auto-restores on tmux server start, so the
  `pre-restore-all` hook fires automatically on boot → agents come back on their own after a
  crash/reboot. Document this as the headline win.
- If `@continuum-save 'on'` is set, `post-save-all` keeps `sessions.tsv` continuously fresh,
  so an auto-restore always has a recent snapshot. Recommend enabling both for full
  auto-persistence; call out the tradeoff (claude resumes run on every restore).

## Files to touch

- `~/.config/tmux/tmux-session-restore` — add non-interactive `--all` mode: factor the
  per-row restore loop out so it can run without fzf; keep fzf as the default (manual) path.
- `~/.config/tmux/tmux.conf` — add the two `@resurrect-hook-*` lines near the resurrect
  plugin block (~line 45) / the agent-session binds (~line 96-99). Keep manual `S`/`P` binds.
- (Optional) `~/.config/tmux/tmux-session-save` — add a quiet/`--hook` flag if the tmux
  message during save is noisy; otherwise just redirect output in the hook.

## Reuse

- `restore_one()` and the `session_name + window_index` matching + `CLAIMED` guard in
  `tmux-session-restore` — already written and tested; just call them non-interactively.
- `tmux-session-save`'s snapshot logic — no changes beyond output redirection.
- Tagging (`@wt_agent`/`@wt_session`) from `open_window`, the `claude` wrapper, and
  `tmux-session-migrate` — the whole mechanism this integration rides on.

## Verification

1. **Save hook:** set `@resurrect-hook-post-save-all`, open 2-3 agent windows, `prefix + C-s`
   → `sessions.tsv` is refreshed (check mtime + rows). No spinner glitch.
2. **Restore hook (manual):** `tmux kill-server`; start tmux; `prefix + C-r` → after the
   layout restores, agents auto-resume into their windows within the `sleep` window; two
   same-dir windows resume *different* sessions.
3. **Restore hook (continuum):** enable `@continuum-restore 'on'`, `tmux kill-server`,
   start tmux → layout + agents both come back with no keypress.
4. **No duplicates / no double-resume:** run `prefix + C-r` twice; the second run resumes
   nothing (panes already tagged). No stray empty windows.
5. **Stale:** delete one `<id>.jsonl`; auto-restore skips that row, others resume.
6. **Manual path intact:** `prefix + P` still shows the fzf selector and restores a subset.

## Limitations to carry forward

- claude = exact per-window resume; codex = best-effort (`resume --last`).
- Fixed-`sleep` restore timing may race on very large layouts — harden to a poll if needed.
- Resurrect has no post-restore hook, so restore timing is inherently a "fire-and-wait"
  heuristic rather than an event.
