# Brave's desktop selection owns its wrapper, identity and installed policy.
{
  pkgs,
  wrapper-manager,
  theme,
}:
let
  inherit (theme) colors;
  protonPass = "ghmbeldphafepmbegfdlkpapadhbakde";
  removeYTShorts = "mgngbgbhliflggkamjnpdmegbkidiapm";
  metamask = "nkbihfbeogaeaoehlefnkodbefgpgknn";
in
{
  package =
    (wrapper-manager.lib {
      inherit pkgs;
      modules = [
        {
          wrappers.brave = {
            basePackage = pkgs.brave;
            programs.brave.prependFlags = [
              "--force-dark-mode"
              "--enable-features=WebUIDarkMode"
              "--load-extension=${./pdf-dark}"
              # TODO: Test if --ozone-platform-hint=auto is redundant with
              # modern Chromium/Brave native Wayland defaults. Recheck
              # --enable-wayland-ime and the dead-key fix one flag at a time;
              # preserve input, native Wayland, PDF extension and dark mode.
              "--ozone-platform-hint=auto"
              "--enable-wayland-ime"
            ];
          };
        }
      ];
    }).config.wrappers.brave.wrapped;
  desktopId = "brave-browser.desktop";
  unfree = [ "brave" ];

  # TODO: Migrate to the new native programs.brave module at this
  # nixpkgs pin (enable, package, extensions, policies). Preserve
  # the desktop wrapper/extension force-install and exact managed
  # privacy/UI policy; avoid duplicate policy files and packages.
  # Verify brave://policy, force-installed extensions, PDF dark mode,
  # default browser and preview before removing environment.etc.

  # TODO: Review Brave 1.101 privacy changes (automatic Meta photo
  # tracking-ID removal, expanded alias support if useful) and validate
  # managed Shields/privacy settings and extensions. Check browser alias
  # functionality against existing Proton Pass workflow before adding it.

  etc."brave/policies/managed/default.json".text = builtins.toJSON {
    BrowserThemeColor = colors.background;

    DeveloperToolsAvailability = 1;

    # Workflow & Interface Defaults
    PromptForDownloadLocation = true;
    RestoreOnStartup = 1;
    NewTabPageLocation = "about:blank";
    HardwareAccelerationModeEnabled = true;

    # Disable Built-in Managers
    PasswordManagerEnabled = false;
    AutofillAddressEnabled = false;
    AutofillCreditCardEnabled = false;

    # Privacy & Search
    BlockThirdPartyCookies = true;
    DefaultSearchProviderEnabled = true;
    DefaultSearchProviderSearchURL = "https://search.brave.com/search?q={searchTerms}";
    SearchSuggestEnabled = false;

    # Strip Bloatware completely
    BraveWalletDisabled = true;
    BraveVPNButtonVisible = false;
    BraveRewardsDisabled = true;
    PromotionalTabsEnabled = false;
    TorDisabled = true;

    # UI and Visuals
    ShowBookmarksBar = false;
    ShowHomeButton = false;
    SyncDisabled = false;

    # Search and Privacy
    SafeBrowsingProtectionLevel = 1;
    MetricsReportingEnabled = false;

    ExtensionInstallForcelist = [
      "${protonPass};https://clients2.google.com/service/update2/crx"
      "${removeYTShorts};https://clients2.google.com/service/update2/crx"
      "${metamask};https://clients2.google.com/service/update2/crx"
    ];

    ExtensionSettings = {
      "${protonPass}" = {
        "toolbar_pin" = "force_pinned";
      };
    };
  };
}
