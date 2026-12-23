#!/usr/bin/env bats
# Tests for the claude SessionStart hook (tmux-session-tag plugin): tag-pane.sh
# tags the pane with $CLAUDE_CODE_SESSION_ID. It's a plain command, so we run it
# with crafted env and assert the tmux set-option calls (captured by the stub).

load helpers

HOOK="$HOME/.claude/skills/tmux-session-tag/scripts/tag-pane.sh"

setup() { setup_sandbox; }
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
    [ ! -f "$TEST_TMP/setopts.log" ] || ! grep -q sess-abcd "$TEST_TMP/setopts.log"
}

@test "hook is a no-op with no session id" {
    run env -u CLAUDE_CODE_SESSION_ID TMUX_PANE=%7 "$HOOK"
    [ "$status" -eq 0 ]
    [ ! -f "$TEST_TMP/setopts.log" ] || [ ! -s "$TEST_TMP/setopts.log" ]
}
