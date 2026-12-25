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
    return json.loads(sp.check_output(["hyprctl", "-j", name]))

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
    dispatch("window.move({window=%s,workspace=%s,silent=%s})" %
             (address(client["address"]), target, str(silent).lower()))

def watch():
    with open(root / "watch.lock", "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        with socket.socket(socket.AF_UNIX) as sock:
            sock.connect(str(root.parent / ".socket2.sock"))
            for line in sock.makefile(errors="replace"):
                event, _, data = line.partition(">>")
                try:
                    if event in ("openwindow", "movewindowv2"):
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
                except (ValueError, KeyError, sp.CalledProcessError) as error:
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
    ids = {w["id"] for w in query("workspaces") if w["id"] > 0} | {n}
    ids.update(origin(c) for c in clients if origin(c)>0)
    if cmd == "overview-data":
        print(json.dumps(dict(current=n, monitors=query("monitors"), workspaces=sorted(ids | {1,2,3,4}), nextId=max(ids | {4})+1,
            windows=[dict(id=c["address"], title=c["title"], app=c["class"], ws=origin(c),
                          at=c.get("at",[0,0]), size=c.get("size",[0,0]),
                          monitor=c.get("monitor",-1), hidden=c["workspace"]["id"]<0) for c in clients if origin(c)>0])))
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
        if client and origin(client)>0:
            if client["workspace"]["id"]<0:
                move(client, origin(client))
            dispatch("focus({window=%s})" % address(args[0]))
    elif cmd in ("hide","move"):
        client = query("activewindow")
        if not client or client["workspace"]["id"] != n:
            return
        if cmd=="hide":
            move(client, "'special:hidden-%d'" % n, True)
        else:
            options = sorted((ids | {1,2,3,4,max(ids)+1})-{n})
            result = sp.run(["rofi","-dmenu","-p","Move to workspace"],
                            input="\n".join(map(str,options)),text=True,stdout=sp.PIPE)
            if not result.returncode and result.stdout.strip().isdigit():
                move(client, number(result.stdout))

if __name__ == "__main__":
    root = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"] / "hybrid"
    root.mkdir(exist_ok=True)
    main(*sys.argv[1:])
