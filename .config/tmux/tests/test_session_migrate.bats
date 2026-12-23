#!/usr/bin/env bats
# Tests for tmux-session-migrate — retroactively tagging running claude panes.
# Driven via --dry-run so we assert the PLAN (deterministic, no tmux writes needed).
# tmux list-panes is answered from a fixture of (pane_id, cwd, command, @wt_session).

load helpers

setup() {
    setup_sandbox
    # migrate reads ~/.claude/projects under HOME
}
teardown() { teardown_sandbox; }

# fixture row for migrate's 4-field -F: pane_id, cwd, command, @wt_session
mpane() { printf '%s\t%s\t%s\t%s\n' "$@" >>"$PANES_FIXTURE"; }

run_migrate_dry() { HOME="$FAKE_HOME" "$SCRIPTS/tmux-session-migrate" --dry-run; }

@test "dry-run plans an untagged running claude pane to its newest transcript" {
    make_transcript "$FAKE_HOME" "sess-aaaa"
    mpane %1 "$FAKE_HOME" claude ""
    run run_migrate_dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"plan"* ]]
    [[ "$output" == *"sess-aaaa"* ]]
}

@test "dry-run tags nothing (no set-option calls logged)" {
    make_transcript "$FAKE_HOME" "sess-aaaa"
    mpane %1 "$FAKE_HOME" claude ""
    run run_migrate_dry
    # the tmux stub logs set-option to setopts.log; dry-run must not write any
    [ ! -f "$TEST_TMP/setopts.log" ] || ! grep -q "@wt_session" "$TEST_TMP/setopts.log"
}

@test "dry-run assigns two same-dir panes two DIFFERENT newest transcripts" {
    make_transcript "$FAKE_HOME" "old-1111"
    sleep 1
    make_transcript "$FAKE_HOME" "new-2222"
    mpane %1 "$FAKE_HOME" claude ""
    mpane %2 "$FAKE_HOME" claude ""
    run run_migrate_dry
    # both ids appear, each once — no collision
    [[ "$output" == *"new-2222"* ]]
    [[ "$output" == *"old-1111"* ]]
}

@test "dry-run skips a pane already correctly tagged" {
    make_transcript "$FAKE_HOME" "sess-aaaa"
    mpane %1 "$FAKE_HOME" claude sess-aaaa
    run run_migrate_dry
    [[ "$output" == *"skip"* ]]
}

@test "no running claude panes -> clean no-op message" {
    mpane %1 "$FAKE_HOME" zsh ""   # not claude
    run run_migrate_dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"no running claude panes"* ]]
}
