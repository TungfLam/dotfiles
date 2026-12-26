"""Produce a private per-login Hyprlock layout and an optional greeter snapshot."""
import json
import os
import pwd
import re
from pathlib import Path
import subprocess
import sys
from tempfile import NamedTemporaryFile

STATE = Path.home()/".local/share/hybrid/wallpapers"
PUBLIC = Path("/var/lib/hybrid-sddm")


def veil(image):
    """Cache only the softened pixels, with no EXIF or embedded thumbnail."""
    from PIL import Image, ImageOps, ImageFilter
    with Image.open(image) as source:
        frame = ImageOps.exif_transpose(source).convert("RGB")
    frame.thumbnail((960, 960))
    frame = frame.filter(ImageFilter.GaussianBlur(min(frame.size) * .055))
    # Bound the brightest possible backdrop, even for a solid white wallpaper.
    return Image.blend(frame, Image.new("RGB", frame.size, "#222532"), .84)


def cache_veil(image):
    target = STATE/"veil.jpg"
    stamp = STATE/"veil.source"
    stat = image.stat()
    key = f"v1:{stat.st_dev}:{stat.st_ino}:{stat.st_size}:{stat.st_mtime_ns}"
    if not target.exists() or not stamp.exists() or stamp.read_text()!=key:
        with NamedTemporaryFile(dir=STATE, delete=False) as output:
            veil(image).save(output, "JPEG", quality=95)
        Path(output.name).replace(target)
        stamp.write_text(key)
    return target


def publish(image, public=PUBLIC):
    background = cache_veil(image)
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
                output.write(background.read_bytes())
        path.chmod(0o640)
        path.replace(public/name)
    return True


def avatar():
    user = pwd.getpwuid(os.getuid()).pw_name
    from PIL import Image
    for path in (Path("/usr/share/sddm/faces") / (user + ".face.icon"),
                 Path.home()/".face.icon", Path("/var/lib/AccountsService/icons")/user,
                 Path.home()/".face"):
        if path.is_file() and os.access(path, os.R_OK):
            try:
                with Image.open(path) as photo:
                    photo.verify()
                return path
            except (OSError, ValueError, SyntaxError):
                continue
    return None


def widgets(template, monitor, face):
    width, height = monitor["width"], monitor["height"]
    if monitor.get("transform", 0) % 2:
        width, height = height, width
    scale = monitor.get("scale", 1)
    factor = min(height/768, width/560) / scale
    name = monitor["name"]
    if not re.fullmatch(r"[a-zA-Z0-9_.:-]+", name):
        raise ValueError("Invalid output")
    if face:
        template = template.split("# Avatar")[0] + f"""image {{
    path = {face}
    size = 74
    rounding = -1
    border_size = 5
    border_color = rgba(9399b265)
    position = 0, -198
    halign = center
    valign = center
}}
""" + template.split("# Account")[1]
    lines = []
    for line in template.splitlines():
        key, _, value = line.partition(" = ")
        if key.strip() in ("font_size", "size", "position", "border_size"):
            floor = 10 if key.strip()=="font_size" else 0
            def scaled(v):
                n = round(int(v)*factor)
                return str(max(n, floor) if floor else n)
            line = key+" = "+", ".join(scaled(v) for v in value.split(","))
        lines.append(line)
        if line.endswith(" {"):
            lines.append("    monitor = "+name)
    return "\n".join(lines)+"\n"


def configure(destination):
    template = (Path.home()/".config/hypr/hyprlock.conf").read_text()
    header, _, body = template.partition("# Widgets")
    try:
        monitors = json.loads(subprocess.check_output(["hyprctl","-j","monitors"], timeout=.4))
        if monitors and body:
            face = avatar()
            template = header + "".join(widgets(body, m, face) for m in monitors)
    except (OSError, ValueError, subprocess.SubprocessError, KeyError, TypeError, ZeroDivisionError):
        pass
    Path(destination).write_text(template)


if __name__=="__main__":
    configure(sys.argv[1])
