import { Gdk, Gtk } from "ags/gtk4";

// Prefer an available fallback rather than assigning an invalid name to
// Astal.Icon.
export function iconName(name: string): string {
  const display = Gdk.Display.get_default();
  const theme = display && Gtk.IconTheme.get_for_display(display);
  return (
    [name, "application-x-executable", "image-missing"].find(
      (candidate) => candidate && theme?.has_icon(candidate),
    ) ?? "image-missing"
  );
}
