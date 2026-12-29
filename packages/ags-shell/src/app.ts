import app from "ags/gtk4/app";
import { watchHyprland } from "./lib/hyprland-ipc";
import GLib from "gi://GLib?version=2.0";
import WindowSwitcher from "./widget/WindowSwitcher";
import KeybindingSearch from "./widget/KeybindingSearch";
import ApplicationLauncher from "./widget/ApplicationLauncher";
import ClipboardManager from "./widget/ClipboardManager";

const windows = [
  "window-switcher",
  "keybinding-search",
  "application-launcher",
  "clipboard-manager",
];

app.start({
  instanceName: GLib.getenv("AGS_SHELL_INSTANCE") ?? "nixos-shell",
  css: GLib.getenv("AGS_SHELL_STYLE") ?? "",
  requestHandler(args, res) {
    const [request] = args;
    if (args.length === 1 && request && windows.includes(request)) {
      const win = app.get_window(request);
      if (win) {
        const show = !win.visible;
        for (const name of windows) app.get_window(name)?.set_visible(false);
        win.visible = show;
      }
      res("ok");
    } else {
      res("unknown");
    }
  },
  main() {
    const events = watchHyprland();
    WindowSwitcher(events);
    KeybindingSearch(events);
    ApplicationLauncher();
    ClipboardManager();
  },
});
