#!/usr/bin/env bats
# Tests for ~/.config/tmux/tmux-worktree — branch resolution, naming, worktree
# create/remove. Sources the script (dispatch is guarded) to call functions directly.

load helpers

setup() {
    setup_sandbox
    # source the script under test; HOME is fake so any ~/.claude lookups are sandboxed
    HOME="$FAKE_HOME" source "$SCRIPTS/tmux-worktree"
}
teardown() { teardown_sandbox; }

# --- pure: worktree_path (folder layout + slash->dash) ---------------------

@test "worktree_path uses TMUX_WT_ROOT and slugs branch slashes" {
    TMUX_WT_ROOT=/wt
    run worktree_path /x/y/proj feat/a
    [ "$status" -eq 0 ]
    [ "$output" = "/wt/proj/feat-a" ]
}

@test "worktree_path falls back to <repo>.worktrees when no root set" {
    TMUX_WT_ROOT=""
    run worktree_path /x/y/proj feat/a
    [ "$output" = "/x/y/proj.worktrees/feat-a" ]
}

# --- pure: enc_dir-style encoding is consistent across scripts -------------

@test "branch slug collapses nested slashes to dashes" {
    TMUX_WT_ROOT=/wt
    run worktree_path /r/proj feature/sub/thing
    [ "$output" = "/wt/proj/feature-sub-thing" ]
}

# --- unique_branch: never collides, derives <base>-<rand> ------------------

@test "unique_branch returns the base-rand form and a free name" {
    make_repo
    run unique_branch "$REPO" main
    [ "$status" -eq 0 ]
    [[ "$output" =~ ^main-[a-z0-9]+$ ]]
    # the name must not already be a branch
    run git -C "$REPO" show-ref -q --verify "refs/heads/$output"
    [ "$status" -ne 0 ]
}

@test "unique_branch avoids an existing branch of the same stem" {
    make_repo
    git -C "$REPO" branch main-aaaa
    # force rand to collide once by seeding many; just assert output != existing
    run unique_branch "$REPO" main
    [ "$output" != "main-aaaa" ]
    [[ "$output" =~ ^main-[a-z0-9]+$ ]]
}

# --- cmd_new mode resolution via real git worktree creation ----------------
# We stub open_window so no tmux is needed; cmd_new still does all git work.

stub_open_window() { open_window() { echo "open_window $*" >"$TEST_TMP/open.log"; }; }

@test "new from default branch (remote-only main) creates a unique branch, no bare main" {
    make_repo
    stub_open_window
    cd "$REPO"
    run env TMUX_WT_ROOT="$TEST_TMP/wt" TMUX_WT_AGENT=shell bash -c "
        source '$SCRIPTS/tmux-worktree'
        open_window() { :; }
        cmd_new main"
    [ "$status" -eq 0 ]
    # a main-<rand> worktree exists, and there is NO bare 'main' branch
    run git -C "$REPO" branch --format='%(refname:short)'
    [[ "$output" =~ main-[a-z0-9]+ ]]
    lacks -qx main <<<"$output"
}

@test "new default branch twice yields two distinct worktrees" {
    make_repo
    cd "$REPO"
    for i in 1 2; do
        env TMUX_WT_ROOT="$TEST_TMP/wt" TMUX_WT_AGENT=shell bash -c "
            source '$SCRIPTS/tmux-worktree'; open_window() { :; }; cmd_new main" >/dev/null
    done
    run git -C "$REPO" worktree list
    local n; n=$(git -C "$REPO" worktree list | grep -c 'main-')
    [ "$n" -eq 2 ]
}

@test "new non-default remote branch is checked out tracking its remote (real name)" {
    make_repo
    cd "$REPO"
    env TMUX_WT_ROOT="$TEST_TMP/wt" TMUX_WT_AGENT=shell bash -c "
        source '$SCRIPTS/tmux-worktree'; open_window() { :; }; cmd_new feature-pr" >/dev/null
    # local branch feature-pr exists with the exact name (no suffix)
    run git -C "$REPO" show-ref -q --verify refs/heads/feature-pr
    [ "$status" -eq 0 ]
    # and it tracks origin/feature-pr
    run git -C "$REPO" rev-parse --abbrev-ref feature-pr@{upstream}
    [ "$output" = "origin/feature-pr" ]
}

@test "new brand-new name is created exactly, repeat gets a unique suffix" {
    make_repo
    cd "$REPO"
    env TMUX_WT_ROOT="$TEST_TMP/wt" TMUX_WT_AGENT=shell bash -c "
        source '$SCRIPTS/tmux-worktree'; open_window() { :; }; cmd_new experiment" >/dev/null
    run git -C "$REPO" show-ref -q --verify refs/heads/experiment
    [ "$status" -eq 0 ]
    env TMUX_WT_ROOT="$TEST_TMP/wt" TMUX_WT_AGENT=shell bash -c "
        source '$SCRIPTS/tmux-worktree'; open_window() { :; }; cmd_new experiment" >/dev/null
    run git -C "$REPO" branch --format='%(refname:short)'
    [[ "$output" =~ experiment-[a-z0-9]+ ]]
}

# --- removal: _do_remove deletes worktree and prunes a merged branch -------

