# Git
abbr g git

# Nix Environments
abbr ns "nix shell"
abbr nd "nix develop"

# NixOS Management
abbr nr "nixos-rebuild switch --flake .#@machine@ --sudo"
abbr ngc "sudo systemctl start nix-gc.service"

abbr nfu "nix flake update"
abbr nfc "nix flake check"
abbr nfmt "nix fmt"

# Editor
abbr v "nvim ."
abbr vi nvim

# Directory Navigation
abbr .. "cd .."
abbr ... "cd ../.."
abbr .... "cd ../../.."

# TODO(ARCH-001): Let the selected terminal integration contribute these
# abbreviations; keep the base Fish config independent of Ghostty.
# Ghostty 1.4: explicit interactive SSH setup and keybinding discovery.
# Leave ssh itself untouched, including commands, tunnels, git and scripts.
if status is-interactive; and set -q GHOSTTY_BIN_DIR
    # One successful setup per server also fixes ordinary SSH.
    abbr gssh "ghostty +ssh --"
    abbr gkeys "ghostty +list-keybinds --plain | fzf"
end
