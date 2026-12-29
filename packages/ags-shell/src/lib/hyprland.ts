export type Client = {
  address: string;
  title: string;
  class: string;
};

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function isAddress(value: unknown): value is string {
  return typeof value === "string" && /^0x[0-9a-f]+$/i.test(value);
}

// Hyprland 0.57's named workspaces do not necessarily have a numeric ID.
// The switcher needs only these three fields, not AstalHyprland's full schema.
export function parseClients(response: string): Client[] {
  const clients: unknown = JSON.parse(response);
  if (!Array.isArray(clients))
    throw new Error("Expected a Hyprland client array");
  return clients.map((value: unknown) => {
    if (
      !isRecord(value) ||
      !isAddress(value["address"]) ||
      typeof value["title"] !== "string" ||
      typeof value["class"] !== "string"
    )
      throw new Error("Invalid Hyprland client");
    return {
      address: value["address"],
      title: value["title"],
      class: value["class"],
    };
  });
}

export function focusRequest(client: Client): string {
  if (!isAddress(client.address)) throw new Error("Invalid window address");
  return `hl.dsp.focus({ window = "address:${client.address}" })`;
}

export function eventName(line: string): string {
  const separator = line.indexOf(">>");
  return separator > 0 ? line.slice(0, separator) : "";
}
