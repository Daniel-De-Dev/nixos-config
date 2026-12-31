# Purpose: Build the shared Neovim wrapper for NixOS and nix run.
# Scope: Editor configuration, plugins, and runtime tools.
{
  lib,
  pkgs,
  wrapper-manager,
  appName ? null,
  git ? pkgs.git,
  theme ? import ../../themes/carbon-dark.nix,
}:
let
  nvimConfig = ../../modules/programs/neovim/config;

  # Git is required by the editor plugins; the installed editor may use the
  # selected operator Git wrapper instead of the standalone default.
  nvimDeps = [
    git
  ]
  ++ (with pkgs; [
    lua-language-server
    nixd
    bash-language-server
    fish-lsp
    marksman
    basedpyright
    ruff
    nodejs # Runtime for project-local JS/TS language server scripts.
    typescript-language-server
    vscode-langservers-extracted
    astro-language-server
    svelte-language-server
    csharp-ls
    clang-tools
    tinymist
    harper

    bat
    fzf
    ripgrep
    fd
    wl-clipboard
    xclip

    curl
    websocat
  ]);

  darkvoid-nvim = pkgs.vimUtils.buildVimPlugin {
    name = "darkvoid.nvim";
    src = pkgs.fetchFromGitHub {
      owner = "darkvoid-theme";
      repo = "darkvoid.nvim";
      rev = "45be993a5617e05811b6b293c05e6aded7003cc9";
      hash = "sha256-JiNuv1TAIHVL9tGNDYC0RdRPnI9l4zn+ZCU9B4wQ5Io=";
    };
  };

  # TODO: Review mini.nvim 0.19, lazydev 1.11 and refreshed Tree-sitter/
  # fzf-lua/Typst Preview plugins for regressions and useful settings.
  # Retain Nix-managed plugin resolution and unchanged Oil, Gitsigns,
  # Harpoon, Blink, Fidget and statusline unless a tested replacement
  # provides equivalent functionality; evaluate related TODOs per plugin.
  myPlugins = with pkgs.vimPlugins; [
    gitsigns-nvim
    darkvoid-nvim
    nvim-treesitter.withAllGrammars
    mini-nvim
    fzf-lua
    blink-cmp
    oil-nvim
    fidget-nvim
    lazydev-nvim
    lualine-nvim
    nvim-web-devicons
    todo-comments-nvim
    harpoon2
    plenary-nvim
    typst-preview-nvim
  ];

  withDependencies =
    plugins:
    lib.concatMap (
      plugin: [ plugin ] ++ withDependencies (plugin.dependencies or [ ])
    ) plugins;
  allPlugins = lib.unique (withDependencies myPlugins);

  pluginPack = pkgs.runCommand "nvim-packpath" { } ''
    mkdir -p $out/pack/nix/start
    for plugin in ${builtins.concatStringsSep " " allPlugins}; do
      ln -s "$plugin" "$out/pack/nix/start/$(basename "$plugin")"
    done
  '';

  wm-eval = wrapper-manager.lib {
    inherit pkgs;
    modules = [
      {
        wrappers.nvim = {
          basePackage = pkgs.neovim-unwrapped;
          pathAdd = nvimDeps;

          env = {
            # -u skips Neovim's native project-local configuration loading.
            VIMINIT = {
              value = "source ${nvimConfig}/init.lua";
              force = true;
            };
            NIXOS_NVIM_WARNING_COLOR = {
              value = theme.colors.warning;
              force = true;
            };
          }
          // lib.optionalAttrs (appName != null) {
            NVIM_APPNAME = {
              value = appName;
              force = true;
            };
          };

          prependFlags = [
            "--cmd"
            "set packpath^=${pluginPack}"
            "--cmd"
            "set rtp^=${nvimConfig}"
          ];
        };
      }
    ];
  };

in
wm-eval.config.wrappers.nvim.wrapped.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    gitPackage = git;
  };
})
