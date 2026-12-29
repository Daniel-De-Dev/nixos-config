# Purpose: Automated Google Drive mount using rclone.
# Scope: Primary operator mount provisioning.
# Invariants:
# - Requires full VFS caching.
{ self, ... }: {
  flake.nixosModules.services-google-drive =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    let
      cfg = config.my.services.google-drive;
      opUsername = config.my.operator.username;
    in
    {
      imports = [ self.nixosModules.core-identity ];

      options.my.services.google-drive = {
        enable = lib.mkEnableOption "Google Drive automatic sync/mount";
        mountPoint = lib.mkOption {
          type = lib.types.str;
          default = "${
            config.users.users.${opUsername}.home or "/home/${opUsername}"
          }/GoogleDrive";
          description = "Absolute path where Google Drive will be mounted.";
        };
        remoteName = lib.mkOption {
          type = lib.types.str;
          default = "gdrive";
          description = "The name of the rclone remote configuration.";
        };
      };

      # TODO: Generalize this Google Drive-specific module into an rclone
      # remote filesystem module. Parameterize remote, mount point and service
      # identity/cache policy; preserve existing host options via migration or
      # aliases and test the current Drive remote before expanding backends.

      # TODO: Encrypt rclone.conf and retrieve its password from a secure
      # per-user credential source (e.g. sops-managed runtime secret and
      # --password-command, if supported). Test unattended login/remount
      # and token refresh; never store credentials or command output in the
      # Nix store, repository, shell history or journal.

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = config.users.users.${opUsername}.isNormalUser or false;
            message = "Google Drive requires the primary operator to be a normal user; enable core-operator or define users.users for my.operator.username.";
          }
          {
            assertion = config.programs.fuse.enable;
            message = "Google Drive's rclone mount requires programs.fuse.enable and its fusermount wrapper.";
          }
        ];
        environment.systemPackages = [ pkgs.rclone ];

        programs.fuse = {
          enable = true;
          userAllowOther = true;
        };

        systemd.user.services.google-drive-mount = {
          description = "Mount Google Drive via rclone";
          unitConfig.ConditionUser = opUsername;
          wantedBy = [ "default.target" ];
          # TODO: Re-test rclone 1.76.1 mount failure cleanup and VFS cache
          # handling across offline login, delayed DNS, reconnect and unmount.
          # The user network-online target did not guarantee DNS readiness;
          # validate that login never blocks and cached writes are preserved.
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          path = [ "/run/wrappers" ];

          serviceConfig = {
            ExecStartPre = [
              "-/run/wrappers/bin/fusermount3 -u -q -z ${cfg.mountPoint}"
              "${pkgs.coreutils}/bin/mkdir -p ${cfg.mountPoint}"
            ];
            ExecStart = ''
              ${pkgs.rclone}/bin/rclone mount ${cfg.remoteName}: ${cfg.mountPoint} \
                --vfs-cache-mode full \
                --vfs-cache-max-size 50G \
                --vfs-cache-max-age 24h \
                --vfs-write-back 30s \
                --vfs-fast-fingerprint \
                --dir-cache-time 8760h \
                --attr-timeout 8760h \
                --poll-interval 10s \
                --log-level INFO
            '';
            ExecStop = "-/run/wrappers/bin/fusermount3 -u -q -z ${cfg.mountPoint}";
            Restart = "on-failure";
            # TODO: Compare native systemd RestartSteps/RestartMaxDelaySec
            # exponential backoff with constant retries, and rclone mount readiness/
            # Type=notify if supported. Verify eventual recovery, mount state,
            # stale mount cleanup and bounded retry/load while offline.
            RestartSec = "10s";
          };
        };
      };
    };
}
