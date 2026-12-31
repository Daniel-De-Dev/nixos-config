{
  lib,
  pkgs,
  modules,
  package,
}:
let
  # TODO: Go trough existing configurations and ensure that they follow this system
  # theme as closely as possible and sourcing its "info" from the centralized
  # point.
  # TODO: Integrate the Linux TTY palette with the shared theme.
  evaluate =
    overrides:
    lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        modules.core-palette
        { my.theme = overrides; }
      ];
    };
  defaults = (evaluate { }).config.my.theme;
  changed =
    (evaluate {
      colors.accent = "#ff00ff";
      colors.surfaceAlternate = "#454545";
      colors.danger = "#ba0000";
      colors.dangerText = "#ff5050";
      colors.warning = "#ffb000";
      colors.success = "#30cc70";
      fonts.sans = "Noto Sans";
      spacing.md = 20;
    }).config.my.theme;
  variant = package.override { theme = changed; };
  css = import ../packages/ags-shell/style.nix {
    inherit lib;
    theme = changed;
  };
  starship = import ../lib/starship.nix { theme = changed; };
  yazi = import ../packages/yazi/theme.nix { theme = changed; };
  fails = value: !(builtins.tryEval (builtins.deepSeq value true)).success;
in
lib.runTests {
  testNoDesktopRequired = {
    expr = (evaluate { }).options.my ? desktop;
    expected = false;
  };
  testPartialOverrideRetainsDefaults = {
    expr = { inherit (changed.colors) accent background; };
    expected = {
      accent = "#ff00ff";
      background = "#161616";
    };
  };
  testSuccessDefault = {
    expr = defaults.colors.success;
    expected = "#42be65";
  };
  testTerminalPaletteUsesSharedColors = {
    expr =
      let
        palette = import ../themes/terminal-palette.nix { inherit (changed) colors; };
      in
      {
        length = builtins.length palette;
        red = builtins.elemAt palette 1;
        green = builtins.elemAt palette 2;
        yellow = builtins.elemAt palette 3;
        blue = builtins.elemAt palette 4;
      };
    expected = {
      length = 16;
      red = "#ff5050";
      green = "#30cc70";
      yellow = "#ffb000";
      blue = "#ff00ff";
    };
  };
  testWarningDefault = {
    expr = defaults.colors.warning;
    expected = "#f1c21b";
  };
  testColorsNeedHashAndSixDigits = {
    expr =
      map (value: fails (evaluate { colors.accent = value; }).config.my.theme.colors)
        [
          "4589ff"
          "#fff"
          "blue"
          "#123456; color: red"
        ];
    expected = [
      true
      true
      true
      true
    ];
  };
  testUnknownRoleRejected = {
    expr = fails (evaluate { colors.typo = "#ffffff"; }).config.my.theme.colors;
    expected = true;
  };
  testInvalidSizesRejected = {
    expr = [
      (fails (evaluate { spacing.md = -1; }).config.my.theme.spacing)
      (fails (evaluate { fontSizes.body = 0; }).config.my.theme.fontSizes)
    ];
    expected = [
      true
      true
    ];
  };
  testOverridesReachStylesheet = {
    expr = lib.all (part: lib.hasInfix part css) [
      "border-left-color: #ff00ff;"
      "background-color: #454545;"
      "background-color: #ba0000;"
      ''font-family: "Noto Sans", sans-serif;''
      "padding: 0 20px;"
    ];
    expected = true;
  };
  testStarshipUsesSharedPalette = {
    expr = {
      inherit (starship) palette;
      colors = starship.palettes.${starship.palette};
    };
    expected = {
      palette = "system";
      colors = {
        background = "#161616";
        surface = "#262626";
        surface_alt = "#454545";
        text = "#f4f4f4";
        muted = "#c6c6c6";
        accent = "#ff00ff";
        error = "#ff5050";
        warning = "#ffb000";
      };
    };
  };
  testStarshipUsesNamedStyles = {
    expr = {
      inherit (starship.directory) style;
      inherit (starship.character) error_symbol;
      inherit (starship.hostname) ssh_only;
    };
    expected = {
      style = "fg:background bg:accent";
      error_symbol = "[❯](bold error)";
      ssh_only = true;
    };
  };
  testYaziUsesSharedPalette = {
    expr = {
      inherit (yazi.app.overall) bg;
      accent = yazi.help.chord.fg;
      error = yazi.notify.title_error.fg;
      warning = yazi.notify.title_warn.fg;
      selected = yazi.indicator.current.bg;
      padding = yazi.indicator.padding;
      fileIcon = (lib.last yazi.icon.conds).fg;
      textIcons = map (entry: entry.fg) yazi.icon.prepend_exts;
    };
    expected = {
      bg = changed.colors.background;
      accent = "#ff00ff";
      error = "#ff5050";
      warning = "#ffb000";
      selected = changed.colors.surfaceSelected;
      padding = {
        open = " ";
        close = " ";
      };
      fileIcon = changed.colors.textMuted;
      textIcons = [
        changed.colors.textMuted
        changed.colors.textMuted
      ];
    };
  };
  testNoUnresolvedPlaceholders = {
    expr = !(lib.hasInfix "var(--" css || lib.hasInfix "@define-color" css);
    expected = true;
  };
  testThemeKeepsBundle = {
    expr = package.bundle.drvPath == variant.bundle.drvPath;
    expected = true;
  };
  testThemeChangesStyleAndLauncher = {
    expr =
      package.stylesheet.drvPath != variant.stylesheet.drvPath
      && package.drvPath != variant.drvPath;
    expected = true;
  };
  testDefaultStylesheetUsesSharedColors = {
    expr = lib.hasInfix "background-color: ${defaults.colors.background};" (
      import ../packages/ags-shell/style.nix {
        inherit lib;
        theme = defaults;
      }
    );
    expected = true;
  };
}
