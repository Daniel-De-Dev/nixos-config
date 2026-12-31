# Self-contained lock screen. No mutable dotfiles or desktop screenshots.
{
  lib,
  pkgs,
  wrapper-manager,
  theme,
  wallpaper,
  blurSize ? 8,
  blurPasses ? 3,
  batteryId ? null,
  fingerprint ? false,
  hyprland ? pkgs.hyprland,
}:
let
  batteryStatus = pkgs.writeShellApplication {
    name = "hyprlock-battery";
    text = ''
      battery_id=${lib.escapeShellArg (if batteryId == null then "" else batteryId)}
      low_color=${lib.escapeShellArg theme.colors.warning}
    ''
    + builtins.readFile ./battery.sh;
  };
  capsLockStatus = pkgs.writeShellApplication {
    name = "hyprlock-capslock";
    runtimeInputs = [
      hyprland
      pkgs.jq
      pkgs.coreutils
    ];
    text = builtins.readFile ./capslock.sh;
  };
  configText = import ./config.nix {
    inherit
      lib
      theme
      wallpaper
      blurSize
      blurPasses
      fingerprint
      ;
    dateCommand = "${pkgs.coreutils}/bin/date '+%A, %d %B %Y'";
    batteryCommand = lib.getExe batteryStatus;
    capsLockCommand = lib.getExe capsLockStatus;
  };
  configFile = pkgs.writeText "hyprlock.conf" configText;
  wrapped = wrapper-manager.lib {
    inherit pkgs;
    modules = [
      {
        wrappers.hyprlock = {
          basePackage = pkgs.hyprlock;
          programs.hyprlock = {
            prependFlags = [
              "--config"
              configFile
              "--grace"
              "0"
            ];
            env.FONTCONFIG_FILE.value = pkgs.makeFontsConf {
              fontDirectories = theme.fonts.packages;
            };
          };
        };
      }
    ];
  };
in
assert lib.assertMsg (lib.versionAtLeast pkgs.hyprlock.version "0.9.7")
  "The wallpaper-only Hyprlock profile requires Hyprlock >= 0.9.7 for general:disable_screencopy.";
wrapped.config.wrappers.hyprlock.wrapped.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    inherit
      configFile
      configText
      batteryStatus
      capsLockStatus
      ;
  };
})
