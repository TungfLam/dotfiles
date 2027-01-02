"""Run without a compositor, physical devices or changes to the host session."""
import asyncio
import json
import os
from pathlib import Path
from contextlib import redirect_stderr
import io
import subprocess as sp
import sys
import tempfile


sys.path.insert(0, "lib")
import meters
import sensors
import session


def telemetry(root):
    clients = {}
    readers = []
    for part in meters.parts:
        path = root / f"meter.{part}.{os.getpid()}"
        os.mkfifo(path)
        readers.append(os.open(path, os.O_RDONLY | os.O_NONBLOCK))
    meters.subscribers(root, clients)
    values = {part: {"text":part} for part in meters.parts}
    meters.publish(clients, values)
    for fd, part in zip(readers, meters.parts):
        assert json.loads(os.read(fd, 1024)) == values[part]
        os.close(fd)
    meters.publish(clients, values)
    assert not clients


async def restart(root):
    marker = root / "restart"
    await session.supervise("bash", "-c", '[[ -e $1 ]] || { touch "$1"; exit 1; }', "test", str(marker))
    assert marker.exists()


with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    for index, vendor in enumerate(("0x8086","0x10de","0x1002","0xffff")):
        device = root / "drm" / f"card{index}" / "device"
        device.mkdir(parents=True)
        (device/"vendor").write_text(vendor)
    (root/"drm/card2/device/mem_info_vram_vendor").touch()
    (root/"drm/card0/device/current_link_width").touch()
    assert [kind for kind, _ in sensors.inventory(root)] == ["dGPU","dGPU","dGPU","GPU"]
    assert sensors.gpu_kind(root/"drm/card3/device") == "GPU"
    assert sensors.sample(root,part="gpu")["text"].startswith("GPU")
    (root/"drm/card0/device/current_link_width").unlink()
    assert sensors.gpu_kind(root/"drm/card0/device") == "GPU"
    def stub(name, cmd):
        script = root/name
        script.write_text("#!/bin/bash\n"+cmd)
        script.chmod(0o755)
    env = dict(os.environ, PATH=directory+":"+os.environ["PATH"], HYPRLAND_INSTANCE_SIGNATURE="test")
    stub("hyprctl", """echo '[{"name":"eDP-1","focused":true}]'""")
    stub("brightnessctl", '''[[ $2 == -c && $3 == backlight ]] || exit 1
echo 'screen,backlight,20,40%,50' ''')
    assert sp.check_output(["scripts/backlight","get"], env=env).strip() == b"40"
    stub("busctl",'echo \'s "802-3-ethernet"\'')
    stub("nmcli", "echo full")
    assert sp.check_output(["scripts/desk","network"],env=env).strip() == b"wired full"
    telemetry(root)
    with redirect_stderr(io.StringIO()):
        asyncio.run(asyncio.wait_for(restart(root), 4))

    # Stub every command that could install packages or access the network.
    if os.getuid() and Path("/etc/arch-release").exists() and os.uname().machine == "x86_64":
        stub("sudo", '[[ $1 == -v ]] || exec "$@"')
        stub("pacman", '''case $1 in
            -Qq) echo tlp ;;
            -Syu) echo "$*" > "$HOME/packages"; exit "${BASE_RESULT:-0}" ;;
            *) exit 1 ;;
        esac''')
        for cmd in ("systemctl", "yay", "pipx", "git", "makepkg"):
            stub(cmd, "exit 1")
        env["HOME"] = directory
        report = sp.run(["./install.sh", "--packages"], env=env, capture_output=True, text=True)
        assert report.returncode == 0 and "Optional install" in report.stderr, report
        base = (root/"packages").read_text().split()
        assert "hyprland" in base and "power-profiles-daemon" not in base
        assert sp.run(["./install.sh", "--packages"], env=dict(env, BASE_RESULT="7"),
                      capture_output=True).returncode == 7
