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

    local sid=""        # session id to tag the pane with, if we can determine one
    local inject=""      # extra args to add (only for a fresh launch)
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
            : ;;                                  # id captured above
        *" --continue "* | *" -c "*)
            : ;;                                  # continue: no id knowable here
        *)
            # fresh launch: choose the id ourselves so we can resume it later
            sid=$(uuidgen 2>/dev/null | tr 'A-Z' 'a-z')
            [ -n "$sid" ] && inject="--session-id $sid"
            ;;
    esac

    [ -n "$tag_agent" ] && tmux set-option -p @wt_agent claude 2>/dev/null
    [ -n "$sid" ] && tmux set-option -p @wt_session "$sid" 2>/dev/null

    # shellcheck disable=SC2086  # $inject must word-split into separate args
    command claude $inject "$@"
}
