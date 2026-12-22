#!/usr/bin/env bash

# tag-pane.sh - SessionStart hook for the tmux-session-tag plugin.
# Tags the tmux pane this Claude session runs in with its exact session id, so
# tmux-session-save/restore (prefix + S / P) can resume each conversation after a
# tmux-server restart. Fires on every start/resume/continue, so it is correct for
# the interactive `--resume` picker and `--continue` too (where the id isn't on the
# command line). Reads the real id from $CLAUDE_CODE_SESSION_ID and the pane from
# $TMUX_PANE, both provided by Claude Code in the hook environment.

[ -n "$TMUX_PANE" ] || exit 0
[ -n "$CLAUDE_CODE_SESSION_ID" ] || exit 0
command -v tmux >/dev/null 2>&1 || exit 0

tmux set-option -p -t "$TMUX_PANE" @wt_agent claude 2>/dev/null
tmux set-option -p -t "$TMUX_PANE" @wt_session "$CLAUDE_CODE_SESSION_ID" 2>/dev/null
exit 0
