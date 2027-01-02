"""One sampler per session, feeding a private FIFO per Waybar field/output."""
import os
from pathlib import Path
import select
import stat
import time
import json
from sensors import cpu_ticks, inventory, memory, percent, sample, storage

parts = ("cpu", "disk", "ram", "dgpu", "gpu")


def subscribers(folder, clients):
    for path in folder.glob("meter.*.*"):
        if path in clients:
            continue
        _, part, pid = path.name.split(".", 2)
        if part not in parts or not pid.isdigit():
            continue
        try:
            if not path.is_fifo():
                continue
            if not Path("/proc", pid).exists():
                path.unlink(missing_ok=True)
                continue
            fd = os.open(path, os.O_WRONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
            if stat.S_ISFIFO(os.fstat(fd).st_mode):
                clients[path] = [fd, part, None]
            else:
                os.close(fd)
        except OSError:
            continue


def publish(clients, values):
    poll = select.poll()
    for fd, _, _ in clients.values():
        poll.register(fd, 0)
    broken = dict(poll.poll(0))
    for path, entry in list(clients.items()):
        fd, part, last = entry
        try:
            if fd in broken:
                raise BrokenPipeError
            if values[part] != last:
                line = (json.dumps(values[part], ensure_ascii=False) + "\n").encode()
                if len(line) > 4096:
                    line = b'{"text":"---"}\n'
                os.write(fd, line)
                entry[2] = values[part]
        except BlockingIOError:
            continue
        except OSError:
            os.close(fd)
            del clients[path]
            path.unlink(missing_ok=True)


def serve(folder):
    proc = Path("/proc")
    root = Path("/sys/class")
    clients = {}
    previous = cpu_ticks(proc)
    refresh_disk = refresh_devices = 0
    while True:
        start = time.monotonic()
        subscribers(folder, clients)
        current = cpu_ticks(proc)
        cpu, ram = percent(current, previous), memory(proc)
        previous = current
        if start >= refresh_disk:
            disk = storage()
            refresh_disk = start + 10
        if start >= refresh_devices:
            devices = inventory(root)
            refresh_devices = start + 10
        values = {part: sample(root, cpu, ram, disk, part=part, devices=devices) for part in parts}
        publish(clients, values)
        time.sleep(max(0, start + 1 - time.monotonic()))


if __name__ == "__main__":
    serve(Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"])
