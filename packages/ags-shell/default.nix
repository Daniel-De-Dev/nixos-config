{
  lib,
  ags,
  astal,
  callPackage,
  stdenvNoCC,
  glib,
  gjs,
  gtk4,
  gobject-introspection,
  wrapGAppsHook4,
  adwaita-icon-theme,
  gtk4-layer-shell,
  makeWrapper,
  symlinkJoin,
  hyprland,
  uwsm,
  writeText,
  xdg-terminal-exec,
  theme ? import ../../themes/carbon-dark.nix,
}:
let
  clipboard = callPackage ../clipboard { };
  stylesheet = writeText "ags-shell.css" (
    import ./style.nix { inherit lib theme; }
  );
  bundle = stdenvNoCC.mkDerivation {
    pname = "ags-shell";
    version = "0.2.0";
    src = lib.fileset.toSource {
      root = ./src;
      fileset = lib.fileset.fileFilter (
        file: file.hasExt "ts" || file.hasExt "tsx"
      ) ./src;
    };
    nativeBuildInputs = [
      ags
      gobject-introspection
      wrapGAppsHook4
      makeWrapper
    ];
    buildInputs = [
      glib
      gjs
      gtk4
      gtk4-layer-shell
      astal.astal4
      astal.io
      adwaita-icon-theme
    ];
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"
      ags bundle app.ts "$out/bin/ags-shell" --gtk 4
      makeWrapper ${lib.getExe ags} "$out/bin/ags-shell-request" \
        --add-flags "request --instance nixos-shell"
      runHook postInstall
    '';

    meta = {
      description = "AGS desktop shell with window, shortcut, application, and clipboard search";
      mainProgram = "ags-shell";
      platforms = lib.platforms.linux;
    };
  };
in
symlinkJoin {
  inherit (bundle) name;
  paths = [ bundle ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/ags-shell" \
      --set AGS_SHELL_STYLE ${stylesheet} \
      --set AGS_SHELL_INSTANCE nixos-shell \
      --prefix XDG_DATA_DIRS : ${adwaita-icon-theme}/share \
      --prefix PATH : ${
        lib.makeBinPath [
          (lib.getBin glib)
          hyprland
          uwsm
          xdg-terminal-exec
          clipboard
        ]
      }
  '';
  passthru = { inherit bundle stylesheet clipboard; };
  inherit (bundle) meta;
}
