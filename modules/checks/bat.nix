{ inputs, self, ... }: {
  perSystem =
    { lib, pkgs, ... }:
    let
      evaluate =
        overrides:
        (inputs.nixpkgs.lib.nixosSystem {
          system = pkgs.stdenv.hostPlatform.system;
          specialArgs = {
            inherit inputs;
            machine = "headless";
          };
          modules = [
            self.nixosModules.programs-cli-essentials
            self.nixosModules.programs-fish
            {
              boot.isContainer = true;
              system.stateVersion = "26.11";
              users.users.operator.isNormalUser = true;
            }
            overrides
          ];
        }).config;
      cli = evaluate { my.programs.cli-essentials.enable = true; };
      fish = evaluate { my.programs.fish.enable = true; };
      disabled = evaluate { };
      configured =
        cfg:
        cfg.programs.bat.enable
        && lib.toList cfg.programs.bat.settings.sanitize == [ "auto" ];
    in
    {
      checks.bat =
        assert lib.assertMsg
          (configured cli && configured fish && !disabled.programs.bat.enable)
          "Bat must be configured by either CLI essentials or Fish, but not when both are disabled.";
        pkgs.runCommand "bat-tests"
          {
            nativeBuildInputs = [
              cli.programs.bat.package
              pkgs.fish
              pkgs.git
              pkgs.python3
            ];
          }
          ''
            export BAT_CONFIG_PATH=${cli.environment.etc."bat/config".source}
            python3 ${../../tests/bat.py} ${../programs/fish/conf.d/20-aliases.fish}
            touch "$out"
          '';
    };
}
