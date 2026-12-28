{ self, ... }: {

  flake.nixosModules.box-02Configuration = { pkgs, inputs, ... }: {

    imports = [
      self.nixosModules.box-02Hardware
      inputs.spicetify-nix.nixosModules.default # TODO: Integrate this more properly, move to hyprland maybe?
    ];

    my.core.fonts.enable = true;

    # TODO: Set my.hardware.power.batteryId = "BAT0" (confirmed by ACPI).
    # Verify UPower and battery reporting in WirePlumber and the lock screen.
    my.hardware.audio.enable = true;
    my.hardware.fingerprint = {
      enable = true;
      driver = pkgs.libfprint-2-tod1-broadcom-cv3plus;
      pamServices = [
        "login"
        "sudo"
      ];
    };
    my.hardware.secure-boot.enable = true;
    my.programs.git.enable = true;
    my.programs.ssh.enable = true;
    my.programs.fish.enable = true;
    my.programs.nvim.enable = true;

    my.programs.cli-essentials.enable = true;

    my.services.google-drive.enable = true;
    my.services.google-drive.remoteName = "secret-drive";

    programs.direnv = {
      enable = true;
      silent = true;
      nix-direnv.enable = true;
    };

    # Bootloader specific to this machine's motherboard
    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = true;

    my.host.security.strictKernel = true;
    my.host.security.kernelLockdown = "integrity";

    my.desktop.ly.enable = true;
    my.desktop.hyprland.enable = true;
    my.desktop.ags.enable = true;

    my.services.vpn.enable = true;

    my.hardware.hibernation = {
      enable = true;
      lockdownOverride.enable = true;
      resumeDevice = "/dev/mapper/cryptroot";
      resumeOffset = 20751616;
    };

    swapDevices = [
      {
        device = "/swap/swapfile";
        size = 36 * 1024;
      }
    ];

    my.hardware.gpu.vendor = "none";

    services.udev.extraRules = ''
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
      networkmanagerapplet
      mpv
    ];

    my.allowedUnfree = [
      "obsidian"
      "steam-unwrapped"
      "steam"
      "spotify"
    ];

    programs.steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
    };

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

    # TODO: Make apps and widgets available to easily start up GUI for network management and Bluetooth/speaker/microphone/display/volume/brightness management
    # TODO: Monitor intermittent Intel Bluetooth hci0 firmware errors (-38/-110).
    # A fresh Linux 7.4.0 boot loaded firmware on the first attempt; verify pairing
    # and resume.
    hardware.bluetooth.enable = true;
    # --------
  };
}
