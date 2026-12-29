set -e GHOSTTY_BIN_DIR
source $argv[1]
not abbr --query gssh; or exit 1
not abbr --query gkeys; or exit 1

set -gx GHOSTTY_BIN_DIR $argv[2]
set -gx PATH $argv[2]
source $argv[1]
abbr --query gssh; or exit 1
not abbr --query gkeys; or exit 1

set -gx PATH $argv[2] $argv[3]
source $argv[1]
abbr --query gkeys; or exit 1
