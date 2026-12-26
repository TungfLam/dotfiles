"""Hyprland workspace operations. Never interpolate client titles into commands."""
import fcntl
import json
import os
from pathlib import Path
import re
import socket
import subprocess as sp
import sys

def query(name):
    return json.loads(sp.check_output(["hyprctl", "-j", name], timeout=2))

def dispatch(expr):
    sp.run(["hyprctl", "dispatch", "hl.dsp." + expr], check=True)

def address(value):
    if not re.fullmatch("0x[0-9a-fA-F]+", value):
        raise ValueError("invalid address")
    return "'address:" + value + "'"

def origin(client):
    ws = client["workspace"]
    hidden = re.fullmatch(r"special:hidden-([1-9][0-9]*)", ws["name"])
    return int(hidden[1]) if hidden else ws["id"]

def number(value):
    n = int(value)
    if not 1 <= n <= 2147483647:
        raise ValueError("invalid workspace")
    return n

def mode(n):
    return root / ("floating-" + str(number(n)))

def apply(client, n):
    floating = mode(n).exists()
    if bool(client["floating"]) != floating and not client.get("fullscreen"):
        action = "set" if floating else "unset"
        dispatch("window.float({window=%s,action='%s'})" % (address(client["address"]), action))

def move(client, target, silent=False):
    dispatch("window.move({window=%s,workspace=%s,follow=%s})" %
             (address(client["address"]), target, str(not silent).lower()))


def visible(c, n):
    return c["workspace"]["id"] == n and c.get("mapped", True) and not c.get("hidden")


def snapshot(c):
    return dict(id=c["address"], title=c["title"], app=c["class"], ws=origin(c),
                at=c.get("at", [0, 0]), size=c.get("size", [0, 0]), monitor=c.get("monitor", -1),
                floating=c["floating"], fullscreen=bool(c.get("fullscreen")), hidden=c["workspace"]["id"] < 0)


def switch_order(clients, n, active):
    def rank(c):
        history = c.get("focusHistoryID", -1)
        return (c["address"] != active, history if history >= 0 else sys.maxsize, c["address"])
    return sorted((c for c in clients if origin(c) == n and c.get("mapped", True)
                   and (visible(c, n) or c["workspace"]["id"] < 0)), key=rank)


def swap(source, target):
    dispatch("window.swap({window=%s,target=%s})" % (address(source), address(target)))


def nudge(direction, client, clients, n):
    if not client or not visible(client, n) or client.get("fullscreen"):
        return
    axis, sign = {"left": (0,-1), "right": (0,1), "up": (1,-1), "down": (1,1)}[direction]
    pos = list(client["at"])
    size = client["size"]
    if client["floating"]:
        monitor = next((m for m in query("monitors") if m["id"] == client["monitor"]), None)
        if not monitor:
            return
        dims = [monitor["width"], monitor["height"]]
        if monitor.get("transform", 0) % 2:
            dims.reverse()
        reserved = monitor.get("reserved", [0]*4)
        start = monitor["xy"[axis]] + reserved[axis] + 12
        end = (monitor["xy"[axis]] + round(dims[axis]/monitor["scale"]) -
               reserved[axis+2] - size[axis] - 12)
        step = pos[axis] + sign*48
        pos[axis] = start if step <= start+12 else max(start, end) if step >= end-12 else step
        return dispatch("window.move({window=%s,x=%d,y=%d,relative=false})" %
                        (address(client["address"]), *pos))
    # Project onto the adjacent edge. Prefer shared edges to diagonal jumps.
    cross = 1-axis
    candidates = []
    for other in clients:
        if (not visible(other, n) or other["floating"] or other.get("fullscreen")
                or other["monitor"] != client["monitor"]):
            continue
        p, s = other["at"], other["size"]
        gap = p[axis]-pos[axis]-size[axis] if sign > 0 else pos[axis]-p[axis]-s[axis]
        overlap = min(pos[cross]+size[cross], p[cross]+s[cross])-max(pos[cross], p[cross])
        if gap >= 0 and overlap > 0:
            offset = abs(2*(p[cross]-pos[cross])+s[cross]-size[cross])
            candidates.append((gap, -overlap, offset, other["address"]))
    if candidates:
        swap(client["address"], min(candidates)[-1])


def drop(clients, n, source, target, zone):
    windows = {c["address"]: c for c in clients if visible(c, n)
               and not c["floating"] and not c.get("fullscreen")}
    if (source == target or source not in windows or target not in windows
            or windows[source]["monitor"] != windows[target]["monitor"]):
        return
    if zone == "swap":
        return swap(source, target)
    side = {"left":"l","right":"r","top":"u","bottom":"d"}[zone]
    src, dst = address(source), address(target)
    # A single event-loop turn prevents pointer focus from stealing the split.
    batch = [
        "window.float({window=%s,action='set'})" % src,
        "focus({window=%s})" % dst,
        "layout('preselect %s')" % side,
        "window.float({window=%s,action='unset'})" % src,
        "focus({window=%s})" % src,
    ]
    sp.run(["hyprctl", "eval", ";".join("hl.dispatch(hl.dsp."+cmd+")" for cmd in batch)], check=True)


