"""Read tty-clock from a private PTY. Optionally publish frames for one lock session."""
import os
from pathlib import Path
import pty
import select
import signal
import subprocess
import sys
import time


def digits(screen):
    rows = ["".join("█" if screen.buffer[y][x].bg=="magenta" else " " for x in range(80))
            for y in range(24)]
    rows = [row for row in rows if "█" in row]
    if not rows:
        return ""
    start = min(row.index("█") for row in rows)
    end = max(row.rindex("█") for row in rows) + 1
    # Two tty cells per glyph keep the original gaps at twice the font height.
    blocks = {"  ": " ", "█ ": "▌", " █": "▐", "██": "█"}
    return "\n".join("".join(blocks[row[i:i+2].ljust(2)]
                             for i in range(start,end,2)) for row in rows)


def render(path=None):
    import pyte
    screen = pyte.Screen(80,24)
    stream = pyte.ByteStream(screen)
    master, slave = pty.openpty()
    try:
        with subprocess.Popen(["tty-clock","-sc","-C","5"], stdin=slave, stdout=slave,
                              stderr=slave, env=dict(os.environ, TERM="xterm-256color")) as clock:
            try:
                while clock.poll() is None:
                    if not select.select([master],[],[],2 if path else .35)[0]:
                        break
                    # Wait for ncurses to finish all strokes of this frame.
                    while True:
                        stream.feed(os.read(master,8192))
                        if not select.select([master],[],[],.025)[0]:
                            break
                    frame = digits(screen)
                    if not path:
                        return frame
                    if frame:
                        tmp = path.with_suffix(".tmp")
                        tmp.write_text(frame)
                        tmp.replace(path)
            finally:
                clock.kill()
    finally:
        os.close(master)
        os.close(slave)


if __name__ == "__main__":
    path = Path(sys.argv[1]) if len(sys.argv)>1 else None
    if path:
        def stop(*_):
            raise SystemExit()
        signal.signal(signal.SIGTERM,stop)
    try:
        output = render(path)
    except (ImportError, OSError):
        output = None
    finally:
        if path:
            path.unlink(missing_ok=True)
            path.with_suffix(".tmp").unlink(missing_ok=True)
    if not path:
        print(output or time.strftime("%H:%M:%S"))
