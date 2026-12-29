import Pango from "gi://Pango?version=1.0";
import app from "ags/gtk4/app";
import { Astal, Gdk, Gtk } from "ags/gtk4";
import { createRoot, onCleanup } from "ags";
import { DismissArea } from "./input";
import { jsx } from "ags/gtk4/jsx-runtime";
import GLib from "gi://GLib?version=2.0";

const PANEL_SIZE = { width: 640, height: 520 };

type ShellWindowProps = {
  name: string;
  title: string;
  subtitle: string;
  content: Gtk.Widget;
  overlay?: Gtk.Widget;
  // Return true when an inner prompt handled the dismissal.
  onDismiss?: () => boolean;
  hint: string;
  initialFocus?: Gtk.Widget;
  onClose?: () => void;
  onKeyPress?: (key: number, modifiers: Gdk.ModifierType) => boolean;
};

export default function ShellWindow(props: ShellWindowProps) {
  props.content.hexpand = true;
  props.content.vexpand = true;

  const anchor: Astal.WindowAnchor =
    Astal.WindowAnchor.TOP |
    Astal.WindowAnchor.BOTTOM |
    Astal.WindowAnchor.LEFT |
    Astal.WindowAnchor.RIGHT;
  const display = Gdk.Display.get_default();
  let backdrops: { window: Astal.Window; dispose: () => void }[] = [];
  let backdropSync = 0;

  function dismissArea(vertical = false) {
    return DismissArea(() => {
      if (props.onDismiss?.() !== true) window.set_visible(false);
    }, vertical);
  }

  function clearBackdrops() {
    if (backdropSync) {
      GLib.source_remove(backdropSync);
      backdropSync = 0;
    }
    for (const backdrop of backdrops) {
      backdrop.dispose();
      backdrop.window.destroy();
    }
    backdrops = [];
  }

  function syncBackdrops() {
    clearBackdrops();
    if (!window.visible || !display) return;
    const current = window.get_current_monitor();
    for (const [i, monitor] of app.get_monitors().entries()) {
      if (monitor === current) continue;
      const backdrop = createRoot((dispose) => {
        const window = jsx(Astal.Window, {
          name: `${props.name}-backdrop-${String(i)}`,
          namespace: "nixos-shell",
          application: app,
          class: "shell-window",
          visible: false,
          gdkmonitor: monitor,
          anchor,
          layer: Astal.Layer.OVERLAY,
          exclusivity: Astal.Exclusivity.IGNORE,
          keymode: Astal.Keymode.NONE,
          children: dismissArea(true),
        });
        return { window, dispose };
      });
      backdrops.push(backdrop);
      backdrop.window.set_visible(true);
    }
  }

  function queueBackdrops() {
    if (backdropSync) return;
    // Let GDK process the menu's output before deciding which monitors to cover.
    backdropSync = GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => {
      backdropSync = 0;
      syncBackdrops();
      return GLib.SOURCE_REMOVE;
    });
  }

  const panel = jsx(Gtk.Box, {
    orientation: Gtk.Orientation.VERTICAL,
    widthRequest: PANEL_SIZE.width,
    heightRequest: PANEL_SIZE.height,
    hexpand: false,
    vexpand: false,
    halign: Gtk.Align.CENTER,
    valign: Gtk.Align.CENTER,
    class: "shell-panel",
    children: [
      jsx(Gtk.Box, {
        orientation: Gtk.Orientation.VERTICAL,
        class: "shell-header",
        children: [
          jsx(Gtk.Label, {
            label: props.title,
            ellipsize: Pango.EllipsizeMode.END,
            xalign: 0,
            class: "shell-heading",
          }),
          jsx(Gtk.Label, {
            label: props.subtitle,
            ellipsize: Pango.EllipsizeMode.END,
            xalign: 0,
            class: "shell-subtitle",
          }),
        ],
      }),
      props.content,
      jsx(Gtk.Box, {
        class: "shell-footer",
        children: [
          jsx(Gtk.Label, {
            label: props.hint,
            ellipsize: Pango.EllipsizeMode.END,
            xalign: 0,
            class: "shell-hint",
          }),
        ],
      }),
    ],
  });

  const layout = jsx(Gtk.Box, {
    orientation: Gtk.Orientation.VERTICAL,
    children: [
      dismissArea(true),
      jsx(Gtk.Box, {
        children: [dismissArea(), panel, dismissArea()],
      }),
      dismissArea(true),
    ],
  });
  const overlay = new Gtk.Overlay({ visible: true });
  overlay.set_child(layout);
  if (props.overlay) {
    overlay.add_overlay(props.overlay);
    props.overlay.set_can_target(true);
  }

  const window = jsx(Astal.Window, {
    name: props.name,
    namespace: "nixos-shell",
    application: app,
    class: "shell-window",
    visible: false,
    anchor,
    layer: Astal.Layer.OVERLAY,
    exclusivity: Astal.Exclusivity.IGNORE,
    // Hyprland's exclusive layers also capture pointer input across monitors,
    // preventing the non-interactive backdrops from receiving dismissal clicks.
    keymode: Astal.Keymode.ON_DEMAND,
    onMap: () => {
      queueBackdrops();
      props.initialFocus?.grab_focus();
    },
    onUnmap: () => {
      clearBackdrops();
      props.onClose?.();
    },
    // Tooltips can temporarily move focus away from the layer surface. Dismiss
    // through the click backdrops, Escape, toggling, or an explicit menu action.
    $: (self) => {
      self.add_controller(
        jsx(Gtk.EventControllerKey, {
          propagationPhase: Gtk.PropagationPhase.CAPTURE,
          onKeyPressed: (_, key, _keycode, modifiers) => {
            if (props.onKeyPress?.(key, modifiers)) return true;
            if (key === Gdk.KEY_Escape) {
              self.set_visible(false);
              return true;
            }
            return false;
          },
        }),
      );
    },
    children: overlay,
  });

  // AGS forwards Gdk.Display's monitor-list changes as a property notification.
  const changed = app.connect("notify", (_, property) => {
    if (property.name === "monitors") queueBackdrops();
  });
  onCleanup(() => {
    clearBackdrops();
    app.disconnect(changed);
  });
  return window;
}
