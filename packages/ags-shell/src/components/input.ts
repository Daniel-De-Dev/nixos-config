import { Gtk } from "ags/gtk4";
import { jsx } from "ags/gtk4/jsx-runtime";

// Gtk.Entry delegates focus to its internal Gtk.Text in GTK4.
export function containsFocus(widget: Gtk.Widget): boolean {
  const root = widget.get_root();
  if (!(root instanceof Gtk.Window)) return false;
  const focus = root.get_focus();
  return focus === widget || (focus?.is_ancestor(widget) ?? false);
}

export function DismissArea(onDismiss: () => void, vertical = false) {
  return jsx(Gtk.Box, {
    hexpand: true,
    vexpand: vertical,
    $: (self) => {
      self.add_controller(
        jsx(Gtk.GestureClick, {
          button: 0,
          onPressed: (gesture) => {
            gesture.set_state(Gtk.EventSequenceState.CLAIMED);
            onDismiss();
          },
        }),
      );
    },
  });
}
