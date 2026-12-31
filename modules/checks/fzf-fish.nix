_: {
  perSystem =
    { pkgs, lib, ... }:
    let
      fish = lib.getExe pkgs.fish;
      plugin = "${pkgs.fishPlugins.fzf-fish}/share/fish/vendor_functions.d";
      basePath = lib.makeBinPath [
        pkgs.fish
        pkgs.fzf
        pkgs.fd
        pkgs.coreutils
      ];
      init = ../programs/fish/conf.d/10-fzf.fish;
    in
    {
      checks.fzf-fish = pkgs.runCommand "fzf-fish-tests" { } ''
        export HOME="$TMPDIR/home"
        export XDG_CONFIG_HOME="$HOME/.config"
        export XDG_DATA_HOME="$HOME/.local/share"
        export TERM=xterm-256color
        mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"

        PATH=${basePath} ${fish} --no-config --interactive \
          ${../../tests/fzf-fish.fish} ${plugin} ${init} absent
        PATH=${lib.makeBinPath [ pkgs.git ]}:${basePath} ${fish} --no-config --interactive \
          ${../../tests/fzf-fish.fish} ${plugin} ${init} present

        PATH=${basePath} ${fish} --no-config -c \
          'set -p fish_function_path $argv[1]; source $argv[2]; not functions -q fzf-history-widget; and not functions -q __fzf_history_with_merge; and type -q _fzf_preview_file' \
          ${plugin} ${init}
        touch "$out"
      '';
    };
}
