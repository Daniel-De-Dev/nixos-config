"""Run the actual configured Yazi in a pseudo-terminal."""

import os
import pathlib
import sys
import tempfile
import time

import pexpect

yazi = sys.argv[1]


def sgr(code, color):
  rgb = ";".join(str(int(color[i : i + 2], 16)) for i in (1, 3, 5))
  return f"\x1b[{code};2;{rgb}m".encode()


neutral = sgr(38, sys.argv[2])
highlight = sgr(48, sys.argv[3])
with tempfile.TemporaryDirectory() as temp:
  root = pathlib.Path(temp)
  home = root / "home"
  home.mkdir()
  project = home / "demo"
  project.mkdir()
  for filename in ("a-first", "code.rs", "startup.prof", "system.log", "test.txt"):
    (project / filename).write_text("hello\n")
  cwd_file = root / "cwd"
  env = os.environ.copy()
  env.update(
    HOME=str(home),
    XDG_CONFIG_HOME=str(root / "config"),
    XDG_CACHE_HOME=str(root / "cache"),
    XDG_STATE_HOME=str(root / "state"),
    XDG_DATA_HOME=str(root / "data"),
    XDG_RUNTIME_DIR=str(root),
    TERM="xterm-256color",
    COLORTERM="truecolor",
  )
  child = pexpect.spawn(
    yazi,
    ["--cwd-file=" + str(cwd_file), str(project)],
    env=env,
    dimensions=(28, 110),
    timeout=20,
  )
  try:
    child.expect_exact(highlight + "  a-first".encode())
    child.expect_exact(neutral + "".encode())
    child.expect_exact(neutral + "󰌱".encode())
    child.expect_exact(b"test.txt")
    child.send(b"\x1b[?997;2n")  # Light color scheme report.
    # The Rust icon's native light-preset color confirms the theme was reloaded.
    child.expect_exact(sgr(38, "#6f5242"))
    child.send(b"jj")
    child.expect_exact(b"startup.prof")
    child.send(b"k")
    child.expect_exact(neutral + "".encode())
    child.send(b"\x1bOP")  # F1 (xterm).
    child.expect(b"Search keybindings")
    child.send(b"Go home")
    time.sleep(0.4)
    child.send(b"\r")
    time.sleep(0.4)
    child.send(b"q")
    child.expect(pexpect.EOF)
    child.close()
    assert child.exitstatus == 0
    # Selecting the search result must actually execute the action.
    assert cwd_file.read_text() == str(home)
  finally:
    child.close(force=True)
