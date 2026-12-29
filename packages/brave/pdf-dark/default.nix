# Render the local PDF viewer using the same semantic theme as the desktop.
{ pkgs, theme }:
let
  inherit (theme) colors fontSizes spacing;
  viewer = pkgs.replaceVars ./viewer.html {
    inherit (colors)
      background
      surface
      surfaceHover
      text
      borderStrong
      focus
      ;
    fontFamily = builtins.toJSON theme.fonts.sans;
    fontSize = toString fontSizes.body;
    spacingSm = toString spacing.sm;
    spacingLg = toString spacing.lg;
  };
in
pkgs.runCommand "brave-pdf-dark" { } ''
  mkdir -p "$out"
  cp ${./manifest.json} "$out/manifest.json"
  cp ${viewer} "$out/viewer.html"
  cp ${./viewer.js} "$out/viewer.js"
''
