_: {
  flake.nixosModules.box-01Hardware =
    {
      config,
      lib,
      modulesPath,
      ...
    }:
    {

      imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

      boot.initrd.availableKernelModules = [
        "nvme"
        "xhci_pci"
        "ahci"
        "usbhid"
        "sd_mod"
      ];
      boot.initrd.kernelModules = [ ];
      boot.kernelModules = [ ];
      boot.extraModulePackages = [ ];

      # TODO: Evaluate Linux 7.4 Btrfs reflink/locking/Zstd improvements and
      # btrfs-progs 7.3 on both hosts. Inspect /nix and /home compression with
      # findmnt/compsize, benchmark disk usage and performance before enabling
      # compression. Preserve the dedicated non-CoW uncompressed swapfile,
      # stable resume offset and hibernation tests; mount options may be shared
      # across Btrfs subvolumes.
      fileSystems."/" = {
        device = "/dev/mapper/cryptroot";
        fsType = "btrfs";
        options = [ "subvol=@" ];
      };

      environment.etc."crypttab".text = ''
        cryptdata UUID=10f0b4ec-1454-486f-99fb-caec0c207d48 /root/.luks/hdd.key luks,nofail,headless=yes
      '';

      # TODO: Evaluate Linux 7.4 EXT4 buffered_iomap on /mnt/data
      # (opt-in; keep nofail). Benchmark with disposable regular files,
      # not block devices; compare large writes/reads to current mount options.
      # Verify workload features
      # (fscrypt/fsverity, inline data, online defrag and data=journal limitations),
      # fallback and filesystem health before adding the mount option.
      fileSystems."/mnt/data" = {
        device = "/dev/mapper/cryptdata";
        fsType = "ext4";
        options = [ "nofail" ];
      };

      boot.initrd.luks.devices."cryptroot".device =
        "/dev/disk/by-uuid/2d8f30c9-608e-4111-aa9f-ff13218b78f4";

      fileSystems."/nix" = {
        device = "/dev/mapper/cryptroot";
        fsType = "btrfs";
        options = [ "subvol=@nix" ];
      };

      fileSystems."/home" = {
        device = "/dev/mapper/cryptroot";
        fsType = "btrfs";
        options = [ "subvol=@home" ];
      };

      fileSystems."/swap" = {
        device = "/dev/mapper/cryptroot";
        fsType = "btrfs";
        options = [ "subvol=@swap" ];
      };

      fileSystems."/boot" = {
        device = "/dev/disk/by-uuid/4F39-9ACC";
        fsType = "vfat";
        options = [
          "fmask=0077"
          "dmask=0077"
        ];
      };

      swapDevices = [ ];

      # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
      # (the default) this is the recommended approach. When using systemd-networkd it's
      # still possible to use this option, but it's recommended to use it in conjunction
      # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
      networking.useDHCP = lib.mkDefault true;
      # networking.interfaces.eno1.useDHCP = lib.mkDefault true;
      # networking.interfaces.wlp4s0.useDHCP = lib.mkDefault true;

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    };
}
