# Purpose: Manages SSH capabilities and key rotation monitor.
# Scope: Inbound and outbound SSH configuration.
# Invariants:
# - Keys must be generated uniquely per host using ssh-forge script.
# - Strictly consumes routing rules and authorized keys from external data bus.
{ self, ... }: {
  flake.nixosModules.programs-ssh =
    {
      lib,
      config,
      pkgs,
      ...
    }:
    let
      opUsername = config.my.operator.username;
      opEmail = config.my.operator.email;

      hostAuthorizedKeys = config.my.host.ssh.authorizedKeys;
      hostMatchBlocks = config.my.host.ssh.matchBlocks;

      rotationLimitDays = 90;

      forgeScript = builtins.replaceStrings [ "@email@" ] [ opEmail ] (
        builtins.readFile ./scripts/ssh-forge.sh
      );
      monitorScript =
        builtins.replaceStrings [ "@limit@" ] [ (toString rotationLimitDays) ]
          (builtins.readFile ./scripts/ssh-monitor.sh);

      sshForge = pkgs.writeShellApplication {
        name = "ssh-forge";
        runtimeInputs = [ pkgs.openssh ];
        text = forgeScript;
      };

      sshMonitor = pkgs.writeShellApplication {
        name = "ssh-rotation-monitor";
        runtimeInputs = [ pkgs.coreutils ];
        text = monitorScript;
      };

      # -----------------------------------------------------------------------
      # Converts Attrs to SSH Config String
      # -----------------------------------------------------------------------
      compileSshOptions =
        options:
        let
          formatValue =
            v: if builtins.isBool v then (if v then "yes" else "no") else toString v;
        in
        lib.concatStringsSep "\n" (
          lib.mapAttrsToList (k: v: "  ${k} ${formatValue v}") options
        );

      compiledMatchBlocksStr = lib.concatStringsSep "\n\n" (
        lib.mapAttrsToList (host: options: ''
          Host ${host}
          ${compileSshOptions options}
        '') hostMatchBlocks
      );

    in
    {
      imports = [ self.nixosModules.core-identity ];

      options.my.programs.ssh.enable = lib.mkEnableOption "SSH capabilities";

      config = lib.mkIf config.my.programs.ssh.enable {
        assertions = [
          {
            assertion = config.users.users.${opUsername}.isNormalUser or false;
            message = "SSH requires the primary operator to be a normal user; enable core-operator or define users.users for my.operator.username.";
          }
        ];
        environment.systemPackages = [
          sshForge
          sshMonitor
        ];

        # ---------------------------------------------------------------------
        # Outbound Configuration & Routing
        # ---------------------------------------------------------------------
        programs.ssh = {
          startAgent = true;

          extraConfig = ''
            ${compiledMatchBlocksStr}

            Host *
              AddKeysToAgent yes
              ServerAliveInterval 60
              ServerAliveCountMax 3
              HashKnownHosts yes
              UpdateHostKeys ask
          '';
        };

        # ---------------------------------------------------------------------
        # Inbound Configuration & Hardening
        # ---------------------------------------------------------------------
        # TODO: Clarify ownership of the primary-operator SSH access policy.
        # core-operator currently supplies AllowUsers and the effective-key
        # assertion; this module accepts an independently defined normal user.
        # Ensure managed SSH cannot silently lose those guarantees when the
        # operator module is replaced. Decide which protections are required
        # for native OpenSSH without this profile, avoid duplicate/conflicting
        # key definitions, and keep account creation separate from SSH policy.
        # Test with core-operator and a separately supplied operator, direct
        # authorizedKeys.keys and keyFiles, missing keys under public-key-only
        # authentication, and SSH disabled. Do not loosen authentication or
        # inadvertently expose another user; verify a real login before rollout.
        services.openssh = {
          enable = true;
          openFirewall = false; # Host must explicitly open port 22

          # TODO: Evaluate NixOS's new hybrid ML-DSA44/Ed25519 host-key
          # default with OpenSSH 10.6p2. Check upstream algorithm support and
          # any required opt-in, client compatibility, rotation/known_hosts
          # and authorized-key procedures. Keep the existing trusted Ed25519
          # host key; stage and verify new keys without accepting unknown keys
          # or locking out existing SSH clients.
          hostKeys = [
            {
              path = "/etc/ssh/ssh_host_ed25519_key";
              type = "ed25519";
            }
          ];

          settings = {
            PermitRootLogin = "no";
            PasswordAuthentication = false;
            KbdInteractiveAuthentication = false;
            PubkeyAuthentication = true;
            AuthenticationMethods = "publickey";

            # TODO: Review the explicit algorithm lists against current OpenSSH
            # defaults; test mlkem768x25519-sha256 (hybrid post-quantum KEX) and
            # prefer modern, interoperable algorithms without weakening the cipher/
            # MAC or authentication policy. Verify ssh -Q kex, sshd -t/-T and a
            # real negotiated session before changing production settings.
            # Hardened Cryptography
            KexAlgorithms = [
              "sntrup761x25519-sha512@openssh.com"
              "curve25519-sha256"
              "curve25519-sha256@libssh.org"
              "diffie-hellman-group18-sha512"
              "diffie-hellman-group16-sha512"
            ];
            Ciphers = [
              "chacha20-poly1305@openssh.com"
              "aes256-gcm@openssh.com"
              "aes128-gcm@openssh.com"
            ];
            Macs = [
              "hmac-sha2-512-etm@openssh.com"
              "hmac-sha2-256-etm@openssh.com"
            ];

            # Feature Restriction
            X11Forwarding = false;
            AllowAgentForwarding = "no";
            AllowTcpForwarding = "no";
            AllowStreamLocalForwarding = "no";
            PermitTunnel = "no";

            # Connection Limits
            MaxStartups = "10:30:60";
            MaxSessions = 3;
            MaxAuthTries = 3;
            LoginGraceTime = "20s";
            ClientAliveInterval = 300;
            ClientAliveCountMax = 2;
            LogLevel = "VERBOSE";
          };
        };

        users.users.${opUsername}.openssh.authorizedKeys.keys =
          lib.mkIf config.services.openssh.enable hostAuthorizedKeys;

        # ---------------------------------------------------------------------
        # Background Rotation Monitor
        # ---------------------------------------------------------------------
        systemd.user.services.ssh-rotation-monitor = {
          description = "Monitor SSH key age and notify if rotation is required";
          # Optional desktop notification executable, if installed in the
          # system profile. The monitor always reports to the journal.
          path = [ "/run/current-system/sw" ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${lib.getExe sshMonitor}";
            NoNewPrivileges = true;
            ProtectSystem = "strict";
            ProtectHome = "read-only";
            PrivateTmp = true;
            MemoryDenyWriteExecute = true;
          };
        };

        systemd.user.timers.ssh-rotation-monitor = {
          description = "Daily trigger for SSH rotation monitor";
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "daily";
            Persistent = true;
          };
        };
      };
    };
}
