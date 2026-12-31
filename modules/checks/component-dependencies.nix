{ inputs, self, ... }: {
  perSystem =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # Explicit fixture providers include the unfree Posy cursors.
      fixturePkgs = import inputs.nixpkgs {
        inherit (pkgs.stdenv.hostPlatform) system;
        config.allowUnfreePredicate = pkg: lib.getName pkg == "posy-cursors";
      };
      cases = import ../../tests/component-dependencies.nix {
        inherit lib inputs;
        pkgs = fixturePkgs;
        modules = self.nixosModules;
        configurations = self.nixosConfigurations;
        preview = config.packages.hyprland;
      };
      integration =
        (import ../../packages/ags-shell/hyprland.nix { inherit lib; }).render
          { command = "/mock/ags-shell-request"; };
      render =
        {
          desktop,
          nested,
          hostCommands ? { },
        }:
        import ../../packages/hyprland/config.nix {
          inherit lib pkgs nested;
          hostCommands = lib.mapAttrs (
            _: builtins.unsafeDiscardStringContext
          ) hostCommands;
          # The Lua test checks command strings without launching apps. Building
          # the real preview is already covered by checks.hyprland-config.
          desktop.commands = lib.mapAttrs (
            _: builtins.unsafeDiscardStringContext
          ) desktop.commands;
          colors = {
            focus = "#ffffff";
            border = "#000000";
          };
          autostartConf = pkgs.writeText "test-autostart.lua" "";
          monitorRules = [ ];
          inherit (integration) extraLayerRules;
          extraBindings =
            integration.extraBindings
            ++ (
              if nested then
                [
                  "nixos_shortcuts.bind('SUPER + CTRL + SHIFT + Escape', hl.dsp.exit(), 'Preview: Close desktop')"
                ]
              else
                map builtins.unsafeDiscardStringContext (
                  lib.filter (
                    s: lib.hasInfix "Session: Lock screen" s
                  ) self.nixosConfigurations.box-01.config.my.desktop.hyprland.extraBindings
                )
            );
        };
      reduced = render {
        desktop = cases.removed;
        nested = true;
      };
      installed = render {
        desktop = cases.swapped;
        nested = false;
        hostCommands = cases.recording;
      };
      quiet = render {
        desktop = cases.removed;
        nested = false;
        hostCommands = cases.noAudio;
      };
      fakeGhostty = pkgs.writeShellScriptBin "ghostty" "exit 0";
      fakeFzf = pkgs.writeShellScriptBin "fzf" "exit 0";
      fakeNotify = pkgs.writeShellScriptBin "notify-send" "exit 1";
      monitor = pkgs.replaceVars ../programs/ssh/scripts/ssh-monitor.sh {
        limit = "90";
      };
    in
    {
      checks.component-dependencies =
        assert lib.assertMsg (
          cases.failures == [ ]
        ) "Component dependency tests failed: ${builtins.toJSON cases.failures}";
        pkgs.runCommand "component-dependency-tests" { } ''
          for modifier in SUPER ALT; do
            NIXOS_HYPRLAND_MOD="$modifier" ${pkgs.luajit}/bin/luajit \
              ${../../tests/hyprland-preview.lua} ${reduced} "$modifier"
          done
          for file in ${installed} ${quiet}; do
            ${pkgs.luajit}/bin/luajit ${../../tests/hyprland-preview.lua} "$file" SUPER installed
          done

          export HOME="$TMPDIR/home"
          export XDG_CONFIG_HOME="$HOME/.config"
          mkdir -p "$XDG_CONFIG_HOME" "$HOME/.ssh"
          ${lib.getExe pkgs.fish} --no-config --interactive ${../../tests/ghostty-fish.fish} \
            ${../../packages/ghostty/fish.fish} ${fakeGhostty}/bin ${fakeFzf}/bin
          GHOSTTY_BIN_DIR=${fakeGhostty}/bin PATH=${fakeGhostty}/bin ${lib.getExe pkgs.fish} --no-config -c \
            'source ${../../packages/ghostty/fish.fish}; not abbr --query gssh; and not abbr --query gkeys'

          ${lib.getExe pkgs.fish} --no-config --interactive ${../../tests/fish-keybindings.fish} \
            ${../programs/fish/conf.d/15-keybindings.fish} ${fakeFzf}/bin
          PATH=${fakeFzf}/bin ${lib.getExe pkgs.fish} --no-config -c \
            'source ${../programs/fish/conf.d/15-keybindings.fish}; not functions -q fkeys'

          touch -d '91 days ago' "$HOME/.ssh/id_ed25519_test.pub"
          PATH=${pkgs.coreutils}/bin ${pkgs.bash}/bin/bash ${monitor} > journal
          grep -F 'SSH key rotation required' journal
          PATH=${fakeNotify}/bin:${pkgs.coreutils}/bin ${pkgs.bash}/bin/bash ${monitor} > journal
          grep -F 'SSH key rotation required' journal
          touch "$out"
        '';
    };
}
