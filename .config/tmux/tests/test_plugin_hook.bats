#!/usr/bin/env bats
# Tests for the claude SessionStart hook (tmux-session-tag plugin): tag-pane.sh
# tags the pane with $CLAUDE_CODE_SESSION_ID. It's a plain command, so we run it
# with crafted env and assert the tmux set-option calls (captured by the stub).

load helpers

setup() { setup_sandbox; HOOK="$HOOK_SCRIPT"; }
teardown() { teardown_sandbox; }

run_hook() { TMUX_PANE="$1" CLAUDE_CODE_SESSION_ID="$2" "$HOOK"; }

@test "hook tags the pane with the session id and agent=claude" {
    run run_hook %7 sess-abcd-1234
    [ "$status" -eq 0 ]
    grep -q "set-option .*@wt_session .*sess-abcd-1234" "$TEST_TMP/setopts.log"
    grep -q "set-option .*@wt_agent .*claude" "$TEST_TMP/setopts.log"
}

@test "hook tags the specific pane id it was given" {
    run_hook %42 sess-xyz
    grep -q "%42" "$TEST_TMP/setopts.log"
}

@test "hook is a no-op outside tmux (no TMUX_PANE)" {
    run env -u TMUX_PANE CLAUDE_CODE_SESSION_ID=sess-abcd "$HOOK"
    [ "$status" -eq 0 ]
    [ ! -f "$TEST_TMP/setopts.log" ] || lacks -q sess-abcd "$TEST_TMP/setopts.log"
}

@test "hook is a no-op with no session id" {
    run env -u CLAUDE_CODE_SESSION_ID TMUX_PANE=%7 "$HOOK"
    [ "$status" -eq 0 ]
    [ ! -f "$TEST_TMP/setopts.log" ] || [ ! -s "$TEST_TMP/setopts.log" ]
}

# --- nested claude -----------------------------------------------------------
# A fake `claude` script that runs its arguments, so the hook sees a real process tree.
fake_claude() {
    printf '#!/usr/bin/env bash\n"$@"\nexit $?\n' >"$STUB_BIN/claude"
    chmod +x "$STUB_BIN/claude"
}

@test "hook tags the pane for a claude started from the shell" {
    fake_claude
    TMUX_PANE=%7 CLAUDE_CODE_SESSION_ID=outer "$STUB_BIN/claude" "$HOOK"
    grep -q "@wt_session outer" "$TEST_TMP/setopts.log"
}

@test "hook leaves the pane alone for a claude started by another claude" {
    fake_claude
    TMUX_PANE=%7 CLAUDE_CODE_SESSION_ID=inner "$STUB_BIN/claude" "$STUB_BIN/claude" "$HOOK"
    [ ! -f "$TEST_TMP/setopts.log" ]
}

# --- SessionEnd ----------------------------------------------------------------

@test "--clear removes the tags of its own session" {
    echo sess-1 >"$TEST_TMP/pane_session"
    TMUX_PANE=%7 CLAUDE_CODE_SESSION_ID=sess-1 "$HOOK" --clear
    grep -q -- "-pu -t %7 @wt_session" "$TEST_TMP/setopts.log"
    grep -q -- "-pu -t %7 @wt_agent" "$TEST_TMP/setopts.log"
}

@test "--clear keeps the tags of another session" {
    echo sess-2 >"$TEST_TMP/pane_session"
    TMUX_PANE=%7 CLAUDE_CODE_SESSION_ID=sess-1 "$HOOK" --clear
    [ ! -f "$TEST_TMP/setopts.log" ]
}
