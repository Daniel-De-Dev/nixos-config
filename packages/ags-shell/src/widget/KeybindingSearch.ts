import Pango from "gi://Pango?version=1.0";
import { Gdk, Gtk } from "ags/gtk4";
import { jsx } from "ags/gtk4/jsx-runtime";
import GLib from "gi://GLib?version=2.0";
import {
  createState,
  createComputed,
  With,
  onCleanup,
  type Accessor,
} from "ags";
import { exec } from "ags/process";
import ShellWindow from "../components/ShellWindow";
import { fuzzyRank } from "../lib/search";
import {
  activationRequest,
  parseActionIds,
  parseKeybindings,
  type Keybinding,
} from "../lib/keybindings";

function BindingItem(
  binding: Keybinding,
  activate: (binding: Keybinding) => void,
) {
  return jsx(Gtk.Button, {
    class: "shell-action-row",
    sensitive: Boolean(binding.action),
    tooltipText: binding.action
      ? "Run once"
      : "Use this shortcut on the keyboard",
    onClicked: () => {
      activate(binding);
    },
    children: jsx(Gtk.Box, {
      orientation: Gtk.Orientation.VERTICAL,
      children: [
        jsx(Gtk.Label, {
          label: binding.description,
          tooltipText: binding.description,
          class: "shell-item-title",
          xalign: 0,
          ellipsize: Pango.EllipsizeMode.END,
        }),
        jsx(Gtk.Label, {
          label: [
            binding.shortcut,
            binding.context,
            binding.action ? "Run once" : "Keyboard only",
          ]
            .filter(Boolean)
            .join(" · "),
          class: "shell-item-description",
          xalign: 0,
        }),
      ],
    }),
  });
}

export default function KeybindingSearch(events: Accessor<{ name: string }>) {
  const [query, setQuery] = createState("");
  const [bindings, setBindings] = createState<Keybinding[]>([]);
  const [error, setError] = createState("");
  let running = false;
  const matches = createComputed(() =>
    fuzzyRank(
      bindings(),
      query(),
      (item) => `${item.description} ${item.shortcut} ${item.context}`,
    ),
  );

  function refresh() {
    try {
      const ids = parseActionIds(
        exec([
          "hyprctl",
          "repl",
          "return nixos_shortcuts and nixos_shortcuts.list() or '[]'",
        ]),
      );
      setBindings(parseKeybindings(exec(["hyprctl", "-j", "binds"]), ids));
      setError("");
    } catch (err) {
      setBindings([]);
      setError("Cannot read Hyprland bindings. See the AGS service journal.");
      console.error("Cannot read Hyprland bindings:", err);
    }
  }

  function activate(binding?: Keybinding) {
    const request = binding && activationRequest(binding);
    if (!request || running) return;
    running = true;
    window.set_visible(false);
    GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => {
      try {
        // Finish unmapping the layer surfaces before acting on the focused client.
        Gdk.Display.get_default()?.sync();
        const response = exec([
          "hyprctl",
          "eval",
          request.slice("eval ".length),
        ]);
        if (response.trim() !== "ok") throw new Error(response);
      } catch (err) {
        console.error("Cannot run shortcut:", err);
        window.set_visible(true);
        setError(
          "Cannot run this shortcut. Reopen search to refresh, or check the AGS journal.",
        );
      } finally {
        running = false;
      }
      return GLib.SOURCE_REMOVE;
    });
  }

  const search = jsx(Gtk.Entry, {
    class: "shell-search",
    placeholderText: "Search descriptions or shortcuts...",
    onChanged: (self) => {
      setQuery(self.text);
    },
    onActivate: () => {
      activate(matches.peek()[0]);
    },
  });
  const results = jsx(Gtk.Box, {
    orientation: Gtk.Orientation.VERTICAL,
    children: With({
      value: matches,
      children: (items) =>
        jsx(Gtk.Box, {
          orientation: Gtk.Orientation.VERTICAL,
          children: items.map((item) => BindingItem(item, activate)),
        }),
    }),
  });
  const list = jsx(Gtk.ScrolledWindow, {
    class: "shell-scrollable",
    hexpand: true,
    vexpand: true,
    children: jsx(Gtk.Box, {
      orientation: Gtk.Orientation.VERTICAL,
      children: [
        results,
        jsx(Gtk.Label, {
          label: "No matching bindings",
          visible: matches((items) => items.length === 0),
          class: "shell-hint",
          wrap: true,
        }),
      ],
    }),
  });
  const window = ShellWindow({
    name: "keybinding-search",
    title: "Keyboard shortcuts",
    subtitle: "Fuzzy search through the running Hyprland configuration",
    hint: "Enter to run first result · Tab to choose · Esc to close",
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
  onCleanup(
    events.subscribe(() => {
      if (
        window.visible &&
        ["connected", "configreloaded"].includes(events.peek().name)
      )
        refresh();
    }),
  );
  return window;
}
