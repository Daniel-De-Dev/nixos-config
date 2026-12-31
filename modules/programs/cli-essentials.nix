{ self, ... }: {
  flake.nixosModules.programs-cli-essentials =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    {
      imports = [ self.nixosModules.programs-bat ];

      options.my.programs.cli-essentials.enable = lib.mkEnableOption "CLI essentials";

      config = lib.mkIf config.my.programs.cli-essentials.enable {
        programs.bat.enable = true;

        environment.systemPackages = with pkgs; [
          # Network
          wget
          curl
          # Modern Coreutils
          ripgrep # Fast grep
          fd # Fast find
          eza # Modern ls/tree
          zoxide # Smart cd
          dust # Visual disk usage
          # Workflow & System
          fzf # Fuzzy finder
          btop # System monitor
          jq # JSON processor
        ];
      };
    };
}
