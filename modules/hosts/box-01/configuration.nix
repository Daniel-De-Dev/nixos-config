{ self, ... }: {

  flake.nixosModules.box-01Configuration =
    {
      pkgs,
      lib,
      inputs,
      ...
    }:
    let
      oledDescription = "GIGA-BYTE TECHNOLOGY CO. LTD. GO27Q24A 0x01010101";

      # TODO: Test stock OrcaSlicer 2.5.3 on R620/Wayland without the
      # GBM_BACKEND=dri and LC_ALL=C.UTF-8 overrides (one at a time).
      # Verify model rendering, slicing, locale/G-code and printer workflow;
      # remove this wrapper only if both workarounds are obsolete.
      orca-slicer-pkg = pkgs.symlinkJoin {
        name = "orca-slicer-wrapped";
        paths = [ pkgs.orca-slicer ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/orca-slicer \
          --set GBM_BACKEND dri \
          --set LC_ALL C.UTF-8
        '';
      };
    in
    {

      imports = [
        self.nixosModules.box-01Hardware
        inputs.spicetify-nix.nixosModules.default
      ];

      # TODO: Better bundle and create spesific profiles to easily enable
      # options that are shared across usecases (desktops, workstations, servers)

      my.core.fonts.enable = true;

      my.hardware.audio.enable = true;
      my.hardware.secure-boot.enable = true;
      my.programs.git.enable = true;
      my.programs.ssh.enable = true;
      my.programs.fish.enable = true;
      my.programs.nvim.enable = true;

      my.programs.cli-essentials.enable = true;

      my.services.google-drive.enable = true;
      my.services.google-drive.remoteName = "secret-drive";

      my.services.quest-hotspot.enable = true;
      my.services.vpn.enable = true;

      # Bootloader specific to this machine's motherboard
      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      my.host.security.strictKernel = true;
      my.host.security.kernelLockdown = "integrity";

      my.desktop.ly.enable = true;
      my.desktop.ags.enable = true;
      my.desktop.hyprland = {
        enable = true;
        idle = {
          lockAfter = 150;
          screenOffAfter = 180;
        };
        extraBindings = [
          ''
            local oled = ${builtins.toJSON "desc:${oledDescription}"}
            nixos_shortcuts.bind("SUPER + CTRL + O", function()
              if hl.get_monitor(oled) then
                hl.dispatch(hl.dsp.dpms({ action = "toggle", monitor = oled }))
              end
            end, "Display: Toggle OLED power")
          ''
        ];
      };

      my.hardware.hibernation = {
        enable = true;
        lockdownOverride.enable = true;
        resumeDevice = "/dev/mapper/cryptroot";
        resumeOffset = 91848876;
      };

      swapDevices = [
        {
          device = "/swap/swapfile";
          size = 36 * 1024;
        }
      ];

      my.hardware.gpu.vendor = "nvidia";
      my.hardware.gpu.multiGpu = false;

      my.hardware.monitors = [
        {
          description = oledDescription;

          connector = "DP-1";
          ttyWidth = 1920;
          ttyHeight = 1080;
          ttyRefreshRate = 60;

          width = 2560;
          height = 1440;
          refreshRate = 239.97;
          bitDepth = 10;
          vrr = 2;

          x = 0;
          y = 0;
          scale = 1;
          primary = true;
          defaultWorkspace = 1;
        }

        {
          description = "Acer Technologies VG272U V 3107181734201";

          connector = "DP-2";
          ttyWidth = 1920;
          ttyHeight = 1080;
          ttyRefreshRate = 60;

          width = 2560;
          height = 1440;
          refreshRate = 170.07;
          vrr = 2;

          x = 2560;
          y = 0;
          scale = 1;
          defaultWorkspace = 2;
        }
      ];

      services.udev.extraRules = ''
        # Fixes ACPI instant-wake loop from suspend
        ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x1022", ATTR{device}=="0x1483", ATTR{power/wakeup}="disabled"

        # ======== INFO: MANGOPI FEL PERMSISSION FIX ========

        # Allwinner FEL USB device
        SUBSYSTEM=="usb", ATTR{idVendor}=="1f3a", ATTR{idProduct}=="efe8", GROUP="fel", MODE="0660"

        # Prevent USB autosuspend during FEL transfers
        ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="1f3a", ATTR{idProduct}=="efe8", TEST=="power/autosuspend", ATTR{power/autosuspend}="-1"

        # ========= END OF MANGOPI FEL =========
      '';

      system.stateVersion = "24.11";

      # INFO: TEMPORARY -----
      environment.systemPackages = with pkgs; [
        obsidian
        orca-slicer-pkg
        pandoc
        pulseaudio
        inkscape
        blender
      ];

      programs.alvr = {
        enable = true;
        openFirewall = true;
      };

      my.allowedUnfree = [
        "obsidian"
        "steam-unwrapped"
        "steam"
        "spotify"
      ];

      # TODO: Re-test Steam/SteamVR and ALVR after 7.4, R620 and Mesa
      # updates. Check vrwebhelper and libcef before evaluating removal of
      # at-spi2-core/NSS runtime libraries; bootstrap/ALVR version alone does
      # not establish that the compatibility dependencies are obsolete.
      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        extraPackages = [
          pkgs.android-tools
          pkgs.at-spi2-core # Provides libatk-bridge-2.0.so.0 for SteamVR's vrwebhelper.
          pkgs.nss # Provides the NSS versions required by SteamVR's libcef.
        ];
      };

      # TODO: Consolidate identical Spicetify settings/imports from box-01
      # and box-02 into one shared programs-spicetify module. Test the updated
      # spicetify-nix pins (including hidePodcasts), enabled apps, snippets,
      # Catppuccin theme and Spotify launch on both hosts before extracting.
      programs.spicetify =
        let
          spicePkgs =
            inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
        in
        {
          enable = true;

          enabledExtensions = with spicePkgs.extensions; [
            adblock
            hidePodcasts
            shuffle
          ];
          enabledCustomApps = with spicePkgs.apps; [
            newReleases
            ncsVisualizer
          ];
          enabledSnippets = with spicePkgs.snippets; [
            rotatingCoverart
            pointer
          ];

          theme = spicePkgs.themes.catppuccin;
          colorScheme = "mocha";
        };

      programs.direnv = {
        enable = true;
        silent = true;
        nix-direnv.enable = true;
      };
      # --------

      # NOTE: Orca-slicer/3d printer realted change
      boot.kernel.sysctl = {
        "net.ipv4.ip_forward" = lib.mkForce 1;
      };

      networking.firewall = {
        enable = true;

        # NetworkManager "shared" uses dnsmasq for DHCP (+DNS)
        interfaces.eno1.allowedUDPPorts = [
          67
          53
        ];
        interfaces.eno1.allowedTCPPorts = [ 53 ];

        checkReversePath = lib.mkForce "loose";
      };
      # NOTE: end 3d
    };
}
