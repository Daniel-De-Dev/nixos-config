_: {
  flake.nixosModules.programs-cli-essentials =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    {
      options.my.programs.cli-essentials.enable = lib.mkEnableOption "CLI essentials";

      config = lib.mkIf config.my.programs.cli-essentials.enable {
        environment.systemPackages = with pkgs; [
          # Network
          wget
          curl
          # Modern Coreutils
          # TODO: Test ripgrep 16's --in/--in0, --max-bytes and RIPGREP_THREADS
          # for relevant search workflows; benchmark rather than imposing a global
          # thread limit. Verify that core.excludesFile from the declarative Git
          # config works in rg --files (support for GIT_CONFIG_GLOBAL predates this
          # update, but Git's wrapper does not automatically export it to rg).
          ripgrep # Fast grep
          fd # Fast find
          eza # Modern ls/tree
          bat # Modern cat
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
