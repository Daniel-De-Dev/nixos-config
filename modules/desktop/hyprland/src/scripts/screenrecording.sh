mode=${1:-screen}
mic=${2:-}
if [[ ($mode != screen && $mode != area) || (-n $mic && $mic != --mic) || $# -gt 2 ]]; then
  printf 'Usage: screenrecording [screen|area] [--mic]\n' >&2
  exit 2
fi

dir="$HOME/Videos"
runtime="${XDG_RUNTIME_DIR:?}/screenrecording"
state="$runtime/recording.pid"
mkdir -p "$dir" "$runtime"

notify() {
  if ! timeout 5s notify-send -a "Screen Recording" "$@"; then
    printf 'Screen recording: notification failed\n' >&2
  fi
}

report_error() {
  printf '%s: %s\n' "$1" "$2" >&2
  notify -u critical "$1" "$2"
}

# The kernel start time distinguishes the recorder from a reused PID.
process_start() {
  local stat
  local -a fields
  stat=$(cat "/proc/$1/stat" 2>/dev/null) || return 1
  read -r -a fields <<<"${stat##*) }"
  if ((${#fields[@]} < 20)) || [[ ${fields[0]} == Z ]]; then
    return 1
  fi
  printf '%s\n' "${fields[19]}"
}

# Serialize state changes, but never hold the lock during capture or notification actions.
exec 9>"$runtime/control.lock"
flock -n 9 || exit 0

if [[ -f $state ]]; then
  if read -r pid started phase <"$state" &&
    [[ $pid =~ ^[1-9][0-9]*$ && $started =~ ^[0-9]+$ ]] &&
    [[ $(process_start "$pid") == "$started" ]]; then
    if [[ $phase != stopping ]]; then
      if ! kill -INT "$pid" 2>/dev/null; then
        report_error "Recording Stop Failed" "Could not signal the recording process."
        exit 1
      fi
      printf '%s %s stopping\n' "$pid" "$started" >"$state"
    fi
    exit 0
  fi
  rm -f "$state"
fi

if [[ $mode == area ]]; then
  if ! area=$(slurp -f '%wx%h+%x+%y' -b "#00000080" -c "#888888ff" -w 1); then
    exit 0
  fi
  [[ -n $area ]] || exit 0
  capture=(-w region -region "$area")
else
  if ! monitor=$(hyprctl -j activeworkspace | jq -er '.monitor | select(type == "string" and length > 0)'); then
    if ! monitor=$(hyprctl -j monitors | jq -er '([.[] | select(.focused)] + .)[0].name | select(type == "string" and length > 0)'); then
      report_error "Recording Failed" "No active monitor found."
      exit 1
    fi
  fi
  capture=(-w "$monitor")
fi

audio=()
if sink=$(pactl get-default-sink 2>/dev/null) && [[ -n $sink ]]; then
  audio+=(-a default_output)
fi
if [[ $mic == --mic ]]; then
  if ! source=$(pactl get-default-source 2>/dev/null) || [[ -z $source || $source == *.monitor ]]; then
    report_error "Recording Failed" "No default microphone found."
    exit 1
  fi
  # Repeated -a arguments create separate audio streams rather than mixing.
  audio+=(-a "device:$source")
fi

stem="$dir/Recording_$(date +%Y-%m-%d_%H-%M-%S)"
if [[ $mic == --mic ]]; then
  stem="${stem}_mic"
fi
file="$stem.mp4"
suffix=1
while [[ -e $file ]]; do
  file="${stem}_$suffix.mp4"
  suffix=$((suffix + 1))
done
log="$runtime/$(basename "${file%.mp4}").log"

gpu-screen-recorder "${capture[@]}" -f 60 -k h264 -ac aac "${audio[@]}" -o "$file" >"$log" 2>&1 9>&- &
pid=$!
started=$(process_start "$pid") || started=
if [[ -n $started ]]; then
  printf '%s %s recording\n' "$pid" "$started" >"$state"
fi
sleep 0.5
flock -u 9
if [[ -n $started && $(process_start "$pid") == "$started" ]]; then
  message="Press a recording shortcut again to stop."
  if [[ $mic == --mic ]]; then
    message="Microphone enabled. $message"
  fi
  notify "Recording Started" "$message"
fi

# The launching process owns finalization and can report the real exit status.
result=0
wait "$pid" || result=$?

flock 9
if [[ -f $state ]] && read -r saved_pid saved_start _ <"$state" &&
  [[ $saved_pid == "$pid" && $saved_start == "$started" ]]; then
  rm -f "$state"
fi
flock -u 9
exec 9>&-

if ((result != 0)); then
  report_error "Recording Failed" "Check $log for details (exit $result)."
  exit "$result"
fi
if [[ ! -s $file ]]; then
  report_error "Recording Failed" "No video saved. Check $log for details."
  exit 1
fi

if ags-clipboard copy-file "$file"; then
  message="Saved to Videos and copied to clipboard."
else
  result=$?
  message="Saved to Videos, but clipboard copy failed."
  printf '%s\n' "$message" >&2
fi

# A failed notification must not invalidate the saved video or clipboard result.
if action=$(notify-send -i video-x-generic -a "Screen Recording" \
  "Recording Stopped" "$message" --action="open=Open in Editor" --wait); then
  if [[ $action == open ]]; then
    edit_file="${file%.mp4}_edit.mov"
    notify "Preparing for Editor" "Converting audio for DaVinci Resolve..."
    if ffmpeg -nostdin -v error -y -i "$file" -map 0:v:0 -map '0:a?' \
      -c:v copy -c:a pcm_s16le "$edit_file" >>"$log" 2>&1; then
      davinci-resolve "$edit_file" &
    else
      result=$?
      report_error "Conversion Failed" "Check $log for details (exit $result)."
    fi
  fi
else
  printf 'Screen recording: notification failed\n' >&2
fi

exit "$result"
