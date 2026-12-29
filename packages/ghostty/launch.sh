# A GUI config flag is not a flag for Ghostty's +actions (especially +ssh).
# Preserve the complete command line after -e, including literal +arguments.
if [[ $# == 1 && $1 == +validate-config ]]; then
  exec '@ghostty@' +validate-config '--config-file=@configFile@'
fi
for arg in "$@"; do
  case "$arg" in
  -e) break ;;
  +list-keybinds | +show-config)
    # These actions load the default file themselves and do not accept
    # --config-file. Inspect the managed config without changing the GUI
    # or child shell's XDG directories.
    export XDG_CONFIG_HOME='@configDir@'
    exec '@ghostty@' "$@"
    ;;
  +* | --help | -h | --version) exec '@ghostty@' "$@" ;;
  esac
done
exec '@ghostty@' --config-default-files=false '--config-file=@configFile@' "$@"
