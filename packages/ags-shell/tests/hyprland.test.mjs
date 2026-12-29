import assert from "node:assert/strict";
import { test } from "node:test";
import { eventName, focusRequest, parseClients } from "../src/lib/hyprland.ts";

test("named workspaces do not require numeric IDs", () => {
  const input = [
    {
      address: "0xabc123",
      class: "org.gnome.Nautilus",
      title: "Files",
      workspace: { address: "workspace:abc", type: "named", name: "files" },
    },
    {
      address: "0x321",
      title: "",
      class: "foot",
      workspace: { id: 1, name: "1" },
    },
  ];
  assert.deepEqual(parseClients(JSON.stringify(input)), [
    { address: "0xabc123", class: "org.gnome.Nautilus", title: "Files" },
    { address: "0x321", class: "foot", title: "" },
  ]);
  assert.deepEqual(parseClients("[]"), []);
});

test("invalid IPC fields are rejected before entering the search or dispatcher", () => {
  for (const input of [
    "{}",
    "[null]",
    '[{"address":"0x1","title":1,"class":"foot"}]',
    '[{"address":"bad","title":"x","class":"foot"}]',
  ])
    assert.throws(() => parseClients(input));
});

test("native focus request validates the complete window address", () => {
  assert.equal(
    focusRequest({ address: "0xabc", class: "foot", title: "Terminal" }),
    'hl.dsp.focus({ window = "address:0xabc" })',
  );
  assert.throws(() =>
    focusRequest({ address: '0xabc"})', class: "", title: "" }),
  );
});

test("event names are extracted without parsing or executing their payload", () => {
  assert.equal(
    eventName("windowtitlev2>>abc,title,with>>characters"),
    "windowtitlev2",
  );
  assert.equal(eventName("configreloaded>>"), "configreloaded");
  assert.equal(eventName("bad"), "");
});
