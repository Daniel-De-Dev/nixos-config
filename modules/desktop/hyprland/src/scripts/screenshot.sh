DIR="${HOME}/Screenshots"
FILE="Screenshot_$(date +%Y-%m-%d_%H-%M-%S).png"
EDITOR="gimp"

mkdir -p "${DIR}"

# $1 will be "screen", "area", or "active"
MODE="${1:-screen}"

OUT_FILE="${DIR}/${FILE}"
# TODO: Test December grimblast's frozen-area cursor capture (requires
# supporting hyprpicker) and stdout PNG streaming; simplify the clipboard
# path only if it preserves file-backed history, MIME types, saved paths
# and the notification/editor workflow. Validate all three capture modes.
grimblast --freeze save "${MODE}" "${OUT_FILE}"

if [[ -f ${OUT_FILE} ]]; then
  ags-clipboard copy-file "${OUT_FILE}"

  # TODO: Treat notification delivery as best-effort, independently of capture.
  # Preserve the saved PNG/clipboard history and successful capture result
  # if no notification daemon exists or notify-send fails. Keep a useful
  # diagnostic and the editor action when delivery succeeds; do not suppress
  # actual capture/clipboard failures. Test with a failing notification client
  # and a working action response, in installed and nested sessions.
  # Send notification with action button.
  ACTION=$(notify-send \
    -i "${OUT_FILE}" \
    -a "Screenshot" \
    "Screenshot Saved" \
    "Copied to clipboard. Click to edit." \
    --action="open=Open in GIMP" \
    --wait)

  # TODO: Fix that the action actually works
  if [[ ${ACTION} == "open" ]]; then
    ${EDITOR} "${OUT_FILE}" &
  fi
fi
