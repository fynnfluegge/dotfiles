#!/usr/bin/env bats
# Tests for tmux-session-migrate — retroactively tagging running claude panes.
# Driven via --dry-run so we assert the PLAN (deterministic, no tmux writes needed).
# tmux list-panes is answered from a fixture plus a process list.

load helpers

setup() {
    setup_sandbox
    # migrate reads ~/.claude/projects under HOME
}
teardown() { teardown_sandbox; }

# fixture row for migrate: pane_id, cwd, command, @wt_session
# (the command runs on the pane's tty; tmux itself is not asked for it)
mpane() {
    printf '%s\t%s\t/dev/ttys%s\t%s\n' "$1" "$2" "${1#%}" "${4:--}" >>"$PANES_FIXTURE"
    agent_proc "ttys${1#%}" 10:00 "$3"
}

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
    [ ! -f "$TEST_TMP/setopts.log" ] || lacks -q "@wt_session" "$TEST_TMP/setopts.log"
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

@test "finds claude however it was started (path, node script, with arguments)" {
    make_transcript "$FAKE_HOME" "id-1"
    make_transcript "$FAKE_HOME" "id-2"
    make_transcript "$FAKE_HOME" "id-3"
    mpane %1 "$FAKE_HOME" "/opt/bin/claude --resume" ""
    mpane %2 "$FAKE_HOME" "node /usr/lib/node_modules/.bin/claude" ""
    mpane %3 "$FAKE_HOME" "claude" ""
    mpane %4 "$FAKE_HOME" "nvim claude" ""      # just a file name
    run run_migrate_dry
    [[ "$output" == *"would tag 3 pane(s)"* ]]
    [[ "$output" != *"%4"* ]]
}

@test "an untagged pane doesn't get the id tagged on a LATER pane" {
    make_transcript "$FAKE_HOME" "tagged-1111"
    mpane %1 "$FAKE_HOME" claude ""
    mpane %2 "$FAKE_HOME" claude tagged-1111
    run run_migrate_dry
    [[ "$output" == *"WARN  %1"* ]]
    [[ "$output" == *"skip  %2"* ]]
}

@test "uses claude's own record of the running session instead of guessing" {
    # %1 runs the OLDER conversation, so guessing by recency would swap the two
    make_transcript "$FAKE_HOME" "old-1111"
    touch -t 202001010000 "$(find "$FAKE_HOME/.claude" -name old-1111.jsonl)"
    make_transcript "$FAKE_HOME" "new-2222"
    mpane %1 "$FAKE_HOME" claude ""
    mpane %2 "$FAKE_HOME" claude ""
    session_record 1001 old-1111
    session_record 1002 new-2222
    run run_migrate_dry
    [[ "$output" == *"plan  %1 "*"-> old-1111"*"plan  %2 "*"-> new-2222"* ]]
    [[ "$output" != *"guess"* ]]
}

@test "marks guesses, and never guesses an id recorded for a later pane" {
    make_transcript "$FAKE_HOME" "other-1111"
    touch -t 202001010000 "$(find "$FAKE_HOME/.claude" -name other-1111.jsonl)"
    make_transcript "$FAKE_HOME" "recorded-2222"
    mpane %1 "$FAKE_HOME" claude ""
    mpane %2 "$FAKE_HOME" claude ""
    session_record 1002 recorded-2222
    run run_migrate_dry
    [[ "$output" == *"plan  %1 "*"-> other-1111  (guess)"* ]]
}

@test "corrects a tag that disagrees with the record" {
    make_transcript "$FAKE_HOME" "wrong-1111"
    make_transcript "$FAKE_HOME" "right-2222"
    mpane %1 "$FAKE_HOME" claude wrong-1111
    session_record 1001 right-2222
    run run_migrate_dry
    [[ "$output" == *"plan  %1 "*"-> right-2222"* ]]
}
