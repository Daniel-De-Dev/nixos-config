# Purpose: Expose the shared Neovim wrapper as a standalone app and system editor.
# Scope: User-space terminal editor configuration.
{ inputs, self, ... }: {
  perSystem =
    { config, pkgs, ... }:
    let
      defaultTheme = import ../../../themes/carbon-dark.nix;
      variantTheme = defaultTheme // {
        colors = defaultTheme.colors // {
          background = "#101820";
          surface = "#202830";
          surfaceSelected = "#454545";
          text = "#eeeeee";
          accent = "#ff00ff";
          borderStrong = "#888888";
          warning = "#ffb000";
          success = "#30cc70";
          dangerText = "#ff5050";
        };
      };
      themeVariant = config.packages.nvim.override { theme = variantTheme; };
      expectedPalette =
        theme:
        pkgs.writeText "expected-nvim-colors.json" (builtins.toJSON theme.colors);
    in
    {
      packages.nvim = pkgs.callPackage ../../../packages/neovim {
        inherit (inputs) wrapper-manager;
        appName = "nixos-config-nvim";
      };

      apps.nvim = {
        type = "app";
        meta.description = "Run Neovim with this repository's configuration";
        program = "${config.packages.nvim}/bin/nvim";
      };

      checks.nvim = pkgs.runCommand "nvim-startup-check" { } ''
        export HOME="$TMPDIR/home"
        export XDG_CONFIG_HOME="$HOME/.config"
        export XDG_DATA_HOME="$HOME/.local/share"
        export XDG_STATE_HOME="$HOME/.local/state"
        export XDG_CACHE_HOME="$HOME/.cache"

        # Catch accidental loading of the recipient's configuration or plugins.
        mkdir -p "$XDG_CONFIG_HOME/nvim" \
          "$XDG_DATA_HOME/nvim/site/pack/test/start/unexpected/plugin"
        echo 'error("unexpected user init.lua")' > "$XDG_CONFIG_HOME/nvim/init.lua"
        echo 'vim.g.unexpected_user_plugin = true' \
          > "$XDG_DATA_HOME/nvim/site/pack/test/start/unexpected/plugin/init.lua"
        export NVIM_APPNAME=nvim
        export NIXOS_NVIM_THEME_FILE=/invalid/user/theme.json
        export VIMINIT='lua error("unexpected VIMINIT")'

        # Use a loopback RPC server where the build environment restricts Unix sockets.
        run_nvim() {
          local editor=$1
          shift
          "$editor" --headless -n -i NONE \
            --cmd "lua vim.g.fzf_lua_server = vim.fn.serverstart('127.0.0.1:0')" \
            "$@"
        }

        export NVIM_TEST_THEME_FILE=${expectedPalette defaultTheme}
        run_nvim ${config.packages.nvim}/bin/nvim \
          -c "lua dofile('${../../../tests/neovim.lua}')"
        # The same package must also carry an explicit theme override.
        NVIM_TEST_THEME_FILE=${expectedPalette variantTheme} run_nvim ${themeVariant}/bin/nvim \
          -c "lua dofile('${../../../tests/neovim.lua}')"

        mkdir -p "$TMPDIR/project"
        cat > "$TMPDIR/project/.nvim.lua" <<'LUA'
        assert(package.loaded['core.lsp'], 'project config loaded before repository config')
        vim.g.nvim_project_config_loaded = true
        LUA

        # Seed native trust before startup, then exercise the normal `nvim .` path.
        (
          cd "$TMPDIR/project"
          export NVIM_TEST_PROJECT_CONFIG=trusted
          run_nvim ${config.packages.nvim}/bin/nvim . \
            --cmd "lua local b = vim.fn.bufadd('.nvim.lua'); vim.fn.bufload(b); \
              assert(vim.secure.trust({ action = 'allow', bufnr = b }))" \
            -c "lua dofile('${../../../tests/neovim.lua}')"
        )
        (
          cd "$TMPDIR/project"
          export NVIM_TEST_PROJECT_CONFIG=denied
          run_nvim ${config.packages.nvim}/bin/nvim . \
            --cmd "lua assert(vim.secure.trust({ action = 'deny', \
              path = vim.fn.getcwd() .. '/.nvim.lua' }))" \
            -c "lua dofile('${../../../tests/neovim.lua}')"
        )

        touch "$out"
      '';
    };

  flake.nixosModules.programs-nvim =
    {
      pkgs,
      config,
      lib,
      machine,
      ...
    }:
    let
      cfg = config.my.programs.nvim;
      opUsername = config.my.operator.username;
      wrappedNvim = pkgs.callPackage ../../../packages/neovim {
        inherit (inputs) wrapper-manager;
        theme = config.my.theme;
        git =
          if config.my.programs.git.enable or false then
            config.my.programs.git.package
          else
            pkgs.git;
      };
    in
    {
      imports = [
        self.nixosModules.core-identity
        self.nixosModules.core-palette
      ];

      options.my.programs.nvim.enable = lib.mkEnableOption "Neovim";
      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = config.users.users.${opUsername}.isNormalUser or false;
            message = "Neovim requires the primary operator to be a normal user; enable core-operator or define users.users for my.operator.username.";
          }
        ];
        users.users.${opUsername}.packages = [ wrappedNvim ];
        programs.fish.shellAbbrs = lib.mkIf config.programs.fish.enable {
          v = "nvim .";
          vi = "nvim";
        };
        programs.fish.shellAliases = lib.mkIf config.programs.fish.enable {
          vim = "nvim";
        };
        environment.variables = {
          EDITOR = "nvim";
          VISUAL = "nvim";
          NIXOS_HOSTNAME = machine;
        };
      };
    };
}
