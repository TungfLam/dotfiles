"""One private, immutable frame per output. Coordinates on the wire are logical."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys


def query(name):
    return json.loads(sp.check_output(["hyprctl", "-j", name], timeout=.5))


def freeze(folder):
    monitors = [m for m in query("monitors") if not m.get("disabled")]
    def grab(pair):
        index, m = pair
        path = folder/f"{index}.png"
        sp.run(["grim","-o",m["name"],"-s",str(m["scale"]),"-l","1",str(path)],
               timeout=1.5,check=True)
        w,h=m["width"],m["height"]
        if m.get("transform",0)%2:
            w,h=h,w
        return dict(name=m["name"],image=path.as_uri(),x=m["x"],y=m["y"],
                    w=round(w/m["scale"]),h=round(h/m["scale"]))
    with ThreadPoolExecutor() as pool:
        frames=pool.map(grab,enumerate(monitors))
        try:
            clients=query("clients")
        except (ValueError,sp.SubprocessError):
            clients=[]
        screens=list(frames)
    if not screens:
        raise ValueError("no displays")
    def workspace_key(ws):
        ws = ws or {}
        return ws.get("id") or ws.get("address") or None
    spaces = {workspace_key(m.get(key)) for m in monitors
              for key in ("activeWorkspace", "specialWorkspace")} - {None}
    def priority(c):
        rank=c.get("focusHistoryID",-1)
        return (not c["floating"],rank if rank>=0 else 10**9)
    windows=[[*c["at"],*c["size"]] for c in sorted(clients,key=priority)
             if c["mapped"] and not c["hidden"] and (workspace_key(c.get("workspace")) in spaces or c.get("pinned"))]
    data=json.dumps(dict(screens=screens,windows=windows,session=folder.name,focused=next((m["name"] for m in monitors if m.get("focused")),screens[0]["name"])))
    (folder/"frames.json").write_text(data)
    print(data)


def crop(folder,geometry,destination):
    from PIL import Image
    x,y,w,h=map(int,re.fullmatch(r"(-?\d+),(-?\d+) (\d+)x(\d+)",geometry).groups())
    screens=json.loads((folder/"frames.json").read_text())["screens"]
    for i,m in enumerate(screens):
        a,b=x-m["x"],y-m["y"]
        if a>=0 and b>=0 and a+w<=m["w"] and b+h<=m["h"]:
            with Image.open(folder/f"{i}.png") as im:
                sx,sy=im.width/m["w"],im.height/m["h"]
                im.crop((round(a*sx),round(b*sy),round((a+w)*sx),round((b+h)*sy))).save(destination,"PNG")
            return
    raise ValueError("selection outside frozen output")


if __name__=="__main__":
    try:
        folder=Path(sys.argv[2])
        if sys.argv[1]=="freeze":
            freeze(folder)
        else:
            crop(folder,*sys.argv[3:])
    except (OSError,ValueError,sp.SubprocessError,KeyError) as error:
        print(error,file=sys.stderr)
        sys.exit(1)
