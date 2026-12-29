# Brave owns its configured package and native NixOS policy contribution.
{ pkgs, theme }:
let
  inherit (theme) colors;
  inherit (pkgs) lib;
  protonPass = "ghmbeldphafepmbegfdlkpapadhbakde";
  removeYTShorts = "mgngbgbhliflggkamjnpdmegbkidiapm";
  metamask = "nkbihfbeogaeaoehlefnkodbefgpgknn";

  pdfDark = pkgs.callPackage ./pdf-dark { inherit theme; };
  # TODO: Verify dark WebUI and hardware decoding in brave://gpu, then test
  # removing the explicit Wayland/IME flags one at a time (nixpkgs sets them
  # in Wayland sessions); preserve the existing Fish/keyboard dead-key fix.
  package = pkgs.brave.override {
    commandLineArgs = lib.escapeShellArgs [
      "--force-dark-mode"
      "--load-extension=${pdfDark}"
      "--ozone-platform-hint=auto"
      "--enable-wayland-ime"
    ];
  };

  extensions = map (id: "${id};https://clients2.google.com/service/update2/crx") [
    protonPass
    removeYTShorts
    metamask
  ];

  policies = {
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
    BraveVPNDisabled = true;
    BraveAIChatEnabled = false;
    BraveNewsDisabled = true;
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
    BraveP3AEnabled = false;
    BraveStatsPingEnabled = false;
    BraveWebDiscoveryEnabled = false;

    ExtensionSettings = {
      "${protonPass}" = {
        "toolbar_pin" = "force_pinned";
      };
    };
  };
in
{
  inherit package pdfDark;
  desktopId = "brave-browser.desktop";

  # Native module owns installation and both policy files. The desktop
  # composition must not also add the same package to systemPackages.
  braveConfig = { inherit package extensions policies; };
}
