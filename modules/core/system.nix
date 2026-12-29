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
      # TODO: Track Nix PR #14725 and the released --delete-paths-older-than
      # implementation. Once shipped at the pinned nixpkgs version, test the
      # 30-day usage retention policy, generation retention and CLI/daemon
      # version match in a disposable test store before removing the
      # overlay and its source/version guards; preserve live GC roots.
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
          # TODO: Trial Nix 2.35+ http3 = true on representative binary-cache
          # downloads; confirm the actual linked libcurl supports HTTP/3 and compare
          # throughput/reliability with fallback. Check new filetransfer-retry-*
          # backoff settings only if default retry behavior needs tuning.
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

        # TODO: Benchmark flake evaluation, source copying and rebuilds with
        # Nix 2.35/2.36 lazy source materialization and allocator changes.
        #
        # TODO: Evaluate Nix 2.36 use-cgroups/build resource accounting
        # (CPU/memory/I/O, delegation and required features) before
        # enabling it; use nix version --json in diagnostics where useful.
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

      programs.fish.shellAbbrs = lib.mkIf (
        config.programs.fish.enable && config.nix.gc.automatic
      ) { ngc = "sudo systemctl start nix-gc.service"; };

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

      # TODO: Evaluate xdg.directories.enable = true (new native NixOS
      # module). Verify default XDG_CONFIG_HOME, DATA_HOME, CACHE_HOME and
      # STATE_HOME in interactive shells and graphical user services; confirm
      # apps still find existing data and don't duplicate/move it unexpectedly.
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
