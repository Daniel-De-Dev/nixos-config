"""Check Bat's configured terminal behavior and raw shell pipelines."""

import errno
import os
from pathlib import Path
import plistlib
import pty
import re
import select
import subprocess
import sys
import tempfile
import termios
import time
import tty


def run(*args, **kwargs):
  return subprocess.run(
    args, check=True, capture_output=True, timeout=30, **kwargs
  ).stdout


def terminal(*args):
  """Capture terminal output without displaying terminal control bytes."""
  master, slave = pty.openpty()
  try:
    tty.setraw(slave)
    termios.tcsetwinsize(slave, (24, 80))
    subprocess.run(
      args,
      check=True,
      stdin=subprocess.DEVNULL,
      stdout=slave,
      stderr=subprocess.PIPE,
      timeout=30,
    )
    os.close(slave)
    slave = None
    output = bytearray()
    while True:
      try:
        chunk = os.read(master, 4096)
      except OSError as exc:
        if exc.errno != errno.EIO:
          raise
        break
      if not chunk:
        break
      output.extend(chunk)
    return bytes(output)
  finally:
    if slave is not None:
      os.close(slave)
    os.close(master)


def read_exact(stream, size):
  deadline = time.monotonic() + 15
  output = bytearray()
  while len(output) < size:
    assert select.select([stream], [], [], max(0, deadline - time.monotonic()))[0], (
      "bat -u did not flush output with stdin still open"
    )
    chunk = os.read(stream.fileno(), size - len(output))
    assert chunk, "bat closed the output stream prematurely"
    output.extend(chunk)
  return bytes(output)


aliases = sys.argv[1]
with tempfile.TemporaryDirectory() as directory:
  root = Path(directory)
  config = root / "config"
  cache = root / "cache"
  home = root / "home"
  for folder in (config, cache, home):
    folder.mkdir()

  os.environ.update(
    HOME=str(home),
    XDG_CONFIG_HOME=str(home / ".config"),
    XDG_CACHE_HOME=str(home / ".cache"),
    BAT_CONFIG_DIR=str(config),
    BAT_CACHE_PATH=str(cache),
    BAT_THEME="ansi",
    TERM="xterm-256color",
    GIT_CONFIG_NOSYSTEM="1",
  )
  os.environ.pop("BAT_OPTS", None)

  plain = ("--paging=never", "--color=never", "--style=plain", "--language=txt")
  fish = ("fish", "--no-config", "--interactive", "-c")
  raw_fish = ("fish", "--no-config", "-c")
  view = 'source "$argv[1]"; cat $argv[2..-1]'

  text = root / "untrusted text.txt"
  raw = "safe\rtext\n\x1b[31mred\u202e\u200b\n".encode()
  safe = "safe\ufffdtext\n\ufffd[31mred\ufffd\ufffd\n".encode()
  text.write_bytes(raw)

  # Check the generated system Bat configuration independently of Fish.
  assert terminal("bat", *plain, str(text)) == safe
  assert run("bat", *plain, str(text)) == raw
  assert run("bat", *plain, "--sanitize=always", str(text)) == safe
  displayed = terminal(*fish, view, aliases, *plain, str(text))
  assert safe in displayed and raw not in displayed

  # Pipes, redirection and scripts retain even non-UTF-8 bytes.
  binary = root / "raw bytes.bin"
  binary_bytes = raw + b"\x00\xff\n"
  binary.write_bytes(binary_bytes)
  assert run(*fish, view, aliases, "--", str(binary)) == binary_bytes
  assert run(*raw_fish, view, aliases, "--", str(binary)) == binary_bytes
  assert terminal(*raw_fish, view, aliases, "--", str(binary)) == binary_bytes
  assert binary_bytes in terminal(
    *fish, 'source "$argv[1]"; command cat -- "$argv[2]"', aliases, str(binary)
  )
  copied = root / "copy.bin"
  run(
    *fish,
    'source "$argv[1]"; cat -- "$argv[2]" > "$argv[3]"',
    aliases,
    str(binary),
    str(copied),
  )
  assert copied.read_bytes() == binary_bytes

  # Word wrapping should not split a word that fits on the next line.
  prose = root / "prose.txt"
  prose.write_text("alpha beta gamma delta\n")
  assert b"alpha beta\ngamma delta\n" in terminal(
    *fish, view, aliases, *plain, "--terminal-width=15", str(prose)
  )
  assert run(*fish, view, aliases, str(prose)) == prose.read_bytes()

  # Bat initially reads a complete first line to identify the input.
  # After that, -u should flush a partial line before the writer closes.
  with subprocess.Popen(
    ["bat", "-u", *plain],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
  ) as stream:
    try:
      stream.stdin.write(b"first\n")
      stream.stdin.flush()
      assert read_exact(stream.stdout, 6) == b"first\n"
      stream.stdin.write(b"partial")
      stream.stdin.flush()
      assert read_exact(stream.stdout, 7) == b"partial"
      stream.stdin.close()
      assert stream.wait(timeout=15) == 0
    finally:
      if stream.poll() is None:
        stream.kill()

  # Check the installed binary against a real index using SHA-256.
  repo = root / "sha256"
  run("git", "init", "-q", "--object-format=sha256", str(repo))
  tracked = repo / "tracked.txt"
  tracked.write_text("line 1\n")
  run("git", "add", "tracked.txt", cwd=repo)
  run(
    "git",
    "-c",
    "user.name=Test",
    "-c",
    "user.email=test@example.invalid",
    "-c",
    "commit.gpgsign=false",
    "commit",
    "-qm",
    "Initial",
    cwd=repo,
  )
  tracked.write_text("line 1\nline 2 added\n")
  diff = run(
    "bat",
    "--diff",
    "--plain",
    "--decorations=always",
    "--color=never",
    "--paging=never",
    "--terminal-width=80",
    "tracked.txt",
    cwd=repo,
  )
  assert re.search(rb"(?m)^\s*\+\s*line 2 added$", diff), repr(diff)

  # No custom assets should mean no cache build. A fresh custom theme and
  # syntax should trigger one automatically, without shell startup hooks.
  assert not (cache / "themes.bin").exists()
  (config / "themes").mkdir()
  (config / "syntaxes").mkdir()
  (config / "themes/BatCheckFixture.tmTheme").write_bytes(
    plistlib.dumps(
      {
        "name": "BatCheckFixture",
        "settings": [{"settings": {"foreground": "#f4f4f4", "background": "#161616"}}],
      }
    )
  )
  (config / "syntaxes/BatCheckFixture.sublime-syntax").write_text(
    "%YAML 1.2\n---\nname: BatCheckFixture\nfile_extensions: [batcheck]\n"
    "scope: source.batcheck\ncontexts:\n  main:\n    - match: '.+'\n"
    "      scope: string.quoted.batcheck\n"
  )
  assert b"BatCheckFixture" not in run(
    "bat",
    "--no-custom-assets",
    "--list-themes",
    "--color=never",
    "--paging=never",
  )
  assert not (cache / "themes.bin").exists()
  assert b"BatCheckFixture" in run(
    "bat",
    "--list-themes",
    "--color=never",
    "--paging=never",
  )
  assert b"BatCheckFixture" in run("bat", "--list-languages", "--color=never")
  assert all(
    (cache / name).is_file() for name in ("themes.bin", "syntaxes.bin", "metadata.yaml")
  )

print("Bat terminal, pipeline, wrapping, streaming, SHA-256 and cache checks passed.")
