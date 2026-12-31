# tmux-worktree tests

Unit + integration tests for `tmux-worktree` in `../` (one dir up). The tests for saving
and restoring agent sessions are in [claude-tmux-resurrect](https://github.com/fynnfluegge/claude-tmux-resurrect).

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
- **Fake `$HOME`**.
- **Throwaway git repo** mirroring the real layout (root off `main`, `main`
  remote-only, a remote PR branch) for the worktree-creation paths.

The scripts guard their entrypoints (`if [ "${BASH_SOURCE[0]}" = "$0" ]`), so the
suite sources them to call individual functions directly.

## Coverage

| Area | File |
| --- | --- |
| Branch resolution, unique naming, worktree create/remove, linked `node_modules`, nothing lost on remove | `test_worktree.bats` |
