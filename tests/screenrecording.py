"""Exercise the recording lifecycle with mock desktop services and real FFmpeg files."""

import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest


SCRIPT = Path(sys.argv.pop(1)).resolve()
MOCK = r"""
import json
import os
from pathlib import Path
import shutil
import signal
import sys
import time

name = Path(sys.argv[0]).name
args = sys.argv[1:]
root = Path(os.environ["RECORDING_TEST_ROOT"])
with (root / "events.jsonl").open("a") as log:
    log.write(json.dumps([name, *args]) + "\n")

if name == "hyprctl":
    if "activeworkspace" in args:
        print(json.dumps({"monitor": os.getenv("TEST_MONITOR", "DP-1") or None}))
    else:
        print(json.dumps([{"name": "eDP-1", "focused": False},
                          {"name": "DP-2", "focused": True}]))
elif name == "slurp":
    if os.getenv("TEST_CANCEL_AREA"):
        sys.exit(1)
    print("320x240+10+20")
elif name == "pactl":
    device = os.getenv("TEST_SINK", "speakers") if args == ["get-default-sink"] else os.getenv("TEST_SOURCE", "microphone")
    if not device:
        sys.exit(1)
    print(device)
elif name == "gpu-screen-recorder":
    if os.getenv("TEST_START_FAIL"):
        sys.exit(23)
    stopped = False

    def stop(*_):
        global stopped
        stopped = True

    signal.signal(signal.SIGINT, stop)
    (root / "ready").touch()
    while not stopped:
        time.sleep(0.01)
    if os.getenv("TEST_STOP_FAIL"):
        sys.exit(24)
    if not os.getenv("TEST_EMPTY_FILE"):
        tracks = args.count("-a")
        file = Path(args[args.index("-o") + 1])
        shutil.copyfile(Path(os.environ["RECORDING_TEST_FIXTURES"]) / f"{tracks}.mp4", file)
elif name == "notify-send":
    fail = os.getenv("TEST_NOTIFY_FAIL")
    if fail == "all" or (fail == "prepare" and "Preparing for Editor" in args):
        sys.exit(1)
    if "--wait" in args and os.getenv("TEST_OPEN_EDITOR"):
        print("open")
elif name == "ags-clipboard":
    assert args[0] == "copy-file" and Path(args[1]).stat().st_size > 0
    if os.getenv("TEST_CLIPBOARD_FAIL"):
        sys.exit(25)
elif name == "ffmpeg":
    if os.getenv("TEST_CONVERSION_FAIL"):
        sys.exit(26)
    os.execv(os.environ["RECORDING_TEST_FFMPEG"], ["ffmpeg", *args])
elif name == "davinci-resolve":
    assert Path(args[0]).stat().st_size > 0
else:
    raise AssertionError(name)
"""


