# Shared applications, appearance and visual services for both desktop launch modes.
{
  lib,
  pkgs,
  theme ?
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [ ../../themes/module.nix ];
    }).config.my.theme,
  # The selected terminal is required; the other application roles are optional.
  terminal ? import ../ghostty/desktop.nix { inherit pkgs theme; },
  browser ? import ../brave/desktop.nix { inherit pkgs theme; },
  fileManager ? import ../yazi { inherit pkgs theme; },
  # TODO: Give Bemoji a small provider in packages/bemoji/desktop.nix.
  # Move its specific -t/-n/-c flags, BEMOJI_CUSTOM_LIST generation and
  # required menu/typing/clipboard helpers into that provider or its wrapper.
  # The composition should consume the selected picker command/package and
  # any environment contribution, not assume a Bemoji CLI. Keep shared
  # desktop tools needed independently; remove orphaned Bemoji-only helpers
  # (e.g. bemenu/wtype) when no picker is selected. Test the existing picker
  # in both launch modes, null selection (no binding, discovery action or
  # stale settings/dependencies), and a substitute with different arguments.
  emojiPicker ? pkgs.bemoji,
  calculator ? pkgs.qalculate-qt,
}:
let
  clipboard = pkgs.callPackage ../clipboard { };
  applications = lib.filterAttrs (_: package: package != null) {
    terminal = terminal.package;
    browser = if browser == null then null else browser.package;
    inherit fileManager emojiPicker calculator;
  };
  fileManagerArgs = [
    (lib.getExe pkgs.xdg-terminal-exec)
    "--app-id=${lib.getName fileManager}-files"
    "--"
    (lib.getExe fileManager)
  ];
  fileManagerId =
    if fileManager == null then
      null
    else
      "${lib.getName fileManager}-${terminal.id}";
  commands = {
    terminal = lib.getExe terminal.package;
    screenshot = lib.getExe screenshot;
  }
  // lib.optionalAttrs (browser != null) { browser = lib.getExe browser.package; }
  // lib.optionalAttrs (fileManager != null) {
    # Use the selected XDG terminal, not a terminal-specific CLI.
    fileManager = lib.escapeShellArgs fileManagerArgs;
  }
  // lib.optionalAttrs (emojiPicker != null) {
    emojiPicker = "${lib.getExe emojiPicker} -t -n -c";
  }
  // lib.optionalAttrs (calculator != null) {
    calculator = lib.getExe calculator;
  };
  cursor = {
    package = pkgs.posy-cursors;
    name = "Posy_Cursor_Black";
    size = 24;
  };
  wallpaper = ../../modules/desktop/hyprland/src/wallpaper.jpg;
  # TODO: Provide real random/select wallpaper commands before registering
  # those shortcuts. awww 0.12 has img/query/restore, not random/select;
  # the current profile declares only one wallpaper.
  setWallpaper = pkgs.writeShellApplication {
    name = "hyprland-wallpaper";
    runtimeInputs = [ pkgs.awww ];
    text = ''
      for _ in {1..50}; do
        if awww query >/dev/null 2>&1; then
          exec awww img ${wallpaper}
        fi
        sleep 0.1
      done
      echo 'Wallpaper daemon did not become ready.' >&2
      exit 1
    '';
  };
  fileManagerDesktop = pkgs.makeDesktopItem {
    name = fileManagerId;
    desktopName =
      if lib.getName fileManager == "yazi" then
        "Yazi File Manager"
      else
        "File Manager";
    exec = "${lib.concatStringsSep " " fileManagerArgs} %f";
    icon = "system-file-manager";
    terminal = false;
    categories = [
      "System"
      "FileTools"
      "FileManager"
    ];
    mimeTypes = [
      "inode/directory"
      "application/x-directory"
    ];
  };
  emojiList = pkgs.runCommand "hyprland-emojis" { } ''
    ${pkgs.gnused}/bin/sed -n 's/^.*; fully-qualified.*# \(\S*\) \S* \(.*$\)/\1 \2/gp' \
      ${pkgs.unicode-emoji.emoji-test}/share/unicode/emoji/emoji-test.txt > "$out"
  '';
  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = [
      pkgs.gimp
      pkgs.grimblast
      pkgs.wl-clipboard
      pkgs.libnotify
      clipboard
    ];
    text = builtins.readFile ../../modules/desktop/hyprland/src/scripts/screenshot.sh;
  };
  commonPackages = [
    cursor.package
    pkgs.adwaita-icon-theme
    pkgs.bemenu
    pkgs.awww
    pkgs.wtype
    pkgs.wl-clipboard
    pkgs.xdg-terminal-exec
    pkgs.xdg-utils
    clipboard
  ]
  ++ lib.optional (fileManager != null) fileManagerDesktop;
  validDesktopId = id: builtins.isString id && lib.hasSuffix ".desktop" id;
