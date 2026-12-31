# Ghostty adapter for the shared desktop theme. ANSI colors use Carbon hues
# where the semantic palette has no corresponding application color.
{ lib, theme }:
let
  inherit (theme)
    colors
    fonts
    fontSizes
    spacing
    ;
  # Ghostty uses points rather than the theme's logical pixels.
  points = px: toString (px * 0.75);
  padding = px: toString (px * 3 / 4);
  palette = [
    colors.surface
    colors.dangerText
    "#42be65"
    colors.warning
    colors.accent
    "#be95ff"
    "#33b1ff"
    colors.textMuted
    colors.borderStrong
    "#ff8389"
    "#6fdc8c"
    "#fddc69"
    "#78a9ff"
    "#d4bbff"
    "#82cfff"
    colors.text
  ];
in
''
  # Generated from my.theme. Edit the Nix configuration, not this file.
  font-family = ${builtins.toJSON fonts.monospace}
  font-size = ${points fontSizes.terminal}
  background = ${colors.background}
  foreground = ${colors.text}
  cursor-color = ${colors.focus}
  cursor-text = ${colors.background}
  selection-background = ${colors.surfaceSelected}
  selection-foreground = ${colors.text}
  split-divider-color = ${colors.borderStrong}
''
+ lib.concatLines (
  lib.imap0 (index: color: "palette = ${toString index}=${color}") palette
)
+ ''
  window-theme = ghostty
  window-titlebar-background = ${colors.surface}
  window-titlebar-foreground = ${colors.text}
  window-title-font-family = ${builtins.toJSON fonts.sans}
  window-decoration = client
  gtk-titlebar-style = tabs
  gtk-toolbar-style = flat
  gtk-wide-tabs = false
  window-padding-x = ${padding spacing.sm}
  window-padding-y = ${padding spacing.xs}
  window-padding-balance = equal
  unfocused-split-opacity = 0.9
  mouse-hide-while-typing = true

  # Add shortcuts for discovery (like the desktop) and closing just one split.
  keybind = ctrl+shift+k=toggle_command_palette
  keybind = ctrl+shift+x=close_surface

  # Detect the actual shell, including the installed Fish wrapper and the
  # preview's isolated Bash. Do not force a shell for -e applications.
  shell-integration = detect
  # TODO: Re-evaluate automatic ssh-env,ssh-terminfo when the pinned +ssh
  # implementation checks for a real remote TTY before attempting setup.
  # Ghostty 1.4.0 attempts setup for non-TTY commands
  # too; keep ssh unwrapped. Use gssh (Fish abbreviation) or ghostty +ssh
  # explicitly for interactive logins until upstream safely handles all modes.
  # After terminfo is installed on a server, ordinary SSH can use it too.
  shell-integration-features = no-ssh-env,no-ssh-terminfo,no-sudo

  # Notify only when a long-running command finishes in an unfocused surface.
  notify-on-command-finish = unfocused
  notify-on-command-finish-after = 30s
  notify-on-command-finish-action = no-bell,notify

  # OSC 52 yanks from trusted remote editors can write to the local clipboard.
  # Reads still require confirmation; ordinary selection stays primary-only.
  clipboard-write = allow
  clipboard-read = ask
  clipboard-paste-protection = true
  copy-on-select = primary
  clipboard-trim-trailing-spaces = false
''
