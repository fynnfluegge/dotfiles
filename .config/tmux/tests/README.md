# tmux-worktree tests

Unit + integration tests for `tmux-worktree` in `../` (one dir up).

## Run

```sh
brew install bats-core        # one-time
tests/run.sh                  # all tests
tests/run.sh test_worktree    # one file
```

## How it works

Each test runs in an isolated sandbox (`helpers.bash`):

- **Stubbed `tmux`** on `PATH` — records every call to a log, so nothing touches your
  real tmux server.
- **Fake `$HOME`**, so nothing reads or writes your real files.
- **Throwaway git repo** mirroring the real layout (root off `main`, `main`
  remote-only, a remote PR branch) for the worktree-creation paths.

The script guards its entrypoint (`if [ "${BASH_SOURCE[0]}" = "$0" ]`), so the
suite sources it to call individual functions directly.

## Coverage

| Area | File |
| --- | --- |
| Branch resolution, unique naming, worktree create/remove, linked `node_modules`, nothing lost on remove | `test_worktree.bats` |
