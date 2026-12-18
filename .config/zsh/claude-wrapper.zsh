# claude-wrapper.zsh - tag `claude` runs inside tmux with their session id, so
# tmux-session-save/restore (prefix + S / P) can bring the conversation back after a
# tmux-server restart, including several sessions sharing one directory.
#
# Sourced from ~/.zshrc. Only acts inside tmux. Outside tmux it runs claude unchanged.
# `command claude` always reaches the real binary (this shadows `claude` with a function).
#
# Cases:
#   claude                -> pick a new uuid, tag the pane, launch --session-id <uuid>
#   claude --resume <id>  -> tag the pane with <id> (exact save/restore)
#   claude --continue/-c  -> tag @wt_agent only (id not known from the args; best-effort)
#   claude --session-id X -> already has an id: tag the pane with X, pass through

claude() {
    if [ -z "$TMUX" ]; then
        command claude "$@"
        return
    fi

    local sid=""         # session id to tag the pane with, if we can determine one
    local -a inject      # extra args for a fresh launch (array: zsh won't word-split a string)
    local tag_agent=1    # whether to set @wt_agent claude

    # scan args for an explicit id or a resume/continue flag
    local prev="" a
    for a in "$@"; do
        case $prev in
            --resume | --session-id) sid=$a ;;
        esac
        prev=$a
    done

    case " $* " in
        *" --session-id "*)
            : ;;                                  # id already captured above
        *" --resume "*)
            # id captured above only if given as `--resume <id>`. With a bare
            # `--resume` (interactive picker) the id is unknowable here, so sid is
            # empty and we must NOT keep a stale tag from a previous session in
            # this pane — clear it so save backfills from the newest transcript.
            : ;;
        *" --continue "* | *" -c "*)
            : ;;                                  # continue: no id knowable here
        *)
            # fresh launch: choose the id ourselves so we can resume it later
            sid=$(uuidgen 2>/dev/null | tr 'A-Z' 'a-z')
            [ -n "$sid" ] && inject=(--session-id "$sid")
            ;;
    esac

    [ -n "$tag_agent" ] && tmux set-option -p @wt_agent claude 2>/dev/null
    if [ -n "$sid" ]; then
        tmux set-option -p @wt_session "$sid" 2>/dev/null
        command claude "${inject[@]}" "$@"
        return
    fi

    # Unknown id (bare --resume picker, or --continue): we can't know which session
    # claude will land on from the args. Clear any stale tag from a previous session
    # in this pane, then spawn a detached watcher (owned by the tmux server, not this
    # shell) that tags the pane with whichever transcript claude actually writes to.
    # This makes save record the RIGHT id even when several sessions share one
    # directory, where the "newest transcript" fallback alone would guess wrong.
    tmux set-option -pu @wt_session 2>/dev/null
    local pane projdir before
    pane=$(tmux display-message -p '#{pane_id}' 2>/dev/null)
    projdir="$HOME/.claude/projects/${PWD//[\/.]/-}"
    if [ -n "$pane" ] && [ -d "$projdir" ]; then
        before=$({ setopt local_options null_glob; stat -f %m "$projdir"/*.jsonl 2>/dev/null; } | sort -rn | head -1)
        tmux run-shell -b "$HOME/.config/tmux/tmux-tag-session $pane ${(q)projdir} ${before:-0}" 2>/dev/null
    fi

    command claude "${inject[@]}" "$@"
}
