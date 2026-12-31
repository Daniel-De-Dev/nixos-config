# Prefer MIME defaults, but keep the explicit editor/extract/reveal choices.
{ pkgs, theme }: {
  yazi = {
    mgr = {
      sort_by = "natural";
      linemode = "size";
      show_hidden = false;
    };
    opener.open = [
      {
        run = "${pkgs.lib.getExe' pkgs.xdg-utils "xdg-open"} %s1";
        desc = "Open with system default";
        orphan = true;
        for = "linux";
      }
    ];

    # Other default rules already use xdg-open (including media). Override
    # the exceptions for text, code and archives without replacing Yazi's
    # built-in virtual filesystem and trash workflows.
    open.prepend_rules = [
      {
        mime = "folder/*";
        use = [
          "open"
          "edit"
          "reveal"
        ];
      }
      {
        mime = "text/*";
        use = [
          "open"
          "edit"
          "reveal"
        ];
      }
      {
        mime = "application/{json,ndjson,javascript,wine-extension-ini}";
        use = [
          "open"
          "edit"
          "reveal"
        ];
      }
      {
        mime = "inode/empty";
        use = [
          "open"
          "edit"
          "reveal"
        ];
      }
      {
        mime = "application/{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma,compress,archive,cpio,arj,xar,ms-cab*}";
        use = [
          "open"
          "extract"
          "reveal"
        ];
      }
    ];
  };
  theme = import ./theme.nix { inherit theme; };

  keymap.mgr.prepend_keymap = [
    {
      on = "<F1>";
      run = "help";
      desc = "Search keybindings";
    }
  ];
}
