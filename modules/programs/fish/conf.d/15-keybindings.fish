if status is-interactive; and type -q fzf
    function __fkeys_rows
        # User bindings precede presets and override them in the same mode.
        set -l seen
        set -l preset
        set -l mode
        set -l next_mode
        set -l key
        set -l action
        for line in (bind --user --color=never) (bind --preset --color=never)
            string match -qr -- '^bind (?<preset>--preset )?(?:-M (?<mode>\S+) )?(?:-m (?<next_mode>\S+) )?(?<key>\S+) (?<action>.*)$' "$line"; or continue
            if test -z "$mode"
                set mode default
            end

            set -l identity "$mode:$key"
            contains -- "$identity" $seen; and continue
            set -a seen "$identity"

            set -l scope "Fish/$mode/custom"
            if test -n "$preset"
                set scope "Fish/$mode/preset"
            end
            if test -n "$next_mode"
                set action "$action (switch to $next_mode)"
            end
            if test "$key" = "''"
                set key 'any other key'
            end
            set key (string replace -ar -- '(ctrl|alt|shift|super)-' '$1+' "$key")
            printf '%-24s %-24s %s\n' "$key" "$scope" "$action"
        end

        # fzf's internal defaults are distinct from the shell bindings.
        printf '%-24s %-24s %s\n' \
            enter fzf/default 'Accept selection' \
            'esc, ctrl+c, ctrl+g' fzf/default 'Cancel picker' \
            'up, ctrl+k' fzf/default 'Move up' \
            'down, ctrl+j' fzf/default 'Move down' \
            'ctrl+p, ctrl+n' fzf/default 'Previous or next match' \
            'tab, shift+tab' fzf/default 'Toggle selection in multi-select pickers' \
            'pageup, pagedown' fzf/default 'Move one page' \
            'shift+up, shift+down' fzf/default 'Scroll preview' \
            'ctrl+/, alt+/' fzf/default 'Toggle word wrapping' \
            'alt+z' fzf/default 'Toggle full-screen zoom' \
            'ctrl+u' fzf/default 'Clear query before cursor' \
            'ctrl+w' fzf/default 'Delete previous word in query'

        if functions -q fzf-history-widget
            printf '%-24s %-24s %s\n' \
                'ctrl+r' fzf/history 'Toggle history sorting' \
                'alt+r' fzf/history 'Show surrounding history entries' \
                'alt+t' fzf/history 'Cycle history timestamps' \
                'shift+delete' fzf/history 'Delete selected history entries' \
                'alt+enter' fzf/history 'Reformat and insert selected commands'
        end
    end

    function fkeys --description 'Search Fish and fzf shortcuts'
        if test "$argv[1]" = --list
            __fkeys_rows
        else
            set -l query (string join ' ' -- $argv)
            __fkeys_rows | fzf --ignore-case --prompt='Shortcuts> ' --header='KEY / SCOPE / ACTION' --query="$query"
        end
    end
end
