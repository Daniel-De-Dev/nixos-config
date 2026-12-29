# TODO: Configure Yazi through pkgs.yazi.override (settings, plugins,
# flavors and initLua, as supported by the pinned package) rather than
# duplicating wrapper logic. Preserve the shared desktop/preview launch
# path and existing MIME/opener intent below.
#
# TODO: Test Ghostty 1.4's expanded Kitty graphics protocol with Yazi
# image previews and image cleanup on resize/exit before adding plugins.
# [opener]
# # Define a custom execution block for Brave
# brave = [
#     { run = 'brave "$@"', orphan = true, desc = "Open in Brave Browser" }
# ]
#
# [open]
# # Force Yazi to use our Brave opener for these specific file groupings
# prepend_rules = [
#     { mime = "application/pdf", use = "brave" },
#     { mime = "image/*", use = "brave" },
#     { mime = "video/mp4", use = "brave" }
# ]
_: { }
