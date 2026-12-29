# TODO: Compare fzf 0.76's native Fish integration (fzf --fish | source)
# with fzf-fish: Ctrl-R history search/deletion/multiline behavior, file
# and directory selection, Ctrl-G Git log and Ctrl-V variables. Check
# custom key bindings and options, avoid double initialization, and only
# remove the plugin and wrapper paths if all desired features survive.
set -gx FZF_DEFAULT_COMMAND "fd --type f --hidden --exclude .git"
set -gx FZF_CTRL_T_COMMAND "$FZF_DEFAULT_COMMAND"
set -gx FZF_ALT_C_COMMAND "fd --type d --hidden --exclude .git"

set -gx FZF_DEFAULT_OPTS "--height 40% --layout=reverse --border --info=inline"

if status is-interactive
    if type -q fzf_configure_bindings
        # Git is optional even though the fuzzy-finder plugin is installed.
        if type -q git
            eval 'fzf_configure_bindings --directory=\ct --git_log=\cg --history=\cr --variables=\cv'
        else
            eval 'fzf_configure_bindings --directory=\ct --git_log= --git_status= --history=\cr --variables=\cv'
        end
    end
end
