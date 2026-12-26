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
    # Preserve the full 51-column clock when the leading digit is a narrow 1.
    if start >= 14 and end <= 65:
        start,end = 14,65
    # One square block occupies two terminal columns.
    return "\n".join(compress(row[start:end]) for row in rows)


def compress(cells):
    blocks = {"  ": " ", "█ ": "▌", " █": "▐", "██": "█"}
    return "".join(blocks[cells[i:i+2].ljust(2)] for i in range(0,len(cells),2))


def paint(frame, path, accent):
    from PIL import Image,ImageDraw
    lines=frame.splitlines()
    if len(lines)!=5:
        return
    image=Image.new("RGBA",(max(map(len,lines))*64-32,320))
    draw=ImageDraw.Draw(image)
    for y,line in enumerate(lines):
        for x,ch in enumerate(line):
            if ch!=" ":
                left=x*64+(32 if ch=="▐" else 0)
                right=x*64+(31 if ch=="▌" else 63)
                draw.rectangle((left,y*64,right,y*64+63),fill=accent)
    tmp=path.with_suffix(".tmp")
    image.save(tmp,format="PNG",compress_level=1)
    tmp.replace(path)


def render(path=None):
    if path:
        accent="#"+(Path.home()/".local/share/hybrid/wallpapers/accent").read_text().strip()
    import pyte
    if path:
        # Seed the lock surface before ncurses finishes its first refresh.
        masks = ["75557","11111","71747","71717","55711","74717","74757","71111","75757","75717"]
        frame = []
        for y in range(5):
            cells = " ".join((" ██ " if y in (1,3) else "    ") if ch==":" else
                             "".join("██" if int(masks[int(ch)][y]) & bit else "  " for bit in (4,2,1))
                             for ch in time.strftime("%H:%M:%S"))
            frame.append(compress(cells))
        paint("\n".join(frame),path,accent)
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
                        paint(frame,path,accent)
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
