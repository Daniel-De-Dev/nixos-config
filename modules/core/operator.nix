# Purpose: Establish primary administrative identity and baseline access control.
# Scope: Authentication, permissions, operator identity.
# Invariants:
# - No user-space software, dotfiles, or shell configuration.
# - Imperative user management disabled.
{ self, ... }: {
  flake.nixosModules.core-operator =
    { lib, config, ... }:
    let
      cfg = config.my.operator;
    in
    {
      imports = [ self.nixosModules.core-identity ];

      config = {
        users.mutableUsers = false;
        users.users.root.hashedPassword = "!";

        users.groups.${cfg.username} = { };

        users.users.${cfg.username} = {
          isNormalUser = true;
          description = "Primary System Operator";
          inherit (cfg) hashedPassword;
          group = cfg.username;

          # TODO: Audit and localize hardware-specific operator permissions.
          # Keep intentional administration groups (wheel/systemd-journal) here.
          # Review video, audio, render, input and dialout against actual needs
          # and logind/session ACLs; let the owning hardware/application module
          # or host grant only groups it actually requires. In particular,
          # avoid unnecessary raw input-device access. Preserve required
          # graphics/audio/serial workflows on both existing hosts, and verify
          # a minimal headless operator has no unneeded hardware groups.
          extraGroups = [
            "wheel"
            "video"
            "audio"
            "render"
            "input"
            "systemd-journal"
            "dialout"
          ]
          ++ lib.optional config.networking.networkmanager.enable "networkmanager";

          openssh.authorizedKeys.keys = lib.mkIf config.services.openssh.enable (
            lib.mkDefault config.my.host.ssh.authorizedKeys
          );
        };

        # Security: Restrict SSH to the operator
        services.openssh.settings.AllowUsers = lib.mkIf config.services.openssh.enable [
          cfg.username
        ];

        assertions = [
          {
            assertion =
              let
                sshEnabled = config.services.openssh.enable;
                passAuthDisabled =
                  config.services.openssh.settings.PasswordAuthentication == false;
                hasKeys =
                  config.users.users.${cfg.username}.openssh.authorizedKeys.keys != [ ]
                  || config.users.users.${cfg.username}.openssh.authorizedKeys.keyFiles != [ ];
              in
              (sshEnabled && passAuthDisabled) -> hasKeys;
            message = ''
              Primary operator '${cfg.username}' whitelisted for SSH, but no effective authorized keys or key files are configured.
              Populate my.host.ssh.authorizedKeys or the operator's authorizedKeys options.
              PasswordAuthentication disabled. Machine inaccessible over network.
            '';
          }
          {
            assertion = cfg.hashedPassword != "!";
            message = ''
              The primary operator '${cfg.username}' has no 'hashedPassword' set (defaults to '!').
              Because imperative user management (mutableUsers) is disabled and root is locked,
              you must provide a valid hash to prevent being permanently locked out of local logins and sudo.
            '';
          }
        ];
      };
    };
}
