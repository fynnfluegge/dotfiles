#!/usr/bin/env bats
# Tests for tmux-session-save / -restore / -migrate. These scripts run top-level,
# so we drive them as commands with a stubbed `tmux` (list-panes answered from a
# fixture) and a fake HOME holding ~/.claude/projects transcripts.

load helpers

setup() {
    setup_sandbox
    export XDG_DATA_HOME="$TEST_TMP/xdg"   # save file lands here, not your real one
    SAVE_FILE="$XDG_DATA_HOME/tmux/tmux-worktree/sessions.tsv"
}
teardown() { teardown_sandbox; }

# helper: write a list-panes fixture row (tab-separated, matching save's -F)
pane_row() { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$@" >>"$PANES_FIXTURE"; }

run_save() { HOME="$FAKE_HOME" XDG_DATA_HOME="$XDG_DATA_HOME" "$SCRIPTS/tmux-session-save"; }

# --- save: captures a tagged claude pane with a real transcript ------------

@test "save records a tagged claude pane whose transcript exists" {
    make_transcript "$FAKE_HOME" "aaaa-1111"
    pane_row home claude 2 "$FAKE_HOME" claude aaaa-1111
    run run_save
    [ "$status" -eq 0 ]
    run cat "$SAVE_FILE"
    [[ "$output" == *"home	claude	2	$FAKE_HOME	claude	aaaa-1111"* ]]
}

# --- save: skips a tagged pane with NO transcript (unrestorable) -----------

@test "save skips a claude pane whose transcript does not exist" {
    pane_row home claude 2 "$FAKE_HOME" claude ghost-0000
    run run_save
    [ "$status" -eq 0 ]
    # nothing written, and the summary mentions a skip
    [ ! -s "$SAVE_FILE" ]
    [[ "$output" == *"skipped"* ]]
}

# --- save: backfills an EMPTY tag from the newest transcript ---------------

@test "save backfills an empty @wt_session from the newest transcript" {
    make_transcript "$FAKE_HOME" "old-1111"
    sleep 1
    make_transcript "$FAKE_HOME" "new-2222"   # newest
    pane_row home claude 2 "$FAKE_HOME" claude ""   # tagged agent, empty id
    run run_save
    run cat "$SAVE_FILE"
    [[ "$output" == *"new-2222"* ]]
}

# --- save: backfills a STALE tag (tagged id has no transcript) -------------
# This is the compaction bug: pane carries a phantom id, the live transcript is
# under a different id in the same cwd. save must record the live one.

@test "save backfills a stale @wt_session to the newest live transcript" {
    make_transcript "$FAKE_HOME" "live-9999"
    pane_row home claude 2 "$FAKE_HOME" claude phantom-id-no-file
    run run_save
    run cat "$SAVE_FILE"
    [[ "$output" == *"live-9999"* ]]
    [[ "$output" != *"phantom-id-no-file"* ]]
}

# --- save: two untagged same-cwd panes don't grab the same id --------------

@test "save does not assign the same transcript to two untagged same-cwd panes" {
    make_transcript "$FAKE_HOME" "only-1111"
    pane_row home claude 2 "$FAKE_HOME" claude ""
    pane_row home claude 3 "$FAKE_HOME" claude ""
    run run_save
    run cat "$SAVE_FILE"
    # exactly one row gets only-1111; the other is skipped (no second transcript)
    local n; n=$(grep -c only-1111 "$SAVE_FILE")
    [ "$n" -eq 1 ]
}

# --- save: non-claude agent (codex) kept even without a transcript ---------

@test "save keeps a codex pane without requiring a transcript" {
    pane_row home codex 2 "$FAKE_HOME" codex ""
    run run_save
    run cat "$SAVE_FILE"
    [[ "$output" == *"codex"* ]]
}

# --- save: pane with no agent tag is ignored -------------------------------

@test "save ignores panes without an agent tag" {
    pane_row home zsh 1 "$FAKE_HOME" "" ""
    run run_save
    [ ! -s "$SAVE_FILE" ]
}
