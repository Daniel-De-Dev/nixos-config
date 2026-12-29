# Optional Fish integration exists only when this terminal is selected.
{ pkgs, theme }:
let
  package = pkgs.callPackage ./. { inherit theme; };
in
{
  inherit package;
  id = "ghostty";
  inherit (package) desktopId;
  fishInit = builtins.readFile ./fish.fish;
}
