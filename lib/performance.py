"""Display timing and opt-in diagnostics for the current Hyprland session."""
import fcntl
import json
import os
import re
import signal
import subprocess as sp
import sys
import time


def output(*args):
    try:
        return sp.check_output(args, text=True, stderr=sp.DEVNULL, timeout=2).strip()
    except (OSError, sp.SubprocessError):
        return ""


def monitors():
    if not os.getenv("HYPRLAND_INSTANCE_SIGNATURE"):
        return []
    try:
        items = json.loads(output("hyprctl", "-j", "monitors"))
        return [m for m in items if m.get("name") and not m.get("disabled")
                and m.get("dpmsStatus", True) and 0 < m.get("refreshRate", 0) < 2000]
    except (ValueError, TypeError, AttributeError):
        return []


def maximum(m):
    prefix = f"{m['width']}x{m['height']}@"
    rates = [float(mode[len(prefix):-2]) for mode in m.get("availableModes", [])
             if mode.startswith(prefix) and re.fullmatch(r"\d+(?:\.\d+)?Hz", mode[len(prefix):])]
    return max([m["refreshRate"], *rates])


def option(name):
    try:
        data = json.loads(output("hyprctl", "-j", "getoption", name))
        if isinstance(data, dict):
            data = data.get("value", data.get("int", data.get("bool")))
        if data in (0, 1):
            return bool(data)
        return {"true": True, "false": False, "1": True, "0": False}.get(data)
    except (TypeError, ValueError):
        return None


def overlay():
    runtime = os.environ["XDG_RUNTIME_DIR"]
    session = os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
    with open(os.path.join(runtime, f"hybrid-overlay-{session}.lock"), "a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit("Overlay already running")
        run_overlay()


def run_overlay():
    old = [option("debug.overlay"), option("debug.vfr")]
    if None in old:
        raise SystemExit("Cannot read current debug options. No changes made.")
    def apply(show, vfr):
        settings = "overlay=%s,vfr=%s" % (str(show).lower(), str(vfr).lower())
        sp.run(["hyprctl", "eval", "hl.config({debug={"+settings+"}})"], check=True, timeout=3)
    def stop(*_):
        raise KeyboardInterrupt
    handlers = {sig: signal.signal(sig, stop) for sig in (signal.SIGHUP, signal.SIGTERM)}
    try:
        apply(True, False)
        print("Compositor overlay · VFR temporarily off · Ctrl+C to restore (auto-stop in 60s)", flush=True)
        time.sleep(60)
    except KeyboardInterrupt:
        pass
    finally:
        for sig, handler in handlers.items():
            signal.signal(sig, handler)
        apply(*old)


def report():
    displays = monitors()
    if not displays:
        raise SystemExit("No active Hyprland output. Run inside the desktop session.")
    for m in displays:
        rate, best = m["refreshRate"], maximum(m)
        print(f"{m['name']}  {m['width']}×{m['height']}  {rate:.3f} Hz  "
              f"max {best:.3f} Hz  {1000/rate:.2f} ms/frame  VRR {m.get('vrr','?')}")
        if best-rate > .01:
            print("  Below maximum refresh at current resolution")
    print("Power:", output("powerprofilesctl", "get") or "unknown")
    for key in ("animations.enabled","debug.vfr","decoration.blur.enabled"):
        value = option(key)
        print(key, "unknown" if value is None else "on" if value else "off")
    info = output("hyprctl","systeminfo")
    for line in info.splitlines():
        if re.search("VGA compatible|3D controller|Display controller", line, re.I):
            print(line.strip())
    matches = re.findall(r"(?im)\b(?:GL_)?Renderer:\s*([^\n]+)",output("hyprctl","rollinglog"))
    renderer = matches[-1] if matches else "unknown (renderer missing from log)"
    print("Hyprland renderer:", renderer)
    if re.search("llvmpipe|softpipe|swrast", renderer, re.I):
        print("Warning: software rendering detected")


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--overlay"]):
        raise SystemExit("Usage: desk performance [--overlay]")
    report()
    if len(sys.argv)>1:
        overlay()