def shell_running():
    # desk shell holds this lock for the lifetime of the Quickshell process.
    path = Path(os.environ["XDG_RUNTIME_DIR"]) / ("hybrid-shell-"+os.environ["HYPRLAND_INSTANCE_SIGNATURE"]+".lock")
    with path.open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return True
    return False


def watch():
    with open(root / "watch.lock", "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        with socket.socket(socket.AF_UNIX) as sock:
            sock.connect(str(root.parent / ".socket2.sock"))
            pending = None
            for line in sock.makefile(errors="replace"):
                event, _, data = line.partition(">>")
                try:
                    if event == "custom":
                        message = data.strip()
                        if message in ("hybrid:step:1","hybrid:step:-1"):
                            pending = message.split(":")[-1]
                        elif message in ("hybrid:cancel","hybrid:commit"):
                            direction, pending = pending, None
                            if direction and message == "hybrid:commit" and not shell_running():
                                main("cycle", direction)
                    elif event in ("openwindow", "movewindowv2"):
                        addr = "0x" + data.split(",")[0]
                        client = next((c for c in query("clients") if c["address"] == addr), None)
                        if client and client["workspace"]["id"] > 0:
                            n = origin(client)
                            if event != "openwindow" or mode(n).exists():
                                apply(client, n)
                    elif event == "destroyworkspacev2":
                        n = int(data.split(",")[0])
                        if n > 0 and not any(origin(c)==n for c in query("clients")):
                            mode(n).unlink(missing_ok=True)
                except (ValueError, KeyError, sp.SubprocessError) as error:
                    print(error, file=sys.stderr)

def main(cmd, *args):
    if cmd == "watch":
        return watch()
    n = number(query("activeworkspace")["id"])
    if cmd in ("left", "right", "workspace"):
        if cmd == "workspace":
            target = number(args[0])
        elif cmd == "left" and n == 1:
            target = 1 + max([n]+[w["id"] for w in query("workspaces")])
        else:
            target = n + (1 if cmd=="right" else -1)
        return dispatch("focus({workspace=%d})" % number(target))
    clients = query("clients")
    if cmd == "nudge":
        with open(root / "nudge.lock", "w") as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                return
            return nudge(args[0], query("activewindow"), clients, n)
    if cmd == "drop":
        return drop(clients, n, *args)
    if cmd in ("switch-data", "cycle"):
        active = query("activewindow").get("address", "")
        ordered = switch_order(clients, n, active)
        if cmd == "switch-data":
            return print(json.dumps(dict(current=n, active=active, windows=list(map(snapshot, ordered)))))
        if ordered:
            index = (1 if active == ordered[0]["address"] else 0) if args[0]=="1" else -1
            return main("focus", ordered[index % len(ordered)]["address"], str(n))
        return
    if cmd == "overview-data":
        ids = {w["id"] for w in query("workspaces") if w["id"] > 0} | {n}
        ids.update(origin(c) for c in clients if origin(c)>0)
        print(json.dumps(dict(current=n, monitors=query("monitors"), workspaces=sorted(ids | {1,2,3,4}),
                              nextId=max(ids | {4})+1, windows=[snapshot(c) for c in clients if origin(c)>0])))
    elif cmd == "move-to":
        addr, dest = args
        address(addr)
        target = number(dest)
        client = next((c for c in clients if c["address"] == addr), None)
        if not client or origin(client) <= 0:
            raise ValueError("window no longer available")
        if client["workspace"]["id"] != target:
            move(client, target, silent=True)
            if not any(c["address"] == addr and c["workspace"]["id"] == target
                       for c in query("clients")):
                raise RuntimeError("workspace move was not applied")
    elif cmd in ("tile", "float"):
        if cmd=="float":
            mode(n).touch()
        else:
            mode(n).unlink(missing_ok=True)
        for client in clients:
            if client["workspace"]["id"]==n:
                apply(client,n)
    elif cmd == "focus":
        client = next((c for c in clients if c["address"]==args[0]),None)
        if len(args)>1 and (not client or n != number(args[1]) or origin(client) != n):
            return
        if client and origin(client)>0:
            if client["workspace"]["id"]<0:
                move(client, origin(client))
            dispatch("focus({window=%s})" % address(args[0]))
    elif cmd == "hide":
        client = query("activewindow")
        if client and visible(client,n):
            move(client, "'special:hidden-%d'" % n, True)

if __name__ == "__main__":
    root = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"] / "hybrid"
    root.mkdir(exist_ok=True)
    main(*sys.argv[1:])
