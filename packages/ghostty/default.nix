# A configured Ghostty package shared by the installed and preview desktops.
# Retain upstream resources, terminfo, desktop ID and native D-Bus activation.
{
  lib,
  pkgs,
  ghostty,
  theme ?
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [ ../../themes/module.nix ];
    }).config.my.theme,
}:
let
  configText = import ./config.nix { inherit lib theme; };
  configDir = pkgs.writeTextDir "ghostty/config.ghostty" configText;
  configFile = "${configDir}/ghostty/config.ghostty";
  renderLauncher =
    executable: dir:
    builtins.replaceStrings
      [ "@ghostty@" "@configFile@" "@configDir@" ]
      [ "${executable}" "${dir}/ghostty/config.ghostty" "${dir}" ]
      (builtins.readFile ./launch.sh);
  launcher = pkgs.writeShellScript "configured-ghostty" (
    renderLauncher (lib.getExe ghostty) configDir
  );
  desktopId = "com.mitchellh.ghostty.desktop";
in
assert lib.assertMsg (lib.versionAtLeast ghostty.version "1.4.0")
  "The configured Ghostty requires 1.4+ (native +ssh and terminal settings).";
pkgs.symlinkJoin {
  name = "ghostty-configured-${ghostty.version}";
  paths = [ ghostty ];
  inherit (ghostty) meta;
  passthru = {
    inherit
      configDir
      configFile
      configText
      desktopId
      renderLauncher
      ;
  };

  # The Nixpkgs desktop file invokes ghostty by name, while the D-Bus and
  # systemd service Exec lines embed the original store path. All three
  # launch paths must use our configured entry point, not the base package.
  postBuild = ''
    rm "$out/bin/ghostty"
    ln -s "${launcher}" "$out/bin/ghostty"

    copyForEdit() {
      local rel="$1"
      rm "$out/$rel"
      install -m644 "${ghostty}/$rel" "$out/$rel"
    }

    desktop=share/applications/${desktopId}
    copyForEdit "$desktop"
    substituteInPlace "$out/$desktop" \
      --replace-fail 'Exec=ghostty' "Exec=$out/bin/ghostty"

    dbus=share/dbus-1/services/com.mitchellh.ghostty.service
    copyForEdit "$dbus"
    substituteInPlace "$out/$dbus" \
      --replace-fail '${lib.getExe ghostty}' "$out/bin/ghostty"

    # Upstream chooses lib/ or share/ according to its packaging mode.
    found=0
    for prefix in share lib; do
      unit="$prefix/systemd/user/app-com.mitchellh.ghostty.service"
      if [[ -f "$out/$unit" ]]; then
        copyForEdit "$unit"
        substituteInPlace "$out/$unit" \
          --replace-fail '${lib.getExe ghostty}' "$out/bin/ghostty"
        found=1
      fi
    done
    if [[ $found != 1 ]]; then
      echo 'Ghostty systemd activation unit changed; review the wrapper.' >&2
      exit 1
    fi
  '';
}
