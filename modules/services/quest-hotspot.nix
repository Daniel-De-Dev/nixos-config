# Purpose: Start and stop the QuestVR access point on the desktop's AX210.
# Scope: Home Wi-Fi and the access point share 2.4 GHz channel 11.
_: {
  flake.nixosModules.services-quest-hotspot =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      uplinkInterface = "wlp4s0";
      hotspotInterface = "vr-ap";
      hotspotChannel = 11;
      hotspotGateway = "192.168.12.1";
      homeWifiEnvFile = "/etc/quest-home-wifi.env";
      profileDependencies = [
        "NetworkManager.service"
        "NetworkManager-ensure-profiles.service"
      ];
      homeUuid = "25e90755-0597-5fbd-9671-7f9baf6c3e73";
      questUuid = "28de834b-2373-571a-8948-e7ed8043df63";

      homeProfile =
        {
          id,
          uuid,
          band,
          channel ? null,
          autoconnect,
        }:
        {
          connection = {
            inherit id uuid autoconnect;
            autoconnect-priority = if autoconnect then 100 else 999;
            type = "wifi";
            interface-name = uplinkInterface;
          };
          wifi = {
            inherit band;
            mode = "infrastructure";
            ssid = "$QUEST_HOME_WIFI_SSID";
          }
          // lib.optionalAttrs (channel != null) {
            inherit channel;
            # create_ap's power-save request targets vr-ap in --no-virt mode.
            powersave = 2;
          };
          wifi-security = {
            key-mgmt = "wpa-psk";
            psk = "$QUEST_HOME_WIFI_PSK";
          };
          ipv4 = {
            method = "auto";
            may-fail = false;
          };
          ipv6.method = "auto";
        };

      control = pkgs.writeShellApplication {
        name = "quest-hotspot-control";
        runtimeInputs = [
          config.networking.networkmanager.package
          pkgs.coreutils
          pkgs.gawk
          pkgs.gnugrep
          pkgs.gnused
          pkgs.iw
          pkgs.linux-wifi-hotspot
          pkgs.wpa_supplicant
        ];
        text = ''
          export LC_ALL=C
          uplink=${lib.escapeShellArg uplinkInterface}
          hotspot=${lib.escapeShellArg hotspotInterface}
          ssid=QuestVR
          home_uuid=${lib.escapeShellArg homeUuid}
          quest_uuid=${lib.escapeShellArg questUuid}
          home_wifi_env=${lib.escapeShellArg homeWifiEnvFile}

          fail() {
            printf '%s\n' "$*" >&2
            exit 1
          }

          active_wifi_uuid() {
            nmcli -t -f UUID,DEVICE connection show --active |
              awk -F: -v iface="$uplink" '$2 == iface { print $1; exit }'
          }

          set_quest_autoconnect() {
            nmcli --wait 5 connection modify --temporary uuid "$quest_uuid" connection.autoconnect "$1"
          }

          restore_home() {
            if [[ $(active_wifi_uuid) != "$home_uuid" ]]; then
              nmcli --wait 30 connection up uuid "$home_uuid" ifname "$uplink"
            fi
          }

          case "$1" in
            home)
              restore_home
              ;;
            start)
              [[ -s $home_wifi_env ]] ||
                fail "Set QUEST_HOME_WIFI_SSID and QUEST_HOME_WIFI_PSK in $home_wifi_env."
              for uuid in "$home_uuid" "$quest_uuid"; do
                nmcli connection show uuid "$uuid" >/dev/null ||
                  fail "NetworkManager did not load the home Wi-Fi profiles. Check $home_wifi_env."
              done

              passphrase=$(cat "$CREDENTIALS_DIRECTORY/passphrase")
              [[ $passphrase =~ ^[[:print:]]{8,63}$ ]] ||
                fail "Enter one WPA2 passphrase of 8–63 ASCII characters in /etc/quest-hotspot.passphrase."
              psk=$(printf '%s\n' "$passphrase" | wpa_passphrase "$ssid" |
                sed -n 's/^[[:space:]]*psk=//p')
              [[ $psk =~ ^[0-9a-f]{64}$ ]] || fail "Could not derive the QuestVR WPA2 key."

              if iw dev "$hotspot" info >/dev/null 2>&1; then
                fail "$hotspot already exists. Stop the manual hotspot and remove its interface first."
              fi

              touch "$RUNTIME_DIRECTORY/restore-home"
              if [[ $(iw dev "$uplink" get power_save 2>/dev/null) == "Power save: on" ]]; then
                touch "$RUNTIME_DIRECTORY/restore-power-save"
              fi
              set_quest_autoconnect yes
              nmcli --wait 30 connection up uuid "$quest_uuid" ifname "$uplink"
              [[ $(iw dev "$uplink" info) == *"channel ${toString hotspotChannel} (2462 MHz)"* ]] ||
                fail "The home Wi-Fi connection must be on 2.4 GHz channel ${toString hotspotChannel} for QuestVR."

              iw dev "$uplink" interface add "$hotspot" type __ap
              touch "$RUNTIME_DIRECTORY/ap-created"
              exec create_ap --no-virt --freq-band 2.4 -c ${toString hotspotChannel} --ieee80211n --ht_capab "" \
                -g ${lib.escapeShellArg hotspotGateway} --psk "$hotspot" "$uplink" <<EOF
          $ssid
          $psk
          EOF
              ;;
            ready)
              for ((attempt = 0; attempt < 15; attempt++)); do
                if iw dev "$hotspot" info 2>/dev/null | grep -Fx $'\tssid '"$ssid" >/dev/null &&
                  [[ $(iw dev "$uplink" link 2>/dev/null) == "Connected to "* ]] &&
                  [[ $(active_wifi_uuid 2>/dev/null) == "$quest_uuid" ]]; then
                  exit 0
                fi
                sleep 1
              done
              fail "QuestVR and the home Wi-Fi link did not both come up within 15 seconds."
              ;;
            stop)
              status=0
              if [[ -e "$RUNTIME_DIRECTORY/ap-created" ]] && iw dev "$hotspot" info >/dev/null 2>&1; then
                iw dev "$hotspot" del || status=1
              fi
              if [[ -e "$RUNTIME_DIRECTORY/restore-home" ]]; then
                set_quest_autoconnect no || status=1
                restore_home || status=1
              fi
              if [[ -e "$RUNTIME_DIRECTORY/restore-power-save" ]]; then
                iw dev "$uplink" set power_save on || status=1
              fi
              exit "$status"
              ;;
          esac
        '';
      };
      controlBin = lib.getExe control;
    in
    {
      options.my.services.quest-hotspot.enable =
        lib.mkEnableOption "the manual QuestVR hotspot";

      config = lib.mkIf config.my.services.quest-hotspot.enable {
        assertions = [
          {
            assertion = config.networking.networkmanager.enable;
            message = "The QuestVR hotspot requires networking.networkmanager.enable.";
          }
          {
            assertion = config.networking.networkmanager.wifi.backend == "wpa_supplicant";
            message = "QuestVR hotspot requires the wpa_supplicant NetworkManager backend for its fixed-channel uplink profiles.";
          }
          {
            assertion = config.networking.firewall.enable;
            message = "QuestVR hotspot requires the NixOS firewall for its scoped AP rules.";
          }
        ];

        networking.networkmanager = {
          # wpa_supplicant applies the client profiles' band and channel settings.
          wifi.backend = lib.mkForce "wpa_supplicant";
          unmanaged = [ "interface-name:${hotspotInterface}" ];

          ensureProfiles.profiles = {
            box-01-home-wifi = homeProfile {
              id = "Home Wi-Fi (5 GHz)";
              uuid = homeUuid;
              band = "a";
              autoconnect = true;
            };
            box-01-quest-uplink = homeProfile {
              id = "Home Wi-Fi (QuestVR)";
              uuid = questUuid;
              band = "bg";
              channel = hotspotChannel;
              autoconnect = false;
            };
          };
        };

        # A missing home credential file must still let the campus VPN profiles load.
        systemd.services.NetworkManager-ensure-profiles.serviceConfig.EnvironmentFile =
          lib.mkAfter
            [ "-${homeWifiEnvFile}" ];

        # The NixOS WLAN hotplug rule queues a supplicant restart on both
        # add and remove. Replace the queued command for our virtual AP.
        services.udev.extraRules = lib.mkAfter ''
          ACTION=="add|remove", SUBSYSTEM=="net", KERNEL=="${hotspotInterface}", ENV{DEVTYPE}=="wlan", \
            RUN="${lib.getExe' pkgs.coreutils "true"}"
        '';

        networking.firewall.interfaces.${hotspotInterface} = {
          # create_ap redirects DNS to its dnsmasq listener on port 5353.
          allowedTCPPorts = [
            5353
            9943
            9944
          ];
          allowedUDPPorts = [
            67
            5353
            9943
            9944
          ];
        };

        # NetworkManager may have already connected a saved profile before loading
        # the declarative profiles. Select the 5 GHz profile once at boot.
        systemd.services.quest-home-wifi = {
          description = "Select the normal home Wi-Fi profile";
          wantedBy = [ "multi-user.target" ];
          requires = profileDependencies;
          after = profileDependencies;
          before = [ "quest-hotspot.service" ];
          unitConfig.ConditionPathExists = [
            homeWifiEnvFile
            "/sys/class/net/${uplinkInterface}"
            "!/run/quest-hotspot/restore-home"
          ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${controlBin} home";
            TimeoutStartSec = "40s";
          };
        };

        systemd.services.quest-hotspot = {
          description = "QuestVR Wi-Fi hotspot";
          requires = profileDependencies;
          after = profileDependencies ++ [ "firewall.service" ];

          serviceConfig = {
            Type = "exec";
            RuntimeDirectory = "quest-hotspot";
            RuntimeDirectoryMode = "0700";
            LoadCredential = "passphrase:/etc/quest-hotspot.passphrase";
            ExecStart = "${controlBin} start";
            ExecStartPost = "${controlBin} ready";
            ExecStopPost = "${controlBin} stop";
            KillMode = "mixed";
            KillSignal = "SIGINT";
            TimeoutStartSec = "50s";
            TimeoutStopSec = "40s";
          };
        };
      };
    };
}
