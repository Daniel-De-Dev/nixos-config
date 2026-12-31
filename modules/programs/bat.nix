_: {
  flake.nixosModules.programs-bat = { config, lib, ... }: {
    key = "nixos-config/programs-bat";

    config = lib.mkIf config.programs.bat.enable {
      programs.bat.settings.sanitize = lib.mkDefault "auto";
    };
  };
}