in
assert lib.assertMsg
  (
    builtins.isAttrs terminal
    && terminal ? package
    && terminal ? id
    && builtins.isString terminal.id
    && builtins.match "[a-zA-Z0-9_-]+" terminal.id != null
    && terminal ? desktopId
    && validDesktopId terminal.desktopId
  )
  "Hyprland requires a terminal provider: select a package, id and desktopId in packages/hyprland/desktop.nix.";
assert lib.assertMsg
  (
    browser == null
    || (
      builtins.isAttrs browser
      && browser ? package
      && browser ? desktopId
      && validDesktopId browser.desktopId
    )
  )
  "Hyprland browser must supply package and desktopId, or be null to omit the integration.";
{
  inherit
    applications
    clipboard
    commands
    cursor
    wallpaper
    screenshot
    ;
  fileManagerDesktop = if fileManager == null then null else fileManagerDesktop;
  terminalDesktop = terminal.desktopId;
  fishInit = terminal.fishInit or "";
  # The selected Brave provider owns native installation and policies.
  # Null or a plain browser contributes no Brave-specific configuration.
  braveConfig = if browser == null then null else browser.braveConfig or null;
  mimeDefaults =
    lib.optionalAttrs (fileManager != null) {
      "inode/directory" = "${fileManagerId}.desktop";
      "application/x-directory" = "${fileManagerId}.desktop";
    }
    // lib.optionalAttrs (browser != null) (
      lib.genAttrs [
        "text/html"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
        "application/pdf"
        "image/jpeg"
        "image/png"
        "image/gif"
        "image/webp"
        "image/svg+xml"
        "video/mp4"
      ] (_: browser.desktopId)
    );
  unfree = [
    (lib.getName cursor.package)
  ]
  ++ lib.optionals (browser != null) (browser.unfree or [ ]);
  packages = lib.attrValues applications ++ commonPackages;
  installedPackages =
    lib.attrValues (
      if browser != null && (browser.braveConfig or null) != null then
        removeAttrs applications [ "browser" ]
      else
        applications
    )
    ++ commonPackages;
  environment = {
    GTK_THEME = "Adwaita:dark";
    GTK_IM_MODULE = "simple";
    NIXOS_OZONE_WL = "1";
    XCURSOR_THEME = cursor.name;
    XCURSOR_SIZE = toString cursor.size;
    TERMINAL = commands.terminal;
  }
  // lib.optionalAttrs (fileManager != null) {
    FILEMANAGER = lib.getExe fileManager;
  }
  // lib.optionalAttrs (emojiPicker != null) {
    BEMOJI_CUSTOM_LIST = "${emojiList}";
  };
  # NixOS runs these as user units; the preview starts the same commands directly.
  services = {
    awww = {
      command = "${pkgs.awww}/bin/awww-daemon";
      afterStart = lib.getExe setWallpaper;
    };
    clipboard-history.command = "${lib.getExe clipboard} watch";
    # TODO: Check for stale per-user fr.emersion.mako.service registrations
    # offering org.freedesktop.Notifications; verify ownership before cleanup.
    mako.command = lib.getExe pkgs.mako;
  };
}
