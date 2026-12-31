# Translate the shared semantic theme to Starship's native named palette.
{ theme }:
(builtins.fromTOML (builtins.readFile ../modules/programs/fish/starship.toml))
// {
  palettes.system = {
    inherit (theme.colors)
      background
      surface
      text
      accent
      warning
      ;
    surface_alt = theme.colors.surfaceAlternate;
    muted = theme.colors.textMuted;
    error = theme.colors.dangerText;
  };
}
