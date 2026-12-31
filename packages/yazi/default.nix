# One configured Yazi package for the installed and preview desktops.
{ pkgs, theme }:
let
  settings = import ./settings.nix { inherit pkgs theme; };
  package = pkgs.yazi.override {
    inherit settings;
    extraPackages = [ pkgs.xdg-utils ];
    initLua = pkgs.writeText "yazi-init.lua" (
      builtins.replaceStrings [ "@textMuted@" ] [ theme.colors.textMuted ] (
        builtins.readFile ./init.lua
      )
    );
  };
in
package.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    inherit settings;
  };

  # The desktop composition supplies the MIME-aware XDG terminal entry.
  # Keep the rest of upstream's share directory (completion, man pages, icon)
  # without a second, differently launched Yazi application in the app picker.
  buildCommand = old.buildCommand + ''
    originalShare="$(readlink "$out/share")"
    rm "$out/share"
    mkdir "$out/share"
    for entry in "$originalShare"/*; do
      if [[ "$(basename "$entry")" != applications ]]; then
        ln -s "$entry" "$out/share/"
      fi
    done
  '';
})
