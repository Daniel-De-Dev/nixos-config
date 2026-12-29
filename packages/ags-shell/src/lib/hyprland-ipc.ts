import { createState, onCleanup } from "ags";
import Gio from "gi://Gio?version=2.0";
import GLib from "gi://GLib?version=2.0";
import { eventName } from "./hyprland";

// TODO: Revalidate workspace/window event names and payloads in Hyprland
// 0.57, including named workspaces, reconnects, layout changes and monitor
// hotplug. Use native query APIs for device/monitor state where appropriate;
// keep event-driven updates and lightweight direct IPC unless Astal offers
// a demonstrably simpler, equally reliable and lower-cost integration.
// Share one event socket between the two Hyprland menus. Query only on map
// or relevant events, rather than polling or constructing AstalHyprland's
// full monitor/workspace/client object graph.
export function watchHyprland() {
  const [event, setEvent] = createState({ name: "" });
  const runtime = GLib.getenv("XDG_RUNTIME_DIR");
  const signature = GLib.getenv("HYPRLAND_INSTANCE_SIGNATURE");
  const cancellable = new Gio.Cancellable();
  let connection: Gio.SocketConnection | null = null;
  let retry = 0;
  let stopped = false;
  let reported = false;

  function retryConnection(error: unknown) {
    if (stopped) return;
    if (!reported) {
      console.error("Hyprland event socket unavailable:", error);
      reported = true;
    }
    if (connection) {
      try {
        connection.close(null);
      } catch {
        // Already disconnected.
      }
      connection = null;
    }
    if (!retry)
      retry = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 2000, () => {
        retry = 0;
        connect();
        return GLib.SOURCE_REMOVE;
      });
  }

  function read(stream: Gio.DataInputStream) {
    stream.read_line_async(GLib.PRIORITY_DEFAULT, cancellable, (_, result) => {
      if (stopped) return;
      try {
        const [line] = stream.read_line_finish_utf8(result);
        if (line === null)
          throw new Error("Hyprland event socket disconnected");
        const name = eventName(line);
        if (name) setEvent({ name });
        read(stream);
      } catch (error) {
        retryConnection(error);
      }
    });
  }

  function connect() {
    if (!runtime || !signature) {
      // Menus can still refresh when opened if the socket is unavailable.
      if (!reported)
        console.error("Missing Hyprland session environment for live events");
      reported = true;
      return;
    }
    const address = Gio.UnixSocketAddress.new(
      `${runtime}/hypr/${signature}/.socket2.sock`,
    );
    const client = new Gio.SocketClient();
    client.connect_async(address, cancellable, (_, result) => {
      try {
        const socket = client.connect_finish(result);
        if (stopped) {
          socket.close(null);
          return;
        }
        connection = socket;
        reported = false;
        setEvent({ name: "connected" });
        read(Gio.DataInputStream.new(socket.get_input_stream()));
      } catch (error) {
        retryConnection(error);
      }
    });
  }

  connect();
  onCleanup(() => {
    stopped = true;
    cancellable.cancel();
    if (retry) GLib.source_remove(retry);
    if (connection) {
      try {
        connection.close(null);
      } catch {
        // Already disconnected.
      }
    }
  });
  return event;
}
