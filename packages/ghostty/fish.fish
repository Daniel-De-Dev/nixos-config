# Ghostty 1.4: explicit interactive SSH setup and keybinding discovery.
# Leave ssh itself untouched, including commands, tunnels, git and scripts.
if status is-interactive; and set -q GHOSTTY_BIN_DIR; and type -q ghostty
    # One successful setup per server also fixes ordinary SSH.
    abbr gssh "ghostty +ssh --"
    if type -q fzf
        abbr gkeys "ghostty +list-keybinds --plain | fzf"
    end
end
