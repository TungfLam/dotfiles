"""Read one tty-clock frame in an isolated pseudo terminal for Hyprlock."""
import os
import pty
import select
import subprocess
import time

def frame():
    import pyte
    screen = pyte.Screen(80,24)
    stream = pyte.ByteStream(screen)
    master, slave = pty.openpty()
    try:
        with subprocess.Popen(["tty-clock","-sc","-C","5"], stdin=slave, stdout=slave,
                              stderr=slave, env=dict(os.environ, TERM="xterm-256color")) as clock:
            try:
                deadline = time.monotonic()+0.35
                while time.monotonic()<deadline and select.select([master],[],[],0.05)[0]:
                    stream.feed(os.read(master,8192))
            finally:
                clock.kill()
    finally:
        os.close(master)
        os.close(slave)
    rows = ["".join("█" if screen.buffer[y][x].bg=="magenta" else " " for x in range(80))
            for y in range(24)]
    return "\n".join(row for row in rows if "█" in row)

try:
    output = frame()
except (ImportError, OSError):
    output = ""
print(output or time.strftime("%H:%M:%S"))
