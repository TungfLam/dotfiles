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

def workspace_id(ws):
    # Hyprland 0.57 omits id for named and special workspaces.
    value = (ws or {}).get("id")
    return value if type(value) is int else 0


def client_workspace_id(client):
    return workspace_id(client.get("workspace"))


def origin(client):
    ws = client.get("workspace") or {}
    if client_workspace_id(client) > 0:
        return client_workspace_id(client)
    if ws.get("type") not in (None, "special"):
        return 0
    addressable = ws.get("address") or ws.get("name") or ""
    if ws.get("type") == "special" and not addressable.startswith("special:"):
        addressable = "special:" + addressable
    hidden = re.fullmatch(r"special:hidden-([1-9][0-9]{0,9})", addressable)
    return int(hidden[1]) if hidden and int(hidden[1]) <= 2147483647 else 0


def number(value):
    n = int(value)
    if not 1 <= n <= 2147483647:
        raise ValueError("invalid workspace")
    return n

def mode(n):
    return root / ("floating-" + str(number(n)))

def apply(client, n):
    floating = mode(n).exists()
    if client.get("fullscreen") and not (floating and client["fullscreen"] == 1):
        return
    addr = address(client["address"])
    if floating and client.get("fullscreen") == 1:
        dispatch(f"window.fullscreen({{window={addr},mode='maximized',action='unset'}})")
    if bool(client["floating"]) != floating:
        action = "set" if floating else "unset"
        dispatch(f"window.float({{window={addr},action='{action}'}})")

def move(client, target, silent=False):
    dispatch("window.move({window=%s,workspace=%s,follow=%s})" %
             (address(client["address"]), target, str(not silent).lower()))


def visible(c, n):
    return client_workspace_id(c) == n and c.get("mapped", True) and not c.get("hidden")


def snapshot(c):
    return dict(id=c["address"], title=c["title"], app=c["class"], ws=origin(c),
                at=c.get("at", [0, 0]), size=c.get("size", [0, 0]), monitor=c.get("monitor", -1),
                floating=c["floating"], fullscreen=bool(c.get("fullscreen")), hidden=client_workspace_id(c) <= 0)


def switch_order(clients, n, active):
    def rank(c):
        history = c.get("focusHistoryID", -1)
        return (c["address"] != active, history if history >= 0 else sys.maxsize, c["address"])
    return sorted((c for c in clients if visible(c, n)), key=rank)


def swap(source, target):
    dispatch("window.swap({window=%s,target=%s})" % (address(source), address(target)))


def grid(m):
    """Index halves and corners by direction. Zero spans the whole axis."""
    dims = [m["width"], m["height"]]
    if m.get("transform", 0) % 2:
        dims.reverse()
    reserved = m.get("reserved", [0]*4)
    axes = []
    for i, axis in enumerate("xy"):
        start = m[axis]+reserved[i]+12
        length = round(dims[i]/m["scale"])-reserved[i]-reserved[i+2]-24
        if length < 16:
            return {}
        # 10 px inner gap plus two 2 px borders.
        first = (length-14)//2
        axes.append({-1:(start,first), 0:(start,length), 1:(start+first+14,length-first-14)})
    return {(x,y):(left,top,w,h) for x,(left,w) in axes[0].items()
            for y,(top,h) in axes[1].items() if x or y}


def slot(rect, cells):
    return next((k for k,r in cells.items() if all(abs(a-b)<=5 for a,b in zip(rect,r))), (0,0))


def destination(current, axis, sign):
    result = list(current)
    if current[axis]==sign:
        result[1-axis] = 0
    result[axis] = sign
    return tuple(result)


def snap_plan(client, clients, cells, axis, sign):
    def rectangle(c):
        return (*c["at"], *c["size"])
    source = slot(rectangle(client),cells)
    target = destination(source,axis,sign)
    if target==source:
        return []
    occupied = {}
    for other in sorted(clients,key=lambda c:c.get("focusHistoryID",99999)):
        if (other["address"]!=client["address"] and other["floating"] and not other.get("fullscreen")
                and other["monitor"]==client["monitor"] and visible(other,origin(client))):
            key = slot(rectangle(other),cells)
            if key!=(0,0):
                occupied.setdefault(key,other)
    changes = []
    if target in occupied:
        replacement = rectangle(client)
        if 0 in target:
            opposite = tuple(-v for v in target)
            if not any(k[axis]==opposite[axis] for k in occupied):
                replacement = cells[opposite]
        changes.append((occupied[target],replacement))
    elif 0 not in target:
        x,y = target
        for half, remaining in [((x,0),(x,-y)), ((0,y),(-x,y))]:
            if half in occupied:
                changes.append((occupied[half],cells[remaining]))
                break
    changes.append((client,cells[target]))
    return changes


def batch(commands):
    if commands:
        code = ";".join("hl.dispatch(hl.dsp."+cmd+")" for cmd in commands)
        sp.run(["hyprctl","eval",code],check=True)


def raise_and_focus(addr):
    # Activate before restacking, then reclaim focus after the synthetic
    # pointer motion generated by alter_zorder. Keep all three in one eval.
    focus = f"focus({{window={addr}}})"
    return [focus, f"window.alter_zorder({{window={addr},mode='top'}})", focus]


def snap(client, clients, axis, sign):
    monitor = next((m for m in query("monitors") if m["id"]==client["monitor"]),None)
    cells = grid(monitor) if monitor else {}
    if not cells:
        return
    commands = []
    for window,(x,y,w,h) in snap_plan(client,clients,cells,axis,sign):
        addr = address(window["address"])
        commands.extend([f"window.resize({{window={addr},x={w:d},y={h:d},relative=false}})",
                         f"window.move({{window={addr},x={x:d},y={y:d},relative=false}})"])
    if commands:
        addr = address(client["address"])
        commands.extend(raise_and_focus(addr))
        batch(commands)


