import { createState, createComputed } from "ags";
import { Gtk } from "ags/gtk4";
import { jsx } from "ags/gtk4/jsx-runtime";
import Gio from "gi://Gio?version=2.0";
import GioUnix from "gi://GioUnix?version=2.0";
import GLib from "gi://GLib?version=2.0";
import { indexApplications } from "../src/lib/applications";

// These checks fail if unresolved imports or permissive types erase inference.
export function checkTypes(): void {
  const [applications, setApplications] = createState(
    indexApplications(Gio.AppInfo.get_all()),
  );
  const [query, setQuery] = createState("");
  createComputed(() => {
    const items = applications();
    const text = query();
    // @ts-expect-error Application metadata has no such property.
    items[0]?.missingProperty;
    // @ts-expect-error The query is inferred as a string.
    text.toFixed();
    return items.filter((item) => item.searchText.includes(text));
  });

  // @ts-expect-error The state setter accepts a string, not a number.
  setQuery(123);
  // @ts-expect-error Application metadata cannot be replaced with strings.
  setApplications(["application"]);
  // @ts-expect-error GTK width requests must be numbers.
  jsx(Gtk.Window, { widthRequest: "wide" });
  jsx(Gtk.EventControllerKey, {
    onKeyPressed: (_self, key) => {
      // @ts-expect-error GTK key controllers expose a numeric keyval.
      key.startsWith("x");
      return false;
    },
  });
  // @ts-expect-error GIO application IDs must be strings.
  GioUnix.DesktopAppInfo.new(123);
  // @ts-expect-error GLib environment variable names must be strings.
  GLib.getenv(123);
}
