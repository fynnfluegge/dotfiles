#!/usr/bin/env bats
# Tests for tmux-session-restore — targeting, stale-check, re-tag, menu marking,
# and the non-interactive --all path (restore_all/restore_rows) used by the
# resurrect post-restore-all hook. The script's dispatch is guarded by
# `[ "${BASH_SOURCE[0]}" = "$0" ]`, so we source it and call functions directly;
# tmux is stubbed so send-keys / set-option / list-panes are captured, not run.

load helpers

setup() {
    setup_sandbox
    export HOME="$FAKE_HOME"   # so claude_session_file resolves under the sandbox
    source "$SCRIPTS/tmux-session-restore"
    CLAIMED=""; SKIPPED=""
    mkdir -p "$SAVE_DIR"   # so restore_all's SAVE_FILE is writable
}
teardown() { teardown_sandbox; }

# --- claude_session_file: path encoding -----------------------------------

@test "claude_session_file encodes / and . to -" {
    run claude_session_file /Users/me/workspace/value-accelerator-library abc123
    [ "$output" = "$HOME/.claude/projects/-Users-me-workspace-value-accelerator-library/abc123.jsonl" ]
}

# --- restore_one: stale (no transcript) is skipped, not resumed ------------

@test "restore_one skips a claude row whose transcript is missing" {
    run restore_one home claude 2 "$FAKE_HOME" claude ghost-id
    [ "$status" -ne 0 ]              # returns non-zero (not counted as restored)
    # and it did NOT send a resume command
    [ ! -f "$TEST_TMP/setopts.log" ] || ! grep -q ghost-id "$TEST_TMP/setopts.log"
}

@test "restore_one records a skipped stale row in SKIPPED" {
    SKIPPED=""
    restore_one home claude 2 "$FAKE_HOME" claude ghost-id || true
    [[ "$SKIPPED" == *"home:2"* ]]
}

# --- restore_one: live transcript -> builds resume + re-tags ---------------

@test "restore_one resumes a claude row whose transcript exists" {
    make_transcript "$FAKE_HOME" "live-1234"
    # fixture: a pane at session=home window_index=2 with empty @wt_session to target
    printf 'home\t2\t%%5\t\n' >"$PANES_FIXTURE"
    run restore_one home claude 2 "$FAKE_HOME" claude live-1234
    [ "$status" -eq 0 ]
    # it re-tagged the target pane and sent the resume command (captured in tmux log)
    grep -q "send-keys" "$TMUX_LOG"
    grep -q "claude --resume live-1234" "$TMUX_LOG"
}

@test "restore_one re-tags the target pane with the session id" {
    make_transcript "$FAKE_HOME" "live-1234"
    printf 'home\t2\t%%5\t\n' >"$PANES_FIXTURE"
    restore_one home claude 2 "$FAKE_HOME" claude live-1234
    grep -q "@wt_session .*live-1234\|live-1234" "$TEST_TMP/setopts.log"
}

# --- restore_one: targeting by session + window_index ----------------------

@test "restore_one targets the pane matching session + window_index with empty tag" {
    make_transcript "$FAKE_HOME" "live-1234"
    # two panes in 'home': idx 2 (empty tag, should match) and idx 3 (already tagged)
    printf 'home\t2\t%%50\t\nhome\t3\t%%51\tother-id\n' >"$PANES_FIXTURE"
    restore_one home claude 2 "$FAKE_HOME" claude live-1234
    # the resume must go to %50 (idx 2), not %51
    grep -q "send-keys -t %50" "$TMUX_LOG"
    ! grep -q "send-keys -t %51" "$TMUX_LOG"
}

# --- restore_one: codex is best-effort (resume --last), always proceeds ----

@test "restore_one for codex uses resume --last (no transcript needed)" {
    printf 'home\t2\t%%5\t\n' >"$PANES_FIXTURE"
    run restore_one home codex 2 "$FAKE_HOME" codex ""
    [ "$status" -eq 0 ]
    grep -q "codex resume --last" "$TMUX_LOG"
}

