import { Gdk, Gtk } from "ags/gtk4";
import { jsx } from "ags/gtk4/jsx-runtime";
import Gio from "gi://Gio?version=2.0";
import GioUnix from "gi://GioUnix?version=2.0";
import GLib from "gi://GLib?version=2.0";
import { createState, createComputed, With, onCleanup } from "ags";
import { execAsync } from "ags/process";
import ActionRow from "../components/ActionRow";
import ShellWindow from "../components/ShellWindow";
import { indexApplications, type Application } from "../lib/applications";
import { fuzzyRank } from "../lib/search";

const MAX_RESULTS = 50;

export default function ApplicationLauncher() {
  const directLaunch = GLib.getenv("AGS_SHELL_LAUNCH_MODE") === "direct";
  const logHint = directLaunch
    ? "See the terminal that started the preview."
    : "See the AGS service journal.";
  const [query, setQuery] = createState("");
  const [applications, setApplications] = createState<
    Application<Gio.AppInfo>[]
  >([]);
  const [error, setError] = createState("");
  let launching = false;
  const matches = createComputed(() =>
    fuzzyRank(applications(), query(), (item) => item.searchText),
  );

  function refresh() {
    try {
      setApplications(indexApplications(Gio.AppInfo.get_all()));
      setError("");
    } catch (err) {
      setApplications([]);
      setError(`Cannot read installed applications. ${logHint}`);
      console.error("Cannot read installed applications:", err);
    }
  }

  function launch(application?: Application<Gio.AppInfo>) {
    if (!application || launching) return;
    const display = Gdk.Display.get_default();
    launching = true;
    window.set_visible(false);
    const start = async () => {
      try {
        display?.sync();
        if (!application.id)
          throw new Error("Application has no desktop entry ID");
        if (directLaunch) {
          // Keep the nested display and private bus; GIO handles desktop entries.
          const context = display?.get_app_launch_context() ?? null;
          if (!application.info.launch([], context))
            throw new Error("The desktop entry could not be launched");
        } else {
          const filename =
            application.info instanceof GioUnix.DesktopAppInfo
              ? application.info.get_filename()
              : null;
          if (!filename) throw new Error("Desktop entry has no file path");
          const gio = GLib.find_program_in_path("gio");
          if (!gio) throw new Error("GIO launcher is unavailable");
          await execAsync([
            "uwsm",
            "app",
            "-t",
            "service",
            "--",
            gio,
            "launch",
            filename,
          ]);
        }
      } catch (err) {
        console.error(
          `Cannot launch ${application.id || application.name}:`,
          err,
        );
        window.set_visible(true);
        setError(`Cannot start ${application.name}. ${logHint}`);
      } finally {
        launching = false;
      }
    };
    GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => {
      void start();
      return GLib.SOURCE_REMOVE;
    });
  }

  const search = jsx(Gtk.Entry, {
    class: "shell-search",
    placeholderText: "Search applications...",
    onChanged: (self) => {
      setQuery(self.text);
    },
    onActivate: () => {
      launch(matches.peek()[0]);
    },
  });
  const list = jsx(Gtk.ScrolledWindow, {
    class: "shell-scrollable",
    hexpand: true,
    vexpand: true,
    children: jsx(Gtk.Box, {
      orientation: Gtk.Orientation.VERTICAL,
      children: With({
        value: matches,
        children: (items) =>
          jsx(Gtk.Box, {
            orientation: Gtk.Orientation.VERTICAL,
            children: [
              ...items.slice(0, MAX_RESULTS).map((application) =>
                ActionRow({
                  title: application.name,
                  description: application.description,
                  icon:
                    application.info.get_icon() ??
                    Gio.ThemedIcon.new("application-x-executable"),
                  onActivate: () => {
                    launch(application);
                  },
                }),
              ),
              jsx(Gtk.Label, {
                label: "No matching applications",
                class: "shell-hint",
                visible: items.length === 0,
              }),
              jsx(Gtk.Label, {
                label: `Showing the first ${String(MAX_RESULTS)} of ${String(items.length)} applications. Type to narrow your search.`,
                class: "shell-hint",
                wrap: true,
                visible: items.length > MAX_RESULTS,
              }),
            ],
          }),
      }),
    }),
  });
  const window = ShellWindow({
    name: "application-launcher",
    title: "Applications",
    subtitle: "Fuzzy search installed applications",
    hint: "Enter to launch first result · Tab to choose · Esc to close",
    initialFocus: search,
    onClose: () => {
      search.text = "";
      setQuery("");
      setError("");
      list.get_vadjustment().set_value(0);
    },
    content: jsx(Gtk.Box, {
      orientation: Gtk.Orientation.VERTICAL,
      children: [
        search,
        jsx(Gtk.Label, {
          label: error,
          visible: error(Boolean),
          class: "shell-hint",
          wrap: true,
        }),
        list,
      ],
    }),
  });
  window.connect("map", refresh);
  const monitor = Gio.AppInfoMonitor.get();
  const changed = monitor.connect("changed", () => {
    if (window.visible) refresh();
  });
  onCleanup(() => {
    monitor.disconnect(changed);
  });
  return window;
}
