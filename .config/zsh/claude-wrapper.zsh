# claude-wrapper.zsh - tag ad-hoc `claude` runs with a known session id inside tmux,
# so tmux-session-save/restore can bring the conversation back after a tmux restart.
#
# Sourced from ~/.zshrc. Only acts inside tmux and only for a *fresh* claude (no
# --resume/--continue, which already target an existing session). Outside tmux, or when
# resuming, it just runs claude unchanged.

claude() {
    if [ -n "$TMUX" ]; then
        # don't hijack an explicit resume/continue, and don't double-set an id
        case " $* " in
            *" --resume "* | *" --continue "* | *" -c "* | *" --session-id "*)
                command claude "$@"; return ;;
        esac
        local sid; sid=$(uuidgen 2>/dev/null | tr 'A-Z' 'a-z')
        if [ -n "$sid" ]; then
            tmux set-option -p @wt_session "$sid" 2>/dev/null
            tmux set-option -p @wt_agent claude 2>/dev/null
            command claude --session-id "$sid" "$@"
            return
        fi
    fi
    command claude "$@"
}