def nudge(direction, client, clients, n):
    if not client or not visible(client, n) or client.get("fullscreen"):
        return
    axis, sign = {"left": (0,-1), "right": (0,1), "up": (1,-1), "down": (1,1)}[direction]
    pos = list(client["at"])
    size = client["size"]
    if client["floating"]:
        return snap(client,clients,axis,sign)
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
    commands = [
        "window.float({window=%s,action='set'})" % src,
        "focus({window=%s})" % dst,
        "layout('preselect %s')" % side,
        "window.float({window=%s,action='unset'})" % src,
        "focus({window=%s})" % src,
    ]
    batch(commands)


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
                        if client and client_workspace_id(client) > 0:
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
    if cmd == "restore-hidden":
        # Retire only special workspaces created by the former Super+Q shortcut.
        restored = set()
        for client in query("clients"):
            if client_workspace_id(client) <= 0 and origin(client)>0 and client.get("mapped", True):
                target = number(origin(client))
                move(client, target, silent=True)
                restored.add(target)
        if restored:
            current = workspace_id(query("activeworkspace"))
            if current in restored and not query("activewindow").get("address"):
                candidates = switch_order(query("clients"), current, "")
                if candidates:
                    main("focus", candidates[0]["address"], str(current))
        return
    n = workspace_id(query("activeworkspace"))
    if n <= 0 and cmd != "workspace":
        return
    if cmd in ("left", "right", "workspace"):
        if cmd == "workspace":
            target = number(args[0])
        elif cmd == "left" and n == 1:
            target = 1 + max([n]+[workspace_id(w) for w in query("workspaces")])
        else:
            target = n + (1 if cmd=="right" else -1)
        return dispatch("focus({workspace=%d})" % number(target))
    if cmd == "nudge":
        with open(root / "nudge.lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            return nudge(args[0], query("activewindow"), query("clients"), n)
    clients = query("clients")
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
        ids = {workspace_id(w) for w in query("workspaces") if workspace_id(w) > 0} | {n}
        clients = [c for c in clients if origin(c)>0 and c.get("mapped",True)]
        ids.update(range(1, 10))
        ids.update(origin(c) for c in clients)
        # Back to front for overlapping floating windows. The app rail remains accessible.
        def layer(c):
            rank = c.get("focusHistoryID",-1)
            return bool(c.get("fullscreen")), c["floating"], -rank if rank>=0 else -sys.maxsize
        wallpaper = Path.home()/".local/share/hybrid/wallpapers/desktop"
        print(json.dumps(dict(current=n, monitors=query("monitors"), workspaces=sorted(ids),
                              wallpaper=wallpaper.resolve().as_uri() if wallpaper.is_file() else "",
                              nextId=max(ids)+1, windows=[snapshot(c) for c in sorted(clients,key=layer)])))
    elif cmd == "move-to":
        addr, dest = args
        address(addr)
        target = number(dest)
        client = next((c for c in clients if c["address"] == addr), None)
        if not client or origin(client) <= 0:
            raise ValueError("window no longer available")
        if client_workspace_id(client) != target:
            move(client, target, silent=True)
            if not any(c["address"] == addr and client_workspace_id(c) == target
                       for c in query("clients")):
                raise RuntimeError("workspace move was not applied")
    elif cmd in ("tile", "float"):
        if cmd=="float":
            mode(n).touch()
        else:
            mode(n).unlink(missing_ok=True)
        for client in clients:
            if client_workspace_id(client)==n:
                apply(client,n)
    elif cmd == "focus":
        client = next((c for c in clients if c["address"]==args[0]),None)
        if len(args)>1 and (not client or n != number(args[1]) or not visible(client, n)):
            return
        if client and origin(client)>0:
            if client_workspace_id(client)<=0:
                move(client, origin(client))
            addr = address(args[0])
            maximized = next((c for c in clients if visible(c,n) and c.get("fullscreen")==1
                              and c["address"]!=args[0] and not c["floating"]), None)
            if mode(origin(client)).exists() and client.get("fullscreen") != 2:
                # A tiled surface cannot be raised above the floating layer.
                # Repair clients skipped during a mode switch or opened before watch.
                commands = []
                if client.get("fullscreen")==1:
                    commands.append(f"window.fullscreen({{window={addr},mode='maximized',action='unset'}})")
                if not client["floating"]:
                    commands.append(f"window.float({{window={addr},action='set'}})")
                if client.get("fullscreen")==1:
                    # Preserve the visible rectangle when leaving the old fullscreen layer.
                    x,y = client["at"]
                    w,h = client["size"]
                    commands.extend([f"window.resize({{window={addr},x={w:d},y={h:d},relative=false}})",
                                     f"window.move({{window={addr},x={x:d},y={y:d},relative=false}})"])
                batch(commands + raise_and_focus(addr))
            elif maximized and not client["floating"] and origin(client)==n:
                batch(["window.fullscreen({window=%s,mode='maximized',action='unset'})" % address(maximized["address"]),
                       f"focus({{window={addr}}})",
                       f"window.fullscreen({{window={addr},mode='maximized',action='set'}})"])
            elif client["floating"]:
                batch(raise_and_focus(addr))
            else:
                dispatch("focus({window=%s})" % addr)

if __name__ == "__main__":
    root = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"] / "hybrid"
    root.mkdir(exist_ok=True)
    main(*sys.argv[1:])
