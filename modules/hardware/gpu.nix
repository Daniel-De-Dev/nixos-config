# Purpose: Hardware abstraction for GPUs.
# Scope: GPU configuration and state preservation.
# Invariants:
# - Desktop environments query `cfg.vendor` to self-configure.
# - Enforces VRAM allocation preservation for suspend and hibernation.
{ self, ... }: {
  flake.nixosModules.hardware-gpu =
    { lib, config, ... }:
    let
      cfg = config.my.hardware.gpu;
    in
    {
      imports = [ self.nixosModules.core-unfree ];

      options.my.hardware.gpu = {
        vendor = lib.mkOption {
          type = lib.types.enum [
            "none"
            "nvidia"
          ];
          default = "none";
          description = "The primary GPU vendor driving the display.";
        };
        multiGpu = lib.mkEnableOption "Optimizations for multi-GPU setups";
      };

      config = lib.mkMerge [
        (lib.mkIf (cfg.vendor != "none") {
          hardware.graphics = {
            enable = true;
            enable32Bit = true;
          };
        })

        (lib.mkIf (cfg.vendor == "nvidia") {
          services.xserver.videoDrivers = [ "nvidia" ];

          boot.kernelModules = [
            "nvidia"
            "nvidia_modeset"
            "nvidia_drm"
          ];

          my.allowedUnfree = [
            "nvidia-x11"
            "nvidia-settings"
            "nvidia-kernel-modules"
          ];

          hardware.nvidia = {
            modesetting.enable = true;
            videoAcceleration = true;
            branch = "latest";
            open = true;
            nvidiaSettings = true;
            powerManagement.enable = true;
            powerManagement.kernelSuspendNotifier = true;
            nvidiaPersistenced = cfg.multiGpu;
          };

          # TODO: On the R620 driver (620.85.02) and Mesa 26.3.3, test removing
          # GBM_BACKEND and __GLX_VENDOR_LIBRARY_NAME individually. Verify native
          # Wayland, XWayland/Steam, Vulkan, libva and recording; retain any variable
          # that still fixes a real regression.
          environment.sessionVariables = {
            LIBVA_DRIVER_NAME = "nvidia";
            GBM_BACKEND = "nvidia-drm";
            __GLX_VENDOR_LIBRARY_NAME = "nvidia";
          };

          # TODO: Re-evaluate the suspend-then-hibernate workarounds
          # with R620 and the existing kernelSuspendNotifier. Inspect
          # generated nvidia-suspend/resume units and NixOS-managed
          # PreserveVideoMemoryAllocations; test removing duplicate
          # parameters and manual units individually, preserving adequate
          # VRAM backing storage. Test suspend, hibernate and their
          # combination with displays/audio/recording before committing.
          boot.kernelParams = [
            "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
            "nvidia.NVreg_TemporaryFilePath=/var/tmp"
          ];

          systemd.services.nvidia-suspend = {
            before = [ "systemd-suspend-then-hibernate.service" ];
            wantedBy = [ "systemd-suspend-then-hibernate.service" ];
          };

          systemd.services.nvidia-resume = {
            after = [ "systemd-suspend-then-hibernate.service" ];
            wantedBy = [ "systemd-suspend-then-hibernate.service" ];
          };

        })
      ];
    };
}