# --- menu_line: marks stale claude rows ------------------------------------

@test "menu_line marks a stale claude row with a warning" {
    run menu_line home claude 2 "$FAKE_HOME" claude ghost-id
    [[ "$output" == *"⚠stale"* ]]
}

@test "menu_line does not mark a row whose transcript exists" {
    make_transcript "$FAKE_HOME" "live-1234"
    run menu_line home claude 2 "$FAKE_HOME" claude live-1234
    [[ "$output" != *"stale"* ]]
}

# --- restore_all: non-interactive path (resurrect post-restore-all hook) ----

@test "restore_all resumes every live row in the save file" {
    make_transcript "$FAKE_HOME" "live-aaaa"
    make_transcript "$FAKE_HOME" "live-bbbb"
    # two saved rows, both in the same dir, distinct ids (the hard case)
    printf 'home\twork\t2\t%s\tclaude\tlive-aaaa\n' "$FAKE_HOME" >"$SAVE_FILE"
    printf 'home\twork\t3\t%s\tclaude\tlive-bbbb\n' "$FAKE_HOME" >>"$SAVE_FILE"
    # panes for both window indexes, empty tags so they can be targeted
    printf 'home\t2\t%%50\t\nhome\t3\t%%51\t\n' >"$PANES_FIXTURE"
    run restore_all
    [ "$status" -eq 0 ]
    grep -q "claude --resume live-aaaa" "$TMUX_LOG"
    grep -q "claude --resume live-bbbb" "$TMUX_LOG"
}

@test "restore_all skips stale rows but restores live ones" {
    make_transcript "$FAKE_HOME" "live-aaaa"   # bbbb has no transcript -> stale
    printf 'home\twork\t2\t%s\tclaude\tlive-aaaa\n' "$FAKE_HOME" >"$SAVE_FILE"
    printf 'home\twork\t3\t%s\tclaude\tghost-bbbb\n' "$FAKE_HOME" >>"$SAVE_FILE"
    printf 'home\t2\t%%50\t\nhome\t3\t%%51\t\n' >"$PANES_FIXTURE"
    run restore_all
    [ "$status" -eq 0 ]
    grep -q "claude --resume live-aaaa" "$TMUX_LOG"
    ! grep -q "ghost-bbbb" "$TMUX_LOG"
}

@test "restore_all is a no-op with no save file" {
    rm -f "$SAVE_FILE"
    run restore_all
    [ "$status" -eq 0 ]
    [[ "$output" == *"no saved sessions"* ]]
}

@test "restore_all does not re-resume a pane that already carries a session id" {
    make_transcript "$FAKE_HOME" "live-aaaa"
    printf 'home\twork\t2\t%s\tclaude\tlive-aaaa\n' "$FAKE_HOME" >"$SAVE_FILE"
    # the only matching pane is already tagged -> no empty-tag target -> new-window path
    printf 'home\t2\t%%50\talready-tagged\n' >"$PANES_FIXTURE"
    run restore_all
    [ "$status" -eq 0 ]
    # it should NOT have sent a resume to the already-tagged pane %50
    ! grep -q "send-keys -t %50" "$TMUX_LOG"
}

# --- restore_rows: shared reporting (restored N · skipped M) ----------------

@test "restore_all reports the restored and skipped counts" {
    make_transcript "$FAKE_HOME" "live-aaaa"   # live
    # one live row, one stale row (ghost has no transcript)
    printf 'home\twork\t2\t%s\tclaude\tlive-aaaa\n'  "$FAKE_HOME" >"$SAVE_FILE"
    printf 'home\twork\t3\t%s\tclaude\tghost-bbbb\n' "$FAKE_HOME" >>"$SAVE_FILE"
    printf 'home\t2\t%%50\t\nhome\t3\t%%51\t\n' >"$PANES_FIXTURE"
    run restore_all
    [ "$status" -eq 0 ]
    [[ "$output" == *"restored 1"* ]]
    [[ "$output" == *"skipped 1 stale"* ]]
}
