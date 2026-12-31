# Shared terminal package. Hyprland uses the same adapter with each host theme.
_: {
  perSystem =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      terminal = config.packages.ghostty;
      fakeGhostty = pkgs.writeShellScript "fake-ghostty" ''
        printf '%s\n' "$XDG_CONFIG_HOME" "$@"
      '';
      testLauncher = pkgs.writeShellScript "test-ghostty-launcher" (
        terminal.renderLauncher fakeGhostty terminal.configDir
      );
      mockSsh = pkgs.writeShellScript "mock-ssh" (
        builtins.readFile ../../../tests/ghostty-ssh.sh
      );
      changedTheme =
        (lib.evalModules {
          specialArgs = { inherit pkgs; };
          modules = [
            ../../../themes/module.nix
            {
              my.theme = {
                colors.accent = "#ff00ff";
                colors.dangerText = "#ff5050";
                colors.warning = "#ffb000";
                colors.background = "#121212";
                fonts.monospace = "Test Mono";
                fontSizes.terminal = 20;
                spacing.sm = 12;
              };
            }
          ];
        }).config.my.theme;
      variant = terminal.override { theme = changedTheme; };
    in
    {
      packages.ghostty = pkgs.callPackage ../../../packages/ghostty { };
      apps.ghostty = {
        type = "app";
        meta.description = "Run Ghostty with the shared desktop theme";
        program = lib.getExe terminal;
      };

      checks.ghostty =
        assert lib.assertMsg (lib.all (value: lib.hasInfix value variant.configText) [
          "background = #121212"
          "palette = 4=#ff00ff"
          "palette = 1=#ff5050"
          "palette = 3=#ffb000"
          "palette = 11=#fddc69"
          ''font-family = "Test Mono"''
          "font-size = 15"
          "window-padding-x = 9"
        ]) "Ghostty's theme adapter has diverged.";
        pkgs.runCommand "ghostty-config-check"
          {
            nativeBuildInputs = [
              pkgs.ncurses
              pkgs.desktop-file-utils
            ];
          }
          ''
            export HOME="$TMPDIR/home"
            export XDG_CONFIG_HOME="$HOME/.config"
            export XDG_DATA_HOME="$HOME/.local/share"
            export XDG_STATE_HOME="$HOME/.local/state"
            export XDG_CACHE_HOME="$HOME/.cache"
            export XDG_RUNTIME_DIR="$TMPDIR/runtime"
            mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$XDG_RUNTIME_DIR"
            chmod 700 "$XDG_RUNTIME_DIR"

            # No graphical session or user's dotfiles required.
            ${lib.getExe terminal} +validate-config
            ${lib.getExe terminal} +ssh --help
            ${pkgs.bash}/bin/bash ${../../../tests/ghostty-launch.sh} \
              ${testLauncher} ${terminal.configDir}

            # Inspect the effective managed bindings, not mutable user files.
            ${lib.getExe terminal} +list-keybinds --plain > bindings
            grep -F 'ctrl+shift+k=toggle_command_palette' bindings
            grep -F 'ctrl+shift+p=toggle_command_palette' bindings
            grep -F 'ctrl+shift+x=close_surface' bindings
            ${lib.getExe terminal} +show-config --no-pager > config
            grep -F 'ctrl+shift+k=toggle_command_palette' config
            ${lib.getExe terminal} +list-keybinds --default --plain > defaults
            grep -F 'ctrl+shift+p=toggle_command_palette' defaults

            desktop="${terminal}/share/applications/${terminal.desktopId}"
            desktop-file-validate "$desktop"
            grep -F 'Exec=${lib.getExe terminal}' "$desktop"
            grep -Fx 'DBusActivatable=true' "$desktop"
            # xdg-terminal-exec relies on this metadata for terminal-based tools.
            grep -Fx 'X-TerminalArgExec=-e' "$desktop"
            grep -Fx 'X-TerminalArgAppId=--class=' "$desktop"
            grep -Fx 'StartupWMClass=com.mitchellh.ghostty' "$desktop"
            grep -F 'Exec=${lib.getExe terminal}' \
              "${terminal}/share/dbus-1/services/com.mitchellh.ghostty.service"
            unit_found=0
            for prefix in share lib; do
              unit="${terminal}/$prefix/systemd/user/app-com.mitchellh.ghostty.service"
              if [[ -f "$unit" ]]; then
                grep -F 'ExecStart=${lib.getExe terminal}' "$unit"
                unit_found=1
              fi
            done
            test "$unit_found" = 1
            TERMINFO="${terminal}/share/terminfo" infocmp xterm-ghostty > /dev/null

            # Exercise native +ssh, terminfo encoding, install cache and fallback
            # using a fake OpenSSH client. Real interactive SSH remains a smoke test.
            export SSH_TEST_DIR="$TMPDIR/ssh"
            mkdir -p "$SSH_TEST_DIR"
            export TERM=xterm-ghostty
            ${lib.getExe terminal} +ssh --ssh=${mockSsh} -- test@mock.example
            test "$(cat "$SSH_TEST_DIR/term")" = xterm-ghostty
            TERMINFO="$SSH_TEST_DIR/db" infocmp xterm-ghostty > /dev/null
            grep -Fx 'SendEnv=COLORTERM' "$SSH_TEST_DIR/argv"
            grep -Fx 'SendEnv=TERM_PROGRAM' "$SSH_TEST_DIR/argv"
            grep -Fx 'test@mock.example' "$SSH_TEST_DIR/argv"
            ${lib.getExe terminal} +ssh-cache test@mock.example
            ${lib.getExe terminal} +ssh --ssh=${mockSsh} -- test@mock.example
            test "$(wc -l < "$SSH_TEST_DIR/installs")" -eq 1

            # A forced new attempt with no remote tic must fall back and not
            # invalidate the prior successful cache entry.
            SSH_TEST_FAIL=1 ${lib.getExe terminal} +ssh --ssh=${mockSsh} \
              --cache=false -- test@mock.example
            test "$(cat "$SSH_TEST_DIR/term")" = xterm-256color
            test "$(wc -l < "$SSH_TEST_DIR/installs")" -eq 2
            ${lib.getExe terminal} +ssh-cache test@mock.example
            touch "$out"
          '';
    };
}
