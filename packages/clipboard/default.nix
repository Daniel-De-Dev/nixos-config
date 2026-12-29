# Session-only clipboard history shared by the installed desktop and preview.
{
  lib,
  cliphist,
  ffmpeg-headless,
  python3,
  wl-clipboard,
  writeShellApplication,
}:
let
  python = python3.withPackages (ps: [ ps.pillow ]);
  # TODO: Remove wl-clipboard-mime.patch once a nixpkgs wl-clipboard
  # release includes upstream PR #297 (CLIPBOARD_TYPE in --watch mode).
  # The current 2.3.0 recipe lacks it even though upstream merged it;
  # verify text, images, file MIME and clipboard tests with vanilla package.
  clipboard = wl-clipboard.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./wl-clipboard-mime.patch ];
  });
in
writeShellApplication {
  name = "ags-clipboard";
  runtimeInputs = [
    clipboard
    cliphist
    ffmpeg-headless
  ];
  text = ''
    exec ${lib.getExe python} ${./clipboard.py} "$@"
  '';
  meta.description = "Bounded, session-only Wayland clipboard history";
}
