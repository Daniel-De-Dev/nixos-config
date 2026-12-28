# Purpose: Base runtime hygiene and lifecycle maintenance.
# Scope: All managed machines.
# Invariants:
# - Fully agnostic of physical form factors, storage topologies, graphics hardware.
# - No conditional toggles (`mkIf`); host inherits profile explicitly.
_: {
  flake.nixosModules.core =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      nixBaseVersion = "2.36.1";
      nixBaseSourceHash = "sha256-CjvipPJ0aDtROtG9A9M/hKnP13+ZJCgei31KsIwUMN4=";
      storeRetentionDays = 30;
    in
    {
      # Patch the complete modular Nix package, not just the GC executable.
      # Source: https://github.com/NixOS/nix/pull/14725
      # PR head: 94ce356993e40f5189583070376906491c387031
      nixpkgs.overlays = [
        (
          _: prev:
          let
            base =
              prev.nixVersions.nixComponents_2_36
                or (throw "Nix usage GC requires nixpkgs containing Nix 2.36.1; update nixpkgs first.");
            patched = base.appendPatches [ ./patches/nix-14725-2.36.1.patch ];
          in
          {
            nix =
              assert lib.assertMsg (base.version == nixBaseVersion)
                "Nix usage GC patch needs rebasing: expected Nix ${nixBaseVersion}, got ${base.version}.";
              assert lib.assertMsg (
                (base.src.outputHash or null) == nixBaseSourceHash
              ) "Nix usage GC patch needs review: the upstream Nix source hash changed.";
              assert lib.assertMsg (
                patched.version == base.version
              ) "The patched Nix source must have the same base version.";
              patched.nix-everything // { usageGcBaseVersion = base.version; };
          }
        )
      ];

      nix = {
        package =
          assert lib.assertMsg (
            (pkgs.nix.usageGcBaseVersion or null) == nixBaseVersion
          ) "The Nix daemon and CLI must use the patched Nix package.";
          pkgs.nix;
        settings = {
          sandbox = true;
          require-sigs = true;
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          trusted-users = [
            "root"
            "@wheel"
          ];
          allowed-users = [ "@wheel" ];
          auto-optimise-store = true;
        };

        optimise = {
          automatic = true;
          dates = [ "weekly" ];
        };

        gc = {
          automatic = true;
          dates = "weekly";
          options = "--delete-older-than 7d --delete-paths-older-than ${toString storeRetentionDays}d";
        };

        registry.nixpkgs.to = {
          type = "path";
          inherit (pkgs) path;
        };

        nixPath = [ "nixpkgs=flake:nixpkgs" ];
      };

      systemd = {
        services.nix-store-verify = {
          description = "Verify Nix store contents";
          serviceConfig = {
            Type = "oneshot";
            IOSchedulingClass = "idle";
            CPUSchedulingPolicy = "idle";
            ExecStart = "${config.nix.package}/bin/nix-store --verify --check-contents";
          };
        };

        timers.nix-store-verify = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "weekly";
            Persistent = true;
          };
        };
      };

      boot.kernel.sysctl = {
        # System Limits
        "kernel.panic" = 10;
        "kernel.core_uses_pid" = 1;
        "kernel.pid_max" = 4 * 1024 * 1024;
        "fs.inotify.max_user_watches" = 512 * 1024;
        "fs.file-max" = 9223372036854775807; # INT64_MAX
      };

      boot.tmp = {
        useTmpfs = true;
        cleanOnBoot = true;
      };

      # Prevent Log Bloat
      services.journald.settings.Journal = {
        SystemMaxUse = "250M";
        SystemMaxFileSize = "50M";
      };
    };
}
