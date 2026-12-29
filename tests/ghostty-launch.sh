# Called with a launcher rendered against a fake Ghostty that prints XDG_CONFIG_HOME and argv.
set -euo pipefail
wrapper=$1
configDir=$2
config=$configDir/ghostty/config.ghostty
export XDG_CONFIG_HOME=/tmp/ghostty-test-config
expectedDir=$XDG_CONFIG_HOME

check() {
  local expected="$expectedDir"$'\n'"$1"
  shift
  local actual
  actual=$("$wrapper" "$@")
  if [[ $actual != "$expected" ]]; then
    printf 'Expected:\n%s\nActual:\n%s\n' "$expected" "$actual" >&2
    exit 1
  fi
}
base=$(printf '%s\n' --config-default-files=false "--config-file=$config")
check "$base"
check "$base"$'\n--class=yazi-files\n-e\nyazi\n/path with spaces' \
  --class=yazi-files -e yazi '/path with spaces'
check "$base"$'\n-e\ncommand\n+ssh\n--version' -e command +ssh --version
check $'+ssh\n--verbose\n--\n-p\n2222\nuser@host' \
  +ssh --verbose -- -p 2222 user@host
check $'+ssh-cache\nuser@host' +ssh-cache user@host
# Arguments after -e remain application arguments, not Ghostty actions.
check "$base"$'\n-e\ncommand\n+list-keybinds' -e command +list-keybinds
check $'--version' --version
check $'+validate-config\n--config-file='"$config" +validate-config
check $'+validate-config\n--config-file=/tmp/alternative' \
  +validate-config --config-file=/tmp/alternative

expectedDir=$configDir
check $'+list-keybinds\n--plain' +list-keybinds --plain
check $'+list-keybinds\n--default' +list-keybinds --default
check $'+show-config\n--no-pager' +show-config --no-pager
