# Purpose: VPN client support and managed VPN profiles.
# Scope: NetworkManager VPN integration.
{ self, ... }: {
  flake.nixosModules.services-vpn =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.services.vpn;
      profiles = config.my.host.network.vpnProfiles;

      # TODO: Re-test OpenConnect SSO with 9.21 and an unmodified
      # networkmanager-openconnect package in an isolated test. Its plugin
      # version 1.2.10 is unchanged; keep GIO_EXTRA_MODULES and WebKit workaround
      # unless browser, certificate validation, sign-in and reconnect all work.

      # The embedded SSO browser needs GIO's separately packaged TLS backend.
      openconnectPlugin = pkgs.networkmanager-openconnect.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.makeWrapper ];
        postFixup = (old.postFixup or "") + ''
          wrapProgram "$out/libexec/nm-openconnect-auth-dialog" \
            --prefix GIO_EXTRA_MODULES : "${pkgs.glib-networking}/lib/gio/modules"
        '';
      });
    in
    {
      imports = [ self.nixosModules.core-identity ];

      options.my.services.vpn.enable = lib.mkEnableOption "VPN support";

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = config.networking.networkmanager.enable;
            message = "my.services.vpn requires NetworkManager.";
          }
          {
            assertion = config.services.resolved.enable;
            message = "my.services.vpn requires systemd-resolved.";
          }
        ]
        ++ lib.mapAttrsToList (name: _: {
          assertion = builtins.match "[a-zA-Z0-9][a-zA-Z0-9_.-]*" name != null;
          message = "VPN profile IDs must use letters, digits, dots, underscores or hyphens.";
        }) profiles;

        # TODO: Investigate nm-applet GTK_IS_WIDGET scale-factor warnings
        # after AGS v3/GTK4 migration. Evaluate a native Astal network/tray
        # widget instead of nm-applet; test Wi-Fi, wired network, VPN state,
        # connecting/disconnecting, SSO authentication dialogue
        # and secrets. Retain the NetworkManager plugin/dialog and applet
        # if native AGS cannot replicate the required authentication UX.
        # The desktop may choose nm-applet; the VPN does not require it.
        systemd.user.services.nm-applet = lib.mkIf config.programs.nm-applet.enable {
          environment.WEBKIT_DISABLE_DMABUF_RENDERER = "1";
          serviceConfig = {
            Restart = "on-failure";
            RestartSec = 2;
          };
        };

        networking.networkmanager = {
          plugins = [
            openconnectPlugin
            pkgs.networkmanager-openvpn
          ];

          # TODO: Inspect the actual negotiated tunnel MTU with OpenConnect 9.21
          # (ip link) and test connectivity, VPN DNS and reconnect. Remove the
          # pre-up MTU dispatcher only if negotiated MTU matches each managed
          # profile consistently without it; do not loosen routing/firewall policy.
          # OpenConnect requests an MTU. Enforce the actual tunnel MTU as well.
          dispatcherScripts = lib.mapAttrsToList (name: profile: {
            type = "pre-up";
            source = pkgs.writeShellScript "vpn-mtu-${name}" (
              lib.replaceStrings
                [ "@profileFile@" "@mtu@" "@ip@" ]
                [
                  (lib.escapeShellArg "${name}.nmconnection")
                  (toString profile.mtu)
                  (lib.escapeShellArg "${pkgs.iproute2}/bin/ip")
                ]
                (builtins.readFile ./vpn/mtu.sh)
            );
          }) (lib.filterAttrs (_: profile: profile.mtu != null) profiles);

          ensureProfiles.profiles = lib.mapAttrs (name: profile: {
            connection = {
              id = name;
              type = "vpn";
              autoconnect = false;
              permissions = "";

              dns-over-tls = 0;
              dnssec = 0;
            };

            vpn = {
              service-type = "org.freedesktop.NetworkManager.openconnect";
              inherit (profile) gateway protocol;

              # These are short-lived authentication results, never saved secrets.
              cookie-flags = "2";
              gateway-flags = "2";
              gwcert-flags = "2";
              resolve-flags = "2";
            }
            // lib.optionalAttrs (profile.userAgent != null) {
              useragent = profile.userAgent;
            }
            // lib.optionalAttrs (profile.mtu != null) {
              # Request this MTU during negotiation.
              mtu = toString profile.mtu;
            };

            ipv4 = {
              method = "auto";
              dns-search = lib.concatStringsSep ";" profile.dnsSearch;
            };

            ipv6.method = "auto";
            vpn-secrets = {
              # Prefer the configured URL over a previously selected VPN host.
              lasthost = profile.gateway;
            }
            // lib.optionalAttrs (profile.authGroup != null) {
              "form:main:group_list" = profile.authGroup;
            };
          }) profiles;
        };

        environment.systemPackages = [ pkgs.openconnect ];
      };
    };
}
