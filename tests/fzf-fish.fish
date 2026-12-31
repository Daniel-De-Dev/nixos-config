set -p fish_function_path $argv[1]
set -l git_state $argv[3]

source $argv[2]

function assert_binding --argument-names mode key target
    if not bind --user --mode $mode $key | string match --quiet -- "*$target*"
        echo "Missing binding: $mode $key -> $target" >&2
        exit 1
    end
end

for picker in fzf-history-widget fzf-cd-widget fzf_complete _fzf_search_directory _fzf_search_processes _fzf_search_variables _fzf_preview_file
    type -q $picker; or exit 1
end

for mode in default insert
    assert_binding $mode ctrl-r __fzf_history_with_merge
    assert_binding $mode ctrl-t _fzf_search_directory
    assert_binding $mode alt-c fzf-cd-widget
    assert_binding $mode shift-tab fzf_complete
    assert_binding $mode ctrl-v _fzf_search_variables
    assert_binding $mode ctrl-alt-p _fzf_search_processes

    if test "$git_state" = present
        command -q git; or exit 1
        type -q _fzf_search_git_log; or exit 1
        type -q _fzf_search_git_status; or exit 1
        assert_binding $mode ctrl-g _fzf_search_git_log
        assert_binding $mode ctrl-alt-s _fzf_search_git_status
    else
        not command -q git; or exit 1
        not bind --user --mode $mode ctrl-g >/dev/null 2>&1; or exit 1
        not bind --user --mode $mode ctrl-alt-s >/dev/null 2>&1; or exit 1
    end
end
