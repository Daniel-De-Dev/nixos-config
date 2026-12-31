{ inputs, self, ... }: {
  perSystem =
    { lib, pkgs, ... }:
    let
      failures = import ../../tests/hyprlock.nix {
        inherit lib;
        inherit (inputs.nixpkgs.lib) nixosSystem;
        modules = self.nixosModules;
      };
      theme =
        (lib.evalModules {
          specialArgs = { inherit pkgs; };
          modules = [ ../../themes/module.nix ];
        }).config.my.theme;
      lockScreen = pkgs.callPackage ../../packages/hyprlock {
        inherit (inputs) wrapper-manager;
        inherit theme;
        wallpaper = ../desktop/hyprland/src/wallpaper.jpg;
      };
      fakeHyprland = pkgs.writeShellScriptBin "hyprctl" ''
        test "$#" -eq 2
        test "$1" = "-j"
        test "$2" = "devices"
        printf '%s\n' "$HYPRLOCK_TEST_DEVICES"
        exit "''${HYPRLOCK_TEST_EXIT:-0}"
      '';
      capsLockFixture = lockScreen.override { hyprland = fakeHyprland; };
      warningVariant = lockScreen.override {
        theme = theme // {
          colors = theme.colors // {
            warning = "#ffb000";
          };
        };
      };
    in
    {
      checks.hyprlock =
        assert lib.assertMsg (
          failures == [ ]
        ) "Hyprlock tests failed: ${builtins.toJSON failures}";
        pkgs.runCommand "hyprlock-tests" { } ''
          # Build the real wrapper and shellcheck the baked status helpers.
          test -x ${lib.getExe lockScreen}
          export HYPRLOCK_POWER_SUPPLY_DIR="$TMPDIR/supplies"
          mkdir -p "$HYPRLOCK_POWER_SUPPLY_DIR"
          test -z "$(${lib.getExe lockScreen.batteryStatus})"
          mkdir -p "$HYPRLOCK_POWER_SUPPLY_DIR/BAT0"
          printf 'Battery\n' > "$HYPRLOCK_POWER_SUPPLY_DIR/BAT0/type"
          printf '73\n' > "$HYPRLOCK_POWER_SUPPLY_DIR/BAT0/capacity"
          printf 'Charging\n' > "$HYPRLOCK_POWER_SUPPLY_DIR/BAT0/status"
          test "$(${lib.getExe lockScreen.batteryStatus})" = 'Battery 73% · Charging'
          printf '10\n' > "$HYPRLOCK_POWER_SUPPLY_DIR/BAT0/capacity"
          printf 'Discharging\n' > "$HYPRLOCK_POWER_SUPPLY_DIR/BAT0/status"
          test "$(${lib.getExe lockScreen.batteryStatus})" = '<span foreground="${theme.colors.warning}">Battery 10% · Discharging</span>'
          test "$(${lib.getExe warningVariant.batteryStatus})" = '<span foreground="#ffb000">Battery 10% · Discharging</span>'
          printf 'Device\n' > "$HYPRLOCK_POWER_SUPPLY_DIR/BAT0/scope"
          test -z "$(${lib.getExe lockScreen.batteryStatus})"
          test -x ${lib.getExe lockScreen.capsLockStatus}
          capslock=${lib.getExe capsLockFixture.capsLockStatus}
          # Only the active keyboard is relevant, even with conflicting LEDs.
          actual=$(HYPRLOCK_TEST_DEVICES='{"keyboards":[{"main":false,"capsLock":false},{"main":true,"capsLock":true}]}' "$capslock")
          test "$actual" = 'Caps Lock is on'
          actual=$(HYPRLOCK_TEST_DEVICES='{"keyboards":[{"main":false,"capsLock":true},{"main":true,"capsLock":false}]}' "$capslock")
          test -z "$actual"
          for devices in '{"keyboards":[]}' '{"keyboards":[{"main":true}]}' \
            '{"keyboards":[{"main":true,"capsLock":true},{"main":true,"capsLock":false}]}' 'invalid'; do
            actual=$(HYPRLOCK_TEST_DEVICES="$devices" "$capslock")
            test "$actual" = 'Caps Lock status unavailable'
          done
          actual=$(HYPRLOCK_TEST_EXIT=1 HYPRLOCK_TEST_DEVICES='{"keyboards":[{"main":true,"capsLock":false}]}' "$capslock")
          test "$actual" = 'Caps Lock status unavailable'
          touch "$out"
        '';
    };
}