@test "_do_remove removes the worktree and deletes the (merged) branch" {
    make_repo
    cd "$REPO"
    env TMUX_WT_ROOT="$TEST_TMP/wt" TMUX_WT_AGENT=shell bash -c "
        source '$SCRIPTS/tmux-worktree'; open_window() { :; }; cmd_new experiment" >/dev/null
    local wt="$TEST_TMP/wt/repo/experiment"
    [ -d "$wt" ]
    run env HOME="$FAKE_HOME" bash -c "
        source '$SCRIPTS/tmux-worktree'; cmd_do_remove '$REPO' '$wt' experiment"
    [ "$status" -eq 0 ]
    [ ! -d "$wt" ]
    run git -C "$REPO" show-ref -q --verify refs/heads/experiment
    [ "$status" -ne 0 ]   # branch pruned
}

# --- removal: nothing is lost without an explicit choice --------------------

make_worktree() { # worktree "wt" on branch experiment
    make_repo
    WT="$(cd "$TEST_TMP" && pwd -P)/wt"
    git -C "$REPO" worktree add -q --no-track -b experiment "$WT" origin/main
}
commit_in() { git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$2"; }

# cmd_remove finds the worktree through the window's @wt_path
run_remove() { # args for cmd_remove
    tmux() { case "$1 $2" in "show-options -wqv") echo "$WT" ;; *) command tmux "$@" ;; esac; }
    export TMPDIR="$TEST_TMP"
    run cmd_remove --window @5 "$@"
}

@test "remove: clean worktree preselects Remove" {
    make_worktree
    run_remove
    [ "$status" -eq 0 ]
    grep -q -- "display-menu .*-C 1 .*Remove worktree r " "$TMUX_LOG"
    lacks -q "discard" "$TMUX_LOG"
}

@test "remove: uncommitted changes are in the menu and Cancel is preselected" {
    make_worktree
    echo work >"$WT/new-file"
    run_remove
    grep -q -- "display-menu .*-C 0 .* -- -⚠ 1 uncommitted change(s) will be DELETED.*Cancel q .*Discard changes" "$TMUX_LOG"
}

@test "remove -y refuses uncommitted changes unless --force is given" {
    make_worktree
    echo work >"$WT/new-file"
    run_remove -y
    [ "$status" -ne 0 ]
    lacks -q "_confirm_remove" "$TMUX_LOG"
    run_remove -y --force
    [ "$status" -eq 0 ]
    grep -q "_confirm_remove .* discard" "$TMUX_LOG"
}

@test "remove refuses a locked worktree before opening the menu" {
    make_worktree
    git -C "$REPO" worktree lock "$WT"
    run_remove
    [ "$status" -ne 0 ]
    [[ "$output" == *"locked"* ]]
    lacks -q "display-menu" "$TMUX_LOG"
}

@test "_do_remove keeps a worktree that became dirty after the menu opened" {
    make_worktree
    echo work >"$WT/new-file"
    run cmd_do_remove "$REPO" "$WT" experiment
    [ "$status" -ne 0 ]
    [ -f "$WT/new-file" ]
    run cmd_do_remove "$REPO" "$WT" experiment discard
    [ "$status" -eq 0 ]
    [ ! -e "$WT" ]
}

@test "_do_remove keeps commits of a detached HEAD on a rescue branch" {
    make_worktree
    git -C "$WT" checkout -q --detach
    commit_in "$WT" "detached work"
    local sha; sha=$(git -C "$WT" rev-parse HEAD)
    run cmd_do_remove "$REPO" "$WT" ""
    [ "$status" -eq 0 ]
    [ ! -e "$WT" ]
    [[ "$(git -C "$REPO" branch --contains "$sha")" == *rescue-* ]]
}

@test "_do_remove keeps an unmerged branch" {
    make_worktree
    commit_in "$WT" "unmerged work"
    run cmd_do_remove "$REPO" "$WT" experiment
    [ "$status" -eq 0 ]
    git -C "$REPO" show-ref -q --verify refs/heads/experiment
}

@test "_confirm_remove closes the window only if git removed the worktree" {
    make_worktree
    echo work >"$WT/new-file"
    printf '%s\n' @5 "$WT" "$REPO" experiment >"$TEST_TMP/meta"
    run cmd_confirm_remove "$TEST_TMP/meta"
    [ "$status" -ne 0 ]
    lacks -q "kill-window" "$TMUX_LOG"
    printf '%s\n' @5 "$WT" "$REPO" experiment >"$TEST_TMP/meta"
    run cmd_confirm_remove "$TEST_TMP/meta" discard
    [ "$status" -eq 0 ]
    grep -q "kill-window -t @5" "$TMUX_LOG"
}

@test "scan_worktree counts initialised submodules" {
    make_worktree
    git init -q "$TEST_TMP/sub" && commit_in "$TEST_TMP/sub" init
    git -C "$WT" -c protocol.file.allow=always submodule --quiet add "$TEST_TMP/sub" sub
    git -C "$WT" -c user.name=t -c user.email=t@t commit -q -m "add sub"
    run scan_worktree "$WT"
    [ "$output" = "0 1 1" ]
    # git refuses this one without --force although it is clean
    run cmd_do_remove "$REPO" "$WT" experiment
    [ "$status" -ne 0 ]
    [ -d "$WT" ]
}
