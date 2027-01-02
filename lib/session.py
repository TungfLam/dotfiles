"""Supervise only children of this compositor, including direct TTY launches."""
import asyncio
import fcntl
import os
from pathlib import Path
import signal
import sys
import time

desk = str(Path(__file__).resolve().parents[1] / "scripts/desk")


async def supervise(*args):
    delay = 1
    while True:
        started = time.monotonic()
        try:
            proc = await asyncio.create_subprocess_exec(*args, start_new_session=True)
            try:
                code = await proc.wait()
            finally:
                if proc.returncode is None:
                    os.killpg(proc.pid, signal.SIGTERM)
                    try:
                        await asyncio.wait_for(proc.wait(), 3)
                    except asyncio.TimeoutError:
                        os.killpg(proc.pid, signal.SIGKILL)
                        await proc.wait()
            if code == 0:
                return
        except OSError as exc:
            print(exc, file=sys.stderr)
        if time.monotonic() - started > 60:
            delay = 1
        print(f"{args[0]} failed, retrying in {delay}s", file=sys.stderr)
        await asyncio.sleep(delay)
        delay = min(30, delay * 2)


async def main():
    directory = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
    lock = (directory / "hybrid.session").open("w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return
    reader, writer = await asyncio.open_unix_connection(str(directory / ".socket2.sock"))
    loop = asyncio.get_running_loop()
    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        loop.add_signal_handler(sig, writer.close)
    os.environ["HYBRID_METERS"] = "1"
    commands = [
        (desk, "watch"), (desk, "shell"), (sys.executable, str(Path(__file__).with_name("meters.py"))),
        ("waybar",), ("swaync",), ("hypridle",), ("awww-daemon",), ("fcitx5",),
        ("wl-paste", "--type", "text", "--watch", "cliphist", "store"),
        ("wl-paste", "--type", "image", "--watch", "cliphist", "store"),
    ]
    tasks = [asyncio.create_task(supervise(*command)) for command in commands]
    try:
        await asyncio.create_subprocess_exec(desk, "walls", "restore")
        while await reader.read(16384):
            pass
    finally:
        writer.close()
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)


if __name__ == "__main__":
    asyncio.run(main())
