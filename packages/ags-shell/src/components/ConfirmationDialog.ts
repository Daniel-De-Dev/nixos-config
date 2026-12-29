import { Gdk, Gtk } from "ags/gtk4";
import { jsx } from "ags/gtk4/jsx-runtime";
import GObject from "gi://GObject?version=2.0";
import { containsFocus, DismissArea } from "./input";
import Pango from "gi://Pango?version=1.0";

type ConfirmationRequest = {
  title: string;
  description: string;
  confirmLabel: string;
  onConfirm: () => void;
};

export default function ConfirmationDialog(onClose: () => void) {
  let request: ConfirmationRequest | null = null;

  function close(accepted = false) {
    if (!request) return;
    const current = request;
    request = null;
    widget.set_visible(false);
    onClose();
    if (accepted) current.onConfirm();
  }

  const title = jsx(Gtk.Label, {
    class: "shell-heading",
    xalign: 0,
    wrap: true,
  });
  const description = jsx(Gtk.Label, {
    class: "shell-dialog-description",
    xalign: 0,
    wrap: true,
    wrapMode: Pango.WrapMode.WORD_CHAR,
    maxWidthChars: 48,
  });
  const cancel = jsx(Gtk.Button, {
    label: "Cancel",
    class: "shell-dialog-button",
    hexpand: true,
    onClicked: () => {
      close();
    },
  });
  const confirm = jsx(Gtk.Button, {
    class: "shell-dialog-button shell-danger-button",
    hexpand: true,
    onClicked: () => {
      close(true);
    },
  });
  const panel = jsx(Gtk.Box, {
    orientation: Gtk.Orientation.VERTICAL,
    widthRequest: 440,
    hexpand: false,
    vexpand: false,
    halign: Gtk.Align.CENTER,
    valign: Gtk.Align.CENTER,
    class: "shell-dialog",
    accessibleRole: Gtk.AccessibleRole.DIALOG,
    children: [
      jsx(Gtk.Box, {
        orientation: Gtk.Orientation.VERTICAL,
        class: "shell-dialog-content",
        children: [title, description],
      }),
      jsx(Gtk.Box, {
        homogeneous: true,
        children: [cancel, confirm],
      }),
    ],
  });
  function cancelArea(vertical = false) {
    return DismissArea(() => {
      close();
    }, vertical);
  }

  // Keep the modal on the same layer surface, including its keyboard focus.
  const widget = jsx(Gtk.Box, {
    orientation: Gtk.Orientation.VERTICAL,
    visible: false,
    hexpand: true,
    vexpand: true,
    class: "shell-modal-scrim",
    children: [
      cancelArea(true),
      jsx(Gtk.Box, {
        children: [cancelArea(), panel, cancelArea()],
      }),
      cancelArea(true),
    ],
  });

  return {
    widget,
    get visible() {
      return request !== null;
    },
    open(next: ConfirmationRequest) {
      request = next;
      title.label = next.title;
      description.label = next.description;
      confirm.label = next.confirmLabel;
      const label = new GObject.Value();
      label.init(GObject.TYPE_STRING);
      label.set_string(next.title);
      const help = new GObject.Value();
      help.init(GObject.TYPE_STRING);
      help.set_string(next.description);
      panel.update_property(
        [Gtk.AccessibleProperty.LABEL, Gtk.AccessibleProperty.DESCRIPTION],
        [label, help],
      );
      widget.set_visible(true);
      // A destructive action must always require moving away from Cancel.
      cancel.grab_focus();
    },
    cancel: () => {
      close();
    },
    handleKey(key: number): boolean {
      if (!request) return false;
      if (key === Gdk.KEY_Escape) {
        close();
      } else if (key === Gdk.KEY_Left || key === Gdk.KEY_Up) {
        cancel.grab_focus();
      } else if (key === Gdk.KEY_Right || key === Gdk.KEY_Down) {
        confirm.grab_focus();
      } else if (key === Gdk.KEY_Tab || key === Gdk.KEY_ISO_Left_Tab) {
        (containsFocus(cancel) ? confirm : cancel).grab_focus();
      } else if (
        key === Gdk.KEY_Return ||
        key === Gdk.KEY_KP_Enter ||
        key === Gdk.KEY_space
      ) {
        close(containsFocus(confirm));
      }
      // Trap focus and keep all background shortcuts inactive while modal.
      return true;
    },
  };
}
