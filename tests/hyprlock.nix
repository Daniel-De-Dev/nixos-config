# Exercise idle policy branches without identifying any host's hardware role.
{
  lib,
  nixosSystem,
  modules,
}:
let
  has =
    needle: haystack:
    lib.hasInfix (builtins.unsafeDiscardStringContext needle) haystack;
  evaluate =
    extra:
    (nixosSystem {
      system = "x86_64-linux";
      modules = [
        modules.core-palette
        modules.hardware-hibernation
        modules.hyprland-lock
        ({ lib, ... }: {
          options.my.desktop.hyprland = {
            enable = lib.mkEnableOption "test session";
            extraBindings = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
            };
          };
          config = {
            my.desktop.hyprland.enable = true;
            boot.isContainer = true;
            system.stateVersion = "26.11";
          };
        })
        extra
      ];
    }).config;
  plain = evaluate { };
  disabled = evaluate { my.desktop.hyprland.enable = lib.mkForce false; };
  hibernation = evaluate {
    my.hardware.hibernation = {
      enable = true;
      resumeDevice = "/dev/disk/by-label/resume";
      resumeOffset = 0;
    };
    swapDevices = [ { device = "/dev/disk/by-label/resume"; } ];
  };
  fingerprint = evaluate { services.fprintd.enable = true; };
  manualOnly = evaluate { my.desktop.hyprland.idle.enable = false; };
  custom = evaluate {
    my.desktop.hyprland.idle = {
      lockAfter = 60;
      screenOffAfter = null;
      suspendAfter = 120;
    };
  };
  themed = evaluate {
    my.theme = {
      colors = {
        background = "#112233";
        surface = "#223344";
        accent = "#abcdef";
        textMuted = "#eeeeee";
        dangerText = "#ff5050";
        focus = "#abc123";
        warning = "#ffb000";
      };
      fonts.sans = "Noto Sans";
      fontSizes.body = 16;
      spacing.xl = 28;
      spacing.lg = 20;
    };
    my.desktop.hyprland.lockScreen = {
      blurSize = 6;
      blurPasses = 0;
    };
  };
  noPassword = evaluate {
    security.pam.services.hyprlock.unixAuth = lib.mkForce false;
  };
  invalid = evaluate { my.desktop.hyprland.idle.suspendAfter = 1; };
  noIdle = evaluate { services.hypridle.enable = lib.mkForce false; };
  noLock = evaluate {
    systemd.user.services.hyprlock.enable = lib.mkForce false;
  };
  idle = config: config.services.hypridle.package.idleText;
  screen = config: config.programs.hyprlock.package.configText;
in
lib.runTests {
  testDisabledDesktopDoesNotEnableLockServices = {
    expr =
      !disabled.programs.hyprlock.enable
      && !disabled.services.hypridle.enable
      && disabled.my.desktop.hyprland.extraBindings == [ ];
    expected = true;
  };
  testSleepPolicyFollowsConfiguredHibernation = {
    expr =
      has "/bin/systemctl suspend\n" (idle plain)
      && has "/bin/systemctl suspend-then-hibernate\n" (idle hibernation)
      && !(hibernation.services.logind.settings.Login ? IdleAction);
    expected = true;
  };
  testManualLockAndSleepWaitForWaylandLock = {
    expr =
      has "inhibit_sleep = 3" (idle plain)
      && has "lock_cmd = ${plain.systemd.package}/bin/systemctl --user start hyprlock.service" (
        idle plain
      )
      && has "before_sleep_cmd = ${plain.systemd.package}/bin/loginctl lock-session" (
        idle plain
      )
      && plain.systemd.user.services.hyprlock.wantedBy == [ ]
      && !plain.systemd.user.services.hyprlock.restartIfChanged;
    expected = true;
  };
  testServiceStartsWrappedIdleDaemon = {
    expr =
      plain.systemd.user.services.hypridle.serviceConfig.ExecStart == [
        ""
        (lib.getExe plain.services.hypridle.package)
      ];
    expected = true;
  };
  testDisablingTimeoutsKeepsManualAndSleepLocking = {
    expr =
      manualOnly.services.hypridle.enable
      && !has "on-timeout =" (idle manualOnly)
      && has "before_sleep_cmd =" (idle manualOnly);
    expected = true;
  };
  testTimeoutsCanBeChangedAndScreenOffDisabled = {
    expr =
      has "timeout = 60" (idle custom)
      && has "timeout = 120" (idle custom)
      && !has "action = \"disable\"" (idle custom);
    expected = true;
  };
  testRequiredLockProviderCannotBeDisabled = {
    expr =
      lib.all
        (
          config:
          lib.any (
            entry:
            !entry.assertion
            && has "requires its configured hyprlock and hypridle" entry.message
          ) config.assertions
        )
        [
          noIdle
          noLock
        ];
    expected = true;
  };
  testManualBindingsFollowLockCommand = {
    expr =
      builtins.length plain.my.desktop.hyprland.extraBindings == 2
      && lib.all (has "${plain.systemd.package}/bin/loginctl lock-session") plain.my.desktop.hyprland.extraBindings;
    expected = true;
  };
  testInvalidTimerOrderingIsRejected = {
    expr = lib.any (
      item: !item.assertion && has "idle.suspendAfter" item.message
    ) invalid.assertions;
    expected = true;
  };
  testNativeFingerprintIsConditionalAndPamKeepsPasswords = {
    expr =
      has "fingerprint:enabled = false" (screen plain)
      && has "fingerprint:enabled = true" (screen fingerprint)
      && !fingerprint.security.pam.services.hyprlock.fprintAuth
      && fingerprint.security.pam.services.hyprlock.unixAuth;
    expected = true;
  };
  testLockScreenUsesWallpaperOnAllMonitors = {
    expr =
      has "path = ${plain.my.desktop.hyprland.lockScreen.wallpaper}" (screen plain)
      && !has "path = screenshot" (screen plain)
      && has "disable_screencopy = true" (screen plain)
      && has "blur_size = 8" (screen plain)
      && has "blur_passes = 3" (screen plain)
      && has "monitor =\n" (screen plain)
      && has "immediate_render = true" (screen plain)
      && has "animations {\n    enabled = false" (screen plain);
    expected = true;
  };
  testPasswordFallbackCannotBeRemoved = {
    expr = lib.any (
      entry:
      !entry.assertion && has "requires PAM password authentication" entry.message
    ) noPassword.assertions;
    expected = true;
  };
  testThemeOverridesReachLockScreen = {
    expr = lib.all (part: has part (screen themed)) [
      "color = rgb(112233)"
      "inner_color = rgb(223344)"
      "hide_input = true"
      "hide_input_base_color = rgb(abcdef)"
      ''placeholder_text = <span foreground="##eeeeee">Password</span>''
      ''fail_text = <span foreground="##ff5050">Authentication failed ($ATTEMPTS)</span>''
      "outer_color = rgb(abc123)"
      "capslock_color = rgb(abc123)"
      "text = cmd[update:500] ${lib.getExe themed.programs.hyprlock.package.capsLockStatus}"
      "color = rgb(ffb000)"
      "font_family = Noto Sans"
      "font_size = 16"
      "size = 456, 500"
      "size = 456, 3"
      "blur_size = 6"
      "blur_passes = 0"
      "disable_screencopy = true"
    ];
    expected = true;
  };
}
