_: {
  flake.nixosModules.core-locale =
    { config, ... }:
    let
      hostTz = config.my.host.timeZone;
      hostKeyMap = config.my.host.keyMap;

      opDefaultLocale = config.my.operator.locale.default;
      opMeasurementLocale = config.my.operator.locale.measurement;
    in
    {
      # Time Management
      time.timeZone = hostTz;

      # Keyboard Layout
      services.xserver.xkb.layout = hostKeyMap;
      console.useXkbConfig = true;

      # TODO: Audit generated locale archives and the UWSM/user-service locale
      # environment; nm-applet, GJS and the portal fall back to the C locale.
      # Preserve the operator's language and measurement locale selections.
      # System Language
      i18n.defaultLocale = opDefaultLocale;

      # Unit & Formatting
      i18n.extraLocaleSettings = {
        LC_MEASUREMENT = opMeasurementLocale;
        LC_PAPER = opMeasurementLocale;
        LC_NUMERIC = opMeasurementLocale;
        LC_TIME = opMeasurementLocale;
        LC_MONETARY = opMeasurementLocale;
      };
    };
}
