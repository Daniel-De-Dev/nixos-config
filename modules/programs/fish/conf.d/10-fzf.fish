set -gx FZF_DEFAULT_COMMAND "fd --type f --hidden --exclude .git"
set -gx FZF_DEFAULT_OPTS "--height 40% --layout=reverse --border --info=inline"

if status is-interactive
    # Use native history, directory navigation and completion. The plugin's
    # file picker retains fd filtering and file/directory previews.
    begin
        set -lx FZF_CTRL_T_COMMAND ""
        set -lx FZF_CTRL_R_COMMAND ""
        fzf --fish | source
    end

    # fzf 0.76 no longer merges history automatically; keep history shared
    # across terminal sessions without merging in Fish private mode.
    function __fzf_history_with_merge
        if test -z "$fish_private_mode"
            builtin history merge
        end
        fzf-history-widget
    end

    # Bind the plugin's remaining pickers directly instead of loading its
    # startup script, which would also install competing history bindings.
    for mode in default insert
        bind --mode $mode ctrl-r __fzf_history_with_merge
        bind --mode $mode ctrl-t _fzf_search_directory
        bind --mode $mode ctrl-alt-p _fzf_search_processes
        # Capture variables in the calling scope before invoking the picker.
        bind --mode $mode ctrl-v '_fzf_search_variables (set --show | psub) (set --names | psub)'

        if type -q git
            bind --mode $mode ctrl-g _fzf_search_git_log
            bind --mode $mode ctrl-alt-s _fzf_search_git_status
        end
    end
end
