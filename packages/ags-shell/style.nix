# Render GTK4 CSS from the shared theme without embedding it in JavaScript.
{ lib, theme }:
let
  values = {
    fontSans = builtins.toJSON theme.fonts.sans;
    # 0xa6 / 255 preserves the existing approximately 65% modal scrim.
    color-overlayScrim = "${theme.colors.overlay}a6";
  }
  // lib.mapAttrs' (
    name: value: lib.nameValuePair "color-${name}" value
  ) theme.colors
  // lib.mapAttrs' (
    name: value: lib.nameValuePair "fontSize-${name}" "${toString value}px"
  ) theme.fontSizes
  // lib.mapAttrs' (
    name: value: lib.nameValuePair "spacing-${name}" "${toString value}px"
  ) theme.spacing;
  render = lib.replaceStrings (map (name: "var(--${name})") (
    builtins.attrNames values
  )) (builtins.attrValues values);
in
render (builtins.readFile ./src/style.css)
+ "\n"
+ render (builtins.readFile ./src/widget/window-switcher.css)
