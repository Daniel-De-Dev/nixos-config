# Query Hyprland's active keyboard. Do not depend on Hyprlock's native
# Caps Lock border state, which can remain stale on the locked screen.
# Fail visibly rather than reporting an unknown state as Caps Lock off.
if ! state=$(timeout 1s hyprctl -j devices 2>/dev/null | jq -er '
  [.keyboards[]? | select(.main == true)] |
  if length != 1 then "unknown"
  elif .[0].capsLock == true then "on"
  elif .[0].capsLock == false then "off"
  else "unknown"
  end
' 2>/dev/null); then
  state=unknown
fi

case "$state" in
on) printf '%s\n' 'Caps Lock is on' ;;
off) ;;
*) printf '%s\n' 'Caps Lock status unavailable' ;;
esac
