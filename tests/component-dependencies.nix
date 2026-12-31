# Test the concrete composition and its NixOS consumers, not a generic app registry.
{
  lib,
  pkgs,
  inputs,
  modules,
  configurations,
  preview,
}:
let
  compose =
    extra: import ../packages/hyprland/desktop.nix ({ inherit lib pkgs; } // extra);
  defaults = compose { };
  # Explicit fixtures keep the tests useful even if the actual defaults change.
  theme =
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [ ../themes/module.nix ];
    }).config.my.theme;
  baseline = compose {
    terminal = import ../packages/ghostty/desktop.nix { inherit pkgs theme; };
    browser = import ../packages/brave/desktop.nix { inherit pkgs theme; };
    fileManager = pkgs.yazi;
    emojiPicker = pkgs.bemoji;
    calculator = pkgs.qalculate-qt;
  };
  removed = compose {
    terminal = {
      id = "foot";
      package = pkgs.foot;
      desktopId = "foot.desktop";
    };
    browser = null;
    fileManager = null;
    emojiPicker = null;
    calculator = null;
  };
  swapped = compose {
    terminal = {
      id = "foot";
      package = pkgs.foot;
      desktopId = "foot.desktop";
    };
    browser = {
      package = pkgs.firefox;
      desktopId = "firefox.desktop";
    };
    fileManager = pkgs.yazi;
  };
  headless =
    extra:
    (inputs.nixpkgs.lib.nixosSystem {
      system = pkgs.stdenv.hostPlatform.system;
      specialArgs = {
        inherit inputs;
        machine = "headless";
      };
      modules = [
        modules.programs-fish
        {
          boot.isContainer = true;
          system.stateVersion = "26.11";
          users.users.operator.isNormalUser = true;
          my.programs.fish.enable = true;
        }
      ]
      ++ extra;
    }).config;
  installBrowser =
    desktop: extra:
    headless (
      [
        (
          { config, ... }:
          lib.mkMerge [
            (import ../packages/brave/nixos.nix {
              inherit lib config;
              provider = desktop.braveConfig;
            })
            { environment.systemPackages = desktop.installedPackages; }
          ]
        )
      ]
      ++ extra
    );
  baselineBrowser = installBrowser baseline [ ];
  removedBrowser = installBrowser removed [ ];
  swappedBrowser = installBrowser swapped [ ];
  disabledBrowser = installBrowser baseline [
    { programs.brave.enable = lib.mkForce false; }
  ];
  packageCount =
    cfg: pkg:
    lib.count (p: lib.getName p == lib.getName pkg) cfg.environment.systemPackages;
  bravePolicyFile = name: "brave/policies/managed/${name}.json";
  hasNoBrave =
    cfg:
    !cfg.programs.brave.enable
    && !(builtins.hasAttr (bravePolicyFile "default") cfg.environment.etc)
    && !(builtins.hasAttr (bravePolicyFile "extra") cfg.environment.etc);
  nativeBrowserMatches =
    cfg: desktop:
    let
      expected = desktop.braveConfig;
    in
    expected == null
    || (
      cfg.programs.brave.enable
      && toString cfg.programs.brave.package == toString expected.package
      && cfg.programs.brave.extensions == expected.extensions
      && cfg.programs.brave.policies == expected.policies
      &&
        builtins.fromJSON cfg.environment.etc.${bravePolicyFile "default"}.text == {
          ExtensionInstallForcelist = expected.extensions;
        }
      &&
        builtins.fromJSON cfg.environment.etc.${bravePolicyFile "extra"}.text
        == expected.policies
    );
  minimal = headless [ ];
  editor = headless [
    modules.programs-nvim
    { my.programs.nvim.enable = true; }
  ];
  disabledDesktop = headless [ modules.hyprland ];
  missingUser = headless [
    { users.users.operator.isNormalUser = lib.mkForce false; }
  ];
  operator = headless [
    modules.core-operator
    { my.host.ssh.authorizedKeys = [ "unused-test-key" ]; }
  ];
  editorPackage =
    cfg:
    lib.findFirst (
      p: p ? gitPackage
    ) null cfg.users.users.${cfg.my.operator.username}.packages;
  # Deliberately use native option values rather than the presence of packages.
  hostCommands =
    config:
    import ../packages/hyprland/host-commands.nix {
      inherit lib config;
      brightness = "/mock/brightnessctl";
      recording = "/mock/record";
    };
  noAudio = hostCommands minimal;
  audio = hostCommands (headless [
    modules.hardware-audio
    { my.hardware.audio.enable = true; }
  ]);
  recording = hostCommands (headless [
    modules.hardware-audio
    {
      my.hardware.audio.enable = true;
      programs.gpu-screen-recorder.gtk.enable = true;
    }
  ]);
  # TODO: Make host regression checks reflect each host's selected components.
  # A future headless VPS must not be forced to evaluate a desktop/theme or
  # satisfy the desktop assertions in testHostsFollowSelectedProviders.
  # Check desktop composition only for enabled Hyprland profiles; check Fish,
  # Git, Neovim, NetworkManager and other integrations against their actual
  # enablement, including absence when disabled. Keep the fixed-provider
  # replacement/removal fixtures and missing-requirement tests independent of
  # host choices. In modules/checks/component-dependencies.nix, source the
  # installed lock binding test from a deliberate fixture rather than box-01.
  # Verify both current hosts and a synthetic headless host in the configurations
  # set, plus a desktop without optional CLI/audio/network integrations.
  hosts = map (
    host:
    let
      cfg = host.config;
      profile = compose {
        inherit (host) pkgs;
        theme = cfg.my.theme;
      };
    in
    {
      inherit cfg profile;
    }
  ) (lib.attrValues configurations);
  has =
    needle: haystack:
    lib.hasInfix (builtins.unsafeDiscardStringContext needle) haystack;
