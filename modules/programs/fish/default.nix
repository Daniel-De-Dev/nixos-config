# Purpose: Configures Fish shell. Sets default interactive environment.
# Scope: User-space shell configuration.
# TODO: Fix tty error on launch
{ self, ... }: {
  flake.nixosModules.programs-fish =
    {
      pkgs,
      config,
      inputs,
      lib,
      machine,
      ...
    }:
    let
      cfg = config.my.programs.fish;
      opUsername = config.my.operator.username;

      confDir = ./conf.d;

      starshipConfig = (pkgs.formats.toml { }).generate "starship.toml" (
        import ../../../lib/starship.nix { theme = config.my.theme; }
      );

      # TODO: Validate nix-direnv 4.0 on both hosts: environment reloads,
      # logging, GC roots and cleanup after leaving/removing a dev shell. Re-run
      # previous failed direnv-allow/flake-fetch cases before adding workarounds.
      rawFishFiles = builtins.filter (
        name: lib.hasSuffix ".fish" name && name != "30-abbr.fish"
      ) (builtins.attrNames (builtins.readDir confDir));

      sortedRawFiles = builtins.sort builtins.lessThan rawFishFiles;

      dynamicSources = lib.concatMapStringsSep "\n" (
        name: "source ${confDir}/${name}"
      ) sortedRawFiles;

      processedAbbr = pkgs.replaceVars ./conf.d/30-abbr.fish { inherit machine; };

      # TODO: Re-test Fish 4.10 completions on entering/leaving direnv/Nix
      # shells (fish_complete_path fix). Audit unnecessary path list handling
      # now that variables ending in _DIRS are treated as path variables.
      # Evaluate existing programs.fish.shellFunctions for simple functions
      # versus the shared wrapper; preserve standalone shell/preview behavior.
      compiledInit = pkgs.writeText "fish-init.fish" ''
        set -p fish_function_path ${pkgs.fishPlugins.fzf-fish}/share/fish/vendor_functions.d
        source ${pkgs.fishPlugins.fzf-fish}/share/fish/vendor_conf.d/fzf.fish

        # Source the root configuration
        source ${./config.fish}

        ${dynamicSources}

        source ${processedAbbr}
      '';

      wm-eval = inputs.wrapper-manager.lib {
        inherit pkgs;
        modules = [
          {
            wrappers.fish = {
              basePackage = pkgs.fish;

              pathAdd = with pkgs; [
                starship
                eza
                config.programs.bat.package
                zoxide
                fzf
                fd
                ripgrep
                tldr
              ];

              # Lock the Starship configuration globally
              env.STARSHIP_CONFIG.value = "${starshipConfig}";

              # Pass a single, clean instruction to bypass bash array issues
              prependFlags = [
                "--init-command"
                "source ${compiledInit}"
              ];
            };
          }
        ];
      };

      wrappedFish = wm-eval.config.wrappers.fish.wrapped;
    in
    {
      imports = [
        self.nixosModules.core-palette
        self.nixosModules.core-identity
        self.nixosModules.programs-bat
      ];

      options.my.programs.fish.enable = lib.mkEnableOption "Fish shell";

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = config.users.users.${opUsername}.isNormalUser or false;
            message = "Fish requires the primary operator to be a normal user; enable core-operator or define users.users for my.operator.username.";
          }
        ];
        programs.bat.enable = true;
        programs.fish = {
          enable = true;
          package = wrappedFish;
        };

        users.users.${opUsername}.shell = wrappedFish;
      };
    };
}
