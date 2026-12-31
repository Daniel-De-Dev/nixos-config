# Executable references are not evidence of an enabled service.
# Only the installed session supplies these roles to the shared renderer.
{
  lib,
  config,
  brightness,
  recording,
}:
{
  inherit brightness;
}
// lib.optionalAttrs config.programs.gpu-screen-recorder.enable {
  inherit recording;
}
// lib.optionalAttrs (
  config.services.pipewire.enable && config.services.pipewire.wireplumber.enable
) { volume = lib.getExe' config.services.pipewire.wireplumber.package "wpctl"; }
// lib.optionalAttrs config.services.playerctld.enable {
  media = lib.getExe' config.services.playerctld.package "playerctl";
}
