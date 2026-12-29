# Bridge the selected browser provider to NixOS' native module. Keep the
# option paths static: provider values can depend on the NixOS configuration.
{
  lib,
  config,
  provider,
}:
{
  programs.brave = lib.mkIf (provider != null) {
    enable = true;
    inherit (provider) package extensions policies;
  };
  assertions = lib.optional (provider != null) {
    assertion =
      config.programs.brave.enable
      && toString config.programs.brave.package == toString provider.package;
    message = "The selected Brave desktop provider requires programs.brave.enable and its configured package; change the provider rather than overriding the native package.";
  };
}
