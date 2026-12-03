# Translate the shared host monitor data into Hyprland's Lua API.
{ lib, monitors }:
let
  toLua = lib.generators.toLua { };
in
lib.concatMap (
  m:
  let
    output = if m.description != null then "desc:${m.description}" else m.connector;
    settings = {
      inherit output;
      mode = "${toString m.width}x${toString m.height}@${toString m.refreshRate}";
      position = "${toString m.x}x${toString m.y}";
      inherit (m) scale;
      bitdepth = m.bitDepth;
    }
    // lib.optionalAttrs (m.vrr != null) { inherit (m) vrr; };
  in
  [ "hl.monitor(${toLua settings})" ]
  ++
    lib.optional (m.defaultWorkspace != null)
      "hl.workspace_rule(${
        toLua {
          workspace = toString m.defaultWorkspace;
          monitor = output;
          default = true;
        }
      })"
  ++ lib.optional m.primary "hl.config(${
    toLua { cursor.default_monitor = output; }
  })"
) monitors
++ [
  # Give unlisted displays a usable mode.
  ''hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })''
]
