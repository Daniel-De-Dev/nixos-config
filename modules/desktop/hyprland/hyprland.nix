# Purpose: Configures the Hyprland desktop environment and core Wayland compositor utilities.
# Scope: GUI environment initialization and visual appearance.
{ self, inputs, ... }: {
  perSystem =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      defaults = import ../../../packages/hyprland/desktop.nix { inherit lib pkgs; };
      desktopPkgs = import inputs.nixpkgs {
        inherit (pkgs.stdenv.hostPlatform) system;
        config.allowUnfreePredicate =
          pkg: builtins.elem (lib.getName pkg) defaults.unfree;
      };
    in
    {
      packages.hyprland = desktopPkgs.callPackage ../../../packages/hyprland {
        inherit (inputs) wrapper-manager;
        agsShell = config.packages.ags-shell;
      };
      apps.hyprland = {
        type = "app";
        meta.description = "Test the desktop configuration inside a Wayland window on NixOS";
        program = "${config.packages.hyprland}/bin/hyprland-preview";
      };
      checks.hyprland = config.packages.hyprland;
      checks.hyprland-config = pkgs.runCommand "hyprland-preview-config-check" { } ''
        export XDG_RUNTIME_DIR="$TMPDIR"
        for modifier in SUPER ALT; do
          export NIXOS_HYPRLAND_MOD="$modifier"
          ${pkgs.hyprland}/bin/Hyprland --i-am-really-stupid --verify-config \
            -c ${config.packages.hyprland.config}
          ${pkgs.luajit}/bin/luajit ${../../../tests/hyprland-preview.lua} \
            ${config.packages.hyprland.config} "$modifier"
        done
        touch "$out"
      '';
      checks.hyprland-autostart = pkgs.runCommand "hyprland-autostart-check" { } ''
        ${pkgs.luajit}/bin/luajit ${../../../tests/hyprland-autostart.lua} \
          ${./src/autostart.lua}
        touch "$out"
      '';
    };

  flake.nixosModules.hyprland =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    let
      cfg = config.my.desktop.hyprland;
      colors = config.my.theme.colors;
      desktop = import ../../../packages/hyprland/desktop.nix {
        inherit lib pkgs;
        theme = config.my.theme;
      };

      nativeBrave = import ../../../packages/brave/nixos.nix {
        inherit lib config;
        provider = desktop.braveConfig;
      };

      recordingCodec =
        if (config.my.hardware.gpu.vendor or null) == "nvidia" then
          "h264_nvenc"
        else
          "libx264";

      cursorTheme = desktop.cursor.name;
      cursorSize = toString desktop.cursor.size;

      autostartConf = pkgs.replaceVars ./src/autostart.lua {
        inherit cursorTheme;
        inherit cursorSize;
        uwsm = lib.getExe config.programs.uwsm.package;
        hyprctl = lib.getExe' pkgs.hyprland "hyprctl";
      };

      recScript = pkgs.writeShellApplication {
        name = "screenrecording";
        runtimeInputs = with pkgs; [
          desktop.clipboard
          wf-recorder
          ffmpeg
          slurp
          wl-clipboard
          libnotify
          pulseaudio
          hyprland
          coreutils
          jq
          procps
          davinci-resolve
        ];
        text = builtins.replaceStrings [ "@recordingCodec@" ] [ recordingCodec ] (
          builtins.readFile ./src/scripts/screenrecording.sh
        );
      };

      monitorStrings = import ../../../packages/hyprland/monitors.nix {
        inherit lib;
        monitors = config.my.hardware.monitors or [ ];
      };

      hyprlandConf = import ../../../packages/hyprland/config.nix {
        inherit
          lib
          pkgs
          desktop
          colors
          autostartConf
          ;
        kbLayout = config.services.xserver.xkb.layout;
        hostCommands = import ../../../packages/hyprland/host-commands.nix {
          inherit lib config;
          brightness = lib.getExe pkgs.brightnessctl;
          recording = lib.getExe recScript;
        };
        monitorRules = monitorStrings;
        inherit (cfg) extraBindings extraLayerRules;
      };

      # TODO: Add the keyboard layout/shortcut UX using Hyprland 0.57
      # device queries (hl.get_devices) and expanded monitor metadata.
      # Present active layout and display information in AGS; preserve
      # existing XKB compose/layout bindings, device identities and monitors.

      sessionEnv = lib.mapAttrs (_: value: { inherit value; }) (
        desktop.environment
        // {
          XDG_CURRENT_DESKTOP = "Hyprland";
          XDG_SESSION_TYPE = "wayland";
          XDG_SESSION_DESKTOP = "Hyprland";
          QT_QPA_PLATFORM = "wayland;xcb";
          GDK_BACKEND = "wayland,x11,*";
        }
      );

      # NixOS needs to apply custom overrides
      wrapperFn =
        args:
        let
          base = pkgs.hyprland.override args;

          wm-eval = inputs.wrapper-manager.lib {
            inherit pkgs;
            modules = [
              {
                wrappers.hyprland = {
                  basePackage = base;

                  programs.Hyprland = {
                    env = sessionEnv;
                    prependFlags = [
                      "-c"
                      "${hyprlandConf}"
                    ];
                  };

                  programs.start-hyprland = {
                    env = sessionEnv;
                    prependFlags = [
                      "--"
                      "-c"
                      "${hyprlandConf}"
                    ];
                  };

                  programs.hyprctl = { };
                  programs.hyprpm = { };
                };
              }
            ];
          };
        in
        wm-eval.config.wrappers.hyprland.wrapped;

      wrapperFnWithArgs = lib.setFunctionArgs wrapperFn (
        lib.functionArgs pkgs.hyprland.override
      );

      wrappedHyprland = lib.makeOverridable wrapperFnWithArgs { };
    in
    {
      _file = toString ./hyprland.nix;
      key = toString ./hyprland.nix;
      imports = [
        self.nixosModules.core-palette
        self.nixosModules.core-unfree
        self.nixosModules.hyprland-lock
      ];

      options.my.desktop.hyprland = {
        enable = lib.mkEnableOption "Hyprland Desktop Environment";
        extraBindings = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Lua bindings appended to the compositor's keybinding configuration.";
        };
        extraLayerRules = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Lua layer rules added by desktop integrations.";
        };
      };

      config = lib.mkIf cfg.enable {
        programs.brave = nativeBrave.programs.brave;

        # TODO: Verify Hyprland 0.57 realtime scheduling via RTKit with the
        # new NixOS module (no CAP_SYS_NICE wrapper). Check the running session
        # and nested preview; keep audio RTKit and avoid reintroducing privilege.
        #
        # TODO: Look into why when trying to share screen, that the prompt shows
        # up twice, and if the UI for it can also be made to match the AGS system
        # globals.
        programs.hyprland = {
          enable = true;
          xwayland.enable = true;
          withUWSM = true;
          package = wrappedHyprland;
        };

        security.polkit.enable = true;
        programs.nm-applet.enable = lib.mkDefault config.networking.networkmanager.enable;

        assertions = [
          {
            assertion =
              config.programs.hyprland.enable
              && config.programs.hyprland.withUWSM
              && config.programs.uwsm.enable;
            message = "Installed Hyprland requires its native Hyprland and UWSM session; restore them or disable my.desktop.hyprland.";
          }
          {
            assertion =
              config.xdg.terminal-exec.enable
              && (config.xdg.terminal-exec.settings.default != [ ])
              &&
                lib.head config.xdg.terminal-exec.settings.default == desktop.terminalDesktop;
            message = "The Hyprland profile requires xdg-terminal-exec with the selected terminal desktop ID first in settings.default.";
          }
        ]
        ++ nativeBrave.assertions;

        # Only the selected terminal contributes to interactive Fish.
        programs.fish.interactiveShellInit = lib.mkIf config.programs.fish.enable desktop.fishInit;
        environment.variables.HYPRLAND_STUBS = "${config.programs.hyprland.package}/share/hypr/stubs";
        my.desktop.hyprland.lockScreen.wallpaper = lib.mkDefault desktop.wallpaper;

        my.allowedUnfree = desktop.unfree ++ [ "davinci-resolve" ];
        environment.systemPackages =
          desktop.installedPackages
          ++ (with pkgs; [
            hyprpolkitagent
            brightnessctl
            grimblast
            slurp
            wl-clipboard
            wl-screenrec
            libnotify # TODO: Stylize notification to look nice and consistent with ags styling
            gimp
            davinci-resolve

            gpu-screen-recorder-gtk

            # TODO: Drop this Proton VPN 4.22.0 metadata override when
            # nixpkgs PR #607213 is in the pinned package. Confirm the
            # unmodified derivation builds and starts before removing it.
            #
            # TODO: Test Proton VPN 4.22's new protocol architecture and
            # Stealth on restrictive networks; verify tray, browser sign-in
            # and DNS/kill-switch behavior. Evaluate withSplitTunneling =
            # true (and daemon integration) only for a justified bypass
            # workflow; test routing and leaks before enabling by default.
            #
            # TODO: Manage Proton VPN startup separately under the user
            # graphical session. The old dispatcher-only autostart never
            # launched it; verify login, restart and tray behavior.
            (proton-vpn.overrideAttrs (
              old:
              lib.optionalAttrs
                (old.version == "4.22.0" && !(old.dontCheckPythonMetadata or false))
                {
                  # Python project is called proton-vpn-gtk-app.
                  dontCheckPythonMetadata = true;
                }
            ))
          ]);

        fonts.packages = config.my.theme.fonts.packages;
        xdg.terminal-exec = {
          enable = true;
          settings.default = [ desktop.terminalDesktop ];
        };

        # TODO: Re-test cursor rendering without legacy WLR_NO_HARDWARE_CURSORS
        # on Hyprland/Aquamarine 0.57, including NVIDIA and nested preview; prefer
        # native cursor settings if required. Remove one workaround at a time.
        environment.sessionVariables = desktop.environment // {
          WLR_NO_HARDWARE_CURSORS = "1";
        };

        services.xserver.xkb.extraLayouts.real-prog-dvorak = {
          description = "English (Real Programmers Dvorak)";
          languages = [ "eng" ];
          symbolsFile = ./src/real-prog-dvorak;
        };

        # TODO: Audit duplicate D-Bus service registrations (system profile,
        # direct package service dirs and user XDG paths); verify portal and
        # notification activation before removing any registrations.
        systemd.user.services =
          lib.mapAttrs (name: service: {
            description = "Hyprland ${name}";
            partOf = [ "graphical-session.target" ];
            wantedBy = [ "graphical-session.target" ];
            # UWSM publishes the compositor environment before reaching this target.
            after = [ "graphical-session.target" ];
            serviceConfig = {
              ExecStart = service.command;
              Restart = "on-failure";
            }
            // lib.optionalAttrs (service ? afterStart) {
              ExecStartPost = service.afterStart;
            };
          }) desktop.services
          // {
            hyprpolkitagent = {
              description = "Hyprland Polkit Authentication Agent";
              wantedBy = [ "graphical-session.target" ];
              wants = [ "graphical-session.target" ];
              after = [ "graphical-session.target" ];
              serviceConfig = {
                Type = "simple";
                ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
                Restart = "on-failure";
                RestartSec = 1;
                TimeoutStopSec = 10;
              };
            };
          };

        # Enable dconf to manage system-level preferences
        programs.dconf.enable = true;

        programs.dconf.profiles.user.databases = [
          {
            settings = {
              "org/gnome/desktop/interface" = {
                color-scheme = "prefer-dark";
              };
            };
          }
        ];

        xdg.mime.defaultApplications = desktop.mimeDefaults;

        # TODO: Use programs.gpu-screen-recorder.gtk.enable = true (new NixOS
        # option) rather than separately installing gpu-screen-recorder-gtk.
        # Verify backend/frontend use the same configured package and privilege
        # wrappers. Test app-specific audio recording and NVENC API negotiation
        # in 6.2.4, including screen capture after NVIDIA suspend/resume.
        programs.gpu-screen-recorder.enable = true;
      };
    };
}
