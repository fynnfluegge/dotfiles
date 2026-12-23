#!/usr/bin/env bash

# tag-pane.sh - SessionStart / SessionEnd hook for the tmux-session-tag plugin.
# Tags the tmux pane this Claude session runs in with its exact session id, so
# tmux-session-save/restore can resume each conversation after a tmux-server restart.
# Fires on every start/resume/continue, so it is correct for the interactive
# `--resume` picker and `--continue` too (where the id isn't on the command line).
# Reads the real id from $CLAUDE_CODE_SESSION_ID and the pane from $TMUX_PANE, both
# provided by Claude Code in the hook environment.
#
#   tag-pane.sh          tag the pane (SessionStart)
#   tag-pane.sh --clear  remove this session's tag again (SessionEnd)

[ -n "$TMUX_PANE" ] || exit 0
[ -n "$CLAUDE_CODE_SESSION_ID" ] || exit 0
command -v tmux >/dev/null 2>&1 || exit 0

if [ "$1" = --clear ]; then
    # only our own tag: a nested claude, or a session that has already been replaced
    # by the next one (/clear, /resume), must not remove the current one
    current=$(tmux show-options -pqv -t "$TMUX_PANE" @wt_session 2>/dev/null)
    if [ "$current" = "$CLAUDE_CODE_SESSION_ID" ]; then
        tmux set-option -pu -t "$TMUX_PANE" @wt_session 2>/dev/null
        tmux set-option -pu -t "$TMUX_PANE" @wt_agent 2>/dev/null
    fi
    exit 0
fi

# A claude started by another claude (e.g. `claude -p` in a script the agent runs)
# inherits $TMUX_PANE. The pane belongs to the outer session, so count the claude
# processes above this hook: more than one means we are nested.
claudes=$(ps -A -o pid=,ppid=,args= 2>/dev/null | awk -v pid="$PPID" '
    function base(p) { sub(/^.*\//, "", p); return p }
    {
        name = base($3)
        if (name ~ /^(node|bun|deno|bash|sh)$/) name = base($4)   # script installs
        parent[$1] = $2
        claude[$1] = (name == "claude")
    }
    END { while (pid > 1 && !(pid in seen)) { seen[pid] = 1; n += claude[pid]; pid = parent[pid] } print n + 0 }')
[ "${claudes:-0}" -le 1 ] || exit 0

tmux set-option -p -t "$TMUX_PANE" @wt_agent claude 2>/dev/null
tmux set-option -p -t "$TMUX_PANE" @wt_session "$CLAUDE_CODE_SESSION_ID" 2>/dev/null
exit 0
