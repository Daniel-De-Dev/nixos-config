import Pango from "gi://Pango?version=1.0";
import { Gtk } from "ags/gtk4";
import { type Accessor } from "ags";
import { jsx } from "ags/gtk4/jsx-runtime";
import { iconName } from "./icons";
import type Gio from "gi://Gio?version=2.0";

type ActionRowProps = {
  title: string;
  description: string;
  icon: string | Gio.Icon;
  leading?: Gtk.Widget;
  tooltip?: string;
  visible?: boolean | Accessor<boolean>;
  selected?: boolean | Accessor<boolean>;
  onFocus?: () => void;
  onActivate: () => void;
};

export default function ActionRow(props: ActionRowProps) {
  return jsx(Gtk.Button, {
    class:
      typeof props.selected === "function"
        ? props.selected((selected) =>
            selected ? "shell-action-row selected" : "shell-action-row",
          )
        : props.selected
          ? "shell-action-row selected"
          : "shell-action-row",
    visible: props.visible ?? true,
    tooltipText: props.tooltip ?? props.title,
    onClicked: props.onActivate,
    $: (self) => {
      self.add_controller(
        jsx(Gtk.EventControllerFocus, {
          onEnter: () => {
            props.onFocus?.();
          },
        }),
      );
    },
    children: jsx(Gtk.Box, {
      children: [
        props.leading ??
          jsx(Gtk.Image, {
            ...(typeof props.icon === "string"
              ? { iconName: iconName(props.icon) }
              : { gicon: props.icon }),
            class: "shell-item-icon",
            pixelSize: 24,
          }),
        jsx(Gtk.Box, {
          orientation: Gtk.Orientation.VERTICAL,
          hexpand: true,
          children: [
            jsx(Gtk.Label, {
              label: props.title,
              ellipsize: Pango.EllipsizeMode.END,
              xalign: 0,
              class: "shell-item-title",
            }),
            jsx(Gtk.Label, {
              label: props.description,
              ellipsize: Pango.EllipsizeMode.END,
              xalign: 0,
              class: "shell-item-description",
            }),
          ],
        }),
      ],
    }),
  });
}
