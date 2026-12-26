"""Produce a private per-login Hyprlock layout and an optional greeter snapshot."""
import json
import os
import pwd
from pathlib import Path
import subprocess
import sys
from tempfile import NamedTemporaryFile

STATE = Path.home()/".local/share/hybrid/wallpapers"
PUBLIC = Path("/var/lib/hybrid-sddm")


def layout(width, height):
    return 5*max(1,int(min(width*.52/25.5,(height/2-100)/5))), round(height/4+10)


def publish(image, public=PUBLIC):
    from PIL import Image, ImageOps
    from palette import average, palette
    mean = average(image)
    accent = palette("dark","#171821","#ffffff","#cba6f7",mean)["accent"][1:]
    tmp = STATE/"accent.new"
    tmp.write_text(accent)
    tmp.replace(STATE/"accent")
    if public == PUBLIC and (Path.home() != Path(pwd.getpwuid(os.getuid()).pw_dir)
                             or not Path("/usr/share/sddm/themes/hybrid/.managed-hybrid").is_file()):
        return False
    if not public.is_dir() or public.stat().st_uid != os.getuid():
        return False
    # Only fixed, non-executable data files are shared with the greeter.
    for name in ("background.jpg","colors.ini"):
        with NamedTemporaryFile(dir=public,delete=False) as output:
            path=Path(output.name)
            if name=="colors.ini":
                output.write(f"[General]\nAccent={accent}\nMean={mean[1:]}\n".encode())
            else:
                with Image.open(image) as source:
                    picture=ImageOps.exif_transpose(source).convert("RGB")
                    picture.thumbnail((3840,3840))
                    picture.save(output,"JPEG",quality=94)
        path.chmod(0o640)
        path.replace(public/name)
    return True


def configure(destination):
    template=(Path.home()/".config/hypr/hyprlock.conf").read_text()
    try:
        monitors=json.loads(subprocess.check_output(["hyprctl","-j","monitors"],timeout=.4))
        sizes=[]
        for m in monitors:
            w,h=m["width"],m["height"]
            if m.get("transform",0)%2: w,h=h,w
            sizes.append(layout(w/m["scale"],h/m["scale"]))
        size,offset=min(sizes)
    except (OSError,ValueError,subprocess.SubprocessError,KeyError):
        size,offset=135,202
    accent=(STATE/"accent").read_text().strip()
    if len(accent)!=6 or any(c not in "0123456789abcdef" for c in accent):
        return
    template=template.replace("cba6f7",accent)
    frame=Path(destination).parent/"frame.png"
    if frame.is_file():
        template=template.split("label {")[0]+f"""image {{
    path = {frame}
    size = {size}
    rounding = 0
    border_size = 0
    reload_time = 1
    position = 0, {offset}
    halign = center
    valign = center
}}
"""
    else:
        template=template.replace("position = 0, 202",f"position = 0, {offset}")
    Path(destination).write_text(template)


if __name__=="__main__":
    configure(sys.argv[1])