in
{
  inherit
    removed
    swapped
    noAudio
    recording
    ;
  failures = lib.runTests {
    testPreviewUsesSameSelection = {
      expr =
        preview.desktop.terminalDesktop == defaults.terminalDesktop
        && preview.desktop.fishInit == defaults.fishInit
        &&
          preview.desktop.applications.fileManager.settings.theme
          == defaults.applications.fileManager.settings.theme
        &&
          defaults.environment.FILEMANAGER == lib.getExe defaults.applications.fileManager
        && has (lib.getExe defaults.applications.fileManager) defaults.commands.fileManager
        && lib.attrNames preview.desktop.commands == lib.attrNames defaults.commands
        && lib.all (
          name: has "${name}=${defaults.mimeDefaults.${name}};" preview.mimeAppsText
        ) (lib.attrNames defaults.mimeDefaults);
      expected = true;
    };

    testOriginalProvidersKeepIdentitiesAndPolicy = {
      expr =
        baseline.terminalDesktop == "com.mitchellh.ghostty.desktop"
        && has "abbr gssh" baseline.fishInit
        && has "abbr gkeys" baseline.fishInit
        && baseline.mimeDefaults."inode/directory" == "yazi-ghostty.desktop"
        && baseline.mimeDefaults."application/pdf" == "brave-browser.desktop"
        && baseline.mimeDefaults."text/html" == "brave-browser.desktop"
        && baseline.mimeDefaults."x-scheme-handler/http" == "brave-browser.desktop"
        && baseline.mimeDefaults."x-scheme-handler/https" == "brave-browser.desktop"
        && !(lib.elem "brave" baseline.unfree)
        && nativeBrowserMatches baselineBrowser baseline;
      expected = true;
    };

    testRemovedRolesLeaveNoIntegration = {
      expr =
        lib.attrNames removed.applications == [ "terminal" ]
        &&
          lib.attrNames removed.commands == [
            "screenshot"
            "terminal"
          ]
        && removed.fishInit == ""
        && hasNoBrave removedBrowser
        && removed.mimeDefaults == { }
        && removed.fileManagerDesktop == null
        && !(removed.environment ? FILEMANAGER)
        && !(removed.environment ? BEMOJI_CUSTOM_LIST)
        && !(lib.elem "brave" removed.unfree)
        && lib.all (
          p:
          !has "brave" (lib.getName p)
          && !has "ghostty" (lib.getName p)
          && !has "yazi" (lib.getName p)
        ) removed.packages;
      expected = true;
    };

    testSwappingProvidersRecalculatesIntegration = {
      expr =
        swapped.terminalDesktop == "foot.desktop"
        && swapped.fishInit == ""
        && hasNoBrave swappedBrowser
        && packageCount swappedBrowser swapped.applications.browser == 1
        && swapped.mimeDefaults."x-scheme-handler/https" == "firefox.desktop"
        && swapped.mimeDefaults."inode/directory" == "yazi-foot.desktop"
        && swapped.mimeDefaults."application/pdf" == "firefox.desktop"
        && has (lib.getExe pkgs.xdg-terminal-exec) swapped.commands.fileManager
        && has (lib.getExe pkgs.yazi) swapped.commands.fileManager
        && !has "ghostty" swapped.commands.fileManager
        && !(lib.elem "brave" swapped.unfree);
      expected = true;
    };

    testNativeBraveOwnsInstallationAndPolicy = {
      expr =
        let
          cfg = baselineBrowser.programs.brave;
          ids = [
            "ghmbeldphafepmbegfdlkpapadhbakde"
            "mgngbgbhliflggkamjnpdmegbkidiapm"
            "nkbihfbeogaeaoehlefnkodbefgpgknn"
          ];
        in
        nativeBrowserMatches baselineBrowser baseline
        && packageCount baselineBrowser cfg.package == 1
        && lib.elem cfg.package baseline.packages
        && !(lib.elem cfg.package baseline.installedPackages)
        &&
          cfg.extensions
          == map (id: "${id};https://clients2.google.com/service/update2/crx") ids
        && !(cfg.policies ? ExtensionInstallForcelist)
        && cfg.policies.ExtensionSettings.${lib.head ids}.toolbar_pin == "force_pinned"
        && cfg.policies.BrowserThemeColor == theme.colors.background
        && cfg.policies.BlockThirdPartyCookies
        && cfg.policies.SafeBrowsingProtectionLevel == 1
        && !cfg.policies.BraveP3AEnabled
        && !cfg.policies.BraveStatsPingEnabled
        && !cfg.policies.BraveWebDiscoveryEnabled;
      expected = true;
    };

    testSelectedNativeBrowserCannotBeDisabled = {
      expr = lib.any (
        entry:
        has "The selected Brave desktop provider requires" entry.message
        && !entry.assertion
      ) disabledBrowser.assertions;
      expected = true;
    };

    testMissingRequiredTerminalFails = {
      expr =
        (builtins.tryEval (compose {
          terminal = null;
        })).success;
      expected = false;
    };

    testHeadlessFishHasNoDesktopOrEditorIntegrations = {
      expr =
        minimal.programs.fish.enable
        && !has "gssh" minimal.programs.fish.interactiveShellInit
        && !has "gkeys" minimal.programs.fish.interactiveShellInit
        && !(minimal.programs.fish.shellAbbrs ? g)
        && !(minimal.programs.fish.shellAbbrs ? v)
        && !(minimal.programs.fish.shellAbbrs ? ngc)
        && !(minimal.programs.fish.shellAliases ? vim)
        && !(minimal.environment.variables ? HYPRLAND_STUBS);
      expected = true;
    };

    testEditorWithoutDesktopOrManagedGit = {
      expr =
        editor.programs.fish.shellAbbrs ? v
        && editor.programs.fish.shellAbbrs ? vi
        && editor.programs.fish.shellAliases ? vim
        && !(editor.programs.fish.shellAbbrs ? g)
        && !(editor.environment.variables ? HYPRLAND_STUBS)
        && toString (editorPackage editor).gitPackage == toString pkgs.git;
      expected = true;
    };

    testDisabledDesktopEvenWhenImported = {
      expr =
        !disabledDesktop.programs.hyprland.enable
        && hasNoBrave disabledDesktop
        && !disabledDesktop.services.hypridle.enable
        && !disabledDesktop.programs.gpu-screen-recorder.enable
        && !disabledDesktop.programs.gpu-screen-recorder.gtk.enable
        && disabledDesktop.my.desktop.hyprland.extraBindings == [ ]
        && !has "gssh" disabledDesktop.programs.fish.interactiveShellInit
        && !(disabledDesktop.environment.variables ? HYPRLAND_STUBS);
      expected = true;
    };

    testMissingOperatorFailsClearly = {
      expr = lib.any (
        entry:
        has "Fish requires the primary operator" entry.message && !entry.assertion
      ) missingUser.assertions;
      expected = true;
    };

    testOperatorPermissionsFollowProviders = {
      expr =
        operator.users.users.operator.openssh.authorizedKeys.keys == [ ]
        && !(lib.elem "networkmanager" operator.users.users.operator.extraGroups)
        && !(lib.elem "fel" operator.users.users.operator.extraGroups);
      expected = true;
    };

    testOnlyEnabledAudioServicesSupplyCommands = {
      expr =
        !(noAudio ? volume)
        && !(noAudio ? media)
        && has "/bin/wpctl" audio.volume
        && has "/bin/playerctl" audio.media;
      expected = true;
    };

    testOnlyEnabledRecorderSuppliesCommand = {
      expr =
        !(noAudio ? recording)
        && !(audio ? recording)
        && recording.recording == "/mock/record";
      expected = true;
    };

    testHostsFollowSelectedProviders = {
      expr = lib.all (
        { cfg, profile }:
        cfg.xdg.terminal-exec.settings.default == [ profile.terminalDesktop ]
        && lib.all (
          name:
          lib.elem profile.mimeDefaults.${name} (
            lib.toList cfg.xdg.mime.defaultApplications.${name}
          )
        ) (lib.attrNames profile.mimeDefaults)
        && has profile.fishInit cfg.programs.fish.interactiveShellInit
        && cfg.programs.fish.shellAbbrs ? g
        && cfg.programs.fish.shellAbbrs ? v
        &&
          toString (editorPackage cfg).gitPackage == toString cfg.my.programs.git.package
        && cfg.environment.variables ? HYPRLAND_STUBS
        && cfg.programs.hyprlock.enable
        && cfg.services.hypridle.enable
        && cfg.programs.nm-applet.enable
        && nativeBrowserMatches cfg profile
      ) hosts;
      expected = true;
    };
  };
}
