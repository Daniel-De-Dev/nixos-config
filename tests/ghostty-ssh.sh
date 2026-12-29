# Fake a remote OpenSSH process; never make a network connection.
set -euo pipefail
if [[ ${1:-} == -G ]]; then
  printf 'user test\nhostname mock.example\nport 22\n'
  exit 0
fi
if [[ ${1:-} == -o && ${2:-} == ControlMaster=yes ]]; then
  printf 'install\n' >>"$SSH_TEST_DIR/installs"
  cat >"$SSH_TEST_DIR/terminfo.src"
  if [[ ${SSH_TEST_FAIL:-0} == 1 ]]; then
    exit 1
  fi
  mkdir -p "$SSH_TEST_DIR/db"
  # Compile the actual terminfo that Ghostty sent, like the remote tic.
  tic -x -o "$SSH_TEST_DIR/db" "$SSH_TEST_DIR/terminfo.src"
  exit 0
fi
printf '%s\n' "$TERM" >"$SSH_TEST_DIR/term"
printf '%s\n' "$@" >"$SSH_TEST_DIR/argv"