class ScreenRecordingTests(unittest.TestCase):
  @classmethod
  def setUpClass(cls):
    cls.fixtures = tempfile.TemporaryDirectory()
    cls.addClassCleanup(cls.fixtures.cleanup)
    cls.ffmpeg = shutil.which("ffmpeg")
    base = Path(cls.fixtures.name) / "2.mp4"
    subprocess.run(
      [
        cls.ffmpeg,
        "-nostdin",
        "-v",
        "error",
        "-y",
        "-f",
        "lavfi",
        "-i",
        "color=black:s=32x32:r=10:d=0.3",
        "-f",
        "lavfi",
        "-i",
        "anullsrc=r=48000:cl=stereo:d=0.3",
        "-f",
        "lavfi",
        "-i",
        "anullsrc=r=48000:cl=mono:d=0.3",
        "-map",
        "0:v:0",
        "-map",
        "1:a:0",
        "-map",
        "2:a:0",
        "-c:v",
        "libx264",
        "-threads",
        "1",
        "-pix_fmt",
        "yuv420p",
        "-c:a",
        "aac",
        str(base),
      ],
      check=True,
    )
    for tracks in (0, 1):
      subprocess.run(
        [
          cls.ffmpeg,
          "-nostdin",
          "-v",
          "error",
          "-y",
          "-i",
          str(base),
          "-map",
          "0:v:0",
          *(("-map", "0:a:0") if tracks else ()),
          "-c",
          "copy",
          str(base.with_name(f"{tracks}.mp4")),
        ],
        check=True,
      )

  def setUp(self):
    temp = tempfile.TemporaryDirectory()
    self.addCleanup(temp.cleanup)
    self.root = Path(temp.name)
    self.home = self.root / "home"
    self.home.mkdir()
    self.runtime = self.root / "runtime"
    self.runtime.mkdir()
    self.state = self.runtime / "screenrecording" / "recording.pid"
    mock = self.root / "mock"
    mock.mkdir()
    executable = mock / "mock.py"
    executable.write_text(f"#!{sys.executable}\n{MOCK}")
    executable.chmod(0o755)
    for name in [
      "hyprctl",
      "slurp",
      "pactl",
      "gpu-screen-recorder",
      "notify-send",
      "ags-clipboard",
      "ffmpeg",
      "davinci-resolve",
    ]:
      (mock / name).symlink_to(executable)
    self.env = {
      **os.environ,
      "HOME": str(self.home),
      "XDG_RUNTIME_DIR": str(self.runtime),
      "PATH": f"{mock}:{os.environ['PATH']}",
      "RECORDING_TEST_ROOT": str(self.root),
      "RECORDING_TEST_FIXTURES": self.fixtures.name,
      "RECORDING_TEST_FFMPEG": self.ffmpeg,
    }
    self.command = ["bash", "-euo", "pipefail", str(SCRIPT)]

  def events(self, name):
    log = self.root / "events.jsonl"
    if not log.exists():
      return []
    return [
      event[1:]
      for line in log.read_text().splitlines()
      if (event := json.loads(line))[0] == name
    ]

  def run_script(self, *args):
    return subprocess.run(
      [*self.command, *args],
      env=self.env,
      text=True,
      capture_output=True,
      timeout=10,
    )

  def capture(self, *args, stop_args=("screen",), expected=0):
    proc = subprocess.Popen(
      [*self.command, *args],
      env=self.env,
      text=True,
      stdout=subprocess.PIPE,
      stderr=subprocess.PIPE,
      start_new_session=True,
    )
    try:
      deadline = time.monotonic() + 10
      while time.monotonic() < deadline:
        if proc.poll() is not None:
          self.fail(f"Recorder exited during startup: {proc.communicate()}")
        if (
          self.state.exists()
          and (self.root / "ready").exists()
          and any("Recording Started" in args for args in self.events("notify-send"))
        ):
          break
        time.sleep(0.02)
      else:
        self.fail("Recorder did not enter the recording state")
      self.assertTrue((self.root / "ready").exists())
      stop = self.run_script(*stop_args)
      self.assertEqual(stop.returncode, 0, stop.stderr)
      _, stderr = proc.communicate(timeout=10)
      self.assertEqual(proc.returncode, expected, stderr)
      self.assertFalse(self.state.exists(), "stale recording state")
    finally:
      if proc.poll() is None:
        os.killpg(proc.pid, signal.SIGKILL)
        proc.communicate()
    files = list((self.home / "Videos").glob("*.mp4"))
    return files, stderr

  def audio_streams(self, path):
    result = subprocess.check_output(
      [
        "ffprobe",
        "-v",
        "error",
        "-select_streams",
        "a",
        "-show_entries",
        "stream=codec_name",
        "-of",
        "json",
        str(path),
      ],
      text=True,
    )
    return [s["codec_name"] for s in json.loads(result)["streams"]]

  def test_screen_without_microphone(self):
    files, _ = self.capture("screen", stop_args=("area", "--mic"))
    self.assertEqual(len(files), 1)
    self.assertEqual(self.audio_streams(files[0]), ["aac"])
    (args,) = self.events("gpu-screen-recorder")
    self.assertEqual(args[:2], ["-w", "DP-1"])
    self.assertEqual(args.count("-a"), 1)
    self.assertEqual(args[args.index("-a") + 1], "default_output")
    self.assertNotIn(["get-default-source"], self.events("pactl"))
    self.assertEqual(self.events("ags-clipboard"), [["copy-file", str(files[0])]])

  def test_area_with_microphone_and_editor_conversion(self):
    self.env.update(TEST_OPEN_EDITOR="1", TEST_NOTIFY_FAIL="prepare")
    files, _ = self.capture("area", "--mic")
    (file,) = files
    self.assertIn("_mic.mp4", file.name)
    (args,) = self.events("gpu-screen-recorder")
    self.assertEqual(args[:4], ["-w", "region", "-region", "320x240+10+20"])
    self.assertEqual(
      [args[i + 1] for i, a in enumerate(args) if a == "-a"],
      ["default_output", "device:microphone"],
    )
    self.assertEqual(self.audio_streams(file), ["aac", "aac"])
    edited = file.with_name(f"{file.stem}_edit.mov")
    self.assertEqual(self.audio_streams(edited), ["pcm_s16le", "pcm_s16le"])
    self.assertEqual(self.events("davinci-resolve"), [[str(edited)]])

  def test_notifications_unavailable(self):
    self.env["TEST_NOTIFY_FAIL"] = "all"
    files, stderr = self.capture("screen")
    (file,) = files
    self.assertIn("notification failed", stderr)
    self.assertEqual(self.events("ags-clipboard"), [["copy-file", str(file)]])
    self.assertFalse(self.events("davinci-resolve"))

  def test_no_output_device(self):
    self.env.update(TEST_SINK="", TEST_MONITOR="", TEST_OPEN_EDITOR="1")
    files, _ = self.capture("screen")
    (file,) = files
    (args,) = self.events("gpu-screen-recorder")
    self.assertEqual(args[:2], ["-w", "DP-2"])
    self.assertNotIn("-a", args)
    self.assertEqual(self.audio_streams(file), [])
    edited = file.with_name(f"{file.stem}_edit.mov")
    self.assertEqual(self.audio_streams(edited), [])
    self.assertEqual(self.events("davinci-resolve"), [[str(edited)]])

  def test_missing_or_monitor_only_microphone(self):
    for source in ("", "speakers.monitor"):
      with self.subTest(source=source):
        self.env["TEST_SOURCE"] = source
        result = self.run_script("screen", "--mic")
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("No default microphone", result.stderr)
    self.assertFalse(self.events("gpu-screen-recorder"))
    self.assertFalse(self.state.exists())

  def test_cancel_area_and_remove_stale_state(self):
    self.env["TEST_CANCEL_AREA"] = "1"
    self.state.parent.mkdir()
    self.state.write_text(f"{os.getpid()} 0 recording\n")
    result = self.run_script("area", "--mic")
    self.assertEqual(result.returncode, 0, result.stderr)
    self.assertFalse(self.state.exists())
    self.assertFalse(self.events("gpu-screen-recorder"))

  def test_start_failure_with_notifications_unavailable(self):
    self.env.update(TEST_START_FAIL="1", TEST_NOTIFY_FAIL="all")
    result = self.run_script("screen")
    self.assertEqual(result.returncode, 23, result.stderr)
    self.assertFalse(self.state.exists())
    self.assertFalse(self.events("ags-clipboard"))

  def test_stop_failure_with_notifications_unavailable(self):
    self.env.update(TEST_STOP_FAIL="1", TEST_NOTIFY_FAIL="all")
    files, _ = self.capture("screen", expected=24)
    self.assertFalse(files)
    self.assertFalse(self.events("ags-clipboard"))

  def test_missing_saved_file(self):
    self.env["TEST_EMPTY_FILE"] = "1"
    files, stderr = self.capture("screen", expected=1)
    self.assertFalse(files)
    self.assertIn("No video saved", stderr)

  def test_clipboard_failure_preserves_recording(self):
    self.env.update(TEST_CLIPBOARD_FAIL="1", TEST_NOTIFY_FAIL="all")
    files, stderr = self.capture("screen", expected=25)
    self.assertEqual(len(files), 1)
    self.assertIn("clipboard copy failed", stderr)

  def test_conversion_failure_preserves_recording(self):
    self.env.update(TEST_OPEN_EDITOR="1", TEST_CONVERSION_FAIL="1")
    files, stderr = self.capture("screen", "--mic", expected=26)
    self.assertEqual(len(files), 1)
    self.assertIn("Conversion Failed", stderr)
    self.assertFalse(self.events("davinci-resolve"))


if __name__ == "__main__":
  unittest.main(verbosity=2)
