_: {
  perSystem =
    { lib, pkgs, ... }:
    let
      theme =
        (lib.evalModules {
          specialArgs = { inherit pkgs; };
          modules = [ ../../themes/module.nix ];
        }).config.my.theme;
      browser = import ../../packages/brave/desktop.nix { inherit pkgs theme; };
    in
    {
      checks.brave-pdf = pkgs.runCommand "brave-pdf-check" { } ''
        extension=${browser.pdfDark}
        cmp "$extension/manifest.json" ${../../packages/brave/pdf-dark/manifest.json}
        cmp "$extension/viewer.js" ${../../packages/brave/pdf-dark/viewer.js}
        for color in ${
          lib.escapeShellArgs (
            with theme.colors;
            [
              background
              surface
              surfaceHover
              text
              borderStrong
              focus
            ]
          )
        }; do
          grep -F -- "$color" "$extension/viewer.html"
        done
        grep -F 'filter: invert(1)' "$extension/viewer.html"
        touch "$out"
      '';
      checks.brave-launch =
        pkgs.runCommand "brave-launch-check"
          { nativeBuildInputs = [ pkgs.desktop-file-utils ]; }
          ''
            launcher=${lib.getExe browser.package}
            test -x "$launcher"
            for desktop in brave-browser com.brave.Browser; do
              entry=${browser.package}/share/applications/$desktop.desktop
              desktop-file-validate "$entry"
              grep -F "Exec=$launcher" "$entry"
            done
            grep -aF -- '--force-dark-mode' "$launcher"
            grep -aF -- '--load-extension=${browser.pdfDark}' "$launcher"
            grep -aF -- '--enable-wayland-ime' "$launcher"
            touch "$out"
          '';
    };
}
