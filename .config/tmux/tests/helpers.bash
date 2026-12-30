#!/usr/bin/env bash
# Shared helpers for the tmux-worktree test suite.
#
# Strategy:
#  - SCRIPTS points at the scripts under test (the dir ABOVE tests/), resolved
#    relative to the test file so this works both in-repo and when the dotfiles
#    are checked out at an arbitrary path (e.g. CI), not only when $HOME is the
#    repo root.
#  - Each test gets an isolated $TEST_TMP: a throwaway git repo, a fake HOME, and a
#    stub bin dir prepended to PATH, so `tmux` is captured instead of touching your
#    real server.

# .config/tmux (parent of tests/). BATS_TEST_DIRNAME is the dir of the .bats file.
SCRIPTS="$(cd "${BATS_TEST_DIRNAME:-$(dirname "${BASH_SOURCE[0]}")}/.." && pwd)"

# --- isolation -------------------------------------------------------------

setup_sandbox() {
    TEST_TMP="$(mktemp -d "${BATS_TMPDIR:-/tmp}/wt-test.XXXXXX")"
    STUB_BIN="$TEST_TMP/bin"
    FAKE_HOME="$TEST_TMP/home"
    TMUX_LOG="$TEST_TMP/tmux-calls.log"
    mkdir -p "$STUB_BIN" "$FAKE_HOME"
    : >"$TMUX_LOG"
    PATH="$STUB_BIN:$PATH"
    install_tmux_stub
}

teardown_sandbox() {
    [ -n "$TEST_TMP" ] && rm -rf "$TEST_TMP"
}

# --- a throwaway git repo mimicking the real layout ------------------------
# root checked out on a non-default branch; `main` exists only as origin/main;
# plus a remote-only feature branch. Matches the real dotfiles worktree setup.
make_repo() {
    local up="$TEST_TMP/up.git" repo="$TEST_TMP/repo"
    git init -q --bare "$up"
    git init -q "$repo"
    git -C "$repo" config commit.gpgsign false
    git -C "$repo" config user.email t@t
    git -C "$repo" config user.name t
    git -C "$repo" commit -q --allow-empty -m init
    git -C "$repo" branch -M main
    git -C "$repo" remote add origin "$up"
    git -C "$repo" push -q origin main
    git -C "$repo" remote set-head origin main
    git -C "$repo" branch feature-pr main
    git -C "$repo" push -q origin feature-pr
    git -C "$repo" branch -q -D feature-pr
    git -C "$repo" checkout -q -b tmux-worktree-windows
    git -C "$repo" branch -q -D main
    REPO="$repo"
}

# --- tmux stub -------------------------------------------------------------
# Records every call and returns success.
install_tmux_stub() {
    cat >"$STUB_BIN/tmux" <<STUB
#!/usr/bin/env bash
echo "\$*" >>"$TMUX_LOG"
case "\$1" in
    new-window|new-session) echo %99 ;;   # -P -F '#{pane_id}'
esac
exit 0
STUB
    chmod +x "$STUB_BIN/tmux"
}

# Assert that grep finds nothing. Use this, not `! grep`: bats ignores the result of a
# negated command unless it is the last one of the test.
lacks() { # <grep args>
    ! grep "$@" 2>/dev/null
}
