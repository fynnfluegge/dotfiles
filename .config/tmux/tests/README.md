# tmux-worktree / agent-session tests

Unit + integration tests for the tmux scripts in `../` (one dir up):
`tmux-worktree`, `tmux-session-save`, `tmux-session-restore`,
`tmux-session-migrate`, and the `tmux-session-tag` plugin hook.

## Run

```sh
brew install bats-core        # one-time
tests/run.sh                  # all tests
tests/run.sh test_worktree    # one file
```

## How it works

Each test runs in an isolated sandbox (`helpers.bash`):

- **Stubbed `tmux`** on `PATH` — records every call to a log and answers
  `list-panes` from a per-test fixture, so nothing touches your real tmux server.
- **Stubbed `ps`** — running agents come from a per-test process list.
- **Fake `$HOME`** with `~/.claude/projects/<enc>/<id>.jsonl` transcripts, so
  session-id lookups are sandboxed.
- **Throwaway git repo** mirroring the real layout (root off `main`, `main`
  remote-only, a remote PR branch) for the worktree-creation paths.

The scripts guard their entrypoints (`if [ "${BASH_SOURCE[0]}" = "$0" ]`), so the
suite sources them to call individual functions directly.

## Coverage

| Area | File |
| --- | --- |
| Branch resolution, unique naming, worktree create/remove, linked `node_modules`, nothing lost on remove | `test_worktree.bats` |
| save: capture / skip-empty / backfill empty+stale / codex / no-dup / quit agents / unrestored snapshot | `test_session_save.bats` |
| restore: targeting by session+window+pane, shell check, re-run, stale-check, re-tag, codex, menu marks | `test_session_restore.bats` |
| migrate: dry-run plan, recorded session, recency guess, skip-tagged, no-op | `test_session_migrate.bats` |
| plugin hooks: tag on start, clear on end, ignore nested claude | `test_plugin_hook.bats` |
