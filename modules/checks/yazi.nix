_: {
  perSystem =
    { lib, pkgs, ... }:
    let
      theme =
        (lib.evalModules {
          specialArgs = { inherit pkgs; };
          modules = [ ../../themes/module.nix ];
        }).config.my.theme;
      yazi = import ../../packages/yazi { inherit pkgs theme; };
      # Explicit providers avoid pulling the full desktop/browser into this check.
      desktop = import ../../packages/hyprland/desktop.nix {
        inherit lib pkgs theme;
        fileManager = yazi;
        terminal = {
          id = "foot";
          package = pkgs.foot;
          desktopId = "foot.desktop";
        };
        browser = null;
        emojiPicker = null;
        calculator = null;
      };
      python = pkgs.python3.withPackages (ps: [ ps.pexpect ]);
    in
    {
      checks.yazi =
        assert desktop.mimeDefaults."inode/directory" == "yazi-foot.desktop";
        assert desktop.environment.FILEMANAGER == lib.getExe yazi;
        pkgs.runCommand "yazi-config-check"
          { nativeBuildInputs = [ pkgs.desktop-file-utils ]; }
          ''
            desktop=${desktop.fileManagerDesktop}/share/applications/yazi-foot.desktop
            desktop-file-validate "$desktop"
            grep -F '${lib.getExe yazi} %f' "$desktop"
            grep -F 'inode/directory;' "$desktop"
            test ! -e ${yazi}/share/applications/yazi.desktop
            ${python}/bin/python3 ${../../tests/yazi.py} ${lib.getExe yazi} \
              '${theme.colors.textMuted}' '${theme.colors.surfaceSelected}'
            touch "$out"
          '';
    };
}
