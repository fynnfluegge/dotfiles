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
# args: session window-name window-index dir agent sid [pane-index] [quit]
# Each pane gets its own tty, with the agent running on it unless "quit" is given.
PANE_N=0
pane_row() {
    PANE_N=$((PANE_N + 1))
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t/dev/ttys%s\n' \
        "$1" "$2" "$3" "$4" "${5:--}" "${6:--}" "${7:-1}" "$PANE_N" >>"$PANES_FIXTURE"
    [ -z "$5" ] || [ "$8" = quit ] || agent_proc "ttys$PANE_N" "${AGENT_ETIME:-01:00:00}" "$5"
}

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

# --- save: agents that were quit --------------------------------------------

@test "save ignores a tagged pane whose agent is no longer running" {
    make_transcript "$FAKE_HOME" "aaaa-1111"
    pane_row home zsh 2 "$FAKE_HOME" claude aaaa-1111 1 quit
    pane_row home zsh 3 "$FAKE_HOME" codex "" 1 quit
    run run_save
    [ "$status" -eq 0 ]
    [ ! -s "$SAVE_FILE" ]
}

# --- save: backfill never takes another pane's conversation -----------------

@test "save does not backfill a pane with the id tagged on a LATER pane" {
    make_transcript "$FAKE_HOME" "tagged-1111"
    pane_row home claude 2 "$FAKE_HOME" claude ""
    pane_row home claude 3 "$FAKE_HOME" claude tagged-1111
    run run_save
    [ "$(grep -c tagged-1111 "$SAVE_FILE")" -eq 1 ]
    grep -q "^home	claude	3	.*tagged-1111" "$SAVE_FILE"
}

@test "save backfills from the next unused transcript when the newest is taken" {
    make_transcript "$FAKE_HOME" "other-1111"
    touch -t 202001010000 "$(find "$FAKE_HOME/.claude" -name other-1111.jsonl)"
    make_transcript "$FAKE_HOME" "tagged-2222"
    pane_row home claude 2 "$FAKE_HOME" claude ""
    pane_row home claude 3 "$FAKE_HOME" claude tagged-2222
    run run_save
    grep -q "^home	claude	2	.*other-1111" "$SAVE_FILE"
}

@test "save does not give a brand-new session an old conversation" {
    make_transcript "$FAKE_HOME" "old-1111"
    touch -t 202001010000 "$(find "$FAKE_HOME/.claude" -name old-1111.jsonl)"
    AGENT_ETIME=05:00
    pane_row home claude 2 "$FAKE_HOME" claude new-without-transcript
    run run_save
    [[ "$output" == *"skipped 1"* ]]
    [ ! -s "$SAVE_FILE" ]
}

# --- save: odd directories, pane index --------------------------------------

@test "save finds transcripts of a directory with underscores and spaces" {
    make_transcript "/tmp/my_project v2" "aaaa-1111"
    pane_row home claude 2 "/tmp/my_project v2" claude aaaa-1111
    run run_save
    grep -q "my_project v2	claude	aaaa-1111" "$SAVE_FILE"
}

@test "save records the pane index, also for codex (which has no session id)" {
    pane_row home codex 2 "$FAKE_HOME" codex "" 3
    run run_save
    [ "$(cat "$SAVE_FILE")" = "home	codex	2	$FAKE_HOME	codex	-	3" ]
}

# --- save: a snapshot that wasn't restored yet survives ----------------------

old_snapshot() { # snapshot written before the current tmux server started
    mkdir -p "$(dirname "$SAVE_FILE")"
    echo "precious" >"$SAVE_FILE"
    touch -t 202001010000 "$SAVE_FILE"
    date +%s >"$TEST_TMP/server_start"
}

@test "save with no agents keeps the snapshot from before a restart" {
    old_snapshot
    run run_save
    run run_save
    [ "$status" -eq 0 ]
    [ "$(cat "$SAVE_FILE")" = precious ]
}

@test "save keeps the pre-restart snapshot as .bak, also when saving twice" {
    old_snapshot
    # file times have second resolution: put the server start clearly in the past
    echo $(($(date +%s) - 60)) >"$TEST_TMP/server_start"
    make_transcript "$FAKE_HOME" "aaaa-1111"
    pane_row home claude 2 "$FAKE_HOME" claude aaaa-1111
    run run_save
    run run_save
    [ "$(cat "$SAVE_FILE.bak")" = precious ]
    grep -q aaaa-1111 "$SAVE_FILE"
}

@test "save empties the snapshot when all agents of THIS server were quit" {
    mkdir -p "$(dirname "$SAVE_FILE")"
    echo "home	claude	2	/x	claude	gone	1" >"$SAVE_FILE"
    echo $(($(date +%s) - 60)) >"$TEST_TMP/server_start"
    run run_save
    [ ! -s "$SAVE_FILE" ]
}

# --- save: claude's own record of the running session ------------------------

@test "save prefers the recorded session over a missing or outdated tag" {
    make_transcript "$FAKE_HOME" "real-1111"
    touch -t 202001010000 "$(find "$FAKE_HOME/.claude" -name real-1111.jsonl)"
    make_transcript "$FAKE_HOME" "newer-2222"
    pane_row home claude 2 "$FAKE_HOME" claude newer-2222
    session_record 1001 real-1111
    run run_save
    grep -q "real-1111" "$SAVE_FILE"
    lacks -q "newer-2222" "$SAVE_FILE"
}

@test "save doesn't guess when the recorded session has no transcript yet" {
    make_transcript "$FAKE_HOME" "other-1111"
    pane_row home claude 2 "$FAKE_HOME" claude ""
    session_record 1001 brand-new
    run run_save
    [[ "$output" == *"skipped 1"* ]]
    [ ! -s "$SAVE_FILE" ]
}
