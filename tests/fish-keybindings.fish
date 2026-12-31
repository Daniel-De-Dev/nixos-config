# Test live bindings without depending on the interactive picker.
set -gx PATH $argv[2]
source $argv[1]
functions -q fkeys; or exit 1

bind --preset ctrl-alt-k 'echo hidden-preset'
bind ctrl-alt-k 'echo custom-action'
bind --mode insert ctrl-alt-k 'echo insert-action'
bind --preset alt-k 'echo visible-preset'

set -l rows (fkeys --list)
string match -q -- '*ctrl+alt+k*Fish/default/custom*custom-action*' $rows; or exit 1
not string match -q -- '*hidden-preset*' $rows; or exit 1
string match -q -- '*ctrl+alt+k*Fish/insert/custom*insert-action*' $rows; or exit 1
string match -q -- '*alt+k*Fish/default/preset*visible-preset*' $rows; or exit 1
string match -q -- '*alt+z*fzf/default*' $rows; or exit 1
not string match -q -- '*shift+delete*fzf/history*' $rows; or exit 1

function fzf-history-widget
end

set rows (fkeys --list)
string match -q -- '*shift+delete*fzf/history*' $rows; or exit 1
