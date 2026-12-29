# Purpose: Hardware abstraction for audio processing and routing.
# Scope: System-wide sound server configuration via PipeWire.
_: {
  flake.nixosModules.hardware-audio =
    { lib, config, ... }:
    let
      cfg = config.my.hardware.audio;
    in
    {
      options.my.hardware.audio.enable = lib.mkEnableOption "PipeWire audio server";

      config = lib.mkIf cfg.enable {
        services.pulseaudio.enable = false;
        security.rtkit.enable = true;
        services.pipewire = {
          enable = true;
          alsa.enable = true;
          alsa.support32Bit = true;
          pulse.enable = true;
          # TODO: Tune the new WirePlumber 0.5.19+ Bluetooth settings
          # bluetooth.autoswitch-switch-timeout and bluetooth.autoswitch-restore-timeout
          # for AirPods (wpctl settings; values in milliseconds). Test mic start/stop,
          # A2DP quality, calls and reconnects before declaring values via
          # services.pipewire.wireplumber.extraConfig.
          #
          # TODO: Re-test PipeWire 1.6.12 / WirePlumber 0.5.21 audio and camera
          # routing, duplex profiles, permission checks and default devices.
          # Evaluate device.recover-on-error only for a card that needs recovery;
          # test suspend/resume and avoid global resets of working devices.
          wireplumber.enable = true;
        };
        services.playerctld.enable = true;
      };
    };
}
